`timescale 1ns/1ns

module tb_mips_meta;
    reg clk, rst_n;

    mips_meta dut(clk, rst_n);

    initial begin
        rst_n = 1'b0;
        #5 rst_n = 1'b1;
    end

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("mips_meta.vcd");
        $dumpvars(0, tb_mips_meta);
        #800;
        $finish;
    end
endmodule
