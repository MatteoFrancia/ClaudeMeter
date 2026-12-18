# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased] - 2026-12-18 (fork)

### Fixed

- **Requests to claude.ai blocked by Cloudflare (HTTP 403).** Every account showed
  "Network error: Server error (status 403)", also during session key validation.
  - *Why:* since December 2026 Cloudflare answers every plain `URLSession` request to
    `claude.ai/api` with its "Just a moment..." bot challenge (`cf-mitigated: challenge`),
    whatever User-Agent or browser-like headers are sent, and with valid or invalid keys alike.
    Upstream v1.4.0 has the same problem (eddmann/ClaudeMeter#39).
  - *What:* `NetworkService` now runs requests through a new `WebSessionClient`: an invisible
    `WKWebView` loads `https://claude.ai/robots.txt` (WebKit passes the Cloudflare check
    automatically) and calls the API with `fetch()` on the same origin. Each account has
    its own web view with an in-memory (non-persistent) cookie store, so sessions never mix
    and the session key is never written to disk. If the clearance expires, the page is
    reloaded once and the request retried.
- **Invalid session reported as a generic server error.**
  - *Why:* claude.ai now answers an invalid or expired session with HTTP 403
    (`permission_error` / `account_session_invalid`) instead of 401, so the app showed
    "Server error (status 403)" instead of asking for a new session key.
  - *What:* that 403 is mapped to `NetworkError.authenticationFailed`. A Cloudflare challenge
    is reported with its own error (`NetworkError.blockedByBotProtection`).
- **Usage stopped updating after a successful request.**
  - *Why:* since ~2026-12-16 the API returns `resets_at` without fractional seconds
    (`2026-12-17T06:20:00+00:00`); the parser required them, so every response failed and
    the app kept stale data (eddmann/ClaudeMeter#40).
  - *What:* `UsageAPIResponse.parseDate` accepts dates with and without fractional seconds.

- **One of two accounts stuck on "Server returned invalid response".** After the Cloudflare
  fix the second account (little or no recent usage) kept failing while the first worked.
  - *Why:* claude.ai returns `resets_at: null` for a usage window with no current consumption
    (e.g. no messages in the last 5 hours). The parser treated a null reset date as a missing
    critical field, so the whole response was rejected. Upstream fixed the same issue in
    eddmann/ClaudeMeter@c385a9a, which this fork did not have.
  - *What:* a null `resets_at` now falls back to "now + window length" (5 h session, 7 days
    weekly/Sonnet); a malformed non-null date is still rejected.

### Tests

- `NetworkServiceTests` (status/error mapping) and `UsageAPIResponseTests` (date formats, null and malformed reset dates).
- `UsageServiceTests.test_usageFetch_withInvalidPayload_surfacesInvalidResponse` now uses a malformed date, since a null date is valid.

## [1.3.0] - 2026-02-02

### Added

- Demo mode launcher and updated screenshots

## [1.2.1] - 2026-01-20

### Changed

- Release workflow now extracts version and release notes automatically from CHANGELOG.md

## [1.2.0] - 2026-01-16

### Added

- Pacing risk indicator to usage cards

### Changed

- Rename README directory to docs

### Fixed

- Skip snapshot tests due to rendering differences
- Disable code signing for test workflow

### CI

- Add test workflow to run Xcode tests on push

## [1.1.2] - 2026-01-14

### Changed

- Replace MenuBarExtra with NSStatusItem/NSPopover for improved menu bar behavior
- Modernize app lifecycle and testing architecture

### Added

- Notification tap-to-open functionality

## [1.1.1] - 2026-01-04

### Fixed

- Only show loading spinner when no data exists in menu bar

## [1.1.0] - 2026-01-02

### Added

- Configurable menu bar icon styles
- Homebrew tap distribution
- GitHub Pages landing page

## [1.0.7] - 2025-12-24

### Added

- Export usage data to ~/.claudemeter/usage.json for external tools
- os.log logging for API error debugging

### Fixed

- Force refresh usage data on app boot

## [1.0.6] - 2025-11-26

### Added

- Code signing and notarization to release workflow

## [1.0.5] - 2025-11-25

### Changed

- Replace Opus tracking with Sonnet

### Added

- Tooltip showing exact reset time

### Fixed

- NSUserNotificationsUsageDescription configuration

## [1.0.4] - 2025-11-19

### Fixed

- Change NotificationService from actor to @MainActor class for improved reliability

## [1.0.3] - 2025-11-19

### Fixed

- Improve settings persistence
- Improve notification permission handling

## [1.0.2] - 2025-11-19

### Fixed

- Replace ProgressView with static SF Symbol
- Adjust staleness threshold
- Force UserDefaults sync

## [1.0.1] - 2025-11-18

### Changed

- Clarify Claude.ai plan usage vs developer API in documentation

## [1.0.0] - 2025-11-18

### Added

- Initial ClaudeMeter macOS menu bar app
- Real-time usage monitoring for 5-hour session, 7-day weekly, and Sonnet-specific usage limits
- Menu bar integration with clean, color-coded usage indicator
- Smart notifications with configurable alerts at warning and critical thresholds (defaults: 75% and 90%)
- Auto-refresh with automatic usage updates every 1-10 minutes (customizable)

[1.3.0]: https://github.com/eddmann/ClaudeMeter/compare/v1.2.1...v1.3.0
[1.2.1]: https://github.com/eddmann/ClaudeMeter/compare/v1.2.0...v1.2.1
[1.2.0]: https://github.com/eddmann/ClaudeMeter/compare/v1.1.2...v1.2.0
[1.1.2]: https://github.com/eddmann/ClaudeMeter/compare/v1.1.1...v1.1.2
[1.1.1]: https://github.com/eddmann/ClaudeMeter/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.7...v1.1.0
[1.0.7]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.6...v1.0.7
[1.0.6]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.5...v1.0.6
[1.0.5]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.4...v1.0.5
[1.0.4]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.3...v1.0.4
[1.0.3]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.2...v1.0.3
[1.0.2]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.1...v1.0.2
[1.0.1]: https://github.com/eddmann/ClaudeMeter/compare/v1.0.0...v1.0.1
[1.0.0]: https://github.com/eddmann/ClaudeMeter/releases/tag/v1.0.0
