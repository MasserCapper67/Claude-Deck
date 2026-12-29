#!/var/jb/bin/sh
# usage: tests/launcher.sh WORKDIR (absolute)   which version the launcher picks, also when updates are broken; then the real package
cd "$(dirname "$0")/.." && rm -rf "$1" && mkdir -p "$1/app" "$1/v" || exit 1
O=$1; F="-isysroot ../theos/sdks/iPhoneOS16.5.sdk -miphoneos-version-min=15.0"; export KD_VERSIONS="$O/v"
cat > "$O/toy.c" <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#ifndef NOMAIN
int KDMain(int c, char **v) { printf("%s\n", NAME); fflush(stdout); if (CRASH) abort(); if (c > 1) { char p[999]; snprintf(p, 999, "%s/starting", getenv("KD_VERSIONS")); unlink(p); } return 0; }
#endif
C
toy() { clang $F -dynamiclib "$O/toy.c" -DNAME="\"$2\"" -DCRASH=${3:-0} $4 -o "$1" || exit 1; }
clang $F -DKD_TEST -DKD_VERSION='"1.0.0"' launcher/main.m -framework Foundation -framework UIKit -o "$O/app/ClaudeDeck" && ldid -Sentitlements.plist "$O/app/ClaudeDeck" || exit 1
toy "$O/app/Deck.dylib" builtin; add() { mkdir -p "$O/v/$1"; toy "$O/v/$1/Deck.dylib" "$1" "$2" "$3"; }
run() { R=$( ("$O/app/ClaudeDeck" $1) 2>/dev/null | head -1); }
ok() { if [ "$1" = "$2" ]; then echo "PASS $3"; else echo "FAIL $3 (got '$1', expected '$2')"; fi; }
run ok; ok "$R" builtin "without updates the installed version runs"
add 0.9.0; run ok; ok "$R" builtin "an older version is ignored"
add 1.9.0; add 1.10.0; run ok; ok "$R" 1.10.0 "the newest version runs (1.10 is above 1.9)"
[ -e "$O/v/starting" ]; ok $? 1 "a good start leaves no marker"
add 1.11.0 1; run; A=$R; run; B=$R; run ok; ok "$A $B $R" "1.11.0 1.11.0 1.10.0" "one that dies twice is left out"; run ok; ok "$R" 1.10.0 "and stays out"
add 1.12.0; head -c 9000 "$O/v/1.12.0/Deck.dylib" > "$O/v/t"; mv "$O/v/t" "$O/v/1.12.0/Deck.dylib"; run ok; ok "$R" 1.10.0 "a damaged file is left out at once"; [ -e "$O/v/1.12.0/bad" ]; ok $? 0 "and marked"
add 1.13.0 0 -DNOMAIN; run ok; ok "$R" 1.10.0 "a file without our code is left out"
add 1.14.0; chmod 666 "$O/v/1.14.0/Deck.dylib"; run ok; ok "$R" 1.10.0 "a file others can change is not loaded"; chmod 755 "$O/v/1.14.0/Deck.dylib"; chmod 777 "$O/v/1.14.0"; run ok; ok "$R" 1.10.0 "nor from a folder others can change"; rm -r "$O/v/1.14.0"
mkdir "$O/v/1.15.0" "$O/v/.new-1.16.0"; toy "$O/v/.new-1.16.0/Deck.dylib" half; run ok; ok "$R" 1.10.0 "unfinished versions are ignored"
add 1.17.0; run; run ok; ok "$R" 1.17.0 "closing it once during the start is no problem"
chmod 555 "$O/v"; run ok; ok "$R" builtin "if no marker can be written, the installed version runs"; chmod 755 "$O/v"
chmod 777 "$O/v"; run ok; ok "$R" builtin "nothing is loaded if others can change the versions folder"; chmod 755 "$O/v"
D=$(ls packages/*_"$(sed -n 's/^Version: //p' control)"_*.deb); dpkg-deb -x "$D" "$O/deb"; cat > "$O/host.m" <<'C'
#import <Foundation/Foundation.h>
#import <dlfcn.h>
@interface NSObject (T) + (NSString *)version; + (NSString *)resources; + (NSString *)notes; @end
int main(int c, char **v) { void *h = dlopen(v[1], RTLD_NOW); if (!h) { puts(dlerror()); return 1; } Class u = NSClassFromString(@"KDUpdate"); BOOL t = [NSFileManager.defaultManager fileExistsAtPath:[[u resources] stringByAppendingPathComponent:@"term/term.html"]]; puts([NSString stringWithFormat:@"%d %d %d %@ %d", dlsym(h, "KDMain") != 0, NSClassFromString(@"KDApp") != 0, t, [u version], [u notes].length > 0].UTF8String); }
C
clang -fobjc-arc $F "$O/host.m" -framework Foundation -o "$O/host" && ldid -Sentitlements.plist "$O/host"
ok "$("$O/host" "$O/deb/var/jb/Applications/ClaudeDeck.app/Deck.dylib" 2>/dev/null)" "1 1 1 $(sed -n 's/^Version: //p' control) 1" "the real code in the package loads and finds its files"
ok "$(otool -L "$O/deb/var/jb/Applications/ClaudeDeck.app/ClaudeDeck" | grep -c UIKit.framework)" 1 "the launcher links UIKit, so tweaks are loaded"
ok "$(cat "$O/deb/var/jb/Applications/ClaudeDeck.app/base")" "$(./base.sh)" "the package knows its fingerprint"
