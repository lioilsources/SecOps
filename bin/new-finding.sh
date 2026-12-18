#!/bin/sh
# Scaffold a new finding from the template.
# Usage: bin/new-finding.sh <target> <class-slug> "Finding title"
#   e.g. bin/new-finding.sh promoclown injection "Review text taken as instruction"
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
template="$repo_root/findings/_TEMPLATE.md"

if [ "$#" -lt 3 ]; then
  echo "usage: $0 <target> <class-slug> \"Finding title\"" >&2
  exit 2
fi

target=$1
class=$2
title=$3
date=$(date +%Y-%m-%d)
out="$repo_root/findings/${date}-${target}-${class}.md"

if [ -e "$out" ]; then
  echo "refusing to overwrite existing finding: $out" >&2
  exit 1
fi

# Copy template, fill the title line and the date.
sed \
  -e "1s|^# .*|# ${title}|" \
  -e "s|^\\*\\*Date:\\*\\* YYYY-MM-DD|**Date:** ${date}|" \
  "$template" > "$out"

mkdir -p "$repo_root/findings/evidence/${date}-${target}-${class}"

echo "created $out"
echo "evidence dir: findings/evidence/${date}-${target}-${class}/"
