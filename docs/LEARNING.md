# What I learned

My RV32IM project focuses on instruction execution and bus integration. This
project gave me a different problem to work through: moving data through many
small compute cells so they can all contribute to one matrix result.

## Getting the dataflow right

A systolic array needs more than a grid of multipliers. Each cell must see
`A[i][k]` and `B[k][j]` together. I used delayed row and column inputs so the
operands line up as they move through the array. Writing out the input schedule
made the relationship between the matrix indices and clock cycles much clearer.

## Counting pipeline cycles

The cells register their inputs and accumulate the previous register values.
That extra clock matters when deciding when a result is ready. For this design,
the full operation takes 11 enabled cycles for 4×4 and 23 for 8×8 after clear.
I check completion timing as well as the numerical result, including pauses
just before the final cycle.

## Signed arithmetic needs explicit checks

I used signed 8-bit operands and 32-bit accumulators. Packed buses make it easy
to lose track of signed interpretation, so the tests include negative values,
`-128`, `127`, and sums that do not fit in 16 bits. The Python reference model
calculates each dot product separately from the RTL.

## Control is part of correctness

A correct result from one uninterrupted multiply is a useful starting point.
I also need the array to hold during pauses, discard partial work on reset or
clear, and start the next operation without carrying over an old sum. The
regression checks those cases for both array sizes.

## Checking the complete interface

The UART wrapper adds operand storage, a controller, and byte packing around
the array. I check one complete transaction through the simulated RX and TX
pins, including all 64 returned results. Separate UART tests cover every byte
value and rejection of a false start and a low stop bit.

## Making results repeatable

I can rebuild and run the tests with one command. Fixed random seeds make a
failure repeatable, and saved logs record what actually ran. This is the same
approach I want across my hardware projects: explain the design, show the
checks, and make the results easy to reproduce.

## What I want to learn next

The next step is taking this through FPGA implementation and comparing the
synthesis mapping with the RTL structure. I want to see how the multipliers
map to DSP resources, where the timing paths are, and how much of the total
operation time is spent transferring matrices over UART. After that, I can
make a better decision about buffering or a faster host interface.
