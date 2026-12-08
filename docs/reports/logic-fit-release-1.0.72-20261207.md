# Logic Fit 1.0.72 — 2026-12-07

## Change
The “قوالب الهوية والمظهر” card now presents the four existing presets as selectable preview cards. Each includes a compact sample of the sidebar, top bar, and interface color accents, clearer selected state, keyboard/semantic button support, responsive layout, RTL compatibility, and reduced-motion-aware transitions. Existing preset selection, color values, settings persistence, and permissions are unchanged.

## Verification
- `dart format`: passed (0.99 s).
- `flutter analyze --no-pub`: passed, 0 issues (15.71 s).
- `flutter test --no-pub test/system_settings_test.dart test/localization_acceptance_test.dart`: 15 passed (63.66 s).
- Windows Release `1.0.72+20261207`: built and installed; 25 runtime files matched SHA-256. Executable SHA-256: `BD2316C5ABDC763DA696FAFDD24E8BD8565E1060C62882ED0F699D66D6EE98E1`.
- Startup smoke: PID 2208, `Logic Fit`, responding.
- Rollback: previous `1.0.71+20261207` runtime at `dist/.rollback/TOP-GYM-before-20261207-144100`; manifest hashes verified.
- SQLite: integrity ok, 0 foreign-key violations, 62 tables unchanged. Sync Outbox: all 125 pending entries and identities/states/attempts unchanged.
- Build elapsed time was not captured; no timing is inferred.

## Scope note
The current appearance screen contains four built-in presets and color customization. No Add/Edit/Details screens for presets exist in the source. A separate Add/Edit/Details screen redesign was not included in this visual card release pending clarification of which existing screens or fields are meant.
