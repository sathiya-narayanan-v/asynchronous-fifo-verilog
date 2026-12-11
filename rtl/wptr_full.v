`timescale 1ns/1ps
// wptr_full.v - write pointer and full flag (wclk domain)
// Dual binary/Gray pointer: binary addresses the memory, Gray crosses to the read domain

module wptr_full #(
  parameter ADDRSIZE = 4
)(
  output reg                wfull,
  output     [ADDRSIZE-1:0] waddr,
  output reg [ADDRSIZE:0]   wptr,        // Gray pointer, goes to sync_w2r
  input      [ADDRSIZE:0]   wq2_rptr,    // synchronized read pointer
  input                     winc, wclk, wrst_n
);

  reg  [ADDRSIZE:0] wbin;
  wire [ADDRSIZE:0] wgraynext, wbinnext;
  wire              wfull_val;

  // Binary + Gray pointer registers
  always @(posedge wclk or negedge wrst_n)
    if (!wrst_n) {wbin, wptr} <= 0;
    else         {wbin, wptr} <= {wbinnext, wgraynext};

  // Binary address for the memory (low bits only)
  assign waddr     = wbin[ADDRSIZE-1:0];
  assign wbinnext  = wbin + (winc & ~wfull);
  assign wgraynext = (wbinnext >> 1) ^ wbinnext;

  // Full: next Gray wptr == synced rptr with top two bits inverted
  assign wfull_val = (wgraynext ==
                     {~wq2_rptr[ADDRSIZE:ADDRSIZE-1], wq2_rptr[ADDRSIZE-2:0]});

  always @(posedge wclk or negedge wrst_n)
    if (!wrst_n) wfull <= 1'b0;
    else         wfull <= wfull_val;

endmodule
