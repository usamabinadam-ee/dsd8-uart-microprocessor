module io_bus (
    input wire [7:0] cpu_port,
    input wire [7:0] cpu_write_data,
    output wire [7:0] cpu_read_data,
    input wire cpu_read,
    input wire cpu_write,
    input wire peripheral_ready,
    input wire [7:0] peripheral_read_data,
    output wire [7:0] peripheral_port,
    output wire [7:0] peripheral_write_data,
    output wire peripheral_read,
    output wire peripheral_write,
    output wire cpu_ready
);
    assign peripheral_port = cpu_port;
    assign peripheral_write_data = cpu_write_data;
    assign peripheral_read = cpu_read;
    assign peripheral_write = cpu_write;
    assign cpu_read_data = peripheral_read_data;
    assign cpu_ready = peripheral_ready;
endmodule
