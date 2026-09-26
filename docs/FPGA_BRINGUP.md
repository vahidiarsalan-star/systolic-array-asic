# FPGA bring-up

The board target is Tang Primer 20K, with `tang_primer_20k_top` as the physical
top. The repository contains the source list and constraints; it does not yet
include a completed Gowin project, implementation reports, or a board capture.

## Implementation checklist

- [x] Portable 4×4 and 8×8 compute RTL
- [x] UART board wrapper and simulation
- [x] Source list, pin constraints, and a 27 MHz clock constraint
- [ ] Confirm the pin assignments against the actual board and connections
- [ ] Create the Gowin project using [the setup notes](../gowin/README.md)
- [ ] Run synthesis and save LUT, register, DSP, and memory utilization
- [ ] Complete place-and-route and inspect all timing warnings and constraints
- [ ] Save routed timing and the tool/device configuration
- [ ] Program the board and compare UART results against a host reference
- [ ] Capture a repeatable demo and hardware results

The provided constraints assign clock to H11, reset to T10, UART RX to T13,
and UART TX to M11. Treat these as the project's starting configuration until
they are checked for the board being used. If Gowin reserves a selected pin
for configuration, resolve that setting before placement.

## Board test

Use the [binary packet format](ARCHITECTURE.md#uart-packet-format). Send A and
B as raw signed INT8 bytes, then decode the response as 64 little-endian signed
INT32 words. Start with identity and signed endpoint matrices before trying
random inputs. Wait for the entire response before sending the next request.

For each hardware result, record the source revision, Gowin version, exact
device, clock configuration, utilization, routed timing, input matrices,
expected result, received result, and serial settings. That gives me enough
information to reproduce the result and investigate a mismatch.
