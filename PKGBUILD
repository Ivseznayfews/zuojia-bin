# Maintainer: Ivseznayfews

pkgname=authorwrite-bin
pkgver=5.24.0
pkgrel=5
pkgdesc="Yuewen AuthorWrite - Professional novel writing and publishing tool"
arch=('x86_64')
url="https://zuojia.write.qq.com/"
license=('LicenseRef-Unknown')

depends=(
    'bash'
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

makedepends=(
    'curl'
    'jq'
    'binutils'
    'libarchive'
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
    "authorwrite://authorwrite_${pkgver}_amd64.deb"
)

noextract=("authorwrite_${pkgver}_amd64.deb")

sha256sums=(
    '74cc4809e2b5213414f1cc993d4cf45032a919fa2c3c54ab7c2ec0dbfbe0565d'
    'b4affcd66059f6aa84a47d6791ecfa6b6bcb60167047a4cf83879a98867cdad8'
)

package() {
    local deb="authorwrite_${pkgver}_amd64.deb"

    # Extract the application payload.
    ar p "$srcdir/$deb" data.tar.xz > "$srcdir/data.tar.xz"
    bsdtar -xf "$srcdir/data.tar.xz" -C "$pkgdir"

    # Main launcher.
    install -d "$pkgdir/usr/bin"
    ln -s "/opt/作家助手/authorwrite" \
        "$pkgdir/usr/bin/authorwrite"

    # Chromium sandbox permissions.
    chmod 0755 "$pkgdir/opt/作家助手/chrome-sandbox"

    # Enable the normal sandbox in the standard desktop entry.
    find "$pkgdir/usr/share/applications" \
        -type f -name '*.desktop' \
        -exec sed -i 's/ --no-sandbox / /g' {} +

    # Compatibility launcher.
    cat > "$pkgdir/usr/bin/authorwrite-compat" <<'LAUNCHER'
#!/usr/bin/bash
echo "WARNING: Chromium sandbox is disabled. Compatibility mode." >&2

export GTK_IM_MODULE=fcitx
export XMODIFIERS=@im=fcitx

exec "/opt/作家助手/authorwrite" \
    --ozone-platform=x11 \
    --disable-gpu \
    --disable-dev-shm-usage \
    --no-sandbox "$@"
LAUNCHER

    chmod 0755 "$pkgdir/usr/bin/authorwrite-compat"

    # Keep original desktop entry and use compatibility launcher.
    local desktop
    desktop="$(find "$pkgdir/usr/share/applications" \
        -maxdepth 1 -type f -name '*.desktop' -print -quit)"

    if [[ -z "$desktop" ]]; then
        echo "ERROR: Original desktop entry not found." >&2
        return 1
    fi

   # Use compatibility launcher as the default desktop entry.
   sed -i 's|^Exec=.*|Exec=/usr/bin/authorwrite-compat %U|' "$desktop"

}
