#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=redfullmoon209-debug/ThreeAges
run=$(gh run list -R "$repo" --workflow web-preview.yml --branch main --status success --limit 1 --json databaseId --jq '.[0].databaseId // empty')
if [ -z "$run" ]; then
  echo "No successful Chrome preview build yet. See https://github.com/$repo/actions/workflows/web-preview.yml"
  exit 1
fi
target=.browser-build/$run
if [ ! -f "$target/index.html" ]; then
  mkdir -p "$target"
  gh run download "$run" -R "$repo" -n ThreeAges_Chrome -D "$target"
fi
test -f "$target/index.html"
echo "Serving Chrome preview from build $run on port 8000. Keep visibility Private."
exec python3 -m http.server 8000 --bind 0.0.0.0 --directory "$target"
