#!/bin/bash
set -e

echo "🐕 Building DoggoBlocker..."

# Clean previous builds
rm -rf build

# Build the executable
swift build -c release

# Create the app bundle structure
APP_NAME="DoggoBlocker"
APP_BUNDLE="build/${APP_NAME}.app"

# Create bundle directories
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

# Copy the binary
cp .build/release/${APP_NAME} "${APP_BUNDLE}/Contents/MacOS/"

# Copy breed definitions and images
cp -R Sources/DoggoBlocker/Resources/Breeds "${APP_BUNDLE}/Contents/Resources/"

# Copy Info.plist
cp Info.plist "${APP_BUNDLE}/Contents/Info.plist"

# Set executable permissions
chmod +x "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Code sign with ad-hoc signature (required for macOS apps)
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "✅ Build complete!"
echo "📁 App bundle: ${APP_BUNDLE}"
echo ""
echo "To run the app:"
echo "  open ${APP_BUNDLE}"
echo ""
echo "To install to Applications:"
echo "  cp -r ${APP_BUNDLE} /Applications/"
