# ASIC-03 — From GCD RTL to a gate-level netlist

Run `./run.sh baseline` to generate the files referenced below.

## Follow one request

In `runs/gcd.v`, the 32-bit request carries two unsigned 16-bit operands. A gets `req_msg[31:16]` and B gets `req_msg[15:0]`. A transfer occurs on a rising clock edge when its sender asserts valid and its receiver asserts ready.

- **IDLE** accepts a request when `req_val && req_rdy`.
- **CALC** compares the registers. If A < B, swap them. Otherwise subtract B from A and leave B unchanged. When B reaches zero, the controller transitions to DONE on the next edge.
- **DONE** holds both registers and asserts `resp_val` until `resp_rdy` accepts the result. The RTL drives `resp_msg` from the subtractor. With B = 0, A − B equals A.

The controller selects register inputs and enables writes. The datapath stores the operands, compares them and subtracts. A's mux chooses the request operand, B or A − B. B's mux chooses the request operand or A. Disabling B's write keeps its old value.

## Manual trace of GCD(24, 9)

Each row shows the state and register values **after** the rising edge. Edge 0 accepts the request from IDLE. Assume the receiver is ready throughout.

| Edge | Action at edge | State after edge | A | B | req_rdy | resp_val |
|---:|---|---|---:|---:|---:|---:|
| 0 | Load | CALC | 24 | 9 | 0 | 0 |
| 1 | Subtract | CALC | 15 | 9 | 0 | 0 |
| 2 | Subtract | CALC | 6 | 9 | 0 | 0 |
| 3 | Swap | CALC | 9 | 6 | 0 | 0 |
| 4 | Subtract | CALC | 3 | 6 | 0 | 0 |
| 5 | Swap | CALC | 6 | 3 | 0 | 0 |
| 6 | Subtract | CALC | 3 | 3 | 0 | 0 |
| 7 | Subtract | CALC | 0 | 3 | 0 | 0 |
| 8 | Swap | CALC | 3 | 0 | 0 | 0 |
| 9 | Detect B = 0 | DONE | 3 | 0 | 0 | 1 |

The response transfers at edge 10. If the receiver stalls, DONE holds the result until the handshake. The baseline clock in `runs/baseline.sdc` has a 500 ps period (2 GHz). One calculation takes multiple cycles.

## Find a gate after synthesis

Synthesis elaborates the RTL, simplifies the logic and maps it to ASAP7 cells. The resulting netlist specifies connections. Placement assigns physical locations later.

Search for `net30` in `runs/results/asap7/gcd/baseline/1_synth.v`.

```verilog
INVx1_ASAP7_75t_L u22 (.A(net30), .Y(n18));
```

The library cell defines the inverter type. The instance name `u22` identifies this particular copy. Input pin A connects to net30 and output pin Y drives n18.

```text
B[3] → gain30 (buffer) → net30 ┬→ u22.A
                               ├→ u138.D
                               ├→ u177.A1
                               └→ u178.B1
```

The buffer loads B[3]. The four receiving pins and wire load the buffer. The [0.712949 fF input capacitance](01-inverters.md) of u22 is only one contribution to that load.

**Next experiment** — Before trying an RVT replacement for u22, confirm its identity in the post-CTS checkpoint. Record power and both setup and hold slack before and after the change. Recheck the whole design because the other three branches share the driver.
