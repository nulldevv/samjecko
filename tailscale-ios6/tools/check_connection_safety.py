#!/usr/bin/env python3
"""Source contracts for the disabled prototype tunnel and management login.

These checks do not claim runtime or network interoperability validation.
"""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]


def text(path):
    return (ROOT / path).read_text(encoding="utf-8-sig")


def method(source, signature):
    start = source.index(signature)
    start = source.index("{", start)
    level = 0
    for end in range(start, len(source)):
        if source[end] == "{":
            level += 1
        elif source[end] == "}":
            level -= 1
            if level == 0:
                return source[start:end + 1]
    raise AssertionError("Unterminated method")


def main():
    source = text("src/Tunnel/TSTunnelManager.m")
    # Historical experiment is intentionally not compiled. Check the live entry.
    live = re.sub(r"^#if 0\n.*?^#endif\n", "", source, flags=re.M | re.S)
    connect = method(live, "- (void)connectWithCompletion:")
    assert "completion(NO, error)" in connect
    assert "TSErrorUnsupported" in connect and "TSTunnelStateError" in connect
    assert "TSTunnelStateConnected" not in connect
    for operation in ("openTunnelWithIP:", "setRoutesForSubnets:",
                      "startWithUTun:", "setupLANProxiesForNodes:",
                      "fetchNodesWithCompletion:"):
        assert operation not in connect, operation
    assert live.count("- (void)connectWithCompletion:") == 1

    client = text("src/Net/TSClient.m")
    request = method(client, "- (TSHTTPRequest *)requestForMethod:")
    derp = method(client, "- (void)fetchDERPMapWithCompletion:")
    assert "req.verifyTLS = (acc.accountType == TSAccountTypeTailscale);" in request
    assert "req.verifyTLS = YES;" in derp
    assert "status == 401 || status == 403" in client
    assert "headscale apikeys create" in client and "preauth key" in client
    assert "error ?: TSMakeError(status, message)" in client

    login = text("src/UI/TSLoginViewController.m")
    assert "titleForFooterInSection:" in login
    assert "without /api/v1" in login
    # Every new user-visible key in affected paths has both localizations.
    all_keys = []
    for content in (connect, login, client):
        all_keys += re.findall(r'L\(@"([^"\n]+)"\)', content)
    relevant = [key for key in all_keys if any(word in key for word in
                ("preauth", "does not establish", "Private addresses require",
                 "cannot establish", "Headscale API returned"))]
    assert len(set(relevant)) >= 6
    for lang in ("cs", "en"):
        strings = text("Resources/" + lang + ".lproj/Localizable.strings")
        for key in relevant:
            assert '"' + key + '" =' in strings, (lang, key)
    print("PASS: disabled tunnel, API guidance, official TLS verification, CZ/EN")
    print("Source checks only; live VPN and preauth enrollment remain unsupported.")


if __name__ == "__main__":
    main()
