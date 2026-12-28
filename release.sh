#!/var/jb/bin/sh
# Builds the version in `control` and puts it where the running app finds it; the app then offers /restart. No root needed.
# First raise the version in control and Resources/Info.plist, write Resources/notes.txt and run the tests.
set -e; cd "$(dirname "$0")"; export THEOS="${THEOS:-/var/jb/var/mobile/theos}"
V=$(sed -n 's/^Version: //p' control); D="${KD_VERSIONS:-/var/jb/var/mobile/.local/share/claudedeck}"; APP=/var/jb/Applications/ClaudeDeck.app; DEB=packages/local.claudedeck_${V}_iphoneos-arm64.deb
grep -q "<string>$V</string>" Resources/Info.plist || { echo "Info.plist has another version than control ($V)"; exit 1; }
[ ! -e "$D/$V" ] || { echo "$V was released before: raise the version"; exit 1; }
mkdir -p .t; make -j3 package > .t/release.txt 2>&1 || { tail -30 .t/release.txt; exit 1; }
IPA=$(ls -d /var/containers/Bundle/Application/*/ClaudeDeck.app 2>/dev/null | head -1); [ -e "$APP/base" ] || [ -z "$IPA" ] || BASE="$IPA/base"   # installed from the IPA instead of the package
if [ "$(cat "${KD_BASE:-${BASE:-$APP/base}}" 2>/dev/null)" != "$(./base.sh)" ]; then
    if [ -n "$BASE" ]; then echo "This version changes the launcher, so /restart can't deliver it. Merge it into main and install the new IPA."; else echo "This version changes the launcher, so it has to be installed once with:"; echo "sudo dpkg -i $PWD/$DEB"; fi; exit 2; fi
rm -rf .t/rel; dpkg-deb -x "$DEB" .t/rel; S=.t/rel$APP; mkdir -p "$D"; chmod 755 "$D"; T="$D/.new-$V"; rm -rf "$T"; mkdir "$T"
cp -R "$S/Deck.dylib" "$S/term" "$S/notes.txt" "$T/"; chmod -R go-w "$T"; mv "$T" "$D/$V"; rm -rf .t/rel   # the rename makes it appear all at once
ls "$D" | grep '^[0-9]' | sort -t. -k1,1n -k2,2n -k3,3n | head -n -3 | while read -r O; do rm -rf "${D:?}/$O"; done   # keep three
echo "$V is in place. The app shows it within ten seconds; /restart switches to it."
