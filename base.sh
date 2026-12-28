#!/var/jb/bin/sh
# A fingerprint of everything an update in the home folder can't change: the launcher, the rights, Info.plist and the icons.
cd "$(dirname "$0")" && { cat launcher/main.m src/KDVersions.h entitlements.plist Resources/*.png; grep -v -e CFBundleShortVersionString -e CFBundleVersion Resources/Info.plist; } | cksum | cut -d' ' -f1
