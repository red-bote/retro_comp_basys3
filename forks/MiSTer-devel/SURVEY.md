# MiSTer-devel arcade cores: Basys 3 feasibility survey (spec)

Status: Tier 0 and Tier 1 approved, Tier 2 deferred (no Quartus install yet), class B
in scope with a separate list (user, 2026-11-30). Tier 1 and Tier 1b done, class A
shortlist proposed (section 7). C2, C5 and C8 not screened (section 7.4).

## 1. Goal

Classify every `MiSTer-devel/Arcade-*` repository by how far its core can be ported to
the Basys 3 with the existing fork tooling (`forks/SPEC.md`) and the shared shell
(`forks/shell/SPEC.md`). Output: one ranked table, candidates for the next ports. No
port work in this survey.

## 2. Scope

- 226 repositories (GitHub listing, 2026-11-30), 4 archived (AsteroidsDeluxe,
  LunarLander, Asteroids_old, Rygar): listed, not surveyed.
- 20 ported (`forks/MiSTer-devel/`), 11 more cloned locally (Asteroids, BattleZone,
  DECOCassette, DigDug, Galaga, Gaplus, PolePosition, QBert, SNK6502, TimePilot84,
  Xevious): re-checked with the same criteria, results from their specs reused.
- Non-arcade cores (consoles, computers) out of scope.

## 3. Target limits (xc7a35tcpg236-1)

| Resource          | Basys 3                  | Note                                    |
|-------------------|--------------------------|-----------------------------------------|
| Block RAM         | 50 x 36 Kb (1800 Kbit,   | ROMs, RAMs, scan doubler line buffers   |
|                   | 225 KB)                  | (shell uses some)                       |
| Distributed RAM   | about 400 Kbit           | from LUTs                               |
| LUTs / FFs        | 20800 / 41600            | Cyclone V ALM about 1.5-2 LUTs          |
| DSP48             | 90                       |                                         |
| External memory   | none (no SDRAM)          | QSPI flash 4 MB, read-only in play      |
|                   |                          | (Zaxxon samples precedent)              |
| Video out         | 12-bit VGA               | 4 bits per colour                       |
| Inputs            | keyboard, mouse (USB     | JXADC: one joystick, 2 buttons (CX78+)  |
|                   | HID), 5 buttons, 16 sw   |                                         |

## 4. Criteria per core

| Id | Criterion      | Source                               | Class                   |
|----|----------------|--------------------------------------|-------------------------|
| C1 | ROM bytes per  | MRA index 0 parts: size by CRC from  | fits BRAM / needs QSPI  |
|    | set            | `mame -listxml` (MAME 0.242), the    | / too large             |
|    |                | zips in `ROMDIR` as fallback         |                         |
| C2 | RAM bytes      | `dpram`/`spram`/`altsyncram` widths  | sum with C1 against     |
|    |                | and depths in `rtl/`                 | BRAM                    |
| C3 | External       | `sdram`, `ddram` instances in `rtl/` | none / ROM only /       |
|    | memory use     | and the `emu` top                    | runtime (framebuffer)   |
| C4 | Logic size     | CPU cores (T80, T65, MC6809, 68000,  | small / medium / large  |
|    |                | V30, SH2 ...), custom chips          |                         |
| C5 | Video          | resolution, colour depth,            | shell fit / changes     |
|    |                | orientation, framebuffer             |                         |
| C6 | Controls       | joystick count, buttons, trackball,  | keyboard+JXADC fit /    |
|    |                | spinner, analog, light gun           | adapter / no fit        |
| C7 | Sound          | DAC width, samples, YM chips         | fit / QSPI samples      |
| C8 | Clocks         | master clocks, logic-made clocks     | one MMCM fit / review   |

Result classes:

- A: fits BRAM, no external memory, standard controls. Port with the current recipe.
- B: fits with QSPI flash for ROM or samples, or one control adapter.
- C: needs a framebuffer or runtime external memory, or exceeds LUTs: not feasible on
  the xc7a35t.
- D: not decidable statically: Tier 2.

## 5. Method

- Tier 0, inventory (done, 2026-11-30): `gh repo list MiSTer-devel`, 226 rows.
- Tier 1, static screening, all non-archived repositories:
  - Shallow sparse clone (`survey_clone.sh`: no `.rbf`, no `sys/`, no images), in
    `~/tmp/mister_survey/` (not tracked, 1.5 GB). A first attempt with
    `--filter=blob:limit=1m` fetched the release binaries: about 2 min per repository.
  - Script `forks/tools/dev/survey_core.py <clone>`: C1 to C8 from MRAs and `rtl/`,
    one CSV row per core and set. Tracked so later surveys repeat it.
  - `make audit`-style checks reused where they apply (`audit_defaults.py <dir>`).
- Tier 2 (deferred, user 2026-11-30: no Quartus install), class D and borderline A/B
  only, on user approval per batch: Quartus
  analysis and synthesis of the MiSTer project (`make quartus`, Quartus 17.0) for ALM
  and memory-bit counts. Minutes per core: run one at a time, nice 19.
- Tier 3, ranking: class, then the user's interest. User selects the next ports.

## 6. Outputs

- `forks/MiSTer-devel/survey.csv`: one row per repository (C1 to C8, class, notes).
- Section 7 of this file: ranked summary table, findings, decisions.
- No ROM data in any output (sizes and CRCs only).

## 7. Results

### 7.1 Tier 1 run (2026-11-30)

- Tools: `forks/tools/dev/survey_clone.sh` (shallow sparse clones: no `.rbf`, no
  `sys/`, 1.5 GB, 8 min), `forks/tools/dev/survey_core.py` (screening, 13 s).
- Clones in `~/tmp/mister_survey/` (not tracked). 222 cloned, `Arcade-CV1k` empty.
  221 screened. ROM sizes: `mame -listxml` of MAME 0.242, then the zips in `ROMDIR`.
- Output `forks/MiSTer-devel/survey.csv`: one row per repository, sizes only.
- Thresholds: class A up to 160 KB ROM for the smallest set (DK Jr 160 KB fits, 39 of
  50 block RAM with samples), 160-200 KB as "tight". Class B up to 160 KB + 1800 KB
  free QSPI (4 MB flash, bitstream about 2.1 MB).
- Calibration: all 20 ported cores classify A. MiSTer SDRAM use alone does not move
  a core out of A (Moon Patrol, Scramble, Zaxxon hold their ROMs in SDRAM on MiSTer,
  block RAM on the Basys 3).
- Corrections during the run: DDRAM and framebuffer connections of the display
  options (`screen_rotate`, `artwork`) excluded. Vector cores as D (their own
  framebuffer). Laserdisc games set to C by review (`OVERRIDES`).
- First pass on MRA sums (A 108, B 22, C 50, D 41) replaced by Tier 1b (7.2).

### 7.2 Tier 1b: MAME region sizes (user, 2026-11-30)

- MRA sums include fill parts: 10-Yard Fight MRA 642 KB, MAME 129 KB. ROM size per
  set now from the MAME machine, by region group: program, graphics (incl. PROMs),
  sound data, other. 208 cores sized from MAME, 6 from the MRA.
- MAME ROM sets have no samples: the MRA size (`mra_kb`) shows them. DK Jr: MAME 45
  KB, MRA 160 KB with the samples of the port.
- Graphics ROMs are read per pixel at video rate and stay in block RAM. Program and
  sound ROMs can move to the QSPI flash: one random read costs about 20 flash clocks
  (command, address, dummy cycles), roughly 0.4 us at 50 MHz. A CPU at 3-6 MHz with
  a small block RAM cache, or ADPCM samples, are within reach.
- Class B: graphics up to 150 KB in block RAM, the rest in QSPI. Larger graphics:
  C. No port has run CPU code from QSPI yet. Zaxxon `SAMPLES=flash` streams samples.

| Class | Count | Meaning                                                      |
|-------|-------|--------------------------------------------------------------|
| A     | 114   | ROMs fit block RAM (20 ported, 4 tight)                      |
| B     | 5     | graphics in block RAM, program/sound ROMs in QSPI            |
| C     | 57    | ROMs above 2 MB 40, graphics above block RAM 13, framebuffer |
|       |       | 3, laserdisc 1                                               |
| D     | 45    | 68000-class logic 27, vector display 11, no MRA or unknown   |
|       |       | ROM size 7                                                   |

Class B, smallest set per core. RAMs not counted.

Sizes in KB.

| Core          | Set      | Total | Program | Graphics | CPUs          | Sound          |
|---------------|----------|-------|---------|----------|---------------|----------------|
| SlapFight     | tigerhb1 | 201   | 56      | 145      | Z80 x2, MCU   | AY             |
| TNKIII        | tnk3     | 219   | 128     | 91       | Z80 x3        | OPL            |
| SNK_TripleZ80 | aso      | 283   | 144     | 139      | Z80 x3        | OPL            |
| Joust2        | joust2   | 285   | 140     | 145      | 6809 x2, 6800 | YM2151, speech |
| Athena        | athena   | 291   | 144     | 147      | Z80 x3        | OPL            |

- Graphics at 139-147 KB use most of the block RAM: the core RAMs and the shell need
  the rest. Only TNKIII (91 KB) leaves a clear margin.
- The SNK cores (TNKIII, ASO, Athena) run three Z80s from the program ROMs: three
  QSPI clients. Joust2 has two program CPUs (main 132 KB banked, sound board 96 KB).
- Cores that were B on MRA sums are A on MAME sizes: Kyugo (gyrodine 117 KB), MCR3
  (journey 136 KB), Irem M62 (ldrun 98 KB), 10-Yard Fight (129 KB), Sega VCO (turbo
  154 KB). Others moved to C (graphics above 150 KB): City Connection, Solomon's Key,
  Ring King, Galivan, Kick and Run, Express Raider, Psychic 5, Tecmo, Ikari Warriors,
  Jackal, Xain'd Sleena, V-Ball.

### 7.3 Class A shortlist (agent proposal, 2026-11-30, for user selection)

94 unported class A cores. Ranked by reuse of parts proven in the ports (CPU, sound,
controls on keyboard, JXADC and mouse). The order does not include game interest.

| Rank | Core           | Set      | ROM KB | Reuse                                 |
|------|----------------|----------|--------|---------------------------------------|
| 1    | CrystalCastles | ccastles | 57     | 6502, POKEY, trackball on the mouse   |
|      |                |          |        | (Missile Command, Centipede)          |
|      |                |          |        | Ported (hardware pass, 2026-12-01)    |
| 2    | DigDug         | digdug   | 55     | Namco Z80 x3, cloned locally          |
|      |                |          |        | Ported (hardware pass, 2026-12-01):   |
|      |                |          |        | TV80, not T80                         |
| 3    | Galaga         | galagamw | 37     | Namco Z80 x3, samples                 |
|      |                |          |        | Ported (hardware pass, 2026-12-01):   |
|      |                |          |        | darfpga VHDL, T80, no samples         |
| 4    | Xevious        | sxevious | 87     | Namco Z80 x3, samples, cloned locally |
|      |                |          |        | Ported (hardware pass, 2026-12-04)    |
| 5    | Gaplus         | gaplus   | 98     | 6809 (Druaga), cloned locally         |
|      |                |          |        | Ported (hardware pass, 2026-12-11,    |
|      |                |          |        | rebuild 2026-12-15): gaplus, galaga3  |
| 6    | TimePilot84    | tp84     | 97     | Time Pilot family, audit fix known    |
|      |                |          |        | Ported (hardware pass, 2026-12-13):   |
|      |                |          |        | repo Arcade-TimePilot84_MISTer        |
| 7    | Gyruss         | gyruss   | 93     | Konami, AY (Time Pilot sound)         |
|      |                |          |        | Ported (hardware pass, 2026-12-13):   |
|      |                |          |        | KONAMI-1 6809, i8039, 5 AY            |
| 8    | DonkeyKong3    | dkong3   | 73     | DK family                             |
|      |                |          |        | Ported (hardware pass, 2026-12-14):   |
|      |                |          |        | 3 clocks, 2A03 sound                  |
| 9    | MarioBros      | mario    | 65     | DK family, 8048 sound, samples (MRA   |
|      |                |          |        | 80 KB)                                |
|      |                |          |        | Ported (hardware pass, 2026-12-14)    |
| 10   | BurningRubber  | brubber  | 52     | BurgerTime family, 6502, AY           |
|      |                |          |        | Ported (hardware pass, 2026-12-14)    |
| 11   | MrDo           | mrdo     | 56     | Z80, SN76489                          |
|      |                |          |        | Ported (hardware pass, 2026-12-14):   |
|      |                |          |        | core split, derived clocks            |
| 12   | LadyBug        | cavenger | 36     | Z80, SN76489                          |
|      |                |          |        | Ported (hardware pass, 2026-12-14):   |
|      |                |          |        | four sets, CX78+ pad                  |
| 13   | Galaxian       | galaxian | 14     | Galaxian family, 17 sets              |
|      |                |          |        | Ported (hardware pass, 2026-12-15):   |
|      |                |          |        | galaxian, mooncrgx; 15 sets untested  |
| 14   | BombJack       | bombjack | 112    | Z80, AY                               |
|      |                |          |        | Ported (hardware pass, 2026-12-15)    |
| 15   | IremM62        | ldrun    | 98     | Z80, AY, new MSM5205 ADPCM, 11 sets   |
|      |                |          |        | Ported (hardware pass, 2026-12-16):   |
|      |                |          |        | ldrun, ldrun2 (49 of 50 block RAM)    |
| 16   | ATetris        | atetris  | 128    | 6502, POKEY                           |
|      |                |          |        | Ported (hardware pass, 2026-12-15)    |
| 17   | RushnAttack    | gberet   | 129    | Konami Z80, SN76489                   |
|      |                |          |        | Ported (hardware pass, 2026-12-15):   |
|      |                |          |        | gberet; rushatck, mrgoemon not built  |

- Outside the shortlist (by ROM size and reuse, user selection 2026-12-15): RallyX
  (`nrallyx`, 21 KB, Z80, Namco wave sound): Ported (hardware pass, 2026-12-15).
  Bosconian (`bosco`, 55 KB, Namco Z80 x3, Galaga board): Ported (hardware pass,
  2026-12-15). ZigZag (`zigzagb`, 24 KB, Z80, AY, Galaxian model): Ported
  (hardware pass, 2026-12-16). TraverseUSA (`travrusa`, 89 KB, Z80, 6803,
  2 AY, MSM5205): Ported (hardware pass, 2026-12-16; 50 Hz, see its spec 3d).
  Tutankham (`tutankhm`, 68 KB, 6809, Time Pilot sound board): Ported (hardware
  pass, 2026-12-16). Juno First (`junofrst`, 104 KB, KONAMI-1 6809, Z80, AY,
  i8039): Ported (hardware pass, 2026-12-16). CrazyKong (`ckong`, 49 KB, Z80, AY,
  samples, Bagman family): Ported (hardware pass, 2026-12-16).
  SilverLand (`silvland`, 36 KB, Z80, AY, Crazy Climber core): Ported (hardware
  pass, 2026-12-16). Frenzy (`frenzy`, 24 KB, Z80, speech, Berzerk core): Ported
  (hardware pass, 2026-12-16). TropicalAngel (`troangel`, 113 KB, Z80, 6803,
  2 AY, MSM5205): Ported (hardware pass, 2026-12-16; newtangl not built).
  MrJong (`mrjong`, 40 KB, Z80, 2 x SN76489, Verilog): Ported (hardware pass,
  2026-12-16).
  10YardFight (`10yard`, 129 KB, Z80, 6803, 2 AY, 2 MSM5205, Irem M62 base):
  Ported (hardware pass, 2026-12-16; 10yardj, 10yard85, vs10yard generated, not
  built).
  Pleiads (`pleiads`, 25 KB, 8085, Phoenix core): Ported (hardware pass,
  2026-12-16).
  Kyugo (`gyrodine`, 117 KB, Z80 x2, 2 AY, RodimusFVC SystemVerilog): Ported
  (hardware pass, 2026-12-17: gyrodine, buzzard; gyrodinet generated, not built).
  Phoenix (`phoenix`, 25 KB, 8085, Pleiads core, newer): Ported (hardware pass,
  2026-12-17: phoenix, pleiads).
  Chameleon (`chameleo`, 61 KB, 2 x 6502, 2 x SN76489, frame buffer): Ported
  (hardware pass, 2026-12-17).
  RiverPatrol (`rpatroln`, 32 KB, Z80, AY, Crazy Climber core): Ported (hardware
  pass, 2026-12-17).
  NinjaKun (`ninjakun`, 128 KB image, 2 x Z80, 2 AY, Verilog): Ported (hardware
  pass, 2026-12-17; ninjakun, nova2001, raiders5; CX78+).
  BluePrint (`blueprnt`, 52 KB, Z80 x2, 2 AY, RodimusFVC SystemVerilog): Ported
  (hardware pass, 2026-12-17: blueprnt, saturnzi, grasspin; blueprntj not built).
  PenguinKunWars (`pkunwar`, 104 KB, Z80, 2 AY, NinjaKun family): Ported
  (hardware pass, 2026-12-17).
  BankPanic (`bankp`, 129 KB image, Z80 (TV80), 3 x SN76489, Pierco): Ported
  (base port, 2026-12-18; CX78+; clock enables checked by xsim against upstream;
  hardware pass, 2026-12-23).
  Vastar (`moguchan` default, 81 KB, Z80 x2, 2 AY, RodimusFVC SystemVerilog, 18 sets
  on five boards): Ported (base port, 2026-12-18; hardware pass, 2026-12-20).
  Exerion (`exeriont`, 88 KB, Z80 x2, 2 AY, Anton Gale gate-level Verilog, derived
  clocks rewritten to clock enables): Ported (base port, 2026-12-21; hardware pass,
  2026-12-22).
  Sonson (`sonson`, 121 KB, 6809 x2, 2 AY, PACE VHDL, mc6809is on clock enables):
  Ported (base port, 2026-12-22; sonson, sonsonj; hardware pass, 2026-12-23, sets not
  stated). Two players simultaneous: player 2 idle (controls not covered).
  Freeze (`freeze`, 52 KB, Z80 x2 (TV80), AY, Pierco): base port (2026-12-23;
  freeze, jack, tripool; CX78+), hardware pass (all three sets; user, 2026-12-23).
  PolyPlay (`polyplay`, 36 KB, Z80 (T80), CTC, PIO, VHDL): Ported (hardware
  pass, 2026-12-23; 50 Hz frame, 60 Hz on sw12).
  CrazyBalloon (`crbaloon`, 16 KB, Z80 (T80), samples, VHDL): Ported (hardware
  pass, 2026-12-24; clock enables, frame buffer for the orientation).
  Arabian (`arabian`, 66 KB, Z80, MB8841, AY, SystemVerilog): ported,
  hardware pass (user, 2026-12-24).
  Performan (`perfrman`, 89 KB, Z80 x2, 2 AY, Anton Gale gate-level Verilog, derived
  clocks): ported, hardware pass (user, 2026-12-25).
  ChampionBaseball (`talbot`, Z80 x2, ALPHA-8201 MCU, 1 or 4 AY, RodimusFVC
  SystemVerilog): port written (2026-12-25), not built.
- Repository names follow the GitHub spelling, e.g. `Arcade-TimePilot84_MISTer`: the
  metadata and fork tree directories use it (`env.sh` derives `META` from the remote
  URL).
- Controls not covered yet: dual joysticks (Crazy Climber), light gun (Turkey Shoot),
  paddles (Pong, Breakout, Super Breakout: `docs/cx30-paddle.md`), spinners on the
  mouse (Arkanoid, MCR1/2, Sega System 1 and G80, Q*bert family).
- Galaxian: the script's smallest set (mrdonight, 1.5 KB) is not in MAME 0.242 and is
  sized from an incomplete MRA. MAME: galaxian 14 KB, Moon Cresta and Uniwars 24 KB.

### 7.4 Limits of Tier 1

- RAM sizes not counted: ROM size only, with a margin.
- CPU and sound detection by file and module names: libraries in the repository
  (e.g. jtframe) list CPUs the core does not use. Example: ActFancer.
- Logic size not measured (Tier 2, Quartus, deferred).
- Controls column: spinner, paddle, analog, gun, mouse found in the top.

### 7.5 Remaining ports and romsets (user, 2026-12-29)

Class A and B cores without port metadata: 47 class A, 5 class B, marked (B). 67 of the
114 class A cores have metadata. Counts and tables as of the morning of 2026-12-29, the
ports attempted after that are listed first and removed from the tables.

Ports attempted (agent, 2026-12-29), hardware tests by the user (2026-12-30):

| Core             | Sets built           | Result                                          |
|------------------|----------------------|-------------------------------------------------|
| ChampionBaseball | `talbot`, `champbas` | built, works on hardware (user)                 |
| TankBattalion    | `tankbatt`           | built, works on hardware (user)                 |
| SuprLoco         | `suprloco`           | built, works on hardware (user)                 |
| Popeye           | `popeye`, `skyskipr` | built, work on hardware (user)                  |
| Finalizer        | `finalizr`           | built, works on hardware (user)                 |
| MysticMarathon   | `mysticm`            | built, works on hardware (user)                 |
| Jailbreak        | `jailbrek`           | built, works on hardware (user)                 |
| Inferno          | `inferno`            | built, works on hardware (user)                 |

- Smallest set, size (KB) and controls: `survey.csv`. Controls are found by name
  matching, not confirmed (section 7.4). Tight: ROMs near the block RAM limit.
- Romsets: MRA part CRCs (MiSTer-devel HEAD, 2026-12-29) against the zips the MRA names,
  in the local `ROMDIR`. Complete: every CRC found. A zip with other file revisions counts
  as incomplete.

Romset complete for at least one set:

| Core              | Smallest   | KB  | Controls      | Complete sets                                    |
|-------------------|------------|-----|---------------|--------------------------------------------------|
| Astrocade         | seawolf2   | 8   | paddle        | seawolf2, ebases, gorf, robby                    |
| CosmicGuerilla    | cosmicg    | 9   | mouse         | cosmicg                                          |
| SpaceInvaders     | maze       | 4   | gun, mouse    | 30 of 110, e.g. invaders, lrescue, ballbomb      |
| Cosmic            | cosmica    | 16  | mouse         | cosmica, devzone, magspot, nomnlnd               |
| SegaVICZ80        | pulsar     | 16  | none          | 11 of 25, e.g. pulsar, carnival, headon, invinco |
| Qix               | slither    | 22  | spinner       | 9 of 17, e.g. qix, kram, complexx, sdungeon      |
| SNK6502           | sasuke     | 26  | analog        | sasuke, satansat, pballoon, nibblero             |
| SegaG80V          | elim2a     | 29  | spinner       | elim2, elim4, spacfury                           |
| DECOCassette      | ctsttape   | 38  | analog        | 23 of 59, e.g. cbtime, cburnrub, chwy            |
| CrazyClimber      | cclimber   | 40  | dual joystick | cclimber                                         |
| QBert             | reactor    | 52  | spinner       | 8 of 9, e.g. qbert, mplanets, reactor, krull     |
| TaitoSystemSJ     | alpine     | 52  | none          | 8 of 26, e.g. alpine, junglek, elevatora         |
| UPLFramebuffer    | nova2001   | 60  | none          | nova2001, ninjakun, raiders5 (NinjaKun port)     |
| PolePosition      | poleposa1n | 76  | wheel, pedal  | polepos2, poleposj                               |
| MCR1              | kick       | 80  | spinner       | kick, solarfox                                   |
| MCR2              | twotigerc  | 92  | spinner       | tron, shollow, domino, kroozr                    |
| SEGASYS1          | flicky     | 120 | spinner       | 8 of 18, e.g. flicky, pitfall2, myhero           |
| MCR3              | journey    | 136 | spinner       | journey, dotron                                  |
| SegaVCO           | turbo      | 154 | spinner       | buckrogn                                         |
| PinballAction     | pbaction   | 160 | none          | pbaction                                         |
| ScooterShooter    | scotrsht   | 161 | none, tight   | scotrsht                                         |
| SNK_TripleZ80 (B) | aso        | 283 | none          | aso, alphamis, arian                             |

Romset needed:

| Core           | Smallest | KB  | Controls       | Romsets needed (.zip)                         |
|----------------|----------|-----|----------------|-----------------------------------------------|
| Blockade       | blockade | 3   | none           | `blockade`, `comotion`, `hustle`              |
| Dominos        | dominos  | 5   | none           | `dominos`                                     |
| CanyonBomber   | canyon   | 6   | none           | `canyon`                                      |
| SuperBreakout  | sbrkout  | 7   | paddle         | `sbrkout`                                     |
| Sprint1        | sprint1  | 10  | none           | `sprint1`                                     |
| Sprint2        | sprint2  | 10  | none           | `sprint2`, `sprint1`                          |
| Subs           | subs     | 11  | none           | `subs`                                        |
| Exidy2         | targ     | 11  | none           | `targ`, `venture`, `spectar`                  |
| Ultratank      | ultratnk | 14  | none           | `ultratnk`                                    |
| DottoriKun     | dotrikun | 16  | none           | `dotrikun`                                    |
| TIAMC1         | bilyard  | 56  | paddle         | `bilyard`, `gorodki`, `konek`, `kot`          |
| TurkeyShoot    | tshoot   | 157 | gun            | `tshoot`                                      |
| StarForce      | baluba   | 160 | none, tight    | `starforc` or `baluba`                        |
| Arkanoid       | arkanoid | 170 | spinner, tight | `arkanoid`                                    |
| IronHorse      | ironhors | 193 | none, tight    | `ironhors`                                    |
| SlapFight (B)  | tigerhb1 | 201 | none           | `tigerh`, `tigerhb2` or `alcon`, `slapfighb1` |
| TNKIII (B)     | tnk3     | 219 | none           | `tnk3`                                        |
| Joust2 (B)     | joust2   | 285 | none           | `joust2`                                      |
| Athena (B)     | athena   | 291 | analog         | `athena`                                      |

- Exidy2: `mtrap` and `pepper2` need `targ.zip`, `hardhat` needs `venture.zip`.
- Blockade: the MRAs have no CRCs, parts are found by name. The local `blasto.zip` has
  other file names than the MRA, contents not checked.
- No romset (no ROM parts in the MRA): Breakout, Pong, ComputerSpace, SpaceRace.

No order is proposed for the remaining cores.
