# Contributing to QRious

Bug reports, ideas and pull requests are welcome.

## Reporting bugs and asking for features

Open an issue at <https://github.com/ajunior/qrious/issues>. For a bug, say
which QRious version and operating system you use, what you did, and what
happened. Security problems go through private reporting instead: see
[SECURITY.md](SECURITY.md).

## Pull requests

1. Build and test as in the README:

   ```sh
   cmake -B build -G Ninja
   cmake --build build
   ctest --test-dir build --output-on-failure
   cmake --build build --target qrious_qmllint
   sh tools/ci/smoke.sh build shots
   ```

2. Keep the code style of the file you change: C++17, Qt 6, four-space
   indentation, comments that say why rather than what.
3. New behaviour in the payload parser (`src/parser/`) comes with a test in
   `tests/test_payload.cpp`. The build uses `-Wall -Wextra` (`/W4` on MSVC);
   a change should add no warnings.
4. Text that the user sees goes through `qsTr()` or `tr()`. After changing
   it, refresh the translation (`cmake --build build --target
   qrious_update_translations`); a Portuguese translation is welcome but not
   required.
5. Anything shown from a QR code is plain text (`textFormat: Text.PlainText`),
   and nothing opens without the user asking.
6. Add a line to `CHANGELOG.md` under the next version, with one of its
   prefixes (**New**, **Feat**, **Fix**, **Break**, **Docs**).

CI builds and tests every pull request on FreeBSD, Linux, macOS and Windows,
and CodeQL checks the C++.

By contributing, you agree that your contribution is licensed under the
project's BSD-2-Clause license.
