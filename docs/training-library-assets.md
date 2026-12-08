# Training library images, sources, and coverage

The training catalog is populated locally from image sources that permit
commercial in-app use. The image bytes are stored in the user's persistent
`%LOCALAPPDATA%\LogicFit\training-library` folder, outside `dist`; Drift keeps
the content hash, dimensions, file path, source, license, attribution, and
import timestamp. Catalog links use the existing muscle/exercise/food media
tables. Schema v17 adds source/license provenance and bilingual curation notes.
This import is local-only: it does not create, acknowledge, or replay outbox
operations and does not initialize or contact Supabase.

## Sources

| Library | Source | Terms and use |
|---|---|---|
| Muscle anatomy | [BodyParts3D / Anatomography](https://lifesciencedb.jp/bp3d/info_en/webapi/) | CC BY 4.0. Required credit stored with each image: “BodyParts3D © Life Science Integrated Database Center, licensed under CC BY 4.0 International.” |
| Exercise photos | [Free Exercise DB](https://github.com/yuhonas/free-exercise-db) | The repository publishes its material under the Unlicense/public-domain dedication. Each matched dynamic exercise receives separate start/end positions. |
| Exercise illustrations | [RepDB](https://github.com/RepDB/exercise-dataset) | Free-tier commercial use inside applications with attribution; no redistribution as a separate dataset. The required credit is linked in the project README and stored per image. |
| Exercise illustrations | [Marvin Nazari](https://github.com/MarvinNazari/exercise-images) | CC0 1.0. These AI-generated illustrations are explicitly identified in image provenance and are not presented as professional coaching or medical advice. |
| Food catalog | [Ingredient Atlas](https://github.com/ionmesca/ingredient-atlas) | CC0 1.0 metadata and AI-generated images. Source documentation says review is best-effort; images are not nutrition, allergy, or medical advice. |
| Food catalog fallback | [Culinary Assets](https://github.com/cosmintrica/culinary-assets) | CC0 1.0 illustrations for exact catalog matches not present in Ingredient Atlas. |

The BodyParts3D repository's current license notice was checked against the
archive update dated 2026-11-26, which states that the effective license is CC
BY 4.0 even though some older model headers still say CC BY-SA 2.1 Japan.

## Matching and display rules

- Muscle names with an exact BodyParts3D term use that highlighted 3D structure.
  When only an anatomical region is represented, the record is linked to the
  closest regional muscle map and the detail view states that it is regional,
  not a separately resolved muscle.
- Exercises use two distinct source images for `start` and `end` whenever the
  source describes a changing range of motion. Isometric holds use one
  `gallery` pose and disclose why no changing start/end pair exists. Carefully
  selected name/equipment variants carry a bilingual note describing the
  difference.
- Food images are linked by exact display names, source aliases, or a reviewed
  base-ingredient match. A generic ingredient image is labeled as not showing
  the exact preparation/recipe. Unmatched dishes and ingredients remain
  image-free only with a bilingual reason in the item's details.
- Images are imported through the same validation, resize, JPEG normalization,
  stable SHA-256 de-duplication, and app-managed file storage used by staff
  uploads. Image-library cards expose the source and license, and their
  attribution details are available in the tooltip. New uploads without
  verified rights are marked as unverified.
- Staff can replace or add images through the existing image library in the
  create/edit catalog workflow. Linking a verified picture removes an obsolete
  “no licensed match” note; source-quality notes remain visible.

## Coverage

Coverage is measured against the catalog rows in the local SQLite database, not
against the number of available source files. `tool/audit_training_media_coverage.py`
performs the read-only post-import verification and reports image files,
provenance, complete exercise pairs, records without a match, their explanation
counts, SQLite integrity, foreign keys, and outbox states. The release report
records the measured values from the user's database after import.

### Previous local coverage before 1.0.47 completion — 2026-11-28

| Catalog | Records with images | Coverage | Unpictured records |
|---|---:|---:|---:|
| Muscles | 297 / 297 | 100% | 0 |
| Exercises | 1,080 / 1,138 | 94.9% | 58, each with an Arabic and English reason |
| Foods | 298 / 367 | 81.2% | 69, each with an Arabic and English reason |

At that checkpoint the library contained 2,370 content-deduplicated JPEG files.
The release 1.0.47 completion below supersedes its exercise and food coverage
counts. Of the muscle links, 164 are regional anatomy maps rather than
individually resolved structures. Ninety-one food links represent the matching
base ingredient rather than a verified preparation or recipe. Those caveats
remain attached to their catalog records.

The v16→v17 import preserved every pre-existing non-audit table row, all
pre-existing audit rows, and all integer-minor-unit totals. It appended 4,045
audit events for 2,370 media records and 1,675 catalog links. The 110 pending
outbox operations retained their exact ordered-row digest; synchronization was
not started. SQLite integrity passed and the foreign-key check returned zero
issues. The machine-readable result is recorded in
`docs/test-reports/training-media-coverage-2026-11-28.json`.

### Full local coverage — Logic Fit 1.0.47+20261128

The 58 previously unpictured exercises now each have an original start/end
illustration pair, and the 69 previously unpictured food records each have a
distinct original catalog illustration. Three neck isometric exercises show
setup and held-pressure views; their bilingual curation notes explicitly state
that there is no joint range of motion. The remaining 55 exercise gaps have
movement-sequence illustrations. These original vector artworks are
schematic—not photographs—and have not been medically or coach reviewed.
Each file is attributed to Logic Fit and labelled as original project artwork;
no third-party image bytes were copied into these 185 additions.

| Catalog | Records with images | Coverage | Unpictured |
|---|---:|---:|---:|
| Muscles | 297 / 297 | 100% | 0 |
| Exercises | 1,138 / 1,138 | 100% | 0 |
| Foods | 367 / 367 | 100% | 0 |

The library now has 2,555 images with 2,555 provenance records and 2,921
catalog links. All 185 new files passed format, dimension, SHA-256 and
catalog-link checks. The 297 pre-existing muscle-media rows, all 2,370 prior
media/provenance rows, and all prior exercise/food links were preserved exactly.
SQLite remains schema v17; no migration was needed. No financial table or
integer-minor-unit total changed, and the 110 pending outbox rows retained their
ordered-operation digest. The focused import test passed against both an
isolated backup copy and the closed user's local database. Full evidence is in
[`training-media-coverage-1.0.47.json`](test-reports/training-media-coverage-1.0.47.json).
The focused detail-view widget test also passed. A broader multi-size catalog
widget command completed six cases but stalled in its final responsive-screen
case without an assertion trace; it was interrupted, so that broader responsive
case remains unverified.

An additional commercial-use food-image candidate was reviewed: the Restrain
Food Database describes 4,286 images with individual Creative Commons licenses.
The local archive was incomplete, so none of those files were imported; exact
catalog matches and an inspectable license are required before reuse. See the
[published dataset description](https://pmc.ncbi.nlm.nih.gov/articles/PMC9682305/)
and [OSF project](https://osf.io/7gcsk/).

## License references

- [BodyParts3D license](https://dbarchive.biosciencedbc.jp/en/bodyparts3d/lic.html)
- [BodyParts3D current-license notice](https://dbarchive.biosciencedbc.jp/update_histories/180)
- [Free Exercise DB license](https://github.com/yuhonas/free-exercise-db/blob/main/LICENSE.md)
- [RepDB in-app license](https://github.com/RepDB/exercise-dataset/blob/main/LICENSE-DATA.md)
- [Ingredient Atlas license notes](https://github.com/ionmesca/ingredient-atlas)
- [Culinary Assets CC0 notice](https://github.com/cosmintrica/culinary-assets/blob/main/LICENSES/CC0-1.0.txt)
