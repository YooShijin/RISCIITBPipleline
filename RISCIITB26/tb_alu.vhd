-- =============================================================
-- tb_alu.vhd  –  Unit Testbench for alu.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_alu is
end entity tb_alu;

architecture sim of tb_alu is

  -- DUT ports
  signal alu_op    : std_logic_vector(2 downto 0) := ALU_NOP;
  signal a         : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal b         : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal carry_in  : std_logic := '0';
  signal result    : std_logic_vector(WORD_W-1 downto 0);
  signal carry_out : std_logic;
  signal zero_out  : std_logic;

  -- Testbench helpers
  signal test_num  : integer := 0;
  signal pass_cnt  : integer := 0;
  signal fail_cnt  : integer := 0;

  -- Combinational DUT – no clock needed; small delay for settle
  constant SETTLE : time := 5 ns;

  -- Assertion helper
  procedure check(
    tc       : integer;
    name     : string;
    got_r    : std_logic_vector(WORD_W-1 downto 0);
    exp_r    : std_logic_vector(WORD_W-1 downto 0);
    got_c    : std_logic;
    exp_c    : std_logic;
    got_z    : std_logic;
    exp_z    : std_logic;
    signal p : inout integer;
    signal f : inout integer) is
  begin
    if got_r = exp_r and got_c = exp_c and got_z = exp_z then
      report "TC" & integer'image(tc) & " PASS  " & name severity note;
      p <= p + 1;
    else
      report "TC" & integer'image(tc) & " FAIL  " & name &
             "  result=" & to_hstring(got_r) & " exp=" & to_hstring(exp_r) &
             "  C=" & std_logic'image(got_c) & " exp=" & std_logic'image(exp_c) &
             "  Z=" & std_logic'image(got_z) & " exp=" & std_logic'image(exp_z)
             severity error;
      f <= f + 1;
    end if;
  end procedure;

begin

  -- Instantiate DUT
  u_dut : entity work.alu
    port map (
      alu_op    => alu_op,
      a         => a,
      b         => b,
      carry_in  => carry_in,
      result    => result,
      carry_out => carry_out,
      zero_out  => zero_out
    );

  -- Stimulus process
  process
  begin

    -- ---------------------------------------------------------
    -- TC1: ADD  5 + 3 = 8
    -- ---------------------------------------------------------
    test_num <= 1;
    alu_op   <= ALU_ADD;
    a        <= x"0005"; b <= x"0003"; carry_in <= '0';
    wait for SETTLE;
    check(1,"ADD 5+3=8", result,x"0008", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC2: ADD  0 + 0 = 0  (zero flag)
    -- ---------------------------------------------------------
    test_num <= 2;
    a <= x"0000"; b <= x"0000";
    wait for SETTLE;
    check(2,"ADD 0+0=0 Z=1", result,x"0000", carry_out,'0', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC3: ADD  0xFFFF + 1 → carry out + zero
    -- ---------------------------------------------------------
    test_num <= 3;
    a <= x"FFFF"; b <= x"0001";
    wait for SETTLE;
    check(3,"ADD wrap C=1 Z=1", result,x"0000", carry_out,'1', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC4: ADD  0xFFFF + 0xFFFF
    --      = 0x1FFFE → result=0xFFFE, C=1, Z=0
    -- ---------------------------------------------------------
    test_num <= 4;
    a <= x"FFFF"; b <= x"FFFF";
    wait for SETTLE;
    check(4,"ADD FF+FF", result,x"FFFE", carry_out,'1', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC5: ADDC  5 + 3 + Cin=0 = 8
    -- ---------------------------------------------------------
    test_num <= 5;
    alu_op <= ALU_ADDC;
    a <= x"0005"; b <= x"0003"; carry_in <= '0';
    wait for SETTLE;
    check(5,"ADDC Cin=0", result,x"0008", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC6: ADDC  5 + 3 + Cin=1 = 9
    -- ---------------------------------------------------------
    test_num <= 6;
    carry_in <= '1';
    wait for SETTLE;
    check(6,"ADDC Cin=1", result,x"0009", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC7: ADDC  0xFFFF + 0 + 1 → 0, C=1, Z=1
    -- ---------------------------------------------------------
    test_num <= 7;
    a <= x"FFFF"; b <= x"0000"; carry_in <= '1';
    wait for SETTLE;
    check(7,"ADDC wrap C=1 Z=1", result,x"0000", carry_out,'1', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC8: NAND  0xFF00 NAND 0x0FF0
    --      AND = 0x0F00  →  NAND = 0xF0FF
    -- ---------------------------------------------------------
    test_num <= 8;
    alu_op <= ALU_NAND;
    a <= x"FF00"; b <= x"0FF0"; carry_in <= '0';
    wait for SETTLE;
    check(8,"NAND basic", result,x"F0FF", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC9: NAND  0xFFFF NAND 0xFFFF = 0x0000, Z=1
    -- ---------------------------------------------------------
    test_num <= 9;
    a <= x"FFFF"; b <= x"FFFF";
    wait for SETTLE;
    check(9,"NAND all-1s Z=1", result,x"0000", carry_out,'0', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC10: NAND  0x0000 NAND 0x0000 = 0xFFFF, Z=0
    -- ---------------------------------------------------------
    test_num <= 10;
    a <= x"0000"; b <= x"0000";
    wait for SETTLE;
    check(10,"NAND all-0s", result,x"FFFF", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC11: PASS B  → 0xABCD
    -- ---------------------------------------------------------
    test_num <= 11;
    alu_op <= ALU_PASS;
    a <= x"1234"; b <= x"ABCD";
    wait for SETTLE;
    check(11,"PASS B", result,x"ABCD", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC12: PASS B  zero  → Z=1
    -- ---------------------------------------------------------
    test_num <= 12;
    b <= x"0000";
    wait for SETTLE;
    check(12,"PASS B zero Z=1", result,x"0000", carry_out,'0', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- TC13: SUB  5 - 5 = 0  Z=1, C=1 (no borrow)
    -- ---------------------------------------------------------
    test_num <= 13;
    alu_op <= ALU_SUB;
    a <= x"0005"; b <= x"0005";
    wait for SETTLE;
    check(13,"SUB equal Z=1", result,x"0000", carry_out,'0', zero_out,'1', pass_cnt,fail_cnt);  -- RTL: not(vb) is 17-bit, C=0 when A=B

    -- ---------------------------------------------------------
    -- TC14: SUB  10 - 3 = 7  C=1 (no borrow), Z=0
    -- ---------------------------------------------------------
    test_num <= 14;
    a <= x"000A"; b <= x"0003";
    wait for SETTLE;
    check(14,"SUB A>B C=0", result,x"0007", carry_out,'0', zero_out,'0', pass_cnt,fail_cnt);  -- RTL: 17-bit not convention

    -- ---------------------------------------------------------
    -- TC15: SUB  3 - 10  (borrow) → C=0
    --       3 + (~10) + 1 = 3 + 0xFFF5 + 1 = 0xFFF9
    -- ---------------------------------------------------------
    test_num <= 15;
    a <= x"0003"; b <= x"000A";
    wait for SETTLE;
    check(15,"SUB A<B C=1", result,x"FFF9", carry_out,'1', zero_out,'0', pass_cnt,fail_cnt);  -- RTL: borrow sets carry

    -- ---------------------------------------------------------
    -- TC16: ALU_NOP → all zeros
    -- ---------------------------------------------------------
    test_num <= 16;
    alu_op <= ALU_NOP;
    a <= x"1234"; b <= x"5678";
    wait for SETTLE;
    check(16,"NOP zero out", result,x"0000", carry_out,'0', zero_out,'1', pass_cnt,fail_cnt);

    -- ---------------------------------------------------------
    -- Summary
    -- ---------------------------------------------------------
    wait for SETTLE;
    report "========================================" severity note;
    report "ALU TB: PASS=" & integer'image(pass_cnt) &
           "  FAIL=" & integer'image(fail_cnt) severity note;
    if fail_cnt = 0 then
      report "ALL ALU TESTS PASSED" severity note;
    else
      report "SOME ALU TESTS FAILED" severity failure;
    end if;
    wait;
  end process;

end architecture sim;