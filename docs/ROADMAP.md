# Next steps

## Finish the FPGA run

My first priority is synthesis, place-and-route, and a repeatable UART demo on
the Tang Primer 20K. I want measured resource use and routed timing before
making performance claims.

## Extend the verification

I want to add repeated board transactions, reset during serial traffic,
truncated packets, and baud mismatch tests. I would also add assertions and
coverage tracking to see which control paths still need attention.

## Measure the bottleneck

The core completes an 8×8 multiply in 23 enabled clocks, but the wrapper moves
129 request bytes and 257 response bytes over UART. I want to measure loading,
computation, and readback separately before changing the design.

## Build on the datapath

Once I have those measurements, I can evaluate double buffering, tiled matrix
multiplication, or a memory-mapped interface. The current core provides a
starting point for that work; those features are not implemented yet.

## Explore an ASIC flow

The compute core avoids vendor primitives. Taking it further would require
choosing a cell library and flow, adding implementation constraints, and
working through synthesis, timing, physical design, and signoff. That remains
future work.
