#!/bin/bash
set -euo pipefail

# Packt die App (DoMa Talk.app) in einen Installer (.pkg) für das macOS-Installationsprogramm.
# Gegenüber der DMG kann der Installer etwas, das ein Disk-Image nicht kann:
# - Läuft DoMa Talk noch, bietet er "Programme schließen und fortfahren" an und beendet die
#   App ordentlich, bevor er sie ersetzt (must-close in der Distribution).
# - Nach der Installation startet DoMa Talk von selbst für den angemeldeten Benutzer.
# - Die App landet immer in /Applications, auch wenn irgendwo anders eine Kopie liegt.
# Einstellungen, Schlüsselbund und Modelle (auch auf einer externen SSD) bleiben, wie sie sind.
#
# Verwendung: scripts/make-pkg.sh [Pfad/zu/App.app] [Zielordner]
#   Standard: die App von ./build.sh im Repo-Ordner (Name aus project.yml) nach ./dist
#
# Läuft nur auf macOS (pkgbuild, productbuild, PlistBuddy).

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DEFAULT_NAME="$(sed -n 's/^ *PRODUCT_NAME: *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$REPO_DIR/BlitztextMac/project.yml" | head -1)"
APP_PATH="${1:-$REPO_DIR/$DEFAULT_NAME.app}"
OUT_DIR="${2:-$REPO_DIR/dist}"

if [ ! -d "$APP_PATH" ]; then
    echo "❌ App nicht gefunden: $APP_PATH"
    echo "   Zuerst ./build.sh ausführen oder den Pfad zur App angeben."
    exit 1
fi

APP_PATH="$(cd "$(dirname "$APP_PATH")" && pwd)/$(basename "$APP_PATH")"
APP_NAME="$(basename "$APP_PATH" .app)"
INFO_PLIST="$APP_PATH/Contents/Info.plist"
plist_value() { /usr/libexec/PlistBuddy -c "Print :$1" "$INFO_PLIST"; }
VERSION="$(plist_value CFBundleShortVersionString)"
BUNDLE_ID="$(plist_value CFBundleIdentifier)"
EXECUTABLE="$(plist_value CFBundleExecutable)"
# Own identifier for the receipt; never app.blitztext.*, which the app reads as
# "installed by Blackboat's Jamf" (BlitztextInstallLocationService.isManagedByJamf).
PKG_ID="$BUNDLE_ID.pkg"

mkdir -p "$OUT_DIR"
OUT_DIR="$(cd "$OUT_DIR" && pwd)"
# No spaces in the file name: "DoMa Talk" becomes DoMa-Talk-1.21.1.pkg.
PKG_PATH="$OUT_DIR/${APP_NAME// /-}-$VERSION.pkg"
rm -f "$PKG_PATH"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

echo "📦 Baue Installer für $APP_NAME $VERSION ($BUNDLE_ID) ..."

# Payload: the app at /Applications/<Name>.app.
ROOT="$WORK_DIR/root"
mkdir -p "$ROOT/Applications"
ditto "$APP_PATH" "$ROOT/Applications/$APP_NAME.app"

# Without this, Installer "upgrades" a copy it finds anywhere else (Downloads, an SSD)
# instead of putting the app into /Applications.
COMPONENT_PLIST="$WORK_DIR/component.plist"
pkgbuild --analyze --root "$ROOT" "$COMPONENT_PLIST" >/dev/null
/usr/libexec/PlistBuddy -c "Set :0:BundleIsRelocatable false" "$COMPONENT_PLIST"

# After the install: start the app again for whoever is logged in. Installer closed it
# before (must-close below); if it still runs (a command-line install skips that dialog),
# `open` would only bring the old copy forward, so it is left alone then.
SCRIPTS="$WORK_DIR/scripts"
mkdir -p "$SCRIPTS"
cat > "$SCRIPTS/postinstall" <<EOF
#!/bin/bash
# Written by scripts/make-pkg.sh. Runs as root after the payload is in place.
APP="\${3%/}/Applications/$APP_NAME.app"
user="\$(/usr/bin/stat -f%Su /dev/console)"
case "\$user" in
    ""|root|loginwindow|_mbsetupuser) exit 0 ;;
esac
if /usr/bin/pgrep -x "$EXECUTABLE" >/dev/null 2>&1; then
    exit 0
fi
uid="\$(/usr/bin/id -u "\$user")"
/bin/launchctl asuser "\$uid" /usr/bin/sudo -u "\$user" /usr/bin/open "\$APP" || true
exit 0
EOF
chmod 755 "$SCRIPTS/postinstall"

COMPONENT="component.pkg"
pkgbuild \
    --root "$ROOT" \
    --component-plist "$COMPONENT_PLIST" \
    --scripts "$SCRIPTS" \
    --identifier "$PKG_ID" \
    --version "$VERSION" \
    --install-location / \
    "$WORK_DIR/$COMPONENT" >/dev/null

# The app must be in the payload at its final place.
PAYLOAD_FILES="$(pkgutil --payload-files "$WORK_DIR/$COMPONENT")"
grep -qxE "(\./)?Applications/$APP_NAME\.app/Contents/MacOS/$EXECUTABLE" <<<"$PAYLOAD_FILES" \
    || { echo "❌ App fehlt im Paket"; exit 1; }

# Distribution: one hidden choice, both architectures (otherwise a Mac with Apple chip
# offers Rosetta first), the system volume only, and the running app is closed first.
DISTRIBUTION="$WORK_DIR/distribution.xml"
cat > "$DISTRIBUTION" <<EOF
<?xml version="1.0" encoding="utf-8" standalone="no"?>
<installer-gui-script minSpecVersion="2">
    <title>$APP_NAME</title>
    <options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
    <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
    <choices-outline>
        <line choice="default">
            <line choice="$PKG_ID"/>
        </line>
    </choices-outline>
    <choice id="default"/>
    <choice id="$PKG_ID" visible="false">
        <pkg-ref id="$PKG_ID"/>
    </choice>
    <pkg-ref id="$PKG_ID" version="$VERSION" onConclusion="none">$COMPONENT</pkg-ref>
    <pkg-ref id="$PKG_ID">
        <must-close>
            <app id="$BUNDLE_ID"/>
        </must-close>
    </pkg-ref>
</installer-gui-script>
EOF

productbuild \
    --distribution "$DISTRIBUTION" \
    --package-path "$WORK_DIR" \
    "$PKG_PATH" >/dev/null

# Check the finished package: the distribution closes the app, the script is registered.
CHECK_DIR="$WORK_DIR/check"
pkgutil --expand "$PKG_PATH" "$CHECK_DIR"
grep -q "<app id=\"$BUNDLE_ID\"/>" "$CHECK_DIR/Distribution" \
    || { echo "❌ must-close fehlt in der Distribution"; exit 1; }
grep -q "postinstall" "$CHECK_DIR/$COMPONENT/PackageInfo" \
    || { echo "❌ postinstall fehlt im Paket"; exit 1; }

echo "✅ Installer fertig: $PKG_PATH ($(du -h "$PKG_PATH" | cut -f1))"
