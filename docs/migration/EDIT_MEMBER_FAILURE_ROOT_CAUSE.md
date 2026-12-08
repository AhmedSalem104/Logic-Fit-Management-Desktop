# Edit Member Failure: Root Cause and Verification

## Observed failure paths

The former edit flow used a `showDialog<(String, String, String)>` result for the profile values, while its Cancel path returned `false`. The caller treated any non-null value as saved form data and dereferenced tuple members. Cancel therefore had a result-type mismatch and could enter the save/refresh path with an invalid value. The editor also closed before an asynchronous repository update had completed, so an authorization or SQLite error could surface outside the dialog and leave the user without a retryable form.

The previous menu also applied a fixed 36-by-36 `constraints` value to `PopupMenuButton`; Flutter applied it to the popup menu as well as its trigger, forcing Arabic menu labels into narrow wrapped rows and putting actions below the visible viewport.

## Changes

- The editor now loads the selected member from SQLite and opens a typed `showDialog<bool>`; `true` means the repository transaction committed, while `false`/`null` means no profile change was saved.
- Save validates the form, suppresses duplicate submissions, awaits `GymRepository.updateMember`, and closes only after commit. Errors leave the modal open with the draft values available for retry.
- The repository checks the authenticated actor's member-edit permission and member existence, then updates only the profile fields, audit row, and transactional outbox event inside one Drift transaction. Subscription, payment, freeze, attendance, and financial history are not updated.
- Cancel, header close, and Escape share a discard-confirmation path when fields are dirty. They are disabled while the transaction is in progress.
- The member quick-actions trigger has a compact hit target without constraining its popup menu.
- The backup validator now accepts the current schema version 6; this was exposed by the full regression run while adding the required file-backed persistence tests.

## Evidence

- `test/member_edit_workflow_test.dart`: prefill/save/reopen, refresh, unchanged history, no-change cancel, validation, cancel/X/Escape discard confirmation, injected SQLite failure and rollback, retry, duplicate-save suppression, authorization visibility, dark/light sizing, all four member quick actions, and file-backed database restart.
- The injected database failure uses a SQLite trigger on the outbox write. The transaction fails at `GymRepository._record` within `GymRepository.updateMember`; the test verifies the member, audit, and outbox remain unchanged, then removes the trigger and successfully retries the same draft.
- `test/database_backup_test.dart`: backup, restore, and preservation of a pre-restore copy against schema version 6.

Windows UI acceptance remains a separate release gate; automated widget/database tests alone are not evidence that a built Windows executable was exercised.
