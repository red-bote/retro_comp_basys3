# Basys 3 development host: VirtualBox guest setup

Status: 2026-12-08. Scope: the Linux VirtualBox guest used for Vivado 2020.2 and Basys 3
(`xc7a35tcpg236-1`) work. Platform prerequisites and USB-JTAG guidance are in
[`README.md`](../README.md) section 2. This document records the host configuration and
the deviations needed to reproduce it.

## 1. Host and VM

| Item           | Value                                                          |
|----------------|----------------------------------------------------------------|
| Physical host  | Windows, Intel i7-8750H (6 cores, 12 threads), 48 GB RAM       |
| Hypervisor     | VirtualBox, one of two Vivado guests on the host               |
| Guest OS       | Xubuntu, installed as 22.04, upgraded to 26.04.1 LTS           |
| Guest kernel   | `7.0.0-29-generic`                                             |
| Guest Additions| 7.2.22 r175245                                                 |
| vCPU           | 2                                                              |
| RAM            | 15 GiB                                                         |
| Swap           | 4 GiB file, `/swap.img`, swappiness 60 (default)               |
| Disk           | 146 GiB root (`/dev/sda2`), 71 GiB used (2026-12-08)           |

Sizing notes:
- Vivado peak memory for `xc7a35t` synthesis and implementation is about 2 to 4 GB.
  RAM and swap above cover this. No swap or disk change is needed for this part.
- Both guests run builds concurrently. 6 physical cores across two guests gives at most
  3 vCPU per guest without overcommit.
- vCPU is held at 2 (user decision, 2026-12-08). Vivado `general.maxThreads` must match
  the vCPU count (section 3).

## 2. Guest OS configuration

### 2.1 Vivado 2020.2 library dependencies

Vivado 2020.2 links against ncurses 5 ABI libraries, which current Ubuntu releases do
not ship.

| Package       | State on this host                                              |
|---------------|-----------------------------------------------------------------|
| `libtinfo5`   | installed by hand, `6.3-2ubuntu0.2` (22.04 package, 2026-08-07) |
| `libncurses5` | installed by hand on 22.04, absent after the 26.04 upgrade      |

- Provides `/usr/lib/x86_64-linux-gnu/libtinfo.so.5`.
- On 22.04: `sudo apt install libtinfo5 libncurses5`.
- `libncurses5` not reinstalled on 26.04: Vivado 2020.2 has run without it (user
  decision, 2026-12-08). Reinstall the jammy `.deb` if a tool reports a missing
  `libncurses.so.5`.
- On 24.04 and later the packages are not in the archive. Install the 22.04 (jammy)
  `.deb` files with `sudo apt install ./<file>.deb`.

### 2.2 VirtualBox shared folder

- Host share `gneidermeier` is automounted at `/media/sf_gneidermeier`, owner
  `root:vboxsf`, mode `0770`.
- Access requires group membership: `sudo usermod -aG vboxsf xubuntu`, then log out
  and in. Without it, `ls` fails with `Permission denied`.
- Earlier workaround (shell history), not persistent across reboots:
  ```
  sudo mount -o remount -t vboxsf gneidermeier /media/sf_gneidermeier \
      -o uid=1000,gid=1000
  ```

### 2.3 USB-JTAG and UART

| Item                     | State                                                  |
|--------------------------|--------------------------------------------------------|
| udev rules               | `/etc/udev/rules.d/52-xilinx-digilent-usb.rules`,      |
|                          | `52-xilinx-ftdi-usb.rules`, `52-xilinx-pcusb.rules`    |
| UART group               | user in `dialout`                                      |
| Serial terminals         | `picocom`, `screen`                                    |
| `openFPGALoader`         | 0.13.1, apt package `openfpgaloader` (2026-12-08)      |
| USB autosuspend          | disabled, `usbcore.autosuspend=-1` (2026-12-08)        |
| VBox USB attach          | manual capture, VBox menu Devices, USB, entry `[0700]` |
| JTAG detect              | `xc7a35`, idcode `0x362d093` (2026-12-08)              |

- udev rules are installed by the Vivado script `install_drivers` (run as root) in
  `data/xicom/cable_drivers/lin64/install_script/install_drivers/` under the Vivado
  install directory.
- The board enumerates as `0403:6010` (FTDI FT2232H) only after it is attached to the
  guest. It is captured by hand after each power-on or replug.
- No permanent VBox USB filter, by decision (2026-12-08): the second Vivado guest on the
  same host may hold the board, and a filter in this guest would contend for it.
- `openFPGALoader --detect` without options opens the FT2232 but lists no device. Use
  the board or cable option:
  ```
  openFPGALoader -b basys3 --detect
  ```
- USB controller type, device filter (`0403:6010`) and autosuspend settings: see
  [`README.md`](../README.md) section 2, "USB-JTAG connection".

## 3. Vivado

| Item              | Value                                                       |
|-------------------|-------------------------------------------------------------|
| Install root      | `/tools/Xilinx` (Vivado, Vitis, Vitis_HLS 2020.2), 50 GiB   |
| Settings script   | `/tools/Xilinx/Vivado/2020.2/settings64.sh`                 |
| Desktop launcher  | `~/Desktop/Vivado.desktop`, working directory `/tmp`        |
| Init script       | `~/.Xilinx/Vivado/Vivado_init.tcl`                          |
| Board files       | `/tools/Xilinx/Vivado/2020.2/data/boards/board_files/basys3`|

- Launch from a terminal in the project directory, so that `vivado.jou` and `vivado.log`
  are written there:
  ```
  source /tools/Xilinx/Vivado/2020.2/settings64.sh
  vivado &
  ```
- `settings64.sh` is not sourced from `~/.bashrc`. `vivado` is not in `PATH` in a new
  shell.
- Thread count: `set_param general.maxThreads 2` in `Vivado_init.tcl`, matching the
  vCPU count (set 2026-12-08). Check with `get_param general.maxThreads`.
- Board files source: Digilent `vivado-boards`
  (<https://github.com/Digilent/vivado-boards>), copied from `new/board_files/`. Local
  clone: `~/tmp/vivado-boards`.
- The extracted installer (`Xilinx_Unified_2020.2_1118_1232`, 45 GiB) was removed on
  2026-12-08. Its source archive is on the host share,
  `/media/sf_gneidermeier/Downloads/Xilinx_Unified_2020.2_1118_1232.tar.gz`. The web
  installer is kept at `~/Downloads/Xilinx_Unified_2020.2_1118_1232_Lin64.bin`.
- Vitis and Vitis_HLS (11 GiB) are needed only for MicroBlaze software. Removal goes
  through the Xilinx installer, not `rm`.

## 4. Install steps

Reconstructed from `~/.bash_history` (436 lines, truncated: the initial Vivado
installation and the 22.04 to 26.04 upgrade are not recorded). Order as recorded.

1. Vivado cable drivers (udev rules):
   ```
   cd /tools/Xilinx/Vivado/2020.2/data/xicom/cable_drivers/lin64/install_script
   cd install_drivers
   sudo ./install_drivers
   ```
2. UART access: `sudo usermod xubuntu -aG dialout`.
3. Host packages:
   ```
   sudo apt-get install net-tools git meld geany picocom geany-plugin-vc \
       openssh-server dos2unix
   ```
4. Basys 3 board files:
   ```
   git clone https://github.com/Digilent/vivado-boards.git
   sudo cp -r vivado-boards/new/board_files/basys3/ \
       /tools/Xilinx/Vivado/2020.2/data/boards/board_files/
   ```
5. `libtinfo5` from the jammy security pool (copy kept in `~/Downloads/`):
   ```
   U=http://security.ubuntu.com/ubuntu/pool/universe/n/ncurses
   wget $U/libtinfo5_6.3-2ubuntu0.2_amd64.deb
   sudo apt install ./libtinfo5_6.3-2ubuntu0.2_amd64.deb
   ```
6. Installer archive extracted from the host share:
   `tar xvzfp /media/sf_gneidermeier/Downloads/Xilinx_Unified_2020.2_1118_1232.tar.gz`.
7. `openFPGALoader`: `sudo apt install openfpgaloader` (2026-12-08).
8. Vivado threads: `set_param general.maxThreads 2` in
   `~/.Xilinx/Vivado/Vivado_init.tcl` (2026-12-08).
9. Shared folder access: `sudo usermod -aG vboxsf xubuntu` (2026-12-08).
10. USB autosuspend off (2026-12-08), then reboot. Check:
    `cat /sys/module/usbcore/parameters/autosuspend` reports `-1`.
    ```
    sudo sed -i 's/^\(GRUB_CMDLINE_LINUX_DEFAULT=".*\)"$/\1 usbcore.autosuspend=-1"/' \
        /etc/default/grub
    sudo update-grub
    ```

Not found in history:
- `libncurses5` installation.
- History also records a run of the installer
  `FPGAs_AdaptiveSoCs_Unified_SDI_2025.1_0530_0145_Lin64.bin` from
  `/media/sf_gneidermeier/Downloads/`.
  No 2025.1 tree exists under `/tools/Xilinx`.

## 5. Open items

None (2026-12-08).
