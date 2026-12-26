# Project Log — matlab-portable-linux

## 2026-12-26 — Omarchy Zero-Copy Existing-Prefix Mode (`/mnt/arch` + Symlink)

### What was built/changed
- Added existing-prefix support to `run-matlab.sh` (`find_matlab_in_prefix`, `init_existing_prefix_user`), checking `MATLAB_PREFIX` first and then `~/Games/matlab-prefix`, while keeping the original portable fallback (`$script_dir/.wine-matlab`) intact.
- In existing-prefix mode when `system.reg` already exists, the launcher skips `wineboot -u` and preserves the original Wine user's files (`myarch`), seeding only the current user's MATLAB preferences once via `.portable-initialized-$USER`.
- Added a canonical-path check (`readlink -f`) before symlinking `drive_c/Program Files/MATLAB/$release` to avoid self-referential symlinks when running from an existing prefix.
- Moved `MATLAB_LAUNCHER_DRY_RUN=1` ahead of the `wine` binary check so launcher resolution can be verified before installing Wine.
- Documented existing-prefix mode in `README.md`.
- Configured zero-copy dual-boot access on Omarchy:
  - Verified Arch partition `/dev/nvme0n1p7` (UUID `0aacf3ab-0de4-4b31-9c91-a2fb7aaa79cb`, `ext4`, UID/GID `1000:1000` matching `omen:omen`).
  - Backed up `/etc/fstab` and added permanent auto-mount at `/mnt/arch` with `defaults,noatime,nofail 0 2`.
  - Created symlink `/home/omen/Games/matlab-prefix -> /mnt/arch/home/myarch/Games/matlab-prefix` (zero copies of the ~30 GB installation).
  - Installed `wine-staging` (`11.23-1`) and verified live MATLAB R2022b GUI startup on Hyprland/Wayland (XWayland window `matlab.exe` mapped on workspace 4, `NVIDIA PRIME offload`, CEF `MATLABWebUI.exe` running cleanly with `--disable-gpu-compositing --no-sandbox`, zero launch log errors).

### Issues encountered & fixes
- **`wine` not installed on Omarchy:** Installed `wine-staging` (`11.23-1`) from Arch `extra` repo via `sudo pacman -S --needed wine-staging`.
- **Avoiding prefix corruption on existing Arch Wine prefix:** Originally `run-matlab.sh` always ran `wineboot -u` and `ln -sfn "$matlab_root_linux" "$WINEPREFIX/drive_c/Program Files/MATLAB/$matlab_release"`. Fixed by skipping `wineboot -u` when `existing_prefix_mode=1` and `system.reg` exists, and comparing `readlink -f` source/destination before symlinking.
- **Note on inherited registry `TEMP` path:** `mwdocsearch.exe` inherited `C:\users\myarch\AppData\Local\Temp\` from the shared registry; works cleanly with matching UID/GID `1000:1000` and requires no destructive change.

### Secrets / Local configs excluded
- No secrets or API keys are used by this project.
- Host-specific `/etc/fstab` mount entry, `/etc/fstab.bak.*`, `/home/omen/Games/matlab-prefix` symlink, and `/home/omen/.cache/matlab-launch.log` remain local only.

## 2026-12-26 — End-to-End QA, Hyprland Window Rules, HiDPI CEF Scaling & Clean Shutdown

### What was built/changed
- Ran full 6-scenario E2E QA (OpenGL/2D/3D, Hyprland windows/popups, Editor/`Z:\`/Clipboard, Audio, CEF/Help/DPI, Clean Shutdown) on Omarchy (Hyprland 0.57.2 / XWayland, RTX 5060 Laptop GPU, `eDP-1` scale `1.25`).
- Updated `run-matlab.sh`:
  - Made `WINEDEBUG` overridable (`WINEDEBUG="${WINEDEBUG:--all}"`).
  - Added `detect_monitor_scale()` (via `MATLAB_SCALE` override or `hyprctl monitors -j`) to append `--force-device-scale-factor=<scale>` to `MW_CEF_ARGS` on HiDPI displays (`1.25` detected automatically).
  - Replaced `exec wine` with a supervised child process + `INT`/`TERM` trap + `wineserver -w` wait (with forced-shutdown timeout fallback) to prevent orphaned `wineserver`/`winedevice.exe`.
- Added local Hyprland rule module `~/.config/hypr/matlab.lua` (required from `~/.config/hypr/hyprland.lua`) using Omarchy's `o.window(...)`: floats secondary `matlab.exe` windows (figures, dialogs, help, web browser, popups) with `no_follow_mouse = true`, while keeping the main `MATLAB R2022b` desktop window tiled.
- Validated Hyprland (`hyprctl reload && hyprctl configerrors` — zero errors) and re-ran full QA (`v2`).

### Issues encountered & fixes
- **Secondary MATLAB windows tiled and squeezed (`384×233`) + XWayland resize storm (`1088` `warn:x11drv:handle_state_change`):** Added `~/.config/hypr/matlab.lua` -> figures (`448×380`), dialogs (`210×66`), `Help` (`768×467`), and `Web Browser` (`768×467`) now float cleanly while `MATLAB R2022b` stays tiled; `handle_state_change` warnings dropped **78.7%** (`1088` → `232`).
- **CEF rendered at scale `1` on 1.25× HiDPI monitor:** Fixed via `detect_monitor_scale()` appending `--force-device-scale-factor=1.25` to `MW_CEF_ARGS`. Verified `MATLAB R2022b` exposes `s.matlab.desktop.DisplayScaleFactor` (currently `1`, configurable per-user for `omen` only if desired).
- **Orphaned `wineserver` / `winedevice.exe` after `SIGTERM`:** Fixed via supervised `wine` + `INT`/`TERM` trap + `wineserver -w`. Verified `ALL_EXITED` with empty post-exit `ps` output.
- **Confirmed clean (no fix needed):** Hardware OpenGL (`4.6.0 NVIDIA 620.85.02`, `GL_SOFTWARE=0`, `0.090s` 3D rotation), Clipboard both ways (`Wayland ↔ MATLAB` incl. UTF-8 Arabic), Audio (`winepulse.drv`, 4 in / 3 out, `sound()` OK, zero warnings), Editor/`Z:\` (`SCRIPT_RUN_VAL=55`, `NEW_DOC=OK`), Help/CEF (`DOC_SIN=OK`, `WEB_BLANK=OK`, zero crash dumps).
- **Python quoting bug caught in dry-run:** Escaped quotes inside f-string in `detect_monitor_scale()` silently fell back to `1`; replaced with `"%g" % focused["scale"]` and re-verified `MATLAB_SCALE=1.25`.

### Secrets / Local configs excluded
- No secrets used. Host `~/.config/hypr/matlab.lua` and `~/.config/hypr/hyprland.lua` remain local only.
