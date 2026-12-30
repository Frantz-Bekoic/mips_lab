`timescale 1ns/1ps
module tb_source;
    reg clk, rst_n;
    integer steps, i;
    reg [4:0] dest;
    mips_meta dut(clk, rst_n);
    wire [31:0] s1 = dut.u_rf.rf[17], s2 = dut.u_rf.rf[18];
    wire [31:0] s3 = dut.u_rf.rf[19], s7 = dut.u_rf.rf[23];
    wire write_s7 = dut.RegWrite && dut.RegWrA == 5'd23;

    initial begin
        if (!$value$plusargs("steps=%d", steps)) $fatal(1, "Missing +steps");
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_source);
        clk = 0;
        rst_n = 0;
        #5 rst_n = 1;
        for (i = 1; i <= steps; i = i + 1) begin
            // Sample the issuing instruction before the edge, then the committed state.
            #5;
            dest = dut.RegWrA;
            $write("STEP %h %h %h %b %b %0d %h ", dut.PC, dut.Instr, dut.PCNext,
                   dut.MemWrite, dut.RegWrite, dest, dut.RegWrD);
            $write("%b %b %b %h %h %h ", dut.Branch, dut.Jump, dut.Zero,
                   dut.SrcA, dut.SrcB, dut.ALUResult);
            clk = 1;
            #1 $display("%h %h %h", dut.PC, dut.u_rf.rf[dest], s7);
            #4 clk = 0;
        end
        for (i = 0; i < 32; i = i + 1) $display("REG %0d %h", i, dut.u_rf.rf[i]);
        for (i = 0; i < dut.DM_WORDS; i = i + 1)
            if (dut.u_dm.ram[i] !== 32'b0) $display("MEM %0d %h", i, dut.u_dm.ram[i]);
        $finish;
    end
endmodule
