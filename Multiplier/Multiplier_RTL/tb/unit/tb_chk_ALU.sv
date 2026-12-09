`timescale 1ns / 1ps
// =============================================================================
// tb_chk_ALU.sv - self-checking test of the 64-bit ALU (Patterson Fig. 3.3)
// Reference: Y = A + B (OP = 0, the only operation the multiplier uses);
//            Y = A - B (OP = 1, extra operation present in the RTL).
// Both are modulo 2^64 (the Product register is 64 bits).
// exp_Y is the reference model; it is a module-level signal so it appears in
// the VCD next to Y. One check per nanosecond:
//   0 -  4 ns : the four ALU results of the 2 x 3 example (Fig. 3.6)
//   4 - 11 ns : corner cases (carry through 64 bits, wrap-around, subtraction)
//  11 ns -    : 5000 random additions + 1000 random subtractions
// =============================================================================
module tb_chk_ALU;
    logic [63:0] A, B, Y, exp_Y;
    logic        OP;
    int errs = 0, n = 0;

    ALU uut (.A(A), .B(B), .OP(OP), .Y(Y));

    task automatic check(input logic [63:0] a, b, input logic op);
        A = a; B = b; OP = op;
        exp_Y = op ? a - b : a + b;
        #1;
        n++;
        if (Y !== exp_Y) begin
            errs++;
            $display("FAIL ALU op=%0d A=%h B=%h Y=%h expected=%h", op, a, b, Y, exp_Y);
        end
    endtask

    initial begin
        // 1) Fig. 3.6 (2 x 3): ALU = Product + Multiplicand at each iteration.
        //    Iterations 1 and 2 write the result (Multiplier0 = 1);
        //    iterations 3 and 4 compute it but the Product register ignores it.
        check(64'd0, 64'd2,  0);   // it. 1: 0 + 2  = 2
        check(64'd2, 64'd4,  0);   // it. 2: 2 + 4  = 6
        check(64'd6, 64'd8,  0);   // it. 3: 6 + 8  = 14 (not written)
        check(64'd6, 64'd16, 0);   // it. 4: 6 + 16 = 22 (not written)
        // 2) Corner cases: zero, wrap-around, carry through all 64 bits
        check(64'd0, 64'd0, 0);
        check(64'hFFFF_FFFF_FFFF_FFFF, 64'd1, 0);          // wraps to 0
        check(64'h0000_0000_FFFF_FFFF, 64'd1, 0);          // carry into bit 32
        check(64'h7FFF_FFFF_FFFF_FFFF, 64'd1, 0);
        check(64'hFFFF_FFFF_0000_0000, 64'hFFFF_FFFF_0000_0000, 0);
        check(64'd0, 64'd1, 1);                            // 0 - 1 = all ones
        check(64'd20, 64'd8, 1);
        // 3) Random
        repeat (5000) check({$urandom, $urandom}, {$urandom, $urandom}, 0);
        repeat (1000) check({$urandom, $urandom}, {$urandom, $urandom}, 1);
        $display("tb_chk_ALU: %0d checks, %0d errors", n, errs);
        $display("RESULT: %s", errs == 0 ? "PASS" : "FAIL");
        $finish;
    end
endmodule
