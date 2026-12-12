module cdc_sync_flops #(
    parameter int STAGES = 2
)(
    input  logic i_dst_clk,
    input  logic i_dst_rst_n,
    input  logic i_in,

    output logic o_out
);

    // FPGA synthesis directive
    // (* ASYNC_REG = "TRUE" *)
    logic syncs [STAGES];

    // --------
    //  SEQ
    // --------
    always_ff @(posedge i_dst_clk, negedge i_dst_rst_n)
        if (!i_dst_rst_n)
            foreach (syncs[i])
                syncs[i] <= 0;

        else foreach (syncs[i])
            if (i == 0) syncs[i] <= i_in;
            else        syncs[i] <= syncs[i-1];

    // --------
    //  CL
    // --------
    always_comb
        o_out = syncs[STAGES-1];

endmodule: cdc_sync_flops
