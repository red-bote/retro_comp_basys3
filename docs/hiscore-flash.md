# High score saving in the configuration flash (spec)

Status: todo, next up (user, 2026-11-16). Design only, no HDL yet.

## 1. Scope

- High scores of the MiSTer-devel ports saved to the Basys 3 QSPI configuration flash
  and restored at start-up, with automatic saving on a timer.
- Ports: Zaxxon (first), DK Jr, Kangaroo, Naughty Boy (core with `hiscore.v`), Congo
  Bongo (`hs_*` ports, no `hiscore.v`: copy needed).
- Not supported: the Zaxxon flash sample build (`SAMPLES=flash`). Sound samples and
  high scores would share the flash, and a sector erase (up to 200 ms) during play
  would cut the sound. High scores are part of the block RAM build only.
- No manual save (user, 2026-11-16): the timer only.

## 2. MiSTer mechanism (reused)

`hiscore.v` (in the core) pauses the CPU and accesses game RAM through the core's
`hs_address`, `hs_data_in`, `hs_data_out`, `hs_write` ports. On MiSTer the ARM side
(HPS) talks to it over `ioctl`:

| ioctl index | Direction | Contents                                           |
|-------------|-----------|----------------------------------------------------|
| 3           | to core   | config from the MRA (`rom index="3"`)              |
| 4           | both      | save data, size from the MRA (`nvram index="4"`)   |

The config holds the score RAM ranges, the start/end check bytes and wait times.

- Restore: after the config and the save data are loaded, `hiscore.v` waits until the
  game has initialized its score RAM (start/end check bytes), then writes the saved
  data into it.
- Change detection (since 2021): `hiscore.v` keeps a copy of the last saved data. On
  `OSD_STATUS` (menu opened), with `autosave` high, it compares game RAM with the copy
  and requests an upload (`ioctl_upload_req`) only on a change.

Save sizes: Zaxxon and Super Zaxxon 129 bytes, Future Spy 60 bytes.

## 3. Basys 3 design

### 3a. Bridge module (`hiscore_flash`)

Replaces the HPS side of `ioctl`, shared by all ports:

1. Start-up: feeds the config (index 3) from a generated ROM, then reads the game's
   flash slot and, when valid, feeds the save data (index 4).
2. Timer: pulses `OSD_STATUS` every 10 to 30 s (generic), `autosave` tied high.
   `hiscore.v` compares and requests a save only on a change. CPU pause per check:
   well under 1 ms (about 129 bytes read).
3. Save: on `ioctl_upload_req`, receives the data (index 4 upload) into a buffer, then
   writes it to the flash in the background. The CPU is not paused during the flash
   write.

### 3b. Flash layout

- Region at the top of the flash, clear of the bitstream (below 0x1A0000) and of the
  Zaxxon samples (0x300000-0x3C369A): 0x3E0000-0x3FFFFF, 4 KB sectors.
- Two sectors per game, used alternately: a power loss between erase and program
  leaves the other sector valid.

| Field     | Size     | Contents                                         |
|-----------|----------|--------------------------------------------------|
| magic     | 4 bytes  | fixed value, an erased sector (0xFF) is invalid  |
| game ID   | 4 bytes  | port and set, data of another game is ignored    |
| sequence  | 4 bytes  | incremented per save, the higher valid one wins  |
| length    | 2 bytes  | save data length                                 |
| data      | length   | `hiscore.v` save data                            |
| CRC-32    | 4 bytes  | over the fields above                            |

- Slot assignment per port and set: a table in this spec when implemented.

### 3c. Flash access

- Commands: READ (0x03), WRITE ENABLE (0x06), SECTOR ERASE 4 KB (0x20, about 40 to
  200 ms), PAGE PROGRAM (0x02, 256 bytes), READ STATUS (0x05, busy poll).
- Clock to CCLK through `STARTUPE2` (one per design), data and chip select on the
  QSPI pins (`QspiDB`, `QspiCSn`), single SPI. Reuses the READ logic of
  `zaxxon_wave_flash.vhd`.
- Wear: 100,000 erase cycles per sector. Saves only on a change.
- Write protection: to verify that the status register block-protect bits are clear
  (openFPGALoader writes worked, user logic writes not yet tested).

### 3d. Per port

- Wrapper: `hiscore.v` and `hiscore_flash` instantiated, `hs_*` ports connected,
  `pause_cpu` to the core's pause input.
- `make roms`: config bytes from the MRA (`rom index="3"`) and the game ID into a
  generated package.
- `make erase-hiscores`: erases the high score region (as `erase-samples`, 0xFF
  file over 0x3E0000-0x3FFFFF).

## 4. Verification

- Simulation: bridge with a flash model (erase, program, status busy), restore and
  save sequences, power loss between erase and program.
- Hardware (user): enter a high score, wait for the timer, power cycle, score
  restored. Erase, power cycle, default scores.

## 5. Open items

- Timer period (10 to 30 s).
- Slot table.
