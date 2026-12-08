# Arabic and English localization

The desktop application uses Flutter's generated `AppLocalizations` delegate.
`lib/l10n/app_ar.arb` and `app_en.arb` are the reviewed application message
catalogs. `l10n.yaml` configures generation into `lib/l10n/generated/`.

## Adding or changing a message

1. Add the same semantic key to both ARB files. Declare interpolation values
   in ARB placeholder metadata. Do not concatenate translated sentence pieces.
2. Run `flutter gen-l10n` and `python tool/generate_message_dispatch.py`.
3. In a widget, use `L10n.tr(context, key, arguments)` or the generated typed
   accessor through `AppLocalizations.of(context)`. A context dependency makes
   open dialogs rebuild when the locale changes.
4. Run formatting, analysis, and the relevant localization tests.

The dispatch generator supports the incrementally migrated presentation layer.
`message_index.json` also records exact application-owned legacy labels used by
existing enums and domain errors. `L10n.known` and `L10n.error` are compatibility
boundaries, not translation engines for arbitrary data. New UI text belongs in
ARB, not bilingual conditionals or literal Arabic/English widget strings.

## Data and authorization boundaries

- Never translate stored member/staff names, notes, addresses, branch names,
  package names, membership type names, identifiers, or other user data.
- Error translation happens at presentation boundaries. Authentication,
  validation rules, money calculations, attendance policy, and database writes
  retain their existing behavior.
- Settings remain device-local. Saving the locale uses the existing settings
  transaction and audit path; it creates no synchronization outbox operation.
- The Settings form and header use one live settings provider. Save reads that
  value. Cancel reloads the latest committed preferences so a header language
  change cannot be overwritten by an older Settings draft.

## Direction and formatting

`MaterialApp.locale` is driven by the saved settings and includes generated,
Material, Widgets, and Cupertino localization delegates. Arabic is RTL;
English is LTR. Device preferences continue to select date and time patterns.
Display-only money formatting keeps integer minor-unit accounting unchanged.
Report column labels, statuses, durations, and system actor fallbacks are
localized separately from their raw data values.

PDF generation captures `L10n(settings.locale)` before asynchronous rendering.
Its language does not depend on another active view or change midway through
generation. PDF tables use the document direction, and original Arabic values
inside English documents retain their own text direction and Cairo font.

## Verification

- `test/localization_acceptance_test.dart`: ARB completeness, nine routes at
  1920/1366/1024/600 widths, dialogs, immediate switching, and user-data safety.
- `test/localization_persistence_test.dart`: file-backed locale persistence and
  unchanged business records/outbox after restarting the database.
- `test/system_settings_test.dart`: settings permissions, preview, save,
  cancel, reset, and responsive layout.
- `test/logic_fit_print_service_test.dart`: English QR, membership, receipt,
  and all ten report layouts, independently of the current screen locale.
- `integration_test/settings_localization_acceptance_test.dart`: native Windows
  acceptance and screenshot capture with an isolated SQLite database.

External operating-system dialogs and printer-driver interfaces are localized
by Windows, not by the Flutter message catalog. Unknown low-level diagnostic
errors are preserved rather than replaced with a misleading success/fallback.
