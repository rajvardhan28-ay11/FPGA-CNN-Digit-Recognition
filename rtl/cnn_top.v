module cnn_top(
    input clk, input rst, input start, input [7:0] pixel, input pixel_valid,
    output pixel_ready, output busy, output reg done, output reg [3:0] digit,
    output [319:0] scores
);
    localparam IDLE=3'd0, RECEIVE=3'd1, DRAIN=3'd2, DENSE=3'd3,
               FLUSH=3'd4, RESULT=3'd5;
    reg [2:0] state;
    reg [9:0] pixel_count, address;
    reg [7:0] pool_count;
    wire begin_frame, accept, win_valid, conv_valid, pool_valid;
    wire [71:0] window;
    wire [127:0] sums;
    wire [31:0] activation, pooled;
    wire [3:0] winner;
    assign busy = state != IDLE;
    assign begin_frame = start && !busy && !rst;
    assign pixel_ready = state == RECEIVE && !rst;
    assign accept = pixel_valid && pixel_ready;

    linebuffer lb(clk,rst,begin_frame,accept,pixel,window,win_valid);
    conv3x3 conv(clk,rst,begin_frame,win_valid,window,conv_valid,sums);
    genvar c;
    generate for (c=0; c<4; c=c+1) begin: activations
        relu r(sums[32*c +: 32],activation[8*c +: 8]);
    end endgenerate
    maxpool2x2 mp(clk,rst,begin_frame,conv_valid,activation,pool_valid,pooled);
    fully_connected fc(clk,rst,begin_frame,pool_valid,pool_count,pooled,
                       state==DENSE,address,scores);
    argmax pick(scores,winner);

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
            done <= 0;
            digit <= 0;
            pixel_count <= 0;
            pool_count <= 0;
            address <= 0;
        end else begin
            done <= 0;
            if (pool_valid) pool_count <= pool_count + 1'b1;
            case (state)
                IDLE: if (begin_frame) begin
                    pixel_count <= 0;
                    pool_count <= 0;
                    address <= 0;
                    state <= RECEIVE;
                end
                RECEIVE: if (accept) begin
                    pixel_count <= pixel_count + 1'b1;
                    if (pixel_count == 783) state <= DRAIN;
                end
                DRAIN: if (pool_valid && pool_count == 168) state <= DENSE;
                DENSE: if (address == 675) state <= FLUSH;
                       else address <= address + 1'b1;
                FLUSH: state <= RESULT;
                RESULT: begin
                    digit <= winner;
                    done <= 1;
                    state <= IDLE;
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
