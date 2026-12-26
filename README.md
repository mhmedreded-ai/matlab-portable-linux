# MATLAB Portable Linux Launcher (Wine)

A lightweight, zero-copy launcher script (`run-matlab.sh`) for running an existing Windows MATLAB installation (tested with R2022b) on Linux via Wine — no installer or manual Wine prefix setup required.

## Prerequisites

Install Wine (`wine-staging` recommended):

- **Arch Linux:** `sudo pacman -S wine-staging`
- **Fedora:** `sudo dnf install wine`
- **Ubuntu / Debian:** `sudo dpkg --add-architecture i386 && sudo apt update && sudo apt install wine64`

Optional: `python3` (for pre-seeding `.mlsettings` on first run; standard library only).

## Supported Folder Layouts

Place `run-matlab.sh` alongside your existing Windows `MATLAB` / `R2022b` directory using any of these layouts:

```text
# Layout 1
./run-matlab.sh
./R2022b/bin/win64/MATLAB.exe

# Layout 2
./run-matlab.sh
./MATLAB/R2022b/bin/win64/MATLAB.exe

# Layout 3 (placed inside R2022b/)
./run-matlab.sh
./bin/win64/MATLAB.exe
```

## Existing Wine Prefix Mode (Zero-Copy Dual-Boot)

If you already have a working Wine prefix (for example, on a shared Arch/Linux partition mounted at `/mnt/arch`), symlink it to `~/Games/matlab-prefix` or pass `MATLAB_PREFIX`:

```bash
# Example: zero-copy symlink to an auto-mounted Arch partition
ln -sfn /mnt/arch/home/myarch/Games/matlab-prefix ~/Games/matlab-prefix
./run-matlab.sh

# Or override explicitly
MATLAB_PREFIX=/path/to/matlab-prefix ./run-matlab.sh
```

In existing-prefix mode, `run-matlab.sh` detects `drive_c/Program Files/MATLAB/*/bin/win64/MATLAB.exe`, skips `wineboot -u` to preserve the existing `system.reg` and other users' data, avoids creating self-referential symlinks over the MATLAB folder, and seeds preferences once per Linux user via `.portable-initialized-$USER`.

## Quick Start

```bash
chmod +x run-matlab.sh
./run-matlab.sh
```

## What It Configures Automatically

- **Self-contained prefix (`.wine-matlab`):** Created next to `run-matlab.sh` on first launch and symlinked to your MATLAB folder without copying the 30+ GB installation.
- **Crisp fonts offline:** Enables Windows ClearType RGB smoothing (`FontSmoothing=2`, `FontSmoothingType=2`, `FontSmoothingOrientation=1`), links host TrueType fonts from `/usr/share/fonts`, and enables Java Swing anti-aliasing (`-Dawt.useSystemAAFontSettings=on -Dswing.aatext=true -Dsun.java2d.d3d=false`).
- **Auto GPU detection:** Uses NVIDIA PRIME offload + NVIDIA EGL ICD (`/usr/share/glvnd/egl_vendor.d/10_nvidia.json`) when present to avoid Mesa DRI2 stalls, and falls back to Mesa/Intel/AMD OpenGL otherwise.
- **Low-overhead Wine & CEF:** Enables `WINENTSYNC=1`, `WINEFSYNC=1`, `WINEESYNC=1`, `WINEDEBUG="${WINEDEBUG:--all}"`, and CPU compositing for `MATLABWebUI.exe` (`cefdisablegpu=1`, `MW_CEF_ARGS`) with automatic HiDPI monitor scale detection (`hyprctl monitors -j` or `MATLAB_SCALE`) while keeping `-nosoftwareopengl` for hardware-accelerated 3D figures.
- **Clean shutdown:** Forwards `INT`/`TERM` to `wine` and waits on `wineserver -w` (with a timeout fallback on forced termination) so no orphaned `wineserver` or `winedevice.exe` processes remain after exit.
- **Pre-seeded preferences:** Sets `JavaMemHeapMax=I2048` (2048 MB), disables Current Folder Source Control polling and CEIP telemetry, disables upgrade popups, and starts in `~/Projects/matlab-work` so MATLAB does not index dotfiles in `$HOME`.

## Options & Troubleshooting

- Pass any standard MATLAB flags directly, e.g.:
  - `./run-matlab.sh -softwareopengl` (override default `-nosoftwareopengl`)
  - `./run-matlab.sh -splash` (show splash screen)
  - `./run-matlab.sh -sd /path/to/project` (override startup folder)
- **Reset prefix:** Delete `.wine-matlab` next to `run-matlab.sh` and re-run `./run-matlab.sh` (your MATLAB install folder and `~/Projects/matlab-work` are unaffected).
