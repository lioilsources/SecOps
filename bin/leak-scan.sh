#!/bin/sh
# Leak gate: scan repo files for things that must not land in a public repo
# (LAN IPs, home paths, volume names, API keys, personal emails).
# A line containing  devconv:allow-ip  is treated as an intentional exception.
# Exit 0 = clean, 1 = findings.
#
# Usage: bin/leak-scan.sh [path ...]   (default: whole repo)
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_root"

# Files to scan: text under the repo, minus git internals, runtime data,
# this scan script (it contains the patterns), and binary keep-files.
list_files() {
  if [ "$#" -gt 0 ]; then
    for p in "$@"; do printf '%s\n' "$p"; done
    return
  fi
  find . \
    -path ./.git -prune -o \
    -path ./run -prune -o \
    -path ./bin/leak-scan.sh -prune -o \
    -type f \
    ! -name '*.png' ! -name '*.jpg' ! -name '*.jpeg' ! -name '*.gif' \
    ! -name '*.pdf' ! -name '*.zip' ! -name '*.gz' \
    -print
}

# Patterns that should never appear in a public repo.
pattern='(/Users/|/home/[a-z]|/Volumes/)'                     # home paths, volumes
pattern="$pattern|((^|[^0-9])(10|192\.168)\.[0-9]{1,3}\.[0-9]{1,3})" # private IPv4
pattern="$pattern|(172\.(1[6-9]|2[0-9]|3[0-1])\.[0-9]{1,3}\.[0-9]{1,3})"
pattern="$pattern|(sk-[A-Za-z0-9]|sk-ant-|AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]|github_pat_|AIza[0-9A-Za-z_-]{10})" # keys
pattern="$pattern|([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})" # emails

# Emails that are allowed on purpose (public contact, commit trailer).
allow_email='business@olin\.now|noreply@anthropic\.com'

found=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  grep -nEI "$pattern" "$f" 2>/dev/null | while IFS= read -r line; do
    case "$line" in
      *devconv:allow-ip*) continue ;;
    esac
    # Drop lines whose only match is an allowed email.
    stripped=$(printf '%s' "$line" | sed -E "s/($allow_email)//g")
    if printf '%s' "$stripped" | grep -qEI "$pattern"; then
      printf '%s:%s\n' "$f" "$line"
      echo LEAK >> "$repo_root/run/.leak-scan.flag"
    fi
  done
done <<EOF
$(list_files "$@")
EOF

if [ -f "$repo_root/run/.leak-scan.flag" ]; then
  rm -f "$repo_root/run/.leak-scan.flag"
  echo "leak-scan: FINDINGS above — do not publish" >&2
  found=1
fi

if [ "$found" -eq 0 ]; then
  echo "leak-scan: clean"
fi
exit "$found"
