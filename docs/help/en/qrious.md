# QRious

QRious reads QR codes that are already on your screen: a link on a web page,
a two-factor setup code, a Wi-Fi network on a slide. There is no need to
reach for your phone.

## Scanning

- **Scan Screen** (or **Space**) reads the whole screen. The QRious window
  hides for a moment so it does not cover anything.
- **Select Region** (or **Shift+Space**) freezes the screen and lets you drag
  a box around one code. Press **Esc** or click **Cancel** to give up.

When one code is found, its card opens right away. When there are several,
QRious shows the screen with each code numbered: click one, or pick it from
the list below.

You can also open an image with QRious: `qrious picture.png`.

## Reading a result

The card shows what the code holds:

- **Link**: the address and the site it goes to. A warning appears when the
  address hides a user name before the site or uses look-alike
  (punycode) characters. Links are never opened automatically: click
  **Open in Browser** when you are sure.
- **OTP · 2FA**: the service, the account and the secret key, hidden until you
  click **Reveal**. Copy the key or the whole `otpauth://` address into your
  authenticator app.
- **Wi-Fi**: the network name, its security and the password, hidden until
  you click **Reveal**.
- **Email** and **Contact**: the address, subject, phone or organization.
- **Text**: anything else, as it is.

**Raw** shows the exact text in the code.

## Shortcuts

| Shortcut | Action |
|---|---|
| Space | Scan the whole screen |
| Shift+Space | Select a region of the screen |
| Esc | Cancel the region selection |
| F1 | Open this help page |

## Privacy

QRious saves nothing to disk. The codes you read stay in **Recent this
session** only while the window is open; **Clear** forgets them right away.
The screen image is kept in memory just long enough to read it.

On Freesbee, QRious captures the screen with `grim` (`pkg install grim`).
