#!/usr/bin/env python3
"""Offline stand-ins for gh and curl. Reject any unanticipated API call."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys

args = sys.argv[1:]
case = os.environ["TEST_CASE"]
tag = os.environ["TEST_TAG"]
sha = os.environ["GITHUB_SHA"]
log = Path(os.environ["TEST_LOG"])
upload = "https://uploads.github.com/repos/Ivseznayfews/zuojia-bin/releases/123/assets"
with log.open("a") as stream:
    print(*args, file=stream)

if Path(sys.argv[0]).name == "curl":
    url = args[-1]
    if "--upload-file" in args:
        name = args[args.index("--upload-file") + 1]
        assert Path(name).is_file() and url == f"{upload}?name={name}"
        assert args[args.index("--request") + 1] == "POST"
        assert "@-" in args and sys.stdin.read() == "Authorization: Bearer " + os.environ["GH_TOKEN"] + "\n"
        if case == "upload-failure":
            sys.exit(22)
        print(302 if case == "upload-redirect" else 201)
        sys.exit(0)
    assert url.startswith("https://github.com/Ivseznayfews/zuojia-bin/releases/latest/download/")
    with Path(url.split("/")[-1]).open("rb") as asset:
        shutil.copyfileobj(asset, sys.stdout.buffer)
    sys.exit(0)

assert args[0] == "api"
endpoint = next(arg for arg in args if arg.startswith("repos/Ivseznayfews/zuojia-bin/")).split("/", 3)[3]
if endpoint == "environments/authorwrite-release":
    rule = {"type": "required_reviewers", "reviewers": [{"type": "User"}]}
    print(json.dumps({"id": 10, "protection_rules": [] if case == "unprotected" else [rule]}))
elif endpoint.endswith("/approvals"):
    print("[]" if case == "unapproved" else '[{"state":"approved","environments":[{"id":10}]}]')
elif endpoint == "git/ref/heads/main":
    print("outdated" if case == "stale" else sha)
elif endpoint == f"git/matching-refs/tags/{tag}":
    conflict = case == "duplicate" or case == "tag-race" and log.read_text().count(endpoint) > 1
    print(json.dumps([{"ref": "refs/tags/" + tag}] if conflict else []))
elif endpoint.startswith("releases?"):
    previous = {"draft": case == "draft", "tag_name": tag if case == "draft" else "authorwrite-999.0.0-1"}
    print(json.dumps([[], [previous]] if case in {"draft", "downgrade"} else [[]]))
elif endpoint == "releases" and "POST" in args:
    assert "draft=true" in args and f"tag_name={tag}" in args and f"target_commitish={sha}" in args
    if case == "wrong-upload-host":
        upload = upload.replace("uploads.github.com", "example.invalid")
    print(json.dumps({"id": 123, "draft": True, "upload_url": upload + "{?name,label}"}))
elif endpoint == "releases/123" and "PATCH" in args:
    assert "make_latest=true" in args and "draft=false" in args and case == "success"
elif endpoint == "releases/123":
    assets = []
    for path in Path.cwd().iterdir():
        with path.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        assets.append({"name": path.name, "size": path.stat().st_size, "state": "uploaded",
                       "digest": "sha256:" + digest})
    if case == "missing":
        assets.pop()
    if case == "wrong-digest":
        assets[-1]["digest"] = "sha256:wrong"
    print(json.dumps({"draft": True, "prerelease": False, "tag_name": tag,
                      "target_commitish": sha, "assets": assets}))
elif endpoint == "releases/latest":
    print(json.dumps({"id": 123, "tag_name": tag}))
else:
    raise SystemExit("Unexpected call: " + repr(args))
