// tb_sync_fifo.v : self-checking test for the single-clock FIFO.
`timescale 1ns/1ps
`default_nettype none

module tb_sync_fifo;
    localparam DW = 8, DEPTH = 8;

    reg           clk = 0, rst_n = 0;
    reg           wr_en = 0, rd_en = 0;
    reg  [DW-1:0] wr_data = 0;
    wire [DW-1:0] rd_data;
    wire          full, empty;

    sync_fifo #(.DATA_WIDTH(DW), .DEPTH(DEPTH)) dut (
        .clk(clk), .rst_n(rst_n),
        .wr_en(wr_en), .wr_data(wr_data),
        .rd_en(rd_en), .rd_data(rd_data),
        .full(full), .empty(empty)
    );

    always #5 clk = ~clk;

    integer i, errors = 0;

    initial begin
        $dumpfile("sync_fifo.vcd"); $dumpvars(0, tb_sync_fifo);
        rst_n = 0; repeat (3) @(posedge clk); rst_n = 1; @(posedge clk);

        // Fill the FIFO to full with 0..7.
        for (i = 0; i < DEPTH; i = i + 1) begin
            @(negedge clk); wr_en = 1; wr_data = i[DW-1:0];
        end
        @(negedge clk); wr_en = 0;
        if (!full) begin $display("  FAIL: FIFO not full after %0d writes", DEPTH); errors=errors+1; end
        else          $display("  PASS: full asserted after %0d writes", DEPTH);

        // Drain and check FIFO order (registered read -> check next cycle).
        for (i = 0; i < DEPTH; i = i + 1) begin
            @(negedge clk); rd_en = 1;
            @(posedge clk); #1;
            if (rd_data !== i[DW-1:0]) begin
                $display("  FAIL: pos %0d expected 0x%02x got 0x%02x", i, i, rd_data);
                errors = errors + 1;
            end else
                $display("  PASS: pos %0d = 0x%02x", i, rd_data);
        end
        @(negedge clk); rd_en = 0;
        if (!empty) begin $display("  FAIL: FIFO not empty after drain"); errors=errors+1; end
        else          $display("  PASS: empty asserted after drain");

        if (errors == 0) $display("RESULT: ALL TESTS PASSED");
        else             $display("RESULT: %0d FAILURE(S)", errors);
        $finish;
    end
endmodule
`default_nettype wire
