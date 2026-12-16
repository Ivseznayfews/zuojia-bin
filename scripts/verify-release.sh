#!/usr/bin/env bash
# Print the exact upload allowlist on stdout only after validating the entire bundle.
set -euo pipefail
export LC_ALL=C.UTF-8

fail() { echo "ERROR: $*" >&2; exit 1; }
command -v cmp >/dev/null || fail 'Install diffutils to compare release files.'
write_sums=false
if [[ ${1:-} == --write-sums ]]; then
    write_sums=true
    shift
fi
cd -- "${1:?Usage: verify-release.sh [--write-sums] DIST TRUSTED_PRIMARY_FINGERPRINT}"
fpr="${2:?Missing trusted primary fingerprint}"
[[ "$fpr" =~ ^([A-F0-9]{40}|[A-F0-9]{64})$ ]] || fail 'Expected a full GPG fingerprint.'

shopt -s dotglob nullglob
packages=(authorwrite-bin-*.pkg.tar.zst)
(( ${#packages[@]} == 1 )) || fail 'Expected one package.'
pkg="${packages[0]}"
[[ "$pkg" =~ ^authorwrite-bin-([0-9]+\.[0-9]+\.[0-9]+-[1-9][0-9]*)-x86_64\.pkg\.tar\.zst$ ]] ||
    fail 'Unexpected package name.'
version="${BASH_REMATCH[1]}"
assets=(authorwrite.db authorwrite.db.sig authorwrite.db.tar.zst authorwrite.db.tar.zst.sig
        "$pkg" "$pkg.sig" authorwrite-repo-key.asc authorwrite-repo-key.fingerprint RELEASE-NOTES.md)
for asset in "${assets[@]}"; do
    [[ -f "$asset" && -s "$asset" && ! -L "$asset" ]] || fail "Invalid asset: $asset"
done
if [[ "$write_sums" == true ]]; then
    (set -C; sha256sum "${assets[@]}" > SHA256SUMS)
fi
actual=(*)
(( ${#actual[@]} == ${#assets[@]} + 1 )) || fail 'Unexpected file in release directory.'
[[ -f SHA256SUMS && -s SHA256SUMS && ! -L SHA256SUMS ]] || fail 'Invalid SHA256SUMS.'
sha256sum "${assets[@]}" | cmp - SHA256SUMS || fail 'Checksum list mismatch.'
cmp authorwrite.db authorwrite.db.tar.zst || fail 'Repository databases differ.'
printf '%s\n' "$fpr" | cmp - authorwrite-repo-key.fingerprint || fail 'Published fingerprint mismatch.'

# Verify using only the public material that a client would download.
GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'rm -rf -- "$GNUPGHOME"' EXIT
gpg --batch --dearmor --output "$GNUPGHOME/repo.gpg" authorwrite-repo-key.asc
public="$(gpg --batch --no-autostart --with-colons --show-keys authorwrite-repo-key.asc |
    awk -F: '$1 == "pub" { primary=1 } $1 == "fpr" && primary { print $10; primary=0 }')"
[[ "$public" == "$fpr" ]] || fail 'Public key does not match the trusted primary fingerprint.'
for file in "$pkg" authorwrite.db authorwrite.db.tar.zst; do
    gpgv --keyring "$GNUPGHOME/repo.gpg" --status-fd 1 "$file.sig" "$file" |
        awk -v fpr="$fpr" '$2 == "VALIDSIG" && ($3 == fpr || $NF == fpr) {valid++}
            END {exit valid != 1}' || fail "Invalid signature: $file"
done

desc="$(tar -xOf authorwrite.db "authorwrite-bin-$version/desc")"
field() { awk -v name="%$1%" '$0 == name {getline; print}' <<< "$desc"; }
[[ "$(field FILENAME)" == "$pkg" && "$(field NAME)" == authorwrite-bin &&
   "$(field VERSION)" == "$version" && "$(field ARCH)" == x86_64 &&
   "$(field SHA256SUM)" == "$(sha256sum "$pkg" | cut -d' ' -f1)" &&
   "$(field PGPSIG)" == "$(base64 -w0 "$pkg.sig")" ]] || fail 'Database entry or embedded signature mismatch.'
printf '%s\n' "${assets[@]}" SHA256SUMS
