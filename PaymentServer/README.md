# PaymentServer

StoreKit 2 subscription backend for Դասացուցակ. Node 18+, one dependency: Apple's official
[`@apple/app-store-server-library`](https://github.com/apple/app-store-server-library-node) (JWS chain + OCSP checks).

## API
| Method | Path | Body / result |
|---|---|---|
| GET | `/health` | `{ ok: true }` |
| POST | `/v1/transactions` | `{ signedTransaction }` (StoreKit 2 `VerificationResult.jwsRepresentation`) → entitlement |
| GET | `/v1/entitlements/:appAccountToken` | entitlement for the user's UUID |
| POST | `/v1/apple/notifications` | App Store Server Notifications **V2** (Apple calls this) |

Entitlement: `{ active, productId, expiresAt (ms), environment, willRenew }`. `401` = bad signature, `503` = Apple OCSP unreachable (retry).

## App contract
- Buy with `product.purchase(options: [.appAccountToken(userUUID)])`; keep `userUUID` per install (App Group defaults).
- After purchase, and on launch for each `Transaction.currentEntitlements`, POST its `jwsRepresentation`.
- StoreKit stays the source of truth on device; this server is for server-side checks (e.g. Premium class rooms).
- The store is a cache (`data/entitlements.json`). Render's free plan has no persistent disk, so it resets on deploy;
  the app's next launch sync and Apple's next notification refill it. Add a Render disk at `DATA_DIR` to keep it.

## Env
- `BUNDLE_ID` — default `com.sociofriend.dasacucak`.
- `APP_APPLE_ID` — numeric Apple ID from App Store Connect. Unset = Sandbox only (TestFlight, dev builds).
- `DATA_DIR` — optional persistent folder.

`certs/AppleRootCA-G3.cer` is Apple's public root (SHA-256 `63:34:3A:BF:…:91:79`), from apple.com/certificateauthority.

## Run
`npm ci && node server.js` (port 8788). Xcode StoreKit-config purchases are locally signed and won't verify: test with a Sandbox account.
