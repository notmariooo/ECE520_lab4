`timescale 1 ns / 1 ps

	module sc_fifo_axi_v1_0_S00_AXI #
	(
		// Users to add parameters here
		parameter integer FIFO_WIDTH = 16,
		parameter integer FIFO_DEPTH = 32,
		parameter integer ALMOST_EMPTY_THRESHOLD = 1,
		parameter integer ALMOST_FULL_THRESHOLD = 31,
		parameter integer READ_LATENCY = 1,
		// User parameters ends

		parameter integer C_S_AXI_DATA_WIDTH	= 32,
		parameter integer C_S_AXI_ADDR_WIDTH	= 6
	)
	(
		input wire  S_AXI_ACLK,
		input wire  S_AXI_ARESETN,
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_AWADDR,
		input wire [2 : 0] S_AXI_AWPROT,
		input wire  S_AXI_AWVALID,
		output wire  S_AXI_AWREADY,
		input wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_WDATA,
		input wire [(C_S_AXI_DATA_WIDTH/8)-1 : 0] S_AXI_WSTRB,
		input wire  S_AXI_WVALID,
		output wire  S_AXI_WREADY,
		output wire [1 : 0] S_AXI_BRESP,
		output wire  S_AXI_BVALID,
		input wire  S_AXI_BREADY,
		input wire [C_S_AXI_ADDR_WIDTH-1 : 0] S_AXI_ARADDR,
		input wire [2 : 0] S_AXI_ARPROT,
		input wire  S_AXI_ARVALID,
		output wire  S_AXI_ARREADY,
		output wire [C_S_AXI_DATA_WIDTH-1 : 0] S_AXI_RDATA,
		output wire [1 : 0] S_AXI_RRESP,
		output wire  S_AXI_RVALID,
		input wire  S_AXI_RREADY
	);

	// AXI4LITE signals
	reg [C_S_AXI_ADDR_WIDTH-1 : 0] 	axi_awaddr;
	reg  	axi_awready;
	reg  	axi_wready;
	reg [1 : 0] 	axi_bresp;
	reg  	axi_bvalid;
	reg [C_S_AXI_ADDR_WIDTH-1 : 0] 	axi_araddr;
	reg  	axi_arready;
	reg [C_S_AXI_DATA_WIDTH-1 : 0] 	axi_rdata;
	reg [1 : 0] 	axi_rresp;
	reg  	axi_rvalid;

	localparam integer ADDR_LSB = (C_S_AXI_DATA_WIDTH/32) + 1;
	localparam integer OPT_MEM_ADDR_BITS = 3;

	wire	 slv_reg_rden;
	wire	 slv_reg_wren;
	reg [C_S_AXI_DATA_WIDTH-1:0]	 reg_data_out;
	reg	 aw_en;

	// FIFO signals
	localparam integer COUNT_WIDTH = $clog2(FIFO_DEPTH + 1);

	reg fifo_rst_pulse;
	reg fifo_wr_pulse;
	reg fifo_rd_pulse;
	reg [FIFO_WIDTH-1:0] fifo_din;

	wire fifo_srst;
	wire [FIFO_WIDTH-1:0] fifo_dout;
	wire fifo_valid;
	wire fifo_full;
	wire fifo_almost_full;
	wire fifo_almost_empty;
	wire fifo_empty;
	wire [COUNT_WIDTH-1:0] fifo_count;

	reg [FIFO_WIDTH-1:0] rd_data_reg;
	reg rd_valid;

	// I/O Connections assignments
	assign S_AXI_AWREADY	= axi_awready;
	assign S_AXI_WREADY	= axi_wready;
	assign S_AXI_BRESP	= axi_bresp;
	assign S_AXI_BVALID	= axi_bvalid;
	assign S_AXI_ARREADY	= axi_arready;
	assign S_AXI_RDATA	= axi_rdata;
	assign S_AXI_RRESP	= axi_rresp;
	assign S_AXI_RVALID	= axi_rvalid;

	// Implement axi_awready generation
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_awready <= 1'b0;
	      aw_en <= 1'b1;
	    end
	  else
	    begin
	      if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en)
	        begin
	          axi_awready <= 1'b1;
	          aw_en <= 1'b0;
	        end
	        else if (S_AXI_BREADY && axi_bvalid)
	            begin
	              aw_en <= 1'b1;
	              axi_awready <= 1'b0;
	            end
	      else
	        begin
	          axi_awready <= 1'b0;
	        end
	    end
	end

	// Implement axi_awaddr latching
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_awaddr <= 0;
	    end
	  else
	    begin
	      if (~axi_awready && S_AXI_AWVALID && S_AXI_WVALID && aw_en)
	        begin
	          axi_awaddr <= S_AXI_AWADDR;
	        end
	    end
	end

	// Implement axi_wready generation
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_wready <= 1'b0;
	    end
	  else
	    begin
	      if (~axi_wready && S_AXI_WVALID && S_AXI_AWVALID && aw_en )
	        begin
	          axi_wready <= 1'b1;
	        end
	      else
	        begin
	          axi_wready <= 1'b0;
	        end
	    end
	end

	assign slv_reg_wren = axi_wready && S_AXI_WVALID && axi_awready && S_AXI_AWVALID;

	// Write logic: each write-only register makes a 1 clock pulse
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      fifo_rst_pulse <= 0;
	      fifo_wr_pulse <= 0;
	      fifo_rd_pulse <= 0;
	      fifo_din <= 0;
	    end
	  else begin
	    // pulses go back to 0 on the next clock
	    fifo_rst_pulse <= 0;
	    fifo_wr_pulse <= 0;
	    fifo_rd_pulse <= 0;

	    if (slv_reg_wren)
	      begin
	        case ( axi_awaddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB] )
	          4'h1: begin // FIFO_RST_REG
	            if (S_AXI_WDATA[0])
	              fifo_rst_pulse <= 1;
	          end
	          4'h2: begin // WR_DATA_REG
	            fifo_din <= S_AXI_WDATA[FIFO_WIDTH-1:0];
	            fifo_wr_pulse <= 1;
	          end
	          4'h3: begin // RD_REQ_REG
	            if (S_AXI_WDATA[0])
	              fifo_rd_pulse <= 1;
	          end
	          default: ; // read-only registers, writes are ignored
	        endcase
	      end
	  end
	end

	// Implement write response logic generation
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_bvalid  <= 0;
	      axi_bresp   <= 2'b0;
	    end
	  else
	    begin
	      if (axi_awready && S_AXI_AWVALID && ~axi_bvalid && axi_wready && S_AXI_WVALID)
	        begin
	          axi_bvalid <= 1'b1;
	          axi_bresp  <= 2'b0;
	        end
	      else
	        begin
	          if (S_AXI_BREADY && axi_bvalid)
	            begin
	              axi_bvalid <= 1'b0;
	            end
	        end
	    end
	end

	// Implement axi_arready generation
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_arready <= 1'b0;
	      axi_araddr  <= 32'b0;
	    end
	  else
	    begin
	      if (~axi_arready && S_AXI_ARVALID)
	        begin
	          axi_arready <= 1'b1;
	          axi_araddr  <= S_AXI_ARADDR;
	        end
	      else
	        begin
	          axi_arready <= 1'b0;
	        end
	    end
	end

	// Implement axi_arvalid generation
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_rvalid <= 0;
	      axi_rresp  <= 0;
	    end
	  else
	    begin
	      if (axi_arready && S_AXI_ARVALID && ~axi_rvalid)
	        begin
	          axi_rvalid <= 1'b1;
	          axi_rresp  <= 2'b0;
	        end
	      else if (axi_rvalid && S_AXI_RREADY)
	        begin
	          axi_rvalid <= 1'b0;
	        end
	    end
	end

	assign slv_reg_rden = axi_arready & S_AXI_ARVALID & ~axi_rvalid;

	// Read mux
	always @(*)
	begin
	  reg_data_out = 0;
	  case ( axi_araddr[ADDR_LSB+OPT_MEM_ADDR_BITS:ADDR_LSB] )
	    4'h0 : reg_data_out = 32'h52000004;                                  // FPGA_REV_REG
	    4'h4 : reg_data_out[FIFO_WIDTH-1:0] = rd_data_reg;                   // RD_DATA_REG
	    4'h5 : reg_data_out[4:0] = {rd_valid, fifo_almost_full,
	                                fifo_almost_empty, fifo_full, fifo_empty}; // STATUS_REG
	    4'h6 : reg_data_out[COUNT_WIDTH-1:0] = fifo_count;                   // DATA_COUNT_REG
	    4'h7 : reg_data_out = {4'b0, READ_LATENCY[3:0], FIFO_DEPTH[15:0], FIFO_WIDTH[7:0]};  // CONFIG_REG
	    4'h8 : reg_data_out = {ALMOST_FULL_THRESHOLD[15:0], ALMOST_EMPTY_THRESHOLD[15:0]}; // THRESHOLD_REG
	    default : reg_data_out = 0; // write-only and reserved registers read as 0
	  endcase
	end

	// Output register or memory read data
	always @( posedge S_AXI_ACLK )
	begin
	  if ( S_AXI_ARESETN == 1'b0 )
	    begin
	      axi_rdata  <= 0;
	    end
	  else
	    begin
	      if (slv_reg_rden)
	        begin
	          axi_rdata <= reg_data_out;
	        end
	    end
	end

	// Add user logic here

	// AXI reset is active low, FIFO reset is active high
	assign fifo_srst = ~S_AXI_ARESETN | fifo_rst_pulse;

	// Save the word when the FIFO outputs it and set RD_VALID.
	// A new read request clears RD_VALID.
	always @(posedge S_AXI_ACLK) begin
	  if (fifo_srst) begin
	    rd_data_reg <= 0;
	    rd_valid <= 0;
	  end
	  else begin
	    if (fifo_valid)
	      rd_data_reg <= fifo_dout;

	    if (fifo_rd_pulse)
	      rd_valid <= 0;
	    else if (fifo_valid)
	      rd_valid <= 1;
	  end
	end

	sc_fifo #(
	  .WIDTH(FIFO_WIDTH),
	  .DEPTH(FIFO_DEPTH),
	  .ALMOST_EMPTY_THRESHOLD(ALMOST_EMPTY_THRESHOLD),
	  .ALMOST_FULL_THRESHOLD(ALMOST_FULL_THRESHOLD),
	  .READ_LATENCY(READ_LATENCY)
	) fifo_inst (
	  .clk(S_AXI_ACLK),
	  .srst(fifo_srst),
	  .write_enable(fifo_wr_pulse),
	  .data_in(fifo_din),
	  .read_enable(fifo_rd_pulse),
	  .data_out(fifo_dout),
	  .valid(fifo_valid),
	  .full(fifo_full),
	  .almost_full(fifo_almost_full),
	  .almost_empty(fifo_almost_empty),
	  .empty(fifo_empty),
	  .data_count(fifo_count)
	);

	// User logic ends

	endmodule
