require ["reject", "envelope", "fileinto", "imap4flags", "variables", "relational", "comparator-i;ascii-numeric"];

# 1: high-confidence rules; 2: also medium-confidence; 3: also aggressive.
set "enforcement_level" "1";

# 0: file all matches to spam; 1-3: reject matches at or below this tier.
set "reject_level" "1";
set "matched_tier" "0";

# ==============================================================================
# Ben's Political Spam Sieve
#
# Version: 2.4.0
# Last Updated: 2026-12-01
#
# Purpose:
# This filter provides a comprehensive, multi-layered defense against unsolicited
# US federal political and fundraising emails. It is designed to be highly
# effective while minimizing false positives on non-political mail.
#
# Methodology:
# The filter operates in three tiers:
#   1. Tier 1: High Confidence - known political platforms and domains
#   2. Tier 2: Medium Confidence - shared platforms and political patterns
#   3. Tier 3: Aggressive Patterns - broader sender domain patterns
# Matching tiers are rejected or filed to spam according to reject_level.
# ==============================================================================

# ==============================================================================
# Tier 1: High Confidence
# Platform fingerprints and specific political domains that are extremely
# unlikely to have false positives.
# ==============================================================================

if anyof(
    # --- Platform & Technical Fingerprints (Highest Confidence) ---
    # Targets the known infrastructure of political email service providers (ESPs).

    # Platforms identified via `List-Unsubscribe` or `Return-Path` (envelope)
    # NOTE: NationBuilder, Maropost, Blue State Digital, EveryAction, and Anedot
    # moved to Tier 1b below - those are generic multi-tenant ESPs never named
    # as intentional targets of this filter, and they also carry non-political
    # mail (see Political-Junk false positives, e.g. Tractor Supply/Epsilon).
    # Action Network and ActionKit stay here: they're explicitly-named target
    # platforms for this project (see README), not incidental additions.
    envelope :domain "from" "bounce.myngp.com",
    envelope :domain "from" "inbound-parse.actionnetwork.org",
    header :matches "list-unsubscribe" "*actionkit.com*",
    header :matches "list-unsubscribe" "*actionnetwork.org*",
    header :matches "list-unsubscribe" "*ngpvan.com*",
    header :matches "list-unsubscribe" "*myngp.com*",
    header :matches "list-unsubscribe" "*salsalabs.com*",
    header :matches "list-unsubscribe" "*secure.actblue.com*",
    header :matches "list-unsubscribe" "*secure.winred.com*",

    # Example manually added domains, for mail that slips through the cracks
    address :domain "from" "tinaforminnesota.com",
    address :domain "from" "sarahkleehoodny.com",
    address :domain "from" "stefanyshaheen.com",
    address :domain "from" "mail.carleighberiont.com",
    envelope :domain "from" "bounce.e.savethevoteamerica.org",

    # --- Office-Specific Domains ---
    address :matches "from" "*forcongress.com",
    address :matches "from" "*forcongress.org",
    address :matches "from" "*forsenate.com",
    address :matches "from" "*forsenate.org",
    address :matches "from" "*forhouse.com",
    address :matches "from" "*forhouse.org",
    address :matches "from" "*forpresident.com",
    address :matches "from" "*forpresident.org",

    # --- Official Party Campaign Committees ---
    address :matches "from" "*dccc.org",               # Democratic Congressional Campaign Committee
    address :matches "from" "*dscc.org",               # Democratic Senatorial Campaign Committee
    address :matches "from" "*nrcc.org",               # National Republican Congressional Committee
    address :matches "from" "*nrsc.org",               # National Republican Senatorial Committee

    # --- Top-Tier PAC/Committee Naming Conventions ---
    address :matches "from" "*victoryfund.com",
    address :matches "from" "*victoryfund.org",
    address :matches "from" "*majoritypac.com",
    address :matches "from" "*majoritypac.org",
    address :matches "from" "*leadershipfund.com",
    address :matches "from" "*leadershipfund.org",
    address :matches "from" "*majorityproject.com",
    address :matches "from" "*majorityproject.org",
    address :matches "from" "*senatemajority.com",
    address :matches "from" "*senatemajority.org",
    address :matches "from" "*housemajority.com",
    address :matches "from" "*housemajority.org"

) {
    set "matched_tier" "1";
}

# ==============================================================================
# Tier 1b: Generic Multi-Tenant ESP Fingerprints
# NationBuilder, Maropost, Blue State Digital, EveryAction, and Anedot are
# general-purpose platforms (also used by nonprofits, churches, retailers - see
# the Tractor Supply/Epsilon false positive this filter caught). Header matches
# are treated as medium confidence, equivalent to Tier 2.
# ==============================================================================

elsif allof(
    string :value "ge" :comparator "i;ascii-numeric" "${enforcement_level}" "2",
    anyof(
        header :matches "list-unsubscribe" "*anedot.com*",
        header :matches "list-unsubscribe" "*bsd.net*",
        header :matches "list-unsubscribe" "*everyaction.net*",
        header :matches "list-unsubscribe" "*everyaction.com*",
        header :matches "list-unsubscribe" "*nationbuilder.com*",
        header :contains "X-Rpcampaign"           "",
        header :contains "X-NationBuilder-Sub-Id" "",
        header :contains "X-Maropost-Campaign-Id" ""
    )
) {
    set "matched_tier" "2";
}

# ==============================================================================
# Tier 2: Medium Confidence
# Patterns that may have false positives.
# ==============================================================================

elsif allof(
    string :value "ge" :comparator "i;ascii-numeric" "${enforcement_level}" "2",
    anyof(
        # --- Action-Related Patterns ---
        address :matches "from" "*actionfund.com",
        address :matches "from" "*actionfund.org",
        address :matches "from" "*forourfuture.com",
        address :matches "from" "*forourfuture.org",
        address :matches "from" "*foramerica.com",
        address :matches "from" "*foramerica.org",

        # --- Election Year Patterns ---
        address :matches "from" "*2026.com",
        address :matches "from" "*2026.org",
        address :matches "from" "*2028.com",
        address :matches "from" "*2028.org",
        address :matches "from" "*2030.com",
        address :matches "from" "*2030.org",
        address :matches "from" "*2032.com",
        address :matches "from" "*2032.org",

        # --- Political Campaign Language ---
        address :matches "from" "*@standwith*.com",
        address :matches "from" "*@standwith*.org",
        address :matches "from" "*@winbackthe*.com",
        address :matches "from" "*@winbackthe*.org",
        address :matches "from" "*@defendthe*.com",
        address :matches "from" "*@defendthe*.org",
        address :matches "from" "*@takebackthe*.com",
        address :matches "from" "*@takebackthe*.org"
    )

) {
    set "matched_tier" "2";
}

# ==============================================================================
# Tier 3: Aggressive Patterns - Enabled at Enforcement Level 3
# These patterns can block non-fundraising mail from advocacy and non-profit
# groups as well as unrelated mail.
# ==============================================================================

elsif allof(
    string :value "ge" :comparator "i;ascii-numeric" "${enforcement_level}" "3",
    anyof(
        address :matches "from" "*@americansfor*.com",
        address :matches "from" "*@americansfor*.org",
        address :matches "from" "*@peoplefor*.com",
        address :matches "from" "*@peoplefor*.org",
        address :matches "from" "*@fightfor*.com",
        address :matches "from" "*@fightfor*.org",
        address :matches "from" "*@stop*.com",
        address :matches "from" "*@stop*.org",
        address :matches "from" "*@secureour*.com",
        address :matches "from" "*@secureour*.org",
        address :matches "from" "*@*action.com",
        address :matches "from" "*@*action.org",
        address :matches "from" "*@join*.com",
        address :matches "from" "*@join*.org"
    )
) {
    set "matched_tier" "3";
}

# Reject and delivery actions must remain in separate branches.
if allof(
    not string :is "${matched_tier}" "0",
    string :value "ge" :comparator "i;ascii-numeric" "${reject_level}" "${matched_tier}"
) {
    reject "This message was unsolicited spam, have a garbage day";
} elsif not string :is "${matched_tier}" "0" {
    addflag "\\Seen";
    addflag "Political-Junk";
    fileinto "spam";
}
