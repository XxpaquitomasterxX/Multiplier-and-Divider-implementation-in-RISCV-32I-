`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Multiplicand.sv - 64-bit Multiplicand register, "Shift left"
// (Patterson Fig. 3.3). Expected: reset -> 0; load -> D; shift_l -> Q << 1
// with a 0 inserted at bit 0; otherwise hold. Priority reset > load > shift.
// exp_Q: reference model, compared on every falling edge.
// Deterministic part (fixed times, used for the waveform figures):
//   20 -  70 ns : Multiplicand column of Fig. 3.6 (load 2, four shifts)
//   80 - 430 ns : 32-bit multiplicand DEADBEEF, 32 shifts -> upper half,
//                 then load and shift together (load wins)
// =============================================================================
module tb_chk_Reg_Multiplicand;
    logic clk = 0, reset, load, shift_l;
    logic [63:0] D, Q, exp_Q;
    logic [63:0] fig36 [0:4];
    int errs = 0, n = 0;

    Reg_Multiplicand uut (.D(D), .clk(clk), .reset(reset), .load(load),
                          .shift_l(shift_l), .Q(Q));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)        exp_Q <= '0;
        else if (load)    exp_Q <= D;
        else if (shift_l) exp_Q <= {exp_Q[62:0], 1'b0};

    always @(negedge clk) begin
        n++;
        if (Q !== exp_Q) begin
            errs++; $display("FAIL t=%0t Q=%h exp_Q=%h", $time, Q, exp_Q);
        end
    end

    initial begin
        // Multiplicand column of Fig. 3.6 (initial value, after iterations 1..4)
        fig36[0] = 64'b0000_0010; fig36[1] = 64'b0000_0100; fig36[2] = 64'b0000_1000;
        fig36[3] = 64'b0001_0000; fig36[4] = 64'b0010_0000;
        reset = 1; load = 0; shift_l = 0; D = '0;
        #12 reset = 0;
        // 1) Fig. 3.6: multiplicand 2 in the right half, one shift per iteration
        @(negedge clk) D = 64'd2; load = 1;
        @(negedge clk) load = 0; shift_l = 1;
        for (int i = 0; i <= 4; i++) begin
            n++;
            if (Q !== fig36[i]) begin
                errs++; $display("FAIL Fig3.6 step %0d: Q=%b expected %b", i, Q[7:0], fig36[i][7:0]);
            end
            if (i < 4) @(negedge clk);
        end
        shift_l = 0;
        // 2) 32-bit multiplicand in the right half, then 32 shifts (one per iteration)
        @(negedge clk) D = {32'd0, 32'hDEAD_BEEF}; load = 1;
        @(negedge clk) load = 0; shift_l = 1;
        repeat (32) @(negedge clk);
        shift_l = 0;
        n++;
        if (Q !== 64'hDEAD_BEEF_0000_0000) begin
            errs++; $display("FAIL: after 32 shifts Q=%h", Q);
        end
        // load has priority over shift
        @(negedge clk) D = 64'h1; load = 1; shift_l = 1;
        @(negedge clk) load = 0; shift_l = 0;
        n++;
        if (Q !== 64'h1) begin errs++; $display("FAIL: load priority"); end
        // 3) Random
        repeat (3000) begin
            @(negedge clk);
            D = {$urandom, $urandom};
            load = ($urandom % 6) == 0;
            shift_l = ($urandom % 2);
            if (($urandom % 150) == 0) begin #1 reset = 1; #1 reset = 0; end
        end
        @(negedge clk);
        $display("tb_chk_Reg_Multiplicand: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
