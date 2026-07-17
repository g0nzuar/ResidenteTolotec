# AI Coding Agent Instructions for Inquilino Tolotec

## What this repository is

- Flutter application for rental property management (Administrador/Auxiliar/Habitante/Superadmin roles), adapted from AguaAdmin.
- Android-first mobile app with optional web PWA support.
- Core architecture: Riverpod state, go_router navigation, repository pattern for data access, and optional Supabase backend.
- Product design is rooted in the client brief: the app records payments, does not process money, and favors WhatsApp sharing over email.

## Important docs to read first

- `CLAUDE.md` — the main AI guidance: domain glossary (committee=inmueble, member=habitante), adaptation plan, and architecture summary.
- `InquilinoTolotec_Brief.md` — product brief for the NEW rentals product: user needs, roles, anti-features.
- `ANALISIS_ARQUITECTURA_MVP.md` — LEGACY (AguaAdmin) architecture decisions, data model, offline and Supabase patterns; still describes the inherited code.
- `RESUMEN_EJECUTIVO.md` — LEGACY (AguaAdmin) roles, MVP scope, and domain model overview.
- `docs/PUSH_FCM.md` — push notifications implementation and FCM integration notes.

## Build and test commands

- `flutter pub get`
- `flutter analyze`
- `flutter test`
- `flutter run`
- `flutter run -d chrome`
- `flutter build apk`

Note: Flutter SDK is not on PATH by default. On Windows PowerShell use:

```powershell
$env:Path = "C:\src\flutter\bin;$env:Path"
```

## Key repo conventions

- `AppConfig.useSupabase` is the main switch between mock data and real Supabase backend.
- Default production value is `true`; development can override with `--dart-define=USE_SUPABASE=false`.
- The UI depends on repository interfaces in `lib/data/repositories/repositories.dart`.
- Mock implementations live in `lib/data/mock/`; Supabase implementations live in `lib/data/supabase/`.
- Offline-first behavior is implemented in `lib/data/offline/` and injected through `lib/providers/repository_providers.dart`.
- `lib/main.dart` initializes Supabase, Hive offline cache, Firebase push, and the app only if `USE_SUPABASE=true`.
- `lib/app.dart` contains router setup, lifecycle handling, and push token registration.

## Key files and folders

- `lib/core/app_config.dart` — environment flags and Supabase project config.
- `lib/core/router/app_router.dart` — route definitions and role-based redirection.
- `lib/providers/repository_providers.dart` — data dependency injection and offline sync wiring.
- `lib/core/whatsapp.dart` — WhatsApp sharing helper; use WhatsApp links instead of email.
- `lib/core/pdf/` — receipt/report PDF generation and branding.
- `lib/features/` — screens grouped by role: `admin`, `vocal`, `member`, `super_user`, `auth`, `common`, `onboarding`.
- `lib/models/` — immutable domain entities with manual JSON mapping.

## Product rules and anti-features

- The app never implements payment processing or money transfer.
- Use WhatsApp sharing as the main communication channel; avoid email-first flows.
- The UI should stay Spanish-only and use human terms like "tus habitantes", "tus inmuebles", "quién debe", "estado de cuenta".
- Focus on large, accessible UI elements and flows that work in 3 touches.
- Avoid adding chat, social login, multi-language support, or voting features.
- The app uses a navy/teal palette; avoid neon or complex gradients.

## Behavior to preserve

- Receipts must include branded footer text and be treated as marketing material.
- Payments are not deleted; they are canceled with a reason and audit trail.
- Supabase RLS is a key security model; do not bypass it with client-side assumptions.
- Offline sync is important: queries should use cache fallback and writes should queue on network failure.
- Biometric/PIN unlock and push notification behavior are implemented; verify on device when possible.

## When changing code

- Prefer repository interfaces and provider-driven wiring over direct data access.
- Keep role access logic in the router and session providers, not duplicated in UI alone.
- Preserve the mock/Supabase switch so features can be tested without a backend.
- Do not hardcode Supabase keys or backend URLs; use `--dart-define` or `AppConfig` defaults.

## Notes

- This repo includes `.agents/skills` and `.claude/skills`, but the main product guidance is in the root markdown docs.
- There is duplicate test coverage in `test/app_test.dart` and `test/widget_test.dart`; consolidate if touching tests.
