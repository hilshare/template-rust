#!/bin/sh
# Builds this app one time for each board of BOARDS, and packages the TBFs as
# target/tab/$PACKAGE_NAME.tab. The ELF of each board is target/tab/$PACKAGE_NAME-<board>.elf.
# elf2tab 0.13.0 is necessary. To remove a board, remove it from BOARDS.
# `--kernel-minor 3`: the Tock release-2.3.0 kernel reports version 2.3, and its loader skips
# an app that requires a later version.
set -eu
cd "$(dirname "$0")"
# `name` in Cargo.toml.
PACKAGE_NAME=$(sed -n 's/^name = "\(.*\)"$/\1/p' Cargo.toml | head -n 1)
BOARDS="nucleo-f411re raspberry-pi-pico-2 xiao-esp32c3 nrf52840-dk nucleo-h753zi"
mkdir -p target/tab
set --
for board in $BOARDS; do
    # The fixed addresses of the kernel of each board: app flash, with the TBF header, and app
    # RAM. Each RAM length is below the limit of the board, because elf2tab adds 2048 bytes.
    target=thumbv7em-none-eabihf rustflags=
    case "$board" in
    nucleo-f411re)
        flash=0x08040000 flash_length=255K ram=0x20008000 ram_length=60K
        tbf=cortex-m4.0x08040080.0x20008000 ;;
    raspberry-pi-pico-2)
        # The Cortex-M33 target. .cargo/config.toml gives it target-cpu=cortex-m33.
        flash=0x10040000 flash_length=511K ram=0x20008000 ram_length=484K
        tbf=cortex-m4.0x10040080.0x20008000 target=thumbv8m.main-none-eabihf ;;
    xiao-esp32c3)
        flash=0x42100000 flash_length=511K ram=0x3FCA0000 ram_length=248K
        tbf=rv32imc.0x42100080.0x3FCA0000 target=riscv32imc-unknown-none-elf ;;
    nrf52840-dk)
        flash=0x00040000 flash_length=255K ram=0x20010000 ram_length=124K
        tbf=cortex-m4.0x00040080.0x20010000 ;;
    nucleo-h753zi)
        # The Cortex-M7 has the double-precision FPv5-D16, so f64 runs on the FPU too.
        # RUSTFLAGS replaces the rustflags of .cargo/config.toml, so it repeats them.
        flash=0x08100000 flash_length=511K ram=0x20008000 ram_length=60K
        tbf=cortex-m7
        rustflags="-C relocation-model=static -C link-arg=-icf=all -C target-cpu=cortex-m7" ;;
    *)
        echo "build-tab.sh: no addresses for board $board" >&2
        exit 1 ;;
    esac
    if [ -n "$rustflags" ]; then
        export RUSTFLAGS="$rustflags"
    else
        unset RUSTFLAGS
    fi
    HILSHARE_BOARD=$board \
        LIBTOCK_LINKER_FLASH=$flash LIBTOCK_LINKER_FLASH_LENGTH=$flash_length \
        LIBTOCK_LINKER_RAM=$ram LIBTOCK_LINKER_RAM_LENGTH=$ram_length \
        cargo build --release --target "$target"
    cp "target/$target/release/$PACKAGE_NAME" "target/tab/$PACKAGE_NAME-$board.elf"
    set -- "$@" "target/tab/$PACKAGE_NAME-$board.elf,$tbf"
done
elf2tab --kernel-major 2 --kernel-minor 3 \
    --package-name "$PACKAGE_NAME" \
    --stack 16384 --minimum-footer-size 256 \
    --output-file "target/tab/$PACKAGE_NAME.tab" \
    "$@"
