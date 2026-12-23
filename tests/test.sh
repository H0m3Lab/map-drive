#!/bin/bash
# Unit tests for map-drive's pure helpers (no mounting, no sudo). Run: bash tests/test.sh
set -u
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" MAP_DRIVE_CONF="$T/none.conf"
export MAP_DRIVE_PLACES="$T/home/.local/share/user-places.xbel" MAP_DRIVE_GTK="$T/home/.config/gtk-3.0/bookmarks"
# shellcheck source=../map-drive
. ./map-drive

fail=0
check() {  # check <name> <expected> <actual>
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: expected [$2] got [$3]"; fail=1; fi
}

check "letter Z"           "z" "$(norm_letter Z)"
check "letter y:"          "y" "$(norm_letter 'y:')"
check "letter bad"         ""  "$(norm_letter ZZ)"
check "letter digit"       ""  "$(norm_letter 1)"
check "unc backslashes"    "//nas/MyFiles"     "$(norm_share '\\nas\MyFiles')"
check "unc slashes"        "//nas/MyFiles"     "$(norm_share '//nas/MyFiles/')"
check "unc subfolder"      "//nas/Share/Sub"   "$(norm_share '\\nas\Share\Sub')"
check "unc no share"       ""                  "$(norm_share '\\nas')"
check "unc no slashes"     ""                  "$(norm_share 'nas/share')"
check "unc space in host"  ""                  "$(norm_share '//my nas/share')"
check "unc display"        '\\nas\MyFiles'     "$(unc //nas/MyFiles)"
# Claude audit 2026-12-09: the share was readable by every local account; % was expanded by systemd
check "mount: owner only"  "credentials=/etc/cifs-credentials/z,uid=1000,gid=1000,file_mode=0600,dir_mode=0700,iocharset=utf8,soft" \
                           "$(mount_options z 1000 1000)"
check "unc newline refused" ""                  "$(norm_share $'//nas/share\nOptions=x')"   # 0.1.2 fix, no test until now
check "unc tab refused"    ""                  "$(norm_share $'//nas/sh\tare')"
check "unit % escaped"     "//nas/100%%s"      "$(unit_esc //nas/100%s)"
check "unit no % as is"    "//nas/MyFiles"     "$(unit_esc //nas/MyFiles)"

places_add z "Z (MyFiles)"
places_add z "Z (MyFiles)"   # second call must not duplicate
check "kde entry once"     "1" "$(grep -c 'href="file:///mnt/z"' "$MAP_DRIVE_PLACES")"
check "gtk entry once"     "1" "$(grep -c '^file:///mnt/z ' "$MAP_DRIVE_GTK")"
check "gtk title"          "file:///mnt/z Z (MyFiles)" "$(cat "$MAP_DRIVE_GTK")"
python3 -c 'import sys,xml.dom.minidom; xml.dom.minidom.parse(sys.argv[1])' "$MAP_DRIVE_PLACES" \
  && echo "ok   kde file is valid XML" || { echo "FAIL kde file is not valid XML"; fail=1; }

places_add y "Y (A&B <x>)"
python3 -c 'import sys,xml.dom.minidom; xml.dom.minidom.parse(sys.argv[1])' "$MAP_DRIVE_PLACES" \
  && echo "ok   title with & and < is escaped" || { echo "FAIL title escaping"; fail=1; }

places_remove z
check "kde entry removed"  "0" "$(grep -c 'href="file:///mnt/z"' "$MAP_DRIVE_PLACES")"
check "gtk entry removed"  "0" "$(grep -c '^file:///mnt/z ' "$MAP_DRIVE_GTK")"
check "other entry kept"   "1" "$(grep -c 'href="file:///mnt/y"' "$MAP_DRIVE_PLACES")"
python3 -c 'import sys,xml.dom.minidom; xml.dom.minidom.parse(sys.argv[1])' "$MAP_DRIVE_PLACES" \
  && echo "ok   kde file still valid after remove" || { echo "FAIL kde file broken after remove"; fail=1; }

# --- Setting up a drive, with a stand-in sudo: files land in $T, nothing is mounted ---
UNIT_DIR="$T/units"; CRED_DIR="$T/cred"; mkdir -p "$UNIT_DIR" "$CRED_DIR"
mkdir -p "$T/bin"; printf '#!/bin/sh\n' > "$T/bin/mount.cifs"; chmod +x "$T/bin/mount.cifs"; PATH="$T/bin:$PATH"
sudo() {
  case "$1 ${2:-}" in
    "install -m") cp "${@: -2:1}" "${@: -1}" ;;       # the login file
    "install -d"|"rmdir "*) ;;                        # real folders under / are left alone
    "tee "*) cat > "$2" ;;
    "rm -f"|"test -e"|"test -L") command "$@" ;;
    "systemctl start") case $START in ctrl-c) kill -INT "$BASHPID"; sleep 1 ;; fail) return 1 ;; esac ;;
    "systemctl enable") [ "$ENABLE" = ok ] ;;
  esac
}
left() { find "$UNIT_DIR" "$CRED_DIR" -type f | wc -l; }
try_map() { START=$1; ENABLE=$2; ( do_map x //nas/share <<< $'user\nnot-a-real-one' ) > "$T/out" 2>&1; }

try_map ctrl-c ok; rc=$?
check "Ctrl+C stops with 130"                       "130" "$rc"
check "undo_map removes the login and both units"   "0"   "$(left)"
try_map fail ok; rc=$?
check "a drive that can't connect: exit 1"          "1"   "$rc"
check "a drive that can't connect: nothing kept"    "0"   "$(left)"
try_map ok no
check "no reconnect after a restart: says so"       "1"   "$(grep -c 'does NOT reconnect' "$T/out")"
( do_remove x ) > /dev/null 2>&1
try_map ok ok; rc=$?
check "a good drive: exit 0"                        "0"   "$rc"
check "a good drive: login and both units"          "3"   "$(left)"
check "a good drive: says it reconnects"            "1"   "$(grep -c 'reconnects by itself' "$T/out")"
( do_remove x ) > "$T/out" 2>&1
check "removed: nothing left"                       "0"   "$(left)"
echo "other=login" > "$CRED_DIR/x"
try_map fail ok; rc=$?
check "a login saved before: refused"               "1"   "$rc"
check "a login saved before: untouched"             "other=login" "$(cat "$CRED_DIR/x")"
rm "$CRED_DIR/x"; echo "# mine" > "$UNIT_DIR/mnt-x.automount"
try_map fail ok; rc=$?
check "somebody's automount unit: refused, kept"    "1 # mine" "$rc $(cat "$UNIT_DIR/mnt-x.automount")"
rm "$UNIT_DIR/mnt-x.automount"
try_map ok ok
printf 'systemd-1 /mnt/x autofs rw 0 0\n//nas/share /mnt/x cifs rw 0 0\n' > "$T/mounts"
( MOUNTS="$T/mounts" do_remove x ) > "$T/out" 2>&1; rc=$?
check "a drive that is still mounted is not removed" "1 3" "$rc $(left)"
printf 'systemd-1 /mnt/x autofs rw 0 0\n//nas/share /mnt/xy cifs rw 0 0\n' > "$T/mounts"
( MOUNTS="$T/mounts" do_remove x ) > "$T/out" 2>&1; rc=$?
check "only its automount left: removed"            "0 0" "$rc $(left)"
unset -f sudo

mv "$MAP_DRIVE_PLACES" "$T/real.xbel"; ln -s "$T/real.xbel" "$MAP_DRIVE_PLACES"; chmod 640 "$T/real.xbel"
places_add w "W (link)"
check "a linked sidebar file stays a link"          "yes" "$([ -L "$MAP_DRIVE_PLACES" ] && echo yes)"
check "and is updated, with its rights"             "1 640" "$(grep -c 'mnt/w' "$T/real.xbel") $(stat -c %a "$T/real.xbel")"

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && echo "ok   version $VERSION" || { echo "FAIL version [$VERSION]"; fail=1; }

[ $fail = 0 ] && echo "All tests passed." || { echo "Some tests FAILED."; exit 1; }
