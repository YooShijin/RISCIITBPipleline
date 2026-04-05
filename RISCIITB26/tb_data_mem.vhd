
-- tb_data_mem.vhd  –  Unit Testbench for data_mem.vhd

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_data_mem is
end entity tb_data_mem;

architecture sim of tb_data_mem is

  constant CLK_P : time := 10 ns;

  signal clk     : std_logic := '0';
  signal wr_en   : std_logic := '0';
  signal addr    : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal wr_data : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal rd_data : std_logic_vector(WORD_W-1 downto 0);

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure check_slv(
    tc   : integer; name : string;
    got  : std_logic_vector; exp  : std_logic_vector;
    signal p : inout integer; signal f : inout integer) is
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
    wait until rising_edge(clk); wait for 1 ns;
  end procedure;

begin

  clk <= not clk after CLK_P / 2;

  u_dut : entity work.data_mem
    port map (
      clk => clk, wr_en => wr_en,
      addr => addr, wr_data => wr_data, rd_data => rd_data
    );

  process
  begin
    wait for CLK_P;   -- let reset settle (no reset port; memory inits to 0)

    -- -------------------------------------------------------
    -- TC1: Write word[0] (addr=0), read back
    -- -------------------------------------------------------
    addr <= x"0000"; wr_data <= x"ABCD"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    addr  <= x"0000"; wait for 1 ns;
    check_slv(1,"Write/Read addr=0", rd_data, x"ABCD", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC2: Write word[1] (byte addr=2), read back
    -- -------------------------------------------------------
    addr <= x"0002"; wr_data <= x"1234"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    addr  <= x"0002"; wait for 1 ns;
    check_slv(2,"Write/Read addr=2", rd_data, x"1234", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC3: wr_en=0 → no change (word[0] stays 0xABCD)
    -- -------------------------------------------------------
    addr <= x"0000"; wr_data <= x"DEAD"; wr_en <= '0';
    clk_cycle;
    addr  <= x"0000"; wait for 1 ns;
    check_slv(3,"wr_en=0 no change", rd_data, x"ABCD", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC4: Overwrite word[0] with new value
    -- -------------------------------------------------------
    addr <= x"0000"; wr_data <= x"5555"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    wait for 1 ns;
    check_slv(4,"Overwrite addr=0", rd_data, x"5555", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC5: No aliasing – word[0] and word[1] independent
    -- -------------------------------------------------------
    addr <= x"0002"; wait for 1 ns;
    check_slv(5,"No alias addr=2", rd_data, x"1234", pass_cnt, fail_cnt);
    addr <= x"0000"; wait for 1 ns;
    check_slv(5,"No alias addr=0", rd_data, x"5555", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC6: Byte-address mapping: addr=4 → word index 2
    -- -------------------------------------------------------
    addr <= x"0004"; wr_data <= x"CAFE"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    addr  <= x"0004"; wait for 1 ns;
    check_slv(6,"Byte addr=4 word[2]", rd_data, x"CAFE", pass_cnt, fail_cnt);
    -- Verify addr=5 (odd) also maps to word[2] (bit 0 ignored)
    addr  <= x"0005"; wait for 1 ns;
    check_slv(6,"Byte addr=5 word[2]", rd_data, x"CAFE", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC7: Higher address word[100] (byte addr=200)
    -- -------------------------------------------------------
    addr <= std_logic_vector(to_unsigned(200, WORD_W));
    wr_data <= x"F00D"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    addr  <= std_logic_vector(to_unsigned(200, WORD_W)); wait for 1 ns;
    check_slv(7,"High addr word[100]", rd_data, x"F00D", pass_cnt, fail_cnt);

    -- -------------------------------------------------------
    -- TC8: Write and read in same cycle – read sees OLD value
    --      (sync write: data written at rising edge, read is async
    --       so it sees new value only AFTER the clock edge)
    -- -------------------------------------------------------
    -- Set up old value
    addr <= x"0006"; wr_data <= x"0001"; wr_en <= '1';
    clk_cycle;
    wr_en <= '0';
    -- Now start write of new value but capture read before edge
    addr <= x"0006"; wr_data <= x"0002"; wr_en <= '1';
    wait for 1 ns;   -- before rising edge
    check_slv(8,"Read before write", rd_data, x"0001", pass_cnt, fail_cnt);
    clk_cycle;
    wr_en <= '0';
    wait for 1 ns;
    check_slv(8,"Read after write", rd_data, x"0002", pass_cnt, fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "DATA_MEM TB: PASS=" & integer'image(pass_cnt) &
           "  FAIL=" & integer'image(fail_cnt) severity note;
    if fail_cnt = 0 then
      report "ALL DATA_MEM TESTS PASSED" severity note;
    else
      report "SOME DATA_MEM TESTS FAILED" severity failure;
    end if;
    wait;
  end process;

end architecture sim;
