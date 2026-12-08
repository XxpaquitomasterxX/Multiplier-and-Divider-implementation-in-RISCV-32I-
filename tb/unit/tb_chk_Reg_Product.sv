`timescale 1ns / 1ps
// =============================================================================
// tb_chk_Reg_Product.sv - 64-bit Product register with "Write" control
// (Patterson Fig. 3.3). Expected: reset -> 0; write_prod -> D; otherwise hold.
// =============================================================================
module tb_chk_Reg_Product;
    logic clk = 0, reset, write_prod;
    logic [63:0] D, Q, model;
    int errs = 0, n = 0;

    Reg_Product uut (.clk(clk), .reset(reset), .write_prod(write_prod), .D(D), .Q(Q));

    always #5 clk = ~clk;

    always @(posedge clk or posedge reset)
        if (reset)           model <= '0;
        else if (write_prod) model <= D;

    always @(negedge clk) begin
        n++;
        if (Q !== model) begin
            errs++; $display("FAIL t=%0t Q=%h model=%h", $time, Q, model);
        end
    end

    initial begin
        reset = 1; write_prod = 0; D = '0;
        #12 reset = 0;
        @(negedge clk) D = 64'hFFFF_FFFF_FFFF_FFFF; write_prod = 1;
        @(negedge clk) D = 64'd5; write_prod = 0;     // must hold all ones
        @(negedge clk);
        if (Q !== 64'hFFFF_FFFF_FFFF_FFFF) begin errs++; $display("FAIL: hold"); end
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
