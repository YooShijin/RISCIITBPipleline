
-- tb_stage_wb.vhd  –  Unit Testbench for stage_wb.vhd

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_wb is
end entity tb_stage_wb;

architecture sim of tb_stage_wb is

  constant CLK_P : time := 10 ns;
  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal mawb_result    : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal mawb_rd        : std_logic_vector(REG_W-1 downto 0)  := "000";
  signal mawb_reg_write : std_logic := '0';
  signal mawb_upd_flags : std_logic := '0';
  signal mawb_z_only    : std_logic := '0';
  signal mawb_new_flags : std_logic_vector(1 downto 0) := "00";
  signal mawb_valid     : std_logic := '0';
  signal rf_wr_en       : std_logic;
  signal rf_wr_addr     : std_logic_vector(REG_W-1 downto 0);
  signal rf_wr_data     : std_logic_vector(WORD_W-1 downto 0);
  signal flags_wr       : std_logic;
  signal flags_z_only   : std_logic;
  signal new_flags      : std_logic_vector(1 downto 0);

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

  u_dut : entity work.stage_wb
    port map (
      clk => clk, rst => rst,
      mawb_result => mawb_result, mawb_rd => mawb_rd,
      mawb_reg_write => mawb_reg_write, mawb_upd_flags => mawb_upd_flags,
      mawb_z_only => mawb_z_only, mawb_new_flags => mawb_new_flags,
      mawb_valid => mawb_valid,
      rf_wr_en => rf_wr_en, rf_wr_addr => rf_wr_addr, rf_wr_data => rf_wr_data,
      flags_wr => flags_wr, flags_z_only => flags_z_only, new_flags => new_flags
    );

  process
  begin
    rst <= '1'; wait for CLK_P*2; rst <= '0';

    -- TC1: Normal register write
    mawb_result    <= x"1234";
    mawb_rd        <= "011";
    mawb_reg_write <= '1';
    mawb_upd_flags <= '0';
    mawb_valid     <= '1';
    clk_cycle;
    chk_sl (1,"rf_wr_en=1",      rf_wr_en,   '1',    pass_cnt,fail_cnt);
    chk_slv(1,"rf_wr_addr=R3",   rf_wr_addr, "011",  pass_cnt,fail_cnt);
    chk_slv(1,"rf_wr_data=1234", rf_wr_data, x"1234",pass_cnt,fail_cnt);
    chk_sl (1,"flags_wr=0",      flags_wr,   '0',    pass_cnt,fail_cnt);

    -- TC2: reg_write=0 → rf_wr_en=0
    mawb_reg_write <= '0'; mawb_valid <= '1';
    clk_cycle;
    chk_sl(2,"rw=0: rf_wr_en=0", rf_wr_en, '0', pass_cnt,fail_cnt);

    -- TC3: valid=0 → rf_wr_en=0 regardless of reg_write
    mawb_reg_write <= '1'; mawb_valid <= '0';
    clk_cycle;
    chk_sl(3,"valid=0: rf_wr_en=0", rf_wr_en, '0', pass_cnt,fail_cnt);

    -- TC4: Flag update – both C and Z (z_only=0)
    mawb_upd_flags <= '1'; mawb_z_only <= '0';
    mawb_new_flags <= "11"; mawb_valid <= '1'; mawb_reg_write <= '0';
    clk_cycle;
    chk_sl (4,"flags_wr=1",      flags_wr,     '1',  pass_cnt,fail_cnt);
    chk_sl (4,"z_only=0",        flags_z_only, '0',  pass_cnt,fail_cnt);
    chk_slv(4,"new_flags=11",    new_flags,    "11", pass_cnt,fail_cnt);

    -- TC5: Flag update Z only (z_only=1)
    mawb_upd_flags <= '1'; mawb_z_only <= '1';
    mawb_new_flags <= "01"; mawb_valid <= '1';
    clk_cycle;
    chk_sl (5,"flags_wr=1",    flags_wr,     '1',  pass_cnt,fail_cnt);
    chk_sl (5,"z_only=1",      flags_z_only, '1',  pass_cnt,fail_cnt);
    chk_slv(5,"new_flags=01",  new_flags,    "01", pass_cnt,fail_cnt);

    -- TC6: upd_flags=0 → flags_wr=0
    mawb_upd_flags <= '0'; mawb_valid <= '1';
    clk_cycle;
    chk_sl(6,"upd_flags=0: flags_wr=0", flags_wr, '0', pass_cnt,fail_cnt);

    -- TC7: valid=0 → flags_wr=0 regardless of upd_flags
    mawb_upd_flags <= '1'; mawb_valid <= '0';
    clk_cycle;
    chk_sl(7,"valid=0: flags_wr=0", flags_wr, '0', pass_cnt,fail_cnt);

    -- TC8: Back-to-back writes to R1 then R2
    mawb_reg_write <= '1'; mawb_valid <= '1';
    mawb_result <= x"AAAA"; mawb_rd <= "001";
    clk_cycle;
    chk_sl (8,"B2B wr_en1",  rf_wr_en,   '1',    pass_cnt,fail_cnt);
    chk_slv(8,"B2B addr1=1", rf_wr_addr, "001",  pass_cnt,fail_cnt);
    chk_slv(8,"B2B data1",   rf_wr_data, x"AAAA",pass_cnt,fail_cnt);

    mawb_result <= x"BBBB"; mawb_rd <= "010";
    clk_cycle;
    chk_sl (8,"B2B wr_en2",  rf_wr_en,   '1',    pass_cnt,fail_cnt);
    chk_slv(8,"B2B addr2=2", rf_wr_addr, "010",  pass_cnt,fail_cnt);
    chk_slv(8,"B2B data2",   rf_wr_data, x"BBBB",pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_WB TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL STAGE_WB TESTS PASSED" severity note;
    else report "SOME STAGE_WB TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;
