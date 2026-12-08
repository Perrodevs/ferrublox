use std::{ffi::c_char, slice};

/// A NUL-terminated immutable version string borrowed for the library lifetime.
#[unsafe(no_mangle)]
pub extern "C" fn ferrublox_version() -> *const c_char {
    concat!(env!("CARGO_PKG_VERSION"), "\0").as_ptr().cast()
}

/// Reads architecture declarations from the first 64 KiB of a Mach-O file.
///
/// # Safety
/// A non-null pointer must refer to one initialized allocation with at least
/// `min(len, HEADER_LIMIT)` readable bytes, immutable until this call returns.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_architectures(bytes: *const u8, len: usize) -> u32 {
    if bytes.is_null() || len == 0 {
        return 0;
    }
    // SAFETY: The C caller supplies a readable buffer for this bounded borrow.
    let prefix = unsafe { slice::from_raw_parts(bytes, len.min(ferrublox_core::HEADER_LIMIT)) };
    ferrublox_core::architectures(prefix)
}

/// Returns a canonical positive place ID, or zero for invalid input.
///
/// # Safety
/// For lengths 1–19, a non-null pointer must refer to one initialized
/// allocation of at least `len` readable bytes, immutable for this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_place_id(bytes: *const u8, len: usize) -> u64 {
    if bytes.is_null() || !(1..=ferrublox_core::place_id::MAX_DIGITS).contains(&len) {
        return 0;
    }
    // SAFETY: The caller owns this immutable input for the duration of the call.
    let input = unsafe { slice::from_raw_parts(bytes, len) };
    ferrublox_core::place_id::parse(input).map_or(0, |value| value.get() as u64)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{ffi::CStr, ptr};

    #[test]
    fn place_id_abi_uses_zero_for_invalid_input() {
        // SAFETY: Null and out-of-range lengths are explicitly accepted.
        unsafe {
            assert_eq!(ferrublox_place_id(ptr::null(), 1), 0);
            assert_eq!(ferrublox_place_id(b"7".as_ptr(), usize::MAX), 0);
            assert_eq!(ferrublox_place_id(b"7".as_ptr(), 0), 0);
        }
        for (input, expected) in [(b"13".as_slice(), 13), (b"+1", 0), (b"00", 0)] {
            // SAFETY: Each input is an immutable static slice.
            assert_eq!(
                unsafe { ferrublox_place_id(input.as_ptr(), input.len()) },
                expected
            );
        }
    }

    #[test]
    fn exposes_a_static_c_version_string() {
        let first = ferrublox_version();
        assert_eq!(first, ferrublox_version());
        // SAFETY: The exported API returns a static, NUL-terminated string.
        assert_eq!(
            unsafe { CStr::from_ptr(first) }.to_bytes(),
            env!("CARGO_PKG_VERSION").as_bytes()
        );
    }

    #[test]
    fn null_or_empty_input_returns_unknown() {
        // SAFETY: Null and zero-length inputs are accepted explicitly.
        assert_eq!(
            unsafe { ferrublox_architectures(ptr::null(), usize::MAX) },
            0
        );
        assert_eq!(unsafe { ferrublox_architectures([0].as_ptr(), 0) }, 0);
    }

    #[test]
    fn borrowed_header_yields_arm64_flag() {
        let mut header = [0; 32];
        header[..8].copy_from_slice(&[0xcf, 0xfa, 0xed, 0xfe, 12, 0, 0, 1]);
        // SAFETY: The array stays alive and immutable for the entire call.
        assert_eq!(
            unsafe { ferrublox_architectures(header.as_ptr(), header.len()) },
            ferrublox_core::ARCH_ARM64
        );
    }
}
