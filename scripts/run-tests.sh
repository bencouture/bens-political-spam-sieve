#!/usr/bin/env bash
set -euo pipefail

SIEVE_FILE="${1:-political.sieve}"
TEST_DIR="${2:-test}"

# Normalize the sieve file for Dovecot:
# Proton Mail allows trailing commas before closing parens; Dovecot does not.
TMPFILE=$(mktemp /tmp/political-XXXXXX.sieve)
trap 'rm -f "$TMPFILE"' EXIT
python3 -c "
import re, sys
with open(sys.argv[1]) as f:
    s = f.read()
s = re.sub(r',(\s*\n\s*\))', r'\1', s)
with open(sys.argv[2], 'w') as f:
    f.write(s)
" "$SIEVE_FILE" "$TMPFILE"

PASS=0
FAIL=0
ERRORS=()

run_test() {
    local file="$1" expect="$2" label="$3"
    local safecopy out result
    safecopy=$(mktemp /tmp/sieve-email-XXXXXX.eml)
    cp "$file" "$safecopy"
    if ! out=$(sieve-test "$TMPFILE" "$safecopy" 2>&1); then
        rm -f "$safecopy"
        FAIL=$((FAIL+1))
        ERRORS+=("  ❌ $label (sieve-test failed: $out)")
        return
    fi
    rm -f "$safecopy"
    if echo "$out" | grep -q "reject message"; then
        result="reject"
    elif echo "$out" | grep -q "store message in folder: spam"; then
        result="spam"
    else
        result="none"
    fi
    if [ "$result" = "$expect" ]; then
        PASS=$((PASS+1))
    else
        FAIL=$((FAIL+1))
        ERRORS+=("  ❌ $label (expected $expect, got $result)")
    fi
}

echo "==> Default settings tests"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/ngpvan-email.eml"      "reject" "Default rejects high-confidence matches"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml" "none"   "Default disables shared-platform matches"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "none"   "Default disables aggressive matches"

echo "==> Party domain tests"
party_email=$(mktemp /tmp/sieve-party-XXXXXX.eml)
for party_domain in dallasdemocrats.org democrats.com countyrepublicans.org republicans.com; do
    printf 'From: info@%s\nTo: recipient@example.org\nSubject: Update\n\nUpdate.\n' "$party_domain" > "$party_email"
    run_test "$party_email" "reject" "Party domain $party_domain"
done
printf 'From: democrats.org@example.org\nTo: recipient@example.org\nSubject: Update\n\nUpdate.\n' > "$party_email"
run_test "$party_email" "none" "Party pattern does not match the local part"
rm -f "$party_email"

sed -i 's/set "enforcement_level" "[0-9]*";/set "enforcement_level" "3";/' "$TMPFILE"
echo "==> Shared platform false-positive tests"
shared_email=$(mktemp /tmp/sieve-shared-XXXXXX.eml)
for shared_domain in anedot.com bsd.net everyaction.net everyaction.com nationbuilder.com; do
    printf 'From: sender@example.org\nTo: recipient@example.org\nList-Unsubscribe: <https://%s/unsubscribe>\n\nUpdate.\n' "$shared_domain" > "$shared_email"
    run_test "$shared_email" "none" "Shared platform $shared_domain alone"
done
for shared_header in X-Rpcampaign X-NationBuilder-Sub-Id X-Maropost-Campaign-Id; do
    printf 'From: sender@example.org\nTo: recipient@example.org\n%s: 123\n\nUpdate.\n' "$shared_header" > "$shared_email"
    run_test "$shared_email" "none" "Shared header $shared_header alone"
done
rm -f "$shared_email"

echo "==> Pattern matching tests"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/ngpvan-email.eml"        "reject" "NGP VAN platform fingerprint"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/myngp-email.eml"         "reject" "Legacy NGP VAN unsubscribe"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/salsalabs-email.eml"     "reject" "Salsa Labs unsubscribe"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml"   "none"   "EveryAction alone is not a political match"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/actionnetwork-email.eml" "reject" "Action Network platform fingerprint"
run_test "$TEST_DIR/pattern-matching/domain-patterns/office-domains.eml"            "reject" "Office domain pattern"
run_test "$TEST_DIR/pattern-matching/domain-patterns/party-committees.eml"          "reject" "Party committee domain pattern"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/election-year.eml"          "spam"   "Election year pattern"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/campaign-language.eml"      "spam"   "Campaign language pattern"

echo "==> False positive tests"
run_test "$TEST_DIR/false-positives/business-support.eml"   "none" "Business support email"
run_test "$TEST_DIR/false-positives/tech-auto-reply.eml"     "none" "Tech auto-reply"
run_test "$TEST_DIR/false-positives/financial-statement.eml" "none" "Financial statement"

echo "==> Political example tests"
run_test "$TEST_DIR/political-examples/ngpvan-platform.eml"              "reject" "NGP VAN platform"
run_test "$TEST_DIR/political-examples/campaign-domain.eml"              "reject" "Campaign domain"
run_test "$TEST_DIR/political-examples/actionfund-pattern.eml"           "spam"   "Action fund"
run_test "$TEST_DIR/political-examples/election-year-pattern.eml"        "spam"   "Election year"
run_test "$TEST_DIR/political-examples/dccc-status-announcement.eml"     "reject" "DCCC status announcement"
run_test "$TEST_DIR/political-examples/fightforreform-abolish-ec.eml"    "reject" "Fight For Reform"
run_test "$TEST_DIR/political-examples/giffords-postal-service.eml"      "reject" "Giffords"
run_test "$TEST_DIR/political-examples/ossoff-cup-of-coffee.eml"         "reject" "Ossoff"
run_test "$TEST_DIR/political-examples/lujan-heartbreak-nm.eml"          "reject" "Lujan"
run_test "$TEST_DIR/political-examples/cbcpac-odonnell-warning.eml"      "reject" "CBCPAC"
run_test "$TEST_DIR/political-examples/bluewave-nbc-warning.eml"         "reject" "Blue Wave America"
run_test "$TEST_DIR/political-examples/roycooper-two-decades.eml"        "reject" "Roy Cooper"
run_test "$TEST_DIR/political-examples/occupydem-maddow-wallace.eml"     "reject" "Occupy Democrats Fund"
run_test "$TEST_DIR/political-examples/teamjulie-voter-suppression.eml"  "reject" "Team Julie"
run_test "$TEST_DIR/political-examples/dccc-republican-nonsense.eml"     "reject" "DCCC Republican nonsense"
run_test "$TEST_DIR/political-examples/savedemocracy-costco.eml"         "reject" "Save Democracy PAC"
run_test "$TEST_DIR/political-examples/talarico-five-dollars.eml"        "reject" "Talarico"
run_test "$TEST_DIR/political-examples/grahamplatner-bernie.eml"         "reject" "Graham Platner"
run_test "$TEST_DIR/political-examples/teamwarner-donation.eml"          "reject" "Team Warner"
run_test "$TEST_DIR/political-examples/shaheen-durham-event.eml"         "reject" "Stefany Shaheen"
run_test "$TEST_DIR/political-examples/beriont-signs.eml"                "reject" "Carleigh Beriont"

echo "==> Enforcement level tests"
sed -i 's/set "enforcement_level" "[0-9]*";/set "enforcement_level" "1";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/ngpvan-email.eml"      "reject" "Level 1 retains high-confidence rejects"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml" "none"   "Level 1 disables shared-platform matches"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/election-year.eml"       "none"   "Level 1 disables Tier 2"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "none"   "Level 1 disables Tier 3"

sed -i 's/set "enforcement_level" "[0-9]*";/set "enforcement_level" "2";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml" "none" "Level 2 ignores shared-platform matches"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/election-year.eml"       "spam" "Level 2 enables Tier 2"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "none" "Level 2 disables Tier 3"

sed -i 's/set "enforcement_level" "[0-9]*";/set "enforcement_level" "3";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "spam"   "Level 3 enables Tier 3"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive-local.eml"    "none"   "Tier 3 does not match sender local part"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive-priority.eml" "reject" "High-confidence rule takes priority over Tier 3"

echo "==> Reject level tests"
sed -i 's/set "reject_level" "[0-9]*";/set "reject_level" "0";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/ngpvan-email.eml"      "spam" "Reject level 0 files Tier 1"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml" "none" "Reject level 0 ignores shared platforms"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/election-year.eml"       "spam" "Reject level 0 files Tier 2"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "spam" "Reject level 0 files Tier 3"
run_test "$TEST_DIR/false-positives/business-support.eml"                         "none" "Reject level 0 leaves nonmatches alone"

sed -i 's/set "reject_level" "[0-9]*";/set "reject_level" "2";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/ngpvan-email.eml"      "reject" "Reject level 2 rejects Tier 1"
run_test "$TEST_DIR/pattern-matching/platform-fingerprints/everyaction-email.eml" "none"   "Reject level 2 ignores shared platforms"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/election-year.eml"       "reject" "Reject level 2 rejects Tier 2"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "spam"   "Reject level 2 files Tier 3"

sed -i 's/set "reject_level" "[0-9]*";/set "reject_level" "3";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "reject" "Reject level 3 rejects Tier 3"
sed -i 's/set "enforcement_level" "[0-9]*";/set "enforcement_level" "1";/' "$TMPFILE"
run_test "$TEST_DIR/pattern-matching/heuristic-patterns/aggressive.eml"          "none"   "Reject level does not enable disabled tiers"

TOTAL=$((PASS+FAIL))
echo ""
if [ ${#ERRORS[@]} -gt 0 ]; then
    printf '%s\n' "${ERRORS[@]}"
    echo ""
    echo "Test Summary: $PASS/$TOTAL passed, $FAIL failed"
    exit 1
else
    echo "Test Summary: $PASS/$TOTAL passed ✅"
fi
