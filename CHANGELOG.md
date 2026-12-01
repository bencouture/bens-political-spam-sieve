# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Match sender domains ending in `democrats.org`, `democrats.com`,
  `republicans.org`, or `republicans.com` at Tier 1.

### Changed
- Removed shared-platform header and unsubscribe-domain matches, which can
  identify nonpolitical messages, including donation receipts.

## [2.4.0] - 2026-12-01

### Changed
- Moved NationBuilder, Maropost, Blue State Digital, EveryAction, and Anedot
  fingerprints out of Tier 1's unconditional reject - these are generic
  multi-tenant ESPs (not exclusively political, unlike Action Network/ActionKit
  which stay in Tier 1) and were producing false positives. When enabled at level 2,
  Tier 1b files matches from these platforms to spam by default.
- Added `myngp.com` and `salsalabs.com` unsubscribe matches to Tier 1 and
  `everyaction.com` to Tier 1b.
- Added an enforcement-level setting, defaulting to 1. Level 2 also enables
  medium-confidence rules; level 3 enables aggressive sender patterns.
- Added a separate reject level: 0 files every match to spam, while levels 1
  through 3 reject matches through that tier. The default of 1 preserves the
  existing rejection threshold.
- Changed the filing destination to Proton Mail's `spam` folder.
- Removed message body inspection and its unsupported Sieve extension for
  Proton Mail compatibility.

### Fixed
- Confirmed sieve cannot combine `fileinto`/`redirect` with `reject` in the same
  rule (RFC 5429 action-conflict enforcement in Pigeonhole) - doing so silently
  fails the whole script and falls back to implicit keep, delivering the
  "spam" straight to the inbox. No archive-before-reject is implemented.

## [2.3.0] - 2026-06-03

### Added
- Manually-specified candidate domains: `stefanyshaheen.com`, `mail.carleighberiont.com`
- Test fixtures for Stefany Shaheen and Carleigh Beriont campaign emails
- `/ingest-email` skill with `analyze.sh` driver for ingesting new missed emails and updating the filter

## [2.2.0] - 2026-05-21

### Added
- Test recipient mapping file (`test/test-recipient-mapping.json`) for tracking test data
- 15 new political example emails from real-world samples

### Changed
- Updated all test email examples with unique recipient names and ProtonMail addresses

### Removed
- Old timestamped test email files

## [2.1.0] - 2026-05-21

### Changed
- Added @ prefix to political campaign language patterns for better specificity (standwith*, winbackthe*, defendthe*, takebackthe*)

## [2.0.0] - 2026-05-09

### Changed
- Removed overly broad patterns (support*, team*, elect*, defeat*)
- Separated into reject vs fileinto actions
- Moved election year patterns to Tier 2

[Unreleased]: https://github.com/bencouture/bens-political-spam-sieve/compare/v2.4.0...HEAD
[2.4.0]: https://github.com/bencouture/bens-political-spam-sieve/compare/v2.3.0...v2.4.0
[2.3.0]: https://github.com/bencouture/bens-political-spam-sieve/compare/v2.2.0...v2.3.0
[2.2.0]: https://github.com/bencouture/bens-political-spam-sieve/compare/v2.1.0...v2.2.0
[2.1.0]: https://github.com/bencouture/bens-political-spam-sieve/compare/v2.0.0...v2.1.0
[2.0.0]: https://github.com/bencouture/bens-political-spam-sieve/releases/tag/v2.0.0
