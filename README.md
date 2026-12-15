# Tokiwa OS | 常盤 オペレーティングシステム

A two-stage x86 real-mode system: a 512-byte boot sector that loads a kernel
from disk, and a 16-bit kernel that provides a text-mode shell over the BIOS.

## Files

| File         | Description                                              |
|--------------|----------------------------------------------------------|
| `boot.asm`   | Boot sector. Loaded by the BIOS at `0x7C00`.             |
| `kernel.asm` | Kernel shell. Loaded by the boot sector at `0x8000`.     |

Both are NASM source (`[BITS 16]`, `[ORG ...]`).

## Requirements

- NASM
- `dd` (to assemble the disk image)
- QEMU (or another x86 emulator) to run it

## Build

```sh
nasm -f bin boot.asm   -o boot.bin
nasm -f bin kernel.asm -o kernel.bin

# kernel.bin must be at most 8192 bytes
stat -c%s kernel.bin

dd if=/dev/zero of=tokiwa.img bs=512 count=17
dd if=boot.bin   of=tokiwa.img conv=notrunc
dd if=kernel.bin of=tokiwa.img bs=512 seek=1 conv=notrunc

# pad to a standard 1.44 MB floppy image
truncate -s 1474560 tokiwa.img
```

`kernel.bin` must not exceed `KERNEL_SECTORS * 512 = 8192` bytes. If it is
larger, the extra bytes are not loaded.

## Run

```sh
qemu-system-i386 -drive format=raw,file=tokiwa.img,if=floppy -boot a
```

The image is built with floppy-style CHS addressing (cylinder 0, head 0,
sector 2), so it is intended to be booted as a floppy image.

## Boot sequence

1. BIOS loads sector 1 (512 bytes) to `0x7C00` and jumps to it.
2. `boot.asm` zeroes `DS`, `ES`, `SS`, sets `SP = 0x7C00`, saves the BIOS
   boot drive number.
3. Sets BIOS video mode `0x0003` (80x25 text).
4. Calls `INT 13h` AH=`0x02` to read 16 sectors starting at cylinder 0,
   head 0, sector 2 into `0000:8000`.
5. On carry set, prints `Disk read error!` and halts. There is no retry.
6. Otherwise far-jumps to `0000:8000`.

## Memory layout

| Address               | Contents                                                         |
|-----------------------|------------------------------------------------------------------|
| `0x0000`-`0x03FF`     | BIOS interrupt vector table (untouched)                          |
| `0x7C00`-`0x7DFF`     | Boot sector; stack pointer is also set to `0x7C00` in both stages, so the stack grows downward from here |
| `0x8000`-`0x9FFF`     | Kernel, up to 8192 bytes                                         |
| end of kernel image   | `buffer` (80 bytes)                                              |

## Commands

| Command       | Behavior                                                      |
|---------------|---------------------------------------------------------------|
| `help`        | Prints the command list.                                      |
| `clear`       | Sets video mode `0x0003`, clearing the screen.                |
| `info`        | Prints OS name, architecture, execution mode, interface.      |
| `echo TEXT`   | Prints everything after `echo ` followed by a newline.        |
| `calc A + B`  | Evaluates an integer expression and prints the result.        |
| `halt`        | Executes `cli; hlt` and loops. Requires a reset to leave.     |

An empty line does nothing. Any other input prints
`Unknown command. Type help.`

`echo` and `calc` are prefix matches: the word must be followed by a space or
by end of line. Matching is exact for the other commands, and there is no
trimming of leading whitespace.

## Calculator

Syntax: `calc <number> <operator> <number>` — exactly as written in `buffer`,
with the operands at fixed positions relative to `calc `. Multiple spaces are
tolerated around the operands and operator.

- Operands are unsigned 16-bit decimal integers. A value above 65535 is
  rejected.
- `+`, `-`, `*`, `/` are supported.
- Subtraction produces an error if the result would be negative (`a < b`).
- Multiplication produces an error if the 32-bit product exceeds `0xFFFF`.
- Division by zero produces an error. The remainder is discarded.
- Output is unsigned decimal.
- Any text after the second operand is ignored.
- Any failure prints `Invalid calculation.`

## Input handling

Line input uses `INT 16h` AH=`0x00`:

- Enter (ASCII 13) terminates the line.
- Backspace (ASCII 8) deletes the previous character; it is ignored on an
  empty line.
- Characters below ASCII 32 other than the two above are ignored.
- Lines are limited to 78 characters; further characters are ignored.
- ASCII 127 (DEL) is not special-cased and is stored and echoed as a
  character.

There is no command history and no cursor movement beyond backspace.

## Scope and limitations

- 16-bit real mode only. The kernel does not leave real mode, install an IDT,
  or reprogram the PIC.
- All I/O goes through BIOS interrupts (`INT 10h`, `INT 16h`, `INT 13h`).
- No filesystem, no loader format, no relocation: the kernel is a flat binary
  at a fixed address.
- The kernel image is limited to 16 sectors.
- Disk read errors are fatal with no retry.
- The shell is a single blocking loop: read line, execute, repeat.
