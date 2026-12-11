`timescale 1ns/1ps
// sync_w2r.v - write pointer (Gray) synchronized into the read clock domain
// Two-flop synchronizer clocked by rclk

module sync_w2r #(
  parameter ADDRSIZE = 4
)(
  output reg [ADDRSIZE:0] rq2_wptr,
  input      [ADDRSIZE:0] wptr,        // Gray pointer from wclk domain
  input                   rclk, rrst_n
);

  reg [ADDRSIZE:0] rq1_wptr;

  always @(posedge rclk or negedge rrst_n)
    if (!rrst_n) {rq2_wptr, rq1_wptr} <= 0;
    else         {rq2_wptr, rq1_wptr} <= {rq1_wptr, wptr};

endmodule
