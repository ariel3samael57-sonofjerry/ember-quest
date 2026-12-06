# Monetization plan — Ember Quest v0.4.0

This build remains an offline prototype. No ad SDK, Play Billing dependency, subscription, backend, or purchase verification is included.

## Recommended sequence
1. Verify full Android build and gameplay on emulator/device.
2. Add optional rewarded ads in a test-ad configuration, with rewards granted only after verified ad completion callbacks.
3. Add Google Play Billing for consumable Gems and optional subscription only after product IDs and Play Console setup exist.
4. Verify purchases on a trusted backend; never trust client-only purchase flags or local save values.
5. Add server-side reward limits, receipt/token verification, refund/revocation handling, and privacy disclosures before production.

## Current limitations
- Game save and daily reward state are local and can be modified by a device owner.
- Do not sell Gems or make daily rewards financially valuable until a server-authoritative economy exists.
- Avoid pay-to-win pressure; keep core quests and bosses playable without purchases.
