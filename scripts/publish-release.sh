#!/usr/bin/env bash
# Run on the trusted runner with GH_TOKEN, never with the signing key.
set +x
set -euo pipefail
export LC_ALL=C.UTF-8
fail() { echo "ERROR: $*" >&2; exit 1; }

[[ "${GITHUB_REPOSITORY:-}" == Ivseznayfews/zuojia-bin && "${GITHUB_REF:-}" == refs/heads/main &&
   "${GITHUB_SHA:-}" =~ ^[a-f0-9]{40}$ && "${GITHUB_RUN_ID:-}" =~ ^[1-9][0-9]*$ ]] ||
    fail 'Only a trusted main workflow run may publish.'
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(awk '$1 == "pkgver" { print $3 }' "$root/.SRCINFO")-$(awk '$1 == "pkgrel" { print $3 }' "$root/.SRCINFO")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+-[1-9][0-9]*$ ]] || fail 'Invalid .SRCINFO version.'
tag="authorwrite-$version"
api="repos/$GITHUB_REPOSITORY"

check_main_and_tag() {
    local head refs
    head="$(gh api "$api/git/ref/heads/main" --jq .object.sha)"
    [[ "$head" == "$GITHUB_SHA" ]] || fail 'main changed. Review and rebuild its current tip.'
    refs="$(gh api "$api/git/matching-refs/tags/$tag")"
    jq -e --arg ref "refs/tags/$tag" 'type == "array" and all(.[]; .ref != $ref)' <<< "$refs" >/dev/null ||
        fail "Tag $tag already exists. Review the release or increment pkgrel."
}

# A YAML environment reference can otherwise create an unprotected environment.
environment="$(gh api "$api/environments/authorwrite-release")"
env_id="$(jq -er 'select(any(.protection_rules[]; .type == "required_reviewers" and
    (.reviewers | length) > 0)) | .id' <<< "$environment")" ||
    fail 'Configure required reviewers for authorwrite-release before enabling publication.'
gh api "$api/actions/runs/$GITHUB_RUN_ID/approvals" |
    jq -e --argjson id "$env_id" 'any(.[]; .state == "approved" and any(.environments[]; .id == $id))' >/dev/null ||
    fail 'No approval found for authorwrite-release on this run.'
check_main_and_tag

# Include drafts and previous pages. Do not accidentally promote an older run.
releases="$(gh api --paginate --slurp "$api/releases?per_page=100")"
jq -e --arg tag "$tag" '
    def version: sub("^authorwrite-"; "") | split("-") | (.[0] | split(".")) + [.[1]] | map(tonumber);
    all(.[][]; .tag_name != $tag and
        (if (.draft or .prerelease or (.tag_name | test("^authorwrite-[0-9]+[.][0-9]+[.][0-9]+-[0-9]+$") | not))
         then true else (.tag_name | version) < ($tag | version) end))' <<< "$releases" >/dev/null ||
    fail "Release or draft $tag exists, or a newer stable version was published. Review before retrying."
if [[ "${1:-}" == --preflight ]]; then
    echo "Approved for signing: $tag ($GITHUB_SHA)"
    exit 0
fi

dist="${1:?Usage: publish-release.sh --preflight | DIST_DIR}"
cd -- "$dist"
# The offline signer has already checked this fingerprint against the environment.
verified="$(bash "$root/scripts/verify-release.sh" . "$(<authorwrite-repo-key.fingerprint)")"
mapfile -t assets <<< "$verified"
[[ -f "authorwrite-bin-$version-x86_64.pkg.tar.zst" ]] || fail 'Wrong package for this tag.'
grep -Fqx -- "- [Source commit $GITHUB_SHA](https://github.com/$GITHUB_REPOSITORY/commit/$GITHUB_SHA)" RELEASE-NOTES.md ||
    fail 'Release notes do not match the approved commit.'
expected="$(
    for name in "${assets[@]}"; do
        jq -n --arg name "$name" --argjson size "$(stat -c %s "$name")" \
            --arg digest "sha256:$(sha256sum "$name" | cut -d' ' -f1)" \
            '{name: $name, size: $size, digest: $digest, state: "uploaded"}'
    done | jq -s 'sort_by(.name)'
)"

: "${GH_TOKEN:?Missing GitHub release token}"
draft="$(gh api --method POST "$api/releases" -f tag_name="$tag" -f target_commitish="$GITHUB_SHA" \
    -f name="AuthorWrite $version (Arch Linux repository)" -F body=@RELEASE-NOTES.md -F draft=true)"
draft_id="$(jq -er 'select(.draft == true) | .id' <<< "$draft")"
[[ "$draft_id" =~ ^[1-9][0-9]*$ ]] || fail 'GitHub did not return a draft ID.'
echo "Created draft $draft_id. If upload fails, inspect the draft before retrying."
# Bind every upload to the new draft, without resolving the tag a second time.
upload_url="$(jq -er '.upload_url' <<< "$draft")"
[[ "$upload_url" == "https://uploads.github.com/$api/releases/$draft_id/assets{?name,label}" ]] ||
    fail "Unexpected upload URL for draft $draft_id."
for name in "${assets[@]}"; do
    status="$(curl -qfsS --proto '=https' --connect-timeout 15 --max-time 900 \
        --request POST --upload-file "$name" --header 'Content-Type: application/octet-stream' \
        --header @- --output /dev/null --write-out '%{http_code}' \
        "${upload_url%%\{*}?name=$name" <<< "Authorization: Bearer $GH_TOKEN")" ||
        fail "Cannot upload $name to draft $draft_id. It has not been published."
    [[ "$status" == 201 ]] || fail "Upload of $name to draft $draft_id returned HTTP $status."
done
gh api "$api/releases/$draft_id" |
    jq -e --arg tag "$tag" --arg sha "$GITHUB_SHA" --argjson assets "$expected" '
        .draft == true and .prerelease == false and .tag_name == $tag and .target_commitish == $sha
        and ([.assets[] | {name, size, digest, state}] | sort_by(.name)) == $assets' >/dev/null ||
    fail "Draft $draft_id metadata or asset digest mismatch. It has not been published."

check_main_and_tag
gh api --method PATCH "$api/releases/$draft_id" -F draft=false -f make_latest=true --silent
gh api "$api/releases/latest" |
    jq -e --argjson id "$draft_id" --arg tag "$tag" '.id == $id and .tag_name == $tag' >/dev/null ||
    fail "Release was published. Inspect the latest pointer for $tag before any retry."
echo "Published $tag. Checking public client downloads..."
for name in "${assets[@]}"; do
    actual="$(curl -qfsSL --proto '=https' --retry 3 --retry-all-errors --connect-timeout 15 --max-time 900 \
        "https://github.com/$GITHUB_REPOSITORY/releases/latest/download/$name" | sha256sum)"
    [[ "${actual%% *}" == "$(sha256sum "$name" | cut -d' ' -f1)" ]] ||
        fail "Published asset download mismatch: $name. Inspect latest immediately."
done
echo "Verified all public downloads for $tag."
