#!/bin/bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_dir"

version="${DEVDOCK_VERSION:-$(tr -d '[:space:]' < VERSION)}"
date_stamp="${DEVDOCK_DATE:-$(date +%Y-%m-%d)}"
output_dir="${DEVDOCK_OUTPUT_DIR:-$project_dir/dist/builds}"
artifact_name="${DEVDOCK_ARTIFACT_NAME:-DevDock-v${version}-${date_stamp}}"

mkdir -p "$output_dir"
destination="$output_dir/${artifact_name}.app"
rm -rf "$destination"

swift build -c release --product DevDock
products="$(swift build -c release --show-bin-path)"
stage="$(mktemp -d "$project_dir/.build/devdock-local.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT

bundle="$stage/${artifact_name}.app"
resources="$bundle/Contents/Resources"
mkdir -p "$resources" "$bundle/Contents/MacOS" "$stage/DevDock.iconset"
cp "$products/DevDock" "$bundle/Contents/MacOS/DevDock"
cp -R "$products/DevDock_DevDock.bundle" "$resources/"

swiftc -parse-as-library scripts/render-icon.swift -o "$stage/render-icon"
"$stage/render-icon" "$stage/icon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$stage/icon.png" --out "$stage/DevDock.iconset/icon_${size}x${size}.png" >/dev/null
    twice=$((size * 2))
    sips -z "$twice" "$twice" "$stage/icon.png" --out "$stage/DevDock.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$stage/DevDock.iconset" -o "$resources/DevDock.icns"

cat > "$bundle/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>en</string>
        <string>tr</string>
    </array>
    <key>CFBundleExecutable</key><string>DevDock</string>
    <key>CFBundleIconFile</key><string>DevDock.icns</string>
    <key>CFBundleIdentifier</key><string>com.dogukan.devdock</string>
    <key>CFBundleName</key><string>DevDock</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$version</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

plutil -lint "$bundle/Contents/Info.plist"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
mv "$bundle" "$destination"
printf 'Built local artifact: %s\n' "$destination"
