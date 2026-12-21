# ASIC power optimization lab

**Goal** — Build a Tcl pass that reduces estimated leakage in a 16-bit GCD circuit while meeting a 500 ps clock constraint. Test the result after routing. A measured tradeoff or failed experiment is a valid result.

The repository provides the baseline flow, a candidate scanner and a manual example. You own the selection policy, timing checks, rollback and evaluation. Work through the tickets in order. Keep your observations in `notes/`. The README contains worked measurements, so save it for comparison.

## Day 1 · Understand the inputs

### ASIC-01 · Compare three inverters (30–45 min)

**Context** — The optimizer will choose between standard cells that perform the same logic function. A Liberty file records the electrical properties of each cell under specified operating conditions.

**Task** — Open `runs/lib/LVT.lib` and `runs/lib/RVT.lib`. Find these three cell definitions.

- `INVx1_ASAP7_75t_L`
- `INVx2_ASAP7_75t_L`
- `INVx1_ASAP7_75t_R`

**Acceptance criteria** — Create `notes/01-inverters.md` with one row per cell. Record the output function, input pin capacitance and VDD leakage for input A = 0. Include units from the library header and the condition you selected. Identify which pair isolates drive strength and which isolates threshold voltage. Predict what each change might do to delay at the same load. Label predictions separately from measurements.

<details>
<summary>Fresh checkout only · Get the two input files</summary>

From the repository root with Docker running, use the same image as run.sh.

```bash
mkdir -p runs/lib
docker run --rm --platform linux/amd64 -v "$PWD/runs/lib:/out" \
  openroad/orfs@sha256:28d98a8139c5091ea04ea367f86bf49bc197ec943e0a3c72cc8c7f141e8df9a9 \
  bash -ec 'cd flow/platforms/asap7/lib/NLDM
    for vt in LVT RVT; do
      gzip -dc asap7sc7p5t_INVBUF_${vt}_FF_nldm_220122.lib.gz > /out/$vt.lib
    done'
```
</details>

### ASIC-02 · Test your delay predictions (30 min)

**Task** — Inspect the Liberty timing arc from A to Y. Identify the two axes of the rising-output delay table. Compare the three cells at the same input transition time and output capacitance. Different tables may have different grids.

**Done when** you can cite the operating point, units and delay for each cell and explain any disagreement with your prediction. Document any interpolation. Optional physics exercise — simulate a CMOS inverter in ngspice at two sizes with the same supply, input waveform and load. Keep generic transistor results separate from ASAP7 measurements.

### ASIC-03 · Trace the GCD and its mapped gates (45 min)

**Task** — On a fresh checkout, run `./run.sh baseline` once with Docker running. Read `runs/gcd.v` and `runs/baseline.sdc`. Trace inputs 48 and 18 from request to response. Inspect `runs/results/asap7/gcd/baseline/1_synth.v` to see what synthesis produced.

**Done when** you have a cycle table with register values and handshake signals, can point to a register and combinational gate in the netlist, and can explain the clock and I/O constraints. Check the trace with a testbench if time permits.

### ASIC-04 · Follow the chip through physical design (60 min)

**Task** — Use `runs/baseline.log` and `runs/results/asap7/gcd/baseline/`. Follow floorplanning, power grid creation, placement, clock tree synthesis (CTS), global routing, detailed routing, parasitic extraction and GDS generation. Use the [ORFS tutorial](https://openroad-flow-scripts.readthedocs.io/en/latest/tutorials/FlowTutorial.html) as a reference.

**Done when** you have a table listing what changes at each stage, one corresponding file or log entry, and why that stage matters. Locate the checkpoint used by [replay.tcl](replay.tcl) and the final GDS file.

## Day 2 · Build the optimizer

### ASIC-05 · Audit a setup path and a hold path (60 min)

**Task** — In `runs/reports/asap7/gcd/baseline/6_finish.rpt`, select one max-delay and one min-delay path. Mark the startpoint, endpoint, clock contributions, data arrival and required times. Recalculate both slacks. Review [sequential timing](https://computationstructures.org/notes/sequential_logic/notes.html) as needed.

**Done when** your arithmetic agrees with both reports within rounding and you can explain how one gate can affect multiple endpoints. Record the baseline with `python3 compare.py`.

### ASIC-06 · Choose safe candidates (45 min)

**Task** — Run `./replay.sh` and trace each line of [optimize.tcl](optimize.tcl). Build a ranked list of eligible data gates. Check that potential replacements exist and preserve logic and pin mapping. Exclude clock, sequential, protected, unconstrained and physical-only cells.

**Done when** you can justify the order, show one eligible and one excluded instance, and explain why local slack alone cannot guarantee safety.

### ASIC-07 · Trial one Vt change and undo it (60 min)

**Task** — Predict the effect of one replacement. Use `./replay.sh example` before modifying the scanner to inspect the supplied manual experiment. Then implement one reversible trial of your own. Measure design leakage, total power, setup and hold before, after and following rollback.

**Done when** you can restore the original master and reproduce the starting metrics within report precision. Explain any differences between local and design-wide timing. Use the same checkpoint and parasitic model throughout.

### ASIC-08 · Automate Vt selection (90 min)

**Task** — Define your objective and timing margins before running. Implement the decision loop in Tcl. Recheck timing as the design changes and log the reason for every decision. Check slew, capacitance and placement legality. Consult the [OpenSTA manual](https://github.com/The-OpenROAD-Project/OpenSTA/blob/master/doc/OpenSTA.pdf).

**Done when** a fresh replay reproduces the decisions, a deliberately strict margin exercises rollback, and the log identifies each old and proposed master with before/after metrics. Save the Vt-only implementation and run `./run.sh vt1` before adding sizing.

### ASIC-09 · Add drive-strength changes (60–90 min)

**Task** — Find an equivalent smaller data gate at fixed Vt. Account for cell width, placement legality, upstream loading and output transition limits. Extend the policy so you can run Vt-only, sizing-only and combined experiments independently.

**Done when** you can explain one sizing decision and verify that a rejected trial restores any moved neighbors as well as the gate. If restoration is uncertain, restart from a known checkpoint. Save your policy settings for each run.

## Day 3 · Validate the result

### ASIC-10 · Route each variant (60 min)

**Task** — Inspect [post_cts.tcl](post_cts.tcl) and [run.sh](run.sh). Confirm the edited design is saved after the hook. Select your sizing-only policy and run `./run.sh size1`. Select your combined policy and run `./run.sh both1`. Names label outputs only. They do not select a policy automatically. Use a fresh name after each edit to avoid cached results.

**Done when** each finished run has a final netlist, GDS and timing report. Check which edits survived routing and timing repair. Verify logic equivalence with an appropriate equivalence check or document the scope of functional testing and any remaining gaps.

### ASIC-11 · Compare and explain (60 min)

**Task** — Run `python3 compare.py vt1 size1 both1`. Compare final results against the baseline at identical clock, corner and activity assumptions. Separate leakage changes from total power changes. Inspect final electrical violations and detailed-router errors.

**Done when** your results table includes setup and hold slack, both total negative slack values, leakage, total power and router violations. Flag timing or electrical failures. Explain one accepted trial, one rejection and any difference between replay and routed estimates. State that this is a single fast-corner, vectorless estimate on a predictive PDK. Router checks alone cannot establish manufacturing signoff.

### ASIC-12 · Optional second benchmark

Build a registered 32-bit ALU with a self-checking testbench. Add an ORFS design configuration and constraints. Repeat the baseline and combined experiment without hard-coded GCD instance names. Compare each design against its own baseline. Start only after the GCD results are reproducible.
