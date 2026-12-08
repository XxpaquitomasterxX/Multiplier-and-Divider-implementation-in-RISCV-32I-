`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Multiplicand.sv - 64-bit Multiplicand register, "Shift left"
// (Patterson Fig. 3.3). Expected: reset -> 0; load -> D; shift_l -> Q << 1
// with a 0 inserted at bit 0; otherwise hold. Priority reset > load > shift.
// =============================================================================
module tb_chk_Reg_Multiplicand;
    logic clk = 0, reset, load, shift_l;
    logic [63:0] D, Q, model;
    int errs = 0, n = 0;

    Reg_Multiplicand uut (.D(D), .clk(clk), .reset(reset), .load(load),
                          .shift_l(shift_l), .Q(Q));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)        model <= '0;
        else if (load)    model <= D;
        else if (shift_l) model <= {model[62:0], 1'b0};

    always @(negedge clk) begin
        n++;
        if (Q !== model) begin
            errs++; $display("FAIL t=%0t Q=%h model=%h", $time, Q, model);
        end
    end

    initial begin
        reset = 1; load = 0; shift_l = 0; D = '0;
        #12 reset = 0;
        // 32-bit multiplicand in the right half, then 32 shifts (one per iteration)
        @(negedge clk) D = {32'd0, 32'hDEAD_BEEF}; load = 1;
        @(negedge clk) load = 0; shift_l = 1;
        repeat (32) @(negedge clk);
        shift_l = 0;
        if (Q !== 64'hDEAD_BEEF_0000_0000) begin
            errs++; $display("FAIL: after 32 shifts Q=%h", Q);
        end
        // load has priority over shift
        @(negedge clk) D = 64'h1; load = 1; shift_l = 1;
        @(negedge clk) load = 0; shift_l = 0;
        if (Q !== 64'h1) begin errs++; $display("FAIL: load priority"); end
        // Random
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
