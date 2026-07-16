// tb_async_fifo.v : cross-clock test. Fast writer (7ns), slow reader (17ns).
//   Writes a known stream, reads it back in the read domain, checks order.
`timescale 1ns/1ps
`default_nettype none

module tb_async_fifo;
    localparam DW = 8, DEPTH = 8, N = 32;

    reg           wr_clk = 0, rd_clk = 0;
    reg           wr_rst_n = 0, rd_rst_n = 0;
    reg           wr_en = 0, rd_en = 0;
    reg  [DW-1:0] wr_data = 0;
    wire [DW-1:0] rd_data;
    wire          full, empty;

    async_fifo #(.DATA_WIDTH(DW), .DEPTH(DEPTH)) dut (
        .wr_clk(wr_clk), .wr_rst_n(wr_rst_n), .wr_en(wr_en), .wr_data(wr_data), .full(full),
        .rd_clk(rd_clk), .rd_rst_n(rd_rst_n), .rd_en(rd_en), .rd_data(rd_data), .empty(empty)
    );

    always #3  wr_clk = ~wr_clk;   // ~167 MHz
    always #8  rd_clk = ~rd_clk;   //  ~63 MHz

    integer errors = 0;

    // ---- writer: push 0..N-1 whenever not full ----
    integer wcount = 0;
    initial begin
        wr_rst_n = 0; repeat (4) @(posedge wr_clk); wr_rst_n = 1;
        @(posedge wr_clk);
        while (wcount < N) begin
            @(negedge wr_clk);
            if (!full) begin
                wr_en   = 1;
                wr_data = wcount[DW-1:0];
                wcount  = wcount + 1;
            end else begin
                wr_en = 0;
            end
        end
        @(negedge wr_clk); wr_en = 0;
    end

    // ---- reader: pop whenever not empty, check ascending order ----
    integer rcount = 0;
    initial begin
        rd_rst_n = 0; repeat (4) @(posedge rd_clk); rd_rst_n = 1;
        @(posedge rd_clk);
        while (rcount < N) begin
            @(negedge rd_clk);
            if (!empty) begin
                rd_en = 1;
                @(posedge rd_clk); #1;   // registered read data now valid
                if (rd_data !== rcount[DW-1:0]) begin
                    $display("  FAIL: item %0d expected 0x%02x got 0x%02x", rcount, rcount, rd_data);
                    errors = errors + 1;
                end
                rcount = rcount + 1;
            end else begin
                rd_en = 0;
            end
        end
        rd_en = 0;
        if (errors == 0) $display("RESULT: ALL %0d ITEMS CROSSED CORRECTLY - PASSED", N);
        else             $display("RESULT: %0d FAILURE(S)", errors);
        $finish;
    end

    initial begin
        $dumpfile("async_fifo.vcd"); $dumpvars(0, tb_async_fifo);
        #50000; $display("RESULT: TIMEOUT"); $finish;
    end
endmodule
`default_nettype wire
