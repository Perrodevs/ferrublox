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

#[cfg(test)]
mod tests {
    use super::*;
    use std::{ffi::CStr, ptr};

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
