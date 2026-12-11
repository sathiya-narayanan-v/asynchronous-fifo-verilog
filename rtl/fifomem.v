`timescale 1ns/1ps
// fifomem.v - dual-port FIFO memory
// Write: synchronous on wclk.  Read: asynchronous (combinational) from raddr.

module fifomem #(
  parameter DATASIZE = 8,
  parameter ADDRSIZE = 4
)(
  output [DATASIZE-1:0] rdata,
  input  [DATASIZE-1:0] wdata,
  input  [ADDRSIZE-1:0] waddr, raddr,
  input                 wclken, wfull, wclk
);

  localparam DEPTH = 1 << ADDRSIZE;

  reg [DATASIZE-1:0] mem [0:DEPTH-1];

  assign rdata = mem[raddr];

  always @(posedge wclk)
    if (wclken && !wfull)
      mem[waddr] <= wdata;

endmodule
