// A synchronous read aligns one feature with one packed row of ten weights.
module fully_connected(
    input clk, input rst, input start,
    input store, input [7:0] store_index, input [31:0] pooled,
    input issue, input [9:0] address, output [319:0] scores
);
    reg [31:0] features [0:168];
    reg [79:0] weights [0:675];
    reg [319:0] biases [0:0];
    reg [79:0] w;
    reg [31:0] word_reg;
    reg [1:0] channel;
    reg enable;
    initial begin
        $readmemh("weights/dense.hex", weights);
        $readmemh("weights/dense_bias.hex", biases);
    end
    always @(posedge clk) begin
        if (store) features[store_index] <= pooled;
        if (issue) begin
            word_reg <= features[address[9:2]];
            channel <= address[1:0];
            w <= weights[address];
        end
        if (rst || start) enable <= 0;
        else enable <= issue;
    end
    wire [7:0] x;
    assign x = word_reg[8*channel +: 8];
    genvar j;
    generate for (j=0; j<10; j=j+1) begin: classes
        mac m(.clk(clk), .rst(rst), .load(start), .enable(enable),
              .feature(x), .weight(w[8*j +: 8]), .bias(biases[0][32*j +: 32]),
              .acc(scores[32*j +: 32]));
    end endgenerate
endmodule
