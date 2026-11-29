module serial_to_parallel(
  input  logic    clk,
  input  logic    rst,
  input  logic    en,
  input  logic    din,
  output logic  [3:0] dout,
  output logic    valid
  );

  logic [1:0] count;
  always_ff @(posedge clk)begin
    if (rst)begin
      dout <= 4'b0;
      valid <= 1'b0;
      count <= 2'b0;
    end
    else begin
      valid <= 1'b0;

      if (en)begin
      dout <= {dout[2:0], din};
      count <= count + 1;
      if(count == 2'd3)
        valid <= 1'b1;

    end
  end

  end
  endmodule
