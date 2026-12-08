# Egyptian mobile phones and reversible member deletion

New member registrations and changed phone numbers must be Egyptian mobile numbers
with 11 local digits and one of the prefixes 010, 011, 012, or 015. The input
accepts Arabic-Indic and Eastern Arabic digits and standard Egyptian international
formats (+20 or 0020). Spaces, parentheses, and hyphens are allowed for readable
formatting; letters and other punctuation are rejected. All equivalent spellings
are normalized for duplicate detection. Phone numbers remain unique across both
active and archived member records so a later restoration cannot create a conflict.
Validation is enforced in the repository as well as the form. The duplicate check
runs inside the local write transaction. Existing stored numbers are not changed;
an unchanged nonempty legacy value may remain when another profile field is edited.

The authorized member deletion action sets the existing `archived_at` marker and
records an audit event and transactional outbox event. It retains the member's
subscriptions, payments, attendance, and other history. The member is hidden from
the default member list and can be restored from the deleted-members filter. An
archived member cannot check in or receive a new subscription until restored.
Neither operation changes the SQLite schema or enables cloud synchronization.
