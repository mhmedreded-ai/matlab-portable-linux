#!/usr/bin/env bash
set -euo pipefail

resolve_script_dir() {
  local src="${BASH_SOURCE[0]}"
  local dir
  dir="$(cd "$(dirname "$src")" && pwd)"
  if [[ -n "${dir:-}" ]] && find_matlab_in_dir "$dir" >/dev/null 2>&1; then
    printf '%s\n' "$dir"
    return 0
  fi
  if command -v readlink >/dev/null 2>&1; then
    local resolved
    resolved="$(readlink -f "$src" 2>/dev/null || true)"
    if [[ -n "$resolved" ]]; then
      printf '%s\n' "$(dirname "$resolved")"
      return 0
    fi
  fi
  printf '%s\n' "$dir"
}

find_matlab_in_dir() {
  local base="$1"
  local candidate
  local prev_nullglob
  prev_nullglob="$(shopt -p nullglob || true)"
  shopt -s nullglob

  for candidate in \
    "$base/bin/win64/MATLAB.exe" \
    "$base"/*/bin/win64/MATLAB.exe \
    "$base"/*/*/bin/win64/MATLAB.exe \
    "$base"/*/*/*/bin/win64/MATLAB.exe
  do
    if [[ -f "$candidate" ]]; then
      eval "$prev_nullglob"
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  eval "$prev_nullglob"
  return 1
}

link_host_fonts() {
  local fonts_dir="$1"
  local picked_ui_font=""
  mkdir -p "$fonts_dir"

  local search_roots=()
  [[ -d /usr/share/fonts ]] && search_roots+=(/usr/share/fonts)
  [[ -d "$HOME/.local/share/fonts" ]] && search_roots+=("$HOME/.local/share/fonts")
  [[ ${#search_roots[@]} -eq 0 ]] && return 0

  local f base lower
  while IFS= read -r -d '' f; do
    base="$(basename "$f")"
    lower="${base,,}"
    case "$lower" in
      *segoe*|*liberation*|*dejavu*|*notosans*|*notomono*|*cascadia*|*consola*|*jetbrains*|*sourcecodepro*|*ubuntu*|*carlito*|*tahoma*|*arial*|*verdana*)
        ln -sfn "$f" "$fonts_dir/$base"
        case "$lower" in
          segoeui.ttf|segoe-ui*.ttf) [[ -z "$picked_ui_font" ]] && picked_ui_font="Segoe UI" ;;
          liberationsans-regular.ttf) [[ -z "$picked_ui_font" || "$picked_ui_font" == "DejaVu Sans" ]] && picked_ui_font="Liberation Sans" ;;
          notosans-regular.ttf) [[ -z "$picked_ui_font" || "$picked_ui_font" == "DejaVu Sans" ]] && picked_ui_font="Noto Sans" ;;
          dejavusans.ttf) [[ -z "$picked_ui_font" ]] && picked_ui_font="DejaVu Sans" ;;
        esac
        ;;
    esac
  done < <(find "${search_roots[@]}" -type f \( -iname '*.ttf' -o -iname '*.otf' \) -print0 2>/dev/null)

  if [[ -n "$picked_ui_font" ]]; then
    WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add \
      'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows NT\CurrentVersion\FontSubstitutes' \
      /v 'MS Shell Dlg' /t REG_SZ /d "$picked_ui_font" /f >/dev/null 2>&1 || true
    WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add \
      'HKEY_LOCAL_MACHINE\Software\Microsoft\Windows NT\CurrentVersion\FontSubstitutes' \
      /v 'MS Shell Dlg 2' /t REG_SZ /d "$picked_ui_font" /f >/dev/null 2>&1 || true
  fi
}

seed_matlab_prefs() {
  local prefs_dir="$1"
  local release="$2"
  local work_dir_win="$3"
  mkdir -p "$prefs_dir"

  if [[ ! -f "$prefs_dir/matlab.prf" ]]; then
    cat >"$prefs_dir/matlab.prf" <<'EOF'
#MATLAB Preferences
JavaMemHeapMax=I2048
GeneralAntialiasDesktopFonts=Btrue
MatlabExitConfirm=Bfalse
CommandWindowClearConfirmation=Btrue
EOF
  fi

  if command -v python3 >/dev/null 2>&1; then
    python3 - "$prefs_dir" "$release" "$work_dir_win" <<'PY'
import json
import os
import sys
import uuid
import zipfile
from datetime import datetime, timezone

prefs_dir, release, work_dir_win = sys.argv[1:4]
now_iso = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")

CONTENT_TYPES = """<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default ContentType="text/plain" Extension="json"/>
  <Default ContentType="application/vnd.openxmlformats-package.relationships+xml" Extension="rels"/>
  <Default ContentType="application/vnd.mathworks.package.filesystemManifest+xml" Extension="xml"/>
  <Override ContentType="application/vnd.openxmlformats-package.core-properties+xml" PartName="/metadata/coreProperties.xml"/>
  <Override ContentType="application/vnd.mathworks.package.coreProperties+xml" PartName="/metadata/mwcoreProperties.xml"/>
  <Override ContentType="application/vnd.mathworks.package.corePropertiesExtension+xml" PartName="/metadata/mwcorePropertiesExtension.xml"/>
  <Override ContentType="application/vnd.mathworks.package.corePropertiesReleaseInfo+xml" PartName="/metadata/mwcorePropertiesReleaseInfo.xml"/>
</Types>
"""

RELS = """<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Target="metadata/filesystemManifest.xml" Type="http://schemas.mathworks.com/package/2013/relationships/filesystemManifest"/>
  <Relationship Id="rId2" Target="metadata/mwcoreProperties.xml" Type="http://schemas.mathworks.com/package/2012/relationships/coreProperties"/>
  <Relationship Id="rId3" Target="metadata/mwcorePropertiesExtension.xml" Type="http://schemas.mathworks.com/package/2014/relationships/corePropertiesExtension"/>
  <Relationship Id="rId4" Target="metadata/mwcorePropertiesReleaseInfo.xml" Type="http://schemas.mathworks.com/package/2019/relationships/corePropertiesReleaseInfo"/>
  <Relationship Id="rId5" Target="metadata/coreProperties.xml" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties"/>
</Relationships>
"""

CORE_PROPS = f"""<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dcterms:created xsi:type="dcterms:W3CDTF">{now_iso}</dcterms:created>
</cp:coreProperties>
"""

MW_CORE_PROPS = f"""<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<mwcoreProperties xmlns="http://schemas.mathworks.com/package/2012/coreProperties">
  <contentType>application/vnd.mathworks.matlab.settings</contentType>
  <contentTypeFriendlyName>Settings Data</contentTypeFriendlyName>
  <matlabRelease>{release}</matlabRelease>
</mwcoreProperties>
"""

def write_mlsettings(path, tree_files, version_obj):
    if os.path.exists(path):
        return
    ext_props = f"""<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>
<mwcoreProperties xmlns="http://schemas.mathworks.com/package/2014/corePropertiesExtension">
  <uuid>{uuid.uuid4()}</uuid>
</mwcoreProperties>
"""
    rel_info = f"""<?xml version="1.0" encoding="UTF-8"?>
<MathWorks_version_info>
  <version>9.13.0.2049777</version>
  <release>{release}</release>
  <description></description>
  <date>Aug 24 2022</date>
  <checksum>2298934323</checksum>
</MathWorks_version_info>
"""
    manifest_entries = [
        '  <fileEntry content="/fsroot/schema.json" name="/schema.json" type="File"/>',
        *[
            f'  <fileEntry content="/fsroot/{rel}" name="/{rel}" type="File"/>'
            for rel in sorted(tree_files)
        ],
        '  <fileEntry content="/fsroot/version.json" name="/version.json" type="File"/>',
    ]
    manifest = (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>\n'
        '<fileEntries xmlns="http://schemas.mathworks.com/package/2013/filesystemManifest" '
        'createdByEncoding="UTF-8" createdByPlatform="win64" version="2.0">\n'
        + "\n".join(manifest_entries)
        + "\n</fileEntries>\n"
    )
    with zipfile.ZipFile(path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("[Content_Types].xml", CONTENT_TYPES)
        zf.writestr("_rels/.rels", RELS)
        zf.writestr("fsroot/schema.json", "com.mathworks/settings/jsonschema/1-1-0")
        for rel, payload in tree_files.items():
            zf.writestr(f"fsroot/{rel}", json.dumps(payload, separators=(",", ":")))
        zf.writestr("fsroot/version.json", json.dumps(version_obj, separators=(",", ":")))
        zf.writestr("metadata/coreProperties.xml", CORE_PROPS)
        zf.writestr("metadata/filesystemManifest.xml", manifest)
        zf.writestr("metadata/mwcoreProperties.xml", MW_CORE_PROPS)
        zf.writestr("metadata/mwcorePropertiesExtension.xml", ext_props)
        zf.writestr("metadata/mwcorePropertiesReleaseInfo.xml", rel_info)

def setting_entry(name, value, visible=False):
    return {
        "attributes": {
            "readonly": False,
            "runtimeDefaultFcn": {},
            "settingValueValidator": {},
            "validationFcn": {},
            "visible": visible,
        },
        "hasValue": True,
        "isUserDefined": False,
        "isVector": False,
        "name": name,
        "value": json.dumps(value),
    }

def group_payload(group_name, path, entries, visible=False):
    return {
        "attributes": {
            "groupName": group_name,
            "readonly": False,
            "validationFcn": {},
            "visible": visible,
        },
        "path": path,
        "settings": entries,
    }

write_mlsettings(
    os.path.join(prefs_dir, "shared.mlsettings"),
    {
        "settingstree/shared/matlab/desktop/currentfolder/sourcecontrol/settings.json": group_payload(
            "sourcecontrol",
            "/settingstree/shared/matlab/desktop/currentfolder/sourcecontrol",
            [setting_entry("Enabled", False)],
        )
    },
    {"ChangeIndex": 0, "SettingsFileChange": {"Inputs": [], "Operation": "", "Outputs": []}, "UpgraderIndex": 0},
)

write_mlsettings(
    os.path.join(prefs_dir, "matlab.mlsettings"),
    {
        "settingstree/matlab/ddux/ddux_3065148616857485332/settings.json": group_payload(
            "ddux_3065148616857485332",
            "/settingstree/matlab/ddux/ddux_3065148616857485332",
            [setting_entry("chosen", False), setting_entry("shown", True)],
        ),
        "settingstree/matlab/latestgr/latestgrnotification/settings.json": group_payload(
            "latestgrnotification",
            "/settingstree/matlab/latestgr/latestgrnotification",
            [setting_entry("dontshowagain", True)],
            visible=True,
        ),
        "settingstree/matlab/ssi/upgrade/settings.json": group_payload(
            "upgrade",
            "/settingstree/matlab/ssi/upgrade",
            [setting_entry(release, False)],
        ),
        "settingstree/matlab/workingfolder/settings.json": group_payload(
            "workingfolder",
            "/settingstree/matlab/workingfolder",
            [
                setting_entry("InitialWorkingFolder", work_dir_win),
                setting_entry("LastFolderPath", work_dir_win),
            ],
        ),
    },
    {"ChangeIndex": 0, "SettingsFileChange": {"Inputs": [], "Operation": "", "Outputs": []}, "UpgraderIndex": 0},
)
PY
  fi
}

find_matlab_in_prefix() {
  local prefix="$1"
  local candidate
  local prev_nullglob
  prev_nullglob="$(shopt -p nullglob || true)"
  shopt -s nullglob

  for candidate in \
    "$prefix/drive_c/Program Files/MATLAB"/*/bin/win64/MATLAB.exe
  do
    if [[ -f "$candidate" ]]; then
      eval "$prev_nullglob"
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  eval "$prev_nullglob"
  return 1
}

init_existing_prefix_user() {
  local prefix="$1"
  local release="$2"
  local work_dir_win="$3"
  local wine_user="${USER:-$(id -un)}"
  local marker="$prefix/.portable-initialized-$wine_user"
  [[ -f "$marker" ]] && return 0

  printf '[matlab-portable] First-run setup for user %s on existing prefix %s...\n' "$wine_user" "$prefix"
  seed_matlab_prefs "$prefix/drive_c/users/$wine_user/AppData/Roaming/MathWorks/MATLAB/$release" "$release" "$work_dir_win"
  touch "$marker"
}

init_portable_prefix() {
  local prefix="$1"
  local release="$2"
  local work_dir_win="$3"
  local marker="$prefix/.matlab_portable_initialized"
  [[ -f "$marker" ]] && return 0

  printf '[matlab-portable] First-run setup: initializing Wine prefix at %s...\n' "$prefix"
  mkdir -p "$prefix"
  WINEDLLOVERRIDES="mscoree,mshtml=" wineboot -u
  command -v wineserver >/dev/null 2>&1 && wineserver -w || true
  WINEDLLOVERRIDES="mscoree,mshtml=" wine winecfg -v win10 >/dev/null 2>&1 || true

  # Enable ClearType RGB subpixel font smoothing
  WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add 'HKEY_CURRENT_USER\Control Panel\Desktop' /v FontSmoothing /t REG_SZ /d 2 /f >/dev/null
  WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add 'HKEY_CURRENT_USER\Control Panel\Desktop' /v FontSmoothingType /t REG_DWORD /d 2 /f >/dev/null
  WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add 'HKEY_CURRENT_USER\Control Panel\Desktop' /v FontSmoothingOrientation /t REG_DWORD /d 1 /f >/dev/null
  WINEDLLOVERRIDES="mscoree,mshtml=" wine reg add 'HKEY_CURRENT_USER\Control Panel\Desktop' /v FontSmoothingGamma /t REG_DWORD /d 1400 /f >/dev/null

  link_host_fonts "$prefix/drive_c/windows/Fonts"

  local wine_user="${USER:-$(id -un)}"
  seed_matlab_prefs "$prefix/drive_c/users/$wine_user/AppData/Roaming/MathWorks/MATLAB/$release" "$release" "$work_dir_win"

  command -v wineserver >/dev/null 2>&1 && wineserver -w || true
  touch "$marker"
}

detect_monitor_scale() {
  if [[ -n "${MATLAB_SCALE:-}" ]]; then
    printf '%s\n' "$MATLAB_SCALE"
    return 0
  fi
  if command -v hyprctl >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then
    local detected
    detected="$(hyprctl monitors -j 2>/dev/null | python3 -c '
import json, sys
try:
    ms = json.load(sys.stdin)
    focused = next((m for m in ms if m.get("focused")), ms[0] if ms else None)
    if focused and isinstance(focused.get("scale"), (int, float)):
        print("%g" % focused["scale"])
except Exception:
    pass
' 2>/dev/null || true)"
    if [[ -n "$detected" ]]; then
      printf '%s\n' "$detected"
      return 0
    fi
  fi
  printf '1\n'
}

main() {
  local script_dir matlab_exe_linux matlab_root_linux matlab_release
  local wine_prefix="" existing_prefix_mode=0
  local candidate_prefix=""
  script_dir="$(resolve_script_dir)"

  if [[ -n "${MATLAB_PREFIX:-}" ]]; then
    candidate_prefix="$MATLAB_PREFIX"
  elif [[ -d "$HOME/Games/matlab-prefix" ]]; then
    candidate_prefix="$HOME/Games/matlab-prefix"
  fi

  if [[ -n "$candidate_prefix" ]] && matlab_exe_linux="$(find_matlab_in_prefix "$candidate_prefix")"; then
    existing_prefix_mode=1
    wine_prefix="$candidate_prefix"
  elif matlab_exe_linux="$(find_matlab_in_dir "$script_dir")"; then
    wine_prefix="$script_dir/.wine-matlab"
  else
    cat >&2 <<EOF
Error: Could not find bin/win64/MATLAB.exe under:
  ${candidate_prefix:-$HOME/Games/matlab-prefix}/drive_c/Program Files/MATLAB/*/bin/win64/MATLAB.exe
  $script_dir

Either mount/link your existing Wine prefix at:
  $HOME/Games/matlab-prefix  (or set MATLAB_PREFIX=/path/to/prefix)

Or place run-matlab.sh next to your MATLAB installation folder, for example:
  ./R2022b/bin/win64/MATLAB.exe
  ./MATLAB/R2022b/bin/win64/MATLAB.exe
  ./bin/win64/MATLAB.exe
EOF
    exit 1
  fi

  matlab_root_linux="$(cd "$(dirname "$matlab_exe_linux")/../.." && pwd)"
  matlab_release="$(basename "$matlab_root_linux")"
  if [[ ! "$matlab_release" =~ ^R20[0-9]{2}[ab]$ ]]; then
    matlab_release="R2022b"
  fi

  export WINEPREFIX="$wine_prefix"
  export WINEARCH=win64
  export WINENTSYNC=1
  export WINEFSYNC=1
  export WINEESYNC=1
  export WINEDEBUG="${WINEDEBUG:--all}"
  local matlab_scale
  matlab_scale="$(detect_monitor_scale)"
  export cefdisablegpu=1
  export MW_CEF_ARGS="--disable-gpu --disable-gpu-compositing --no-sandbox"
  if command -v python3 >/dev/null 2>&1; then
    if python3 - "$matlab_scale" <<'PY' >/dev/null 2>&1
import sys
sys.exit(0 if float(sys.argv[1]) > 1.01 else 1)
PY
    then
      MW_CEF_ARGS="$MW_CEF_ARGS --force-device-scale-factor=$matlab_scale"
    fi
  fi
  export _JAVA_OPTIONS="-Dawt.useSystemAAFontSettings=on -Dswing.aatext=true -Dsun.java2d.d3d=false"

  local gpu_mode="Mesa/Intel/AMD OpenGL"
  if [[ -f /usr/share/glvnd/egl_vendor.d/10_nvidia.json ]]; then
    gpu_mode="NVIDIA PRIME offload"
    export __NV_PRIME_RENDER_OFFLOAD=1
    export __GLX_VENDOR_LIBRARY_NAME=nvidia
    export __VK_LAYER_NV_optimus=NVIDIA_only
    export __EGL_VENDOR_LIBRARY_FILENAMES="/usr/share/glvnd/egl_vendor.d/10_nvidia.json"
    if [[ -f /usr/share/vulkan/icd.d/nvidia_icd.json ]]; then
      export VK_ICD_FILENAMES="/usr/share/vulkan/icd.d/nvidia_icd.json"
    fi
  fi

  local work_dir="$HOME/Projects/matlab-work"
  local work_dir_win="Z:${work_dir//\//\\}"
  local matlab_exe_win="C:\\Program Files\\MATLAB\\${matlab_release}\\bin\\win64\\MATLAB.exe"

  local -a default_args=()
  local has_splash_arg=0 has_opengl_arg=0 has_sd_arg=0 arg
  for arg in "$@"; do
    case "$arg" in
      -splash|-nosplash) has_splash_arg=1 ;;
      -softwareopengl|-nosoftwareopengl|-hardwareopengl|-noopengl) has_opengl_arg=1 ;;
      -sd) has_sd_arg=1 ;;
    esac
  done
  (( ! has_splash_arg )) && default_args+=(-nosplash)
  (( ! has_opengl_arg )) && default_args+=(-nosoftwareopengl)
  (( ! has_sd_arg )) && default_args+=(-sd "$work_dir_win")

  if [[ "${MATLAB_LAUNCHER_DRY_RUN:-0}" == "1" ]]; then
    printf 'PREFIX_MODE=%s\n' "$( (( existing_prefix_mode )) && echo existing || echo portable )"
    printf 'MATLAB_EXE_LINUX=%s\n' "$matlab_exe_linux"
    printf 'MATLAB_ROOT_LINUX=%s\n' "$matlab_root_linux"
    printf 'MATLAB_RELEASE=%s\n' "$matlab_release"
    printf 'WINEPREFIX=%s\n' "$WINEPREFIX"
    printf 'WORK_DIR=%s\n' "$work_dir"
    printf 'WORK_DIR_WIN=%s\n' "$work_dir_win"
    printf 'GPU_MODE=%s\n' "$gpu_mode"
    printf 'MATLAB_SCALE=%s\n' "$matlab_scale"
    printf 'MW_CEF_ARGS=%s\n' "$MW_CEF_ARGS"
    printf 'CMD=wine %q' "$matlab_exe_win"
    for arg in ${default_args[@]+"${default_args[@]}"} "$@"; do
      printf ' %q' "$arg"
    done
    printf '\n'
    exit 0
  fi

  if ! command -v wine >/dev/null 2>&1; then
    cat >&2 <<'EOF'
Error: 'wine' is not installed or not in PATH.
Install Wine (wine-staging recommended):
  Arch Linux:    sudo pacman -S wine-staging
  Fedora:        sudo dnf install wine
  Ubuntu/Debian: sudo dpkg --add-architecture i386 && sudo apt update && sudo apt install wine64
EOF
    exit 1
  fi

  mkdir -p "$work_dir"
  if (( existing_prefix_mode )) && [[ -f "$WINEPREFIX/system.reg" ]]; then
    init_existing_prefix_user "$WINEPREFIX" "$matlab_release" "$work_dir_win"
  else
    init_portable_prefix "$WINEPREFIX" "$matlab_release" "$work_dir_win"
  fi

  local dst_matlab_dir="$WINEPREFIX/drive_c/Program Files/MATLAB/$matlab_release"
  local real_src real_dst
  real_src="$(readlink -f "$matlab_root_linux" 2>/dev/null || printf '%s' "$matlab_root_linux")"
  real_dst="$(readlink -f "$dst_matlab_dir" 2>/dev/null || printf '%s' "$dst_matlab_dir")"
  if [[ "$real_src" != "$real_dst" ]]; then
    mkdir -p "$WINEPREFIX/drive_c/Program Files/MATLAB"
    ln -sfn "$matlab_root_linux" "$dst_matlab_dir"
  fi

  cd "$work_dir"
  local wine_pid=""
  local interrupted=0
  _cleanup_matlab() {
    interrupted=1
    if [[ -n "$wine_pid" ]] && kill -0 "$wine_pid" 2>/dev/null; then
      kill -TERM "$wine_pid" 2>/dev/null || true
    fi
    if command -v wineserver >/dev/null 2>&1; then
      wineserver -w >/dev/null 2>&1 &
      local ws_wait=$!
      local i
      for i in $(seq 1 10); do
        kill -0 "$ws_wait" 2>/dev/null || return 0
        sleep 1
      done
      kill "$ws_wait" 2>/dev/null || true
      wineserver -k >/dev/null 2>&1 || true
    fi
  }
  trap '_cleanup_matlab' INT TERM

  wine "$matlab_exe_win" ${default_args[@]+"${default_args[@]}"} "$@" &
  wine_pid=$!
  local rc=0
  wait "$wine_pid" || rc=$?
  if (( ! interrupted )) && command -v wineserver >/dev/null 2>&1; then
    wineserver -w >/dev/null 2>&1 || true
  fi
  exit "$rc"
}

main "$@"
