<p align="center">
  <img src="docs/assets/systolic-array.svg" alt="4×4 and 8×8 systolic array: signed INT8 matrix multiplication with INT32 accumulation" width="100%">
</p>

# 4×4 / 8×8 Systolic Array Matrix-Multiply Accelerator

[![Verification](https://github.com/vahidiarsalan-star/systolic-array-asic/actions/workflows/verify.yml/badge.svg)](https://github.com/vahidiarsalan-star/systolic-array-asic/actions/workflows/verify.yml)
[![Verilog](https://img.shields.io/badge/RTL-Verilog-2563eb)](rtl/)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

I built this project to understand how matrix multiplication maps onto a
parallel hardware datapath. It computes `C = A × B` using a configurable
systolic array, with signed INT8 inputs, INT32 accumulators, and ready-made
4×4 and 8×8 versions. A UART wrapper connects the 8×8 core to a Tang Primer
20K FPGA interface.

My current result is verified in RTL simulation: **11 passing test suites,
435 matrix products, and 17,424 individual output values checked**. The tests
cover signed arithmetic, input stalls, completion timing, reset/clear recovery,
and the complete UART-to-array path. FPGA implementation and physical-board
measurements are still the next stage.

**[Architecture](docs/ARCHITECTURE.md) · [Verification](docs/VERIFICATION.md) ·
[Results](docs/RESULTS.md) · [What I learned](docs/LEARNING.md) ·
[FPGA bring-up](docs/FPGA_BRINGUP.md)**

## What this project demonstrates

| Area | What I built | Evidence |
| --- | --- | --- |
| Parallel RTL design | Parameterized array with 16 or 64 multiply-accumulate cells | [Compute core](rtl/systolic_array.v), tests for both sizes |
| Dataflow and timing | Skewed row/column streams, registered forwarding, cycle-counted completion | [Architecture and schedule](docs/ARCHITECTURE.md) |
| Signed arithmetic | INT8 operands accumulated into signed 32-bit results | Endpoint, identity, negative, and seeded matrix tests |
| Verification | Python reference model, self-checking SystemVerilog, repeatable regression | [Test plan](docs/VERIFICATION.md) and [saved results](docs/RESULTS.md) |
| System integration | UART receiver/transmitter, operand buffers, controller, result serialization | [End-to-end test](tb/tb_tang_primer_20k_top.sv) |
| FPGA preparation | Tang Primer 20K top, pin constraints, and 27 MHz clock constraint | [Gowin setup](gowin/README.md) and [bring-up checklist](docs/FPGA_BRINGUP.md) |

## How it works

```mermaid
flowchart LR
    HOST[Host: matrices A and B] --> RX[UART RX]
    RX --> BUF[Two 64-byte operand buffers]
    BUF --> FEED[Controller and skewed input streams]
    subgraph CORE[Portable compute core]
        ARRAY[8 x 8 systolic array<br/>64 signed multiply-accumulate cells]
    end
    FEED --> ARRAY
    ARRAY --> PACK[Row-major INT32 results<br/>Little-endian serialization]
    PACK --> TX[UART TX]
    TX --> RESULT[Host: matrix C]
```

A values move across rows and B values move down columns. Each cell keeps
its own partial sum. I delay each input lane so the matching A and B values
meet in the right cell on the right cycle.

| Configuration | MAC cells | Input / accumulator width | Enabled cycles per multiply |
| --- | ---: | --- | ---: |
| 4×4 | 16 | Signed 8-bit / signed 32-bit | 11 |
| 8×8 | 64 | Signed 8-bit / signed 32-bit | 23 |

These counts describe the core after clearing it. Paused input cycles and UART
transfers add time. They are not measured FPGA throughput numbers.

## Run the verification

Requirements: **Python 3** and **Icarus Verilog** (`iverilog` and `vvp` on PATH).
No Python packages are needed. From the repository root:

```sh
python sim/run_tests.py
```

```text
11 suites passed; 435 matrix products; 17424 scalar results
```

The runner rebuilds every test, generates matrices and expected results in
Python, and saves logs plus a source fingerprint in `build/verification/`.
GitHub Actions runs the same command on pushes and pull requests.
See [verification](docs/VERIFICATION.md) for the test breakdown and remaining gaps.

## What I learned

This project helped me understand the timing behind a systolic array. The
multiply itself is straightforward; getting the operands to arrive together,
handling signed values correctly, and knowing when the last result is ready
are where the design needs care.

I also worked on checking the design at different levels: the matrix result,
the control signals, and the bytes sent through the UART interface. The
[learning notes](docs/LEARNING.md) explain those decisions and what I would
improve next.

## Repository layout

| Folder | Contents |
| --- | --- |
| [`rtl/`](rtl/) | Portable array, 4×4/8×8 wrappers, UART, and board controller |
| [`tb/`](tb/) | Directed, seeded, control, UART, and system testbenches |
| [`sim/`](sim/) | Python reference model and regression runner |
| [`gowin/`](gowin/) | Source list, pin constraints, clock constraint, and setup notes |
| [`docs/`](docs/) | Architecture, test evidence, learning notes, and hardware next steps |

## Current status

The compute core and UART integration pass the documented simulation tests.
I have included the FPGA wrapper and constraints, but this repository does not
yet contain synthesis utilization, routed timing, or a physical-board demo.
The name `systolic-array-asic` refers to the portable compute design; this is
not a taped-out ASIC or a completed physical-design flow.

My next steps are to finish FPGA implementation, capture board results, and
measure data-transfer time separately from compute time. The full list is in
the [roadmap](docs/ROADMAP.md).

MIT licensed.
