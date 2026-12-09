`timescale 1ns / 1ps
// =============================================================================
// tb_mult_top.sv - Level-1 self-checking testbench of the sequential multiplier
// -----------------------------------------------------------------------------
// Written from the project statement (Proyecto Corto 2) and Patterson & Hennessy,
// COD RISC-V 2nd ed., Chapter 3, Figs. 3.3, 3.4 and 3.6 -- NOT from the RTL.
// Expected values come from:
//   * product      : reference model  {32'b0,a} * {32'b0,b}  (unsigned)
//   * each step    : Fig. 3.4   1. test Multiplier0
//                                1a. Product = Product + Multiplicand (if 1)
//                                2. Multiplicand <<= 1
//                                3. Multiplier  >>= 1
//   * repetitions  : exactly 32 per operation (Fig. 3.4 "32nd repetition?")
//   * start values : Fig. 3.3 caption: multiplicand in the right half of the
//                    64-bit register, product initialised to 0
//   * T01 trace    : Fig. 3.6 (2 x 3 = 6), first 4 iterations
//
// Top-level interface of the RTL (module `main`):
//   clk, reset (async, active high), start, multiplicand_in[31:0],
//   multiplier_in[31:0] -> product_out[63:0], ready (1 while the result is valid)
// Interface protocol assumed by this testbench (the statement does not fix it):
//   * start is a 1-cycle pulse;
//   * multiplicand_in / multiplier_in stay stable until ready rises.
//   P1 and P2 at the end only REPORT what happens outside that protocol.
//
// Internal signals read (the Fig. 3.3 registers and the control step):
//   uut.multiplicand_q, uut.multiplier_q, uut.product_q, uut.load_regs,
//   uut.shift_en (= one Fig. 3.4 iteration in this cycle)
// With +define+DUMP_VCD (run_verilator.sh --vcd) a VCD is written and T03
// (random) is skipped, so the file stays small; every other test still runs.
// =============================================================================
module tb_mult_top;
    logic        clk = 0, reset, start;
    logic [31:0] multiplicand_in, multiplier_in;
    logic [63:0] product_out;
    logic        ready;

    main uut (
        .clk(clk), .reset(reset), .start(start),
        .multiplicand_in(multiplicand_in), .multiplier_in(multiplier_in),
        .product_out(product_out), .ready(ready)
    );

    always #5 clk = ~clk;   // 10 ns period, rising edges at 5, 15, 25 ...

`ifdef DUMP_VCD
    initial begin
        $dumpfile("tb_mult_top.vcd");
        $dumpvars(0, tb_mult_top);
    end
`endif

    int errs = 0, ops = 0, notes = 0, nsteps = 0, nloads = 0;
    int iters;               // Fig. 3.4 iterations seen in the current operation
    int latency = -1;        // start edge -> ready (cycles), must be data-independent

    // -------------------------------------------------------------------------
    // Step scoreboard (Fig. 3.4): every cycle with shift_en = 1 is one repetition.
    // The expected next register values are computed from the CURRENT register
    // values before the edge, then compared after the edge.
    // -------------------------------------------------------------------------
    logic [63:0] e_mcand, e_prod;
    logic [31:0] e_mplier;
    logic        chk_step = 0, chk_load = 0;
    logic [31:0] ld_a, ld_b;

    always @(posedge clk) begin
        chk_step <= 0; chk_load <= 0;
        if (!reset && uut.shift_en) begin
            e_prod   <= uut.multiplier_q[0] ? uut.product_q + uut.multiplicand_q
                                            : uut.product_q;          // 1 / 1a
            e_mcand  <= uut.multiplicand_q << 1;                     // 2
            e_mplier <= uut.multiplier_q >> 1;                       // 3
            chk_step <= 1;
            iters    <= iters + 1;
        end
        if (!reset && uut.load_regs) begin
            ld_a <= multiplicand_in; ld_b <= multiplier_in; chk_load <= 1;
        end
    end

    always @(negedge clk) begin
        if (chk_step) nsteps++;
        if (chk_load) nloads++;
        if (chk_step && (uut.product_q !== e_prod || uut.multiplicand_q !== e_mcand ||
                         uut.multiplier_q !== e_mplier)) begin
            errs++;
            $display("FAIL step t=%0t prod=%h/%h mcand=%h/%h mplier=%h/%h (got/expected)",
                     $time, uut.product_q, e_prod, uut.multiplicand_q, e_mcand,
                     uut.multiplier_q, e_mplier);
        end
        if (chk_load && (uut.multiplicand_q !== {32'd0, ld_a} ||
                         uut.multiplier_q !== ld_b || uut.product_q !== 64'd0)) begin
            errs++;
            $display("FAIL init t=%0t mcand=%h mplier=%h prod=%h", $time,
                     uut.multiplicand_q, uut.multiplier_q, uut.product_q);
        end
    end

    // -------------------------------------------------------------------------
    // One multiplication following the protocol above
    // -------------------------------------------------------------------------
    task automatic mult(input logic [31:0] a, input logic [31:0] b, input string tag = "");
        logic [63:0] exp;
        int cyc;
        exp = {32'd0, a} * {32'd0, b};
        @(negedge clk);
        multiplicand_in = a; multiplier_in = b; start = 1;
        @(negedge clk);
        start = 0; iters = 0; cyc = 1;
        // a previous result may still be shown: wait for ready to drop first
        while (ready)  begin @(negedge clk); cyc++; end
        begin : wait_ready
            while (!ready) begin
                @(negedge clk); cyc++;
                if (cyc > 200) begin
                    errs++; $display("FAIL %s: timeout", tag);
                    disable wait_ready;          // leave the wait loop
                end
            end
        end
        ops++;
        if (product_out !== exp) begin
            errs++;
            $display("FAIL %s: %h x %h = %h, got %h", tag, a, b, exp, product_out);
        end
        if (iters != 32) begin
            errs++; $display("FAIL %s: %0d repetitions, expected 32", tag, iters);
        end
        if (uut.multiplier_q !== 32'd0 || uut.multiplicand_q !== {a, 32'd0}) begin
            errs++;
            $display("FAIL %s: final regs mplier=%h mcand=%h", tag, uut.multiplier_q,
                     uut.multiplicand_q);
        end
        if (latency < 0) latency = cyc;
        else if (cyc != latency) begin
            errs++; $display("FAIL %s: latency %0d != %0d (must not depend on data)",
                             tag, cyc, latency);
        end
        // operands may change once ready is up
        multiplicand_in = $urandom; multiplier_in = $urandom;
    endtask

    // Fig. 3.6 trace: register values at the start of each iteration (4-bit
    // example of the book, zero-extended to the real widths)
    task automatic t01_fig36();
        logic [31:0] mp [0:4];
        logic [63:0] mc [0:4], pr [0:4];
        //         Multiplier          Multiplicand            Product     (Fig. 3.6)
        mp[0] = 32'b0011; mc[0] = 64'b0000_0010; pr[0] = 64'b0000_0000;   // initial values
        mp[1] = 32'b0001; mc[1] = 64'b0000_0100; pr[1] = 64'b0000_0010;   // after iteration 1
        mp[2] = 32'b0000; mc[2] = 64'b0000_1000; pr[2] = 64'b0000_0110;   // after iteration 2
        mp[3] = 32'b0000; mc[3] = 64'b0001_0000; pr[3] = 64'b0000_0110;   // after iteration 3
        mp[4] = 32'b0000; mc[4] = 64'b0010_0000; pr[4] = 64'b0000_0110;   // after iteration 4
        @(negedge clk);
        multiplicand_in = 32'd2; multiplier_in = 32'd3; start = 1;
        @(negedge clk); start = 0;
        while (!uut.shift_en) @(negedge clk);     // first iteration cycle
        for (int i = 0; i <= 4; i++) begin
            $display("  Fig3.6 iter %0d: Multiplier=%b Multiplicand=%b Product=%b", i,
                     uut.multiplier_q[3:0], uut.multiplicand_q[7:0], uut.product_q[7:0]);
            if (uut.multiplier_q !== mp[i] || uut.multiplicand_q !== mc[i] ||
                uut.product_q !== pr[i]) begin
                errs++; $display("FAIL T01: iteration %0d differs from Fig. 3.6", i);
            end
            @(negedge clk);
        end
        while (!ready) @(negedge clk);
        ops++;
        if (product_out !== 64'd6) begin errs++; $display("FAIL T01: 2 x 3 = %0d", product_out); end
    endtask

    initial begin
        reset = 1; start = 0; multiplicand_in = 0; multiplier_in = 0;
        #22 reset = 0;
        if (ready !== 0 || product_out !== 0) begin
            errs++; $display("FAIL: after reset ready=%b product=%h", ready, product_out);
        end

        $display("T01 Fig. 3.6 example 2 x 3 (cycle by cycle)");
        t01_fig36();

        $display("T02 corner cases");
        mult(0, 0, "0x0");
        mult(32'hFFFF_FFFF, 0, "max x 0");
        mult(0, 32'hFFFF_FFFF, "0 x max");
        mult(1, 32'hFFFF_FFFF, "1 x max");
        mult(32'hFFFF_FFFF, 1, "max x 1");
        mult(32'hFFFF_FFFF, 32'hFFFF_FFFF, "max x max");
        mult(32'h8000_0000, 32'h8000_0000, "2^31 x 2^31");
        mult(32'h8000_0000, 2, "2^31 x 2");
        mult(32'hAAAA_AAAA, 32'h5555_5555, "AAAA x 5555");
        mult(32'h5555_5555, 32'hAAAA_AAAA, "5555 x AAAA");
        for (int k = 0; k < 32; k++) mult(32'hFFFF_FFFF, 32'd1 << k, "max x 2^k");
        for (int k = 0; k < 32; k++) mult(32'd1 << k, 32'hFFFF_FFFF, "2^k x max");

`ifndef DUMP_VCD   // the waveform run (--vcd) skips T03 to keep the VCD small
        $display("T03 10000 random operations");
        repeat (10000) begin
            logic [31:0] a, b;
            a = $urandom; b = $urandom;
            case ($urandom % 4)          // mix in narrow operands
                0: a = a & 32'hFF;
                1: b = b & 32'hFF;
                default: ;
            endcase
            mult(a, b, "random");
        end
`endif

        $display("T04 back-to-back (start the cycle after ready rises)");
        mult(32'd123_456, 32'd654_321, "b2b-1");
        mult(32'd7, 32'd9, "b2b-2");

        $display("T05 result held while waiting in DONE");
        begin
            int bad;
            bad = 0;
            repeat (20) begin
                @(negedge clk);
                multiplicand_in = $urandom; multiplier_in = $urandom;
                if (!ready || product_out !== 64'd63) bad++;
            end
            if (bad != 0) begin
                errs++; $display("FAIL T05: result not held for %0d of 20 cycles", bad);
            end
        end

        $display("T06 reset in the middle of an operation");
        @(negedge clk) multiplicand_in = 1000; multiplier_in = 1000; start = 1;
        @(negedge clk) start = 0;
        repeat (10) @(negedge clk);
        reset = 1; #1;
        if (ready !== 0 || product_out !== 0) begin
            errs++; $display("FAIL T06: during reset ready=%b product=%h", ready, product_out);
        end
        @(negedge clk) reset = 0;
        repeat (3) @(negedge clk);
        if (ready !== 0) begin errs++; $display("FAIL T06: ready after reset"); end
        latency = -1;   // first op after reset starts from IDLE again
        mult(32'd1000, 32'd3000, "after reset");

        $display("T07 start pulse while busy is ignored");
        @(negedge clk) multiplicand_in = 32'd11; multiplier_in = 32'd13; start = 1;
        @(negedge clk) start = 0;
        repeat (10) @(negedge clk);
        multiplicand_in = 32'd99; multiplier_in = 32'd99; start = 1;
        @(negedge clk) start = 0;
        multiplicand_in = 32'd11; multiplier_in = 32'd13;
        while (!ready) @(negedge clk);
        ops++;
        if (product_out !== 64'd143) begin
            errs++; $display("FAIL T07: got %0d, expected 143", product_out);
        end

        // ---------------------------------------------------------------------
        // Outside the assumed protocol: reported, not counted as errors
        // ---------------------------------------------------------------------
        $display("P1 operands changed one cycle after the start pulse");
        @(negedge clk) multiplicand_in = 32'd6; multiplier_in = 32'd7; start = 1;
        @(negedge clk) start = 0; multiplicand_in = 32'd100; multiplier_in = 32'd100;
        while (ready)  @(negedge clk);
        while (!ready) @(negedge clk);
        if (product_out !== 64'd42) begin
            notes++;
            $display("NOTE P1: result %0d instead of 42 -> operands are sampled one cycle after start (LOAD state); they must stay stable until then",
                     product_out);
        end

        $display("P2 start held high");
        @(negedge clk) multiplicand_in = 32'd6; multiplier_in = 32'd7; start = 1;
        repeat (40) @(negedge clk);
        if (!ready) begin
            notes++;
            $display("NOTE P2: with start held high the multiplier restarts from DONE; ready lasts one cycle per result");
        end
        start = 0;
        while (!ready) @(negedge clk);

        $display("");
        $display("tb_mult_top: %0d operations, %0d LOAD checks, %0d iteration checks (Fig. 3.4)",
                 ops, nloads, nsteps);
        $display("tb_mult_top: latency start->ready = %0d cycles, %0d errors, %0d notes",
                 latency, errs, notes);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
