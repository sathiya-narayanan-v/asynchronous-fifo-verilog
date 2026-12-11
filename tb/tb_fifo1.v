`timescale 1ns/1ps
// tb_fifo1.v - self-checking testbench for the asynchronous FIFO
module tb_fifo1;
    parameter DATASIZE = 8;
    parameter ADDRSIZE = 4;
    localparam DEPTH = 1 << ADDRSIZE;

    // ---------------- DUT signals ----------------
    reg                 wclk = 0, rclk = 0;
    reg                 wrst_n = 0, rrst_n = 0;
    reg                 winc = 0, rinc = 0;
    reg  [DATASIZE-1:0] wdata = 0;
    wire [DATASIZE-1:0] rdata;
    wire                wfull, rempty;

    fifo1 #(DATASIZE, ADDRSIZE) dut (
        .rdata(rdata), .wfull(wfull), .rempty(rempty),
        .wdata(wdata), .winc(winc), .wclk(wclk), .wrst_n(wrst_n),
        .rinc(rinc),   .rclk(rclk), .rrst_n(rrst_n));

    // ---------------- Clocks (periods can change between phases) ----------------
    real wper = 10.0, rper = 17.0;
    always #(wper/2.0) wclk = ~wclk;
    always #(rper/2.0) rclk = ~rclk;

    // ---------------- Stimulus: random enables, driven on negedge ----------------
    integer wprob = 0, rprob = 0;           // percent chance of winc / rinc each cycle
    always @(negedge wclk) begin
        winc  <= (wprob > 0) && (({$random} % 100) < wprob);
        wdata <= $random;
    end
    always @(negedge rclk)
        rinc  <= (rprob > 0) && (({$random} % 100) < rprob);

    // ---------------- Scoreboard ----------------
    reg [DATASIZE-1:0] sb [0:255];
    integer wr_cnt = 0, rd_cnt = 0;         // accepted writes / reads
    integer errors = 0;
    integer full_cycles = 0, empty_cycles = 0;

    // A write is accepted only if winc && !wfull at the clock edge
    always @(posedge wclk) if (wrst_n) begin
        if (wfull) full_cycles = full_cycles + 1;
        if (winc && !wfull) begin
            sb[wr_cnt % 256] = wdata;
            wr_cnt = wr_cnt + 1;
            if (wr_cnt - rd_cnt > DEPTH) begin
                errors = errors + 1;
                $display("[%0t] FAIL: overflow, occupancy=%0d", $time, wr_cnt - rd_cnt);
            end
        end
    end

    // A read is accepted only if rinc && !rempty; rdata is the word at raddr
    always @(posedge rclk) if (rrst_n) begin
        if (rempty) empty_cycles = empty_cycles + 1;
        if (rinc && !rempty) begin
            if (rd_cnt >= wr_cnt) begin
                errors = errors + 1;
                $display("[%0t] FAIL: underflow (read with nothing written)", $time);
            end else begin
                if (rdata !== sb[rd_cnt % 256]) begin
                    errors = errors + 1;
                    $display("[%0t] FAIL: data mismatch idx=%0d got=%h exp=%h",
                             $time, rd_cnt, rdata, sb[rd_cnt % 256]);
                end
                rd_cnt = rd_cnt + 1;
            end
        end
    end

    // ---------------- Helper tasks ----------------
    task check;
        input        cond;
        input [255:0] msg;
        begin
            if (!cond) begin
                errors = errors + 1;
                $display("[%0t] FAIL: %0s", $time, msg);
            end else
                $display("[%0t] ok  : %0s", $time, msg);
        end
    endtask

    // Assert both resets together, check flags, release
    task do_reset;
        begin
            wprob = 0; rprob = 0;
            repeat (3) @(negedge wclk);
            wrst_n = 0; rrst_n = 0;
            repeat (3) @(posedge wclk);
            repeat (3) @(posedge rclk);
            check(wfull  === 1'b0, "wfull=0 in reset");
            check(rempty === 1'b1, "rempty=1 in reset");
            wr_cnt = 0; rd_cnt = 0;
            @(negedge wclk) wrst_n = 1;
            @(negedge rclk) rrst_n = 1;
            repeat (3) @(posedge wclk);
            repeat (3) @(posedge rclk);
            check(wfull  === 1'b0, "wfull=0 after reset");
            check(rempty === 1'b1, "rempty=1 after reset");
        end
    endtask

    // Random traffic at given clock periods, then stop writes and drain
    task run_random;
        input real    wp, rp;
        input integer wpr, rpr, ncycles;
        begin
            wper = wp; rper = rp;
            wprob = wpr; rprob = rpr;
            repeat (ncycles) @(posedge wclk);
            wprob = 0; rprob = 100;                  // stop writing, drain everything
            repeat (4) @(posedge wclk);
            wait (rd_cnt == wr_cnt);
            repeat (10) @(posedge rclk);
            rprob = 0;
            check(rd_cnt == wr_cnt, "all words read back");
            check(rempty === 1'b1,  "rempty after drain");
            $display("      wper=%0.1f rper=%0.1f wprob=%0d rprob=%0d -> %0d words moved",
                     wp, rp, wpr, rpr, wr_cnt);
        end
    endtask

    // ---------------- Main test sequence ----------------
    initial begin
        $dumpfile("tb_fifo1.vcd");
        $dumpvars(0, tb_fifo1);

        $display("== Test 1: reset ==");
        do_reset;

        $display("== Test 2: fill until full, then keep writing ==");
        wprob = 100;
        wait (wfull);
        repeat (40) @(posedge wclk);                 // writes attempted while full
        check(wfull === 1'b1,                "wfull stays high");
        check(wr_cnt - rd_cnt == DEPTH,      "holds exactly DEPTH words");
        wprob = 0;

        $display("== Test 3: drain until empty, then keep reading ==");
        repeat (10) @(posedge rclk);
        check(rempty === 1'b0, "rempty low once data arrives");
        rprob = 100;
        wait (rempty);
        repeat (40) @(posedge rclk);                 // reads attempted while empty
        check(rempty === 1'b1,   "rempty stays high");
        check(rd_cnt == wr_cnt,  "read count == write count");
        rprob = 0;

        $display("== Test 4: fast writer, slow reader (10ns / 37ns) ==");
        run_random(10.0, 37.0, 90, 90, 2000);

        $display("== Test 5: slow writer, fast reader (37ns / 10ns) ==");
        run_random(37.0, 10.0, 90, 90, 2000);

        $display("== Test 6: nearly equal clocks (10ns / 11ns) ==");
        run_random(10.0, 11.0, 70, 70, 2000);

        $display("== Test 7: reset in the middle of traffic ==");
        wper = 10.0; rper = 17.0;
        wprob = 80; rprob = 30;
        repeat (200) @(posedge wclk);
        do_reset;
        run_random(10.0, 17.0, 60, 60, 1000);

        $display("");
        $display("wfull cycles seen: %0d, rempty cycles seen: %0d", full_cycles, empty_cycles);
        if (errors == 0) $display("*** TEST PASSED ***");
        else             $display("*** TEST FAILED: %0d error(s) ***", errors);
        $finish;
    end

    // Watchdog
    initial begin
        #20_000_000;
        $display("*** TIMEOUT ***");
        $finish;
    end
endmodule