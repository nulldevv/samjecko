// The few pieces of the C++ runtime HotSpot needs, inside libjvm. iOS 6 keeps operator new and delete in
// libc++.1.dylib, but the iOS 9.3 SDK binds them to libc++abi.dylib (where later iOS versions have them), and dyld
// on iOS 6 then refuses to load libjvm. HotSpot uses no exceptions: malloc and free do.

#include <stdlib.h>
#include <new>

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

void* operator new(size_t size, const std::nothrow_t&) throw() {
  return malloc(size != 0 ? size : 1);
}

void* operator new[](size_t size, const std::nothrow_t&) throw() {
  return malloc(size != 0 ? size : 1);
}

void operator delete(void* p) throw() {
  free(p);
}

void operator delete[](void* p) throw() {
  free(p);
}

void operator delete(void* p, const std::nothrow_t&) throw() {
  free(p);
}

void operator delete[](void* p, const std::nothrow_t&) throw() {
  free(p);
}

extern "C" void __cxa_pure_virtual() {
  abort();
}
