module uart #(
    parameter integer CLOCK_HZ = 50000000,
    parameter integer BAUD_RATE = 115200,
    parameter [7:0] DATA_PORT = 8'hF0,
    parameter [7:0] STATUS_PORT = 8'hF1
) (
    input wire clk,
    input wire reset,
    input wire [7:0] bus_port,
    input wire [7:0] bus_write_data,
    output reg [7:0] bus_read_data,
    input wire bus_read,
    input wire bus_write,
    output wire bus_ready,
    input wire rx,
    output reg tx
);
    localparam integer CLKS_PER_BIT = CLOCK_HZ / BAUD_RATE;
    localparam integer RX_SYNC_LATENCY = 2;
    localparam [1:0] TX_IDLE = 2'd0;
    localparam [1:0] TX_START = 2'd1;
    localparam [1:0] TX_DATA = 2'd2;
    localparam [1:0] TX_STOP = 2'd3;
    localparam [1:0] RX_IDLE = 2'd0;
    localparam [1:0] RX_START = 2'd1;
    localparam [1:0] RX_DATA = 2'd2;
    localparam [1:0] RX_STOP = 2'd3;

    reg [1:0] tx_state;
    reg [31:0] tx_count;
    reg [2:0] tx_bit;
    reg [7:0] tx_shift;
    wire tx_ready;

    reg rx_meta;
    reg rx_sync;
    reg [1:0] rx_state;
    reg [31:0] rx_count;
    reg [2:0] rx_bit;
    reg [7:0] rx_shift;
    reg [7:0] rx_data;
    reg rx_valid;

    assign tx_ready = (tx_state == TX_IDLE);
    assign bus_ready =
        (bus_read && bus_port == DATA_PORT && rx_valid) ||
        (bus_write && bus_port == DATA_PORT && tx_ready) ||
        (bus_read && bus_port == STATUS_PORT) ||
        (bus_write && bus_port == STATUS_PORT) ||
        ((bus_read || bus_write) &&
         bus_port != DATA_PORT && bus_port != STATUS_PORT);

    always @* begin
        bus_read_data = 8'h00;
        if (bus_port == DATA_PORT)
            bus_read_data = rx_data;
        else if (bus_port == STATUS_PORT)
            bus_read_data = {6'b000000, rx_valid, tx_ready};
    end

    always @(posedge clk) begin
        if (reset) begin
            tx_state <= TX_IDLE;
            tx_count <= 32'd0;
            tx_bit <= 3'd0;
            tx_shift <= 8'h00;
            tx <= 1'b1;
        end else begin
            case (tx_state)
                TX_IDLE: begin
                    tx <= 1'b1;
                    if (bus_write && bus_ready && bus_port == DATA_PORT) begin
                        tx_shift <= bus_write_data;
                        tx_bit <= 3'd0;
                        tx <= 1'b0;
                        tx_count <= CLKS_PER_BIT - 1;
                        tx_state <= TX_START;
                    end
                end
                TX_START: begin
                    if (tx_count == 0) begin
                        tx <= tx_shift[0];
                        tx_shift <= {1'b0, tx_shift[7:1]};
                        tx_count <= CLKS_PER_BIT - 1;
                        tx_state <= TX_DATA;
                    end else begin
                        tx_count <= tx_count - 1'b1;
                    end
                end
                TX_DATA: begin
                    if (tx_count == 0) begin
                        if (tx_bit == 3'd7) begin
                            tx <= 1'b1;
                            tx_count <= CLKS_PER_BIT - 1;
                            tx_state <= TX_STOP;
                        end else begin
                            tx_bit <= tx_bit + 1'b1;
                            tx <= tx_shift[0];
                            tx_shift <= {1'b0, tx_shift[7:1]};
                            tx_count <= CLKS_PER_BIT - 1;
                        end
                    end else begin
                        tx_count <= tx_count - 1'b1;
                    end
                end
                TX_STOP: begin
                    if (tx_count == 0)
                        tx_state <= TX_IDLE;
                    else
                        tx_count <= tx_count - 1'b1;
                end
                default: tx_state <= TX_IDLE;
            endcase
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
            rx_state <= RX_IDLE;
            rx_count <= 32'd0;
            rx_bit <= 3'd0;
            rx_shift <= 8'h00;
            rx_data <= 8'h00;
            rx_valid <= 1'b0;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;

            if (bus_read && bus_ready && bus_port == DATA_PORT)
                rx_valid <= 1'b0;

            case (rx_state)
                RX_IDLE: begin
                    if (!rx_sync) begin
                        rx_count <= (CLKS_PER_BIT / 2 > RX_SYNC_LATENCY) ?
                                    (CLKS_PER_BIT / 2) -
                                    RX_SYNC_LATENCY - 1 : 0;
                        rx_state <= RX_START;
                    end
                end
                RX_START: begin
                    if (rx_count == 0) begin
                        if (!rx_sync) begin
                            rx_count <= CLKS_PER_BIT - 1;
                            rx_bit <= 3'd0;
                            rx_state <= RX_DATA;
                        end else begin
                            rx_state <= RX_IDLE;
                        end
                    end else begin
                        rx_count <= rx_count - 1'b1;
                    end
                end
                RX_DATA: begin
                    if (rx_count == 0) begin
                        rx_shift <= {rx_sync, rx_shift[7:1]};
                        rx_count <= CLKS_PER_BIT - 1;
                        if (rx_bit == 3'd7)
                            rx_state <= RX_STOP;
                        else
                            rx_bit <= rx_bit + 1'b1;
                    end else begin
                        rx_count <= rx_count - 1'b1;
                    end
                end
                RX_STOP: begin
                    if (rx_count == 0) begin
                        if (rx_sync && !rx_valid) begin
                            rx_data <= rx_shift;
                            rx_valid <= 1'b1;
                        end
                        rx_state <= RX_IDLE;
                    end else begin
                        rx_count <= rx_count - 1'b1;
                    end
                end
                default: rx_state <= RX_IDLE;
            endcase
        end
    end

    initial begin
        if (BAUD_RATE <= 0 || CLOCK_HZ < BAUD_RATE ||
            CLKS_PER_BIT < 4)
            $error("UART requires CLOCK_HZ/BAUD_RATE of at least four clocks");
    end
endmodule
