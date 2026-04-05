
-- tb_reg_file.vhd  –  Unit Testbench for reg_file.vhd

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_reg_file is
end entity tb_reg_file;

architecture sim of tb_reg_file is

  constant CLK_P : time := 10 ns;

  signal clk      : std_logic := '0';
  signal rst      : std_logic := '1';
  signal rda_addr : std_logic_vector(REG_W-1 downto 0) := "000";
  signal rda_data : std_logic_vector(WORD_W-1 downto 0);
  signal rdb_addr : std_logic_vector(REG_W-1 downto 0) := "000";
  signal rdb_data : std_logic_vector(WORD_W-1 downto 0);
  signal rdc_addr : std_logic_vector(REG_W-1 downto 0) := "000";
  signal rdc_data : std_logic_vector(WORD_W-1 downto 0);
  signal wr_en    : std_logic := '0';
  signal wr_addr  : std_logic_vector(REG_W-1 downto 0) := "000";
  signal wr_data  : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal pc_out   : std_logic_vector(WORD_W-1 downto 0);
  signal pc_in    : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal pc_wr    : std_logic := '0';

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure check_slv(
    tc   : integer;
    name : string;
    got  : std_logic_vector;
    exp  : std_logic_vector;
    signal p : inout integer;
    signal f : inout integer) is
  begin
    if got = exp then
      report "TC" & integer'image(tc) & " PASS  " & name severity note;
      p <= p + 1;
    else
      report "TC" & integer'image(tc) & " FAIL  " & name &
             "  got=" & to_hstring(got) & " exp=" & to_hstring(exp)
             severity error;
      f <= f + 1;
    end if;
  end procedure;

  procedure clk_cycle is
  begin
    wait until rising_edge(clk);
    wait for 1 ns;
  end procedure;

begin

  clk <= not clk after CLK_P / 2;

  u_dut : entity work.reg_file
    port map (
      clk      => clk, rst => rst,
      rda_addr => rda_addr, rda_data => rda_data,
      rdb_addr => rdb_addr, rdb_data => rdb_data,
      rdc_addr => rdc_addr, rdc_data => rdc_data,
      wr_en    => wr_en,  wr_addr => wr_addr, wr_data => wr_data,
      pc_out   => pc_out, pc_in   => pc_in,   pc_wr   => pc_wr
    );

  process
  begin

    -- TC1: Reset → all registers = 0

    rst <= '1'; wait for CLK_P * 2;
    rst <= '0'; wait for 1 ns;
    rda_addr <= "001";
    wait for 1 ns;
    check_slv(1,"Reset R1=0", rda_data, x"0000", pass_cnt, fail_cnt);
    rda_addr <= "111";
    wait for 1 ns;
    check_slv(1,"Reset R7=0", rda_data, x"0000", pass_cnt, fail_cnt);


    -- TC2: Write R1 = 0x1111, read via port A

    wr_en <= '1'; wr_addr <= "001"; wr_data <= x"1111";
    clk_cycle;
    wr_en <= '0';
    rda_addr <= "001";
    wait for 1 ns;
    check_slv(2,"Write/Read R1 portA", rda_data, x"1111", pass_cnt, fail_cnt);


    -- TC3: Write R2 = 0x2222, read via port B

    wr_en <= '1'; wr_addr <= "010"; wr_data <= x"2222";
    clk_cycle;
    wr_en <= '0';
    rdb_addr <= "010";
    wait for 1 ns;
    check_slv(3,"Write/Read R2 portB", rdb_data, x"2222", pass_cnt, fail_cnt);


    -- TC4: Write R3 = 0x3333, read via port C

    wr_en <= '1'; wr_addr <= "011"; wr_data <= x"3333";
    clk_cycle;
    wr_en <= '0';
    rdc_addr <= "011";
    wait for 1 ns;
    check_slv(4,"Write/Read R3 portC", rdc_data, x"3333", pass_cnt, fail_cnt);


    -- TC5: Simultaneous read of R1, R2, R3 on all three ports

    rda_addr <= "001"; rdb_addr <= "010"; rdc_addr <= "011";
    wait for 1 ns;
    check_slv(5,"Simultaneous portA R1", rda_data, x"1111", pass_cnt, fail_cnt);
    check_slv(5,"Simultaneous portB R2", rdb_data, x"2222", pass_cnt, fail_cnt);
    check_slv(5,"Simultaneous portC R3", rdc_data, x"3333", pass_cnt, fail_cnt);


    -- TC6: wr_en=0 → register not changed

    wr_en <= '0'; wr_addr <= "001"; wr_data <= x"DEAD";
    clk_cycle;
    rda_addr <= "001";
    wait for 1 ns;
    check_slv(6,"wr_en=0 no change", rda_data, x"1111", pass_cnt, fail_cnt);


    -- TC7: PC write via pc_wr port

    pc_wr <= '1'; pc_in <= x"0100";
    clk_cycle;
    pc_wr <= '0';
    wait for 1 ns;
    check_slv(7,"PC write pc_out", pc_out, x"0100", pass_cnt, fail_cnt);
    rda_addr <= "000";
    wait for 1 ns;
    check_slv(7,"PC write portA R0", rda_data, x"0100", pass_cnt, fail_cnt);


    -- TC8: Normal write to R0 (wr_en path)

    wr_en <= '1'; wr_addr <= "000"; wr_data <= x"0200";
    clk_cycle;
    wr_en <= '0';
    wait for 1 ns;
    check_slv(8,"Normal wr R0", pc_out, x"0200", pass_cnt, fail_cnt);


    -- TC9: Write R7 = 0xBEEF

    wr_en <= '1'; wr_addr <= "111"; wr_data <= x"BEEF";
    clk_cycle;
    wr_en <= '0';
    rda_addr <= "111";
    wait for 1 ns;
    check_slv(9,"Write R7=0xBEEF", rda_data, x"BEEF", pass_cnt, fail_cnt);


    -- TC10: Async read: change address, data changes immediately

    rda_addr <= "001"; wait for 1 ns;
    check_slv(10,"Async read R1", rda_data, x"1111", pass_cnt, fail_cnt);
    rda_addr <= "111"; wait for 1 ns;
    check_slv(10,"Async read R7", rda_data, x"BEEF", pass_cnt, fail_cnt);
    rda_addr <= "010"; wait for 1 ns;
    check_slv(10,"Async read R2", rda_data, x"2222", pass_cnt, fail_cnt);


    -- TC11: Write same register twice – second value wins

    wr_en <= '1'; wr_addr <= "100"; wr_data <= x"AAAA";
    clk_cycle;
    wr_data <= x"BBBB";
    clk_cycle;
    wr_en <= '0';
    rda_addr <= "100"; wait for 1 ns;
    check_slv(11,"Double write R4", rda_data, x"BBBB", pass_cnt, fail_cnt);


    -- TC12: pc_wr and wr_en both active targeting R0
    --       pc_wr should take priority (see rtl – both execute
    --       but pc_wr fires after wr_en in same cycle)

    wr_en <= '1'; wr_addr <= "000"; wr_data <= x"DEAD";
    pc_wr <= '1'; pc_in  <= x"CAFE";
    clk_cycle;
    wr_en <= '0'; pc_wr <= '0';
    wait for 1 ns;
    -- In the RTL both write; pc_wr executes last → 0xCAFE wins
    check_slv(12,"pc_wr priority", pc_out, x"CAFE", pass_cnt, fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "REG_FILE TB: PASS=" & integer'image(pass_cnt) &
           "  FAIL=" & integer'image(fail_cnt) severity note;
    if fail_cnt = 0 then
      report "ALL REG_FILE TESTS PASSED" severity note;
    else
      report "SOME REG_FILE TESTS FAILED" severity failure;
    end if;
    wait;
  end process;

end architecture sim;
