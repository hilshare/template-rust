//! Your first check: fibonacci(10), timed on five boards. It's slow on purpose, so make it fast
//! (step 3 of "Start" in README.md), then swap in your own checks. README.md shows how to add a
//! library.

#![no_main]
#![no_std]

mod allocator;

use core::hint::black_box;

use libtock::console::Console;
use libtock::runtime::set_main;

set_main! {main}
// Keep this equal to `--stack` in build-tab.sh.
hilshare_run::stack_size! {0x4000}

const FIBONACCI_INPUT: u32 = 10;
const FIBONACCI_EXPECTED: u32 = 55;

/// Tree recursion, slow on purpose: `2·F(index + 1) − 1` calls, so 177 for 10.
fn fibonacci(index: u32) -> u32 {
    if index < 2 {
        index
    } else {
        fibonacci(index - 1) + fibonacci(index - 2)
    }
}

fn main() {
    let Some(mut run) = hilshare_run::start!(Console::writer()) else {
        return;
    };
    run.check("fibonacci")
        .expect(FIBONACCI_EXPECTED, || fibonacci(black_box(FIBONACCI_INPUT)));
    run.finish();
}
