#!/bin/sh
# usage: tests/package.sh FILE.ipa|FILE.deb   checks that it is complete and keeps the rights the app needs (on iOS and macOS)
F=$1; cd "$(dirname "$0")/.." || exit 1; case $F in /*) ;; *) F=$PWD/$F;; esac
V=$(sed -n 's/^Version: //p' control); D=$(mktemp -d) || exit 1; trap 'rm -rf "$D"' EXIT; bad=0
ok() { if [ "$1" = "$2" ]; then echo "PASS $3"; else echo "FAIL $3 (got '$1', expected '$2')"; bad=1; fi; }
case $F in
*.ipa) unzip -q "$F" -d "$D" || exit 1; A=$D/Payload/ClaudeDeck.app; ok "$(ls "$D")" Payload "it holds nothing but the app";;
*.deb) mkdir "$D/ar" "$D/control" "$D/data"; (cd "$D/ar" && ar x "$F") && tar -xf "$D"/ar/control.tar* -C "$D/control" && tar -xf "$D"/ar/data.tar* -C "$D/data" || exit 1; A=$D/data/var/jb/Applications/ClaudeDeck.app
    ok "$(cd "$D/data" && find . -type f | grep -vc '^./var/jb/Applications/ClaudeDeck.app/')" 0 "it holds nothing but the app"
    ok "$(sed -n 's/^Architecture: //p' "$D/control/control")" iphoneos-arm64 "it is for rootless jailbreaks"; ok "$(sed -n 's/^Version: //p' "$D/control/control")" "$V" "the package says $V"
    for f in postinst prerm; do [ -x "$D/control/$f" ]; ok $? 0 "$f can be run"; done;;
*) echo "not an .ipa or .deb: $F"; exit 1;;
esac
for f in ClaudeDeck Deck.dylib Info.plist base notes.txt term/term.html term/xterm.js term/LICENSE-xterm.txt; do [ -s "$A/$f" ]; ok $? 0 "has $f"; done
[ -x "$A/ClaudeDeck" ]; ok $? 0 "the launcher can be run"
for f in ClaudeDeck Deck.dylib; do ok "$(lipo -archs "$A/$f" 2>/dev/null | tr -d ' ')" arm64 "$f is built for arm64"; done
R=$(ldid -e "$A/ClaudeDeck"); for k in platform-application com.apple.private.security.no-container com.apple.private.security.no-sandbox; do ok "$(echo "$R" | grep -c "<key>$k</key>")" 1 "keeps $k"; done
ok "$(cat "$A/base")" "$(sh ./base.sh)" "knows its fingerprint"
[ "$(LC_ALL=C grep -c "$V" "$A/Info.plist")" -ge 1 ]; ok $? 0 "Info.plist says $V"
exit $bad
