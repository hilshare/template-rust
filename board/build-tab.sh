#!/bin/sh
# Builds this app one time for each board, and packages the five TBFs as target/tab/my-app.tab:
# cortex-m4 for the Nucleo-F411RE, cortex-m4.0x10040080.0x20008000 for the Raspberry Pi Pico 2,
# rv32imc.0x42100080.0x3FCA0000 for the XIAO ESP32-C3, cortex-m4.0x00040080.0x20010000 for the
# nRF52840-DK and cortex-m7 for the Nucleo-H753ZI. The ELF of each board is
# target/tab/my-app-<board>.elf. elf2tab 0.13.0 is necessary.
# `--kernel-minor 3`: the Tock release-2.3.0 kernel reports version 2.3, and its loader skips
# an app that requires a later version.
set -eu
cd "$(dirname "$0")"
mkdir -p target/tab
# The addresses of [env] in .cargo/config.toml.
HILSHARE_BOARD=nucleo-f411re cargo build --release
cp target/thumbv7em-none-eabi/release/my-app target/tab/my-app-nucleo-f411re.elf
# The fixed addresses of the Pico 2 kernel: app flash from 0x10040000 (with the TBF header) and
# app RAM from 0x20008000. The environment overrides [env].
HILSHARE_BOARD=raspberry-pi-pico-2 \
    LIBTOCK_LINKER_FLASH=0x10040000 LIBTOCK_LINKER_FLASH_LENGTH=511K \
    LIBTOCK_LINKER_RAM=0x20008000 LIBTOCK_LINKER_RAM_LENGTH=484K \
    cargo build --release
cp target/thumbv7em-none-eabi/release/my-app target/tab/my-app-raspberry-pi-pico-2.elf
# The fixed addresses of the XIAO kernel: app flash from 0x42100000 (with the TBF header) and app
# RAM from 0x3FCA0000.
HILSHARE_BOARD=xiao-esp32c3 \
    LIBTOCK_LINKER_FLASH=0x42100000 LIBTOCK_LINKER_FLASH_LENGTH=511K \
    LIBTOCK_LINKER_RAM=0x3FCA0000 LIBTOCK_LINKER_RAM_LENGTH=248K \
    cargo build --release --target riscv32imc-unknown-none-elf
cp target/riscv32imc-unknown-none-elf/release/my-app target/tab/my-app-xiao-esp32c3.elf
# The fixed addresses of the nRF52840-DK kernel: app flash from 0x00040000 (with the TBF header)
# and app RAM from 0x20010000.
HILSHARE_BOARD=nrf52840-dk \
    LIBTOCK_LINKER_FLASH=0x00040000 LIBTOCK_LINKER_FLASH_LENGTH=255K \
    LIBTOCK_LINKER_RAM=0x20010000 LIBTOCK_LINKER_RAM_LENGTH=60K \
    cargo build --release
cp target/thumbv7em-none-eabi/release/my-app target/tab/my-app-nrf52840-dk.elf
# The fixed addresses of the Nucleo-H753ZI kernel: app flash from 0x08100000 (with the TBF
# header) and app RAM from 0x20008000.
HILSHARE_BOARD=nucleo-h753zi \
    LIBTOCK_LINKER_FLASH=0x08100000 LIBTOCK_LINKER_FLASH_LENGTH=511K \
    LIBTOCK_LINKER_RAM=0x20008000 LIBTOCK_LINKER_RAM_LENGTH=60K \
    cargo build --release
cp target/thumbv7em-none-eabi/release/my-app target/tab/my-app-nucleo-h753zi.elf
elf2tab --kernel-major 2 --kernel-minor 3 \
    --package-name my-app \
    --stack 16384 --minimum-footer-size 256 \
    --output-file target/tab/my-app.tab \
    "target/tab/my-app-nucleo-f411re.elf,cortex-m4" \
    "target/tab/my-app-raspberry-pi-pico-2.elf,cortex-m4.0x10040080.0x20008000" \
    "target/tab/my-app-xiao-esp32c3.elf,rv32imc.0x42100080.0x3FCA0000" \
    "target/tab/my-app-nrf52840-dk.elf,cortex-m4.0x00040080.0x20010000" \
    "target/tab/my-app-nucleo-h753zi.elf,cortex-m7"
