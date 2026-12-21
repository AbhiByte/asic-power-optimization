# ASIC-01 — Compare three ASAP7 inverters

## Liberty measurements

I compared three inverters in `runs/lib/LVT.lib` and `runs/lib/RVT.lib` at the same fast process corner. All three implement the same logic. With input A = 0, output Y = 1.

| Cell | Boolean function | Input capacitance at A (fF) | VDD leakage at A = 0 (pW) |
|---|---|---:|---:|
| `INVx1_ASAP7_75t_L` | Y = !A | 0.712949 | 328.256 |
| `INVx2_ASAP7_75t_L` | Y = !A | 1.38022 | 656.513 |
| `INVx1_ASAP7_75t_R` | Y = !A | 0.683716 | 45.7882 |

I read `function` from output pin Y and `capacitance` from input pin A. For leakage, I selected the block with `when : "(!A * Y)"` and `related_pg_pin : VDD`. The library headers specify femtofarads (fF) and picowatts (pW).

## What changed?

- **Drive strength, X1 → X2 at low Vt.** Input capacitance increased by 93.6% and leakage roughly doubled. The larger inverter places a heavier load on the preceding gate.
- **Threshold voltage, LVT → RVT at X1.** Input capacitance fell by 4.1% and leakage fell by 86.1%. The cell suffix identifies the threshold category. Input capacitance alone cannot tell me the threshold voltage.

## Speed predictions for ASIC-02

At the same input transition time and a sufficiently large output load, I expect X2 LVT to be fastest because it can deliver more output current. Between the X1 cells, I expect LVT to be faster than RVT because its lower threshold generally allows more drive current at the same supply voltage.

These are predictions. I’ll check rising and falling propagation delays separately using the Liberty timing tables.
