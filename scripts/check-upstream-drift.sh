#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
MANIFEST="${REPO_ROOT}/suite-manifest.json"
JSON_OUT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --manifest)
      MANIFEST="$2"
      shift 2
      ;;
    --json)
      JSON_OUT=1
      shift
      ;;
    -h|--help)
      cat <<'EOF'
Usage: check-upstream-drift.sh [--manifest PATH] [--json]

Reads suite-manifest.json and reports how many commits behind (and ahead of)
upstream each active pocket-distro fork currently is using the GitHub compare API.
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if ! command -v gh >/dev/null 2>&1; then
  echo "error: gh CLI not found in PATH" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 not found in PATH" >&2
  exit 1
fi

if [[ ! -f "$MANIFEST" ]]; then
  echo "error: manifest not found: $MANIFEST" >&2
  exit 1
fi

python3 - "$MANIFEST" "$JSON_OUT" <<'PY'
import json
import subprocess
import sys

manifest_path = sys.argv[1]
json_out = sys.argv[2] == "1"

with open(manifest_path, "r", encoding="utf-8") as f:
    manifest = json.load(f)

results = []

for entry in manifest.get("repos", []):
    repo = entry.get("repo")
    upstream = entry.get("upstream_repo")
    if not repo or not upstream:
        continue

    fork_owner = repo.split("/", 1)[0]
    upstream_branch = entry.get("upstream_branch", "main")
    fork_branch = entry.get("fork_branch", "main")

    compare_endpoint = (
        f"repos/{upstream}/compare/{upstream_branch}...{fork_owner}:{fork_branch}"
    )

    proc = subprocess.run(
        ["gh", "api", compare_endpoint],
        capture_output=True,
        text=True,
    )

    if proc.returncode != 0:
        results.append(
            {
                "wave": entry.get("wave"),
                "name": entry.get("name"),
                "repo": repo,
                "fork_branch": fork_branch,
                "upstream_repo": upstream,
                "upstream_branch": upstream_branch,
                "status": "error",
                "behind": None,
                "ahead": None,
                "upstream_sha": None,
                "error": proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else "gh api failed",
            }
        )
        continue

    data = json.loads(proc.stdout)
    merge_base = data.get("merge_base_commit", {}).get("sha", "")
    upstream_head = data.get("base_commit", {}).get("sha", "")
    results.append(
        {
            "wave": entry.get("wave"),
            "name": entry.get("name"),
            "repo": repo,
            "fork_branch": fork_branch,
            "upstream_repo": upstream,
            "upstream_branch": upstream_branch,
            "status": data.get("status", "unknown"),
            "behind": data.get("behind_by", 0),
            "ahead": data.get("ahead_by", 0),
            "upstream_sha": upstream_head[:7] if upstream_head else "-",
            "merge_base": merge_base[:7] if merge_base else "-",
        }
    )

if json_out:
    print(json.dumps(results, indent=2))
    sys.exit(0)

if not results:
    print("No active forks found in manifest.")
    sys.exit(0)

headers = ("WAVE", "APP", "FORK BRANCH", "UPSTREAM", "BEHIND", "AHEAD", "UPSTREAM SHA", "STATUS")
rows = []
for r in results:
    behind = "-" if r["behind"] is None else str(r["behind"])
    ahead = "-" if r["ahead"] is None else str(r["ahead"])
    status = r["status"] if r["status"] != "error" else f"error ({r.get('error', '')})"
    rows.append(
        (
            f"W{r['wave']}",
            r["name"],
            r["fork_branch"],
            f"{r['upstream_repo']}@{r['upstream_branch']}",
            behind,
            ahead,
            r["upstream_sha"] or "-",
            status,
        )
    )

widths = [len(h) for h in headers]
for row in rows:
    for i, cell in enumerate(row):
        widths[i] = max(widths[i], len(cell))

def fmt(row):
    return "  ".join(cell.ljust(widths[i]) for i, cell in enumerate(row))

print(fmt(headers))
print(fmt(tuple("-" * w for w in widths)))
for row in rows:
    print(fmt(row))
PY
