# Local profiles and durable receipts (KB-76)

`game/core/persistence/profile_store.gd` owns one device profile. Its default is
`user://profiles/device.json`; construct it with a different absolute or `user://`
path for isolated fixtures. `main.tscn::DeviceProfile`, implemented by
`game/core/persistence/device_profile.gd`, owns the production store for the
application lifetime. `entry_flow.gd::setup` initializes it once before presenting
the ordinary menu. Future Store/rewards/network consumers must use this same
`device_profile.store` rather than opening another writer. There is no autoload
or connection to live-run stat composition. KB-77 supplies award facts/delivery;
KB-78 owns Store rules/catalog/solo application.

## Calling contract

All operations are synchronous on the owner thread. Keep **one writer per path
in one game process**; simultaneous independent game processes writing the same
profile are unsupported. No callbacks, signals or awaits occur in production
transactions. The injectable `profile_files.gd` probe is for tests only.
Independently opened stale handles/transactions are rejected when committing;
this check is not an interprocess lock. Never recalculate a transaction from a
stale read and blindly retry it.

| Operation | Result / ownership |
| --- | --- |
| `open()` | Creates a fresh committed profile only if primary and backup are absent. Loads, migrates or recovers otherwise. Returns `{ok, code}` with recovery errors where relevant. |
| `snapshot()` | Detached, integer-normalized Dictionary; empty when not open. Mutating it has no effect until a successful commit. |
| `commit(candidate)` | Validates a complete snapshot against its current `profile_id`/`revision`, increments revision and replaces it atomically. The Store domain must validate prices, eligibility, refunds, Generation and duplicate user actions before calling. |
| `reserve_run_id()` | Commits the next authority run sequence before returning `{ok, code, run_id}`. Failure exposes no ID. |
| `apply_receipt(receipt)` | Commits Gem delta **and** receipt record together, or returns successful `duplicate` for the same fact. Reusing its identity with different Gems returns `receipt_conflict`. Zero-Gem receipts are valid and deduplicated. |
| `set_preferences(preferences)` | Saves the full supported preferences record. Does not apply display changes. |
| `remember_successful_endpoint(address, port)` | Saves an address/port pair atomically. Only the networking owner calls this after success; typed fields, failed attempts and lobby/result navigation do not call it. No transport work happens here. |

Inspect `ok`, not just the returned code. Failed validation or staging writes do
not apply the candidate. A failure around primary replacement returns
`commit_uncertain` and invalidates the loaded handle; reopen before retrying.
Replaying the same receipt safely resolves whether its original commit happened.
Purchase services should reopen and revalidate their domain operation. Migration
failure also leaves no usable in-memory profile. Never replace rejected data with
fresh defaults automatically.

## Version 2 disk schema

Every listed root field is required; unknown fields are rejected. Values contain
no Objects, Resources, stats, actors, waves, input, timers or pending run actions.

| Field | Meaning / validation |
| --- | --- |
| `schema_version` | `2`. Future versions are refused without replacing them from an older backup. |
| `profile_id` | 128 random bits encoded as 32 hex characters, generated on first creation. No account identity. |
| `revision` | Nonnegative commit revision; optimistic stale-transaction guard. |
| `next_run_sequence` | Positive next reservation; exhaustion fails explicitly. Transactions cannot rewind it. |
| `gems`, `generation` | Nonnegative exact whole numbers. Fresh values are 0. Future Store/lobby views hide Generation 0. Storage diagnostics may display raw values. |
| `purchase_history` | Array of `{id, category, level, cost, generation, refunded}`. IDs are unique nonempty strings; category is an opaque authored ID; level is positive; cost/Generation are nonnegative whole numbers; `refunded` is Boolean. Historical Generation cannot exceed the profile's. |
| `preferences` | Exactly `{display_name: String, fullscreen: bool}`. Fresh values are `""` and `false`; ordinary Options edits these values. Name is at most 64 characters, with no ASCII controls. |
| `last_endpoint` | Empty Dictionary until success, then exactly `{address: String, port: int}`. Address is nonempty, at most 253 characters and has no edge whitespace/ASCII controls; port is 1–65535. DNS/IP resolution belongs to networking. |
| `receipts` | Dictionary keyed by the JSON encoding of `[run_id, participant_id, award_sequence]`, with the complete normalized receipt as value. Never pruned or rewritten by a transaction. |

Each purchase record remains in history when refunded (mark it `refunded`) or
when advancing Generation (retain its historical Generation without refund).
KB-78 determines active levels from that domain history and performs balance,
history and Generation changes in one candidate. Structural validation does not
pretend to authorize a price, progression rule or a client-supplied award.

The receipt has exactly `{run_id, participant_id, award_sequence, gems}`. IDs are
nonempty strings up to 128 characters without ASCII controls; sequence is
positive; Gems are nonnegative. The authority allocates one stable participant
ID per run starter and a distinct sequence per award to that participant. It
must preserve the **same full receipt** on retries, including completion retries.
Names, actor IDs and process-local `core/session/ids.gd` identities are unsuitable.
Separate local participants use distinct receipt keys against the same device
profile. Remote devices route their own participants' facts to their own store.

Authority run IDs include the persisted profile namespace, reserved sequence and
a new 128-bit random nonce. The nonce prevents ID reuse even if corruption later
requires restoring a backup that predates a reservation. Reservation counters
are identity allocation metadata, not a resumable run. A remote authority must
transmit its run ID; clients must not mint a replacement on receipt delivery.
This is deduplication, not account authentication or offline receipt delivery.

JSON whole-number fields are normalized to integers on both load and mutation,
including receipts decoded by a transport. Supported integers are 0 through
2^53−1, the exact JSON double range; negative, fractional, Boolean-as-number and
overflowing values fail explicitly. Saves are bounded to 16 MiB. No silent
receipt eviction occurs at that limit: the commit fails and requires a future
explicit storage migration. Text IDs default to a 128-character bound.

## Migration and recovery

Version 1 is a **controlled pre-receipt fixture format**, not a claim that an
older production profile shipped. It has the same exact root fields except
`receipts` and `next_run_sequence`. Migration supplies empty receipts and next
sequence 1, preserves all other values, and commits version 2 before reporting
success. Missing/mistyped fields do not receive implicit defaults. Malformed
JSON, invalid schema and unsupported versions have explicit error codes.

Primary validation wins over backup regardless of leftover staged files. If the
primary is missing/corrupt/invalid, a valid backup is copied through
`.recovery.next` and atomically restored; `recovered_backup` reports the original
primary error. Recovery never overwrites the good backup with the bad primary.
An unreadable primary or a future primary version is refused in place. If no
valid committed copy exists, `no_valid_profile` reports both failures and leaves
the files for diagnosis. Staging files are never treated as committed saves.

Commit order on the supported local Linux filesystem is:

1. Write, flush and close the complete candidate at `.next` beside the primary.
2. Write/flush/close the last validated committed primary at `.bak.next`, then
   rename it over `.bak`. The initial creation has no previous backup.
3. Rename `.next` over the primary in the same directory, then publish the new
   in-memory snapshot. This rename is the commit point.

A normal close or killed process leaves the old or new complete snapshot; Gems,
purchase history, Generation and dedupe cannot be partly applied. An
acknowledgement lost after the commit point still deduplicates on restart.
Interrupted staging/backup files may remain and are replaced on a later attempt.
Recovery preserves its backup through its own interrupted write/rename.

The backup is the **previous committed snapshot**, so recovery from subsequent
primary corruption may roll back the most recent transaction. Balance and dedupe
roll back together; replaying a lost receipt restores its lost credit once.
Do not promise recovery of a transaction present only in the corrupted copy.
`FileAccess.flush` plus local same-filesystem rename establishes the tested
process-interruption contract; power loss, directory fsync, network filesystems,
cloud conflict resolution, malicious edits and concurrent independent writers
are outside this implementation's guarantees.

## Ordinary Options (KB-79)

Main → **Options** edits a detached display-name/fullscreen draft. **Save** calls
`DeviceProfile.save_preferences` → the existing `ProfileStore.set_preferences`
validation/atomic commit → `Window.mode` on the application window. It stays on
Options with visible success feedback. The saved mode is also applied during
startup/reload. No preview window change occurs while editing; Cancel/Escape/B
clears the draft and retraces history. Opening Options reads the owner's current
snapshot, including any intervening domain transactions. Progression, receipts,
run sequence and the successful endpoint remain untouched by preference edits.

The owner exposes load/save errors on Options and load errors/recovery on main.
Unreadable/unsupported/corrupt profiles follow the storage policy above and are
never replaced with defaults by the UI. Editing and Save are disabled when no
valid snapshot is loaded; **Retry loading saved settings** explicitly reloads it.
A failed staging save retains the draft for Save retry. An uncertain commit
invalidates the handle and requires reload to learn the committed values before
another save. Recovery reports that the previous snapshot may omit latest changes.
Profile errors do not prevent ordinary offline play. The DEBUG demo remains on
its own path and never applies a window mode.

Author layout/static actions in `options/options_screen.tscn`, styling (including
LineEdit) in the shared Theme, and semantic field/button order in
`options/options_focus.tres`. `options/options_screen.gd` adapts the text control
without owning saves or validation. Its Inspector `name_field` points to an
optional semantic `options/name_field.gd` LineEdit. `focus_controls()` includes
that field alongside the existing buttons; the focus policy handles both.
Text refresh preserves editing focus and caret; Left/Right edit text, Tab/Up/Down
navigate and Enter advances to the next authored focus target. Scene-only button
deletion/reparenting never recreates actions or invokes their handlers.

Trace: type a name → `edit_display_name` → `entry_flow.options_draft` → Save →
shared store schema/commit → disk `preferences.display_name` → fresh launch →
Options model → LineEdit. Fullscreen follows the same commit, then `Window.mode`.

## Review through side DEBUG

Open **DEBUG → Local profile • isolated demonstration**. Its fixed default path
is `user://debug/local_profile_demo/profile.json`, separate from actual device
progression. **New receipt pair**, then **Award participant 1** and **2**, adds
12 + 7 controlled Gems. Repeating either award or **Retry last receipt** changes
nothing. Reload or fully relaunch, reopen the page and retry again. **Interrupt
next award** leaves its award uncommitted; **Retry last receipt** then pays it
once. **Recover from backup** checkpoints the demonstration, corrupts only that
primary and recovers its checkpoint. **Reset demonstration** clears only its
known profile files. **Save sample preferences** stores a demo name/display flag
and sample endpoint without attempting a connection or applying settings.

`profile_screen.tscn` owns controls/layout, `shared/menu_theme.tres` owns styling,
`profile_focus.tres` owns focus, and `profile_demo.gd` owns fixture operations.
`profile_demo.tres` owns controlled receipt amounts, not scoring or Store tuning.
Trace: edit `first_award` there → duplicated demo Resource → receipt `.gems` →
`apply_receipt` snapshot/atomic file commit → next `model()` → screen details.
Deleting a control does not delete the operation or recreate the control.
The scene and semantic actions remain independently editable.

## Verification

Discover `options_ui`, `profile_storage` and `profile_ui` through `tools/game-test --list`.
The former uses temporary files, exact schema rejection, migration, recovery,
stale handles, 10 interrupted write/replace boundaries for purchases/receipts,
actual filesystem failures and fresh/killed Godot subprocesses. The latter uses
real main entry and GUI dispatch with simulated keyboard/controller/mouse,
saved scene deletion/rearrangement/Theme/focus edits, authored receipt changes,
menu teardown and unchanged multiplayer stat/config snapshots. Neither writes
the actual device profile. Graphical `profile_ui` checks painted panel pixels,
bounds/nonoverlap and captures through `KB_UI_CAPTURE_DIR` as documented in
[testing.md](testing.md). Actual run results and human validation status remain
on [KB-76](../tickets/history/KB-76.md).

`options_ui` exercises ordinary entry and real GUI dispatch with simulated
text/keyboard/controller/mouse, invalid names, actual staging-path failure,
uncertain commits, recovery/rejected loads, unrelated-field preservation, saved
scene/Theme/focus edits, DEBUG isolation and fresh Godot application subprocesses.
Graphical runs additionally assert native/window mode and painted layout.
Every fixture profile uses a temporary path. The CLI harness also gives ordinary
launch an isolated `XDG_DATA_HOME`; direct graphical commands must do the same.
Actual delivery results and remaining human validation are recorded on KB-79.
