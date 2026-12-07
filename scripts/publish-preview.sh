#!/bin/bash
set -euo pipefail
version="$(python3 scripts/preview-source.py)"
tag="xwincode-preview-v$version"
feed=xwincode-preview-feed
cp xwincode-upstream/src-tauri/icons/128x128.png build/icon.png
cp xwincode-upstream/LICENSE build/LICENSE
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
if git ls-remote --exit-code --heads origin "refs/heads/$feed" >/dev/null; then
  git fetch --depth=1 origin "$feed"
  git worktree add --detach preview-feed FETCH_HEAD
else
  git worktree add --detach preview-feed HEAD
fi

# Promotion is serialized. A re-run can reuse the matching release but can't
# move the public feed backwards or mutate an already released IPA.
if ! gh release view "$tag" >/dev/null 2>&1; then
  gh release create "$tag" build/XWinCodePreview.ipa build/SHA256.txt build/icon.png build/LICENSE \
    --repo "$GITHUB_REPOSITORY" --target "$GITHUB_SHA" --prerelease --latest=false \
    --title "XWinCode Preview $version" \
    --notes "XWinCode Preview for SideStore. Build source: https://github.com/$GITHUB_REPOSITORY/tree/$tag (includes patches and pins the GPL-3.0-or-later upstream source)."
else
  gh release download "$tag" --pattern SHA256.txt --output build/released-SHA256.txt
  cmp build/released-SHA256.txt build/SHA256.txt
fi
cp build/source.json preview-feed/source.next.json
(
  cd preview-feed
  python3 - <<'PY'
import json
import pathlib

current = pathlib.Path("source.json")
incoming = pathlib.Path("source.next.json")
new = json.loads(incoming.read_text())
if current.exists():
    old_versions = json.loads(current.read_text())["apps"][0]["versions"]
    versions = new["apps"][0]["versions"]
    new_build = int(versions[0]["buildVersion"])
    if new_build < int(old_versions[0]["buildVersion"]):
        incoming.unlink()
        raise SystemExit(0)
    versions.extend(item for item in old_versions if int(item["buildVersion"]) != new_build)
current.write_text(json.dumps(new, indent=2) + "\n", encoding="utf-8")
incoming.unlink()
PY
  git add -- source.json
  if ! git diff --cached --quiet; then
    git commit -m "Publish XWinCode Preview $version"
    git push origin "HEAD:refs/heads/$feed"
  fi
)
