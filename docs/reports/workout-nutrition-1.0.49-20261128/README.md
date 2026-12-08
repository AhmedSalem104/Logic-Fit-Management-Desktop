# Logic Fit Workout & Nutrition Plans ? QA and Release 1.0.49

Installed: 2026-11-28T19:12:51+02:00
Stable executable: `C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\TOP-GYM\TOP-GYM.exe`
Rollback: `C:\Users\B-SMART\Desktop\Managment system desktop\top_gym_app\dist\.rollback\TOP-GYM-before-1.0.49-20261128-191025`
Verified pre-migration SQLite backup: `C:\Users\B-SMART\AppData\Local\Temp\top-gym-alpha\backups\top_gym_alpha_pre_program_plans_20261128_184132.sqlite`

## Verification

- Workout/nutrition editors and interactions passed at 1366, 1024 and 600px.
- Plan calculations, file-backed persistence/versioning, permissions, migration and PDF tests: 10 passed.
- Database, backup, settings and migration regression tests: 54 passed; 9 optional historical-fixture tests skipped.
- Isolated v17?v18 migration preserved 205 members, 259 subscriptions, 251 payments, 3 refunds, 434 visits, 4,697 audit records, 1,138 exercises, 367 foods, 297 muscles and all 110 pending outbox operations. Financial totals and outbox digest remained unchanged.
- Installed SQLite: schema 18, `integrity_check=ok`, foreign-key violations 0.
- Windows Release build: 73.0 seconds; 25 runtime files matched the permanent installation. Startup succeeded from the permanent path and the window remains open.
- Workout PDF: Arabic portrait 4 pages, English landscape 5 pages. Nutrition PDF: Arabic portrait 2 pages, English landscape 4 pages. Every page rendered and inspected; all text stayed within page bounds, photos appear in nutrition table rows, and page headers/footers were visible.
- PDF preview and generated files were verified. No physical printer job was sent.
- Full repository suite remains incomplete: an earlier broad run was interrupted with stale schema assertions and existing app-shell/store widget failures. The current-schema and affected migration/backup checks were updated and pass; no full suite rerun was performed.
- Supabase was not enabled or modified.

## QA artifacts

- [Workout Arabic contact sheet](arabic-pdf-contact-sheet.png) ? [Workout English contact sheet](english-pdf-contact-sheet.png)
- [Nutrition Arabic contact sheet](arabic-nutrition-contact-sheet.png) ? [Nutrition English contact sheet](english-nutrition-contact-sheet.png)
- [Workout Arabic PDF](arabic-program-sample.pdf) ? [Workout English PDF](english-program-sample.pdf)
- [Nutrition Arabic PDF](arabic-nutrition-sample.pdf) ? [Nutrition English PDF](english-nutrition-sample.pdf)

Samples use synthetic QA fixtures and contain no real member records.
