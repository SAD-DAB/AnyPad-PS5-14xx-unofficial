# Unofficial Build Notice (`v0.9.5-beta-unofficial-14xx-1`)

> **UNOFFICIAL / Unsigned Rebuild.** This repository and release are **not** affiliated with or endorsed by `elmonomalva0` or the upstream AnyPad PS5 project.
> Upstream source code (`v0.9.5-beta`, commit `44b8312c9abaf4aaff03d0c74c62a4da010c0108`) is **completely unmodified** — only relinked against `ps5-payload-dev/sdk` commit `dfcd88c5b30c6afd60a8ee771e46fef23e6a6aa0` to add missing PS5 `14.xx` kernel offsets in `crt1.o`.

## Why This Rebuild Exists
The upstream `AnyPad-PS5-0.9.5-beta.elf` release stops at firmware `0x13600000` (`13.60`) in its linked `crt1.o`, so it cannot start on PS5 `14.xx` firmwares. Rebuilding unmodified `v0.9.5-beta` against `ps5-payload-dev/sdk` `dfcd88c` brings in the `14.00`, `14.10`, `14.20`, `14.22`, `14.23`, `14.40`, and `14.42` cases in `__kernel_init`.

No controller, Bluetooth, USB, virtual-pad, or UI source files were modified.

## Compatibility & Testing Status (Honest Report)

| Scope | Status | Notes |
|---|---|---|
| PS5 **`14.23`** (`raw 0x14230000`) + **Marvell/NXP (`1286:2059`)** + **Sony DualShock 4 v2 (`054c:09cc`)** | **Hardware-verified** | Media-row icon (`ANYP00001`, via install-all fallback) appeared and opened UI; web UI on port `8095` loaded; pairing, virtual DualSense binding (`-> 0`), menu navigation, and in-game gameplay worked. |
| PS5 `14.00`, `14.10`, `14.20`, `14.22`, `14.40`, `14.42` | **Compiled in `crt1.o`, NOT hardware-tested** | Verified present in `__kernel_init` via `llvm-objdump -d`; no real console test performed on those versions. |
| MediaTek BT chips | **NOT tested** | Not present on the test console. |
| Other controllers (DualSense, Xbox, Switch Pro, etc.) | **NOT tested** | Only Sony DualShock 4 v2 (`054c:09cc`) was tested. |
| Rest Mode / multi-controller / 2-user setups / FW `<= 13.60` | **NOT tested** | Keep the console's own DualSense **OFF** while pairing and use a second PS5 user when testing alongside another pad. |

**Observed log note (disclosed for transparency):**
During `14.23` testing, `scePadVirtualDeviceAddDevice` logged `slot 0: AddDevice 0x803b0006, block deadbeef deadbeef deadbeef deadbeef deadbeef deadbeef`. Kernel-log identification still matched one virtual device and `sceMbusBindDeviceWithUserId` returned `0`, with menu and in-game gameplay working normally.

## Binary Verification
- **File:** `AnyPad-PS5-0.9.5-beta-unofficial-sdk-dfcd88c.elf` (`577,848` bytes)
- **SHA-256:** `0ee5379d6dfce3b86b9a32ee9bdc6a2d37eb74fc7baf764587bb8f55bffe8c19`
- **Build ID (line 1 of `/data/anypad/anypad.log`):** `44b8312-unofficial-sdk-dfcd88c`
- **ELF checks:** `ELF64`, `DYN (PIE)`, `Entry point: 0x1be90` (`_start`), 4 program headers (`LOAD` x3 + `DYNAMIC`), identical `DT_NEEDED` list and `94`/`94` undefined dynamic symbols vs. stock `AnyPad-PS5-0.9.5-beta.elf`.
- **`__kernel_init` (`llvm-objdump -d`) verified comparisons:** `cmpl $0x14230000, %ebx`, `cmpl $0x14400000, %ebx`, `cmpl $0x14420000, %ebx` (plus `0x14000000`, `0x14100000`, `0x14200000`, `0x14220000`).

## Reproducible Build (Windows, No WSL2)
Built with **LLVM/Clang 23.1.2** (`x86_64-pc-windows-msvc`) and **`ps5-payload-dev/sdk` `dfcd88c`** (`ps5-payload-sdk.zip` SHA-256 `523c315edfd47edbd8d96c50f144cb056406182a14b0efd588a301384a958f77`).

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-ps5.ps1 `
    -SourceRoot . `
    -SdkRoot    "<path-to-ps5-payload-sdk>" `
    -LlvmBin    "<path-to-llvm\bin>"
```

Two Windows-specific notes handled in `build-ps5.ps1`:
1. Linking calls `ld.lld.exe` directly (using flags from `bin/prospero-lld` and `ldscripts/elf_x86_64.x`) because `win/prospero-lld.exe` breaks on paths containing spaces.
2. `crt1.o` is placed **after** the 25 compiled object files so `_start` / `e_entry` is non-zero (`0x1be90`).

On Linux/macOS with `ps5-payload-sdk` installed, standard `make ps5` works directly with `PS5_PAYLOAD_SDK` pointing at commit `dfcd88c`.

## Usage Notes
- Send via your existing ELF loader (port `9021`). Do **not** overwrite or replace your `14.23` ELF loader.
- Open `http://<PS5-IP>:8095/` or use the Media-tab launcher icon (`ANYP00001`).
- Keep the console's own DualSense turned **OFF** while pairing.
- Logs are written to `/data/anypad/anypad.log` and served live at `/api/live?from=0`.

## Credits & License (GPL-3.0-or-later)
- **AnyPad PS5 (`v0.9.5-beta`, `44b8312`):** `elmonomalva0` — <https://codeberg.org/elmonomalva0/Any-Pad-ps5> (`GPL-3.0-or-later`, see `LICENSE`)
- **PS5 Payload SDK (`dfcd88c`):** `john-tornblom` — <https://github.com/ps5-payload-dev/sdk>
- **PS5 `14.23` / `14.40` / `14.42` offsets in `crt/kernel.c`:** `EchoStretch` (`6dfb63e`, `d981b98`, `dfcd88c`)

The release attaches the complete corresponding source for both AnyPad PS5 (`AnyPad-PS5-0.9.5-beta-44b8312-source.tar.gz`) and `ps5-payload-dev/sdk` (`ps5-payload-sdk-dfcd88c-source.tar.gz`), along with `SHA256SUMS.txt`.
