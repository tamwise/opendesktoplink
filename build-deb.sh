#!/usr/bin/env bash
#
# build-deb.sh - compile OpenDesktopLink and package it as a .deb
#
# Usage:
#   ./build-deb.sh [version]
#
# Produces:  dist/opendesktoplink_<version>_<arch>.deb
#
# Requires:  fpc, dpkg-deb, gzip
# Optional:  lintian, desktop-file-validate (used only if present)

set -euo pipefail

# ---------------------------------------------------------------------------
# Package metadata - edit these to taste.
# ---------------------------------------------------------------------------
PKG="opendesktoplink"                 # binary + package name (lowercase)
VERSION="${1:-1.0.0}"                 # override on the command line if you like
REVISION="1"                          # Debian revision
MAINTAINER="Mark Wood <mark.wood@geekspace.org>"
SECTION="utils"
PRIORITY="optional"
DEPENDS="xdg-utils, desktop-file-utils"   # xdg-open at runtime; desktop-file-utils for MIME registration
HOMEPAGE="https://www.geekspace.org"
SHORT_DESC="open the URL from a .desktop link file"

# ---------------------------------------------------------------------------
# Paths - resolved relative to this script, so cwd does not matter.
# ---------------------------------------------------------------------------
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/opendesktoplink.pas"
MAN="$HERE/opendesktoplink.1"
DESKTOP="$HERE/opendesktoplink.desktop"
README="$HERE/README.md"
LICENSE="$HERE/LICENSE"
BUILD="$HERE/build"
STAGE="$BUILD/pkgroot"
DIST="$HERE/dist"

DEB_VERSION="${VERSION}-${REVISION}"
ARCH="$(dpkg --print-architecture)"
DEB_FILE="$DIST/${PKG}_${DEB_VERSION}_${ARCH}.deb"

# ---------------------------------------------------------------------------
# Sanity checks.
# ---------------------------------------------------------------------------
for tool in fpc dpkg-deb gzip; do
  command -v "$tool" >/dev/null 2>&1 || { echo "error: '$tool' not found in PATH" >&2; exit 1; }
done
for f in "$SRC" "$MAN" "$DESKTOP" "$README" "$LICENSE"; do
  [ -f "$f" ] || { echo "error: required file not found: $f" >&2; exit 1; }
done

# Validate the desktop entry early if the validator is available.
if command -v desktop-file-validate >/dev/null 2>&1; then
  echo ">> Validating desktop entry"
  desktop-file-validate "$DESKTOP"
fi

echo ">> Cleaning build tree"
rm -rf "$BUILD"
mkdir -p "$STAGE" "$DIST"

# ---------------------------------------------------------------------------
# 1. Compile (optimised, smart-linked, stripped).
# ---------------------------------------------------------------------------
echo ">> Compiling $PKG ($DEB_VERSION, $ARCH)"
fpc -O2 -XX -CX -Xs -FE"$BUILD" -FU"$BUILD" -o"$BUILD/$PKG" "$SRC" >/dev/null

# ---------------------------------------------------------------------------
# 2. Lay out the install tree.
# ---------------------------------------------------------------------------
echo ">> Staging files"
install -D -m 0755 "$BUILD/$PKG" "$STAGE/usr/bin/$PKG"

# Desktop entry (registers the application/x-desktop MIME handler).
install -D -m 0644 "$DESKTOP" "$STAGE/usr/share/applications/$PKG.desktop"

# Man page: substitute @VERSION@, then gzip -9n (no timestamp/name in header).
mkdir -p "$STAGE/usr/share/man/man1"
sed "s/@VERSION@/$VERSION/g" "$MAN" | gzip -9n > "$STAGE/usr/share/man/man1/$PKG.1.gz"
chmod 0644 "$STAGE/usr/share/man/man1/$PKG.1.gz"

# Documentation: README, LICENSE, copyright, changelog.
DOCDIR="$STAGE/usr/share/doc/$PKG"
mkdir -p "$DOCDIR"
install -m 0644 "$README"  "$DOCDIR/README.md"
install -m 0644 "$LICENSE" "$DOCDIR/LICENSE"

# Machine-readable copyright (GPL-3+, referencing the system license text).
cat > "$DOCDIR/copyright" <<EOF
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: OpenDesktopLink

Files: *
Copyright: 2026 Mark Wood
License: GPL-3+

License: GPL-3+
 This program is free software: you can redistribute it and/or modify it
 under the terms of the GNU General Public License as published by the Free
 Software Foundation, either version 3 of the License, or (at your option)
 any later version.
 .
 This program is distributed in the hope that it will be useful, but WITHOUT
 ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
 FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
 more details.
 .
 You should have received a copy of the GNU General Public License along
 with this program.  If not, see <https://www.gnu.org/licenses/>.
 .
 On Debian systems, the complete text of the GNU General Public License
 version 3 can be found in "/usr/share/common-licenses/GPL-3".
EOF
chmod 0644 "$DOCDIR/copyright"

cat > "$DOCDIR/changelog.Debian" <<EOF
$PKG ($DEB_VERSION) unstable; urgency=medium

  * Initial release.

 -- $MAINTAINER  $(date -R)
EOF
gzip -9n "$DOCDIR/changelog.Debian"
chmod 0644 "$DOCDIR/changelog.Debian.gz"

# Lintian override: the static link is intentional. FPC produces a
# self-contained binary with no shared-library coupling, which keeps the
# tool working across libc upgrades. If you switch to dynamic linking,
# delete this override (and add the resulting libc6 dep to DEPENDS).
mkdir -p "$STAGE/usr/share/lintian/overrides"
cat > "$STAGE/usr/share/lintian/overrides/$PKG" <<EOF
# Intentional: small self-contained utility, no shared-library coupling.
$PKG: statically-linked-binary [usr/bin/$PKG]
EOF
chmod 0644 "$STAGE/usr/share/lintian/overrides/$PKG"

# ---------------------------------------------------------------------------
# 3. Maintainer scripts: refresh the MIME/desktop database on install/remove.
#    update-desktop-database rebuilds mimeinfo.cache so the application/x-desktop
#    handler shows up under "Open With". Guarded so the package is not broken
#    if desktop-file-utils is somehow absent.
# ---------------------------------------------------------------------------
echo ">> Writing maintainer scripts"
mkdir -p "$STAGE/DEBIAN"

cat > "$STAGE/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "configure" ] && command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
exit 0
EOF

cat > "$STAGE/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "remove" ] && command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database -q /usr/share/applications || true
fi
exit 0
EOF

chmod 0755 "$STAGE/DEBIAN/postinst" "$STAGE/DEBIAN/postrm"

# ---------------------------------------------------------------------------
# 4. Control file + installed-size.
# ---------------------------------------------------------------------------
echo ">> Writing control"
INSTALLED_KB="$(du -ks "$STAGE/usr" | cut -f1)"

{
  echo "Package: $PKG"
  echo "Version: $DEB_VERSION"
  echo "Architecture: $ARCH"
  echo "Maintainer: $MAINTAINER"
  echo "Installed-Size: $INSTALLED_KB"
  echo "Section: $SECTION"
  echo "Priority: $PRIORITY"
  echo "Depends: $DEPENDS"
  [ -n "$HOMEPAGE" ] && echo "Homepage: $HOMEPAGE"
  echo "Description: $SHORT_DESC"
  echo " OpenDesktopLink reads a freedesktop.org .desktop file of Type=Link,"
  echo " extracts the URL key from its [Desktop Entry] group, and opens that"
  echo " URL with xdg-open in the user's preferred web browser."
  echo " ."
  echo " Only link entries are handled; application (.desktop Exec) entries"
  echo " are never executed."
} > "$STAGE/DEBIAN/control"
chmod 0644 "$STAGE/DEBIAN/control"

# ---------------------------------------------------------------------------
# 5. Build the .deb (root:root ownership without needing fakeroot).
# ---------------------------------------------------------------------------
echo ">> Building $DEB_FILE"
dpkg-deb --root-owner-group --build "$STAGE" "$DEB_FILE" >/dev/null

# ---------------------------------------------------------------------------
# 6. Optional lint.
# ---------------------------------------------------------------------------
if command -v lintian >/dev/null 2>&1; then
  echo ">> Running lintian"
  lintian "$DEB_FILE" || true
else
  echo ">> lintian not installed - skipping (install it for QA checks)"
fi

echo
echo "Done: $DEB_FILE"
echo "Install with:  sudo apt install \"$DEB_FILE\""
echo "Set as default handler (per user):"
echo "  xdg-mime default $PKG.desktop application/x-desktop"
