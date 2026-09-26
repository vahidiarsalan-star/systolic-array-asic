# Test results

Latest local run: **2026-09-26**. These results come from RTL simulation.

```text
11 suites passed; 435 matrix products; 17424 scalar results
Python 3.14.6
Icarus Verilog version 13.0 (stable) (v13_0)
```

I saved the [machine-readable summary](evidence/2026-09-26/summary.json) and
[simulator output](evidence/2026-09-26/simulation-output.txt). The summary records
the exact source fingerprint and per-suite counts. Reproduce the run with
`python sim/run_tests.py` from the repository root.

## Matrix results

| Test group | Matrix products | Scalar results checked | Result |
| --- | ---: | ---: | --- |
| Original 4×4 wrapper test | 1 | 16 | PASS |
| Original 8×8 wrapper test | 1 | 64 | PASS |
| 4×4 directed and seeded runs | 216 | 3,456 | PASS |
| 8×8 directed and seeded runs | 216 | 13,824 | PASS |
| UART-to-8×8 system test | 1 | 64 | PASS |
| **Total** | **435** | **17,424** | **PASS** |

The seeded runs use seeds 1, 42, and 2026. Each runs 8 directed/recovery cases
and 64 random matrix pairs. The total includes repeated directed patterns
across seeds; it is not a count of unique stimuli or a coverage percentage.

Both sizes pass exact completion timing, pauses, output retention, clear
between operations, and recovery after reset or clear interrupts partial work.
The [verification page](VERIFICATION.md) describes the checks in detail.

## UART results

| Divider | Byte values checked | False start | Low stop bit |
| ---: | ---: | --- | --- |
| 16 clocks/bit | 256 | Rejected | Rejected |
| 234 clocks/bit | 256 | Rejected | Rejected |

The end-to-end system test also checks the response header, all 64 matrix
results in little-endian order, and stop bits through simulated serial pins.

## Implementation status

| Stage | Evidence in this repository |
| --- | --- |
| RTL functional simulation | Passing local regression and saved logs |
| Automated regression | GitHub Actions workflow runs the same command |
| FPGA constraints and top | Included |
| Synthesis utilization | Not yet recorded |
| Place-and-route / timing closure | Not yet recorded |
| Physical-board demo | Not yet recorded |
| ASIC physical design / tapeout | Future work |

The core's 11-cycle and 23-cycle counts are enabled-clock latencies after
clear. I have not measured FPGA frequency, power, area, or sustained throughput.
