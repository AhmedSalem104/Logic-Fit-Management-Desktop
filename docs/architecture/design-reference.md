# Design reference extraction

Source archive: `../top-gym-design-system-nov-19-2026-12-50-18-pm.zip` (preserved unchanged). It is a React design-system reference, not app code. Its screenshots show RTL desktop and mobile density, dark/light themes, a right-side component catalog rail, and a centered renewal modal. Production screens must follow the approved product spec's three-view navigation and two monthly plans; archive examples with two views or three/six-month plans are not business requirements.

Tokens extracted from `src/index.css` and `src/tokens/designTokens.ts`:

- Brand: `#E59500`, hover `#CC8400`, pressed `#B37400`, on-brand `#111318`.
- Dark canvas/surface/elevated: `#111318`, `#1A1E25`, `#20242B`; borders `#2D333E`; primary/secondary text `#F6F7F9` / `#B4BCC9`.
- Light canvas/surface/elevated: `#F6F5F2`, `#FFFFFF`, `#FAF9F6`; borders `#E4E1DA`; primary/secondary text `#14171F` / `#4B5262`.
- Spacing scale: 4, 8, 12, 16, 20, 24, 32, 40, 48 logical pixels.
- Radius: 6 (small), 10 (medium controls), 14 (cards), 18 (modals).
- Cairo type scale: display 32/700; headings 24/700, 20/700, 16/700; body 16/400 and 14/400; labels 13/600; captions/table headings 12; table cells 14/500; KPI 28/700 with tabular numbers.
- Motion: 120 ms micro, 180 ms standard, 210 ms modal, ease-out cubic.
- RTL: full Arabic layout, right-side compact navigation rail, logical start/end alignment, centered modal, comfortable member-table row density. Mixed phone, UUID, and money values should use LTR directional isolation.

The archive remains unchanged and is a visual reference, not the application implementation. Cairo is now bundled in the Flutter app at `assets/fonts/Cairo-Variable.ttf`; `pubspec.yaml` registers the asset. Keep this file's extracted visual tokens as a reference, while `docs/architecture/ARCHITECTURE.md` describes the current implemented theme boundary and remaining token-migration work.
