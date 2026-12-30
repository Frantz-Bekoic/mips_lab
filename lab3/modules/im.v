module imem(input [31:0] addr_i, output reg [31:0] instr);
reg[31:0] rom [0:63];
initial 
    $readmemh("imemfile.bat",rom);

    always @(*) begin
        instr = rom[addr_i[31:2]];
    end

endmodule