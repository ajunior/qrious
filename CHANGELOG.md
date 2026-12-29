# Changelog

All notable changes to QRious are documented here.

Entry prefixes: **New** (new feature or platform support), **Feat** (improvement
to an existing feature), **Fix** (bug fix), **Break** (breaking change), **Docs**.

## Unreleased

- **Feat** Each release carries its signed build provenance as a file,
  `qrious-<version>.intoto.jsonl`, for checking downloads offline
- **Feat** The payload parser is fuzzed (libFuzzer, with AddressSanitizer and
  UndefinedBehaviorSanitizer) on every pull request and weekly, through
  ClusterFuzzLite; `-DQRIOUS_BUILD_FUZZERS=ON` builds the fuzzer locally

## 0.45.0 — First public release

- **New** Whole-screen QR code scanning (**Scan Screen** / `Space`): decodes a
  single visible code directly, or highlights all detected codes on a preview
  when more than one is on screen
- **New** Region selection (**Select Region** / `Shift+Space`): freezes the
  screen in memory and lets you draw a box around a specific QR code
- **New** Read-only payload cards for links (with scheme/host display, warning
  for punycode or embedded credentials, and explicit browser open), `otpauth://`
  URIs (masked secret with reveal), Wi-Fi networks, email addresses, vCards and
  plain text, each with a **Parsed | Raw** toggle
- **New** Stateless in-memory session history that clears when the window
  closes, plus an **About** dialog
- **New** Command-line interface (`--scan`, `--region`, `--stdout`, and passing
  an image file path)
- **New** Screen capture backends for Wayland (`grim` on wlroots/Freesbee and
  `xdg-desktop-portal` on GNOME/KDE), X11, Windows and macOS 14+
  (ScreenCaptureKit), built with `Freesbee.UI` (Qt 6 + Mahina) and `zxing-cpp`
- **New** Release builds for Linux (AppImage), Windows (zip) and macOS
  (universal DMG, signed and notarized)
- **New** Brazilian Portuguese translation, and an offline help page (English
  and Portuguese) that **F1** opens in Freesbee's Help app
- **Docs** SECURITY.md with private vulnerability reporting, CONTRIBUTING.md,
  and build provenance attestations on release files (`gh attestation
  verify`); CodeQL and OpenSSF Scorecard check every push, and the GitHub
  Actions are pinned by commit
