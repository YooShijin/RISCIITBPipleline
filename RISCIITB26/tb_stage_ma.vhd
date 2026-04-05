--
-- tb_stage_ma.vhd  –  Unit Testbench for stage_ma.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_ma is
end entity tb_stage_ma;

architecture sim of tb_stage_ma is

  constant CLK_P : time := 10 ns;
  signal clk             : std_logic := '0';
  signal rst             : std_logic := '1';
  signal exma_pc         : std_logic_vector(WORD_W-1 downto 0) := x"0010";
  signal exma_alu_result : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal exma_store_data : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal exma_rd         : std_logic_vector(REG_W-1 downto 0)  := "001";
  signal exma_is_load    : std_logic := '0';
  signal exma_is_store   : std_logic := '0';
  signal exma_reg_write  : std_logic := '0';
  signal exma_upd_flags  : std_logic := '0';
  signal exma_z_only     : std_logic := '0';
  signal exma_new_flags  : std_logic_vector(1 downto 0) := "00";
  signal exma_valid      : std_logic := '0';
  signal dmem_wr_en      : std_logic;
  signal dmem_addr       : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_wr_data    : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_rd_data    : std_logic_vector(WORD_W-1 downto 0) := x"ABCD";
  signal mawb_pc         : std_logic_vector(WORD_W-1 downto 0);
  signal mawb_result     : std_logic_vector(WORD_W-1 downto 0);
  signal mawb_rd         : std_logic_vector(REG_W-1 downto 0);
  signal mawb_reg_write  : std_logic;
  signal mawb_upd_flags  : std_logic;
  signal mawb_z_only     : std_logic;
  signal mawb_new_flags  : std_logic_vector(1 downto 0);
  signal mawb_valid      : std_logic;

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

  u_dut : entity work.stage_ma
    port map (
      clk => clk, rst => rst,
      exma_pc => exma_pc, exma_alu_result => exma_alu_result,
      exma_store_data => exma_store_data, exma_rd => exma_rd,
      exma_is_load => exma_is_load, exma_is_store => exma_is_store,
      exma_reg_write => exma_reg_write, exma_upd_flags => exma_upd_flags,
      exma_z_only => exma_z_only, exma_new_flags => exma_new_flags,
      exma_valid => exma_valid,
      dmem_wr_en => dmem_wr_en, dmem_addr => dmem_addr,
      dmem_wr_data => dmem_wr_data, dmem_rd_data => dmem_rd_data,
      mawb_pc => mawb_pc, mawb_result => mawb_result,
      mawb_rd => mawb_rd, mawb_reg_write => mawb_reg_write,
      mawb_upd_flags => mawb_upd_flags, mawb_z_only => mawb_z_only,
      mawb_new_flags => mawb_new_flags, mawb_valid => mawb_valid
    );

  process
  begin
    rst <= '1'; wait for CLK_P*2; rst <= '0';


    -- TC1: ALU pass-through (ADD result)

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"1234"; exma_rd <= "011";
    exma_reg_write  <= '1'; exma_valid <= '1'; exma_upd_flags <= '1';
    exma_new_flags  <= "10";
    clk_cycle;
    chk_slv(1,"Passthru result", mawb_result,    x"1234", pass_cnt,fail_cnt);
    chk_slv(1,"Passthru rd",     mawb_rd,        "011",   pass_cnt,fail_cnt);
    chk_sl (1,"Passthru rw",     mawb_reg_write, '1',     pass_cnt,fail_cnt);
    chk_sl (1,"Passthru valid",  mawb_valid,     '1',     pass_cnt,fail_cnt);
    chk_slv(1,"Passthru flags",  mawb_new_flags, "10",    pass_cnt,fail_cnt);
    chk_sl (1,"No mem write",    dmem_wr_en,     '0',     pass_cnt,fail_cnt);


    -- TC2: LW – result comes from dmem_rd_data

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"0100";  -- memory address
    exma_rd         <= "100";
    exma_is_load    <= '1'; exma_reg_write <= '1'; exma_valid <= '1';
    dmem_rd_data    <= x"BEEF";
    clk_cycle;
    chk_slv(2,"LW result=dmem", mawb_result,   x"BEEF", pass_cnt,fail_cnt);
    chk_sl (2,"LW reg_write",   mawb_reg_write,'1',     pass_cnt,fail_cnt);
    chk_sl (2,"LW no dmem_wr",  dmem_wr_en,    '0',     pass_cnt,fail_cnt);
    -- dmem_addr driven combinationally
    chk_slv(2,"LW dmem_addr",   dmem_addr,     x"0100", pass_cnt,fail_cnt);


    -- TC3: SW – dmem_wr_en=1, addr and data correct

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"0200";  -- store address
    exma_store_data <= x"CAFE";  -- store data
    exma_is_store   <= '1'; exma_valid <= '1';
    clk_cycle;
    chk_sl (3,"SW dmem_wr_en",  dmem_wr_en,   '1',    pass_cnt,fail_cnt);
    chk_slv(3,"SW addr",        dmem_addr,    x"0200",pass_cnt,fail_cnt);
    chk_slv(3,"SW wr_data",     dmem_wr_data, x"CAFE",pass_cnt,fail_cnt);


    -- TC4: SW – reg_write=0 suppressed by EX (no writeback)

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_is_store  <= '1'; exma_reg_write <= '0'; exma_valid <= '1';
    exma_alu_result<= x"0300"; exma_store_data <= x"1234";
    clk_cycle;
    chk_sl(4,"SW no reg_write", mawb_reg_write,'0', pass_cnt,fail_cnt);


    -- TC5: Flags carry-through: upd_flags, z_only, new_flags

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"0005"; exma_rd <= "001";
    exma_reg_write  <= '1'; exma_upd_flags <= '1';
    exma_z_only     <= '1'; exma_new_flags <= "01"; -- Z=1, C ignored
    exma_valid <= '1';
    clk_cycle;
    chk_sl (5,"Flags upd_flags",  mawb_upd_flags, '1',  pass_cnt,fail_cnt);
    chk_sl (5,"Flags z_only",     mawb_z_only,    '1',  pass_cnt,fail_cnt);
    chk_slv(5,"Flags new_flags",  mawb_new_flags, "01", pass_cnt,fail_cnt);


    -- TC6: valid=0 → mawb_valid=0, reg_write=0

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"9999"; exma_reg_write <= '1'; exma_valid <= '0';
    clk_cycle;
    chk_sl(6,"valid=0: mawb_valid=0",     mawb_valid,    '0', pass_cnt,fail_cnt);
    chk_sl(6,"valid=0: mawb_reg_write=0", mawb_reg_write,'0', pass_cnt,fail_cnt);


    -- TC7: Back-to-back pass-through

    exma_is_load  <= '0'; exma_is_store  <= '0';
    exma_reg_write<= '0'; exma_upd_flags <= '0';
    exma_z_only   <= '0'; exma_valid     <= '0';
    exma_new_flags<= "00";
    exma_alu_result <= x"0001"; exma_rd <= "001";
    exma_reg_write  <= '1'; exma_valid <= '1';
    clk_cycle;
    chk_slv(7,"B2B instr1", mawb_result, x"0001", pass_cnt,fail_cnt);
    chk_slv(7,"B2B rd",     mawb_rd,     "001",   pass_cnt,fail_cnt);

    exma_alu_result <= x"0002"; exma_rd <= "010";
    clk_cycle;
    chk_slv(7,"B2B instr2", mawb_result, x"0002", pass_cnt,fail_cnt);
    chk_slv(7,"B2B rd2",    mawb_rd,     "010",   pass_cnt,fail_cnt);

    exma_alu_result <= x"0003"; exma_rd <= "011";
    clk_cycle;
    chk_slv(7,"B2B instr3", mawb_result, x"0003", pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_MA TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL STAGE_MA TESTS PASSED" severity note;
    else report "SOME STAGE_MA TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;