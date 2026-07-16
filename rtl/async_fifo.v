// -----------------------------------------------------------------------------
// async_fifo.v : dual-clock (asynchronous) FIFO for safe clock-domain crossing.
//
//   Write and read live in independent clock domains (wr_clk / rd_clk). Pointers
//   are passed across domains as GRAY codes (only one bit changes per step, so a
//   mis-sampled value is at worst off by one, never garbage) and each crossing
//   goes through a two-flop synchronizer.
//
//   full/empty are REGISTERED (not combinational) so there is no pointer->flag->
//   pointer combinational loop. This follows Cummings, SNUG 2002,
//   "Simulation and Synthesis Techniques for Asynchronous FIFO Design".
// -----------------------------------------------------------------------------
`timescale 1ns / 1ps
`default_nettype none

module async_fifo #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH      = 16      // power of two
) (
    // write domain
    input  wire                   wr_clk,
    input  wire                   wr_rst_n,
    input  wire                   wr_en,
    input  wire [DATA_WIDTH-1:0]  wr_data,
    output reg                    full,
    // read domain
    input  wire                   rd_clk,
    input  wire                   rd_rst_n,
    input  wire                   rd_en,
    output reg  [DATA_WIDTH-1:0]  rd_data,
    output reg                    empty
);
    localparam integer ADDR_W = $clog2(DEPTH);

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Binary and gray pointers in each domain (extra MSB = wrap bit).
    reg  [ADDR_W:0] wr_bin, wr_gray;
    reg  [ADDR_W:0] rd_bin, rd_gray;

    // Cross-domain synchronized copies (two flops each).
    reg  [ADDR_W:0] wr_gray_s1, wr_gray_s2;   // wr_gray sampled in rd domain
    reg  [ADDR_W:0] rd_gray_s1, rd_gray_s2;   // rd_gray sampled in wr domain

    function [ADDR_W:0] bin2gray(input [ADDR_W:0] b);
        bin2gray = b ^ (b >> 1);
    endfunction

    // ---------------- write domain ----------------
    // do_write uses the REGISTERED full flag -> no combinational loop.
    wire            do_write    = wr_en && !full;
    wire [ADDR_W:0] wr_bin_nxt  = wr_bin  + do_write;
    wire [ADDR_W:0] wr_gray_nxt = bin2gray(wr_bin_nxt);

    // next full value: write pointer about to catch the read pointer (with the
    // top two gray bits inverted = "one lap ahead").
    wire full_nxt = (wr_gray_nxt == {~rd_gray_s2[ADDR_W:ADDR_W-1],
                                      rd_gray_s2[ADDR_W-2:0]});

    always @(posedge wr_clk) begin
        if (!wr_rst_n) begin
            wr_bin  <= 0;
            wr_gray <= 0;
            full    <= 1'b0;
        end else begin
            if (do_write)
                mem[wr_bin[ADDR_W-1:0]] <= wr_data;
            wr_bin  <= wr_bin_nxt;
            wr_gray <= wr_gray_nxt;
            full    <= full_nxt;
        end
    end

    // synchronize read gray pointer into the write domain
    always @(posedge wr_clk) begin
        if (!wr_rst_n) begin
            rd_gray_s1 <= 0;
            rd_gray_s2 <= 0;
        end else begin
            rd_gray_s1 <= rd_gray;
            rd_gray_s2 <= rd_gray_s1;
        end
    end

    // ---------------- read domain ----------------
    wire            do_read     = rd_en && !empty;
    wire [ADDR_W:0] rd_bin_nxt  = rd_bin  + do_read;
    wire [ADDR_W:0] rd_gray_nxt = bin2gray(rd_bin_nxt);

    // next empty value: read pointer about to catch the synchronized write pointer.
    wire empty_nxt = (rd_gray_nxt == wr_gray_s2);

    always @(posedge rd_clk) begin
        if (!rd_rst_n) begin
            rd_bin  <= 0;
            rd_gray <= 0;
            rd_data <= 0;
            empty   <= 1'b1;
        end else begin
            if (do_read)
                rd_data <= mem[rd_bin[ADDR_W-1:0]];
            rd_bin  <= rd_bin_nxt;
            rd_gray <= rd_gray_nxt;
            empty   <= empty_nxt;
        end
    end

    // synchronize write gray pointer into the read domain
    always @(posedge rd_clk) begin
        if (!rd_rst_n) begin
            wr_gray_s1 <= 0;
            wr_gray_s2 <= 0;
        end else begin
            wr_gray_s1 <= wr_gray;
            wr_gray_s2 <= wr_gray_s1;
        end
    end
endmodule

`default_nettype wire
