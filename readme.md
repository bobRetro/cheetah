# Cheetah (Atari 2600 Supercharger Code Loader & WAV Builder)

Cheetah converts a **2K (2,048-byte)** or **4K (4,096-byte)** Atari 2600 ROM (`.bin`) into a **Starpath Supercharger** audio `.wav` file containing both the game and a 6502 cheat/memory-editor loader (`cheetah.s`). When loaded into the Supercharger, Cheetah boots first, lets the user enter 6-digit hex codes with the joystick to patch ROM bytes in Supercharger RAM, and then launches the game.

Original `makewav.c` and 6502 loader by Bob Colbert (public domain).

---

## Project Files

| File | Purpose |
| :--- | :--- |
| [cheetah.s](file:///e:/My%20Drive/Atari/Coding/Cheetah/cheetah.s) | 6502 assembly source for the Cheetah loader (`$fb00`–`$ffff`, 1,280 bytes / 5 pages). |
| [cheetah.i](file:///e:/My%20Drive/Atari/Coding/Cheetah/cheetah.i) | Auto-generated C header containing `unsigned int cheetah[5][256]` from `cheetah.bin`. |
| [cheetah.c](file:///e:/My%20Drive/Atari/Coding/Cheetah/cheetah.c) | C CLI tool that packs `cheetah` + the input `.bin` into a Supercharger `.wav`. |
| [Makefile](file:///e:/My%20Drive/Atari/Coding/Cheetah/Makefile) | Full build pipeline (`dasm` → `python` → `gcc`) and `exe`-only shorthand target. |

---

## Building

Requirements on Windows:
- **DASM** (`..\Dasm\dasm.exe` by default, override with `DASM=...`)
- **Python 3** (`python`)
- **MinGW-w64 GCC** (`gcc`) and **GNU Make** (`mingw32-make`)

```powershell
# Full build: assemble cheetah.s -> generate cheetah.i -> compile cheetah.exe
mingw32-make

# Rebuild only cheetah.exe using the existing cheetah.i
mingw32-make exe

# Remove cheetah.exe and cheetah.bin
mingw32-make clean
```

---

## Usage

```powershell
.\cheetah.exe <BINFILE> <WAVFILE> [s|f]
```

- `<BINFILE>`: Input Atari 2600 ROM (`2048` or `4096` bytes).
- `<WAVFILE>`: Output 44.1 kHz, 8-bit mono PCM `.wav` file.
- `s` / `f` *(optional)*: Standard speed (default) or `f` for fast-load waveforms.

---

## Supercharger Bank Mapping & Parameter Passing

The Starpath Supercharger has three 2K RAM banks (**Bank 1**, **Bank 2**, **Bank 3**) that can be mapped into the 6502 `$f000`–`$f7ff` and `$f800`–`$ffff` windows via the Supercharger control byte (`D4–D2` select the bank configuration, `D1` controls RAM write enable, `D0` controls ROM power/bankswitch lock).

### 1. How `cheetah.c` Assigns Banks

At startup, `cheetah.c` inspects the `.bin` size and sets `cheetah_page_count = sizeof(cheetah) / sizeof(cheetah[0])` (`5` pages = 1,280 bytes, placed at pages `3..7` of the loader's 2K bank, corresponding to `$fb00`–`$ffff`):

| ROM Size | Total Pages (`page_count`) | Cheetah Location | Game Location | Initial `control_byte` | Speed Word |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **2K** (`2048` B) | `13` (`5` + `8`) | Bank 2, pages `3`–`7` (`$fb00`–`$ffff`) | Bank 3, pages `0`–`7` (`$f000`–`$f7ff` during load) | `0x18` (Bank 3=`$f000`, Bank 2=`$f800`) | `0x01c1` |
| **4K** (`4096` B) | `21` (`5` + `16`) | Bank 1, pages `3`–`7` (`$fb00`–`$ffff`) | Bank 2, pages `0`–`7` + Bank 3, pages `0`–`7` | `0x08` (Bank 3=`$f000`, Bank 1=`$f800`) | `0x0242` |

### 2. Passing the 2K Address Parameter via `start_byte` (`$fe`)

When the Supercharger BIOS loads a `.wav` file, it stores the 16-bit start address from the `.wav` game header into zero-page RAM at `$fe`–`$ff` (low byte at `$fe`, high byte at `$ff`) and jumps to it.

`cheetah.c` uses the **low byte** of Cheetah's start address (`start_byte`, paired with high byte `0xfb`) to pass a 1-byte parameter into `cheetah.s`:

1. Before writing the `.wav` game header, `cheetah.c` reads the last page of the input ROM (`get_page(12)` for 2K, `get_page(20)` for 4K) and inspects `buffer[0xfd]`, which is the high byte of the ROM's reset vector (`$fffd` / `$f7fd`).
2. For a **2K ROM**:
   - If `buffer[0xfd] < 0xf8` (the ROM was assembled for `$f000`–`$f7ff`), `start_byte` is set to `0x01` (loader starts at `$fb01`).
   - Otherwise (`buffer[0xfd] >= 0xf8`, assembled for `$f800`–`$ffff`), `start_byte` remains `0x00` (loader starts at `$fb00`).
3. For a **4K ROM**, `start_byte` is `0x00` (loader starts at `$fb00`).
4. In [cheetah.s](file:///e:/My%20Drive/Atari/Coding/Cheetah/cheetah.s#L45-L58), `Init` begins with two `nop` instructions at `$fb00` and `$fb01`, so jumping to either `$fb00` or `$fb01` executes `Init` cleanly while `$fe` retains `start_byte`:
   - If `$fe == 0x00` (4K ROM, or 2K ROM targeting `$f800`): `Init` sets `BANKCFG = $1d` (Bank 2 = `$f000`, Bank 3 = `$f800`).
   - If `$fe != 0x00` (`0x01`, 2K ROM targeting `$f000`): `Init` sets `BANKCFG = $19` (Bank 3 = `$f000`, Bank 2 = `$f800`).

Notice that in both 2K cases, the 2K game resides in **Bank 3**, and `BANKCFG` determines whether Bank 3 is mapped to `$f000` (`$19`) or `$f800` (`$1d`) when the game is launched. For a 4K game, `$1d` maps Bank 2 (lower 2K) to `$f000` and Bank 3 (upper 2K) to `$f800`.

---

## WAV File Format & Encoding (`cheetah.c`)

1. **RIFF/WAVE Header (44 bytes):**
   - 8-bit unsigned mono PCM at `44,100` Hz (`0xac44`).
   - Chunk sizes at offsets `0x04` and `0x28` are backfilled after all audio samples are written.
2. **Bit Waveforms:**
   - **Standard (`s`):** `0` bit = `5 × 0x06` + `5 × 0xfc` (10 samples); `1` bit = `8 × 0x06` + `9 × 0xfc` (17 samples). Leader tone = `2,000` alternating `1`/`0` pairs.
   - **Fast (`f`):** `0` bit = `3 × 0x06` + `3 × 0xfc` (6 samples); `1` bit = `5 × 0x06` + `5 × 0xfc` (10 samples). Leader tone = `4,000` alternating `1`/`0` pairs.
   - An extra `0` bit immediately follows the leader tone (two consecutive `0` bits signal start of data).
3. **8-Byte Supercharger Game Header:**
   - `start_byte` (`0x00` or `0x01`)
   - `0xfb` (loader start high byte)
   - `control_byte` (`0x18` for 2K, `0x08` for 4K)
   - `page_count` (`13` for 2K, `21` for 4K)
   - Header checksum: `(0x55 - 0xfb - start_byte - control_byte - page_count - speed_low - speed_high) & 0xff` (all 8 bytes sum to `0x55` mod 256)
   - `0x00`
   - `speed_low`
   - `speed_high`
4. **Data Pages (`page = 0 .. page_count - 1`):**
   - Pages `0`–`4` are copied from `cheetah[0..4]`; remaining pages are read from the `.bin` via `get_page(page)`.
   - Each page is preceded by a 2-byte page header:
     - `block_byte = (bank_page << 2) | (bank_num - 1)` (`XXXPPPBB`: 3-bit page index `0..7`, 2-bit bank index `0..2`)
     - Page checksum: `(0x55 - block_byte - sum_of_256_bytes) & 0xff`
   - Followed by the 256 page bytes, after which `bank_page` increments and wraps at `8` into `bank_num + 1`.
5. **Trailer Tone:** `1,000` alternating `1`/`0` bit pairs.

---

## 6502 Loader Internals (`cheetah.s`)

### Display & Input UI
- **Initialization (`Init`, `WaitFire`):** Latches `BANKCFG`, sets `COLUMN = #$12` (initially pointing at `START`), waits for the fire button (`INPT4` bit 7) to be released, zeroes `KEYDELAY`, and calls `score` to clear the 6 code digits (`$90`–`$95`).
- **NTSC Kernel (`Start`, `loop6`):**
  - Scanline `$b0`: Draws the 6 hex digits using `code` + `drawit` (3-copy `NUSIZ0`/`NUSIZ1` with `VDELP0`/`VDELP1`), and positions the player-0 cursor block via `movit` + `cursor` (`COLUMN` `#$0c`–`#$11` = digits 0–5; `#$12` = `START`).
  - Scanline `$80`: Draws `START` (`start_gfx` at `$ff00`) when `COLUMN == #$12`.
  - Scanline `$50`: Draws the Cheetah logo (`title_gfx` at `$fd00`, 27 scanlines tall).
- **Joystick Controls (`SWCHA`):**
  - **Left / Right:** Moves `COLUMN` across `#$0c`–`#$12` with wraparound.
  - **Up / Down:** Increments (`+$10`) or decrements (`+$f0`) the upper nibble of `$90,x` (digits are stored in the upper nibble so each digit `$0x`–`$Fx` directly forms the low-byte offset into the `$fe00`–`$fef0` digit bitmap table). `KEYDELAY` repeats input every `16` (`#$10`) frames.

### 6-Digit Code Format & Memory Patching (`b7`, `bscode`)
When the fire button is pressed while `COLUMN` is on a hex digit (`$0c`–`$11`), `b7` packs the 6 nibbles from `$90`–`$95`:

```text
Digits:  [ D0  D1  D2 ]  [ D3  D4 ]  [ D5 ]
          \____  ____/    \__  __/     \/
           $f000 | addr    VALUE     REPS
           ($8f:$8e)       ($82)     ($83)
```

- **Address (`$8f:$8e`):** `$f000 + (D0 << 8) + (D1 << 4) + D2` (targets any byte in `$f000`–`$ffff`).
- **`VALUE` (`$82`):** `(D3 << 4) | D4` (byte value to write).
- **`REPS` (`$83`):** `D5` (writes `REPS + 1` consecutive bytes at `($8e),y` for `y = REPS` down to `0`).

Because the Supercharger RAM banks cannot be written directly from ROM space without enabling write mode, `b8` copies `bscode` (`$ff57`–`$ff78`) into zero-page RAM at `$00a0` and calls `jsr $00a0`:
1. Computes `(BANKCFG | $02) & $fe`, reads `$f000,x`, and writes `$fff8` to map the game banks with RAM writes enabled.
2. Loops `y = REPS` down to `0`, triggering the Supercharger write sequence (`lda $f000,x` with `x = VALUE`, then `lda ($8e),y`).
3. Switches Cheetah back in (`ldx $80`, `lda $f000,x`, `sta $fff8`) and returns to `WaitFire` with `COLUMN` reset to `#$0c`.

### Launching the Game (`m1`, `gocode`)
When the fire button is pressed with `COLUMN == #$12` (`START`), `m1` copies `gocode` (`$ff79`–`$ff8d`) to `$00a0` and jumps to `$00a0`:
1. Reads the game's reset vector from `$f7fc`–`$f7fd` (the end of Bank 3, which is currently mapped at `$f000`–`$f7ff`) into `$e0`–`$e1`.
2. Loads `BANKCFG` (`$1d` or `$19`), accesses `$f000,x` and writes `$fff8` to map the game into `$f000`/`$f800` and lock out further bankswitching.
3. Executes `jmp ($00e0)` to start the game.
