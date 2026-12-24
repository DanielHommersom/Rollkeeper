#!/bin/sh
# Builds native/bin: the iOS framework (device + simulator) and a macOS library for testing in the editor.
set -e
cd "$(dirname "$0")"
NAME=RollkeeperNative
TMP=$(mktemp -d)
build() { # sdk, target triple, output binary, extra linker flags
	SDK=$(xcrun --sdk "$1" --show-sdk-path)
	xcrun --sdk "$1" clang -c -O2 -fvisibility=hidden -target "$2" -isysroot "$SDK" src/bridge.c -o "$TMP/bridge-$2.o"
	mkdir -p "$(dirname "$3")"
	xcrun --sdk "$1" swiftc -O -swift-version 5 -module-name $NAME -parse-as-library -emit-library -target "$2" -sdk "$SDK" \
		-import-objc-header src/bridge.h src/Store.swift "$TMP/bridge-$2.o" $4 -o "$3"
}
framework() { # folder, binary parts...
	DIR=$1/$NAME.framework; shift
	mkdir -p "$DIR"
	lipo -create "$@" -output "$DIR/$NAME"
	cat > "$DIR/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>$NAME</string>
<key>CFBundleIdentifier</key><string>nl.digitaldiamonds.rollkeeper.native</string>
<key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundlePackageType</key><string>FMWK</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>MinimumOSVersion</key><string>15.0</string>
</dict></plist>
PLIST
}
RPATH="-Xlinker -install_name -Xlinker @rpath/$NAME.framework/$NAME"
build iphoneos arm64-apple-ios15.0 "$TMP/device/$NAME" "$RPATH"
build iphonesimulator arm64-apple-ios15.0-simulator "$TMP/sim-arm/$NAME" "$RPATH"
build iphonesimulator x86_64-apple-ios15.0-simulator "$TMP/sim-x86/$NAME" "$RPATH"
framework "$TMP/ios" "$TMP/device/$NAME"
framework "$TMP/simulator" "$TMP/sim-arm/$NAME" "$TMP/sim-x86/$NAME"
rm -rf bin && mkdir bin
xcodebuild -create-xcframework -framework "$TMP/ios/$NAME.framework" -framework "$TMP/simulator/$NAME.framework" -output bin/$NAME.xcframework
build macosx arm64-apple-macos13.0 bin/lib$NAME.macos.dylib ""
rm -rf "$TMP"
