#!/usr/bin/env python3
"""apply_tls.py <project-dir>: installs the TLS 1.2 + TLS 1.3 networking kit into an iOS 6 app project."""
import os, re, shutil, sys

D = os.environ['IOS_PROJECTS_DIR']
K = os.path.dirname(os.path.abspath(__file__))
p = os.path.join(D, sys.argv[1])

def cp(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copy2(src, dst)

for sub in ('src/Net', 'src/Util'):
    os.makedirs(os.path.join(p, sub), exist_ok=True)
    for f in os.listdir(os.path.join(K, sub)):
        cp(os.path.join(K, sub, f), os.path.join(p, sub, f))

for f in ('TNCommon.h', 'TNCommon.m', 'TNLegacyCollections.h'):
    cp(os.path.join(K, 'src', f), os.path.join(p, 'src', f))

# Copy headers + precompiled libmbedtls_ios6.a (so builds take 3s instead of 30s!)
shutil.rmtree(os.path.join(p, 'vendor'), ignore_errors=True)
os.makedirs(os.path.join(p, 'vendor'), exist_ok=True)
shutil.copytree(os.path.join(K, 'vendor/mbedtls/include'), os.path.join(p, 'vendor/mbedtls/include'))
cp(os.path.join(K, 'vendor/mbedtls_config_ios6.h'), os.path.join(p, 'vendor/mbedtls_config_ios6.h'))
cp(os.path.join(K, 'libmbedtls_ios6.a'), os.path.join(p, 'vendor/libmbedtls_ios6.a'))
cp(os.path.join(K, 'Resources/cacert.pem'), os.path.join(p, 'Resources/cacert.pem'))

# Update Makefile
mk = os.path.join(p, 'Makefile')
s = open(mk).read()
name = re.search(r'^APPLICATION_NAME\s*:=\s*(\S+)', s, re.M).group(1)

# Clean any previous mbedtls_glue.c source list if present
s = re.sub(r'\s*\$\(wildcard src/\*/\*\.c\)\s*\\\n\s*vendor/mbedtls_glue\.c\s*\$\(wildcard vendor/mbedtls/library/\*\.c\)', '', s)

for fw in ('Security', 'SystemConfiguration', 'CoreText', 'ImageIO', 'AVFoundation', 'AudioToolbox'):
    if fw not in s:
        s = re.sub(r'^(%s_FRAMEWORKS\s*:=.*)$' % name, r'\1 ' + fw, s, flags=re.M)

if '-Ivendor' not in s:
    s = s.replace('-Isrc ', '-Isrc -Isrc/Net -Isrc/Util -Ivendor -Ivendor/mbedtls/include -include vendor/mbedtls_config_ios6.h -Wno-error ', 1)

if 'libmbedtls_ios6.a' not in s:
    if f'{name}_LDFLAGS' in s:
        s = re.sub(r'^(%s_LDFLAGS\s*:=.*)$' % name, r'\1 vendor/libmbedtls_ios6.a -lz', s, flags=re.M)
    else:
        s = re.sub(r'^(%s_OBJCFLAGS\s*:=.*)$' % name, r'\1\n\n%s_LDFLAGS := vendor/libmbedtls_ios6.a -lz' % name, s, flags=re.M)

open(mk, 'w').write(s)

# Patch src/main.m so NK_SELFTEST=1 runs didFinishLaunchingWithOptions directly
main_m = os.path.join(p, 'src/main.m')
if os.path.exists(main_m):
    ms = open(main_m).read()
    if 'NK_SELFTEST' not in ms:
        m = re.search(r'NSStringFromClass\(\[(\w+)\s+class\]\)', ms)
        if m:
            cls = m.group(1)
            ms = ms.replace(
                f'return UIApplicationMain(argc, argv, nil, NSStringFromClass([{cls} class]));',
                f'if (getenv("NK_SELFTEST")) {{\n            [[{cls} new] application:[UIApplication sharedApplication] didFinishLaunchingWithOptions:nil];\n            return 0;\n        }}\n        return UIApplicationMain(argc, argv, nil, NSStringFromClass([{cls} class]));'
            )
            open(main_m, 'w').write(ms)

print('ok', sys.argv[1])
