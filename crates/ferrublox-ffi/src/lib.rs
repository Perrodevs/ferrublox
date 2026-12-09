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

/// Processes an immutable UTF-8 JSON request and returns owned NUL-terminated JSON.
///
/// # Safety
/// For nonempty inputs of at most 16 MiB, a non-null pointer
/// must reference at least `len` readable bytes in one allocation for this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_config_request(bytes: *const u8, len: usize) -> *mut c_char {
    // SAFETY: The same pointer and length requirements apply to this request.
    unsafe {
        json_request(
            bytes,
            len,
            ferrublox_config::REQUEST_LIMIT,
            ferrublox_config::request,
        )
    }
}

/// Converts verified OS counters or session samples to a JSON response.
///
/// # Safety
/// Non-null inputs of length 1 through 4 MiB must be readable, immutable
/// buffers for this call. Release the result with `ferrublox_performance_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_performance_request(
    bytes: *const u8,
    len: usize,
) -> *mut c_char {
    // SAFETY: The same pointer and length requirements apply to this request.
    unsafe {
        json_request(
            bytes,
            len,
            ferrublox_performance::REQUEST_LIMIT,
            ferrublox_performance::request,
        )
    }
}

/// Processes a local customization request, borrowing input up to 20 MiB.
///
/// # Safety
/// Non-null inputs of length 1 through 20 MiB must be readable, immutable
/// buffers for this call. Release the result with `ferrublox_customization_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_customization_request(
    bytes: *const u8,
    len: usize,
) -> *mut c_char {
    // SAFETY: The same pointer and length requirements apply to this request.
    unsafe {
        json_request(
            bytes,
            len,
            ferrublox_customization::REQUEST_LIMIT,
            ferrublox_customization::request,
        )
    }
}

/// Processes a local experience library request, borrowing input up to 32 KiB.
///
/// # Safety
/// Non-null inputs of length 1 through 32 KiB must be readable, immutable
/// buffers for this call. Release the result with `ferrublox_library_free`.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_library_request(bytes: *const u8, len: usize) -> *mut c_char {
    // SAFETY: The same pointer and length requirements apply to this request.
    unsafe {
        json_request(
            bytes,
            len,
            ferrublox_library::REQUEST_LIMIT,
            ferrublox_library::request,
        )
    }
}

unsafe fn json_request(
    bytes: *const u8,
    len: usize,
    limit: usize,
    run: fn(&[u8]) -> String,
) -> *mut c_char {
    let output = if len > limit {
        r#"{"ok":false,"error":{"code":"too_large","message":"Request exceeds the size limit."}}"#
            .into()
    } else if bytes.is_null() || len == 0 {
        r#"{"ok":false,"error":{"code":"invalid_request","message":"Empty request."}}"#.into()
    } else {
        // SAFETY: The caller supplies an immutable allocation for the requested length.
        let request = unsafe { slice::from_raw_parts(bytes, len) };
        run(request)
    };
    std::ffi::CString::new(output)
        .expect("serialized JSON escapes NUL bytes")
        .into_raw()
}

/// Releases one response allocated by `ferrublox_config_request`. Null is accepted.
///
/// # Safety
/// A non-null pointer must be the unmodified, still-owned result of one earlier
/// request. It must never be used again after this call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_config_free(response: *mut c_char) {
    if !response.is_null() {
        // SAFETY: Caller transfers exclusive ownership of the original allocation.
        drop(unsafe { std::ffi::CString::from_raw(response) });
    }
}
/// Releases one still-owned response from `ferrublox_performance_request`.
///
/// # Safety
/// A non-null pointer must be the unmodified result of that request and must
/// never be accessed after this call. Null is accepted.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_performance_free(response: *mut c_char) {
    // SAFETY: Both request functions return identical CString allocations.
    unsafe { ferrublox_config_free(response) }
}

/// Releases a response from `ferrublox_customization_request`.
///
/// # Safety
/// A non-null pointer must be the unmodified, still-owned result of that
/// request. It must never be accessed again. Null is accepted.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_customization_free(response: *mut c_char) {
    // SAFETY: Both request functions return identical CString allocations.
    unsafe { ferrublox_config_free(response) }
}

/// Releases a response from `ferrublox_library_request`.
///
/// # Safety
/// A non-null pointer must be the unmodified, still-owned result of that
/// request. It must never be accessed again. Null is accepted.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn ferrublox_library_free(response: *mut c_char) {
    // SAFETY: Both request functions return identical CString allocations.
    unsafe { ferrublox_config_free(response) }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::{ffi::CStr, ptr};

    #[test]
    fn performance_abi_allocates_json_and_accepts_a_null_free() {
        let input = br#"{"op":"summary","points":[]}"#;
        // SAFETY: Input is an immutable static slice. Each returned pointer is
        // read while owned and freed once with the designated function.
        unsafe {
            let ptr = ferrublox_performance_request(input.as_ptr(), input.len());
            assert!(
                CStr::from_ptr(ptr)
                    .to_str()
                    .unwrap()
                    .contains("\"count\":0")
            );
            ferrublox_performance_free(ptr);
            let ptr = ferrublox_performance_request(std::ptr::null(), usize::MAX);
            assert!(CStr::from_ptr(ptr).to_str().unwrap().contains("too_large"));
            ferrublox_performance_free(ptr);
            ferrublox_performance_free(std::ptr::null_mut());
        }
    }

    #[test]
    fn library_abi_allocates_json_and_bounds_untrusted_lengths() {
        let input = br#"{"op":"parse","input":"https://www.roblox.com/games/42/Foo?track=x"}"#;
        // SAFETY: The immutable static slice stays readable for the entire call;
        // each response is read while owned and passed to its release function once.
        unsafe {
            let pointer = ferrublox_library_request(input.as_ptr(), input.len());
            assert_eq!(
                CStr::from_ptr(pointer).to_bytes(),
                br#"{"ok":true,"value":{"place_id":42}}"#
            );
            ferrublox_library_free(pointer);
            let pointer = ferrublox_library_request(ptr::null(), usize::MAX);
            assert!(
                CStr::from_ptr(pointer)
                    .to_str()
                    .unwrap()
                    .contains("too_large")
            );
            ferrublox_library_free(pointer);
            ferrublox_library_free(ptr::null_mut());
        }
    }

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
