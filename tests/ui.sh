#!/var/jb/bin/sh
# usage: tests/ui.sh OUTDIR (absolute) ["chat panels term termtouch tokens copies copies2 update models looks e2e clawd effort effortlive usage select rename perms settings setup gallery files git credit"]   (e2e and files make a few small Haiku requests)
# each test runs under its own name, so it has its own preferences
cd "$(dirname "$0")/.." && mkdir -p .t "$1" || exit 1
F="-DKD_TEST -fobjc-arc -isysroot ../theos/sdks/iPhoneOS16.5.sdk -miphoneos-version-min=15.0"; rm -rf .t/o; mkdir -p .t/o
ls tests/ui.m src/*.m | xargs -P 4 -I{} sh -c 'clang '"$F"' -c {} -o .t/o/$(basename {}).o' || exit 1
clang $F .t/o/*.o -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -framework WebKit -framework PhotosUI -framework UniformTypeIdentifiers -framework UserNotifications -framework JavaScriptCore -o .t/ui || exit 1
ln -sfn ../Resources/term .t/term; cp Resources/notes.txt .t/
L=" ${2:-chat panels term e2e} "; P=${L%% perms *}; [ "$P" = "$L" ] || L="$P ${L#* perms }"   # perms runs last and alone: the others save a mode in the same preferences
for t in $L; do ln -f .t/ui .t/ui-$t; timeout 100 .t/ui-$t "$1" $t > "$1/$t.txt" 2>&1 & done; wait; case "$L" in *" update "*) for i in $(seq 60); do grep -q "^END" "$1/update2.txt" 2>/dev/null && break; sleep 1; done;; esac; [ "$P" = "$L" ] || case " $2 " in *" perms "*) timeout 100 .t/ui "$1" perms > "$1/perms.txt" 2>&1;; esac; cat "$1"/*.txt | grep -v Flora
