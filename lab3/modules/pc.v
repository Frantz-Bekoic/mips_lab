module pc(input clk,input rst_n,input [31:0] pcnext, output reg [31:0] pc);

always@(negedge rst_n, posedge clk) begin
	if(! rst_n)
		pc<=32'b0;
	else
		pc<=pcnext;
end

endmodule
