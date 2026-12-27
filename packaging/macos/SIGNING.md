# Signing and notarizing the macOS build

`package.sh` signs the bundle ad-hoc when `DEVELOPER_ID` is unset. Set the
variables below and the same script signs with a Developer ID, sends the DMG
to Apple for notarization and staples the ticket to it. Both halves are needed:
Gatekeeper refuses a signed but un-notarized DMG the same way as an unsigned
one.

For QRious the signature matters beyond Gatekeeper: macOS ties the **Screen
Recording** permission to it. An ad-hoc build is a different app to macOS after
every update, so the permission has to be given again; a Developer ID build
keeps it.

This setup is the same as qub's (`packaging/macos/SIGNING.md` there), and the
same certificate and API key serve both: a Developer ID certificate belongs to
the developer account, not to one app.

## What the script reads

| Variable | Effect |
|---|---|
| `DEVELOPER_ID` | signs with this identity: hardened runtime, secure timestamp, `entitlements.plist` on the bundle. Unset: ad-hoc. |
| `NOTARY_PROFILE` | notarizes with a profile stored by `xcrun notarytool store-credentials` |
| `NOTARY_KEY`, `NOTARY_KEY_ID`, `NOTARY_ISSUER` | notarizes with an App Store Connect API key; `NOTARY_KEY` is the path to the `.p8` |

With `DEVELOPER_ID` and no notary credentials, the script signs and warns that
the result still cannot be distributed.

## In CI

`release.yml` reads six repository secrets and skips its signing steps when
they are absent. Secrets belong to one repository, so qub's have to be added
here again, with the same values:

| Secret | Holds |
|---|---|
| `MACOS_CERT_P12` | the exported `.p12` (certificate and private key), base64 |
| `MACOS_CERT_PASSWORD` | the password set during that export |
| `MACOS_DEVELOPER_ID` | `Developer ID Application: Name (TEAMID)` |
| `MACOS_NOTARY_KEY` | the App Store Connect `.p8`, base64 |
| `MACOS_NOTARY_KEY_ID` | the key's ID |
| `MACOS_NOTARY_ISSUER` | the issuer ID |

The values are base64 on one line:

```sh
base64 -w0 cert.p12                 # Linux
base64 -w0 AuthKey_XXXXXXXX.p8

base64 -i cert.p12 | pbcopy         # macOS
base64 -i AuthKey_XXXXXXXX.p8 | pbcopy
```

Paste them in the repository's **Settings → Secrets and variables → Actions**
page rather than with `gh secret set` and the value on the command line, where
it lands in shell history.

## Building a signed DMG on a Mac

```sh
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64"
cmake --build build
export DEVELOPER_ID="Developer ID Application: Name (TEAMID)"
export NOTARY_PROFILE=qrious      # from xcrun notarytool store-credentials
bash packaging/macos/package.sh
```

## When notarization is interrupted

Apple's queue can take close to an hour, and a submission outlives whatever
was waiting on it. `package.sh` prints the submission ID; the verdict can be
picked up later without uploading again:

```sh
xcrun notarytool info <submission-id> --key … --key-id … --issuer …
xcrun notarytool log  <submission-id> --key … --key-id … --issuer …
```

## Checking the result

```sh
codesign -dv --verbose=4 build/qrious.app
spctl -a -vvv -t install build/qrious.app
xcrun stapler validate dist/qrious-*.dmg
```

`spctl` should say *accepted* and *source=Notarized Developer ID*. The Mac that
signed a build always trusts it, so check on one that has not seen the source.

## entitlements.plist

Almost empty on purpose. The hardened runtime denies everything not asked for;
the one exception QRious needs is `com.apple.security.cs.allow-jit`, for the
QML engine's `MAP_JIT` memory. If a signed build dies right after launch, that
file is the first place to look. Screen capture needs no entitlement: the
Screen Recording permission is the user's to give in System Settings.
