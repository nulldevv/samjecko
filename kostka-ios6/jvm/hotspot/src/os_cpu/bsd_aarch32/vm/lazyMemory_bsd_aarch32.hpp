#ifndef OS_CPU_BSD_AARCH32_VM_LAZYMEMORY_BSD_AARCH32_HPP
#define OS_CPU_BSD_AARCH32_VM_LAZYMEMORY_BSD_AARCH32_HPP

#include "memory/allocation.hpp"

// Large blocks of Unsafe.allocateMemory zeroed without bringing their untouched pages into memory
// (lazyMemory_bsd_aarch32.cpp). Unsafe tells it of each block it allocates and frees.
class LazyMemory : AllStatic {
 public:
  static void allocated(void* p, size_t size);
  static void freed(void* p);
  // Zeroes [p, p + size) if it lies in a large block from Unsafe.allocateMemory, leaving out the pages that have
  // never been touched; false if it does not (the caller zeroes it)
  static bool zero(void* p, size_t size);
};

#endif // OS_CPU_BSD_AARCH32_VM_LAZYMEMORY_BSD_AARCH32_HPP
