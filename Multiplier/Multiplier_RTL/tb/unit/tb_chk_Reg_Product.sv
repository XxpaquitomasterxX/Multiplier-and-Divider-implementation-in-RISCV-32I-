`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Product.sv - 64-bit Product register with "Write" control
// (Patterson Fig. 3.3). Expected: reset -> 0; write_prod -> D; otherwise hold.
// exp_Q: reference model, compared on every falling edge.
// Deterministic part (fixed times, used for the waveform figures):
//   20 -  80 ns : Product column of Fig. 3.6, driven as main does it:
//                 previous result 42, LOAD writes 0, then D = ALU output
//                 (2, 6, 14, 22) with write_prod = Multiplier0 (1, 1, 0, 0)
//   80 - 110 ns : write all ones and hold it while D changes
// =============================================================================
module tb_chk_Reg_Product;
    logic clk = 0, reset, write_prod;
    logic [63:0] D, Q, exp_Q;
    logic [63:0] fig36 [0:4];
    int errs = 0, n = 0;

    Reg_Product uut (.clk(clk), .reset(reset), .write_prod(write_prod), .D(D), .Q(Q));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)           exp_Q <= '0;
        else if (write_prod) exp_Q <= D;

    always @(negedge clk) begin
        n++;
        if (Q !== exp_Q) begin
            errs++; $display("FAIL t=%0t Q=%h exp_Q=%h", $time, Q, exp_Q);
        end
    end

    initial begin
        // Product column of Fig. 3.6 (initial value, after iterations 1..4)
        fig36[0] = 64'd0; fig36[1] = 64'd2; fig36[2] = 64'd6; fig36[3] = 64'd6; fig36[4] = 64'd6;
        reset = 1; write_prod = 0; D = '0;
        #12 reset = 0;
        // 1) Fig. 3.6
        @(negedge clk) D = 64'd42; write_prod = 1;      // previous result
        @(negedge clk) D = 64'd0;  write_prod = 1;      // LOAD: product <- 0
        @(negedge clk) D = 64'd2;  write_prod = 1;      // it. 1: Multiplier0 = 1
        n++; if (Q !== fig36[0]) begin errs++; $display("FAIL Fig3.6 initial: Q=%0d", Q); end
        @(negedge clk) D = 64'd6;  write_prod = 1;      // it. 2: Multiplier0 = 1
        n++; if (Q !== fig36[1]) begin errs++; $display("FAIL Fig3.6 it. 1: Q=%0d", Q); end
        @(negedge clk) D = 64'd14; write_prod = 0;      // it. 3: Multiplier0 = 0
        n++; if (Q !== fig36[2]) begin errs++; $display("FAIL Fig3.6 it. 2: Q=%0d", Q); end
        @(negedge clk) D = 64'd22; write_prod = 0;      // it. 4: Multiplier0 = 0
        n++; if (Q !== fig36[3]) begin errs++; $display("FAIL Fig3.6 it. 3: Q=%0d", Q); end
        @(negedge clk) write_prod = 0;
        n++; if (Q !== fig36[4]) begin errs++; $display("FAIL Fig3.6 it. 4: Q=%0d", Q); end
        // 2) write all ones, then hold while D changes
        D = 64'hFFFF_FFFF_FFFF_FFFF; write_prod = 1;
        @(negedge clk) D = 64'd5; write_prod = 0;       // must hold all ones
        @(negedge clk) D = 64'd9;
        @(negedge clk);
        n++;
        if (Q !== 64'hFFFF_FFFF_FFFF_FFFF) begin errs++; $display("FAIL: hold"); end
        // 3) Random
        repeat (3000) begin
            @(negedge clk);
            D = {$urandom, $urandom};
            write_prod = $urandom % 2;
            if (($urandom % 150) == 0) begin #1 reset = 1; #1 reset = 0; end
        end
        @(negedge clk);
        $display("tb_chk_Reg_Product: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
