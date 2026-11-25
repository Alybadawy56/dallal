# دَلّال — Dallal

> اطلب.. والعروض تجيك

Reverse-marketplace app (buyers post requests, verified sellers compete with offers), launching in Najran, Saudi Arabia. Full product design: [DESIGN.md](DESIGN.md).

## Run

```
flutter pub get
flutter run
flutter test
```

## Structure

- `lib/core/` theme, router, shared widgets, trust score (`trust.dart`)
- `lib/data/` models and the in-memory `MarketStore` (Riverpod) with Najran sample data; to be replaced by a Supabase repository
- `lib/features/` home, requests (create/details/offers), reviews (rating + seller trust page)
