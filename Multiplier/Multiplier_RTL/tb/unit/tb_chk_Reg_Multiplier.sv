`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Multiplier.sv - 32-bit Multiplier register, "Shift right"
// (Patterson Fig. 3.3). Expected: reset -> 0; load -> D; shift_r -> Q >> 1
// with a 0 inserted at bit 31; otherwise hold. bit_bajo = Multiplier0 = Q[0]
// (the bit tested in step 1 of Fig. 3.4).
// exp_Q / exp_bit0: reference model, compared on every falling edge.
// Deterministic part (fixed times, used for the waveform figures):
//   20 -  70 ns : Multiplier column of Fig. 3.6 (load 3, four shifts)
//   80 - 430 ns : FFFFFFFF consumed by 32 shifts, then load and shift together
// =============================================================================
module tb_chk_Reg_Multiplier;
    logic clk = 0, reset, load, shift_r, bit_bajo;
    logic [31:0] D, Q, exp_Q;
    logic        exp_bit0;
    logic [31:0] fig36 [0:4];
    int errs = 0, n = 0;

    Reg_Multiplier uut (.D(D), .clk(clk), .reset(reset), .load(load),
                        .shift_r(shift_r), .Q(Q), .bit_bajo(bit_bajo));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)        exp_Q <= '0;
        else if (load)    exp_Q <= D;
        else if (shift_r) exp_Q <= {1'b0, exp_Q[31:1]};
    assign exp_bit0 = exp_Q[0];

    always @(negedge clk) begin
        n++;
        if (Q !== exp_Q || bit_bajo !== exp_bit0) begin
            errs++; $display("FAIL t=%0t Q=%h exp_Q=%h bit_bajo=%b", $time, Q, exp_Q, bit_bajo);
        end
    end

    initial begin
        // Multiplier column of Fig. 3.6 (initial value, after iterations 1..4)
        fig36[0] = 32'b0011; fig36[1] = 32'b0001; fig36[2] = 32'b0000;
        fig36[3] = 32'b0000; fig36[4] = 32'b0000;
        reset = 1; load = 0; shift_r = 0; D = '0;
        #12 reset = 0;
        // 1) Fig. 3.6: multiplier 3, one shift per iteration; bit_bajo = 1,1,0,0
        @(negedge clk) D = 32'd3; load = 1;
        @(negedge clk) load = 0; shift_r = 1;
        for (int i = 0; i <= 4; i++) begin
            n++;
            if (Q !== fig36[i] || bit_bajo !== fig36[i][0]) begin
                errs++; $display("FAIL Fig3.6 step %0d: Q=%b expected %b", i, Q[3:0], fig36[i][3:0]);
            end
            if (i < 4) @(negedge clk);
        end
        shift_r = 0;
        // 2) all ones, 32 shifts -> 0 (multiplier is consumed after 32 iterations)
        @(negedge clk) D = 32'hFFFF_FFFF; load = 1;
        @(negedge clk) load = 0; shift_r = 1;
        repeat (32) @(negedge clk);
        shift_r = 0;
        n++;
        if (Q !== 32'd0) begin errs++; $display("FAIL: after 32 shifts Q=%h", Q); end
        // load has priority over shift
        @(negedge clk) D = 32'h8000_0001; load = 1; shift_r = 1;
        @(negedge clk) load = 0; shift_r = 0;
        n++;
        if (Q !== 32'h8000_0001) begin errs++; $display("FAIL: load priority"); end
        // 3) Random
        repeat (3000) begin
            @(negedge clk);
            D = $urandom;
            load = ($urandom % 6) == 0;
            shift_r = ($urandom % 2);
            if (($urandom % 150) == 0) begin #1 reset = 1; #1 reset = 0; end
        end
        @(negedge clk);
        $display("tb_chk_Reg_Multiplier: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
