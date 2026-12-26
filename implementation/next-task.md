# Prepared next task: settings that survive closing the game

[KB-76](../tickets/history/KB-76.md) is **user-accepted and Done** as of 2026-12-26.
Its developer demonstration checked that progress saves correctly and a reward
is paid only once. [KB-35](../tickets/history/KB-35.md) remains open for rewards/Store.

The next coherent ready chunk is the **ordinary Options journey** within
[KB-79](../tickets/history/KB-79.md). Its prepared-chunk section records the scope,
observable criteria, existing code and remaining owners. This preparation does
not start implementation or claim that full KB-79 is ready for closure.

## Continuation prompt

> Do the next thing: deliver the complete local Options journey prepared on
> KB-79. Enable Options on the normal main menu, let me edit and save the supported
> display name/fullscreen settings, apply the actual window mode, and restore
> saved settings after closing/relaunching. Include Save/Cancel/Back, clear
> validation/storage feedback, one shared production profile owner, and preserved
> editable scene/Theme/focus/semantic-flow boundaries. Keep the DEBUG profile
> isolated and preserve unrelated progression/receipt/endpoint fields. Verify
> real input/GUI and relaunch/window behavior, finish with the clean suite, and
> leave the delivered chunk awaiting my validation.

Read [local-profiles.md](local-profiles.md) and [UI-authoring.md](UI-authoring.md).
Current `main/main_screen.tscn` disables Options; `entry_flow.gd` and
`menu_router.gd` have no normal Options route or application profile owner.
KB-76 stores the two preferences but does not apply window behavior. Inspect
these actual seams before choosing the implementation; no Options fixture exists
yet. The ticket records planned verification without claiming it has run.

Keep the accepted solo/DEBUG journey intact. Full KB-79 still needs KB-78 Store,
KB-86 networking/local-party/lobby, KB-71 lifecycle/configuration and KB-75 results.
Those integrations and their policy/tuning prerequisites remain separate; an
Options-only acceptance must not close KB-79 or KB-36.

## Brief test to include at delivery

Purpose: the game remembers your settings after closing.
1. Open Options, change the name/fullscreen setting, and save.
2. Quit and reopen; expect the saved settings.
3. Change them, cancel, and reopen Options; expect the previous saved values.
