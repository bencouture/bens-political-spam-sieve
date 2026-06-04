#!/usr/bin/env bash
# Analyze .eml files against the political sieve filter.
# Usage:
#   bash .claude/skills/ingest-email/analyze.sh           # all *.eml in project root
#   bash .claude/skills/ingest-email/analyze.sh foo.eml   # specific file(s)
#
# Output: for each file, shows filter result + key headers the sieve sees.

set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

SIEVE_FILE="political.sieve"
TMPFILE=$(mktemp /tmp/political-XXXXXX.sieve)
trap 'rm -f "$TMPFILE"' EXIT

# Normalize sieve for Dovecot (strip trailing commas before closing parens)
python3 -c "
import re, sys
with open(sys.argv[1]) as f:
    s = f.read()
s = re.sub(r',(\s*\n\s*\))', r'\1', s)
with open(sys.argv[2], 'w') as f:
    f.write(s)
" "$SIEVE_FILE" "$TMPFILE"

check_file() {
    local eml="$1"
    echo "=== $eml ==="

    local safecopy
    safecopy=$(mktemp /tmp/sieve-XXXXXX.eml)
    cp "$eml" "$safecopy"
    local out
    out=$(sieve-test "$TMPFILE" "$safecopy" 2>/dev/null) || true
    rm -f "$safecopy"

    if echo "$out" | grep -q "reject message"; then
        echo "Filter result: REJECT (already caught — no action needed)"
    elif echo "$out" | grep -q "store message in folder: junk"; then
        echo "Filter result: JUNK (already filed to junk — no action needed)"
    else
        echo "Filter result: MISSED — not caught by filter"
    fi

    echo ""
    echo "Key headers:"
    grep -iE "^(From:|Return-Path:|List-Unsubscribe:|Subject:|X-[A-Za-z-]+:)" "$eml" \
        | head -25
    echo ""
}

if [ $# -gt 0 ]; then
    for f in "$@"; do
        check_file "$f"
    done
else
    found=0
    for eml in *.eml; do
        [ -f "$eml" ] || continue
        check_file "$eml"
        found=1
    done
    if [ "$found" -eq 0 ]; then
        echo "No .eml files found in project root."
        echo "Drop the raw exported .eml file(s) here, then re-run."
    fi
fi
