// new and delete for the JDK's C++ libraries (libsunec), inside each of them: iOS 6 keeps these operators in
// libc++.1.dylib, but the iOS 9.3 SDK binds them to libc++abi.dylib, which iOS 6 does not have, and dyld would then
// refuse the library (as for libjvm: hotspot/src/os_cpu/bsd_aarch32/vm/cxxRuntime_bsd_aarch32.cpp).

#include <stdlib.h>

// (exported, as C++ wants them: with two-level names, each library still binds to its own, or to libc++'s)
void* operator new(size_t size) {
  void* p = malloc(size != 0 ? size : 1);
  if (p == NULL) abort();
  return p;
}

void* operator new[](size_t size) {
  void* p = malloc(size != 0 ? size : 1);
  if (p == NULL) abort();
  return p;
}

void operator delete(void* p) throw() {
  free(p);
}

void operator delete[](void* p) throw() {
  free(p);
}
