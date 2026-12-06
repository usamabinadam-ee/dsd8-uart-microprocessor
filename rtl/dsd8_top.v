module dsd8_top #(
    parameter IMEM_FILE = "program.hex",
    parameter integer CLOCK_HZ = 50000000,
    parameter integer BAUD_RATE = 115200,
    parameter [7:0] UART_DATA_PORT = 8'hF0,
    parameter [7:0] UART_STATUS_PORT = 8'hF1
) (
    input wire clk,
    input wire reset,
    input wire uart_rx,
    output wire uart_tx,
    input wire [7:0] peripheral_read_data,
    input wire peripheral_ready,
    output wire [7:0] peripheral_port,
    output wire [7:0] peripheral_write_data,
    output wire peripheral_read,
    output wire peripheral_write,
    output wire halted
);
    wire [7:0] io_port;
    wire [7:0] io_wdata;
    wire [7:0] io_rdata;
    wire io_rd;
    wire io_wr;
    wire io_ready;
    wire [7:0] uart_rdata;
    wire uart_ready;
    wire uart_read;
    wire uart_write;
    wire uart_selected;

    assign uart_selected = io_port == UART_DATA_PORT ||
                           io_port == UART_STATUS_PORT;
    assign uart_read = io_rd && uart_selected;
    assign uart_write = io_wr && uart_selected;
    assign io_rdata = uart_selected ? uart_rdata : peripheral_read_data;
    assign io_ready = uart_selected ? uart_ready : peripheral_ready;
    assign peripheral_port = io_port;
    assign peripheral_write_data = io_wdata;
    assign peripheral_read = io_rd && !uart_selected;
    assign peripheral_write = io_wr && !uart_selected;

    uart #(
        .CLOCK_HZ(CLOCK_HZ), .BAUD_RATE(BAUD_RATE),
        .DATA_PORT(UART_DATA_PORT), .STATUS_PORT(UART_STATUS_PORT)
    ) uart_peripheral (
        .clk(clk), .reset(reset), .bus_port(io_port),
        .bus_write_data(io_wdata), .bus_read_data(uart_rdata),
        .bus_read(uart_read), .bus_write(uart_write),
        .bus_ready(uart_ready), .rx(uart_rx), .tx(uart_tx)
    );

    dsd8_cpu #(.IMEM_FILE(IMEM_FILE)) cpu (
        .clk(clk), .reset(reset), .io_port(io_port), .io_wdata(io_wdata),
        .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr),
        .io_ready(io_ready), .halted(halted), .retire_valid(),
        .retire_pc(), .retire_ir(), .retire_rf_we(), .retire_rf_addr(),
        .retire_rf_data(), .retire_mem_we(), .retire_mem_addr(),
        .retire_mem_data(), .retire_flags()
    );
endmodule
