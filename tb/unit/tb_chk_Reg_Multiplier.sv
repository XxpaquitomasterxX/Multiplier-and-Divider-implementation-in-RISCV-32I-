`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Multiplier.sv - 32-bit Multiplier register, "Shift right"
// (Patterson Fig. 3.3). Expected: reset -> 0; load -> D; shift_r -> Q >> 1
// with a 0 inserted at bit 31; otherwise hold. bit_bajo = Multiplier0 = Q[0]
// (the bit tested in step 1 of Fig. 3.4).
// =============================================================================
module tb_chk_Reg_Multiplier;
    logic clk = 0, reset, load, shift_r, bit_bajo;
    logic [31:0] D, Q, model;
    int errs = 0, n = 0;

    Reg_Multiplier uut (.D(D), .clk(clk), .reset(reset), .load(load),
                        .shift_r(shift_r), .Q(Q), .bit_bajo(bit_bajo));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)        model <= '0;
        else if (load)    model <= D;
        else if (shift_r) model <= {1'b0, model[31:1]};

    always @(negedge clk) begin
        n++;
        if (Q !== model || bit_bajo !== model[0]) begin
            errs++; $display("FAIL t=%0t Q=%h model=%h bit_bajo=%b", $time, Q, model, bit_bajo);
        end
    end

    initial begin
        reset = 1; load = 0; shift_r = 0; D = '0;
        #12 reset = 0;
        // all ones, 32 shifts -> 0 (multiplier is consumed after 32 iterations)
        @(negedge clk) D = 32'hFFFF_FFFF; load = 1;
        @(negedge clk) load = 0; shift_r = 1;
        repeat (32) @(negedge clk);
        shift_r = 0;
        if (Q !== 32'd0) begin errs++; $display("FAIL: after 32 shifts Q=%h", Q); end
        // load has priority over shift
        @(negedge clk) D = 32'h8000_0001; load = 1; shift_r = 1;
        @(negedge clk) load = 0; shift_r = 0;
        if (Q !== 32'h8000_0001) begin errs++; $display("FAIL: load priority"); end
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
