#ifndef OS_CPU_BSD_AARCH32_VM_OS_BSD_AARCH32_INLINE_HPP
#define OS_CPU_BSD_AARCH32_VM_OS_BSD_AARCH32_INLINE_HPP

#include "runtime/os.hpp"
#include <mach/mach_time.h>

// (no cycle counter readable from user mode on ARMv7: the Mach clock instead)
inline jlong os::rdtsc() {
  return (jlong)mach_absolute_time();
}

#endif // OS_CPU_BSD_AARCH32_VM_OS_BSD_AARCH32_INLINE_HPP
