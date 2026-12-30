`timescale 1ns/1ns
module mips_test();
    reg clk, rst_n;
    integer i;
    integer fail_cnt;

    mips m1(clk, rst_n);

    initial begin
        rst_n = 0;
        #5 rst_n = 1;
    end

    initial clk = 1;
    always #5 clk = ~clk;

    // 每个时钟上升沿打印当前执行指令的关键信号
    always @(posedge clk) begin
        if (rst_n) begin
            $display("t=%3t | PC=%h | Instr=%h | RW=%b rd=%2d wd=%h | MW=%b addr=%h mwd=%h | Br=%b",
                     $time, m1.PC, m1.Instr,
                     m1.RegWrite, m1.RegWrA, m1.RegWrD,
                     m1.MemWrite, m1.ALUResult, m1.R2,
                     m1.PCSrc);
        end
    end

    initial begin
        $dumpfile("exi.vcd");
        $dumpvars(0, mips_test);

        #400; // 测试程序共 33 个周期（330ns），留足余量

        $display("\n--- Register File Dump ---");
        for (i = 0; i < 32; i = i + 1) begin
            if (i == 0 || m1.rf.rf[i] !== 32'bx)
                $display("$%2d = %h", i, (i == 0) ? 32'h0 : m1.rf.rf[i]);
        end

        $display("\n--- Data Memory Dump (ram[0..3]) ---");
        for (i = 0; i < 4; i = i + 1) begin
            $display("ram[%0d] = %h", i, m1.dmem1.ram[i]);
        end

        // 自动结果校验
        fail_cnt = 0;
        if (m1.rf.rf[8]  !== 32'h12345678) begin $display("FAIL: $t0 = %h", m1.rf.rf[8]);  fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[9]  !== 32'habcd8001) begin $display("FAIL: $t1 = %h", m1.rf.rf[9]);  fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[16] !== 32'h12345678) begin $display("FAIL: $s0 = %h", m1.rf.rf[16]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[17] !== 32'habcd8001) begin $display("FAIL: $s1 = %h", m1.rf.rf[17]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[18] !== 32'h12345678) begin $display("FAIL: $s2 = %h", m1.rf.rf[18]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[19] !== 32'h00000001) begin $display("FAIL: $s3 = %h", m1.rf.rf[19]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[20] !== 32'h00000002) begin $display("FAIL: $s4 = %h", m1.rf.rf[20]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[21] !== 32'h00000006) begin $display("FAIL: $s5 = %h", m1.rf.rf[21]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[22] !== 32'h00000000) begin $display("FAIL: $s6 = %h", m1.rf.rf[22]); fail_cnt = fail_cnt + 1; end
        if (m1.rf.rf[23] !== 32'h00000001) begin $display("FAIL: $s7 = %h", m1.rf.rf[23]); fail_cnt = fail_cnt + 1; end
        if (m1.dmem1.ram[0] !== 32'h12345678) begin $display("FAIL: ram[0] = %h", m1.dmem1.ram[0]); fail_cnt = fail_cnt + 1; end
        if (m1.dmem1.ram[1] !== 32'habcd8001) begin $display("FAIL: ram[1] = %h", m1.dmem1.ram[1]); fail_cnt = fail_cnt + 1; end
        if (m1.dmem1.ram[2] !== 32'h00000006) begin $display("FAIL: ram[2] = %h", m1.dmem1.ram[2]); fail_cnt = fail_cnt + 1; end
        if (m1.dmem1.ram[3] !== 32'h12345678) begin $display("FAIL: ram[3] = %h", m1.dmem1.ram[3]); fail_cnt = fail_cnt + 1; end

        if (fail_cnt == 0)
            $display("\n>>> ALL TESTS PASSED! <<<");
        else
            $display("\n>>> %0d TEST(S) FAILED! <<<", fail_cnt);

        $finish;
    end
endmodule