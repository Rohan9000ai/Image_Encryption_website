# iCrypt - Browser-Based Image Encryption

iCrypt encrypts and decrypts PNG/JPEG images **entirely in the browser**.
There is no backend: files and passwords never leave the user's device.

## Features
- AES-256-GCM authenticated encryption
- PBKDF2-HMAC-SHA256 key derivation (600,000 iterations, 256-bit key)
- Random 16-byte salt and 12-byte nonce for every encryption
- Custom `.enc` format; the header is authenticated (used as AAD)
- Tamper and wrong-password detection (GCM tag), with no partial output
- Magic-byte validation for PNG/JPEG, 20 MB size limit
- Password rules: 8+ characters, 1 capital, 4 digits, 1 symbol

## Tech stack
Flutter Web, `cryptography`, `file_picker`

## Project structure
```
lib/
  main.dart                 app entry and theme
  pages/                    home, encrypt, decrypt
  services/                 crypto_service, file_service
  models/enc_file.dart      .enc format (serialize / parse)
  widgets/                  image_preview_card, action_button
test/                       unit tests
```

## .enc file format
```
[4]  magic "ICRY"      [1]  version (1)
[16] salt              [12] nonce
[4]  file name length  [N]  file name (UTF-8)
[4]  ciphertext length [M]  ciphertext + 16-byte GCM tag
```
Everything before the ciphertext length is passed to AES-GCM as AAD.

## Run locally
```
flutter pub get
flutter run -d chrome
```

## Test
```
flutter test
```

## Build for production
```
flutter build web --release
```
Deploy the contents of `build/web/` to any static host over HTTPS.

## Security notes
- The password is never stored or sent anywhere. It exists only in temporary
  browser memory while the page is open.
- A wrong password and a modified file cannot be told apart by AES-GCM, so the
  app shows one message for both.
- There is no server, so there is no SQL injection or server-side rate-limit
  risk. Attackers can only guess passwords offline, which PBKDF2 slows down.
- If the password is forgotten, the image cannot be recovered.
- Whoever controls the hosting controls the served code; protect the hosting
  account with two-factor authentication.

## Test results
| Test | Result |
|---|---|
| Unit tests (`flutter test`) | _N_ passed |
| PNG round trip, SHA-256 identical | Pass / Fail |
| JPEG round trip, SHA-256 identical | Pass / Fail |
| Wrong password rejected | Pass / Fail |
| Tampered .enc rejected | Pass / Fail |
| .txt / fake image rejected | Pass / Fail |
| File over 20 MB rejected | Pass / Fail |

## Screenshots
_Add screenshots: encrypt page, decrypt page, wrong password, tampered file._

## Author
Rohan ud din , Information security .