#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${ROOT_DIR}/MeowBar.app"
CONTENTS_DIR="${APP_DIR}/Contents"

mkdir -p "${CONTENTS_DIR}/MacOS" "${CONTENTS_DIR}/Resources"

cat > "${CONTENTS_DIR}/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>MeowBar</string>
    <key>CFBundleIdentifier</key>
    <string>com.meowbar.app</string>
    <key>CFBundleName</key>
    <string>MeowBar</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

swiftc -O "${ROOT_DIR}/main.swift" \
    -o "${CONTENTS_DIR}/MacOS/MeowBar" \
    -framework AppKit \
    -framework AVFoundation

if [[ -d "${ROOT_DIR}/Sounds" ]]; then
    mkdir -p "${CONTENTS_DIR}/Resources/Sounds"
    ditto "${ROOT_DIR}/Sounds" "${CONTENTS_DIR}/Resources/Sounds"
fi

xattr -cr "${APP_DIR}"
for attempt in 1 2 3; do
    if xattr -p com.apple.FinderInfo "${APP_DIR}" >/dev/null 2>&1; then
        xattr -d com.apple.FinderInfo "${APP_DIR}"
    fi
    if codesign --force --deep --sign - "${APP_DIR}"; then
        break
    fi
    if [[ "${attempt}" -eq 3 ]]; then
        exit 1
    fi
done
open "${APP_DIR}"
if xattr -p com.apple.FinderInfo "${APP_DIR}" >/dev/null 2>&1; then
    xattr -d com.apple.FinderInfo "${APP_DIR}"
fi
