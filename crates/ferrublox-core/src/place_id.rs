//! Validates the numeric identifier entered by the user before launch.

use std::num::NonZeroI64;

pub const MAX_DIGITS: usize = 19;

/// Accepts 1–19 ASCII digits with a value in the positive signed 64-bit range.
/// Leading zeroes are permitted within the length limit.
pub fn parse(bytes: &[u8]) -> Option<NonZeroI64> {
    if !(1..=MAX_DIGITS).contains(&bytes.len()) || !bytes.iter().all(u8::is_ascii_digit) {
        return None;
    }
    let text = std::str::from_utf8(bytes).ok()?;
    text.parse().ok()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_only_positive_values_through_the_signed_limit() {
        for (input, expected) in [
            ("1", 1),
            ("00042", 42),
            ("0000000000000000001", 1),
            ("1234567890123456789", 1_234_567_890_123_456_789),
            ("9223372036854775807", i64::MAX),
        ] {
            assert_eq!(parse(input.as_bytes()).map(NonZeroI64::get), Some(expected));
        }
    }

    #[test]
    fn rejects_zero_overflow_and_oversized_inputs() {
        for input in [
            "",
            "0",
            "000",
            "9223372036854775808",
            "18446744073709551615",
            "00000000000000000001",
        ] {
            assert_eq!(parse(input.as_bytes()), None);
        }
    }

    #[test]
    fn rejects_signs_links_whitespace_and_other_non_decimal_bytes() {
        let cases: &[&[u8]] = &[
            b"-1",
            b"+1",
            b" 1",
            b"1 ",
            b"1\n",
            b"1\t2",
            b"1_0",
            b"1.0",
            b"1e6",
            b"12\0",
            b"\xff",
            "１２".as_bytes(),
            b"roblox://1",
            b"https://example.com/1",
            b"placeId=42",
            b"42&extra=1",
        ];
        for input in cases {
            assert_eq!(parse(input), None);
        }
    }
}
