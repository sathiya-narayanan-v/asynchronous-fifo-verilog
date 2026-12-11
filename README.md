# Asynchronous (Dual-Clock) FIFO in Verilog

A parameterized asynchronous FIFO that safely passes data between two unrelated clock domains, using Gray-code pointers and two-flop synchronizers. Includes a self-checking testbench, simulated in ModelSim.

The architecture follows **Clifford E. Cummings, "Simulation and Synthesis Techniques for Asynchronous FIFO Design", SNUG San Jose 2002** (FIFO style #1).

## Features

- Independent write clock (`wclk`) and read clock (`rclk`), with separate active-low asynchronous resets
- Parameterized data width (`DATASIZE`) and address size (`ADDRSIZE`); default 8 bits × 16 entries
- Gray-code pointers for safe clock domain crossing (CDC)
- Two-flop synchronizers in each direction
- Full flag generated in the write domain, empty flag in the read domain, both registered
- Extra pointer bit, so all `2^ADDRSIZE` locations are usable
- Overflow and underflow protection

## Block Diagram

[Block Diagram](docs/block_diagram.png)

```
        wclk domain                              rclk domain
  +--------------------+                    +--------------------+
  |     wptr_full      |   wptr (Gray)      |     sync_w2r       |
  | write ptr + wfull  |------------------->| 2 FFs on rclk      |
  +--------------------+                    +--------------------+
        ^       | waddr                            | rq2_wptr
        |       v                                  v
  +--------------------+                    +--------------------+
  |     sync_r2w       |   rptr (Gray)      |    rptr_empty      |
  | 2 FFs on wclk      |<-------------------| read ptr + rempty  |
  +--------------------+                    +--------------------+
                         +--------------+          | raddr
              wdata ---->|   fifomem    |<---------+
                         | dual-port RAM|----> rdata
                         +--------------+
```

## Modules

| File            | Clock domain | Description                                                    |
|-----------------|--------------|----------------------------------------------------------------|
| `fifo1.v`       | both         | Top level: connects all modules                                |
| `fifomem.v`     | wclk (write) | Dual-port memory: synchronous write, asynchronous read         |
| `wptr_full.v`   | wclk         | Write pointer (binary + Gray) and full flag                    |
| `rptr_empty.v`  | rclk         | Read pointer (binary + Gray) and empty flag                    |
| `sync_r2w.v`    | wclk         | Synchronizes the Gray read pointer into the write domain       |
| `sync_w2r.v`    | rclk         | Synchronizes the Gray write pointer into the read domain       |

## Interface

| Signal   | Direction | Width      | Description                         |
|----------|-----------|------------|-------------------------------------|
| `wclk`   | input     | 1          | Write clock                         |
| `wrst_n` | input     | 1          | Write-domain reset, active low      |
| `winc`   | input     | 1          | Write enable                        |
| `wdata`  | input     | `DATASIZE` | Write data                          |
| `wfull`  | output    | 1          | FIFO full (write domain)            |
| `rclk`   | input     | 1          | Read clock                          |
| `rrst_n` | input     | 1          | Read-domain reset, active low       |
| `rinc`   | input     | 1          | Read enable                         |
| `rdata`  | output    | `DATASIZE` | Read data (word at the read pointer)|
| `rempty` | output    | 1          | FIFO empty (read domain)            |

## Design Details

**Why Gray code?** A binary pointer can change several bits at once (0111 → 1000 changes all four). If the other clock samples it during the change, it can capture any value. A Gray-code pointer changes only **one bit** per increment, so a synchronizer captures either the old value or the new one, never a wrong one.

**Dual pointers.** Each side keeps a binary counter (used to address the memory and to increment) and a registered Gray copy (sent to the other domain):

```
gray = (bin >> 1) ^ bin
```

**Empty** (read domain): the next Gray read pointer equals the synchronized write pointer, all bits.

```
rempty_val = (rgraynext == rq2_wptr)
```

**Full** (write domain): the next Gray write pointer equals the synchronized read pointer with the **top two bits inverted**. In reflected Gray code, the second MSB is also inverted in the second half of the count, so both top bits must differ and the rest must match.

```
wfull_val = (wgraynext == {~wq2_rptr[MSB:MSB-1], wq2_rptr[MSB-2:0]})
```

**Pessimistic flags.** Each flag is computed from a pointer that is two cycles old. The FIFO may report full or empty slightly late when it stops being full or empty, but it never reports "not full" when full, or "not empty" when empty. This is safe: it never overflows or underflows.

## Verification

Self-checking testbench with a scoreboard. Every accepted write (`winc && !wfull`) is stored in the scoreboard; every accepted read (`rinc && !rempty`) is compared with the next expected word. Clocks run at different, changing frequencies to stress the clock domain crossing.

**Test cases**

1. Reset: `wfull = 0`, `rempty = 1` during and after reset
2. Fill until full, then keep writing (overflow attempts)
3. Drain until empty, then keep reading (underflow attempts)
4. Fast writer, slow reader (10 ns / 37 ns)
5. Slow writer, fast reader (37 ns / 10 ns)
6. Nearly equal clocks (10 ns / 11 ns)
7. Reset in the middle of traffic, then random traffic again

**Result**

# == Test 1: reset ==
# [94000] ok  : wfull=0 in reset
# [94000] ok  : rempty=1 in reset
# [162000] ok  : wfull=0 after reset
# [162000] ok  : rempty=1 after reset
# == Test 2: fill until full, then keep writing ==
# [725000] ok  : wfull stays high
# [725000] ok  : holds exactly DEPTH words
# == Test 3: drain until empty, then keep reading ==
# [893000] ok  : rempty low once data arrives
# [1845000] ok  : rempty stays high
# [1845000] ok  : read count == write count
# == Test 4: fast writer, slow reader (10ns / 37ns) ==
# [22740000] ok  : all words read back
# [22740000] ok  : rempty after drain
#       wper=10.0 rper=37.0 wprob=90 rprob=90 -> 526 words moved
# == Test 5: slow writer, fast reader (37ns / 10ns) ==
# [96963000] ok  : all words read back
# [96963000] ok  : rempty after drain
#       wper=37.0 rper=10.0 wprob=90 rprob=90 -> 2354 words moved
# == Test 6: nearly equal clocks (10ns / 11ns) ==
# [117236000] ok  : all words read back
# [117236000] ok  : rempty after drain
#       wper=10.0 rper=11.0 wprob=70 rprob=70 -> 3636 words moved
# == Test 7: reset in the middle of traffic ==
# [119324000] ok  : wfull=0 in reset
# [119324000] ok  : rempty=1 in reset
# [119409000] ok  : wfull=0 after reset
# [119409000] ok  : rempty=1 after reset
# [129813000] ok  : all words read back
# [129813000] ok  : rempty after drain
#       wper=10.0 rper=17.0 wprob=60 rprob=60 -> 345 words moved
# 
# wfull cycles seen: 2232, rempty cycles seen: 5503
# *** TEST PASSED ***
# ** Note: $finish    : C:/Users/Dell/Documents/26MVD0122/simulation/modelSim/FIFO/fifo_async.v(365)
#    Time: 129812500 ps  Iteration: 1  Instance: /tb_fifo1
# 1


## Waveform

[Waveform](docs/waveform.png)

## How to Run (ModelSim / Questa)

```
cd sim
vsim -do run.do
```

Or, from the ModelSim transcript window inside the `sim/` folder:

```
do run.do
```

## Repository Structure

```
asynchronous-fifo-verilog/
├── rtl/
│   ├── fifo1.v          # Top level
│   ├── fifomem.v        # Dual-port memory
│   ├── wptr_full.v      # Write pointer + full flag
│   ├── rptr_empty.v     # Read pointer + empty flag
│   ├── sync_r2w.v       # Read-to-write synchronizer
│   └── sync_w2r.v       # Write-to-read synchronizer
├── tb/
│   └── tb_fifo1.v       # Self-checking testbench
├── sim/
│   └── run.do           # ModelSim run script
├── docs/                # Block diagram, waveform screenshots
└── README.md
```

## Reference

Clifford E. Cummings, *Simulation and Synthesis Techniques for Asynchronous FIFO Design*, SNUG San Jose 2002, Rev 1.2.

## Future Work

- Almost-full / almost-empty flags
- FIFO style #2 (asynchronous comparison of pointers)
- SystemVerilog / UVM testbench with functional coverage and assertions
- CDC checks with a lint/CDC tool
