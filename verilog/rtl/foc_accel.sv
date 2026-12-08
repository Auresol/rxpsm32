`default_nettype none

// hw-proj: GENERATE HEADER BEGIN
module foc_accel (
    // Port list: hw-proj rewrites it on every run from the YAML (edit the spec, not this list)
    // APB slave interface (APB4 byte strobes: psel per slave from the bridge; no pprot) bus interface
    input  wire clk,
    input  wire rst_n,
    input  wire [31:0] paddr,
    input  wire psel,
    input  wire penable,
    input  wire pwrite,
    input  wire [31:0] pwdata,
    input  wire [3:0] pstrb,
    output wire [31:0] prdata,
    output wire pready,
    output wire pslverr
);
// hw-proj: GENERATE HEADER END

// hw-proj: GENERATE BEGIN

    // Signals shared by the parts below
    // Bus stage
    wire        bus_wr;        // write strobe, valid with bus_wdata
    wire        bus_rd;        // read strobe
    wire [11:0] bus_addr;      // register address of the data phase (the byte lane is 0)
    wire [1:0]  bus_op;        // window of the data phase: 0 plain, 1 XOR, 2 SET, 3 CLR
    wire [31:0] bus_wdata;     // write data
    reg  [31:0] bus_rdata;     // read data, driven by the read mux
    wire        bus_verb_err;  // a write through an alias verb with a 1 for a field that has no flop: answered ERROR, nothing is written
    wire        bus_miss;      // a transfer at an offset no register is at: answered ERROR
    wire        bus_refused;   // a write the zone refuses whole (ERROR; no strobe, no field changes, no stall): a verb, a narrow write, a gate then: error, an error line

    // Strobes: which register the bus writes or reads
    wire wen_ctrl;     // write enable of CTRL
    wire wen_cmd;      // write enable of CMD
    wire wen_angle;    // write enable of ANGLE
    wire wen_x;        // write enable of X
    wire wen_y;        // write enable of Y
    wire wen_id_ref;   // write enable of ID_REF
    wire wen_iq_ref;   // write enable of IQ_REF
    wire wen_kp;       // write enable of KP
    wire wen_ki;       // write enable of KI
    wire wen_vlim;     // write enable of VLIM
    wire wen_inv_vdc;  // write enable of INV_VDC
    wire wen_id_acc;   // write enable of ID_ACC
    wire wen_iq_acc;   // write enable of IQ_ACC

    // Register field wires: read them in your logic, drive the ones marked
    wire        ctrl_en;            // CTRL.EN [0:0] rw
    wire        cmd_start;          // CMD.START [0:0] wf, strobe wen_cmd
    wire [1:0]  cmd_op;             // CMD.OP [2:1] wf, strobe wen_cmd
    wire        status_busy;        // STATUS.BUSY [0:0] ro, drive it in your logic
    wire        status_done;        // STATUS.DONE [1:1] ro, drive it in your logic
    wire [31:0] angle_value;        // ANGLE.VALUE [31:0] rw
    wire [31:0] x_value;            // X.VALUE [31:0] rw
    wire [31:0] y_value;            // Y.VALUE [31:0] rw
    wire [31:0] id_ref_value;       // ID_REF.VALUE [31:0] rw
    wire [31:0] iq_ref_value;       // IQ_REF.VALUE [31:0] rw
    wire [31:0] kp_value;           // KP.VALUE [31:0] rw
    wire [31:0] ki_value;           // KI.VALUE [31:0] rw
    wire [31:0] vlim_value;         // VLIM.VALUE [31:0] rw
    wire [31:0] inv_vdc_value;      // INV_VDC.VALUE [31:0] rw
    wire [31:0] id_acc_value;       // ID_ACC.VALUE [31:0] rw
    wire [31:0] iq_acc_value;       // IQ_ACC.VALUE [31:0] rw
    wire [31:0] out0_value;         // OUT0.VALUE [31:0] ro, drive it in your logic
    wire [31:0] out1_value;         // OUT1.VALUE [31:0] ro, drive it in your logic
    wire [31:0] out2_value;         // OUT2.VALUE [31:0] ro, drive it in your logic
    wire [31:0] next_id_acc_value;  // NEXT_ID_ACC.VALUE [31:0] ro, drive it in your logic
    wire [31:0] next_iq_acc_value;  // NEXT_IQ_ACC.VALUE [31:0] ro, drive it in your logic

    // Field flops
    reg         reg_ctrl_en;
    reg  [31:0] reg_angle_value;
    reg  [31:0] reg_x_value;
    reg  [31:0] reg_y_value;
    reg  [31:0] reg_id_ref_value;
    reg  [31:0] reg_iq_ref_value;
    reg  [31:0] reg_kp_value;
    reg  [31:0] reg_ki_value;
    reg  [31:0] reg_vlim_value;
    reg  [31:0] reg_inv_vdc_value;
    reg  [31:0] reg_id_acc_value;
    reg  [31:0] reg_iq_acc_value;

    // APB strobes, address and write data; the answer on the bus
    assign bus_wr    = psel & penable &  pwrite & ~bus_refused;
    assign bus_rd    = psel & penable & ~pwrite;
    assign bus_addr  = {paddr[11:2], 2'b0};
    assign bus_op    = paddr[13:12];
    assign bus_wdata = (pstrb == 4'hF) ? pwdata :
          (pstrb[1:0] == 2'b11 || pstrb[3:2] == 2'b11) ? {2{pstrb[0] ? pwdata[15:0] : pwdata[31:16]}} :
          {4{pstrb[0] ? pwdata[7:0] : pstrb[1] ? pwdata[15:8] : pstrb[2] ? pwdata[23:16] : pwdata[31:24]}};
    // alias verbs: a write through a window or an alias register with a 1 for a field that has no flop (wf, rf, ext) is answered ERROR and writes nothing
    assign bus_verb_err = (psel & penable &  pwrite)
          && ((((bus_op != 2'd0 && (bus_addr == 12'h004))) && (bus_wdata & 32'h7) != 32'd0));
    // refuse, then stall, then land: a write that answers ERROR changes nothing in its register (no field, no strobe), and a refused write never waits
    assign bus_refused = bus_miss
          | bus_verb_err;
    assign prdata  = bus_rdata;
    // an offset no register is at: the stage answers ERROR
    assign bus_miss = (bus_rd | (psel & penable &  pwrite))
          && !(bus_addr == 12'h000
               || bus_addr == 12'h004
               || bus_addr == 12'h008
               || bus_addr == 12'h00C
               || bus_addr == 12'h010
               || bus_addr == 12'h014
               || bus_addr == 12'h018
               || bus_addr == 12'h01C
               || bus_addr == 12'h020
               || bus_addr == 12'h024
               || bus_addr == 12'h028
               || bus_addr == 12'h02C
               || bus_addr == 12'h030
               || bus_addr == 12'h034
               || bus_addr == 12'h038
               || bus_addr == 12'h03C
               || bus_addr == 12'h040
               || bus_addr == 12'h044
               || bus_addr == 12'h048);
    assign pready  = 1'b1;   // no wait states
    assign pslverr = bus_refused;   // ERROR: a refused write (bus_refused: an offset no register is at, a narrow write, an alias verb with a 1 for a field with no flop, a gate then: error or an error line of the register), which changes nothing

    // Which register is being written or read
    // write enable per register
    assign wen_ctrl = bus_wr && (bus_addr == 12'h000);
    assign wen_cmd = bus_wr && (bus_op == 2'd0) && (bus_addr == 12'h004);
    assign wen_angle = bus_wr && (bus_addr == 12'h00C);
    assign wen_x = bus_wr && (bus_addr == 12'h010);
    assign wen_y = bus_wr && (bus_addr == 12'h014);
    assign wen_id_ref = bus_wr && (bus_addr == 12'h018);
    assign wen_iq_ref = bus_wr && (bus_addr == 12'h01C);
    assign wen_kp = bus_wr && (bus_addr == 12'h020);
    assign wen_ki = bus_wr && (bus_addr == 12'h024);
    assign wen_vlim = bus_wr && (bus_addr == 12'h028);
    assign wen_inv_vdc = bus_wr && (bus_addr == 12'h02C);
    assign wen_id_acc = bus_wr && (bus_addr == 12'h030);
    assign wen_iq_acc = bus_wr && (bus_addr == 12'h034);

    // Field flops: reset, hardware, bus writes
    // rw and wo fields, and the ro fields only hardware writes: reset, hardware tiers, writes from the bus, alias effects
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            reg_ctrl_en <= 1'b0;
            reg_angle_value <= 32'h00000000;
            reg_x_value <= 32'h00000000;
            reg_y_value <= 32'h00000000;
            reg_id_ref_value <= 32'h00000000;
            reg_iq_ref_value <= 32'h00000000;
            reg_kp_value <= 32'h00000000;
            reg_ki_value <= 32'h00000000;
            reg_vlim_value <= 32'h00000000;
            reg_inv_vdc_value <= 32'h00000000;
            reg_id_acc_value <= 32'h00000000;
            reg_iq_acc_value <= 32'h00000000;
        end else begin
            if (wen_ctrl) reg_ctrl_en <= (bus_op == 2'd0) ? bus_wdata[0:0] :
                                         (bus_op == 2'd1) ? reg_ctrl_en ^ bus_wdata[0:0] :
                                         (bus_op == 2'd2) ? reg_ctrl_en | bus_wdata[0:0] :
                                                            reg_ctrl_en & ~bus_wdata[0:0];
            if (wen_angle) reg_angle_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                              (bus_op == 2'd1) ? reg_angle_value ^ bus_wdata[31:0] :
                                              (bus_op == 2'd2) ? reg_angle_value | bus_wdata[31:0] :
                                                                 reg_angle_value & ~bus_wdata[31:0];
            if (wen_x) reg_x_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                      (bus_op == 2'd1) ? reg_x_value ^ bus_wdata[31:0] :
                                      (bus_op == 2'd2) ? reg_x_value | bus_wdata[31:0] :
                                                         reg_x_value & ~bus_wdata[31:0];
            if (wen_y) reg_y_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                      (bus_op == 2'd1) ? reg_y_value ^ bus_wdata[31:0] :
                                      (bus_op == 2'd2) ? reg_y_value | bus_wdata[31:0] :
                                                         reg_y_value & ~bus_wdata[31:0];
            if (wen_id_ref) reg_id_ref_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                                (bus_op == 2'd1) ? reg_id_ref_value ^ bus_wdata[31:0] :
                                                (bus_op == 2'd2) ? reg_id_ref_value | bus_wdata[31:0] :
                                                                   reg_id_ref_value & ~bus_wdata[31:0];
            if (wen_iq_ref) reg_iq_ref_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                                (bus_op == 2'd1) ? reg_iq_ref_value ^ bus_wdata[31:0] :
                                                (bus_op == 2'd2) ? reg_iq_ref_value | bus_wdata[31:0] :
                                                                   reg_iq_ref_value & ~bus_wdata[31:0];
            if (wen_kp) reg_kp_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                        (bus_op == 2'd1) ? reg_kp_value ^ bus_wdata[31:0] :
                                        (bus_op == 2'd2) ? reg_kp_value | bus_wdata[31:0] :
                                                           reg_kp_value & ~bus_wdata[31:0];
            if (wen_ki) reg_ki_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                        (bus_op == 2'd1) ? reg_ki_value ^ bus_wdata[31:0] :
                                        (bus_op == 2'd2) ? reg_ki_value | bus_wdata[31:0] :
                                                           reg_ki_value & ~bus_wdata[31:0];
            if (wen_vlim) reg_vlim_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                            (bus_op == 2'd1) ? reg_vlim_value ^ bus_wdata[31:0] :
                                            (bus_op == 2'd2) ? reg_vlim_value | bus_wdata[31:0] :
                                                               reg_vlim_value & ~bus_wdata[31:0];
            if (wen_inv_vdc) reg_inv_vdc_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                                  (bus_op == 2'd1) ? reg_inv_vdc_value ^ bus_wdata[31:0] :
                                                  (bus_op == 2'd2) ? reg_inv_vdc_value | bus_wdata[31:0] :
                                                                     reg_inv_vdc_value & ~bus_wdata[31:0];
            if (wen_id_acc) reg_id_acc_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                                (bus_op == 2'd1) ? reg_id_acc_value ^ bus_wdata[31:0] :
                                                (bus_op == 2'd2) ? reg_id_acc_value | bus_wdata[31:0] :
                                                                   reg_id_acc_value & ~bus_wdata[31:0];
            if (wen_iq_acc) reg_iq_acc_value <= (bus_op == 2'd0) ? bus_wdata[31:0] :
                                                (bus_op == 2'd1) ? reg_iq_acc_value ^ bus_wdata[31:0] :
                                                (bus_op == 2'd2) ? reg_iq_acc_value | bus_wdata[31:0] :
                                                                   reg_iq_acc_value & ~bus_wdata[31:0];
        end
    end

    // Fields connected to their flops, the write data and the module ports
    assign ctrl_en = reg_ctrl_en;
    assign angle_value = reg_angle_value;
    assign x_value = reg_x_value;
    assign y_value = reg_y_value;
    assign id_ref_value = reg_id_ref_value;
    assign iq_ref_value = reg_iq_ref_value;
    assign kp_value = reg_kp_value;
    assign ki_value = reg_ki_value;
    assign vlim_value = reg_vlim_value;
    assign inv_vdc_value = reg_inv_vdc_value;
    assign id_acc_value = reg_id_acc_value;
    assign iq_acc_value = reg_iq_acc_value;

    assign cmd_start = bus_wdata[0:0];
    assign cmd_op = bus_wdata[2:1];

    // Read mux: bus_rdata by register address
    always_comb begin
        bus_rdata = 32'h0;
        if (bus_rd) begin
            case (bus_addr)
                12'h000: begin
                    bus_rdata[0:0] = ctrl_en;
                end
                12'h004: begin
                    // no readable fields
                end
                12'h008: begin
                    bus_rdata[0:0] = status_busy;
                    bus_rdata[1:1] = status_done;
                end
                12'h00C: begin
                    bus_rdata[31:0] = angle_value;
                end
                12'h010: begin
                    bus_rdata[31:0] = x_value;
                end
                12'h014: begin
                    bus_rdata[31:0] = y_value;
                end
                12'h018: begin
                    bus_rdata[31:0] = id_ref_value;
                end
                12'h01C: begin
                    bus_rdata[31:0] = iq_ref_value;
                end
                12'h020: begin
                    bus_rdata[31:0] = kp_value;
                end
                12'h024: begin
                    bus_rdata[31:0] = ki_value;
                end
                12'h028: begin
                    bus_rdata[31:0] = vlim_value;
                end
                12'h02C: begin
                    bus_rdata[31:0] = inv_vdc_value;
                end
                12'h030: begin
                    bus_rdata[31:0] = id_acc_value;
                end
                12'h034: begin
                    bus_rdata[31:0] = iq_acc_value;
                end
                12'h038: begin
                    bus_rdata[31:0] = out0_value;
                end
                12'h03C: begin
                    bus_rdata[31:0] = out1_value;
                end
                12'h040: begin
                    bus_rdata[31:0] = out2_value;
                end
                12'h044: begin
                    bus_rdata[31:0] = next_id_acc_value;
                end
                12'h048: begin
                    bus_rdata[31:0] = next_iq_acc_value;
                end
                default: ;
            endcase
        end
    end

    // Bus signals nothing in this zone reads, read here on purpose
    wire _unused = &{1'b0, paddr[31:14], paddr[1:0]};

// hw-proj: GENERATE END
    localparam [1:0] OP_SINCOS = 0, OP_VECTOR = 1, OP_FOC = 2;
    localparam signed [31:0] INV_GAIN = 32'sd39797;
    localparam signed [31:0] INV_SQRT3 = 32'sd37837;
    localparam signed [31:0] SQRT3_OVER_2 = 32'sd56756;
    localparam signed [41:0] CORDIC_UNIT = 42'sd10188014; // 2^24 / CORDIC gain

    typedef enum logic [4:0] {
        IDLE, ROTATE, ROTATE_RESULT, CENTER,
        MAGNITUDE, CLARKE, PARK_D_COS, PARK_D_SIN, PARK_Q_SIN, PARK_Q_COS,
        PI_D_I, PI_D_P, PI_Q_I, PI_Q_P, INV_A_COS, INV_A_SIN, INV_B_SIN, INV_B_COS,
        PHASES, DUTY_A, DUTY_B, DUTY_C
    } step_t;
    step_t step;

    reg [1:0] op;
    reg done, product_ready;
    reg [4:0] iteration;
    reg signed [41:0] cx, cy;
    reg signed [31:0] angle;
    reg signed [31:0] ia, ib, id_ref, iq_ref, kp, ki, limit, inv_vdc;
    reg signed [31:0] i_d, i_q, sine, cosine, beta, measured_d;
    reg signed [31:0] error_d, error_q, vd, vq, va, vb;
    reg signed [34:0] phase_a, phase_b, phase_c, center;
    reg [31:0] result_a, result_b, result_c;

    reg signed [34:0] factor_a;
    reg signed [31:0] factor_b;
    reg signed [66:0] product, first_term;
    wire signed [66:0] scaled = product >>> 16;

    wire visible = ctrl_en && done;
    assign status_busy = ctrl_en && step != IDLE;
    assign status_done = visible;
    assign out0_value = visible ? result_a : 32'd0;
    assign out1_value = visible ? result_b : 32'd0;
    assign out2_value = visible ? result_c : 32'd0;
    assign next_id_acc_value = visible && op == OP_FOC ? i_d : 32'd0;
    assign next_iq_acc_value = visible && op == OP_FOC ? i_q : 32'd0;

    function automatic signed [31:0] sat32(input signed [66:0] value);
        if (value > 67'sd2147483647)
            sat32 = 32'sh7fffffff;
        else if (value < -67'sd2147483648)
            sat32 = 32'sh80000000;
        else
            sat32 = value[31:0];
    endfunction

    function automatic signed [31:0] limit_axis(
        input signed [66:0] value, input signed [31:0] bound
    );
        if (value > 67'(bound))
            limit_axis = bound;
        else if (value < -(67'(bound)))
            limit_axis = -bound;
        else
            limit_axis = value[31:0];
    endfunction

    function automatic [31:0] duty(input signed [66:0] value);
        // 50% + phase voltage / DC bus voltage, clamped to [0, 1].
        if (value < -67'sd32768)
            duty = 32'd0;
        else if (value > 67'sd32768)
            duty = 32'd65536;
        else
            duty = value[31:0] + 32'd32768;
    endfunction

    function automatic signed [31:0] micro_angle(input [4:0] index);
        // round(atan(2^-index) * 2^32 / (2*pi)).
        case (index)
            5'd0: micro_angle = 32'sh20000000;
            5'd1: micro_angle = 32'sh12e4051e;
            5'd2: micro_angle = 32'sh09fb385b;
            5'd3: micro_angle = 32'sh051111d4;
            5'd4: micro_angle = 32'sh028b0d43;
            5'd5: micro_angle = 32'sh0145d7e1;
            5'd6: micro_angle = 32'sh00a2f61e;
            5'd7: micro_angle = 32'sh00517c55;
            5'd8: micro_angle = 32'sh0028be53;
            5'd9: micro_angle = 32'sh00145f2f;
            5'd10: micro_angle = 32'sh000a2f98;
            5'd11: micro_angle = 32'sh000517cc;
            5'd12: micro_angle = 32'sh00028be6;
            5'd13: micro_angle = 32'sh000145f3;
            5'd14: micro_angle = 32'sh0000a2fa;
            5'd15: micro_angle = 32'sh0000517d;
            5'd16: micro_angle = 32'sh000028be;
            5'd17: micro_angle = 32'sh0000145f;
            default: micro_angle = 32'sd0;
        endcase
    endfunction

    wire vectoring = op == OP_VECTOR;
    wire subtract_angle = vectoring ? cy < 0 : angle >= 0;
    wire signed [41:0] shifted_x = cx >>> iteration;
    wire signed [41:0] shifted_y = cy >>> iteration;
    wire signed [41:0] initial_x = $signed({{2{x_value[31]}}, x_value, 8'b0});
    wire signed [41:0] initial_y = $signed({{2{y_value[31]}}, y_value, 8'b0});
    wire signed [31:0] next_cosine = sat32(67'(cx) >>> 8);
    wire signed [31:0] next_sine = sat32(67'(cy) >>> 8);

    wire signed [34:0] max_ab = phase_a > phase_b ? phase_a : phase_b;
    wire signed [34:0] min_ab = phase_a < phase_b ? phase_a : phase_b;
    wire signed [34:0] max_phase = max_ab > phase_c ? max_ab : phase_c;
    wire signed [34:0] min_phase = min_ab < phase_c ? min_ab : phase_c;

    // One shared multiplier with a registered product. Each arithmetic state
    // takes one cycle to register a product and one to consume it.
    always_comb begin
        factor_a = 0;
        factor_b = 0;
        case (step)
            MAGNITUDE: begin factor_a = 35'(cx >>> 8); factor_b = INV_GAIN; end
            CLARKE:    begin factor_a = 35'(ia) + (35'(ib) <<< 1); factor_b = INV_SQRT3; end
            PARK_D_COS: begin factor_a = 35'(ia); factor_b = cosine; end
            PARK_D_SIN: begin factor_a = 35'(beta); factor_b = sine; end
            PARK_Q_SIN: begin factor_a = 35'(ia); factor_b = sine; end
            PARK_Q_COS: begin factor_a = 35'(beta); factor_b = cosine; end
            PI_D_I:    begin factor_a = 35'(error_d); factor_b = ki; end
            PI_D_P:    begin factor_a = 35'(error_d); factor_b = kp; end
            PI_Q_I:    begin factor_a = 35'(error_q); factor_b = ki; end
            PI_Q_P:    begin factor_a = 35'(error_q); factor_b = kp; end
            INV_A_COS: begin factor_a = 35'(vd); factor_b = cosine; end
            INV_A_SIN: begin factor_a = 35'(vq); factor_b = sine; end
            INV_B_SIN: begin factor_a = 35'(vd); factor_b = sine; end
            INV_B_COS: begin factor_a = 35'(vq); factor_b = cosine; end
            PHASES:    begin factor_a = 35'(vb); factor_b = SQRT3_OVER_2; end
            DUTY_A:    begin factor_a = phase_a - center; factor_b = inv_vdc; end
            DUTY_B:    begin factor_a = phase_b - center; factor_b = inv_vdc; end
            DUTY_C:    begin factor_a = phase_c - center; factor_b = inv_vdc; end
            default: ;
        endcase
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            step <= IDLE;
            product_ready <= 1'b0;
            done <= 1'b0;
        end else if (!ctrl_en) begin
            step <= IDLE;
            product_ready <= 1'b0;
            done <= 1'b0;
        end else if (step >= MAGNITUDE && !product_ready) begin
            product <= factor_a * factor_b;
            product_ready <= 1'b1;
        end else begin
            product_ready <= 1'b0;
            case (step)
                IDLE: if (wen_cmd && cmd_start && cmd_op != 2'd3) begin
                    op <= cmd_op;
                    done <= 1'b0;
                    iteration <= 0;
                    result_c <= 0;
                    if (cmd_op == OP_VECTOR) begin
                        // Rotate left-half-plane vectors by half a turn first.
                        cx <= x_value[31] ? -initial_x : initial_x;
                        cy <= x_value[31] ? -initial_y : initial_y;
                        angle <= x_value[31] ? 32'sh80000000 : 32'sd0;
                    end else begin
                        cx <= angle_value[31] ^ angle_value[30] ? -CORDIC_UNIT : CORDIC_UNIT;
                        cy <= 0;
                        angle <= $signed(angle_value ^ {angle_value[31] ^ angle_value[30], 31'b0});
                    end
                    if (cmd_op == OP_FOC) begin
                        ia <= x_value;
                        ib <= y_value;
                        id_ref <= id_ref_value;
                        iq_ref <= iq_ref_value;
                        kp <= kp_value;
                        ki <= ki_value;
                        limit <= vlim_value[31] ? 32'd0 : vlim_value;
                        inv_vdc <= inv_vdc_value[31] ? 32'd0 : inv_vdc_value;
                        i_d <= id_acc_value;
                        i_q <= iq_acc_value;
                    end
                    step <= ROTATE;
                end
                ROTATE: begin
                    cx <= subtract_angle ? cx - shifted_y : cx + shifted_y;
                    cy <= subtract_angle ? cy + shifted_x : cy - shifted_x;
                    angle <= subtract_angle ? angle - micro_angle(iteration) : angle + micro_angle(iteration);
                    iteration <= iteration + 1'b1;
                    if (iteration == 5'd17)
                        step <= ROTATE_RESULT;
                end
                ROTATE_RESULT: case (op)
                    OP_VECTOR: step <= MAGNITUDE;
                    OP_FOC: begin
                        cosine <= next_cosine;
                        sine <= next_sine;
                        step <= CLARKE;
                    end
                    default: begin
                        result_a <= next_cosine;
                        result_b <= next_sine;
                        step <= IDLE;
                        done <= 1'b1;
                    end
                endcase
                MAGNITUDE: begin
                    result_a <= sat32(scaled);
                    result_b <= cx == 0 && cy == 0 ? 32'd0 : angle;
                    step <= IDLE;
                    done <= 1'b1;
                end
                CLARKE:     begin beta <= sat32(scaled); step <= PARK_D_COS; end
                PARK_D_COS: begin first_term <= scaled; step <= PARK_D_SIN; end
                PARK_D_SIN: begin measured_d <= sat32(first_term + scaled); step <= PARK_Q_SIN; end
                PARK_Q_SIN: begin first_term <= scaled; step <= PARK_Q_COS; end
                PARK_Q_COS: begin
                    error_d <= sat32(67'(id_ref) - 67'(measured_d));
                    error_q <= sat32(67'(iq_ref) - 67'(sat32(scaled - first_term)));
                    step <= PI_D_I;
                end
                PI_D_I: begin i_d <= limit_axis(67'(i_d) + scaled, limit); step <= PI_D_P; end
                PI_D_P: begin vd <= limit_axis(67'(i_d) + scaled, limit); step <= PI_Q_I; end
                PI_Q_I: begin i_q <= limit_axis(67'(i_q) + scaled, limit); step <= PI_Q_P; end
                PI_Q_P: begin vq <= limit_axis(67'(i_q) + scaled, limit); step <= INV_A_COS; end
                INV_A_COS: begin first_term <= scaled; step <= INV_A_SIN; end
                INV_A_SIN: begin va <= sat32(first_term - scaled); step <= INV_B_SIN; end
                INV_B_SIN: begin first_term <= scaled; step <= INV_B_COS; end
                INV_B_COS: begin vb <= sat32(first_term + scaled); step <= PHASES; end
                PHASES: begin
                    phase_a <= 35'(va);
                    phase_b <= -(35'(va) >>> 1) + 35'(scaled);
                    phase_c <= -(35'(va) >>> 1) - 35'(scaled);
                    step <= CENTER;
                end
                CENTER: begin
                    center <= (max_phase + min_phase) >>> 1;
                    step <= DUTY_A;
                end
                DUTY_A: begin result_a <= duty(scaled); step <= DUTY_B; end
                DUTY_B: begin result_b <= duty(scaled); step <= DUTY_C; end
                DUTY_C: begin
                    result_c <= duty(scaled);
                    step <= IDLE;
                    done <= 1'b1;
                end
                default: begin
                    step <= IDLE;
                    done <= 1'b0;
                end
            endcase
        end
    end


endmodule

`default_nettype wire
