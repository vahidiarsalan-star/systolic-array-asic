# Import into Gowin IDE

1. Create a new **Verilog** project and select
   `GW2A-LV18PG256C8/I7` (`GW2A-18C`).
2. Add the sources in `systolic_array_filelist.f`.
3. Set `tang_primer_20k_top` as the top module.
4. Add `tang_primer_20k.cst` as the physical constraints file.
5. Add `tang_primer_20k.sdc` as the timing constraints file.
6. Run synthesis, place-and-route, and inspect the resource and timing
   reports before programming the board.

The raw 8×8 ASIC core remains internal. The physical top exposes only the
27 MHz clock, active-low reset, UART receive, and UART transmit pins. It
accepts two signed INT8 matrices over 115200-baud UART, generates the skewed
array streams, and returns all signed INT32 results. See the repository
README for the binary packet format.
