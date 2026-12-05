# HILShare template for Rust

[![Tested on HILShare](https://img.shields.io/badge/tested_on-HILShare-2457c5)](https://hilshare.dev)
[![Board](https://github.com/hilshare/template-rust/actions/workflows/board.yml/badge.svg)](https://github.com/hilshare/template-rust/actions/workflows/board.yml)

Push your Rust code, and it runs on five real dev boards on my desk: a Nucleo-F411RE, a Raspberry
Pi Pico 2, a XIAO ESP32-C3, an nRF52840-DK and a Nucleo-H753ZI. The result shows up as a check on
your commit, in about 2 minutes when the queue is empty. You need no board, no token and no secret,
and it is free. Your GitHub account must be 30 days old or more.

## Use

For a new repository:

1. Select **Use this template** on GitHub. The first push starts a run on each board.
2. Replace `TEXT`, `crc32` and the check in `board/src/main.rs` with your own checks.
3. Add your own copyright line for your own code. `LICENSE` stays with this code. In the two badge
   lines at the top of this file, change `hilshare/template-rust` to your repository.

For a repository that you already have:

1. Copy `board/` and `.github/workflows/board.yml` into your repository.
2. Add your crate to `[dependencies]` in `board/Cargo.toml`. Many crates need
   `default-features = false` for `no_std`.

   ```toml
   my-library = { path = "..", default-features = false }
   ```

3. If the `Cargo.toml` at the root of your repository has a `[workspace]` table, add
   `exclude = ["board"]` to that table.
4. Add your checks to `board/src/main.rs`.

`board/` has its own toolchain, `Cargo.lock` and `.cargo/config.toml`, so the build of your library
does not change.

The name `my-app` can stay. To change it, change `name` in `board/Cargo.toml`, `PACKAGE_NAME`
in `board/build-tab.sh`, and in `board.yml` the `app` path and the artifact names `my-app-tab`
(two places) and `my-app-elf`. The name must be about 50 bytes or less, because elf2tab stops
with a panic on a longer name.

To run on fewer boards, remove the board from `BOARDS` in `board/build-tab.sh`. `board: all` in
`board.yml` then runs each board that the TAB holds.

## Two surprises

- The Raspberry Pi Pico 2 and the XIAO ESP32-C3 run code from external flash through a cache. The
  first run of a short function is slow, because the cache is cold. To time it warm, run it one
  time before you time it.
- The heap of this template never frees. Each check uses a part of its 8 KB.

## Build

`build-tab.sh` makes your app file, a TAB. A TAB holds one TBF for each board, and a TBF is your
app, built for the core and the addresses of one board.

Install Rust with [rustup](https://rustup.rs). On the first build, `rust-toolchain.toml` installs
Rust 1.92 and the two targets.

Install elf2tab 0.13.0:

```sh
cargo install elf2tab --version 0.13.0 --locked
```

Then build the TAB from `board/`:

```sh
./build-tab.sh
```

The TAB is `board/target/tab/my-app.tab`. `board/rust-toolchain.toml` selects Rust 1.92 and the two
targets. `build-tab.sh` builds the app one time for each board, at the fixed addresses of that
board, with `HILSHARE_BOARD` set to the board name:

| Board | Target | App flash | App RAM | TBF name |
|---|---|---|---|---|
| `nucleo-f411re` | `thumbv7em-none-eabi` | `0x08040000` | `0x20008000` | `cortex-m4` |
| `raspberry-pi-pico-2` | `thumbv7em-none-eabi` | `0x10040000` | `0x20008000` | `cortex-m4.0x10040080.0x20008000` |
| `xiao-esp32c3` | `riscv32imc-unknown-none-elf` | `0x42100000` | `0x3FCA0000` | `rv32imc.0x42100080.0x3FCA0000` |
| `nrf52840-dk` | `thumbv7em-none-eabi` | `0x00040000` | `0x20010000` | `cortex-m4.0x00040080.0x20010000` |
| `nucleo-h753zi` | `thumbv7em-none-eabi` | `0x08100000` | `0x20008000` | `cortex-m7` |

A `cargo build` with no `HILSHARE_BOARD` stops with an error. `build-tab.sh` builds each TBF for
kernel version 2.3, the version that the Tock release-2.3.0 kernel reports. Before the run,
HILShare checks the TAB against the board. A TAB with other values ends at exit 2, and the error
message tells you the fix.

## What a run can test

Your code runs as an app on [Tock](https://github.com/tock/tock), an embedded operating system
written in Rust. Tock keeps each app in its own memory with the memory protection hardware of the
chip. If your app crashes, only your app stops, and the board stays up for the next person.

HILShare is for code that computes: algorithms, parsers, crypto, math. The kernel gives an app a
console, a cycle counter, the clock rate and an alarm. The app runs unprivileged, in its own flash
and RAM. It cannot touch a peripheral, an interrupt or a register of the core, and such an access
faults. So drivers, an RTOS or a HAL do not run here.

| Limit | Nucleo-F411RE | Raspberry Pi Pico 2 | XIAO ESP32-C3 | nRF52840-DK | Nucleo-H753ZI |
|---|---|---|---|---|---|
| Core | Cortex-M4F at 100 MHz | Cortex-M33 at 150 MHz | RV32IMC at 160 MHz | Cortex-M4F at 64 MHz | Cortex-M7 at 400 MHz |
| Flash | 255 KB | 511 KB | 511 KB | 255 KB | 511 KB |
| Most RAM for the stack, the heap and the static data | 64408 bytes | 498552 bytes | 256448 bytes | 129944 bytes | 64184 bytes |
| Stack | 16 KB | 16 KB | 16 KB | 16 KB | 16 KB |
| Heap | 8 KB | 8 KB | 8 KB | 8 KB | 8 KB |
| Time | 10 s, about 10⁹ cycles | 10 s, about 1.5 × 10⁹ cycles | 10 s, about 1.6 × 10⁹ cycles | 10 s, about 6.4 × 10⁸ cycles | 10 s, about 4 × 10⁹ cycles |

- `build-tab.sh` links each board below its limit, because elf2tab adds 2048 bytes: 60K, 484K,
  248K, 124K and 60K. The link fails above that length. Each board must fit, so the Nucleo-F411RE
  and the Nucleo-H753ZI (60K each) set the limit of an app that runs on the five boards.
- The console: on the Nucleo-F411RE, a check takes about 8 ms, so one run holds about 1200
  checks. Use this figure as a guide for the other boards.
- To change the stack, change `STACK_SIZE` in `board/src/run.rs` and `--stack` in `build-tab.sh`
  together. To change the heap, change `ARENA_SIZE` in `board/src/allocator.rs`. The allocator never
  frees.
- A sleep counts in the time.
- Your test data goes in flash, for example with `include_bytes!`. A run has no input.

The template builds for `thumbv7em-none-eabi`, so floating-point math runs in software on each board.
The results are correct, and the code takes more time than firmware that uses an FPU. On the
Nucleo-F411RE, the Raspberry Pi Pico 2 and the nRF52840-DK, the FPU is on, and an app can build for
`thumbv7em-none-eabihf`. That FPU is single precision, so `f64` stays in software. For that target,
libtock-rs gives a warning: its system calls clobber D16–D31, which this FPU does not have. The
RV32IMC core has no FPU. `usize` has 32 bits, so a value that you copy from a 64-bit host can differ.

## Write your checks

`cargo test` does not run on the board. Copy each test into one check:

| Call | The check passes if |
|---|---|
| `run.check(name, expected, task)` | The result equals `expected` |
| `run.check_close(name, expected, tolerance, task)` | `\|result − expected\| ≤ tolerance`, for `f64` |
| `run.check_within_budget(name, expected, budget, task)` | The result equals `expected`, and the time is not above the limit of `budget` for the board |

- `task` runs one time, and each call prints a line with the time and the stack.
- A `Budget` has one limit in microseconds for each board:

  ```rust
  const PARSE_BUDGET: Budget = Budget { nucleo_f411re: 40, raspberry_pi_pico_2: 30, xiao_esp32c3: 35, nrf52840_dk: 60, nucleo_h753zi: 10 };
  ```

- The result must have `PartialEq` and `Display`. To test more than one value, return a `bool`:

  ```rust
  run.check("parse", true, || parse(b"1") == 1 && parse(b"2") == 2);
  ```

- To test many values in one line of the log, return a count of the failures:

  ```rust
  run.check("vectors", 0, || VECTORS.iter().filter(|v| parse(v.input) != v.output).count());
  ```

- A space in a name or in a result prints as `_`. The check `"parse valid input"` prints as
  `parse_valid_input`.
- If an answer is incorrect, the line also holds `expected=`.
- To find an expected value, run the check with any value, then read `answer` from the log.
- `run::BOARD` is the name of the board of the build, for code that differs between the boards.

To test the `sha2` crate:

1. Add the crate to `[dependencies]` in `board/Cargo.toml`:

   ```toml
   sha2 = { version = "=0.11.1", default-features = false }
   ```

2. Add this line to `board/src/main.rs`, below the other `use` lines:

   ```rust
   use sha2::{Digest, Sha256};
   ```

3. Add one check to `main`, before `run.finish()`. `black_box` keeps the input out of the reach of
   the optimizer. The expected value is the first four bytes of the SHA-256 of `abc`.

   ```rust
   run.check("sha256_abc", Hexadecimal(0xBA78_16BF), || {
       let digest = Sha256::digest(core::hint::black_box(b"abc"));
       Hexadecimal(u32::from_be_bytes([digest[0], digest[1], digest[2], digest[3]]))
   });
   ```

4. Push. The job log shows the check line of each board.

[hilshare/examples](https://github.com/hilshare/examples) has three apps made from this template, each
on the five boards: RustCrypto `sha2` and `aes`, an FFT of `microfft`, and three problems with fixed
inputs.

## Build errors

| Text in the build log | Correction |
|---|---|
| `HILSHARE_BOARD is not set` | Build with `./build-tab.sh` |
| `can't find crate for std` | A dependency uses `std`. Set `default-features = false`. Many crates then need `features = ["alloc"]` |
| `requires rustc` | The crate needs a newer Rust. Change `channel` in `rust-toolchain.toml` and `rust-version` in `Cargo.toml`, then measure each budget again |
| `will not fit in region` | The stack, the heap and the static data are above the RAM limit of a board. Make `ARENA_SIZE` or the stack smaller |
| `no method named`, for `sqrt` or another math function | `core` has no such math. Use the `libm` crate, or `num-traits` with its `libm` feature |
| `AtomicU64` not found | These cores have no 64-bit atomics. Use `portable-atomic` with the features `fallback` and `unsafe-assume-single-core`. A Tock process has one thread |
| `target is not supported` from `getrandom` | The boards have no source of random numbers. Give the library a fixed seed, and disable its `getrandom` feature |
| A failure in a crate that compiles C | Add a step with `sudo apt-get install --yes gcc-arm-none-eabi gcc-riscv64-unknown-elf` to the `build` job of `board.yml` |

## Read a failure

| Exit | Meaning | What to do |
|---|---|---|
| 1 | The app reported `FAIL` | Read the check lines |
| 2 | The TAB fails preflight | The error message tells you the fix |
| 5 | The kernel did not load the app, or the app did not start a run | The error message gives the reason of the kernel. With no reason, look for a fault in code that runs before `main` |
| 6 | The run did not end | A panic prints its message and its file. After a hang, the last `running` line names the check |
| 7 | A line that HILShare cannot read | Read the last lines of the log. A check line with an `=` in its name is one cause |
| 8 | Three attempts gave no verdict | The app printed no `HILSHARE_START_EXECUTION` and did not exit. Look for a hang before the first check |
| 9 | The app faulted | Read `reason`, `addr` and `pc` on the fault line |

Each board gives its own exit code, and the step summary has one section for each board. A panic
ends the run, so the later checks do not run. The check lines above the panic stay in the log.

On Ubuntu, `sudo apt-get install binutils-arm-none-eabi binutils-riscv64-unknown-elf` installs the
two `addr2line` tools.

To find the source line of a fault, download the artifact `my-app-elf` from the workflow run. Then
run the command of the board with the value of `pc`. `-i` also prints each inlined function, so
`main` is in the output:

```sh
arm-none-eabi-addr2line -f -i -C -e my-app-nucleo-f411re.elf <pc>
arm-none-eabi-addr2line -f -i -C -e my-app-raspberry-pi-pico-2.elf <pc>
riscv64-unknown-elf-addr2line -f -i -C -e my-app-xiao-esp32c3.elf <pc>
arm-none-eabi-addr2line -f -i -C -e my-app-nrf52840-dk.elf <pc>
arm-none-eabi-addr2line -f -i -C -e my-app-nucleo-h753zi.elf <pc>
```

A stack overflow writes below the app RAM, so it gives exit 9:

| Board | `reason` | `addr` | `pc` |
|---|---|---|---|
| Nucleo-F411RE | `mpu_stacking` or `mpu_data` | Just below `0x20008000`, for example `0x20007ff8` | Absent, because the stack holds no exception frame |
| Raspberry Pi Pico 2 | `mpu_stacking` or `mpu_data` | Just below `0x20008000`, for example `0x20007ff8` | Absent, because the stack holds no exception frame |
| XIAO ESP32-C3 | `pmp_store` | Just below `0x3FCA0000`, for example `0x3fc9ff5c` | Present |
| nRF52840-DK | `mpu_stacking` or `mpu_data` | Just below `0x20010000`, for example `0x2000fff8` | Absent, because the stack holds no exception frame |
| Nucleo-H753ZI | `mpu_stacking` or `mpu_data` | Just below `0x20008000`, for example `0x20007ff8` | Absent, because the stack holds no exception frame |

## Use your runs

An owner has 60 runs in a day, for all its repositories. Each board of a push is one run, so each push
to `main` and each push to a pull request uses five runs. A new push to a pull request replaces its
queued job. A cancelled or expired job counts as a run. To keep a commit from a run, add `[skip ci]`
to its message. Do not use `paths-ignore` with a required check, because GitHub leaves that check
pending for a skipped workflow. The step prints the runs that you have left, for example
`52 of 60 runs left today`.

## The rules of a run

- A run has 10 s from the boot line to the exit line, and a sleep counts. The run ends after that
  time.
- `cycles` must not time a section that sleeps. The CPU sleeps in `WFI`, and on the Nucleo-F411RE
  the debug probe controls whether `CYCCNT` counts there. Time such a section with the ticks of the
  alarm driver, driver number `0x0`. Command 1 of that driver gives the tick rate.
- On the Nucleo-F411RE, a probe reset halts the core for about 24 ms. The alarm counts through the
  halt, and `CYCCNT` does not. An app that compares the two must wait 100 ms after the reset.
- A timed section starts from a cold cache. To time it warm, run it one time before you time it.
- The kernel runs a timer at the end of each timeslice: 100 ms, and 40 ms on the Nucleo-H753ZI. A
  task above the timeslice includes kernel time. The `timeslices` field of the exit line gives the count.
- A pull request from a fork or from Dependabot gets no sign-in token from GitHub. The action prints
  a notice, the check stays green, and the boards run after the merge.

The app prints the lines of the [HILShare contract](https://github.com/hilshare/action/blob/main/SPECS.md).
The app decides `PASS` or `FAIL`. HILShare copies that verdict to the exit code. The
[action](https://github.com/hilshare/action) gives the exit codes and the limits, and each run accepts
the [terms](https://github.com/hilshare/action/blob/main/TERMS.md).

## Output

A run on a Nucleo-F411RE with HILShare kernel `0.4.1`. `␞` is the byte `0x1E`. The kernel prints the
lines that start with `␞`, and the app prints the other lines. The other boards print the same
lines with their own figures.

```
␞HILSHARE_KERNEL_BOOT version=0.4.1 clock_hz=100000000
␞HILSHARE_KERNEL_APP_START name=my-app
HILSHARE_START_EXECUTION
HILSHARE_FIRMWARE=0.1.0
running crc32
HILSHARE_CHECK name=crc32 status=PASS answer=414fa339 cycles=1297 us=12.97 overhead_us=15.55 budget_us=15 stack_bytes=512
HILSHARE_CHECKS_PASSED=1/1
HILSHARE_RESULT=PASS
␞HILSHARE_KERNEL_APP_EXIT name=my-app code=0 flash=16384 ram=32768 stack=472 heap=0 grants=1196 syscalls=215 timeslices=0
```

## Budgets

A budget is optional. Each budget here is `ceil(1.1 × us)` of a figure on its board, except the
budget of the Nucleo-H753ZI. With more than one board, the step summary gives this figure for
each check. On HILShare kernel `0.4.1`, each figure is below its budget.

The nRF52840-DK and the Nucleo-H753ZI are slow for now. Their kernels keep the flash cache
(nRF52840-DK) and the data cache (Nucleo-H753ZI) off, so on the Nucleo-H753ZI the time of a check
also moves with the addresses of the code and the data. A library that you add moves them. The
fix of both is on my list. Until then, the Nucleo-H753ZI budget of `crc32` is 30 µs.

Measure each budget again after a change to the toolchain, the kernel version, `Cargo.lock`, the
release profile or `.cargo/config.toml`. A kernel change can turn a budget red with
no commit of yours, and the release notes of the
[action](https://github.com/hilshare/action/releases) give each kernel change.

In about one run in ten, `overhead_us` is up to 0.7 µs higher, and `us` is lower by the same amount.
Set a budget from the value that most runs give.

| Task | Board | `us` | `budget_us` |
|---|---|---|---|
| `crc32` | Nucleo-F411RE | 12.95 | 15 |
| `crc32` | Raspberry Pi Pico 2 | 34.48 | 38 |
| `crc32` | XIAO ESP32-C3 | 23.08 | 26 |
| `crc32` | nRF52840-DK | 48.98 | 54 |
| `crc32` | Nucleo-H753ZI | 6.17 | 30 |

## Show your results

All green? Show your results in
[Show and tell](https://github.com/orgs/hilshare/discussions/categories/show-and-tell), and add the
badge to your README. Did HILShare help a paper, a class or a blog post?
[Cite it](https://github.com/hilshare/action#cite-hilshare).

## Licence

Apache License 2.0, in [LICENSE](LICENSE).
