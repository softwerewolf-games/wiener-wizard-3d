# Performance checks

Use Python 3.9+ and the Godot 4.8 editor. Run commands at repository root. Windows users can substitute `py -3` for `python3`. On a fresh machine `python3 tools/setup_godot.py` downloads a checksum-pinned editor into `.tools` using curl. It supports Apple Silicon and Intel Macs, Linux x64 and Windows x64. To use an existing installation set `GODOT` to the editor binary. Use the console executable on Windows.

## Before and after a change

```sh
python3 tools/ww.py check
python3 tools/ww.py bench --profile cpu --out artifacts/before
# Edit and run the same workload on the same device
python3 tools/ww.py bench --profile cpu --out artifacts/after --baseline artifacts/before/report.json
python3 tools/ww.py compare artifacts/before/report.json artifacts/after/report.json
```

`check --network` includes a four-process ENet loopback test and needs Bash. On platforms without Bash use the headless suite and test connections separately. The benchmark command exits nonzero on a failed budget, relative regression, engine error, incompatible comparison or invalid workload. Omit `--out` for a unique timestamped path. An existing output directory is protected. Use `--runs 1` for an exploratory pass.

| File in each benchmark directory | Contents |
|---|---|
| report.json | Median metrics, device, engine, profile and revision. Use as comparison input. |
| summary.md | Metrics, changes and threshold failures |
| trials.json | Individual trial results for estimating variability |
| Scenario .txt and .log files | Raw samples and engine diagnostics |

## Full crowd stress test

Run the same scenarios with `--massive` to exercise the late-game cap of 384 enemies in horde and squad. Both refill before each tick. Squad includes its boss in that count. Movement remains empty. The standard run stays at 88 so older reports remain comparable. The runner rejects comparisons across crowd sizes and applies the same budgets to both sizes.

```sh
python3 tools/ww.py bench --massive --out artifacts/massive-cpu
python3 tools/ww.py bench --massive --profile 1080p --out artifacts/massive-1080p
```

## Device coverage

Use `--profile cpu` on any host, including CI. Use `720p` (1280×720), `800p` (1280×800), `1080p` (1920×1080) or `1440p` (2560×1440) with a real display. Run one job at a time, keep the window visible, close other graphics-heavy apps and keep the same power mode, refresh rate, drivers and display. Do not use host FPS limits. The runner disables VSync and verifies a pixel readback after timing. The profile sets resolution and target. It cannot emulate a slower CPU, GPU or handheld power envelope.

Suggested coverage for a candidate build includes a Steam Deck at 800p, a Windows integrated GPU at 720p and 1080p, a discrete GPU at 1080p and 1440p, and the development Mac. Run each device against its own prior revision. Copy the compact reports to one machine to tabulate them without treating different machines as comparable baselines.

```sh
python3 tools/ww.py bench --profile 800p --out artifacts/handheld
python3 tools/ww.py bench --profile 1080p --out artifacts/desktop
python3 tools/ww.py matrix artifacts/handheld/report.json artifacts/desktop/report.json
```

`matrix` lists absolute budget status across devices. An asterisk means there were local changes. Use `compare` for regression decisions. It requires matching schema, profile, trial count and hardware metadata including OS, CPU model and thread count, RAM size, architecture and Godot version. Rendered comparisons also match GPU, graphics API, renderer, dimensions, VSync and MSAA. Identical model strings do not guarantee identical machines, power limits or driver revisions. Keep those conditions consistent yourself.

## What is measured

Three fresh processes per scenario by default, interleaved by trial. Each uses seed 47173 and 60 Hz fixed simulation steps. Discard 120 warmup frames, then measure 360 consecutive intervals using the monotonic clock. The reported metric is the median of each trial's nearest-rank percentiles. Frame time comes from elapsed wall time between consecutive ticks, including presentation work. Godot's fixed delta is used only for simulation. Throughput FPS is the reciprocal of mean measured frame time. It describes uncapped engine throughput on the editor binary. Validate shipped builds on real devices before release.

| Scenario | Workload |
|---|---|
| movement | One wizard traverses the fairground with jumps, slides, dashes and rotating camera. No enemies. |
| horde | One wizard with automatic and manual spellcasting, late-game enemies refilled to 88 before each tick |
| squad | Four scripted players with shared chest powers, a boss, 88 enemies total, dense fields and a compressed snapshot every fourth tick |

The fixture uses the game session, arena, characters, combat, HUD and render path. It disables death, level-up choices and physical audio output. Extra players use local inputs. The squad measures the host's roster, combat snapshot, serialization and compression cost. Payload size is per snapshot before fragmentation and transport overhead. Network latency, packet loss and client decode time need separate tests. The driver rejects missing samples, empty rendered frames, missing movement, thin crowds and incomplete squad workloads.

- **Tick** measures the authoritative gameplay step. Snapshot encoding and fixture setup are separate.
- **Loop** measures the full headless iteration including engine, game scripts, visual data preparation and fixture overhead. Headless runs do not report graphics FPS.
- **Frame** includes the rendered loop and engine scheduling. It measures the entire interval. Use a GPU profiler to isolate shader or rendering costs. Inspect p99 and over-budget percentage for hitches. Inspect draw calls and primitives for rendering workload.
- **Static memory** uses Godot's tracked allocations in MiB. Growth is peak minus the start of sampling. This excludes some driver and system allocations. Use a long soak to diagnose leaks.

## Gate policy

[policy.json](policy.json) is the source of truth. Initial engineering targets assume 60 FPS. Frame p95 must fit one frame (16.67 ms), p99 two frames (33.33 ms). Headless loop p95 is capped at 16.67 ms. Tick p95 has 8 ms, encoding p95 has 2 ms and compressed snapshot p95 has 4,320 bytes. Static allocations have a 256 MiB peak limit and 16 MiB growth allowance.

Relative gates use the larger of a fractional increase and an absolute allowance. For example frame p95 must increase by more than both 15% and 0.75 ms to fail the relative test. The absolute gate still applies. See the regression map for each pair in fractional and native metric units. Results near a boundary warrant another paired measurement and review of all trials.

## CI and baselines

The Game checks workflow runs headless checks and benchmarks on GitHub-hosted Linux, Windows and macOS. Linux also runs the ENet test. Pull requests with a compatible suite and the same Godot pin on the base revision benchmark both checkouts sequentially on the same runner. When the engine version changes, CI enforces absolute budgets alone. Record three trials per version on the same physical device and review those results side by side. CI uploads results for 14 days. Hosted machines vary, so retain physical-device runs separately.

Commit only reviewed clean-revision reports under `benchmarks/baselines/<device>/<profile>.json`. Keep the original trial logs in the run artifacts. Record machine, power mode and any constraints in the baseline notes. If the benchmark protocol changes, bump the schema, explain the change and remeasure the reference. Keep the old evidence available through Git history.
