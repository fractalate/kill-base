# Kill Base | Status effects

## Applying a status

Fire, ice and electricity can deal elemental damage alone. Each weapon, enemy or building separately defines which status effects, if any, its attacks can apply. For example, a fire attack can ignite a target only if its source explicitly includes burning.

Each weapon, enemy or building sets its own application chance for each effect, up to guaranteed application. Only eligible targets roll for application. Defenders and buildings generally inflict effects on enemies. Enemies generally inflict them on Defenders and buildings.

A building can affect Defenders, enemies or both. For example, a fire pit could work like a wall and ignite anyone eligible who touches it. With a 100% chance and enemies as its only targets, every enemy that touches it catches fire while Defenders can safely stand beside it.

**Application cooldown.** Status application has its own cooldown, separate from the attack cooldown. A fire pit can deal elemental damage on each attack while only applying burning periodically. Existing burns continue on their own timers.

## Stacking

Each status defines how repeated applications combine strength and duration and how far it can stack. A status can set its own limit or allow unlimited stacking. The same rules apply when spectator slots grant that effect. The stacking rule determines what happens on reapplication.

| Stacking rule | What happens on another application | Existing examples |
| --- | --- | --- |
| Add strength, independent timers | Strengths add together. Each contribution expires on its own schedule. | Burning and Chill before Freeze |
| Extend duration only | Strength stays constant and the new duration extends the remaining time. | No current example |
| Add strength and duration | Both strength and remaining duration increase by the new contribution. The full combined bonus lasts until expiry. | Temporary buffs from pickups and buildings, grouped by stat per Defender |

Ordinary statuses use independent timers unless their rule says otherwise. Effects can have special interactions such as Chill triggering Freeze.

## Fire spread

By default, fire spreads only from enemy to enemy through physical contact. The chance is small and independent of the original ignition chance. The host can enable Enemy Fire Spread to Defenders so enemies can also ignite Defenders on contact. Neither Defenders nor buildings ever pass fire on. Buildings never catch fire through contact spread.

Direct effects are separate. An enemy attack can still inflict burning on a Defender or building, and a fire pit can still ignite eligible targets.

## Chill and Freeze

Chill reduces Move Speed. When active Chill effects add up to at least 100% movement reduction, the target freezes in place. Like Stun, Freeze prevents movement and all attacks, including automatic attacks. Freeze lasts for the longest remaining duration among those Chill effects, even after the combined slow drops below 100%. Measure the remaining durations at the moment Freeze starts. Frozen enemies deal no contact damage until they thaw. Frozen targets are immune to new Chill applications until they thaw. Attempts during Freeze neither extend it nor leave a slow afterward.

For example, four simultaneous 25% Chills lasting one second freeze the target for one second. Apply four 25% Chills lasting ten seconds each, one per second, and the target spends three seconds slowing down before freezing for ten seconds. The long duration illustrates the timing and is unlikely in ordinary play.

## Other statuses

- Weakness reduces outgoing damage.
- Stun temporarily prevents movement and attacks.
- Bleeding deals damage over time and hurts more while moving.
- Vulnerability reduces Resistance.
- Marked increases the chance that incoming attacks critically hit.
- Shock reduces attack speed, including a turret’s firing rate.
- Corrosion reduces Armor, giving physical attackers a reason to focus on the affected target.
- Brittle makes a target take extra damage from the next physical hit, which consumes the effect.
- Poison deals damage over time and reduces passive Recovery.
- Disruption temporarily disables a building’s ability without damaging it.

---

## Open questions

- Does each target have its own application cooldown?
- Does sustained contact give fire repeated chances to spread?
- Does Stun suppress contact damage?
- **Refresh.** Reset the timer on reapplication. Can a shorter application shorten the remaining time?
- **Strongest wins.** If the strongest copy expires first, does a weaker active copy take over? For duration-only stacking, which strength applies when the values differ?
- **Caps.** Consider separate limits on stack count, total strength and duration. At the limit, should another hit be ignored, refresh a timer or replace a stack?
- **Threshold transformation.** Consider generalizing Chill triggering Freeze. Which contributions count toward the threshold, and what happens to them when the new status begins?

## Potential playtests

### A fire pit at the wall

Have a Defender and an enemy touch a fire pit with guaranteed ignition. When it targets enemies only, only the enemy should burn. Repeat with both groups eligible and check that both catch fire. Set the fire pit to deal elemental damage every half second and apply a four-second burn every two seconds. Keep an enemy in contact for two and a half seconds. Check that direct hits continue between the two burn applications. For burns dealing 5 damage per second each, track burn damage separately. Expect 5 damage per second for the first two seconds, 10 for the next two and 5 for the final two. Both burns should be gone after six seconds.

### Fire spreads by touch

Move a burning enemy away from the fire pit. Keep a second enemy close but separated by a small gap. Fire should never cross the gap. Bring the enemies into contact and repeat across many trials to check that spread is possible but uncommon.

### A horde of burning aliens

Walk a Defender through a burning horde with Enemy Fire Spread to Defenders off. Contact damage still applies, but the Defender should never catch fire from touching the aliens. Repeat with the option on. Each eligible contact carries the usual small chance of ignition. Check that a gap still prevents spread.

### A firebreak in the crowd

Place a Defender or building between two enemies so the enemies cannot touch. Apply burning directly to the middle target. Neither enemy should catch fire from it, even with Enemy Fire Spread to Defenders enabled. A burning enemy touching the building should never ignite it through spread.

### Frozen until the last Chill expires

Apply four one-second Chills at 25% strength simultaneously. The target should freeze immediately and regain movement after one second.

Then apply four ten-second Chills at 25% strength at 0, 1, 2 and 3 seconds. Move Speed should fall to 75%, 50% and 25% of normal over the first three seconds. At 3 seconds the remaining durations are 7, 8, 9 and 10 seconds. The target freezes and stays frozen through the earlier expirations. Check that even automatic attacks stop during Freeze and can resume after thawing. Have a Defender touch the frozen enemy and verify that the Defender takes no contact damage. Try applying another ten-second Chill at 12 seconds. It should have no effect. Full movement returns at 13 seconds, and a fresh Chill can apply again after thawing.

### Fire without burning

Compare two fire attacks with identical elemental damage. Give only the second attack a guaranteed burn for this test. Both hits should deal the same initial damage, and only the second should ignite the target. Repeat with attacks from an enemy and a building.
