module bin_to_gray #(
    parameter int WIDTH = 4
)(
    input  logic [WIDTH-1:0] i_data_bin,
    output logic [WIDTH-1:0] o_data_gray
);

    always_comb begin
        foreach (o_data_gray[i])
            if (i == WIDTH-1)
                o_data_gray[i] = i_data_bin[i];
            else
                o_data_gray[i] = i_data_bin[i] ^ i_data_bin[i+1];
    end

endmodule: bin_to_gray
