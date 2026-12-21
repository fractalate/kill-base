# KB-41 measured core baseline

Measured 2026-12-21 with Godot `4.8.stable.official.6b1d9928d`, headless,
on an Intel Core Ultra 9 185H host (22 logical/affinity CPUs). The process ran
in Debian 13 userspace on Linux `7.3.7-arch1-1`; the visible cgroup CPU and memory
limits were unlimited. This is the development host, not confirmed deployment
hardware. One- and two-run commands ran sequentially after the test processes
finished. Host load and instrumentation still affect timings.

Raw reports:

- [One run](measurements/KB-41-one-run.json), seed 41.
- [Two simultaneous isolated runs](measurements/KB-41-two-runs.json), seeds 41/42.

Both have source fingerprint
`7e93eb55747f94dbb25a3bb1381a68376dc1def2502cc8cf8fa61808d0cd1b96`.
The reports include resolved content/configuration, command/build identity,
hardware/memory, setup counts, individual run distributions and measurement method.
See [testing.md](testing.md) for the environment, fixture API and commands.

## Workload and limits

Each run has its own World2D, clock/RNG and 500 initial production Runner bodies,
one scripted stationary Defender and 500 controlled loose XP/BP pickups.
The initial enemies and Defender have **1,000,000 current HP** to keep them alive
for measurement. Authored definitions remain unchanged; movement, collision,
navigation, targeting, contact, building attacks, weapons and collection use the
ordinary production rules. This is a sustained controlled crowd, not balance or
survival evidence. Aim rotates every 30 ticks. No physical input device is used.

Normal boundary schedules add one enemy per lane at ticks 60, 120 and 180.
Each measurement excludes 30 warmup ticks and samples the next 180 ticks
(31–210); each batch advances all runs, then awaits one engine physics frame.
There is no renderer, network replication or live projectile simulation. The
current core resolves turret hits immediately; its beams are visual effects.
Four to eight live participants remain unimplemented in KB-54 and are not
represented by extra configured slots or by the second isolated run.

## Results

Batch time covers all scripted authority steps in one process; per-run timings
and controller phase timings are in the raw reports. These are elapsed CPU-side
wall durations in milliseconds, with nearest-rank percentiles.

| Measurement | Mean batch | p50 | p95 | Max | Measured elapsed / 180 batches |
| --- | ---: | ---: | ---: | ---: | ---: |
| One run | 38.71 | 37.89 | 46.21 | 49.54 | 7.38 s |
| Two runs | 73.96 | 72.76 | 83.04 | 91.17 | 14.05 s |

Measured elapsed additionally includes count collection and physics-frame waits;
the mean complete batch interval is 40.98 ms / 78.03 ms respectively. Setup
(including the initial frame) takes 0.42 s / 0.85 s. These measurements exceed
the core's 16.67 ms logical tick interval even before rendering or replication.
They establish no 60 Hz capacity guarantee or maximum participant count.

| Counts, per run | One / seed 41 | Two / seed 41 | Two / seed 42 |
| --- | ---: | ---: | ---: |
| Initial legal enemies | 500 | 500 | 500 |
| Setup candidates attempted | 738 | 738 | 717 |
| Rejected blocked setup candidates | 238 | 238 | 217 |
| Setup placement backlog | 0 | 0 | 0 |
| Sampled live enemies min → max | 500 → 512 | 500 → 512 | 500 → 512 |
| Final actors (including Defender) | 513 | 513 | 513 |
| Final loose pickups | 500 | 500 | 500 |
| Live projectiles | 0 | 0 | 0 |
| Scheduled entries due / attempted / accepted | 12 / 12 / 12 | 12 / 12 / 12 | 12 / 12 / 12 |
| Rejected scheduled entries | 0 | 0 | 0 |
| Overdue spawn backlog | 0 | 0 | 0 |
| Future scheduled arrivals | 52 | 52 | 52 |

Setup rejection means a candidate footprint intersects a foundation/standing
structure; the builder tries another candidate. These are separate from actual
boundary-entry rejections. Future arrivals are also separate from overdue backlog.
The current scheduler consumes rejected attempts, so zero backlog alone would
not establish successful entry. All three quantities are reported explicitly.

| Process memory | One run | Two runs |
| --- | ---: | ---: |
| Godot static allocation peak | 55.06 MiB | 62.40 MiB |
| Sampled process RSS peak | 141.20 MiB | 148.96 MiB |

RSS is a sampled lower bound, polled every 50 ms, and includes more than Godot's
static allocations. The import process is excluded. Static peak covers the whole
measurement process, including setup; start/end samples are in the reports.

## First measured bottleneck

`movement_targeting` is the largest phase: **31.34 ms** per tick in the single
run, **30.71 ms / 29.92 ms** per run in the two-run process. It accounts for
roughly 81–82% of each authority step. `attacks_hits` is next at 6.47 ms in the
single run and 6.12 / 5.69 ms in the pair. Spawn expiry and death/reward phases
are much smaller under this controlled load.

The measured boundary is the movement/targeting phase, which loops through
`Runner.advance`, `World.street_path`/`StreetRoutes.path` and physical motion.
Navigation versus collision cost has not been measured separately. That is the
next profiling boundary if optimization is pursued; these results do not justify
claiming a particular allocation or collision algorithm is the cause. No pooling,
spatial-index or simulation-frequency change was made here.

## Verification and follow-up

The clean suite passed all 17 tests, the no-playtests suite all 14, and the CLI
tools all 7 checks. P03 render, entry and menu scripts passed with real Xvfb/Mesa
software graphics and simulated input; this is separate from the headless horde.
See [KB-41](../tickets/history/KB-41.md) for logs and implementation failures that
were corrected before these final measurements.

The user accepted KB-41 on 2026-12-21 (“its done”). KB-80 owns DEBUG visual selection and layout;
KB-54 owns actual independent participants; KB-84/KB-88 own replication and
deployment measurements. Actual device usability, rendered horde readability,
4–8 participants and home-hosted network capacity remain untested. The initial
500-enemy/4–8-participant proposal is an engineering sizing question, not a game
capacity rule. Deployment decisions recorded on KB-88 remain unresolved.
