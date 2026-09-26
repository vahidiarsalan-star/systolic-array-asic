# Architecture

I kept the matrix-multiply core separate from the board interface so I can
work on the datapath without tying it to a UART or a specific FPGA.

## Compute core

[`systolic_array.v`](../rtl/systolic_array.v) implements an N×N array of cells.
Each cell has an A register, a B register, and a signed accumulator. A values
advance right and B values advance down on clocks where `input_valid` is high.
The multiply-accumulate uses the values already in the cell's registers.
Each accumulator stays in its cell until the next reset or clear.

The default widths are `DATA_W=8` and `ACC_W=32`. The 4×4 and 8×8 wrappers fix
N and expose the two width parameters. The regression targets these two sizes
at their default widths; other parameter combinations are not covered.

## Interface

| Signal | Meaning |
| --- | --- |
| `clk` | Rising-edge clock |
| `rst_n` | Active-low, synchronous reset |
| `clear` | Synchronous clear before a new multiply; same priority as reset |
| `input_valid` | Global advance enable for operand registers, accumulators, and cycle count |
| `a_in` | N packed signed input lanes, one per row |
| `b_in` | N packed signed input lanes, one per column |
| `c_out` | N² packed signed accumulator values in row-major order |
| `result_valid` | One-clock pulse on the final enabled cycle |

Lane 0 occupies the least-significant `DATA_W` bits. Result `(i,j)` occupies
`c_out[(i*N+j)*ACC_W +: ACC_W]`. Outputs contain partial sums during computation;
the consumer waits for `result_valid` before treating them as a complete matrix.

There is no input queue or ready/valid handshake. When `input_valid=0`, the
datapath and cycle counter hold. `result_valid` still deasserts on the following
clock, so it is a pulse rather than a sticky completion bit.

## Input schedule

After one clear clock, let `t` count enabled clocks starting from zero:

```text
a_in[row i]    = A[i][t-i]  if 0 <= t-i < N, otherwise 0
b_in[column j] = B[t-j][j]  if 0 <= t-j < N, otherwise 0
```

For the 4×4 A input, the beginning of the schedule is:

| t | Row 0 | Row 1 | Row 2 | Row 3 |
| ---: | --- | --- | --- | --- |
| 0 | A[0][0] | 0 | 0 | 0 |
| 1 | A[0][1] | A[1][0] | 0 | 0 |
| 2 | A[0][2] | A[1][1] | A[2][0] | 0 |
| 3 | A[0][3] | A[1][2] | A[2][1] | A[3][0] |
| 4 | 0 | A[1][3] | A[2][2] | A[3][1] |

B uses the same skew, with one column per input lane. During a pause, `t` does
not advance. After the last nonzero inputs, keep enabling zero inputs to drain
the operand registers and finish accumulation.

The final product reaches the bottom-right cell's registers at `t=3*N-3` and
is accumulated at `t=3*N-2`. That makes **3N−1 enabled clocks**: 11 for 4×4 and
23 for 8×8. Clear again before starting another matrix; the core does not
automatically clear or stop accumulating after completion.

## Arithmetic

Every input lane is interpreted as two's-complement signed data. For eight
INT8 products, the largest positive sum is `8 × (-128) × (-128) = 131072`,
which fits comfortably in INT32. Arithmetic wraps at `ACC_W` if a different
configuration overflows; the core does not saturate or report overflow.

## Board controller

[`tang_primer_20k_top.v`](../rtl/tang_primer_20k_top.v) receives the command,
loads two 64-byte operand buffers, clears the array, generates 23 enabled
cycles, waits for completion, and serializes the 64 results. The result stays
in the core while it is being transmitted.

```mermaid
flowchart LR
    WAIT[Wait for 0xA5] --> A[Load A]
    A --> B[Load B]
    B --> CLEAR[Clear array]
    CLEAR --> FEED[Feed 23 cycles]
    FEED --> DONE[Wait for result]
    DONE --> HEADER[Send 0x5A]
    HEADER --> DATA[Send 256 result bytes]
    DATA --> IDLE[Wait for TX idle]
    IDLE --> WAIT
```

## UART packet format

Default board settings are 27 MHz and 115200 baud, 8 data bits, no parity, one
stop bit. The integer divider is 234 clocks per bit.

| Packet | Byte layout | Total |
| --- | --- | ---: |
| Request | `0xA5`, 64 signed INT8 A values, 64 signed INT8 B values | 129 bytes |
| Response | `0x5A`, 64 signed INT32 C values, least-significant byte first | 257 bytes |

All matrices are row-major. Wait for the full response before sending another
request. The protocol has no checksum, length field, or packet timeout. A
truncated request needs a reset before a clean restart. Bytes other than
`0xA5` are ignored while waiting for a command; input traffic is not queued
while the controller computes or sends a response.
