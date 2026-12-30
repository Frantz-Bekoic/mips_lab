`timescale 1ns/1ns
module mips_test();
    reg clk, rst_n;

    mips m1(clk, rst_n);

    initial begin
        rst_n = 0;
        #5 rst_n = 1;
    end

    initial clk = 1;
    always #5 clk = ~clk;


    initial begin
        $dumpfile("mips.vcd");
        $dumpvars(0, mips_test);

        #800; // 测试程序共 33 个周期（330ns），留足余量

        

        $finish;
    end
endmodule