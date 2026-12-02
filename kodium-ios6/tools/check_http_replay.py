"""Exercise the production pooled-request replay policy, without a network."""
from pathlib import Path
import os, re, subprocess, tempfile
source=(Path(__file__).resolve().parents[1]/'engine/src/Net/BRHTTPRequest.m').read_text()
exchange=source.split('- (BRExchangeResult)exchangeOnSocket:',1)[1].split('\n- (void)run',1)[0]
assert 'ReusedConnectionHeaderTimeoutMs' not in source
assert exchange.index('[socket setReadTimeoutMs:(uint32_t)(self.readTimeout * 1000)]')<exchange.index('[socket writeData:')
policy=re.search(r'BOOL canRetry = (.*?);',exchange).group(1)
policy=policy.replace('[self.method isEqualToString:@"GET"]','!strcmp(method,"GET")').replace('[self.method isEqualToString:@"HEAD"]','!strcmp(method,"HEAD")')
write=re.search(r'if \(([^\n]+)\) return BRExchangeRetry;',exchange).group(1)
reads=re.findall(r'if \(([^\n]+)\) \{ result = BRExchangeRetry; goto out; \}',exchange)
assert len(reads)==2 and reads[0]==reads[1]
code='''#include <assert.h>
#include <string.h>
static int retry(const char *method, int reused, int cancelled, int responseSeen, int writeFailed) {
 int canRetry=POLICY;
 return writeFailed ? (WRITE) : (READ);
}
int main(void) {
 const char *unsafe[]={"POST","PATCH","PUT","DELETE","OPTIONS",""};
 for(unsigned i=0;i<sizeof(unsafe)/sizeof(*unsafe);i++) {
  assert(!retry(unsafe[i],1,0,0,0)); assert(!retry(unsafe[i],1,0,0,1));
 }
 assert(retry("GET",1,0,0,0)); assert(retry("HEAD",1,0,0,1));
 assert(!retry("GET",0,0,0,0)); assert(!retry("GET",1,1,0,0));
 assert(!retry("GET",1,0,1,0)); assert(!retry("HEAD",1,1,0,1));
 return 0;
}
'''.replace('POLICY',policy).replace('WRITE',write).replace('READ',reads[0]).replace('self.isCancelled','cancelled')
with tempfile.TemporaryDirectory() as directory:
 p=Path(directory);(p/'test.c').write_text(code)
 # Keep the iOS toolchain's assembler out of this host-only C test.
 subprocess.run(['cc','-std=c99','-Wall','-Wextra','-Werror',str(p/'test.c'),'-o',str(p/'test')],check=True,env=dict(os.environ,PATH=os.defpath))
 subprocess.run([str(p/'test')],check=True)
print('PASS: production Kodium replay decisions and full pooled timeout; no live network')
