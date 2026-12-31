#!/bin/sh
# Install today's pinned release per user. Never run this script as root.
set -eu
base=https://github.com/anshull-saxena/ink/releases/download/v0.1.6
fail() { printf 'Ink: %s\n' "$*" >&2; exit 1; }
os=$(uname -s); cpu=$(uname -m)
case "$os:$cpu" in
  Darwin:arm64|Darwin:x86_64)
    pkg=macOS; hash=bf5e6a7bc915d39c3b48bf82227bb26e95e71fca2717cb16b85dd68ad7c03ffc
    parent="$HOME/Applications" ;;
  Linux:x86_64|Linux:aarch64|Linux:arm64)
    case $cpu in
      x86_64) pkg=Linux-x86_64; hash=88cd495a0a1accf1df2a4a35cdcb6a74a8dc3887e86c7ef7ce1475141ef85fd1 ;;
      *) pkg=Linux-aarch64; hash=986b542e2d5c686ab63b1bbdc8d42ce04d17a2db196024377d86bc2b876b1662 ;;
    esac
    [ "${XDG_SESSION_TYPE:-}" != wayland ] && [ -n "${DISPLAY:-}" ] || fail 'Use an X11 desktop, not Wayland or a headless session.'
    parent="${XDG_DATA_HOME:-$HOME/.local/share}/cleanseal"
    if command -v apt-get >/dev/null && command -v dpkg-query >/dev/null; then
      set --
      for lib in unzip libgtk-3-0 libxi6 libxtst6 libpulse0 libx11-6; do
        if [ "$lib" = libgtk-3-0 ] && apt-cache show libgtk-3-0t64 2>/dev/null | grep -q '^Package:'; then lib=libgtk-3-0t64; fi
        if ! dpkg-query -W -f='${Status}' "$lib" 2>/dev/null | grep -q 'install ok installed'; then set -- "$@" "$lib"; fi
      done
      if [ $# -gt 0 ]; then sudo apt-get install -y "$@" </dev/null; fi
    fi ;;
  *) fail "Unsupported system: $os $cpu. On Windows use the PowerShell command." ;;
esac
mkdir -p "$parent"
dest="$parent/Ink-0.1.6"
launch() {
  # An older copy that is still running would keep the shortcut, and the new one would close itself.
  if [ "$os" = Darwin ]; then name=Ink; else name=ink; fi
  if pkill -x -u "$(id -u)" "$name" 2>/dev/null; then sleep 1; fi
  if [ "$os" = Darwin ]; then open "$dest/Ink.app"; else nohup "$dest/ink" </dev/null >/dev/null 2>&1 & fi
}
if [ -e "$dest" ]; then
  [ -f "$dest/.installed" ] || fail "Directory already exists: $dest"
  printf 'Ink is already installed in %s. Opening it.\n' "$dest"; launch; exit 0
fi
command -v unzip >/dev/null || fail 'Install unzip first.'
tmp=$(mktemp -d "$parent/.ink.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/app"
fetch() {
  echo "Downloading Ink-$1…"
  curl -fLsS --retry 3 --proto '=https' --proto-redir '=https' "$base/Ink-$1.zip" -o "$tmp/file.zip"
  if [ "$os" = Darwin ]; then digest=$(shasum -a 256 "$tmp/file.zip"); else digest=$(sha256sum "$tmp/file.zip"); fi
  [ "${digest%% *}" = "$2" ] || fail "Checksum mismatch for $1. Nothing installed."
  unzip -qo "$tmp/file.zip" -d "$tmp/app"
}
fetch "$pkg" "$hash"
fetch Setup d00176fb7b33e03474998ff35d41656ee248e89cce0a97cfb87025ab3deae42f
if [ "$os" = Darwin ]; then
  codesign --verify --strict "$tmp/app/Ink.app"
else
  chmod 755 "$tmp/app/ink"
  if ! ldd "$tmp/app/ink" > "$tmp/links" 2>&1 || grep -q 'not found' "$tmp/links"; then cat "$tmp/links" >&2; fail 'Missing Linux runtime libraries. See INSTALL.md.'; fi
  apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"; mkdir -p "$apps"
  printf '[Desktop Entry]\nName=Ink\nExec="%s/ink"\nType=Application\nCategories=Utility;\nTerminal=false\n' "$dest" > "$tmp/in.cleanseal.ink.desktop"
  mv "$tmp/in.cleanseal.ink.desktop" "$apps/"
fi
touch "$tmp/app/.installed"; mv "$tmp/app" "$dest"
printf 'Installed Ink in %s. Choose English or Hindi on first launch.\n' "$dest"
launch
