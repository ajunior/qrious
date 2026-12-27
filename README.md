# QRious

[![CI](https://github.com/ajunior/qrious/actions/workflows/ci.yml/badge.svg)](https://github.com/ajunior/qrious/actions/workflows/ci.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/ajunior/qrious/badge)](https://scorecard.dev/viewer/?uri=github.com/ajunior/qrious)

> Read QR codes on your screen, without reaching for your phone.

Have you ever been in a situation where a website, document or presentation
puts a QR code on your screen (a link, a 2FA setup code, a Wi-Fi network) and
your phone is in another room, or it just feels silly to pick it up to read
something that is already in front of you?

QRious (pronounced "curious") reads QR codes directly off the screen. You can
scan the whole screen at once or draw a box around a specific code. When a
single code is found it opens right away; when more than one is visible, it
highlights all of them so you can pick the one you want.

It understands common formats (links, `otpauth://` URIs, Wi-Fi networks, email
addresses and vCards) and lets you switch to the raw text at any time. Links are
never opened automatically.

QRious is not an OTP vault or a password manager, and it does not write anything
to disk. Whatever you scan stays in memory for the current session and is gone
when you close the window.

It is built as a first-class app for
[Freesbee](https://github.com/freesbee-desktop/freesbee) on FreeBSD, using
`Freesbee.UI`, and also targets Linux, macOS and Windows.

![QRious ready to scan and displaying a decoded link](docs/screenshots/qrious.png)

## Layout

```
qrious/
├── CMakeLists.txt          # Qt 6, FreesbeeUI, zxing-cpp
├── qrious.desktop          # desktop entry for the app grid
├── assets/icons/           # app icon (qrious.svg) and symbolic icon
├── src/
│   ├── main.cpp            # CLI options and Qt/FreesbeeUI startup
│   ├── controller.h/.cpp   # bridge between QML, capture, decoder and parser
│   ├── image_provider.*    # serves captured frames and QR crops to QML
│   ├── parser/             # payload parser (links, otpauth, Wi-Fi, vCard, text)
│   ├── decoder/            # zxing-cpp wrapper
│   └── capture/            # screen capture backends (Wayland, X11/Windows, macOS)
├── qml/                    # Freesbee.UI views
├── translations/           # pt_BR translation (Qt Linguist)
├── packaging/              # release packaging: AppImage, Windows zip, signed macOS DMG
├── tools/ci/               # offscreen smoke test run by CI
├── docs/help/              # offline help pages (en, pt_BR) for F1 on Freesbee
├── docs/screenshots/       # screenshots for the README
└── tests/                  # unit tests and QR fixture for the parser/CLI
```

## Dependencies

Qt 6.5+, CMake 3.21+, Ninja and a C++17 compiler. On macOS, QRious needs
macOS 14 or later (it captures the screen with ScreenCaptureKit).

On FreeBSD:

```sh
pkg install cmake ninja git qt6-base qt6-declarative qt6-tools zxing-cpp grim
```

`qt6-tools` builds the translations; without it QRious builds in English only.

CMake uses a system `zxing-cpp` if installed and fetches it with FetchContent
otherwise. `FreesbeeUI` (and Mahina) are fetched automatically as well; pass
`-DFETCHCONTENT_SOURCE_DIR_FREESBEE=/path/to/freesbee` and
`-DFETCHCONTENT_SOURCE_DIR_MAHINA=/path/to/mahina` to build against local
checkouts.

On Wayland, wlroots compositors such as `labwc` (Freesbee's compositor) use
`grim`; GNOME and KDE fall back to `xdg-desktop-portal` when `Qt6::DBus` is
available. Direct `zwlr_screencopy_v1` support is planned so `grim` is not
needed.

## Building

```sh
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build
ctest --test-dir build --output-on-failure
```

## Running

Start `qrious` on its own to open the window, then click **Scan Screen**
(`Space`) or **Select Region** (`Shift+Space`).

It also accepts a few command-line options:

```sh
qrious --scan                      # scan the screen immediately on launch
qrious --region                    # start directly in region selection
qrious path/to/image.png           # decode an image file in the window
qrious --stdout --scan             # print decoded on-screen QR code(s) and exit
qrious --stdout path/to/image.png  # print decoded QR code(s) from a file and exit
```

Because it calls `Freesbee::prepareEngine`, setting `FREESBEE_SCREENSHOT=<dir>`
saves the window as a PNG and exits, just like other Freesbee apps:

```sh
QT_QPA_PLATFORM=offscreen FREESBEE_SCREENSHOT=shots ./build/qrious
```

QRious follows the system language; Brazilian Portuguese is translated. On
Freesbee, **F1** opens its help page in the Help app.

## Releases

Every version tag (`vX.Y.Z`) runs `.github/workflows/release.yml`, which builds
an AppImage for Linux, a zip for Windows and a universal DMG for macOS (Apple
silicon and Intel), checks that each one starts, and attaches them to a draft
release with their SHA-256 checksums. The macOS DMG is signed and notarized
when the repository has the signing secrets; see
[packaging/macos/SIGNING.md](packaging/macos/SIGNING.md). On FreeBSD, build
from source as above.

Each release also carries a build provenance attestation, so you can check
that a file came from this repository's release workflow:

```sh
gh attestation verify qrious-0.45.0-x86_64.AppImage --repo ajunior/qrious
```

## Security

Please do not report security problems in public issues: use GitHub's private
reporting ([Report a vulnerability](https://github.com/ajunior/qrious/security/advisories/new)).
See [SECURITY.md](SECURITY.md) for what QRious protects against.

Every push is checked by [CodeQL](.github/workflows/codeql.yml) and
[OpenSSF Scorecard](.github/workflows/scorecard.yml), and the pinned GitHub
Actions are kept up to date by Dependabot.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## License

BSD-2-Clause. See [LICENSE](LICENSE).
