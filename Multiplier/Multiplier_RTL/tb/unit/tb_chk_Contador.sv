`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Contador.sv - self-checking test of the iteration counter
// Role in Fig. 3.4: decide "32nd repetition?". Expected behaviour:
//   * asynchronous reset -> Q = 0
//   * on each rising edge, if start && !pause and Q < 31 -> Q = Q + 1
//   * Q saturates at 31; finished = (Q == 31)
// The multiplier performs one iteration per cycle with Q = 0..31 -> 32 iterations.
// exp_Q / exp_finished: reference model, compared on every falling edge.
// Deterministic part (fixed times, used for the waveform figures):
//   12 - 385 ns : count 0 -> 31, saturate, asynchronous reset
//  390 - 520 ns : start / pause / hold, and an asynchronous reset between edges
// =============================================================================
module tb_chk_Contador;
    logic clk = 0, reset, start, pause, finished;
    logic [5:0] Q;
    logic [5:0] exp_Q;
    logic       exp_finished;
    int errs = 0, n = 0;

    Contador uut (.clk(clk), .reset(reset), .start(start), .pause(pause),
                  .Q(Q), .finished(finished));

    always #5 clk = ~clk;

    // Reference model
    always @(posedge clk or posedge reset)
        if (reset)                              exp_Q <= 6'd0;
        else if (start && !pause && exp_Q < 31) exp_Q <= exp_Q + 6'd1;
    assign exp_finished = (exp_Q == 6'd31);

    // Compare in the middle of the low phase
    always @(negedge clk) begin
        n++;
        if (Q !== exp_Q || finished !== exp_finished) begin
            errs++;
            $display("FAIL t=%0t Q=%0d exp_Q=%0d finished=%0b", $time, Q, exp_Q, finished);
        end
    end

    initial begin
        reset = 1; start = 0; pause = 0;
        #12 reset = 0;
        // 1) Count freely to saturation: exactly 31 enabled edges to reach 31
        @(negedge clk) start = 1;
        repeat (31) @(negedge clk);
        n++;
        if (!finished || Q !== 6'd31) begin
            errs++; $display("FAIL: finished not set after 31 edges");
        end
        repeat (5) @(negedge clk);       // must stay at 31
        // 2) Asynchronous reset between edges (no clock edge involved)
        #2 reset = 1; #1;
        n++;
        if (Q !== 0) begin errs++; $display("FAIL: async reset did not clear Q"); end
        #1 reset = 0;
        // 3) Deterministic start / pause sequence
        @(negedge clk) start = 1; pause = 0;     // count
        repeat (3) @(negedge clk);
        pause = 1;                               // pause = 1 -> hold
        repeat (2) @(negedge clk);
        start = 0; pause = 0;                    // start = 0 -> hold
        repeat (2) @(negedge clk);
        start = 1;                               // count again
        repeat (3) @(negedge clk);
        #2 reset = 1; #1;                        // async reset between edges
        n++;
        if (Q !== 0) begin errs++; $display("FAIL: async reset (2) did not clear Q"); end
        #1 reset = 0;
        repeat (3) @(negedge clk);
        // 4) Random start / pause / occasional reset
        repeat (2000) begin
            @(negedge clk);
            start = ($urandom % 4) != 0;
            pause = ($urandom % 5) == 0;
            if (($urandom % 97) == 0) begin #1 reset = 1; #1 reset = 0; end
        end
        @(negedge clk);
        $display("tb_chk_Contador: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
