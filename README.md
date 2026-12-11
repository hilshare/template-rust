# HILShare template for Rust

[![Tested on HILShare](https://img.shields.io/badge/tested_on-HILShare-2457c5)](https://hilshare.dev)
[![Board](https://github.com/hilshare/template-rust/actions/workflows/board.yml/badge.svg)](https://github.com/hilshare/template-rust/actions/workflows/board.yml)

Push your Rust code, and it runs on five real dev boards on my desk: a Nucleo-F411RE, a Raspberry
Pi Pico 2, a XIAO ESP32-C3, an nRF52840-DK and a Nucleo-H753ZI. The result shows up as a check on
your commit, in about 2 minutes when the queue is empty. It's free.

You don't need to install anything: GitHub Actions builds your code, and my Pi runs it. No board,
no toolchain, no token and no secret. Your GitHub account must be at least 30 days old. For a
repository owned by an organization, it's the organization's age that counts right now.

## Start

1. Click **Use this template** on GitHub. The first push runs `fibonacci(10)` on all five boards.
2. Open the run in the **Actions** tab. Its summary has a table with the time of each check on
   each board.
3. Now the challenge: `fibonacci` in `board/src/main.rs` is slow on purpose, because it calls
   itself twice for every number. Rewrite it as a loop (you can edit it right on GitHub), push,
   and watch the time drop on every board.
4. Then put your own checks in its place.
5. In the second badge line at the top of this file, change `hilshare/template-rust` to your
   repository. Add your own copyright line for your own code; `LICENSE` stays with this code.

`.github/dependabot.yml` opens a pull request once a month when an action in the workflow has a new
version. Delete it if you don't want that.

## Add it to a repository you already have

1. Copy `board/` and `.github/workflows/board.yml` into your repository.
2. Add your crate to `[dependencies]` in `board/Cargo.toml`. Many crates need
   `default-features = false` for `no_std`:

   ```toml
   my-library = { path = "..", default-features = false }
   ```

3. If the `Cargo.toml` at the root of your repository has a `[workspace]` table, add
   `exclude = ["board"]` to it.
4. Add your checks to `board/src/main.rs`.
5. If your main branch isn't `main`, change `branches: [main]` in `board.yml`.

`board/` has its own toolchain, `Cargo.lock` and `.cargo/config.toml`, so the build of your library
doesn't change.

## Write your checks

`cargo test` doesn't run on the board, so each test becomes a check:

```rust
run.check("parse").expect(123, || parse(black_box(b"123")));
```

Each check runs once to warm up the caches, then 5 more times on the clock, and every run has
to return the expected value. The time you see is the mean of the 5.

| Add this before `.expect` | What it does |
|---|---|
| `.samples(10)` | Times 10 runs instead of 5 |
| `.warm_up(0)` | No warm-up, so you see the cold time |
| `.budget(budget)` | Fails the check when it gets slow (see [Budgets](#budgets)) |
| `.setup(\|\| input)` | Makes a fresh input before each run, off the clock. Use it when your task changes its input in place |

`.setup()` goes last, right before `.expect`: `.samples(10).setup(|| input).expect(...)` works, but
`.setup(|| input).samples(10)` won't compile.

For a float, `.expect_close(expected, tolerance, task)` passes within `tolerance`, for `f32` or
`f64`.

- The result needs `PartialEq` and `Display`. `Hexadecimal(u32)` and `HexadecimalBytes([u8; N])`
  print numbers and digests in hex. To test more than one value, return a `bool`:

  ```rust
  run.check("parse").expect(true, || parse(b"1") == 1 && parse(b"2") == 2);
  ```

- To test many values in one line, return a count of the failures:

  ```rust
  run.check("vectors").expect(0, || VECTORS.iter().filter(|v| parse(v.input) != v.output).count());
  ```

- `black_box` keeps the optimizer from working out the answer at build time. Pass your inputs
  through it.
- To find an expected value, run the check with any value, then read `answer` in the log.
- A space or `=` in a name or a result prints as `_`.
- `run.board()` is the board of the build, for code that differs between the boards.
- To print your own debug lines, write to the console:

  ```rust
  use core::fmt::Write;
  let _ = writeln!(libtock::console::Console::writer(), "value = {value}");
  ```

  A line of your own must not start with `HILSHARE_`.

The check code lives in [hilshare/run](https://github.com/hilshare/run), which has the full
reference.

### An example with a library

To test the `sha2` crate, add it to `board/Cargo.toml`:

```toml
sha2 = { version = "0.11", default-features = false }
```

Then add a check to `main` in `board/src/main.rs`, before `run.finish()`:

```rust
use hilshare_run::HexadecimalBytes;
use sha2::{Digest, Sha256};

run.check("sha256_abc").expect(HexadecimalBytes([0xba, 0x78, 0x16, 0xbf]), || {
    let digest = Sha256::digest(core::hint::black_box(b"abc"));
    HexadecimalBytes([digest[0], digest[1], digest[2], digest[3]])
});
```

[hilshare/examples](https://github.com/hilshare/examples) has three apps made from this template:
sensor fusion with `ahrs`, a Kalman filter with `adskalman`, and plain algorithms with no library.

## What a run can test

Your code runs as an app on [Tock](https://github.com/tock/tock), an embedded operating system
written in Rust. Tock keeps each app in its own memory with the memory protection hardware of the
chip. If your app crashes, only your app stops, and the board stays up for the next person.

HILShare is for code that computes: algorithms, parsers, crypto, math. Your app gets a console, a
cycle counter, the clock rate and an alarm. It can't touch a peripheral, an interrupt or a core
register (that faults), so drivers, an RTOS or a HAL won't run here.

| Limit | Nucleo-F411RE | Raspberry Pi Pico 2 | XIAO ESP32-C3 | nRF52840-DK | Nucleo-H753ZI |
|---|---|---|---|---|---|
| Core | Cortex-M4F at 100 MHz | Cortex-M33 at 150 MHz | RV32IMC at 160 MHz | Cortex-M4F at 64 MHz | Cortex-M7 at 400 MHz |
| Flash | 255 KB | 511 KB | 511 KB | 255 KB | 511 KB |
| RAM for the stack, the heap and the static data | 60 KB | 484 KB | 248 KB | 124 KB | 60 KB |
| Time | 15 s | 15 s | 15 s | 15 s | 15 s |

- An app that runs on all five boards must fit the smallest: 60 KB of RAM.
- The stack is 16 KB and the heap 8 KB. The heap never frees, and each check runs 6 times (1
  warm-up and 5 timed), so an allocation inside a check takes its bytes 6 times over. To change
  the stack, change `stack_size!` in `board/src/main.rs` and `--stack` in `board/build-tab.sh`
  together. To change the heap, change `ARENA_SIZE` in `board/src/allocator.rs`.
- Your test data goes in flash, for example with `include_bytes!`. A run has no input.
- The template builds for `thumbv7em-none-eabihf` with `-C target-cpu=cortex-m4` on the F411 and
  the nRF52840-DK, for `thumbv8m.main-none-eabihf` with `-C target-cpu=cortex-m33` on the Pico 2,
  and with `-C target-cpu=cortex-m7` on the Nucleo-H753ZI. So `f32` math runs on the FPU of all
  four Arm boards, and `f64` math does too on the Nucleo-H753ZI. Elsewhere `f64` runs in software, and so
  does all float math on the XIAO, which has no FPU. The build warns that libtock-rs clobbers
  D16–D31. None of these FPUs has those registers, so you can ignore it.
- `usize` is 32 bits on these cores.

One thing that surprises people: the Pico 2 and the XIAO run code from external flash through a
cache, so the first run of a short function is a lot slower. That's why each check warms up
first. `.warm_up(0)` shows you the cold time.

## When a run fails

Each board gets its own result, and the run summary has a section for each board.

| Exit | Meaning | What to do |
|---|---|---|
| 1 | A check failed | Read the check lines |
| 2 | The app doesn't fit the board | The error message tells you the fix |
| 5 | The app didn't start | The error message gives the reason. With no reason, look for a crash in code that runs before `main` |
| 6 | The run didn't end | A panic prints its message and its file. After a hang, the last `running` line names the check |
| 7 | HILShare can't read a line | Read the last lines of the log. A line of your own that starts with `HILSHARE_` is one cause |
| 8 | Three tries gave no result | The app printed no `HILSHARE_START_EXECUTION` and didn't exit. Look for a hang before the first check |
| 9 | The app crashed | The **where it crashed** job of the run gives the function and the source line |

A panic ends the run, so the checks after it don't run. The check lines before it stay in the log.

After a crash on a Cortex-M board, a fault line with no `pc` is usually a stack overflow: the
address is just below the app RAM (for example `0x20007ff8`). Make the stack bigger, or use less of
it.

## Budgets

A budget makes a check fail when it gets slower than a limit you set, in microseconds:

```rust
use hilshare_run::Budget;

const PARSE_BUDGET: Budget = Budget { nucleo_f411re: 40, xiao_esp32c3: 35, ..Budget::UNLIMITED };
run.check("parse").budget(PARSE_BUDGET).expect(123, || parse(black_box(b"123")));
```

A board that the budget leaves out has no limit. A good start is 1.1 × the time that the run
summary shows. These are real boards, so the times move a little between runs. Measure again after
you change the toolchain, the hilshare-run tag, `Cargo.lock` or the build settings. A kernel update
can move a time too; the [action release notes](https://github.com/hilshare/action/releases) list
each one.

## Build on your own machine

You don't need this to use HILShare, but it's handy for fast build checks. `Cargo.toml` lives in
`board/`, not at the root, so run cargo from `board/` and open `board/` in your editor.

1. Install Rust with [rustup](https://rustup.rs). `board/rust-toolchain.toml` picks Rust 1.92 and
   the two targets on the first build.
2. Install elf2tab 0.13.0: `cargo install elf2tab --version 0.13.0 --locked`
3. From `board/`, run `./build-tab.sh`. The app file is `board/target/tab/my-app.tab`.

`cargo check`, `cargo clippy` and rust-analyzer work in `board/` and build for the Nucleo-F411RE.
`build-tab.sh` builds the app once for each board, at the addresses of that board, and packs the
builds into one TAB file.

To run on fewer boards, remove them from `BOARDS` in `board/build-tab.sh`. To rename the app,
change `name` in `board/Cargo.toml`; the workflow reads it from there. Keep the name under about
50 bytes, because elf2tab panics on a longer one.

| Text in the build log | Fix |
|---|---|
| `can't find crate for std` | A dependency uses `std`. Set `default-features = false`. Many crates then need `features = ["alloc"]` |
| `requires rustc` | The crate needs a newer Rust. Change `channel` in `rust-toolchain.toml` and `rust-version` in `Cargo.toml` |
| `will not fit in region` | The stack, the heap and the static data are over the RAM of a board. Make `ARENA_SIZE` or the stack smaller |
| `no method named`, for `sqrt` or another math function | `core` has no such math. Use the `libm` crate, or `num-traits` with its `libm` feature |
| `AtomicU64` not found | These cores have no 64-bit atomics. Use `portable-atomic` with the features `fallback` and `unsafe-assume-single-core` |
| `target is not supported` from `getrandom` | The boards have no random number source. Give the library a fixed seed, and turn off its `getrandom` feature |
| A failure in a crate that compiles C | Add a step with `sudo apt-get install --yes gcc-arm-none-eabi gcc-riscv64-unknown-elf` to the `build` job of `board.yml` |

## Your daily runs

Each account has 60 runs a day, for all its repositories. Each board of a push is one run, so a
push uses five. A new push to a pull request replaces its queued job, but a cancelled job still
counts. To skip the boards for a commit, add `[skip ci]` to its message. A push to `main` that only
changes Markdown files or `LICENSE` doesn't run the boards. The run summary shows how many runs you
have left.

## The fine print

- A run has 15 s from boot to exit, and a sleep counts.
- Don't time a section that sleeps with `cycles`: the CPU sleeps in `WFI`, and on the Nucleo-F411RE
  the cycle counter can stop there. Use the alarm ticks instead (driver `0x0`; command 1 gives the
  tick rate).
- Your app runs with no timeslice, so nothing takes the CPU from it on a timer. A timed section
  only sees an interrupt that your app asked for, like the alarm or a console write, and
  `timeslices` on the exit line stays 0.
- A pull request from a fork or from Dependabot gets no sign-in token from GitHub, so the boards
  don't run for it, and its check stays green. The boards run after the merge.
- The HILShare step sits in a job of its own with just `contents: read` and `id-token: write`, so
  the sign-in token never meets your other secrets. Keep it that way if you add steps. If you'd
  rather pick when you get action updates, pin `hilshare/action` to a full commit SHA.
- The app prints the lines of the [HILShare contract](https://github.com/hilshare/action/blob/main/SPECS.md),
  and it decides `PASS` or `FAIL`. The [action](https://github.com/hilshare/action) has the exit
  codes and the limits, and each run accepts the
  [terms](https://github.com/hilshare/action/blob/main/TERMS.md).

This is the log of a run on a Nucleo-F411RE. The kernel prints the lines that start with `␞` (the
byte `0x1E`), and your app prints the rest:

```
␞HILSHARE_KERNEL_BOOT version=0.7.0 clock_hz=100000000
␞HILSHARE_KERNEL_APP_START name=my-app
HILSHARE_START_EXECUTION
HILSHARE_FIRMWARE=0.1.0
running fibonacci
HILSHARE_CHECK name=fibonacci status=PASS answer=55 cycles=2402 min_cycles=2387 max_cycles=2456 us=24.02 overhead_us=0.85 samples=5 stack_bytes=864
HILSHARE_CHECKS_PASSED=1/1
HILSHARE_RESULT=PASS
␞HILSHARE_KERNEL_APP_EXIT name=my-app code=0 flash=16384 ram=32768 stack=856 heap=0 grants=1196 syscalls=175 timeslices=0
```

## Show your results

All green? Send it to [Show and tell](https://github.com/hilshare/show-and-tell), where I pick five
favorites each month, and you can add the badge to your README. Did HILShare help a paper, a class
or a blog post? [Cite it](https://github.com/hilshare/action#cite-hilshare).

## Licence

Apache License 2.0, in [LICENSE](LICENSE).
