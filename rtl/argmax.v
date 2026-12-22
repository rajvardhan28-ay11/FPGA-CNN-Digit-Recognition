module argmax(input [319:0] scores, output reg [3:0] digit);
    integer j;
    reg signed [31:0] best;
    always @* begin
        digit = 0;
        best = scores[31:0];
        for (j=1; j<10; j=j+1)
            if ($signed(scores[32*j +: 32]) > best) begin
                best = scores[32*j +: 32];
                digit = j[3:0];
            end
    end
endmodule
