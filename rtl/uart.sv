// =============================================================================
// uart.sv  —  8N1 UART transmitter + receiver (configurable oversampling)
// -----------------------------------------------------------------------------
// Author : Efe Demir
// 8 data bits, no parity, 1 stop bit (8N1). Both modules are parameterized by
// CLKS_PER_BIT = clk frequency / baud rate. The receiver synchronizes the line
// with a 2-flop synchronizer and samples each bit at its midpoint.
// =============================================================================
`default_nettype none

// -------------------------- Transmitter --------------------------
module uart_tx #(parameter int CLKS_PER_BIT = 16) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        tx_start,   // pulse to begin sending tx_data
    input  wire [7:0]  tx_data,
    output logic       tx,         // serial line (idles high)
    output logic       tx_busy,
    output logic       tx_done     // 1-cycle pulse when a byte finishes
);
    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
    state_t state;
    logic [$clog2(CLKS_PER_BIT)-1:0] clk_cnt;
    logic [2:0] bit_idx;
    logic [7:0] shreg;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; tx <= 1'b1; tx_busy <= 1'b0; tx_done <= 1'b0;
            clk_cnt <= '0; bit_idx <= '0; shreg <= '0;
        end else begin
            tx_done <= 1'b0;
            case (state)
                IDLE: begin
                    tx <= 1'b1; tx_busy <= 1'b0; clk_cnt <= '0; bit_idx <= '0;
                    if (tx_start) begin
                        shreg <= tx_data; tx_busy <= 1'b1; state <= START;
                    end
                end
                START: begin
                    tx <= 1'b0;                                   // start bit
                    if (clk_cnt == CLKS_PER_BIT-1) begin clk_cnt <= '0; state <= DATA; end
                    else clk_cnt <= clk_cnt + 1'b1;
                end
                DATA: begin
                    tx <= shreg[bit_idx];                         // LSB first
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= '0;
                        if (bit_idx == 3'd7) begin bit_idx <= '0; state <= STOP; end
                        else bit_idx <= bit_idx + 1'b1;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                STOP: begin
                    tx <= 1'b1;                                   // stop bit
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= '0; tx_done <= 1'b1; tx_busy <= 1'b0; state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
            endcase
        end
    end
endmodule

// --------------------------- Receiver ----------------------------
module uart_rx #(parameter int CLKS_PER_BIT = 16) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        rx,         // serial line
    output logic [7:0] rx_data,
    output logic       rx_valid    // 1-cycle pulse when a byte is received
);
    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
    state_t state;
    logic [$clog2(CLKS_PER_BIT)-1:0] clk_cnt;
    logic [2:0] bit_idx;
    logic [7:0] shreg;
    logic rx_q1, rx_q2;             // 2-flop synchronizer

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin rx_q1 <= 1'b1; rx_q2 <= 1'b1; end
        else        begin rx_q1 <= rx;   rx_q2 <= rx_q1; end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE; clk_cnt <= '0; bit_idx <= '0; shreg <= '0;
            rx_data <= '0; rx_valid <= 1'b0;
        end else begin
            rx_valid <= 1'b0;
            case (state)
                IDLE: begin
                    clk_cnt <= '0; bit_idx <= '0;
                    if (rx_q2 == 1'b0) state <= START;            // falling edge -> start bit
                end
                START: begin
                    if (clk_cnt == (CLKS_PER_BIT/2)-1) begin
                        if (rx_q2 == 1'b0) begin clk_cnt <= '0; state <= DATA; end  // confirm at mid-bit
                        else state <= IDLE;                       // false start, glitch
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                DATA: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= '0;
                        shreg[bit_idx] <= rx_q2;                  // sample at mid-bit, LSB first
                        if (bit_idx == 3'd7) begin bit_idx <= '0; state <= STOP; end
                        else bit_idx <= bit_idx + 1'b1;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
                STOP: begin
                    if (clk_cnt == CLKS_PER_BIT-1) begin
                        clk_cnt <= '0; rx_data <= shreg; rx_valid <= 1'b1; state <= IDLE;
                    end else clk_cnt <= clk_cnt + 1'b1;
                end
            endcase
        end
    end
endmodule

`default_nettype wire
