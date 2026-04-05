
-- tb_stage_ex.vhd  –  Unit Testbench for stage_ex.vhd

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_ex is
end entity tb_stage_ex;

architecture sim of tb_stage_ex is

  constant CLK_P : time := 10 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal flush : std_logic := '0';

  -- RR/EX inputs
  signal rrex_pc         : std_logic_vector(WORD_W-1 downto 0) := x"0010";
  signal rrex_val_a      : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal rrex_val_b      : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal rrex_ra         : std_logic_vector(REG_W-1 downto 0)  := "001";
  signal rrex_rb         : std_logic_vector(REG_W-1 downto 0)  := "010";
  signal rrex_rd         : std_logic_vector(REG_W-1 downto 0)  := "011";
  signal rrex_imm6       : std_logic_vector(IMM6_W-1 downto 0) := (others=>'0');
  signal rrex_imm9       : std_logic_vector(IMM9_W-1 downto 0) := (others=>'0');
  signal rrex_use_imm    : std_logic := '0';
  signal rrex_is_load    : std_logic := '0';
  signal rrex_is_store   : std_logic := '0';
  signal rrex_is_branch  : std_logic := '0';
  signal rrex_is_jal     : std_logic := '0';
  signal rrex_is_jlr     : std_logic := '0';
  signal rrex_is_jri     : std_logic := '0';
  signal rrex_is_lli     : std_logic := '0';
  signal rrex_complement : std_logic := '0';
  signal rrex_reg_write  : std_logic := '0';
  signal rrex_upd_flags  : std_logic := '0';
  signal rrex_z_only     : std_logic := '0';
  signal rrex_alu_op     : std_logic_vector(2 downto 0) := ALU_ADD;
  signal rrex_cond       : std_logic_vector(1 downto 0) := CZ_00;
  signal rrex_br_type    : std_logic_vector(1 downto 0) := BR_NONE;
  signal rrex_flags      : std_logic_vector(1 downto 0) := "00";
  signal rrex_valid      : std_logic := '1';
  signal fwd_ex_val      : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal fwd_ex_reg      : std_logic_vector(REG_W-1 downto 0)  := "000";
  signal fwd_ex_en       : std_logic := '0';
  signal fwd_ma_val      : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal fwd_ma_reg      : std_logic_vector(REG_W-1 downto 0)  := "000";
  signal fwd_ma_en       : std_logic := '0';
  signal carry_flag      : std_logic := '0';
  signal branch_taken    : std_logic;
  signal branch_target   : std_logic_vector(WORD_W-1 downto 0);
  signal exma_pc         : std_logic_vector(WORD_W-1 downto 0);
  signal exma_alu_result : std_logic_vector(WORD_W-1 downto 0);
  signal exma_store_data : std_logic_vector(WORD_W-1 downto 0);
  signal exma_rd         : std_logic_vector(REG_W-1 downto 0);
  signal exma_is_load    : std_logic;
  signal exma_is_store   : std_logic;
  signal exma_reg_write  : std_logic;
  signal exma_upd_flags  : std_logic;
  signal exma_z_only     : std_logic;
  signal exma_new_flags  : std_logic_vector(1 downto 0);
  signal exma_valid      : std_logic;

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure clk_cycle is begin
    wait until rising_edge(clk); wait for 1 ns;
  end procedure;



  procedure chk_sl(tc:integer; name:string; got,exp:std_logic;
      signal p:inout integer; signal f:inout integer) is
  begin
    if got=exp then report "TC"&integer'image(tc)&" PASS  "&name severity note; p<=p+1;
    else report "TC"&integer'image(tc)&" FAIL  "&name&
         "  got="&std_logic'image(got)&" exp="&std_logic'image(exp) severity error; f<=f+1;
    end if;
  end procedure;

  procedure chk_slv(tc:integer; name:string; got,exp:std_logic_vector;
      signal p:inout integer; signal f:inout integer) is
  begin
    if got=exp then report "TC"&integer'image(tc)&" PASS  "&name severity note; p<=p+1;
    else report "TC"&integer'image(tc)&" FAIL  "&name&
         "  got="&to_hstring(got)&" exp="&to_hstring(exp) severity error; f<=f+1;
    end if;
  end procedure;

begin

  clk <= not clk after CLK_P/2;

  u_dut : entity work.stage_ex
    port map (
      clk => clk, rst => rst, flush => flush,
      rrex_pc => rrex_pc, rrex_val_a => rrex_val_a, rrex_val_b => rrex_val_b,
      rrex_ra => rrex_ra, rrex_rb => rrex_rb, rrex_rd => rrex_rd,
      rrex_imm6 => rrex_imm6, rrex_imm9 => rrex_imm9,
      rrex_use_imm => rrex_use_imm, rrex_is_load => rrex_is_load,
      rrex_is_store => rrex_is_store, rrex_is_branch => rrex_is_branch,
      rrex_is_jal => rrex_is_jal, rrex_is_jlr => rrex_is_jlr,
      rrex_is_jri => rrex_is_jri, rrex_is_lli => rrex_is_lli,
      rrex_complement => rrex_complement, rrex_reg_write => rrex_reg_write,
      rrex_upd_flags => rrex_upd_flags, rrex_z_only => rrex_z_only,
      rrex_alu_op => rrex_alu_op, rrex_cond => rrex_cond,
      rrex_br_type => rrex_br_type, rrex_flags => rrex_flags,
      rrex_valid => rrex_valid,
      fwd_ex_val => fwd_ex_val, fwd_ex_reg => fwd_ex_reg, fwd_ex_en => fwd_ex_en,
      fwd_ma_val => fwd_ma_val, fwd_ma_reg => fwd_ma_reg, fwd_ma_en => fwd_ma_en,
      carry_flag => carry_flag,
      branch_taken => branch_taken, branch_target => branch_target,
      exma_pc => exma_pc, exma_alu_result => exma_alu_result,
      exma_store_data => exma_store_data, exma_rd => exma_rd,
      exma_is_load => exma_is_load, exma_is_store => exma_is_store,
      exma_reg_write => exma_reg_write, exma_upd_flags => exma_upd_flags,
      exma_z_only => exma_z_only, exma_new_flags => exma_new_flags,
      exma_valid => exma_valid
    );

  process
  begin
    rst <= '1'; wait for CLK_P*2; rst <= '0';


    -- TC1: ADD 5 + 3 = 8 (no forwarding)

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0005"; rrex_val_b <= x"0003";
    rrex_rd <= "011"; rrex_reg_write <= '1'; rrex_upd_flags <= '1';
    rrex_cond <= CZ_00; rrex_valid <= '1'; rrex_ra <= "001"; rrex_rb <= "010";
    clk_cycle;
    chk_slv(1,"ADD result=8",  exma_alu_result, x"0008", pass_cnt,fail_cnt);
    chk_sl (1,"ADD reg_write", exma_reg_write,  '1',     pass_cnt,fail_cnt);
    chk_slv(1,"ADD new_flags", exma_new_flags,  "00",    pass_cnt,fail_cnt); -- C=0 Z=0


    -- TC2: EX→EX forward: RA=R3, fwd_ex provides R3=0x00FF

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0000";  -- stale reg value
    rrex_val_b  <= x"0001";
    rrex_ra <= "011"; rrex_rb <= "001";
    fwd_ex_val <= x"00FF"; fwd_ex_reg <= "011"; fwd_ex_en <= '1';
    rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_slv(2,"FWD EX->EX: 0xFF+1", exma_alu_result, x"0100", pass_cnt,fail_cnt);


    -- TC3: MA→EX forward: RB=R4, fwd_ma provides R4=0x0010

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0005";
    rrex_val_b  <= x"0000";  -- stale
    rrex_ra <= "001"; rrex_rb <= "100";
    fwd_ma_val <= x"0010"; fwd_ma_reg <= "100"; fwd_ma_en <= '1';
    rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_slv(3,"FWD MA->EX: 5+16=21", exma_alu_result, x"0015", pass_cnt,fail_cnt);


    -- TC4: NAND, z_only flag (R5 NAND R6 = 0xFFFF → Z=1 preserved C)

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_NAND; rrex_val_a <= x"0000"; rrex_val_b <= x"0000";
    rrex_upd_flags <= '1'; rrex_z_only <= '1';
    rrex_flags <= "10";  -- current C=1, should be preserved
    rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_slv(4,"NAND 0 NAND 0=0xFFFF", exma_alu_result, x"FFFF", pass_cnt,fail_cnt);
    chk_slv(4,"NAND z_only: C preserved", exma_new_flags, "10",  pass_cnt,fail_cnt);


    -- TC5: LLI PASS B (imm9_zext), result = 0x00FF

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_PASS; rrex_is_lli <= '1';
    rrex_imm9   <= "011111111";  -- 0xFF
    rrex_val_b  <= x"DEAD";  -- should be ignored
    rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_slv(5,"LLI result=0x00FF", exma_alu_result, x"00FF", pass_cnt,fail_cnt);


    -- TC6: Predicated ADD cond=Z, Z=0 → suppressed

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0001"; rrex_val_b <= x"0001";
    rrex_cond <= CZ_Z; rrex_flags <= "00";   -- Z=0 → condition NOT met
    rrex_reg_write <= '1'; rrex_upd_flags <= '1'; rrex_valid <= '1';
    clk_cycle;
    chk_sl(6,"Pred Z=0: reg_write suppressed", exma_reg_write, '0', pass_cnt,fail_cnt);
    chk_sl(6,"Pred Z=0: upd_flags suppressed", exma_upd_flags, '0', pass_cnt,fail_cnt);


    -- TC7: Predicated ADD cond=Z, Z=1 → executed

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0002"; rrex_val_b <= x"0003";
    rrex_cond <= CZ_Z; rrex_flags <= "01";   -- Z=1 → condition met
    rrex_reg_write <= '1'; rrex_valid <= '1';
    clk_cycle;
    chk_sl (7,"Pred Z=1: reg_write enabled", exma_reg_write,  '1',    pass_cnt,fail_cnt);
    chk_slv(7,"Pred Z=1: result=5",          exma_alu_result, x"0005",pass_cnt,fail_cnt);


    -- TC8: Predicated ADD cond=C, C=1 → executed

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0001"; rrex_val_b <= x"0001";
    rrex_cond <= CZ_C; rrex_flags <= "10";   -- C=1
    rrex_reg_write <= '1'; rrex_valid <= '1';
    clk_cycle;
    chk_sl (8,"Pred C=1: executed", exma_reg_write, '1', pass_cnt,fail_cnt);


    -- TC9: Predicated ADD cond=C, C=0 → suppressed

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_val_a <= x"0001"; rrex_val_b <= x"0001";
    rrex_cond <= CZ_C; rrex_flags <= "00";   -- C=0
    rrex_reg_write <= '1'; rrex_valid <= '1';
    clk_cycle;
    chk_sl(9,"Pred C=0: suppressed", exma_reg_write, '0', pass_cnt,fail_cnt);


    -- TC10: ADDC  5 + 3 + carry_flag=1 = 9

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADDC; rrex_val_a <= x"0005"; rrex_val_b <= x"0003";
    carry_flag <= '1'; rrex_cond <= CZ_11; rrex_valid <= '1';
    rrex_reg_write <= '1';
    clk_cycle;
    chk_slv(10,"ADDC 5+3+1=9", exma_alu_result, x"0009", pass_cnt,fail_cnt);


    -- TC11: ACA complement: A + (~B) → 5 + (~3)
    --       ~3 = 0xFFFC, 5 + 0xFFFC = 0x0001 with carry

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_alu_op <= ALU_ADD; rrex_complement <= '1';
    rrex_val_a <= x"0005"; rrex_val_b <= x"0003";
    rrex_cond <= CZ_00; rrex_valid <= '1'; rrex_reg_write <= '1';
    clk_cycle;
    chk_slv(11,"ACA 5+(~3)=0x0001+C", exma_alu_result, x"0001", pass_cnt,fail_cnt);
    chk_slv(11,"ACA carry=1", exma_new_flags(1 downto 1),
            std_logic_vector'("1"), pass_cnt,fail_cnt);


    -- TC12: BEQ taken: R1=R2=5

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_branch <= '1'; rrex_br_type <= BR_BEQ;
    rrex_val_a <= x"0005"; rrex_val_b <= x"0005";
    rrex_pc <= x"0020";
    rrex_imm6 <= "000011";  -- offset=3 → target=0x20+6=0x26
    rrex_alu_op <= ALU_SUB; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl (12,"BEQ taken",          branch_taken,  '1',    pass_cnt,fail_cnt);
    chk_slv(12,"BEQ target=0x0026",  branch_target, x"0026",pass_cnt,fail_cnt);


    -- TC13: BEQ not taken: R1≠R2

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_branch <= '1'; rrex_br_type <= BR_BEQ;
    rrex_val_a <= x"0005"; rrex_val_b <= x"0003";
    rrex_alu_op <= ALU_SUB; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl(13,"BEQ not taken", branch_taken, '0', pass_cnt,fail_cnt);


    -- TC14: BLT taken: A=3 < B=5 (signed)

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_branch <= '1'; rrex_br_type <= BR_BLT;
    rrex_val_a <= x"0003"; rrex_val_b <= x"0005";
    rrex_imm6 <= "000001"; rrex_pc <= x"0030";
    rrex_alu_op <= ALU_SUB; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl(14,"BLT taken", branch_taken, '1', pass_cnt,fail_cnt);


    -- TC15: BLE taken: A=5 = B=5

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_branch <= '1'; rrex_br_type <= BR_BLE;
    rrex_val_a <= x"0005"; rrex_val_b <= x"0005";
    rrex_imm6 <= "000001"; rrex_pc <= x"0030";
    rrex_alu_op <= ALU_SUB; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl(15,"BLE taken (equal)", branch_taken, '1', pass_cnt,fail_cnt);


    -- TC16: JAL  PC=0x0040, imm9=2 → target=0x0040+4=0x0044
    --       link = PC+2 = 0x0042

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_jal <= '1'; rrex_pc <= x"0040";
    rrex_imm9   <= "000000010";  -- imm9=2, target=0x0040+4=0x0044
    rrex_rd <= "111"; rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl (16,"JAL branch_taken",   branch_taken,   '1',    pass_cnt,fail_cnt);
    chk_slv(16,"JAL target=0x0044",  branch_target,  x"0044",pass_cnt,fail_cnt);
    chk_slv(16,"JAL link=0x0042",    exma_alu_result,x"0042",pass_cnt,fail_cnt);


    -- TC17: JLR  PC=0x0050, RA (used as target)=0x1000
    --       link = PC+2 = 0x0052

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_jlr <= '1'; rrex_pc <= x"0050";
    rrex_val_a  <= x"1000";  -- target address in RA (mapped from RB in encoding)
    rrex_rd <= "111"; rrex_reg_write <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl (17,"JLR branch_taken",    branch_taken,   '1',    pass_cnt,fail_cnt);
    chk_slv(17,"JLR target=0x1000",   branch_target,  x"1000",pass_cnt,fail_cnt);
    chk_slv(17,"JLR link=0x0052",     exma_alu_result,x"0052",pass_cnt,fail_cnt);


    -- TC18: JRI  A=0x2000, imm9=4 → target=0x2000+8=0x2008

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_jri <= '1'; rrex_pc <= x"0060";
    rrex_val_a  <= x"2000"; rrex_imm9 <= "000000100";  -- imm9=4, *2=8
    rrex_valid  <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl (18,"JRI branch_taken",   branch_taken,  '1',    pass_cnt,fail_cnt);
    chk_slv(18,"JRI target=0x2008",  branch_target, x"2008",pass_cnt,fail_cnt);


    -- TC19: Flush → output cleared

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_reg_write <= '1'; rrex_valid <= '1'; flush <= '1';
    clk_cycle;
    flush <= '0';
    chk_sl(19,"Flush: valid=0",     exma_valid,    '0', pass_cnt,fail_cnt);
    chk_sl(19,"Flush: reg_write=0", exma_reg_write,'0', pass_cnt,fail_cnt);


    -- TC20: LW → is_load passes through

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_load <= '1'; rrex_alu_op <= ALU_ADD;
    rrex_val_a <= x"0100"; rrex_imm6 <= "000100";  -- addr=0x100+4=0x104
    rrex_use_imm <= '1'; rrex_valid <= '1'; rrex_cond <= CZ_00;
    rrex_reg_write <= '1'; rrex_rd <= "100";
    clk_cycle;
    chk_sl (20,"LW is_load pass",     exma_is_load,   '1',    pass_cnt,fail_cnt);
    chk_slv(20,"LW addr=0x0104",      exma_alu_result,x"0104",pass_cnt,fail_cnt);


    -- TC21: SW → is_store + store_data (b_fwd)

    rrex_is_load<='0'; rrex_is_store<='0'; rrex_is_branch<='0';
    rrex_is_jal<='0'; rrex_is_jlr<='0'; rrex_is_jri<='0';
    rrex_is_lli<='0'; rrex_reg_write<='0'; rrex_upd_flags<='0';
    rrex_z_only<='0'; rrex_use_imm<='0'; rrex_complement<='0';
    rrex_cond<=CZ_00; rrex_br_type<=BR_NONE; rrex_valid<='0';
    fwd_ex_en<='0'; fwd_ma_en<='0'; carry_flag<='0';
    rrex_is_store <= '1'; rrex_alu_op <= ALU_ADD;
    rrex_val_a <= x"0200"; rrex_val_b <= x"FACE";  -- FACE is store data
    rrex_imm6  <= "000010"; rrex_use_imm <= '1';    -- addr = 0x200+2 = 0x202
    rrex_rb <= "011"; -- store data from B (after forwarding)
    rrex_valid <= '1'; rrex_cond <= CZ_00;
    clk_cycle;
    chk_sl (21,"SW is_store pass",   exma_is_store,  '1',    pass_cnt,fail_cnt);
    chk_slv(21,"SW addr=0x0202",     exma_alu_result,x"0202",pass_cnt,fail_cnt);
    chk_slv(21,"SW store_data=FACE", exma_store_data,x"FACE",pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_EX TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL STAGE_EX TESTS PASSED" severity note;
    else report "SOME STAGE_EX TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;