//! CRC-32 of a fixed text, timed on the board. Swap `TEXT`, `crc32` and the check for your
//! own checks. README.md shows how to add a library.

#![no_main]
#![no_std]

mod allocator;

use core::hint::black_box;

use hilshare_run::Hexadecimal;
use libtock::console::Console;
use libtock::runtime::set_main;

set_main! {main}
// Keep this equal to `--stack` in build-tab.sh.
hilshare_run::stack_size! {0x4000}

const TEXT: &[u8] = b"The quick brown fox jumps over the lazy dog";
const CRC32_EXPECTED: u32 = 0x414F_A339;

/// The reflected CRC-32 of IEEE 802.3: polynomial `0xEDB88320`, one bit at a time.
fn crc32(data: &[u8]) -> u32 {
    let mut remainder = u32::MAX;
    for &byte in data {
        remainder ^= u32::from(byte);
        for _ in 0..8 {
            let mask = (remainder & 1).wrapping_neg();
            remainder = (remainder >> 1) ^ (0xEDB8_8320 & mask);
        }
    }
    !remainder
}

fn main() {
    let Some(mut run) = hilshare_run::start!(Console::writer()) else {
        return;
    };
    run.check("crc32").expect(Hexadecimal(CRC32_EXPECTED), || {
        Hexadecimal(crc32(black_box(TEXT)))
    });
    // Want the check to fail when it gets slow? Give it a budget in microseconds. Boards you
    // leave out have no limit. `.samples(10)` or `.warm_up(0)` change how it's timed:
    //
    // const CRC32_BUDGET: hilshare_run::Budget =
    //     hilshare_run::Budget { nucleo_f411re: 15, ..hilshare_run::Budget::UNLIMITED };
    // run.check("crc32")
    //     .budget(CRC32_BUDGET)
    //     .expect(Hexadecimal(CRC32_EXPECTED), || Hexadecimal(crc32(black_box(TEXT))));
    run.finish();
}
