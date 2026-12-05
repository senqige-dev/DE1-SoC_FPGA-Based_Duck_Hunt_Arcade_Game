module vga_renderer_fsm (
    input  wire        clk_50,
    input  wire        reset_n,
    input  wire [1:0]  screen_state,
    input  wire [1:0]  display_mode,
    input  wire [9:0]  duck_x,
    input  wire [8:0]  duck_y,
    input  wire [1:0]  duck_state,
    input  wire        duck_dir_x,
    input  wire [1:0]  anim_frame,
    input  wire [1:0]  ammo,
    input  wire [9:0]  round_hits_mask,
    input  wire [9:0]  round_outcome_mask,
    input  wire [3:0]  round_num,
    input  wire [15:0] score_bcd,
    output reg  [9:0]  vga_x,
    output reg  [8:0]  vga_y,
    output reg  [8:0]  vga_color,
    output wire        vga_write
);

    localparam S_TITLE    = 2'b00;
    localparam S_GAMEPLAY = 2'b01;
    localparam S_GAMEOVER = 2'b10;

    localparam MODE_NORMAL   = 2'b00;
    localparam MODE_BLACKOUT = 2'b01;
    localparam MODE_FLASH    = 2'b10;

    localparam D_FLYING     = 2'b00;
    localparam D_HIT_FREEZE = 2'b01;
    localparam D_FALLING    = 2'b10;
    localparam D_FLY_AWAY   = 2'b11;

    localparam C_BLACK        = 9'b000_000_000;
    localparam C_WHITE        = 9'b111_111_111;
    localparam C_GRAY_LIGHT   = 9'b101_101_101;
    localparam C_GRAY_DARK    = 9'b010_010_010;
    localparam C_SKY_TOP      = 9'b010_100_111;
    localparam C_SKY_MID      = 9'b011_110_111;
    localparam C_SKY_LOW      = 9'b100_111_111;
    localparam C_RED_TOP      = 9'b111_010_010;
    localparam C_RED_MID      = 9'b111_100_010;
    localparam C_RED_LOW      = 9'b110_010_010;
    localparam C_SUN_CORE     = 9'b111_111_001;
    localparam C_SUN_GLOW     = 9'b111_101_000;
    localparam C_CLOUD_LIGHT  = 9'b111_111_111;
    localparam C_CLOUD_SHADE  = 9'b101_110_111;
    localparam C_GRASS_LIGHT  = 9'b011_111_001;
    localparam C_GRASS_GREEN  = 9'b010_110_001;
    localparam C_GRASS_DARK   = 9'b001_100_000;
    localparam C_DIRT_BROWN   = 9'b100_011_001;
    localparam C_TREE_TRUNK   = 9'b100_010_000;
    localparam C_TREE_BARK    = 9'b010_001_000;
    localparam C_LEAF_LIGHT   = 9'b010_110_001;
    localparam C_LEAF_DARK    = 9'b000_011_000;
    localparam C_HUD_BG       = 9'b000_001_001;
    localparam C_HUD_PANEL    = 9'b001_010_010;
    localparam C_HUD_BORDER   = 9'b110_111_010;
    localparam C_AMMO_GOLD    = 9'b111_110_001;
    localparam C_AMMO_SHADE   = 9'b101_011_000;
    localparam C_AMMO_TIP     = 9'b111_001_000;
    localparam C_HIT_RED      = 9'b111_001_001;
    localparam C_ROUND_GREEN  = 9'b000_111_000;
    localparam C_DUCK_GREEN   = 9'b000_101_001;
    localparam C_DUCK_GREEN_L = 9'b001_111_010;
    localparam C_DUCK_BROWN   = 9'b101_011_001;
    localparam C_DUCK_WING_S  = 9'b101_101_110;
    localparam C_DUCK_BEAK    = 9'b111_100_000;
    localparam C_TITLE_BG     = 9'b001_010_101;
    localparam C_BANNER_FILL  = 9'b000_011_010;
    localparam C_GAMEOVER_BG  = 9'b010_000_000;

    localparam [4:0] CH_0     = 5'd0,  CH_1 = 5'd1,  CH_2 = 5'd2,  CH_3 = 5'd3,  CH_4 = 5'd4,
                     CH_5     = 5'd5,  CH_6 = 5'd6,  CH_7 = 5'd7,  CH_8 = 5'd8,  CH_9 = 5'd9,
                     CH_A     = 5'd10, CH_B = 5'd11, CH_C = 5'd12, CH_D = 5'd13, CH_E = 5'd14,
                     CH_G     = 5'd15, CH_H = 5'd16, CH_I = 5'd17, CH_K = 5'd18, CH_L = 5'd19,
                     CH_M     = 5'd20, CH_N = 5'd21, CH_O = 5'd22, CH_R = 5'd23, CH_S = 5'd24,
                     CH_T     = 5'd25, CH_U     = 5'd26, CH_V = 5'd27, CH_SPACE = 5'd31;

    assign vga_write = 1'b1;

    always @(posedge clk_50 or negedge reset_n) begin
        if (!reset_n) begin
            vga_x <= 10'd0;
            vga_y <= 9'd0;
        end else begin
            if (vga_x == 10'd639) begin
                vga_x <= 10'd0;
                if (vga_y == 9'd479)
                    vga_y <= 9'd0;
                else
                    vga_y <= vga_y + 9'd1;
            end else begin
                vga_x <= vga_x + 10'd1;
            end
        end
    end

    function automatic font_pixel;
        input [4:0] ch;
        input [2:0] cx;
        input [2:0] cy;
        reg   [4:0] row_bits;
        begin
            case (ch)
                CH_0: case (cy)
                    3'd0, 3'd6: row_bits = 5'b01110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_1: case (cy)
                    3'd0:       row_bits = 5'b00100;
                    3'd1:       row_bits = 5'b01100;
                    3'd6:       row_bits = 5'b11111;
                    default:    row_bits = 5'b00100;
                endcase
                CH_2: case (cy)
                    3'd0:       row_bits = 5'b01110;
                    3'd1:       row_bits = 5'b10001;
                    3'd2:       row_bits = 5'b00001;
                    3'd3:       row_bits = 5'b00110;
                    3'd4:       row_bits = 5'b01000;
                    3'd5:       row_bits = 5'b10000;
                    default:    row_bits = 5'b11111;
                endcase
                CH_3: case (cy)
                    3'd0, 3'd6: row_bits = 5'b11110;
                    3'd3:       row_bits = 5'b01110;
                    default:    row_bits = 5'b00001;
                endcase
                CH_4: case (cy)
                    3'd0, 3'd1, 3'd2: row_bits = 5'b10010;
                    3'd3:             row_bits = 5'b11111;
                    default:          row_bits = 5'b00010;
                endcase
                CH_5: case (cy)
                    3'd0:       row_bits = 5'b11111;
                    3'd1, 3'd2: row_bits = 5'b10000;
                    3'd3:       row_bits = 5'b11110;
                    3'd6:       row_bits = 5'b11110;
                    default:    row_bits = 5'b00001;
                endcase
                CH_6: case (cy)
                    3'd0:       row_bits = 5'b01110;
                    3'd1, 3'd2: row_bits = 5'b10000;
                    3'd3:       row_bits = 5'b11110;
                    3'd6:       row_bits = 5'b01110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_7: case (cy)
                    3'd0:       row_bits = 5'b11111;
                    3'd1:       row_bits = 5'b00001;
                    3'd2:       row_bits = 5'b00010;
                    3'd3:       row_bits = 5'b00100;
                    default:    row_bits = 5'b01000;
                endcase
                CH_8: case (cy)
                    3'd0, 3'd3, 3'd6: row_bits = 5'b01110;
                    default:          row_bits = 5'b10001;
                endcase
                CH_9: case (cy)
                    3'd0:       row_bits = 5'b01110;
                    3'd3:       row_bits = 5'b01111;
                    3'd4, 3'd5: row_bits = 5'b00001;
                    3'd6:       row_bits = 5'b01110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_A: case (cy)
                    3'd0:       row_bits = 5'b01110;
                    3'd3:       row_bits = 5'b11111;
                    default:    row_bits = 5'b10001;
                endcase
                CH_B: case (cy)
                    3'd0, 3'd3, 3'd6: row_bits = 5'b11110;
                    default:          row_bits = 5'b10001;
                endcase
                CH_C: case (cy)
                    3'd0, 3'd6: row_bits = 5'b01111;
                    default:    row_bits = 5'b10000;
                endcase
                CH_D: case (cy)
                    3'd0, 3'd6: row_bits = 5'b11110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_E: case (cy)
                    3'd0, 3'd6: row_bits = 5'b11111;
                    3'd3:       row_bits = 5'b11110;
                    default:    row_bits = 5'b10000;
                endcase
                CH_G: case (cy)
                    3'd0, 3'd6: row_bits = 5'b01111;
                    3'd1, 3'd2: row_bits = 5'b10000;
                    3'd3:       row_bits = 5'b10111;
                    default:    row_bits = 5'b10001;
                endcase
                CH_H: case (cy)
                    3'd3:       row_bits = 5'b11111;
                    default:    row_bits = 5'b10001;
                endcase
                CH_I: case (cy)
                    3'd0, 3'd6: row_bits = 5'b11111;
                    default:    row_bits = 5'b00100;
                endcase
                CH_K: case (cy)
                    3'd0, 3'd6: row_bits = 5'b10001;
                    3'd1, 3'd5: row_bits = 5'b10010;
                    3'd2, 3'd4: row_bits = 5'b10100;
                    default:    row_bits = 5'b11000;
                endcase
                CH_L: case (cy)
                    3'd6:       row_bits = 5'b11111;
                    default:    row_bits = 5'b10000;
                endcase
                CH_M: case (cy)
                    3'd0:       row_bits = 5'b10001;
                    3'd1:       row_bits = 5'b11011;
                    3'd2:       row_bits = 5'b10101;
                    default:    row_bits = 5'b10001;
                endcase
                CH_N: case (cy)
                    3'd1:       row_bits = 5'b11001;
                    3'd2:       row_bits = 5'b10101;
                    3'd3:       row_bits = 5'b10011;
                    default:    row_bits = 5'b10001;
                endcase
                CH_O: case (cy)
                    3'd0, 3'd6: row_bits = 5'b01110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_R: case (cy)
                    3'd0, 3'd3: row_bits = 5'b11110;
                    3'd4:       row_bits = 5'b10100;
                    3'd5:       row_bits = 5'b10010;
                    default:    row_bits = 5'b10001;
                endcase
                CH_S: case (cy)
                    3'd0, 3'd3, 3'd6: row_bits = 5'b01111;
                    3'd1, 3'd2:       row_bits = 5'b10000;
                    default:          row_bits = 5'b00001;
                endcase
                CH_T: case (cy)
                    3'd0:       row_bits = 5'b11111;
                    default:    row_bits = 5'b00100;
                endcase
                CH_U: case (cy)
                    3'd6:       row_bits = 5'b01110;
                    default:    row_bits = 5'b10001;
                endcase
                CH_V: case (cy)
                    3'd4:       row_bits = 5'b10001;
                    3'd5:       row_bits = 5'b01010;
                    3'd6:       row_bits = 5'b00100;
                    default:    row_bits = 5'b10001;
                endcase
                default: row_bits = 5'b00000;
            endcase
            font_pixel = row_bits[3'd4 - cx];
        end
    endfunction

    function automatic [9:0] render_duck_32;
        input [4:0] sx;
        input [4:0] sy;
        input [1:0] frame;
        input       is_hit;
        reg         op;
        reg   [8:0] col;
        begin
            op  = 1'b0;
            col = C_BLACK;

            if (sx >= 5'd20 && sx <= 5'd27 && sy >= 5'd5 && sy <= 5'd12) begin
                op = 1'b1;
                if (sx == 5'd24 && (sy == 5'd7 || sy == 5'd24))
                    col = C_BLACK;
                else if (sy <= 5'd7)
                    col = C_DUCK_GREEN_L;
                else
                    col = C_DUCK_GREEN;
            end
            else if (sx >= 5'd19 && sx <= 5'd25 && sy >= 5'd13 && sy <= 5'd14) begin
                op  = 1'b1;
                col = C_WHITE;
            end
            else if (sx >= 5'd28 && sx <= 5'd31 && sy >= 5'd8 && sy <= 5'd10) begin
                op  = 1'b1;
                col = C_DUCK_BEAK;
            end
            else if (sx >= 5'd6 && sx <= 5'd23 && sy >= 5'd15 && sy <= 5'd24) begin
                op  = 1'b1;
                col = (sy >= 5'd22) ? C_TREE_TRUNK : C_DUCK_BROWN;
            end
            else if (sx >= 5'd2 && sx <= 5'd6 && sy >= 5'd13 && sy <= 5'd18) begin
                op  = 1'b1;
                col = C_DUCK_BROWN;
            end
            else if (frame == 2'd0 && sx >= 5'd10 && sx <= 5'd18 && sy >= 5'd6 && sy <= 5'd14) begin
                op  = 1'b1;
                col = (sx <= 5'd12) ? C_DUCK_WING_S : C_WHITE;
            end else if (frame == 2'd1 && sx >= 5'd9 && sx <= 5'd19 && sy >= 5'd16 && sy <= 5'd21) begin
                op  = 1'b1;
                col = (sy >= 5'd20) ? C_DUCK_WING_S : C_WHITE;
            end else if (frame == 2'd2 && sx >= 5'd10 && sx <= 5'd18 && sy >= 5'd23 && sy <= 5'd30) begin
                op  = 1'b1;
                col = (sx <= 5'd12) ? C_DUCK_WING_S : C_WHITE;
            end
            else if (sx >= 5'd8 && sx <= 5'd12 && sy >= 5'd25 && sy <= 5'd28) begin
                op  = 1'b1;
                col = C_DUCK_BEAK;
            end

            render_duck_32 = {op, col};
        end
    endfunction

    wire in_duck_box = (vga_x >= duck_x) && (vga_x < duck_x + 10'd32) &&
                       (vga_y >= duck_y) && (vga_y < duck_y + 9'd32);
    wire [4:0] raw_sx = vga_x - duck_x;
    wire [4:0] raw_sy = vga_y - duck_y;
    wire [4:0] sx     = duck_dir_x ? (5'd31 - raw_sx) : raw_sx;
    wire [4:0] sy     = (duck_state == D_FALLING) ? (5'd31 - raw_sy) : raw_sy;

    wire [9:0] live_duck_res  = in_duck_box ? render_duck_32(sx, sy, anim_frame, (duck_state == D_HIT_FREEZE)) : 10'd0;
    wire       duck_opaque    = live_duck_res[9];
    wire [8:0] duck_pixel     = live_duck_res[8:0];

    wire in_flash_box = (vga_x + 10'd4 >= duck_x) && (vga_x < duck_x + 10'd36) &&
                        (vga_y + 9'd4 >= duck_y)  && (vga_y < duck_y + 9'd36);

    wire in_title_duck_1 = (vga_x >= 10'd80  && vga_x < 10'd112 && vga_y >= 9'd50  && vga_y < 9'd82);
    wire [9:0] title_duck_1_res = in_title_duck_1 ? render_duck_32(vga_x - 10'd80, vga_y - 9'd50, 2'd0, 1'b0) : 10'd0;

    wire in_title_duck_2 = (vga_x >= 10'd220 && vga_x < 10'd252 && vga_y >= 9'd75  && vga_y < 9'd107);
    wire [9:0] title_duck_2_res = in_title_duck_2 ? render_duck_32(5'd31 - (vga_x - 10'd220), vga_y - 9'd75, 2'd1, 1'b0) : 10'd0;

    wire in_title_duck_3 = (vga_x >= 10'd380 && vga_x < 10'd412 && vga_y >= 9'd50  && vga_y < 9'd82);
    wire [9:0] title_duck_3_res = in_title_duck_3 ? render_duck_32(vga_x - 10'd380, vga_y - 9'd50, 2'd2, 1'b0) : 10'd0;

    wire in_title_duck_4 = (vga_x >= 10'd510 && vga_x < 10'd542 && vga_y >= 9'd75  && vga_y < 9'd107);
    wire [9:0] title_duck_4_res = in_title_duck_4 ? render_duck_32(5'd31 - (vga_x - 10'd510), vga_y - 9'd75, 2'd0, 1'b0) : 10'd0;

    wire in_gover_duck_1 = (vga_x >= 10'd80  && vga_x < 10'd112 && vga_y >= 9'd260 && vga_y < 9'd292);
    wire [9:0] gover_duck_1_res = in_gover_duck_1 ? render_duck_32(vga_x - 10'd80, vga_y - 9'd260, 2'd0, 1'b0) : 10'd0;

    wire in_gover_duck_2 = (vga_x >= 10'd200 && vga_x < 10'd232 && vga_y >= 9'd280 && vga_y < 9'd312);
    wire [9:0] gover_duck_2_res = in_gover_duck_2 ? render_duck_32(5'd31 - (vga_x - 10'd200), vga_y - 9'd280, 2'd1, 1'b0) : 10'd0;

    wire in_gover_duck_3 = (vga_x >= 10'd400 && vga_x < 10'd432 && vga_y >= 9'd280 && vga_y < 9'd312);
    wire [9:0] gover_duck_3_res = in_gover_duck_3 ? render_duck_32(vga_x - 10'd400, vga_y - 9'd280, 2'd2, 1'b0) : 10'd0;

    wire in_gover_duck_4 = (vga_x >= 10'd520 && vga_x < 10'd552 && vga_y >= 9'd260 && vga_y < 9'd292);
    wire [9:0] gover_duck_4_res = in_gover_duck_4 ? render_duck_32(5'd31 - (vga_x - 10'd520), vga_y - 9'd260, 2'd0, 1'b0) : 10'd0;

    wire in_gover_duck_5 = (vga_x >= 10'd130 && vga_x < 10'd162 && vga_y >= 9'd310 && vga_y < 9'd342);
    wire [9:0] gover_duck_5_res = in_gover_duck_5 ? render_duck_32(vga_x - 10'd130, vga_y - 9'd310, 2'd1, 1'b0) : 10'd0;

    wire in_gover_duck_6 = (vga_x >= 10'd260 && vga_x < 10'd292 && vga_y >= 9'd325 && vga_y < 9'd357);
    wire [9:0] gover_duck_6_res = in_gover_duck_6 ? render_duck_32(5'd31 - (vga_x - 10'd260), vga_y - 9'd325, 2'd2, 1'b0) : 10'd0;

    wire in_gover_duck_7 = (vga_x >= 10'd340 && vga_x < 10'd372 && vga_y >= 9'd325 && vga_y < 9'd357);
    wire [9:0] gover_duck_7_res = in_gover_duck_7 ? render_duck_32(vga_x - 10'd340, vga_y - 9'd325, 2'd0, 1'b0) : 10'd0;

    wire in_gover_duck_8 = (vga_x >= 10'd470 && vga_x < 10'd502 && vga_y >= 9'd310 && vga_y < 9'd342);
    wire [9:0] gover_duck_8_res = in_gover_duck_8 ? render_duck_32(5'd31 - (vga_x - 10'd470), vga_y - 9'd310, 2'd1, 1'b0) : 10'd0;

    wire in_zapper_barrel = (vga_x >= 10'd290 && vga_x < 10'd365 && vga_y >= 9'd345 && vga_y < 9'd359);
    wire in_zapper_tip    = (vga_x >= 10'd355 && vga_x < 10'd365 && vga_y >= 9'd345 && vga_y < 9'd359);
    wire in_zapper_grip   = (vga_x >= 10'd282 && vga_x < 10'd302 && vga_y >= 9'd359 && vga_y < 9'd386);

    reg [4:0] txt_ch;
    reg       txt_on;
    reg [3:0] char_idx;
    reg [2:0] char_x;
    reg [2:0] char_y;

    wire [10:0] dx_sun = (vga_x >= 10'd545) ? (vga_x - 10'd545) : (10'd545 - vga_x);
    wire [9:0]  dy_sun = (vga_y >= 9'd65)  ? (vga_y - 9'd65)  : (9'd65 - vga_y);
    wire [19:0] sun_dist_sq = dx_sun * dx_sun + dy_sun * dy_sun;
    wire in_sun_core = (sun_dist_sq <= 20'd576);
    wire in_sun_halo = (sun_dist_sq <= 20'd1024);
    wire in_sun_rays = (sun_dist_sq <= 20'd2100) && ((dx_sun <= 11'd2) || (dy_sun <= 10'd2) || (dx_sun == dy_sun));

    wire in_cloud_1 = ((vga_x >= 10'd155 && vga_x < 10'd235 && vga_y >= 9'd55 && vga_y < 9'd82) ||
                       (vga_x >= 10'd170 && vga_x < 10'd220 && vga_y >= 9'd42 && vga_y < 9'd55));
    wire in_cloud_2 = ((vga_x >= 10'd340 && vga_x < 10'd440 && vga_y >= 9'd85 && vga_y < 9'd114) ||
                       (vga_x >= 10'd360 && vga_x < 10'd420 && vga_y >= 9'd70 && vga_y < 9'd85));

    reg in_hud_ammo_casing;
    reg in_hud_ammo_primer;
    reg in_hud_round_box;
    reg [3:0] hud_box_duck_idx;
    reg       hud_box_is_attempted;
    reg       hud_box_is_hit;

    always @(*) begin
        txt_ch   = CH_SPACE;
        txt_on   = 1'b0;
        char_idx = 4'd0;
        char_x   = 3'd0;
        char_y   = 3'd0;

        in_hud_ammo_casing   = 1'b0;
        in_hud_ammo_primer   = 1'b0;
        in_hud_round_box     = 1'b0;
        hud_box_duck_idx     = 4'd0;
        hud_box_is_attempted = 1'b0;
        hud_box_is_hit       = 1'b0;

        if (vga_y >= 9'd420 && vga_y <= 9'd456) begin
            if (ammo >= 2'd1 && vga_x >= 10'd96 && vga_x <= 10'd108) begin
                in_hud_ammo_casing = 1'b1;
                if (vga_y >= 9'd451) in_hud_ammo_primer = 1'b1;
            end
            if (ammo >= 2'd2 && vga_x >= 10'd118 && vga_x <= 10'd130) begin
                in_hud_ammo_casing = 1'b1;
                if (vga_y >= 9'd451) in_hud_ammo_primer = 1'b1;
            end
            if (ammo >= 2'd3 && vga_x >= 10'd140 && vga_x <= 10'd152) begin
                in_hud_ammo_casing = 1'b1;
                if (vga_y >= 9'd451) in_hud_ammo_primer = 1'b1;
            end
        end

        if (vga_y >= 9'd424 && vga_y <= 9'd454 && vga_x >= 10'd185 && vga_x < 10'd425) begin
            if (((vga_x - 10'd185) % 24) < 20) begin
                in_hud_round_box     = 1'b1;
                hud_box_duck_idx     = (vga_x - 10'd185) / 24;
                hud_box_is_attempted = round_outcome_mask[hud_box_duck_idx];
                hud_box_is_hit       = round_hits_mask[hud_box_duck_idx];
            end
        end

        if (screen_state == S_TITLE) begin
            if (vga_x >= 10'd132 && vga_x < 10'd508 && vga_y >= 9'd132 && vga_y < 9'd188) begin
                char_idx = (vga_x - 10'd132) / 10'd42;
                if (((vga_x - 10'd132) % 10'd42) < 10'd40) begin
                    char_x = ((vga_x - 10'd132) % 10'd42) >> 3;
                    char_y = (vga_y - 9'd132) >> 3;
                    case (char_idx)
                        4'd0: txt_ch = CH_D;
                        4'd1: txt_ch = CH_U;
                        4'd2: txt_ch = CH_C;
                        4'd3: txt_ch = CH_K;
                        4'd4: txt_ch = CH_SPACE;
                        4'd5: txt_ch = CH_H;
                        4'd6: txt_ch = CH_U;
                        4'd7: txt_ch = CH_N;
                        4'd8: txt_ch = CH_T;
                        default: txt_ch = CH_SPACE;
                    endcase
                    txt_on = font_pixel(txt_ch, char_x, char_y);
                end
            end

            if (vga_x >= 10'd202 && vga_x < 10'd438 && vga_y >= 9'd264 && vga_y < 9'd292) begin
                char_idx = (vga_x - 10'd202) / 10'd24;
                if (((vga_x - 10'd202) % 10'd24) < 10'd20) begin
                    char_x = ((vga_x - 10'd202) % 10'd24) >> 2;
                    char_y = (vga_y - 9'd264) >> 2;
                    case (char_idx)
                        4'd0: txt_ch = CH_B;
                        4'd1: txt_ch = CH_E;
                        4'd2: txt_ch = CH_G;
                        4'd3: txt_ch = CH_I;
                        4'd4: txt_ch = CH_N;
                        4'd5: txt_ch = CH_SPACE;
                        4'd6: txt_ch = CH_G;
                        4'd7: txt_ch = CH_A;
                        4'd8: txt_ch = CH_M;
                        4'd9: txt_ch = CH_E;
                        default: txt_ch = CH_SPACE;
                    endcase
                    txt_on = font_pixel(txt_ch, char_x, char_y);
                end
            end

            if (vga_x >= 10'd116 && vga_x < 10'd524 && vga_y >= 9'd118 && vga_y < 9'd202) begin
                if (vga_x < 10'd122 || vga_x >= 10'd518 || vga_y < 9'd124 || vga_y >= 9'd196)
                    vga_color = C_AMMO_GOLD;
                else if (txt_on)
                    vga_color = C_AMMO_GOLD;
                else
                    vga_color = C_BANNER_FILL;
            end else if (vga_x >= 10'd186 && vga_x < 10'd454 && vga_y >= 9'd252 && vga_y < 9'd304) begin
                if (vga_x < 10'd191 || vga_x >= 10'd449 || vga_y < 9'd257 || vga_y >= 9'd299)
                    vga_color = C_WHITE;
                else if (txt_on)
                    vga_color = C_AMMO_GOLD;
                else
                    vga_color = C_HUD_PANEL;
            end else if (title_duck_1_res[9]) begin
                vga_color = title_duck_1_res[8:0];
            end else if (title_duck_2_res[9]) begin
                vga_color = title_duck_2_res[8:0];
            end else if (title_duck_3_res[9]) begin
                vga_color = title_duck_3_res[8:0];
            end else if (title_duck_4_res[9]) begin
                vga_color = title_duck_4_res[8:0];
            end else if (in_zapper_tip) begin
                vga_color = C_DUCK_BEAK;
            end else if (in_zapper_barrel) begin
                vga_color = (vga_y < 9'd351) ? C_GRAY_LIGHT : C_GRAY_DARK;
            end else if (in_zapper_grip) begin
                vga_color = C_TREE_BARK;
            end else if (vga_y >= 9'd405) begin
                if (vga_y < 9'd412)
                    vga_color = C_GRASS_LIGHT;
                else if (vga_y < 9'd435)
                    vga_color = ((vga_x[3] ^ vga_y[2]) == 1'b1) ? C_GRASS_GREEN : C_GRASS_DARK;
                else
                    vga_color = C_DIRT_BROWN;
            end else if ((vga_x >= 10'd15 && vga_x < 10'd95 && vga_y >= 9'd135 && vga_y < 9'd215) ||
                       (vga_x >= 10'd545 && vga_x < 10'd625 && vga_y >= 9'd135 && vga_y < 9'd215)) begin
                vga_color = ((vga_x[2] ^ vga_y[2]) == 1'b1) ? C_LEAF_LIGHT : C_LEAF_DARK;
            end else if ((vga_x >= 10'd42 && vga_x < 10'd68 && vga_y >= 9'd215 && vga_y < 9'd405) ||
                       (vga_x >= 10'd572 && vga_x < 10'd598 && vga_y >= 9'd215 && vga_y < 9'd405)) begin
                vga_color = (vga_x[1] == 1'b1) ? C_TREE_TRUNK : C_TREE_BARK;
            end else begin
                if (vga_y < 9'd130)
                    vga_color = C_SKY_TOP;
                else if (vga_y < 9'd270)
                    vga_color = C_TITLE_BG;
                else
                    vga_color = C_SKY_MID;
            end

        end else if (screen_state == S_GAMEOVER) begin
            if (vga_x >= 10'd132 && vga_x < 10'd508 && vga_y >= 9'd120 && vga_y < 9'd176) begin
                char_idx = (vga_x - 10'd132) / 10'd42;
                if (((vga_x - 10'd132) % 10'd42) < 10'd40) begin
                    char_x = ((vga_x - 10'd132) % 10'd42) >> 3;
                    char_y = (vga_y - 9'd120) >> 3;
                    case (char_idx)
                        4'd0: txt_ch = CH_G;
                        4'd1: txt_ch = CH_A;
                        4'd2: txt_ch = CH_M;
                        4'd3: txt_ch = CH_E;
                        4'd4: txt_ch = CH_SPACE;
                        4'd5: txt_ch = CH_O;
                        4'd6: txt_ch = CH_V;
                        4'd7: txt_ch = CH_E;
                        4'd8: txt_ch = CH_R;
                        default: txt_ch = CH_SPACE;
                    endcase
                    txt_on = font_pixel(txt_ch, char_x, char_y);
                end
            end

            if (vga_x >= 10'd190 && vga_x < 10'd452 && vga_y >= 9'd210 && vga_y < 9'd238) begin
                char_idx = (vga_x - 10'd190) / 10'd26;
                if (((vga_x - 10'd190) % 10'd26) < 10'd20) begin
                    char_x = ((vga_x - 10'd190) % 10'd26) >> 2;
                    char_y = (vga_y - 9'd210) >> 2;
                    case (char_idx)
                        4'd0: txt_ch = CH_S;
                        4'd1: txt_ch = CH_C;
                        4'd2: txt_ch = CH_O;
                        4'd3: txt_ch = CH_R;
                        4'd4: txt_ch = CH_E;
                        4'd5: txt_ch = CH_SPACE;
                        4'd6: txt_ch = {1'b0, score_bcd[15:12]};
                        4'd7: txt_ch = {1'b0, score_bcd[11:8]};
                        4'd8: txt_ch = {1'b0, score_bcd[7:4]};
                        4'd9: txt_ch = {1'b0, score_bcd[3:0]};
                        default: txt_ch = CH_SPACE;
                    endcase
                    txt_on = font_pixel(txt_ch, char_x, char_y);
                end
            end

            if (vga_x >= 10'd116 && vga_x < 10'd524 && vga_y >= 9'd104 && vga_y < 9'd192) begin
                if (vga_x < 10'd122 || vga_x >= 10'd518 || vga_y < 9'd110 || vga_y >= 9'd186)
                    vga_color = C_WHITE;
                else if (txt_on)
                    vga_color = C_WHITE;
                else
                    vga_color = C_HIT_RED;
            end else if (vga_x >= 10'd172 && vga_x < 10'd468 && vga_y >= 9'd196 && vga_y < 9'd252) begin
                if (vga_x < 10'd176 || vga_x >= 10'd464 || vga_y < 9'd200 || vga_y >= 9'd248)
                    vga_color = C_AMMO_GOLD;
                else if (txt_on)
                    vga_color = C_AMMO_GOLD;
                else
                    vga_color = C_HUD_PANEL;
            end else if (gover_duck_1_res[9]) begin
                vga_color = gover_duck_1_res[8:0];
            end else if (gover_duck_2_res[9]) begin
                vga_color = gover_duck_2_res[8:0];
            end else if (gover_duck_3_res[9]) begin
                vga_color = gover_duck_3_res[8:0];
            end else if (gover_duck_4_res[9]) begin
                vga_color = gover_duck_4_res[8:0];
            end else if (gover_duck_5_res[9]) begin
                vga_color = gover_duck_5_res[8:0];
            end else if (gover_duck_6_res[9]) begin
                vga_color = gover_duck_6_res[8:0];
            end else if (gover_duck_7_res[9]) begin
                vga_color = gover_duck_7_res[8:0];
            end else if (gover_duck_8_res[9]) begin
                vga_color = gover_duck_8_res[8:0];
            end else begin
                vga_color = ((vga_x[4] ^ vga_y[4]) == 1'b1) ? C_GAMEOVER_BG : C_BLACK;
            end

        end else begin
            if (display_mode == MODE_BLACKOUT) begin
                vga_color = C_BLACK;
            end else if (display_mode == MODE_FLASH) begin
                vga_color = in_flash_box ? C_WHITE : C_BLACK;
            end else begin
                if (vga_x >= 10'd22 && vga_x < 10'd54 && vga_y >= 9'd432 && vga_y < 9'd446) begin
                    char_idx = (vga_x - 10'd22) / 10'd16;
                    if (((vga_x - 10'd22) % 10'd16) < 10'd10) begin
                        char_x = ((vga_x - 10'd22) % 10'd16) >> 1;
                        char_y = (vga_y - 9'd432) >> 1;
                        txt_ch = (char_idx == 4'd0) ? CH_R : {1'b0, round_num};
                        txt_on = font_pixel(txt_ch, char_x, char_y);
                    end
                end else if (vga_x >= 10'd480 && vga_x < 10'd540 && vga_y >= 9'd412 && vga_y < 9'd419) begin
                    char_idx = (vga_x - 10'd480) / 10'd12;
                    if (((vga_x - 10'd480) % 10'd12) < 10'd5) begin
                        char_x = (vga_x - 10'd480) % 10'd12;
                        char_y = vga_y - 9'd412;
                        case (char_idx)
                            4'd0: txt_ch = CH_S;
                            4'd1: txt_ch = CH_C;
                            4'd2: txt_ch = CH_O;
                            4'd3: txt_ch = CH_R;
                            4'd4: txt_ch = CH_E;
                            default: txt_ch = CH_SPACE;
                        endcase
                        txt_on = font_pixel(txt_ch, char_x, char_y);
                    end
                end else if (vga_x >= 10'd468 && vga_x < 10'd548 && vga_y >= 9'd430 && vga_y < 9'd444) begin
                    char_idx = (vga_x - 10'd468) / 10'd20;
                    if (((vga_x - 10'd468) % 10'd20) < 10'd10) begin
                        char_x = ((vga_x - 10'd468) % 10'd20) >> 1;
                        char_y = (vga_y - 9'd430) >> 1;
                        case (char_idx)
                            4'd0: txt_ch = {1'b0, score_bcd[15:12]};
                            4'd1: txt_ch = {1'b0, score_bcd[11:8]};
                            4'd2: txt_ch = {1'b0, score_bcd[7:4]};
                            4'd3: txt_ch = {1'b0, score_bcd[3:0]};
                            default: txt_ch = CH_0;
                        endcase
                        txt_on = font_pixel(txt_ch, char_x, char_y);
                    end
                end

                if (vga_y >= 9'd400) begin
                    if (vga_y <= 9'd403)
                        vga_color = C_HUD_BORDER;
                    else if (vga_x >= 10'd14 && vga_x < 10'd64 && vga_y >= 9'd422 && vga_y < 9'd456) begin
                        if (vga_x == 10'd14 || vga_x == 10'd63 || vga_y == 9'd422 || vga_y == 9'd455)
                            vga_color = C_GRASS_LIGHT;
                        else if (txt_on)
                            vga_color = C_GRASS_LIGHT;
                        else
                            vga_color = C_HUD_PANEL;
                    end else if (in_hud_ammo_primer) begin
                        vga_color = C_GRAY_LIGHT;
                    end else if (in_hud_ammo_casing) begin
                        if (vga_y < 9'd429)
                            vga_color = C_AMMO_TIP;
                        else
                            vga_color = ((vga_x[1] == 1'b1) ? C_AMMO_GOLD : C_AMMO_SHADE);
                    end else if (in_hud_round_box) begin
                        if (hud_box_is_attempted) begin
                            vga_color = hud_box_is_hit ? C_ROUND_GREEN : C_HIT_RED;
                        end else begin
                            vga_color = C_HUD_PANEL;
                        end
                    end else if (vga_x >= 10'd456 && vga_x < 10'd562 && vga_y >= 9'd422 && vga_y < 9'd454) begin
                        if (vga_x == 10'd456 || vga_x == 10'd561 || vga_y == 9'd422 || vga_y == 9'd453)
                            vga_color = C_WHITE;
                        else if (txt_on)
                            vga_color = C_AMMO_GOLD;
                        else
                            vga_color = C_HUD_PANEL;
                    end else if (txt_on) begin
                        vga_color = C_WHITE;
                    end else begin
                        vga_color = C_HUD_BG;
                    end
                end else if (vga_y >= 9'd360) begin
                    if (vga_y < 9'd366)
                        vga_color = ((vga_x[2] ^ vga_y[0]) == 1'b1) ? C_GRASS_LIGHT : C_GRASS_GREEN;
                    else if (vga_y < 9'd388)
                        vga_color = ((vga_x[3] ^ vga_y[2]) == 1'b1) ? C_GRASS_GREEN : C_GRASS_DARK;
                    else
                        vga_color = ((vga_x[2] ^ vga_y[1]) == 1'b1) ? C_DIRT_BROWN : C_GRASS_DARK;
                end else if (vga_x >= 10'd58 && vga_x < 10'd96 && vga_y >= 9'd210) begin
                    vga_color = (vga_x >= 10'd82) ? C_TREE_BARK : C_TREE_TRUNK;
                end else if ((vga_x >= 10'd32 && vga_x < 10'd122 && vga_y >= 9'd158 && vga_y < 9'd216) ||
                           (vga_x >= 10'd46 && vga_x < 10'd108 && vga_y >= 9'd142 && vga_y < 9'd158)) begin
                    vga_color = ((vga_x[2] ^ vga_y[2]) == 1'b1) ? C_LEAF_LIGHT : C_LEAF_DARK;
                end else if (duck_opaque) begin
                    vga_color = duck_pixel;
                end else if (in_sun_core) begin
                    vga_color = C_SUN_CORE;
                end else if (in_sun_halo || in_sun_rays) begin
                    vga_color = C_SUN_GLOW;
                end else if (in_cloud_1) begin
                    vga_color = (vga_y >= 9'd74) ? C_CLOUD_SHADE : C_CLOUD_LIGHT;
                end else if (in_cloud_2) begin
                    vga_color = (vga_y >= 9'd105) ? C_CLOUD_SHADE : C_CLOUD_LIGHT;
                end else begin
                    if (duck_state == D_FLY_AWAY) begin
                        if (vga_y < 9'd120)
                            vga_color = C_RED_TOP;
                        else if (vga_y < 9'd250)
                            vga_color = C_RED_MID;
                        else
                            vga_color = C_RED_LOW;
                    end else begin
                        if (vga_y < 9'd120)
                            vga_color = C_SKY_TOP;
                        else if (vga_y < 9'd250)
                            vga_color = C_SKY_MID;
                        else
                            vga_color = C_SKY_LOW;
                    end
                end
            end
        end
    end

endmodule
