#ifndef OS_CPU_BSD_AARCH32_VM_BYTES_BSD_AARCH32_INLINE_HPP
#define OS_CPU_BSD_AARCH32_VM_BYTES_BSD_AARCH32_INLINE_HPP

// Efficient swapping of data bytes from Java byte
// ordering to native byte ordering and vice versa.
// (Darwin has no <byteswap.h>: the compiler's builtins)
inline u2   Bytes::swap_u2(u2 x) {
  return __builtin_bswap16(x);
}

inline u4   Bytes::swap_u4(u4 x) {
  return __builtin_bswap32(x);
}

inline u8 Bytes::swap_u8(u8 x) {
  return __builtin_bswap64(x);
}

#endif // OS_CPU_BSD_AARCH32_VM_BYTES_BSD_AARCH32_INLINE_HPP
