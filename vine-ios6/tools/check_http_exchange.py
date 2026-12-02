#!/usr/bin/env python3
"""Run production exchange-decision fragments as C, plus timeout wiring checks.

This tests decisions at the HTTP exchange boundary, not live TLS or EDGE radio.
Requires a host C compiler (run under Linux/WSL with python3).
"""
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
source = (ROOT / "src/Net/RVHTTPRequest.m").read_text(encoding="utf-8")
exchange = source.split("- (RVExchangeResult)exchangeOnSocket:", 1)[1].split(
    "\n- (void)run", 1)[0]

# A fresh request's configured timeout must be restored before a pooled write.
assert "ReusedConnectionHeaderTimeoutMs" not in source
timeout = "[socket setReadTimeoutMs:(uint32_t)(self.readTimeout * 1000)]"
assert exchange.index(timeout) < exchange.index("[socket writeData:")
assert exchange.count(timeout) == 1
assert "BOOL complete = [self consumeBody:buffer];" in exchange

policy = re.search(r"BOOL canRetry = (.*?);", exchange).group(1)
policy = policy.replace('[self.method isEqualToString:@"GET"]',
                        '(strcmp(method, "GET") == 0)')
policy = policy.replace('[self.method isEqualToString:@"HEAD"]',
                        '(strcmp(method, "HEAD") == 0)')
write_retry = re.search(r"if \(([^\n]+)\) return RVExchangeRetry;", exchange).group(1)
read_retries = re.findall(
    r"if \(([^\n]+)\) \{ result = RVExchangeRetry; goto out; \}", exchange)
assert len(read_retries) == 2  # Read error and EOF before response headers.
assert read_retries[0] == read_retries[1]
read_retry = read_retries[0]
eof_policy = re.search(r"if \((!complete[^\n]+)\) \{", exchange).group(1)
eof_block = exchange[exchange.index("if (" + eof_policy):].split("\n            }", 1)[0]
assert "RVErrorConnectionLost" in eof_block and "goto out;" in eof_block
run = source.split("\n- (void)run", 1)[1]
retry_gate = re.search(r"if \((result == RVExchangeRetry[^\n]+)\) \{", run).group(1)
assert run.count("result == RVExchangeRetry") == 1
retry_body = run.split("if (" + retry_gate + ") {", 1)[1]
assert retry_body.index("retried = YES;") < retry_body.index("[self connectWithError:")
assert retry_body.index("reused = NO;") < retry_body.index("[self connectWithError:")

def plain(expression):
    return expression.replace("self.isCancelled", "cancelled").replace(
        "self.chunked", "chunked").replace("self.contentLength", "contentLength")

program = r'''
#include <assert.h>
#include <string.h>
static int may_replay(const char *method, int reused, int responseSeen,
                      int cancelled, int write_failed) {
    int canRetry = @REPLAY_POLICY@;
    if (write_failed) return @WRITE_POLICY@;
    return @READ_POLICY@;
}
static int rejects_eof(int complete, int chunked, long long contentLength) {
    return @EOF_POLICY@;
}
static int may_reconnect(int result, int retried, int enabled) {
    enum { RVExchangeDone, RVExchangeRetry, RVExchangeFailed };
    return @RETRY_GATE@;
}
int main(void) {
    assert(may_reconnect(1, 0, 1));
    assert(!may_reconnect(1, 1, 1)); /* at most one fresh connection */
    assert(!may_reconnect(1, 0, 0)); /* caller can disable replay */
    assert(!may_reconnect(0, 0, 1));
    assert(!may_reconnect(2, 0, 1));
    const char *unsafe[] = {"POST", "PATCH", "DELETE", "PUT", "OPTIONS", ""};
    for (unsigned i = 0; i < sizeof(unsafe) / sizeof(unsafe[0]); i++) {
        assert(!may_replay(unsafe[i], 1, 0, 0, 0));
        assert(!may_replay(unsafe[i], 1, 0, 0, 1));
    }
    assert(may_replay("GET", 1, 0, 0, 0));
    assert(may_replay("HEAD", 1, 0, 0, 1));
    assert(!may_replay("GET", 0, 0, 0, 0));
    assert(!may_replay("GET", 1, 1, 0, 0));
    assert(!may_replay("GET", 1, 0, 1, 0));
    assert(!may_replay("HEAD", 1, 0, 1, 1));
    assert(rejects_eof(0, 0, 100));  /* 10/100 bytes before disconnect */
    assert(rejects_eof(0, 1, -1));  /* chunked without final zero chunk */
    assert(!rejects_eof(1, 0, 100));
    assert(!rejects_eof(1, 1, -1));
    assert(!rejects_eof(1, 0, 0));
    assert(!rejects_eof(0, 0, -1)); /* valid close-delimited body */
    return 0;
}
'''.replace("@REPLAY_POLICY@", policy).replace("@WRITE_POLICY@", plain(write_retry)).replace(
    "@READ_POLICY@", plain(read_retry)).replace("@EOF_POLICY@", plain(eof_policy)).replace(
    "@RETRY_GATE@", retry_gate.replace("self.retryOnStaleConnection", "enabled"))
assert "_POLICY@" not in program
with tempfile.TemporaryDirectory() as temp:
    path = Path(temp)
    (path / "exchange.c").write_text(program, encoding="utf-8")
    subprocess.run(["cc", "-std=c99", "-Wall", "-Wextra", "-Werror",
                    str(path / "exchange.c"), "-o", str(path / "exchange")], check=True)
    subprocess.run([str(path / "exchange")], check=True)
print("PASS: production replay/EOF decisions and configured pooled timeout")
print("No device, TLS or actual EDGE connectivity was tested.")
