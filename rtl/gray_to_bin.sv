module gray_to_bin #(
    parameter int WIDTH = 4
)(
    input  logic [WIDTH-1:0] i_data_gray,
    output logic [WIDTH-1:0] o_data_bin
);

    always_comb begin
        foreach (o_data_bin[i])
            if (i == WIDTH-1)
                o_data_bin[i] = i_data_gray[i];
            else
                o_data_bin[i] = o_data_bin[i+1] ^ i_data_gray[i];
    end

endmodule: gray_to_bin
