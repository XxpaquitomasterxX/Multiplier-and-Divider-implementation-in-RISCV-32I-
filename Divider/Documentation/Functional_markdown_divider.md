# Project Name: Project2_DigitalSystemsDesign

## Overview

This documentation is about the implementation of a divider for the RISC-V32I architecture. The project will be written in SystemVerilog and will use a modular approach, defining modules as the base components for bigger blocks.
This document will contain the basic information about this divider module and from this starting position, a new document will be constructed and iterated explaining all the details this implementation will have.

## Features
- Divide a 32-bit unsigned dividend by a 32-bit unsigned divisor.
- Produce a 32-bit quotient and a 32-bit remainder
  (Dividend = Quotient × Divisor + Remainder, Remainder < Divisor).
- Modular, parametrised design so the width can be changed.
- `clk` and `rst` are external signals.

## Architecture

The microcontroller will have several hierachy levels.
    1) The top level: a single module containing all parts of the divider. with its generic input/outputs clk, rst, value_1, value_2, result.
    2) A second level: where 5 module instances will be implemented; Multiplicand(shift left) with a 64 bits output, Multiplier (shift right) with a 32 bit output, Control (test), A 64 bit ALU and the product with a 64 bit output that goes into the mentioned ALU.
    3) The third level are the elements correspond to each individual module just mentioned. This most likely will be adders, muxes and other basic logic design elements, all will be parametrized. 
    4) The fourth level is the individual implementation of each of the elements mentioned before.

## Algorithm (restoring division, Fig. 3.9)
Initialisation: Quotient = 0, Remainder = dividend (zero-extended to 64 bits),
Divisor register = divisor placed in its upper 32 bits.

Repeat 33 times (n + 1):
1. Remainder ← Remainder − Divisor.
2. Test the sign bit of Remainder:
   - a. Remainder ≥ 0 → shift Quotient left, inserting a 1.
   - b. Remainder < 0 → Remainder ← Remainder + Divisor (restore),
     shift Quotient left, inserting a 0.
3. Shift Divisor right 1 bit.

## Sequence of operation
1. The user provides dividend and divisor and requests a start.
2. The divider is busy for a fixed number of clock cycles.
3. The divider signals completion; quotient and remainder stay valid
   until the next operation starts.
