`timescale 1ns/1ps
module testbench;
    localparam N=14;
    reg clk, rst, start, pixel_valid;
    reg [7:0] pixel;
    wire pixel_ready, busy, done;
    wire [3:0] digit;
    wire [319:0] scores;
    cnn_top dut(clk,rst,start,pixel,pixel_valid,pixel_ready,busy,done,digit,scores);

    reg [7:0] images [0:N*784-1];
    reg [71:0] windows [0:N*676-1];
    reg [127:0] sums [0:N*676-1];
    reg [31:0] activations [0:N*676-1];
    reg [31:0] pools [0:N*169-1];
    reg [319:0] expected_scores [0:N-1];
    reg [3:0] expected_digits [0:N-1];
    integer frame, n, nw, nc, np, cycles, gaps;
    reg checking;
    reg [319:0] probes;
    wire [3:0] best;
    argmax probe(probes,best);
    always #5 clk = ~clk;

    task fail;
        input [8*64-1:0] reason;
        begin
            $display("FAIL %0s frame=%0d window=%0d conv=%0d pool=%0d",
                     reason,frame,nw,nc,np);
            $finish;
        end
    endtask

    // Observe the outputs after rising-edge nonblocking assignments settle.
    always @(posedge clk) begin
        #1;
        if (checking) begin
            cycles=cycles+1;
            if (dut.win_valid) begin
                if (nw>=676 || dut.window !== windows[frame*676+nw])
                    fail("window mismatch");
                nw=nw+1;
            end
            if (dut.conv_valid) begin
                if (nc>=676 || dut.sums !== sums[frame*676+nc])
                    fail("convolution mismatch");
                if (dut.activation !== activations[frame*676+nc])
                    fail("ReLU mismatch");
                nc=nc+1;
            end
            if (dut.pool_valid) begin
                if (np>=169 || dut.pooled !== pools[frame*169+np])
                    fail("pool mismatch");
                np=np+1;
            end
            if (done && cycles != 1465+gaps) fail("unexpected latency");
        end
    end

    initial begin
        #1000000;
        fail("timeout");
    end
    initial begin
        clk=0; rst=1; start=0; pixel_valid=0; pixel=0; checking=0;
        $readmemh("vectors/pixels.hex",images);
        $readmemh("vectors/windows.hex",windows);
        $readmemh("vectors/conv.hex",sums);
        $readmemh("vectors/relu.hex",activations);
        $readmemh("vectors/pool.hex",pools);
        $readmemh("vectors/scores.hex",expected_scores);
        $readmemh("vectors/digits.hex",expected_digits);
        if ($test$plusargs("vcd")) begin
            $dumpfile("build/cnn.vcd");
            $dumpvars(1,dut);
        end
        probes={10{32'hffffffff}};
        #2;
        if (best !== 0) fail("tie handling");
        probes[95:64]=32'd1;
        #2;
        if (best !== 2) fail("signed argmax");
        repeat(3) @(negedge clk);
        // Abort a partial frame and restart to test reset recovery.
        rst=0; start=1;
        @(negedge clk);
        start=0; pixel_valid=1; pixel=255;
        repeat(111) @(negedge clk);
        rst=1; pixel_valid=0;
        repeat(2) @(negedge clk);
        rst=0;
        for (frame=0;frame<N;frame=frame+1) begin
            if (busy !== 0) fail("busy before start");
            start=1;
            @(negedge clk);
            start=0;
            checking=1; nw=0; nc=0; np=0; gaps=0; cycles=0;
            for (n=0;n<784;n=n+1) begin
                if (frame%2==1 && n%17==0) begin
                    gaps=gaps+1;
                    pixel_valid=0;
                    pixel=8'hxx;
                    @(negedge clk);
                end
                if (pixel_ready !== 1 || busy !== 1) fail("input handshake");
                pixel=images[784*frame+n];
                pixel_valid=1;
                start=(n==101); // ignored while busy
                @(negedge clk);
            end
            pixel_valid=0;
            while (done !== 1) begin
                if (pixel_ready !== 0) fail("accepted extra pixel");
                @(negedge clk);
            end
            checking=0;
            if (busy !== 0 || nw!=676 || nc!=676 || np!=169) fail("transaction counts");
            if ((^scores)===1'bx || scores !== expected_scores[frame]) fail("class scores");
            if (digit !== expected_digits[frame]) fail("prediction");
            $display("Frame %0d digit=%0d cycles=%0d",frame,digit,cycles);
            @(negedge clk);
            if (done !== 0) fail("done pulse width");
        end
        $display("PASS: 14 RTL frames match all reference layers");
        $finish;
    end
endmodule
