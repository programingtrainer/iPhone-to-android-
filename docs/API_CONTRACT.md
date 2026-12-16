# Nexa shared client API contract (draft)

Both native clients must implement this same contract. All traffic uses HTTPS/WSS; never treat a pairing code as a permanent user identity.

## Pairing
- `POST /v1/pairing-codes` (authenticated device session): creates a cryptographically random, short-lived, single-use code. Server stores only a hash; default TTL 5 minutes.
- `POST /v1/pairing-codes/claim` with `{ "code": "482916", "devicePublicKey": "..." }`: rate-limited atomic claim; returns a new conversation/session credential only after successful claim.
- Codes are invalidated after claim or expiry. Apply per-IP and per-device throttles and generic error responses to reduce enumeration.

## Messaging
- `GET /v1/conversations/{id}/messages?cursor=...` paginated history.
- `POST /v1/conversations/{id}/messages` with client-generated idempotency ID, message type and payload metadata.
- `WSS /v1/realtime?ticket=...` short-lived single-use WebSocket ticket; events: `message.created`, `message.delivered`, `typing`, `presence`.

## Attachments
- `POST /v1/attachments/upload-intent` returns a short-lived, scoped upload URL for private object storage.
- Upload directly to object storage; `POST /v1/attachments/{id}/complete` validates size, MIME type and checksum.
- Downloads use short-lived signed URLs. Enforce quotas and content limits; never expose public bucket URLs.

## Security requirements
- TLS in transit, secure device/session token storage (Android Keystore / iOS Keychain), token rotation and revocation.
- Pairing code: cryptographically random, one-time, short TTL, atomic claim, strict rate limits.
- Do not claim end-to-end encryption until a reviewed device-key exchange and authenticated encryption protocol is implemented. TLS alone is not E2EE.
- Minimize metadata, validate all inputs, cap payload and upload sizes, and avoid logging secrets or message contents.

## Cloudflare target architecture
- Workers: HTTP API and WebSocket entry point.
- Durable Objects: per-conversation coordination, WebSocket fan-out, ordering and presence.
- D1: accounts/devices, pairing-code hashes, conversations and message metadata.
- R2: private attachment objects; short-lived signed access mediated by the Worker.
