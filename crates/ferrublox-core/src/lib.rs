//! Portable validation of launch input and inspection of Mach-O file prefixes.
#![forbid(unsafe_code)]

pub mod place_id;

pub const ARCH_ARM64: u32 = 1;
pub const ARCH_X86_64: u32 = 2;
pub const ARCH_OTHER: u32 = 4;
pub const HEADER_LIMIT: usize = 65_536;

type DecodeWord = fn([u8; 4]) -> u32;

fn cpu_flag(cpu: u32) -> u32 {
    match cpu {
        0x0100_000c => ARCH_ARM64,
        0x0100_0007 => ARCH_X86_64,
        _ => ARCH_OTHER,
    }
}

fn word(bytes: &[u8], offset: usize, decode: DecodeWord) -> Option<u32> {
    Some(decode(bytes.get(offset..offset + 4)?.try_into().ok()?))
}

fn thin(bytes: &[u8], header_size: usize, decode: DecodeWord) -> Option<u32> {
    let header = bytes.get(..header_size)?;
    word(header, 4, decode).map(cpu_flag)
}

fn universal(bytes: &[u8], entry_size: usize, decode: DecodeWord) -> Option<u32> {
    let count = usize::try_from(word(bytes, 4, decode)?).ok()?;
    let table_len = count.checked_mul(entry_size)?;
    let table = bytes.get(8..)?.get(..table_len)?;
    table.chunks_exact(entry_size).try_fold(0, |flags, entry| {
        Some(flags | cpu_flag(word(entry, 0, decode)?))
    })
}

/// Returns the architecture flags declared in a thin or universal Mach-O
/// header. An unrecognized, empty or incomplete header yields zero.
pub fn architectures(prefix: &[u8]) -> u32 {
    let bytes = &prefix[..prefix.len().min(HEADER_LIMIT)];
    let Some(magic) = word(bytes, 0, u32::from_be_bytes) else {
        return 0;
    };
    match magic {
        0xfeed_face => thin(bytes, 28, u32::from_be_bytes),
        0xcefa_edfe => thin(bytes, 28, u32::from_le_bytes),
        0xfeed_facf => thin(bytes, 32, u32::from_be_bytes),
        0xcffa_edfe => thin(bytes, 32, u32::from_le_bytes),
        0xcafe_babe => universal(bytes, 20, u32::from_be_bytes),
        0xbeba_feca => universal(bytes, 20, u32::from_le_bytes),
        0xcafe_babf => universal(bytes, 32, u32::from_be_bytes),
        0xbfba_feca => universal(bytes, 32, u32::from_le_bytes),
        _ => None,
    }
    .unwrap_or(0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn thin_headers_identify_arm_intel_and_legacy_cpus() {
        let cases: [([u8; 4], [u8; 4], usize, u32); 4] = [
            ([0xcf, 0xfa, 0xed, 0xfe], [12, 0, 0, 1], 32, ARCH_ARM64),
            ([0xfe, 0xed, 0xfa, 0xcf], [1, 0, 0, 7], 32, ARCH_X86_64),
            ([0xfe, 0xed, 0xfa, 0xce], [0, 0, 0, 18], 28, ARCH_OTHER),
            ([0xce, 0xfa, 0xed, 0xfe], [7, 0, 0, 0], 28, ARCH_OTHER),
        ];

        for (magic, cpu, size, expected) in cases {
            let mut header = vec![0; size];
            header[..4].copy_from_slice(&magic);
            header[4..8].copy_from_slice(&cpu);
            assert_eq!(architectures(&header), expected);
            for length in 0..size {
                assert_eq!(architectures(&header[..length]), 0);
            }
        }
    }

    #[test]
    fn universal_headers_require_complete_table_in_both_byte_orders() {
        for (magic, size) in [(0xcafe_babe_u32, 20), (0xcafe_babf, 32)] {
            for encode in [u32::to_be_bytes, u32::to_le_bytes] {
                let cpus = [0x0100_000c, 0x0100_0007, 18, 0x0100_000c];
                let mut header = vec![0; 8 + size * cpus.len()];
                header[..4].copy_from_slice(&encode(magic));
                header[4..8].copy_from_slice(&encode(cpus.len() as u32));
                for (entry, cpu) in header[8..].chunks_exact_mut(size).zip(cpus) {
                    entry[..4].copy_from_slice(&encode(cpu));
                }
                assert_eq!(
                    architectures(&header),
                    ARCH_ARM64 | ARCH_X86_64 | ARCH_OTHER
                );
                for length in 0..header.len() {
                    assert_eq!(architectures(&header[..length]), 0);
                }
            }
        }
    }

    #[test]
    fn rejects_unknown_formats_empty_tables_and_untrusted_counts() {
        assert_eq!(architectures(b"not a Mach-O"), 0);
        for count in [0, 1, u32::MAX] {
            let mut bytes = 0xcafe_babe_u32.to_be_bytes().to_vec();
            bytes.extend(count.to_be_bytes());
            assert_eq!(architectures(&bytes), 0);
        }

        let mut bytes = vec![0; HEADER_LIMIT + 512];
        bytes[..4].copy_from_slice(&0xcafe_babf_u32.to_be_bytes());
        bytes[4..8].copy_from_slice(&2048_u32.to_be_bytes());
        assert_eq!(architectures(&bytes), 0);
    }
}
