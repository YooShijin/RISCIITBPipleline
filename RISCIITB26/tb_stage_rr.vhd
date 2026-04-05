--
-- tb_stage_rr.vhd  –  Unit Testbench for stage_rr.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_rr is
end entity tb_stage_rr;

architecture sim of tb_stage_rr is

  constant CLK_P : time := 10 ns;

  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal flush          : std_logic := '0';
  signal stall          : std_logic := '0';

  -- ID/RR inputs
  signal idrr_pc        : std_logic_vector(WORD_W-1 downto 0) := x"0000";
  signal idrr_ra        : std_logic_vector(REG_W-1 downto 0)  := "001";
  signal idrr_rb        : std_logic_vector(REG_W-1 downto 0)  := "010";
  signal idrr_rd        : std_logic_vector(REG_W-1 downto 0)  := "011";
  signal idrr_imm6      : std_logic_vector(IMM6_W-1 downto 0) := "000101";
  signal idrr_imm9      : std_logic_vector(IMM9_W-1 downto 0) := "000000100";
  signal idrr_use_imm   : std_logic := '1';
  signal idrr_is_load   : std_logic := '0';
  signal idrr_is_store  : std_logic := '0';
  signal idrr_is_branch : std_logic := '0';
  signal idrr_is_jal    : std_logic := '0';
  signal idrr_is_jlr    : std_logic := '0';
  signal idrr_is_jri    : std_logic := '0';
  signal idrr_is_lli    : std_logic := '0';
  signal idrr_complement: std_logic := '0';
  signal idrr_reg_write : std_logic := '1';
  signal idrr_upd_flags : std_logic := '1';
  signal idrr_z_only    : std_logic := '0';
  signal idrr_alu_op    : std_logic_vector(2 downto 0)  := ALU_ADD;
  signal idrr_cond      : std_logic_vector(1 downto 0)  := CZ_00;
  signal idrr_br_type   : std_logic_vector(1 downto 0)  := BR_NONE;
  signal idrr_valid     : std_logic := '0';
  signal rf_val_a       : std_logic_vector(WORD_W-1 downto 0) := x"1111";
  signal rf_val_b       : std_logic_vector(WORD_W-1 downto 0) := x"2222";
  signal flags_in       : std_logic_vector(1 downto 0) := "00";

  -- RR/EX outputs
  signal rrex_pc        : std_logic_vector(WORD_W-1 downto 0);
  signal rrex_val_a     : std_logic_vector(WORD_W-1 downto 0);
  signal rrex_val_b     : std_logic_vector(WORD_W-1 downto 0);
  signal rrex_ra        : std_logic_vector(REG_W-1 downto 0);
  signal rrex_rb        : std_logic_vector(REG_W-1 downto 0);
  signal rrex_rd        : std_logic_vector(REG_W-1 downto 0);
  signal rrex_imm6      : std_logic_vector(IMM6_W-1 downto 0);
  signal rrex_imm9      : std_logic_vector(IMM9_W-1 downto 0);
  signal rrex_use_imm   : std_logic;
  signal rrex_is_load   : std_logic;
  signal rrex_is_store  : std_logic;
  signal rrex_is_branch : std_logic;
  signal rrex_is_jal    : std_logic;
  signal rrex_is_jlr    : std_logic;
  signal rrex_is_jri    : std_logic;
  signal rrex_is_lli    : std_logic;
  signal rrex_complement: std_logic;
  signal rrex_reg_write : std_logic;
  signal rrex_upd_flags : std_logic;
  signal rrex_z_only    : std_logic;
  signal rrex_alu_op    : std_logic_vector(2 downto 0);
  signal rrex_cond      : std_logic_vector(1 downto 0);
  signal rrex_br_type   : std_logic_vector(1 downto 0);
  signal rrex_flags     : std_logic_vector(1 downto 0);
  signal rrex_valid     : std_logic;

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure clk_cycle is
  begin wait until rising_edge(clk); wait for 1 ns; end procedure;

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

  u_dut : entity work.stage_rr
    port map (
      clk => clk, rst => rst, flush => flush, stall => stall,
      idrr_pc => idrr_pc,           idrr_ra => idrr_ra,
      idrr_rb => idrr_rb,           idrr_rd => idrr_rd,
      idrr_imm6 => idrr_imm6,       idrr_imm9 => idrr_imm9,
      idrr_use_imm => idrr_use_imm, idrr_is_load => idrr_is_load,
      idrr_is_store => idrr_is_store, idrr_is_branch => idrr_is_branch,
      idrr_is_jal => idrr_is_jal,   idrr_is_jlr => idrr_is_jlr,
      idrr_is_jri => idrr_is_jri,   idrr_is_lli => idrr_is_lli,
      idrr_complement => idrr_complement, idrr_reg_write => idrr_reg_write,
      idrr_upd_flags => idrr_upd_flags,   idrr_z_only => idrr_z_only,
      idrr_alu_op => idrr_alu_op,   idrr_cond => idrr_cond,
      idrr_br_type => idrr_br_type, idrr_valid => idrr_valid,
      rf_val_a => rf_val_a,         rf_val_b => rf_val_b,
      flags_in => flags_in,
      rrex_pc => rrex_pc,           rrex_val_a => rrex_val_a,
      rrex_val_b => rrex_val_b,     rrex_ra => rrex_ra,
      rrex_rb => rrex_rb,           rrex_rd => rrex_rd,
      rrex_imm6 => rrex_imm6,       rrex_imm9 => rrex_imm9,
      rrex_use_imm => rrex_use_imm, rrex_is_load => rrex_is_load,
      rrex_is_store => rrex_is_store, rrex_is_branch => rrex_is_branch,
      rrex_is_jal => rrex_is_jal,   rrex_is_jlr => rrex_is_jlr,
      rrex_is_jri => rrex_is_jri,   rrex_is_lli => rrex_is_lli,
      rrex_complement => rrex_complement, rrex_reg_write => rrex_reg_write,
      rrex_upd_flags => rrex_upd_flags,   rrex_z_only => rrex_z_only,
      rrex_alu_op => rrex_alu_op,   rrex_cond => rrex_cond,
      rrex_br_type => rrex_br_type, rrex_flags => rrex_flags,
      rrex_valid => rrex_valid
    );

  process
  begin
    rst <= '1'; wait for CLK_P*2; rst <= '0';


    -- TC1: Normal latch – all fields pass through

    idrr_pc <= x"0010"; idrr_ra <= "001"; idrr_rb <= "010";
    idrr_rd <= "011"; idrr_imm6 <= "000101"; idrr_imm9 <= "000000100";
    idrr_use_imm <= '1'; idrr_reg_write <= '1'; idrr_upd_flags <= '1';
    idrr_alu_op <= ALU_ADD; idrr_cond <= CZ_00; idrr_br_type <= BR_NONE;
    idrr_is_load <= '0'; idrr_is_store <= '0'; idrr_z_only <= '0';
    idrr_complement <= '0'; idrr_valid <= '1';
    rf_val_a <= x"AAAA"; rf_val_b <= x"BBBB";
    flags_in <= "11";
    clk_cycle;
    chk_slv(1,"pc latched",    rrex_pc,       x"0010",    pass_cnt,fail_cnt);
    chk_slv(1,"val_a latched", rrex_val_a,    x"AAAA",    pass_cnt,fail_cnt);
    chk_slv(1,"val_b latched", rrex_val_b,    x"BBBB",    pass_cnt,fail_cnt);
    chk_slv(1,"ra latched",    rrex_ra,       "001",      pass_cnt,fail_cnt);
    chk_slv(1,"rb latched",    rrex_rb,       "010",      pass_cnt,fail_cnt);
    chk_slv(1,"rd latched",    rrex_rd,       "011",      pass_cnt,fail_cnt);
    chk_slv(1,"imm6 latched",  rrex_imm6,     "000101",   pass_cnt,fail_cnt);
    chk_slv(1,"imm9 latched",  rrex_imm9,     "000000100",pass_cnt,fail_cnt);
    chk_sl (1,"use_imm",       rrex_use_imm,  '1',        pass_cnt,fail_cnt);
    chk_sl (1,"reg_write",     rrex_reg_write,'1',        pass_cnt,fail_cnt);
    chk_sl (1,"upd_flags",     rrex_upd_flags,'1',        pass_cnt,fail_cnt);
    chk_slv(1,"alu_op",        rrex_alu_op,   ALU_ADD,    pass_cnt,fail_cnt);
    chk_slv(1,"flags snapshot",rrex_flags,    "11",       pass_cnt,fail_cnt);
    chk_sl (1,"valid=1",       rrex_valid,    '1',        pass_cnt,fail_cnt);


    -- TC2: Flush clears valid and write-enables

    idrr_valid <= '1'; flush <= '1';
    clk_cycle;
    flush <= '0';
    chk_sl(2,"Flush: valid=0",     rrex_valid,    '0',pass_cnt,fail_cnt);
    chk_sl(2,"Flush: reg_write=0", rrex_reg_write,'0',pass_cnt,fail_cnt);
    chk_sl(2,"Flush: is_load=0",   rrex_is_load,  '0',pass_cnt,fail_cnt);
    chk_sl(2,"Flush: is_store=0",  rrex_is_store, '0',pass_cnt,fail_cnt);


    -- TC3: Stall holds previous output

    -- First set up a known state
    idrr_rd <= "100"; idrr_reg_write <= '1'; idrr_valid <= '1';
    rf_val_a <= x"CCCC";
    clk_cycle;  -- latch rd=R4, val_a=CCCC
    chk_slv(3,"Pre-stall rd=R4",   rrex_rd,    "100",  pass_cnt,fail_cnt);
    chk_slv(3,"Pre-stall val_a",   rrex_val_a, x"CCCC",pass_cnt,fail_cnt);

    -- Now stall with different inputs
    idrr_rd <= "111"; rf_val_a <= x"DEAD"; stall <= '1';
    clk_cycle;
    stall <= '0';
    chk_slv(3,"Stall: rd frozen R4",  rrex_rd,    "100",  pass_cnt,fail_cnt);
    chk_slv(3,"Stall: val_a frozen",  rrex_val_a, x"CCCC",pass_cnt,fail_cnt);


    -- TC4: Register values latched correctly

    idrr_ra <= "101"; idrr_rb <= "110";
    rf_val_a <= x"5A5A"; rf_val_b <= x"A5A5";
    idrr_valid <= '1';
    clk_cycle;
    chk_slv(4,"val_a=0x5A5A", rrex_val_a, x"5A5A", pass_cnt,fail_cnt);
    chk_slv(4,"val_b=0xA5A5", rrex_val_b, x"A5A5", pass_cnt,fail_cnt);
    chk_slv(4,"ra latched",   rrex_ra,    "101",   pass_cnt,fail_cnt);
    chk_slv(4,"rb latched",   rrex_rb,    "110",   pass_cnt,fail_cnt);


    -- TC5: Flags snapshot: C=1 Z=0

    flags_in <= "10"; idrr_valid <= '1';
    clk_cycle;
    chk_slv(5,"Flags C=1 Z=0", rrex_flags, "10", pass_cnt,fail_cnt);

    -- TC5b: Flags C=0 Z=1
    flags_in <= "01";
    clk_cycle;
    chk_slv(5,"Flags C=0 Z=1", rrex_flags, "01", pass_cnt,fail_cnt);


    -- TC6: Pipeline of 3 consecutive instructions

    idrr_rd <= "001"; rf_val_a <= x"0001"; idrr_valid <= '1';
    clk_cycle;
    chk_slv(6,"Pipe instr1 rd", rrex_rd, "001", pass_cnt,fail_cnt);

    idrr_rd <= "010"; rf_val_a <= x"0002";
    clk_cycle;
    chk_slv(6,"Pipe instr2 rd", rrex_rd, "010", pass_cnt,fail_cnt);

    idrr_rd <= "011"; rf_val_a <= x"0003";
    clk_cycle;
    chk_slv(6,"Pipe instr3 rd", rrex_rd, "011", pass_cnt,fail_cnt);


    -- TC7: Flush then resume

    flush <= '1'; idrr_valid <= '1';
    clk_cycle;
    flush <= '0';
    chk_sl(7,"Flush: valid=0", rrex_valid, '0', pass_cnt,fail_cnt);

    idrr_rd <= "101"; rf_val_a <= x"CAFE"; idrr_valid <= '1';
    clk_cycle;
    chk_sl (7,"Resume: valid=1",    rrex_valid, '1',    pass_cnt,fail_cnt);
    chk_slv(7,"Resume: rd=R5",      rrex_rd,    "101",  pass_cnt,fail_cnt);
    chk_slv(7,"Resume: val_a=CAFE", rrex_val_a, x"CAFE",pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_RR TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL STAGE_RR TESTS PASSED" severity note;
    else report "SOME STAGE_RR TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;
