---
name: ingest-email
description: Ingest new political .eml files, update the sieve filter to catch them, create stripped test fixtures, and add them to the test suite. Use when the user drops .eml files in the project root that were missed by the filter.
---

# Ingest email — update filter + test suite

This project catches political spam via `political.sieve`. When new emails slip through,
the workflow is: analyze headers → add a rule → create a test fixture → wire up the test → verify.

All commands are run from the repo root. The driver script is `.claude/skills/ingest-email/analyze.sh`.

## Prerequisites

```bash
apt-get install -y dovecot-sieve   # provides sieve-test
```

Already installed if `make test` works.

## Step 1 — Analyze the new email(s)

Drop the raw .eml file(s) into the project root, then run:

```bash
bash .claude/skills/ingest-email/analyze.sh
```

Or pass specific files:

```bash
bash .claude/skills/ingest-email/analyze.sh "Some Email 2026-06-02.eml"
```

Output shows:
- **MISSED** — not caught; needs a new rule
- **REJECT / JUNK** — already caught; no action needed

The key headers printed are: `From:`, `Return-Path:`, `List-Unsubscribe:`, `Subject:`, `X-*`.

## Step 2 — Decide which rule to add

Read the key headers and classify:

| What you see | Rule category | Where in sieve |
|---|---|---|
| `List-Unsubscribe` contains `ngpvan.com`, `actionnetwork.org`, `actblue.com`, etc. | Platform fingerprint | Tier 1 `header :matches "list-unsubscribe"` |
| `X-NationBuilder-Sub-Id`, `X-Rpcampaign`, `X-Maropost-Campaign-Id` present | Platform fingerprint | Tier 1 `header :contains "X-..."` |
| `From:` domain is `*forcongress.com`, `*forsenate.com`, `*forhouse.com`, etc. | Office domain pattern | Tier 1 `address :matches "from"` |
| `From:` domain is a candidate's personal domain (e.g. `stefanyshaheen.com`) | Manually added domain | Tier 1 `address :domain "from"` block |
| `From:` domain contains `actionfund`, `forourfuture`, `foramerica` | Action patterns | Tier 2 `address :matches "from"` |
| `From:` domain contains election year (`2026`, `2028`) | Election year patterns | Tier 2 |
| `From:` domain matches `standwith*`, `winbackthe*`, `defendthe*` | Campaign language | Tier 2 |

When adding a manually-specified domain (candidate's own domain, not matching any pattern):
add it alongside the existing manually-added block in Tier 1:

```sieve
    address :domain "from" "tinaforminnesota.com",
    address :domain "from" "sarahkleehoodny.com",
    address :domain "from" "NEW-DOMAIN-HERE.com",   # ← add here
```

If the sending domain is a subdomain (e.g. `info@mail.carleighberiont.com`), match the
subdomain exactly: `address :domain "from" "mail.carleighberiont.com"`.

## Step 3 — Create the stripped test fixture

The test fixtures contain only the headers the filter needs. No body, no DKIM, no delivery cruft.

Filename convention: `{lastname}-{keyword}.eml`, lowercase, dashes (e.g. `shaheen-durham-event.eml`).

```
test/political-examples/{lastname}-{keyword}.eml
```

Minimal format — only include headers relevant to the rule that catches it:

```
From: Display Name <address@domain.com>
Subject: Subject line from the original email
Date: Tue, 02 Jun 2026 13:58:13 -0400
To: "Fake Victorian Name XIV" <fake.victorianname@protonmail.com>
List-Unsubscribe: <https://...>
```

Only include `List-Unsubscribe:` if that's what the rule matches. For a domain-only match
(`address :domain "from"`), just `From:`, `Subject:`, `Date:`, and `To:` are enough.

### Fake recipient naming convention

The `To:` field uses invented Victorian-style names (see `test/test-recipient-mapping.json` for
the full list). Pick a name starting with a letter not already used, following the pattern:

`"Firstname Middlename Surname1-Surname2 Numeral" <firstname.surname1surname2@protonmail.com>`

Example: `"Horatio Seraphim Bumbleswick-Kettledrum III" <horatio.bumbleswickkettledrum@protonmail.com>`

Used first-name initials (as of last update): A, B, C, E, G, H, I, L, N, P, R, T, V, X, Z.
Next available: D, F, J, K, M, O, Q, S, U, W, Y.

## Step 4 — Update test-recipient-mapping.json

Add a new entry at the end of `test/test-recipient-mapping.json`:

```json
{
  "name": "Fake Victorian Name XIV",
  "email": "fake.victorianname@protonmail.com",
  "file": "lastname-keyword.eml"
}
```

## Step 5 — Add test assertion to run-tests.sh

In `scripts/run-tests.sh`, append to the political example tests block:

```bash
run_test "$TEST_DIR/political-examples/lastname-keyword.eml"  "reject" "Display Name"
```

Use `"reject"` for Tier 1 rules, `"junk"` for Tier 2 rules.

## Step 6 — Version the filter

After adding rules, bump the version in two places:

**`political.sieve` header** — increment the minor version and update the date:
```
# Version: X.Y        ← bump minor (e.g. 2.3 → 2.4)
# Last Updated: YYYY-MM-DD   ← today's date
```

Add a new changes entry above the existing ones:
```
# Changes from vX.Y-1:
# - Added manually-specified candidate domain: example.com
```

**`CHANGELOG.md`** — add a new entry under `[Unreleased]`:
```markdown
## [X.Y.0] - YYYY-MM-DD

### Added
- Manually-specified candidate domain: `example.com` (sender name / context)
- Test fixture: `test/political-examples/lastname-keyword.eml`
```

Update the comparison links at the bottom:
```
[Unreleased]: https://github.com/bencouture/bens-political-spam-sieve/compare/vX.Y.0...HEAD
[X.Y.0]: https://github.com/bencouture/bens-political-spam-sieve/compare/vX.Y-1.0...vX.Y.0
```

## Step 7 — Verify

```bash
make test
```

All tests must pass. If a test fails showing `expected reject, got none`, the rule didn't match —
re-check the header the rule targets against what's actually in the test fixture.

## Step 8 — Delete the original from project root

```bash
rm "Original Email Filename.eml"
```

## Gotchas

- **Subdomain vs root domain**: `address :domain "from" "example.com"` matches `foo@example.com`
  but NOT `foo@mail.example.com`. Match the exact domain that appears after `@` in the `From:` header.
- **`address` vs `envelope`**: Use `address :domain "from"` to match the `From:` header.
  Use `envelope :domain "from"` to match the `Return-Path:` (envelope sender). Most candidate
  domains are caught fine with `address`; use `envelope` only for ESP bounce domains.
- **Trailing commas**: `political.sieve` uses trailing commas before `)` (Proton syntax).
  The test runner normalizes these for Dovecot automatically — don't worry about it.
- **File too large to Read**: Raw .eml exports from ProtonMail can be 500KB+. Use
  `grep -iE "^(From:|Return-Path:|List-Unsubscribe:|Subject:|X-[A-Za-z-]+:)" file.eml`
  to extract headers without reading the whole file.
- **`make test` shows `expected reject, got none`**: The rule didn't fire. Common causes:
  (1) the domain in the fixture doesn't match the pattern exactly, (2) the wrong header
  was targeted (From vs envelope), (3) a typo in the sieve rule.
