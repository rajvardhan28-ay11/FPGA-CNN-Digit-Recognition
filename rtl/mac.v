module mac(
    input clk, input rst, input load, input enable,
    input [7:0] feature, input signed [7:0] weight,
    input signed [31:0] bias, output reg signed [31:0] acc
);
    wire signed [8:0] x;
    wire signed [16:0] product;
    assign x = {1'b0,feature};
    assign product = x * weight;
    always @(posedge clk)
        if (rst) acc <= 0;
        else if (load) acc <= bias;
        else if (enable) acc <= acc + {{15{product[16]}},product};
endmodule
