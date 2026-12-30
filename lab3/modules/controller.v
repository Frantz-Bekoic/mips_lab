module controller(input  [5:0] op_i,input [5:0] funct_i,output regwrite,output [3:0] aluop);
    maindec md(op_i,funct_i,regwrite);
    aludec ad(op_i,funct_i,aluop);
endmodule