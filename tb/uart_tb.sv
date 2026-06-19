// =============================================================================
// uart_tb.sv  —  self-checking loopback testbench (TX -> RX)
//   iverilog -g2012 -o sim.out rtl/uart.sv tb/uart_tb.sv && vvp sim.out
// =============================================================================
`timescale 1ns/1ps
`default_nettype none

module uart_tb;
    localparam int CPB = 16;

    logic       clk = 1'b0;
    logic       rst_n;
    logic       tx_start;
    logic [7:0] tx_data;
    logic       tx, tx_busy, tx_done;
    logic [7:0] rx_data;
    logic       rx_valid;

    int errors = 0, checks = 0;

    uart_tx #(.CLKS_PER_BIT(CPB)) u_tx (
        .clk, .rst_n, .tx_start, .tx_data, .tx, .tx_busy, .tx_done);
    uart_rx #(.CLKS_PER_BIT(CPB)) u_rx (
        .clk, .rst_n, .rx(tx), .rx_data, .rx_valid);   // loopback: TX drives RX

    always #5 clk = ~clk;

    task automatic send_check(input [7:0] b);
        checks++;
        @(posedge clk); tx_start <= 1'b1; tx_data <= b;
        @(posedge clk); tx_start <= 1'b0;
        wait (rx_valid == 1'b1); #1;
        if (rx_data === b)
            $display("[ pass] sent 0x%02h  received 0x%02h", b, rx_data);
        else begin
            errors++;
            $display("[FAIL ] sent 0x%02h  received 0x%02h", b, rx_data);
        end
        wait (tx_busy == 1'b0);
        repeat (CPB) @(posedge clk);     // inter-byte gap
    endtask

    initial begin
        $dumpfile("uart.vcd"); $dumpvars(0, uart_tb);
        tx_start = 0; tx_data = 0; rst_n = 0;
        repeat (4) @(posedge clk); rst_n = 1; repeat (2) @(posedge clk);

        send_check(8'h55);
        send_check(8'hA3);
        send_check(8'h00);
        send_check(8'hFF);
        send_check(8'h5A);
        send_check(8'h81);

        $display("\n==== %0d checks, %0d failure(s) ====", checks, errors);
        if (errors == 0) $display(">>> ALL TESTS PASSED <<<");
        else             $display(">>> %0d TEST(S) FAILED <<<", errors);
        $finish;
    end
endmodule

`default_nettype wire
