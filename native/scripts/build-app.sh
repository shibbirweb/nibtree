#!/bin/sh
# Builds "Nibtree Native.app" for release into native/build and zips it as nibtree-native.zip. Apple Silicon only and
# signed "ad hoc" (no Apple account) until the app is released.
set -e
cd "$(dirname "$0")/../.."
version=$(sed -n 's/^version = "\(.*\)"/\1/p' src-tauri/Cargo.toml | head -n 1)
if [ -z "$version" ]; then
  echo "No version in src-tauri/Cargo.toml" >&2
  exit 1
fi
out=native/build
app="$out/Nibtree Native.app"

core_flags=$(sh native/scripts/core.sh --release)
# The flags are several words, none with a space inside.
# shellcheck disable=SC2086
swift build --package-path native/App -c release --product NibtreeNative -Xswiftc -warnings-as-errors $core_flags
bin=$(swift build --package-path native/App -c release --show-bin-path)

rm -rf "$out"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/NibtreeNative" "$app/Contents/MacOS/NibtreeNative"
cp src-tauri/icons/icon.icns "$app/Contents/Resources/icon.icns"
# The icon sets of the current app, with the license of Material Icon Theme.
cp -R static/file-icons "$app/Contents/Resources/file-icons"
for file in minimal/map.json material/map.json material/LICENSE; do
  if [ ! -s "$app/Contents/Resources/file-icons/$file" ]; then
    echo "No $file in static/file-icons" >&2
    exit 1
  fi
done
# The name and the id are the ones in native/Kit/Sources/NibtreeKit/AppInfo.swift. A bundle version holds only numbers.
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>NibtreeNative</string>
  <key>CFBundleIconFile</key><string>icon</string>
  <key>CFBundleIdentifier</key><string>io.github.shibbirweb.nibtree-native</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>Nibtree Native</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>${version%%-*}</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST
plutil -lint "$app/Contents/Info.plist"

codesign --force --sign - "$app"
# ditto keeps the bit that makes a file a program, which upload-artifact alone would lose.
ditto -c -k --keepParent "$app" "$out/nibtree-native.zip"
echo "Built $app $version"
