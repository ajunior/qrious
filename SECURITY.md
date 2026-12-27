# Security Policy

## Supported versions

Only the latest release, and the `main` branch, get security fixes.

## Reporting a vulnerability

Please do not report security problems in public issues. Report them
privately through GitHub instead: open the repository's **Security** tab and
click **Report a vulnerability**
(<https://github.com/ajunior/qrious/security/advisories/new>). Only the
maintainer sees the report.

Include what you can of:

- the QRious version (`qrious --version`) and the operating system;
- the QR code, or the text inside it, that shows the problem;
- what happened, and what you expected.

You will get an answer within 14 days. Once a fix is released, the advisory
is published, with credit to you unless you prefer otherwise.

## What QRious protects against

The text inside a QR code comes from whoever made it, so QRious treats it as
untrusted:

- It is shown as plain text, never as HTML or rich text, so it cannot load
  remote images or change how the window looks.
- Links never open by themselves. The address a browser would open is shown
  first, and an address with embedded credentials (`user@host`) or
  internationalized characters (punycode, `xn--`) gets a warning.
- Nothing is written to disk. Scans and screenshots stay in memory and are
  gone when the window closes.
- QRious makes no network connections of its own.

Screen capture uses the system's own means (`grim` or the XDG screenshot
portal on Wayland, ScreenCaptureKit on macOS, Qt's screen grab on X11 and
Windows) and needs whatever permission the system asks for.

## Release integrity

Release files come with `SHA256SUMS.txt` and a build provenance attestation:
`gh attestation verify <file> --repo ajunior/qrious` confirms a file was built
by this repository's release workflow. The macOS DMG is signed with a
Developer ID and notarized by Apple.
