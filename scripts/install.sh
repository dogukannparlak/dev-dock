#!/bin/bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_dir"

destination="/Applications/DevDock.app"
if [[ -e "$destination" || -L "$destination" ]]; then
    printf '%s\n' "DevDock already exists at $destination. The installer leaves it in place." >&2
    exit 1
fi

version="$(tr -d '[:space:]' < VERSION)"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf '%s\n' 'VERSION must contain a three-component version number.' >&2
    exit 1
fi

swift build -c release --product DevDock
products="$(swift build -c release --show-bin-path)"
stage="$(mktemp -d "$project_dir/.build/devdock-install.XXXXXX")"
trap 'rm -rf -- "$stage"' EXIT

bundle="$stage/DevDock.app"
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
mv -n "$bundle" /Applications/
if [[ -e "$bundle" ]]; then
    printf '%s\n' "DevDock already exists at $destination. The installer leaves it in place." >&2
    exit 1
fi
printf 'Installed %s\n' "$destination"
