`timescale 1ns/1ps
// rptr_empty.v - read pointer and empty flag (rclk domain)
// Dual binary/Gray pointer: binary addresses the memory, Gray crosses to the write domain

module rptr_empty #(
  parameter ADDRSIZE = 4
)(
  output reg                rempty,
  output     [ADDRSIZE-1:0] raddr,
  output reg [ADDRSIZE:0]   rptr,        // Gray pointer, goes to sync_r2w
  input      [ADDRSIZE:0]   rq2_wptr,    // synchronized write pointer
  input                     rinc, rclk, rrst_n
);

  reg  [ADDRSIZE:0] rbin;
  wire [ADDRSIZE:0] rgraynext, rbinnext;
  wire              rempty_val;

  // Binary + Gray pointer registers
  always @(posedge rclk or negedge rrst_n)
    if (!rrst_n) {rbin, rptr} <= 0;
    else         {rbin, rptr} <= {rbinnext, rgraynext};

  // Binary address for the memory (low bits only)
  assign raddr     = rbin[ADDRSIZE-1:0];
  assign rbinnext  = rbin + (rinc & ~rempty);
  assign rgraynext = (rbinnext >> 1) ^ rbinnext;

  // Empty: next Gray rptr == synchronized wptr (all bits equal)
  assign rempty_val = (rgraynext == rq2_wptr);

  always @(posedge rclk or negedge rrst_n)
    if (!rrst_n) rempty <= 1'b1;
    else         rempty <= rempty_val;

endmodule
