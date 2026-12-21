# Mac Studio reference

Clean revision `58fc965` on 2026-12-21. Apple M5 Ultra, 96 GiB RAM, macOS 27.2, Godot 4.6.1 official editor, GL Compatibility, VSync disabled for rendered trials. System power mode was left unchanged and was not recorded. Each cell is the median of three trial p95 values, in milliseconds. Every scenario passed the initial budgets.

| Workload | [CPU tick](cpu.json) | [800p frame](800p.json) | [1080p frame](1080p.json) |
|---|---:|---:|---:|
| Movement | 0.096 | 3.645 | 3.720 |
| Solo horde | 0.853 | 5.562 | 5.651 |
| Four-player host | 1.582 | 8.399 | 8.450 |

The 1080p squad run recorded 8.983 ms p99 frame time, 0.254 ms p95 snapshot encoding time, 2,828 compressed bytes per snapshot at p95, and 1,237 draw calls at p95. Check those draw calls when profiling slower systems. The 800p resolution was also tested on this Mac. Physical Steam Deck and PC measurements are outstanding.

From this repository root on matching hardware run the following to compare a candidate.

```sh
python3 tools/ww.py bench --baseline benchmarks/baselines/m5-ultra/cpu.json
python3 tools/ww.py bench --profile 1080p --baseline benchmarks/baselines/m5-ultra/1080p.json
python3 tools/ww.py matrix benchmarks/baselines/m5-ultra/*.json
```

See the [methodology and device coverage guide](../../README.md) to collect new references.
