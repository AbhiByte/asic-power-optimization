# ASIC Power Optimization

An OpenROAD experiment on a 16-bit GCD circuit using ASAP7 LVT and RVT cells at a 500 ps clock period. The goal is to reduce leakage while preserving setup and hold timing.

The project includes an RTL-to-GDSII baseline, a post-CTS scanner, two manual swaps and an automated LVT-to-RVT pass. Gate sizing is still planned.

**[Start with the project tickets](PROJECT.md)** for a step-by-step lab without worked solutions.

Worked notes — [01 · Inverters](notes/01-inverters.md) · [02 · Timing tables](notes/02-timing.md) · [03 · GCD and synthesis](notes/03-gcd.md)

## Quick start

Install Docker and Python 3. The scripts use a pinned Linux amd64 image and require x86 emulation on Apple Silicon. The first run downloads the image if needed and generates local files under `runs/`.

```bash
git clone https://github.com/AbhiByte/asic-power-optimization.git
cd asic-power-optimization
./run.sh baseline
python3 compare.py
./replay.sh scan       # list candidates
./replay.sh manual     # u22 only
./replay.sh example    # u10 only
./replay.sh            # automated Vt optimization
./replay.sh rollback   # force all trials to fail the 200 ps setup floor
./run.sh vt1           # apply the optimizer after CTS and route to GDSII
python3 compare.py vt1
```

Replay loads the saved post-CTS design in memory and estimates wire parasitics from placement. The two manual instance names are specific to this baseline. Exit discards changes. See `replay.tcl` for the exact commands.

## Multi-Vt experiment

**Post-route result** — Seven swaps reduced estimated leakage by 8.97% and total power by 0.063% on the 16-bit GCD at a 500 ps clock period. Leakage accounts for about 0.015% of baseline total power.

| After routing and extraction | Baseline | Multi-Vt |
|---|---:|---:|
| Leakage (nW) | 51.9942 | 47.3318 |
| Total power (µW) | 355.403 | 355.179 |
| Worst setup slack (ps) | 98.76 | 93.82 |
| Worst hold slack (ps) | 39.60 | 39.60 |
| Setup / hold TNS (ps) | 0 / 0 | 0 / 0 |
| Detailed-router violations | 0 | 0 |

Both runs started from identical synthesized netlists and produced GDSII and extracted SPEF files. The final Verilog netlists differ only in the [seven cell types](results/final-swaps.csv) selected after CTS. [Final report comparison](results/post-route.txt) comes from `python3 compare.py vt1`.

[Post-CTS replay](results/vt-replay.txt) kept seven of nine LVT-to-RVT substitutions. The other two trials (u61 and u77) lowered leakage but raised total power. A separate [forced rollback test](results/vt-rollback.txt) rejected all nine and restored the baseline. Power rows in these logs list internal, switching, leakage and total in watts.

## Read one real timing path

1. Spend 35 minutes on [Computation Structures, sequential logic](https://computationstructures.org/notes/sequential_logic/notes.html). Draw launch flop → combinational logic → capture flop. Setup checks the latest arrival against a deadline. Hold checks the earliest arrival against how long old data must remain stable. With a 500 ps deadline and 410 ps arrival, setup slack is 90 ps. A 30 ps slowdown leaves 60 ps if nothing else changes. Real clock arrival times and setup requirements affect the deadline.
2. Spend 30 minutes on the stage diagrams and reports in the [ORFS tutorial](https://openroad-flow-scripts.readthedocs.io/en/latest/tutorials/FlowTutorial.html). Then open the RTL (`runs/gcd.v`) and clock constraints (`runs/baseline.sdc`). Find the two 16-bit operands, subtractor and state registers. Explain the 100 ps I/O delays. The experiment uses 500 ps (2 GHz) instead of the bundled 310 ps to give the experiment timing margin. Keep this fixed across runs.
3. Follow the baseline log (`runs/baseline.log`) from synthesis (map RTL to gates), floorplan (define core and power grid), placement (assign legal locations), CTS (build a clock network), global routing (choose corridors), detailed routing (assign wires and vias), extraction (estimate wire resistance and capacitance) to GDS (layout geometry). Find each stage's files in results (`runs/results/asap7/gcd/baseline`).
4. Open the final report (`runs/reports/asap7/gcd/baseline/6_finish.rpt`). Search for `report_checks -path_delay max` and `min`. Annotate one path of each type. Identify startpoint, endpoint, arrival, required time, and slack. Setup slack = required − arrival. Hold slack = arrival − required. Total negative slack (TNS) sums negative endpoint slacks. Zero TNS can coexist with positive worst slack.

**Done when** you can explain one real path without notes and say why a gate on several paths cannot spend the slack of just the easiest path.

## How the optimizer works

Read [MIT's CMOS lecture](https://ocw.mit.edu/courses/6-012-microelectronic-devices-and-circuits-spring-2009/de333d22ec4230412f4e7bdd4da3d6ce_MIT6_012S09_lec13.pdf) for switching energy. Switching power scales roughly with activity × capacitance × voltage² × frequency. Internal power is dissipated inside cells. Leakage persists without switching. A higher threshold typically reduces leakage and drive current. A smaller gate can reduce input capacitance and leakage while slowing the output transition. Compare with [OpenROAD's existing timing and power recovery options](https://openroad.readthedocs.io/en/latest/main/openroad/rsz/README.html). Your experiment adds a simple policy to an existing flow.

Read [optimize.tcl](optimize.tcl). The script sorts candidates once by descending initial slack and rechecks each output before its trial. It requires at least 50 ps local setup slack before the swap. It keeps trials that reduce leakage without increasing total power, leave at least 20 ps setup and 10 ps hold globally, and pass slew and capacitance checks. These are experiment settings. The script checks placement after the pass.

Each VT line reports the proposed change before any rollback. The final summary includes only retained changes. Replay runs in memory. A fresh non-baseline flow variant applies the same script before routing.

[The flow hook](post_cts.tcl) runs the optimizer after CTS and before global routing for every non-baseline variant. Use a fresh variant name for each edit because Make can reuse existing results. Inspect the final netlist in `runs/results/asap7/gcd/<variant>/6_final.v` and the layout in `6_final.gds`. Standard ORFS CTS reports precede this hook. The trial logs capture updated metrics.

**Limits** — This is ASAP7 predictive data at one fast corner (BC, 0.77 V, 25 °C), with tool-estimated activity and no workload trace. A slow corner could expose setup failures. Router checks do not establish foundry signoff or functional equivalence. Avoid claiming measured silicon power or production timing closure.
