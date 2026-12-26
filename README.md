# دَلّال — Dallal

> اطلب.. والعروض تجيك

Reverse-marketplace app launching in Najran, Saudi Arabia: buyers post requests and verified sellers compete with offers, and sellers can also list ready items. Full product design: [DESIGN.md](DESIGN.md).

## Run

```
flutter pub get
flutter run
flutter test
```

Release build (obfuscated): `flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/debug-info`

## What works (demo, in-memory data)

- Requests → offers sorted by price or trust → accept → complete → four-axis review
- «اعرض» listings (equipment, agriculture) with 30-day expiry and renewal
- Auto-matching listings ↔ open requests (banner at 75%+)
- السَّوْم: 3 bid rounds, seller accept/reject/counter; an agreed price becomes a deal
- Contact gate: phone shows only after the buyer accepts and the seller pays the unlock fee (or has a plan)
- Deal chat that masks phones (spaced, Arabic-Indic, spoken), links, emails and app handles; violations escalate to suspension
- Buyer/seller switch in the app bar for the demo

## Structure

- `lib/core/` theme, router, widgets, `trust.dart` (trust score, badges, sanctions), `contact_filter.dart`, `matching.dart`
- `lib/data/` models and the Riverpod `MarketStore` (rules mirror the server)
- `lib/features/` home, requests, listings, chat, reviews
- `supabase/migrations/` Postgres schema: RLS on every table, state changes through `SECURITY DEFINER` RPCs, contact masking triggers, `get_contact()` as the only phone reveal (audited)
- `supabase/functions/payment-webhook/` signature-verified webhook, the only writer of payments and unlocks

## Not done yet

- The Supabase schema and webhook are **written but not yet run** against a database. Test with `supabase start` + `supabase db reset` (checks at the end of the migration).
- The app still uses in-memory demo data; wiring it to Supabase is next.
- A server function that creates the unlock payment with the fee from `sector_rules` (the client must never send the amount).
- Real gateway choice (Moyasar/Tap/HyperPay) and its exact signature check.
- Hosting decision for PDPL (Supabase has no Saudi region), certificate pinning, secure token storage, penetration test (DESIGN.md §11).
