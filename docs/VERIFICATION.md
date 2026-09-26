# Verification

I verify the design at three levels: the array arithmetic, the control timing,
and the UART interface. The same regression runs locally and in GitHub Actions.

```sh
python sim/run_tests.py
```

Python 3 and Icarus Verilog are the only requirements. The runner stops with a
nonzero exit status if compilation fails, a simulation fails, a PASS marker
is missing, or a command exceeds its 120-second timeout. The testbenches also
use `$fatal` for mismatches and have watchdogs where they wait for traffic.

## Test breakdown

| Suite | Runs | What it checks |
| --- | ---: | --- |
| Original 4×4 and 8×8 tests | 2 | Wrapper connections, mixed signed operands, INT8 endpoints, all outputs, final completion |
| Array regression | 6 | Both sizes at seeds 1, 42, and 2026; 72 matrix products per run |
| UART unit test | 2 | All 256 byte values, false-start rejection, low-stop-bit rejection; divisors 16 and 234 |
| UART-to-array system test | 1 | 129-byte request, response header, all 64 little-endian signed INT32 results, stop bits |

The six array runs use 8 directed/recovery cases and 64 seeded random pairs
each. In total, the regression checks **435 matrix products and 17,424 scalar
results**, including the three original tests. The UART unit tests deliver
another **512 byte values** across two divider configurations. These are test
counts, not a code-coverage percentage.

## Matrix reference model

[`sim/run_tests.py`](../sim/run_tests.py) calculates
`C[i][j] = sum(A[i][k] * B[k][j])` in Python and writes the operands and
expected results to a hex file. [`tb_array_regression.sv`](../tb/tb_array_regression.sv)
loads that file, supplies the skewed input streams, and checks every output.
The RTL does not generate its own expected answers.

The directed cases cover zero, left identity, right negative identity,
all-minimum operands, minimum-times-maximum operands, and row/column ordering.
Two more cases interrupt nonzero partial work with reset or clear while
`input_valid` is high, then run a fresh multiply to check recovery.

Odd-numbered cases insert two-clock pauses at selected points, including
immediately before completion. The test checks that results hold during each
pause, that completion never arrives early, and that it asserts on precisely
the final enabled clock. Three idle clocks after each result check that the
output holds and the completion pulse drops. Every new operation begins with
clear and checks that the outputs return to zero.

## UART and system checks

[`tb_uart.sv`](../tb/tb_uart.sv) connects the transmitter to the receiver for
all byte values, then uses manually driven malformed input for the rejection
checks. The default board divider, 234, is included. This loopback test does
not model independent clock drift or analog signal quality.

[`tb_tang_primer_20k_top.sv`](../tb/tb_tang_primer_20k_top.sv) sends a complete
matrix request through the RX pin and decodes the TX pin. Its independent
triple-loop reference checks every returned value. It uses a faster simulation
divider of 16; it is not a physical-board test.

## Evidence

Each run writes simulator/compiler logs, generated vector files, and
`summary.json` into `build/verification/`. The summary includes tool versions,
UTC run time, per-suite counts, and a SHA-256 fingerprint of the RTL,
testbenches, and runner with normalized line endings.

The [results page](RESULTS.md) links a saved local run. GitHub Actions preserves
its own logs, vectors, and summary as downloadable run artifacts for 30 days.

## Remaining verification work

I have not run formal proofs or measured RTL code coverage. The current tests
target 4×4 and 8×8 with INT8/INT32 widths. Other widths and sizes, accumulator
overflow, baud mismatch, UART reset during a frame, incomplete requests,
traffic during a response, and repeated complete board transactions need
additional tests. FPGA timing closure and board behavior need separate evidence.
