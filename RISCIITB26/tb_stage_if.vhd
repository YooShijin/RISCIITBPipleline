-- 
-- tb_stage_if.vhd  –  Unit Testbench for stage_if.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_if is
end entity tb_stage_if;

architecture sim of tb_stage_if is

  constant CLK_P : time := 10 ns;

  signal clk           : std_logic := '0';
  signal rst           : std_logic := '1';
  signal stall         : std_logic := '0';
  signal flush         : std_logic := '0';
  signal branch_taken  : std_logic := '0';
  signal branch_target : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal imem_addr     : std_logic_vector(WORD_W-1 downto 0);
  signal imem_data     : std_logic_vector(WORD_W-1 downto 0) := x"1234";
  signal ifid_pc       : std_logic_vector(WORD_W-1 downto 0);
  signal ifid_instr    : std_logic_vector(WORD_W-1 downto 0);
  signal ifid_valid    : std_logic;

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure clk_cycle is
  begin wait until rising_edge(clk); wait for 1 ns; end procedure;

  procedure check_slv(tc:integer; name:string;
      got,exp: std_logic_vector;
      signal p:inout integer; signal f:inout integer) is
  begin
    if got=exp then report "TC"&integer'image(tc)&" PASS  "&name severity note; p<=p+1;
    else report "TC"&integer'image(tc)&" FAIL  "&name&
         "  got="&to_hstring(got)&" exp="&to_hstring(exp) severity error; f<=f+1;
    end if;
  end procedure;

  procedure check_sl(tc:integer; name:string;
      got,exp: std_logic;
      signal p:inout integer; signal f:inout integer) is
  begin
    if got=exp then report "TC"&integer'image(tc)&" PASS  "&name severity note; p<=p+1;
    else report "TC"&integer'image(tc)&" FAIL  "&name&
         "  got="&std_logic'image(got)&" exp="&std_logic'image(exp) severity error; f<=f+1;
    end if;
  end procedure;

begin

  clk <= not clk after CLK_P/2;

  u_dut : entity work.stage_if
    port map (
      clk => clk, rst => rst,
      stall => stall, flush => flush,
      branch_taken  => branch_taken,
      branch_target => branch_target,
      imem_addr => imem_addr, imem_data => imem_data,
      ifid_pc   => ifid_pc,  ifid_instr => ifid_instr,
      ifid_valid => ifid_valid
    );

  process
  begin
    -- Reset
    rst <= '1'; wait for CLK_P*2; rst <= '0';

    -- TC1: Normal fetch – PC=0,2,4,6 on consecutive cycles
    -- imem_data = 0x1234 always (ROM stub)
    -- After reset deassert, first rising edge latches PC=0
    imem_data <= x"AAA0";
    clk_cycle;   -- cycle 1: fetch at PC=0 → ifid_pc=0, PC becomes 2
    check_slv(1,"PC=0x0000 fetched", ifid_pc,   x"0000", pass_cnt,fail_cnt);
    check_slv(1,"instr=0xAAA0",      ifid_instr, x"AAA0", pass_cnt,fail_cnt);
    check_sl (1,"valid=1",           ifid_valid, '1',     pass_cnt,fail_cnt);

    imem_data <= x"AAA2";
    clk_cycle;   -- cycle 2: fetch at PC=2
    check_slv(1,"PC=0x0002 fetched", ifid_pc,   x"0002", pass_cnt,fail_cnt);
    check_slv(1,"instr=0xAAA2",      ifid_instr, x"AAA2", pass_cnt,fail_cnt);

    imem_data <= x"AAA4";
    clk_cycle;   -- cycle 3: fetch at PC=4
    check_slv(1,"PC=0x0004 fetched", ifid_pc,   x"0004", pass_cnt,fail_cnt);

    -- TC2: Stall for 2 cycles – PC and registers frozen
    imem_data <= x"BBBB";
    stall <= '1';
    clk_cycle;   -- stalled: nothing should change
    check_slv(2,"Stall: PC still 0x0004", ifid_pc, x"0004", pass_cnt,fail_cnt);
    check_slv(2,"Stall: instr frozen",    ifid_instr, x"AAA4", pass_cnt,fail_cnt);
    clk_cycle;   -- second stall cycle
    check_slv(2,"Stall2: PC still 0x0004", ifid_pc, x"0004", pass_cnt,fail_cnt);
    stall <= '0';

    -- Resume: next fetch should be PC=6 (was held at 4, +2 = 6 on resume)
    imem_data <= x"AAA6";
    clk_cycle;
    check_slv(2,"Resume after stall PC=0x0006", ifid_pc, x"0006", pass_cnt,fail_cnt);

    -- TC3: Flush without branch_taken → valid=0, PC still +2
    imem_data <= x"CCCC";
    flush <= '1'; branch_taken <= '0';
    clk_cycle;
    flush <= '0';
    check_sl (3,"Flush: valid=0",    ifid_valid,  '0',     pass_cnt,fail_cnt);

    -- TC4: Flush + branch_taken → valid=0, PC redirected to target
    imem_data <= x"DDDD";
    flush <= '1'; branch_taken <= '1'; branch_target <= x"0020";
    clk_cycle;
    flush <= '0'; branch_taken <= '0';
    check_sl (4,"Branch: valid=0", ifid_valid, '0',    pass_cnt,fail_cnt);
    -- Next fetch should come from 0x0020
    imem_data <= x"EEE0";
    clk_cycle;
    check_slv(4,"After branch PC=0x0020", ifid_pc, x"0020", pass_cnt,fail_cnt);
    check_slv(4,"After branch instr",     ifid_instr, x"EEE0", pass_cnt,fail_cnt);
    check_sl (4,"After branch valid=1",   ifid_valid, '1',    pass_cnt,fail_cnt);

    -- TC5: Normal sequential from 0x0020 onwards
    imem_data <= x"EEE2";
    clk_cycle;
    check_slv(5,"Sequential PC=0x0022", ifid_pc, x"0022", pass_cnt,fail_cnt);

    -- TC6: Stall then resume resumes from correct PC
    imem_data <= x"FF00";
    stall <= '1'; clk_cycle; clk_cycle;   -- 2 stall cycles
    check_slv(6,"Stall: PC=0x0022 frozen", ifid_pc, x"0022", pass_cnt,fail_cnt);
    stall <= '0';
    imem_data <= x"FF24";
    clk_cycle;
    check_slv(6,"Resume PC=0x0024", ifid_pc, x"0024", pass_cnt,fail_cnt);

    -- TC7: Reset mid-run → PC back to 0
    rst <= '1'; clk_cycle; rst <= '0';
    imem_data <= x"0000";
    clk_cycle;
    check_slv(7,"After reset PC=0x0000", ifid_pc, x"0000", pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_IF TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt = 0 then report "ALL STAGE_IF TESTS PASSED" severity note;
    else report "SOME STAGE_IF TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;
