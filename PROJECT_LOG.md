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
