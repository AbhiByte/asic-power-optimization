# ASIC Power Optimization

An OpenROAD experiment on a 16-bit GCD circuit using ASAP7 LVT and RVT cells at a 500 ps clock period. The goal is to reduce leakage while preserving setup and hold timing.

The project includes an RTL-to-GDSII baseline, a post-CTS candidate scanner, and a reproducible single-cell swap. Automated gate sizing and Vt selection are planned extensions.

**[Start with the project tickets](PROJECT.md)** for a step-by-step lab without worked solutions.

Worked notes — [01 · Inverters](notes/01-inverters.md) · [02 · Timing tables](notes/02-timing.md) · [03 · GCD and synthesis](notes/03-gcd.md)

## Quick start

Install Docker and Python 3. The scripts use a pinned Linux amd64 image and require x86 emulation on Apple Silicon. The first run downloads the image if needed and generates local files under `runs/`.

```bash
git clone https://github.com/AbhiByte/asic-power-optimization.git
cd asic-power-optimization
./run.sh baseline
python3 compare.py
./replay.sh
./replay.sh example
```

Replay loads the saved post-CTS design in memory and estimates wire parasitics from placement. The example also swaps u10 to the regular-Vt version. Run it before changing the starter code. The instance name is specific to this baseline. Exit discards changes. See `replay.tcl` for the exact commands.

| Measured stage | Worst setup (ps) | Worst hold (ps) | Leakage (nW) | Total (µW) |
|---|---:|---:|---:|---:|
| Post-CTS replay | 99.33 | 39.91 | 51.9942 | 356.985 |
| Same replay after one manual swap | 99.52 | 39.91 | 51.3520 | 356.939 |
| Baseline after routing | 98.76 | 39.60 | 51.9942 | 355.403 |

Compare the first two rows only for the swap. Compare the third only with another finished run. The example saves about 1.24% leakage and 0.013% total. Leakage starts at just 0.015% of the estimated total. Check units before computing percentages. A changed input capacitance can affect upstream gates too, so worst slack need not move in the direction you predict.

## Read one real timing path

1. Spend 35 minutes on [Computation Structures, sequential logic](https://computationstructures.org/notes/sequential_logic/notes.html). Draw launch flop → combinational logic → capture flop. Setup checks the latest arrival against a deadline. Hold checks the earliest arrival against how long old data must remain stable. With a 500 ps deadline and 410 ps arrival, setup slack is 90 ps. A 30 ps slowdown leaves 60 ps if nothing else changes. Real clock arrival times and setup requirements affect the deadline.
2. Spend 30 minutes on the stage diagrams and reports in the [ORFS tutorial](https://openroad-flow-scripts.readthedocs.io/en/latest/tutorials/FlowTutorial.html). Then open the RTL (`runs/gcd.v`) and clock constraints (`runs/baseline.sdc`). Find the two 16-bit operands, subtractor and state registers. Explain the 100 ps I/O delays. The experiment uses 500 ps (2 GHz) instead of the bundled 310 ps to give the experiment timing margin. Keep this fixed across runs.
3. Follow the baseline log (`runs/baseline.log`) from synthesis (map RTL to gates), floorplan (define core and power grid), placement (assign legal locations), CTS (build a clock network), global routing (choose corridors), detailed routing (assign wires and vias), extraction (estimate wire resistance and capacitance) to GDS (layout geometry). Find each stage's files in results (`runs/results/asap7/gcd/baseline`).
4. Open the final report (`runs/reports/asap7/gcd/baseline/6_finish.rpt`). Search for `report_checks -path_delay max` and `min`. Annotate one path of each type. Identify startpoint, endpoint, arrival, required time, and slack. Setup slack = required − arrival. Hold slack = arrival − required. Total negative slack (TNS) sums negative endpoint slacks. Zero TNS can coexist with positive worst slack.

**Done when** you can explain one real path without notes and say why a gate on several paths cannot spend the slack of just the easiest path.

## Implement and test the policy

Read [MIT's CMOS lecture](https://ocw.mit.edu/courses/6-012-microelectronic-devices-and-circuits-spring-2009/de333d22ec4230412f4e7bdd4da3d6ce_MIT6_012S09_lec13.pdf) for switching energy. Switching power scales roughly with activity × capacitance × voltage² × frequency. Internal power is dissipated inside cells. Leakage persists without switching. A higher threshold typically reduces leakage and drive current. A smaller gate can reduce input capacitance and leakage while slowing the output transition. Compare with [OpenROAD's existing timing and power recovery options](https://openroad.readthedocs.io/en/latest/main/openroad/rsz/README.html). Your experiment adds a simple policy to an existing flow.

Edit [optimize.tcl](optimize.tcl). The starter prints nine LVT candidates and their output setup slack in ps. Work in small steps with `./replay.sh`.

1. Sort candidates by decreasing numeric slack. Start with one gate above 50 ps. For LVT → RVT replace only the final `_L` with `_R`. Check the target exists with `get_lib_cells */AO21x1_ASAP7_75t_R`. Confirm identical Boolean function and signal pins. Restrict to known data gates. Exclude clocks, fixed or protected instances, sequential cells and physical-only cells.
2. Use the manual example in [replay.tcl](replay.tcl) as a template. Record the old master. Trial the replacement, update parasitics, read both worst slacks and power, and undo failures with `replace_cell` using the old master. Start by reading the reports manually. For automation use `report_power -digits 8 > /tmp/power.rpt` and parse the Total row (internal, switching, leakage, total in watts). Check `sta::worst_slack -max` and `-min` against the printed report before assuming units. See the [OpenSTA manual](https://github.com/The-OpenROAD-Project/OpenSTA/blob/master/doc/OpenSTA.pdf) for report commands.
3. Add sizing as a separate option. Extend the filter to RVT gates. Try `INVx2_ASAP7_75t_R` → `INVx1_ASAP7_75t_R` on a data inverter such as u64 after checking connectivity. Keep Vt fixed for this trial. Downsize only to an available, equivalent master. Check placement after width changes, legalize if necessary, and re-estimate. A rejected trial that moved other cells needs a checkpoint restore or fresh replay.
4. Use this policy as a starting hypothesis. The margins are lab choices, not process rules.

```text
for each candidate in descending setup slack:
    refresh its slack and skip if below 50 ps or unconstrained
    save current master and current design leakage
    try one change and refresh timing and power
    keep only if leakage falls, worst setup >= 20 ps, worst hold >= 10 ps
        and no new slew, capacitance or placement violations appear
    otherwise undo, refresh and confirm previous metrics
    log instance, old/new masters, before/after slack, leakage and decision
```

Use `report_check_types -max_slew -max_capacitance -violators` and `check_placement -verbose`. Test rollback by deliberately setting an impossible 200 ps global setup margin. Restore 20 ps. Never add up per-gate slack budgets along a shared path.

**Done when** you can show a kept and a rejected trial, explain both, and reproduce the result from a fresh replay. If time is short, finish Vt swaps and document one manual sizing trial.

## Route and compare

Save each version of your Tcl. [The hook](post_cts.tcl) sources it after CTS and before routing for every run except baseline. Use a fresh variant name for each edit because Make can reuse old outputs. ORFS writes its standard CTS report before this hook. Print your own after-change reports in the script.

```bash
./run.sh vt1                 # after implementing Vt only
./run.sh both1               # after adding sizing
python3 compare.py vt1 both1
```

Check each run's `runs/results/asap7/gcd/<variant>/6_final.v` for surviving changes and `6_final.gds` for layout. Later repair can reverse a choice. Confirm both TNS values are zero, worst slacks nonnegative, final electrical checks clean and router violations zero. Compare final leakage and total separately using 100 × (baseline − trial) / baseline. Keep negative results. If a run fails, isolate one swap, check the log and rerun with a fresh name. If only replay works, label results post-CTS estimates.

**Limits** — This is ASAP7 predictive data at one fast corner (BC, 0.77 V, 25 °C), with tool-estimated activity and no workload trace. A slow corner could expose setup failures. Router checks do not establish foundry signoff or functional equivalence. Avoid claiming measured silicon power or production timing closure.
