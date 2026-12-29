#!/var/jb/bin/sh
# usage: tests/run.sh WORKDIR (absolute)   (the live part makes a few small Haiku requests)
cd "$(dirname "$0")/.." && mkdir -p .t "$1" || exit 1
clang -fobjc-arc -Wall -isysroot ../theos/sdks/iPhoneOS16.5.sdk -miphoneos-version-min=15.0 tests/core.m src/KDTheme.m src/KDLook.m src/KDMascots.m src/KDProcess.m src/KDSession.m src/KDModels.m src/KDForm.m src/KDMarkdown.m src/KDTranscript.m src/KDStore.m -framework UIKit -framework Foundation -framework CoreGraphics -framework QuartzCore -o .t/core || exit 1
timeout 40 .t/core local "$1" > "$1/l.txt" 2>&1 & timeout 110 .t/core live "$1" > "$1/v.txt" 2>&1 & timeout 90 .t/core stop "$1" > "$1/s.txt" 2>&1 & wait
cat "$1/l.txt"; echo =======; cat "$1/v.txt"; echo =======; cat "$1/s.txt"
