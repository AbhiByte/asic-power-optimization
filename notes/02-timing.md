# ASIC-02 — Read an inverter timing table

**Question** — At the same input slew and output load, which of the [three inverters](01-inverters.md) responds fastest?

## Reading the axes

In the ASAP7 fast-corner Liberty files, the `delay_template_7x7_x1` template defines two axes.

- **Rows** (`index_1`) give input transition time in ps. Slew measures one signal moving between 10% and 90% of the supply voltage.
- **Columns** (`index_2`) give total output load in fF. This includes downstream input pins and the connecting wire.

Each entry is a propagation delay from the input crossing 50% of the supply to the output crossing 50%. For an inverter, a falling input produces a rising output (`cell_rise`). A rising input produces a falling output (`cell_fall`). The two delays can differ because the PMOS charges the load and the NMOS discharges it.

## Compare at 20 ps input slew and 5.76 fF output load

Direct lookups from `runs/lib/LVT.lib` and `runs/lib/RVT.lib` using one-based row and column numbers. See [ASIC-01 setup](../PROJECT.md) to extract the files.

| Inverter | Row | Column | Rise delay (ps) | Fall delay (ps) |
|---|---:|---:|---:|---:|
| INVx1 LVT | 3 | 4 | 20.3983 | 18.1586 |
| INVx2 LVT | 3 | 3 | 13.3615 | 11.5476 |
| INVx1 RVT | 3 | 4 | 23.6779 | 21.2492 |

**Why column 3 for X2?** Its load axis starts at 1.44 fF. Column 4 would measure 11.52 fF, twice the intended load. All three tables contain the target point, so no interpolation was needed.

## What this means for optimization

X2 LVT is fastest on both edges here, but its larger input capacitance makes the preceding gate work harder. Switching X1 LVT to X1 RVT adds 3.2796 ps on the rising edge and 3.0906 ps on the falling edge at this operating point.

The 86.1% leakage reduction in ASIC-01 applies to one cell with A = 0. Actual path delay and design power depend on the surrounding circuit. The [GCD netlist](03-gcd.md) shows why.
