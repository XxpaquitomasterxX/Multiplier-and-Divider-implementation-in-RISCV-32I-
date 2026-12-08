`timescale 1ns / 1ps
// =============================================================================
// tb_chk_ALU.sv - self-checking test of the 64-bit ALU (Patterson Fig. 3.3)
// Reference: Y = A + B (OP = 0, the only operation the multiplier uses);
//            Y = A - B (OP = 1, extra operation present in the RTL).
// Both are modulo 2^64 (the Product register is 64 bits).
// =============================================================================
module tb_chk_ALU;
    logic [63:0] A, B, Y;
    logic        OP;
    int errs = 0, n = 0;

    ALU uut (.A(A), .B(B), .OP(OP), .Y(Y));

    task automatic check(input logic [63:0] a, b, input logic op);
        logic [63:0] exp;
        A = a; B = b; OP = op; #1;
        exp = op ? a - b : a + b;
        n++;
        if (Y !== exp) begin
            errs++;
            $display("FAIL ALU op=%0d A=%h B=%h Y=%h expected=%h", op, a, b, Y, exp);
        end
    endtask

    initial begin
        // Edge cases: zero, wrap-around, carry through all 64 bits
        check(64'd0, 64'd0, 0);
        check(64'hFFFF_FFFF_FFFF_FFFF, 64'd1, 0);          // wraps to 0
        check(64'h0000_0000_FFFF_FFFF, 64'd1, 0);          // carry into bit 32
        check(64'h7FFF_FFFF_FFFF_FFFF, 64'd1, 0);
        check(64'hFFFF_FFFF_0000_0000, 64'hFFFF_FFFF_0000_0000, 0);
        check(64'd0, 64'd1, 1);                            // 0 - 1 = all ones
        check(64'd20, 64'd8, 1);
        // Random
        repeat (5000) check({$urandom, $urandom}, {$urandom, $urandom}, 0);
        repeat (1000) check({$urandom, $urandom}, {$urandom, $urandom}, 1);
        $display("tb_chk_ALU: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
