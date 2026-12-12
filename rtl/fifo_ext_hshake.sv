module fifo_ext_hshake #(
    parameter int unsigned DWIDTH = 8, DEPTH = 8
)(
    fifo_ext_hshake_if.DUT fifo_if
);
    timeunit 1ns / 1ps;

    localparam int unsigned PTR_WIDTH = $clog2(DEPTH);

    // ---------------------
    //  Buff
    // ---------------------
    logic [DWIDTH-1:0] buff [DEPTH];

    // ---------------------
    //  Pointers
    // ---------------------
    logic [PTR_WIDTH:0] wr_ptr;
    logic [PTR_WIDTH:0] rd_ptr;

    // ---------------------
    //  Full/Empty flags
    // ---------------------
    logic same_addr, same_msb;

    // ---------------------
    //  SEQ
    // ---------------------
    always_ff @(posedge fifo_if.clk, negedge fifo_if.rst_n) begin: seq
        if (!fifo_if.rst_n)
            { wr_ptr, rd_ptr, fifo_if.d_out } <= '0;

        else begin
            if (fifo_if.w_en && !fifo_if.full) begin: enqueue
                buff[wr_ptr[PTR_WIDTH-1:0]] <= fifo_if.d_in;
                wr_ptr                   <= wr_ptr + 1;
            end: enqueue

            if (fifo_if.r_en && !fifo_if.empty) begin: dequeue
                fifo_if.d_out <= buff[rd_ptr[PTR_WIDTH-1:0]];
                rd_ptr        <= rd_ptr + 1;
            end: dequeue
        end

    end: seq

    // ---------------------
    //  COMB
    // ---------------------
    always_comb begin: pointer_cmp
        same_addr = ( wr_ptr[PTR_WIDTH-1:0] == rd_ptr[PTR_WIDTH-1:0] );
        same_msb  = ( wr_ptr[PTR_WIDTH] == rd_ptr[PTR_WIDTH] );
    end: pointer_cmp

    always_comb begin: flags
        fifo_if.full  = 0;
        fifo_if.empty = 0;

        if (same_addr) begin
            if (same_msb)   fifo_if.empty = 1;
            else            fifo_if.full  = 1;
        end
    end: flags

endmodule: fifo_ext_hshake
