# Training and nutrition image library

The catalog screens share one local image library for muscle maps, exercise
poses, and food photographs. Library entries are content-addressed by the SHA-256
of their normalized JPEG bytes, so uploading the same image again reuses the
existing file. The database stores bilingual labels, dimensions, content hash,
and links to catalog records; image bytes are kept outside the installation in
`%LOCALAPPDATA%\LogicFit\training-library`.

Uploads accept JPEG, PNG, and WebP. Files are decoded and validated, corrected
for orientation, resized to at most 1600 pixels on the long edge, flattened on a
neutral background, and compressed before they are saved. The library supports
preview, search, reuse, replacement in an item form, and removal of unlinked
assets. A linked asset cannot be deleted. Muscle records require a location map,
new exercise records require distinct start and end images, and new food records
require a cover image. Existing catalog entries without imagery remain intact
and can be updated without overwriting their historical fields.

The v16 migration only adds image metadata and link tables. It does not generate
images for existing entries and does not create cloud outbox operations. The
currently imported catalog has 297 muscles, 1,138 exercises, and 367 foods; its
original source contains no image assets. Those legacy entries therefore remain
without images until approved source artwork is supplied or staff add images
through the library. Do not substitute generic or fabricated exercise poses for
the missing approved imagery.

Database backup files include a checksum-verified `*.training-images` folder.
Restore places those images in the current user's persistent library directory
and repairs paths only in the staged database before the database swap.
