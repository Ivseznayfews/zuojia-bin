# Maintainer: Ivseznayfews

pkgname=authorwrite-bin
pkgver=5.24.0
pkgrel=6
pkgdesc="Unofficial AuthorWrite launcher that downloads the verified client from Yuewen"
arch=('x86_64')
url="https://zuojia.write.qq.com/"
license=('LicenseRef-Unknown')

depends=(
    'bash'
    'python'
    'curl'
    'jq'
    'libarchive'
    'hicolor-icon-theme'
    'glibc'
    'gcc-libs'
    'glib2'
    'gtk3'
    'libnotify'
    'nss'
    'nspr'
    'libxss'
    'libxtst'
    'xdg-utils'
    'at-spi2-core'
    'util-linux-libs'
    'libsecret'
    'libcups'
    'alsa-lib'
    'mesa'
    'libxkbcommon'
    'libx11'
    'libxcb'
    'libxcomposite'
    'libxdamage'
    'libxext'
    'libxfixes'
    'libxrandr'
    'dbus'
    'systemd-libs'
    'expat'
    'cairo'
    'pango'
)

optdepends=(
    'libappindicator: System tray support'
)

provides=("authorwrite=${pkgver}")
conflicts=('authorwrite')

options=('!strip' '!debug')

# Custom downloader for Yuewen's temporary signed URLs.
DLAGENTS+=(
    "authorwrite::/usr/bin/bash ${startdir}/download.sh %u %o"
)

source=(
    'download.sh'
    'authorwrite.py'
    'authorwrite-compat'
    'authorwrite.desktop'
    'authorwrite.svg'
    "authorwrite://authorwrite_${pkgver}_amd64.deb"
)

noextract=("authorwrite_${pkgver}_amd64.deb")

sha256sums=(
    '74cc4809e2b5213414f1cc993d4cf45032a919fa2c3c54ab7c2ec0dbfbe0565d'
    '8913f789a6d8a6852134f570944aa9fe11f3b309cb6e2fd3c7941e497f106639'
    'ac50d16b58546b7841cf39e5c960136f969d0f3287a260b9b8bbbcb0ab34b47f'
    'a3c184b195ddea7f4710bab1ea0b024f4af4df0e6a995c1ac2a1230dfa394937'
    '05c14cd02da9f547bb36005b511280e1a63be21ba6e32d900155c62d44f1c124'
    'b4affcd66059f6aa84a47d6791ecfa6b6bcb60167047a4cf83879a98867cdad8'
)

check() {
    # Exercise the installer against the actual pinned DEB without starting it.
    python3 -I - "authorwrite_${pkgver}_amd64.deb" "${sha256sums[-1]}" <<'PYTHON'
from pathlib import Path
import runpy
import sys
import tempfile

with tempfile.TemporaryDirectory(dir=".") as tmp:
    runpy.run_path("authorwrite.py")["unpack"](Path(sys.argv[1]), Path(tmp) / "app", sys.argv[2])
PYTHON
}

package() {
    # Only project-owned files and the digest enter the Arch package.
    local app="$pkgdir/opt/作家助手"
    install -Dm755 authorwrite.py "$app/authorwrite"
    install -Dm644 download.sh "$app/download.sh"
    printf '%s\n' "$pkgver" "${sha256sums[-1]}" > "$app/upstream"
    install -Dm755 authorwrite-compat "$pkgdir/usr/bin/authorwrite-compat"
    ln -s "/opt/作家助手/authorwrite" "$pkgdir/usr/bin/authorwrite"
    ln -s "/opt/作家助手/authorwrite" "$pkgdir/usr/bin/authorwrite-prepare"
    install -Dm644 authorwrite.desktop "$pkgdir/usr/share/applications/authorwrite.desktop"
    install -Dm644 authorwrite.svg "$pkgdir/usr/share/icons/hicolor/scalable/apps/authorwrite.svg"
}
