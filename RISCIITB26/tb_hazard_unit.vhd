
-- tb_hazard_unit.vhd  –  Unit Testbench for hazard_unit.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use work.constants_pkg.all;

entity tb_hazard_unit is
end entity tb_hazard_unit;

architecture sim of tb_hazard_unit is

  constant SETTLE : time := 5 ns;

  signal rr_ra       : std_logic_vector(REG_W-1 downto 0) := "000";
  signal rr_rb       : std_logic_vector(REG_W-1 downto 0) := "000";
  signal rr_valid    : std_logic := '0';
  signal ex_is_load  : std_logic := '0';
  signal ex_rd       : std_logic_vector(REG_W-1 downto 0) := "000";
  signal ex_valid    : std_logic := '0';
  signal id_stall_up : std_logic := '0';
  signal stall_if    : std_logic;
  signal stall_id    : std_logic;
  signal stall_rr    : std_logic;
  signal flush_rr    : std_logic;
  signal flush_ex    : std_logic;

  signal pass_cnt : integer := 0;
  signal fail_cnt : integer := 0;

  procedure chk_sl(tc:integer; name:string; got,exp:std_logic;
      signal p:inout integer; signal f:inout integer) is
  begin
    if got=exp then report "TC"&integer'image(tc)&" PASS  "&name severity note; p<=p+1;
    else report "TC"&integer'image(tc)&" FAIL  "&name&
         "  got="&std_logic'image(got)&" exp="&std_logic'image(exp) severity error; f<=f+1;
    end if;
  end procedure;

begin

  u_dut : entity work.hazard_unit
    port map (
      rr_ra => rr_ra, rr_rb => rr_rb, rr_valid => rr_valid,
      ex_is_load => ex_is_load, ex_rd => ex_rd, ex_valid => ex_valid,
      id_stall_up => id_stall_up,
      stall_if => stall_if, stall_id => stall_id,
      stall_rr => stall_rr, flush_rr => flush_rr, flush_ex => flush_ex
    );

  process
  begin

    -- TC1: No hazard

    rr_ra<="001"; rr_rb<="010"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="011"; ex_valid<='1';  -- rd=R3 ≠ ra/rb
    id_stall_up<='0';
    wait for SETTLE;
    chk_sl(1,"No hazard: stall_if=0", stall_if,'0',pass_cnt,fail_cnt);
    chk_sl(1,"No hazard: stall_id=0", stall_id,'0',pass_cnt,fail_cnt);
    chk_sl(1,"No hazard: stall_rr=0", stall_rr,'0',pass_cnt,fail_cnt);
    chk_sl(1,"No hazard: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);


    -- TC2: Load-use: LW rd=ra → stall

    rr_ra<="010"; rr_rb<="011"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="010"; ex_valid<='1';  -- rd=R2 = ra
    wait for SETTLE;
    chk_sl(2,"LU ra: stall_if=1", stall_if,'1',pass_cnt,fail_cnt);
    chk_sl(2,"LU ra: stall_id=1", stall_id,'1',pass_cnt,fail_cnt);
    chk_sl(2,"LU ra: stall_rr=0", stall_rr,'0',pass_cnt,fail_cnt);
    chk_sl(2,"LU ra: flush_rr=1", flush_rr,'1',pass_cnt,fail_cnt);
    chk_sl(2,"LU ra: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);


    -- TC3: Load-use: LW rd=rb → stall

    rr_ra<="001"; rr_rb<="101"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="101"; ex_valid<='1';  -- rd=R5 = rb
    wait for SETTLE;
    chk_sl(3,"LU rb: stall_if=1", stall_if,'1',pass_cnt,fail_cnt);
    chk_sl(3,"LU rb: flush_rr=1", flush_rr,'1',pass_cnt,fail_cnt);
    chk_sl(3,"LU rb: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);


    -- TC4: LW in EX, rd mismatch → no stall

    rr_ra<="001"; rr_rb<="010"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="111"; ex_valid<='1';  -- rd=R7 mismatch
    wait for SETTLE;
    chk_sl(4,"Mismatch: stall_if=0", stall_if,'0',pass_cnt,fail_cnt);
    chk_sl(4,"Mismatch: flush_rr=0", flush_rr,'0',pass_cnt,fail_cnt);
    chk_sl(4,"Mismatch: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);


    -- TC5: LW in EX but rr_valid=0 → no stall

    rr_ra<="010"; rr_valid<='0';
    ex_is_load<='1'; ex_rd<="010"; ex_valid<='1';
    wait for SETTLE;
    chk_sl(5,"rr_valid=0: no stall", stall_if,'0',pass_cnt,fail_cnt);


    -- TC6: LW in EX but ex_valid=0 → no stall

    rr_ra<="010"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="010"; ex_valid<='0';  -- ex not valid
    wait for SETTLE;
    chk_sl(6,"ex_valid=0: no stall", stall_if,'0',pass_cnt,fail_cnt);


    -- TC7: ALU (not load) in EX → no load-use stall

    rr_ra<="010"; rr_valid<='1';
    ex_is_load<='0'; ex_rd<="010"; ex_valid<='1';  -- ALU, not LW
    wait for SETTLE;
    chk_sl(7,"ALU in EX: no stall", stall_if,'0',pass_cnt,fail_cnt);
    chk_sl(7,"ALU in EX: flush=0",  flush_ex,'0',pass_cnt,fail_cnt);


    -- TC8: LM/SM expansion stall from ID

    rr_ra<="001"; rr_rb<="010"; rr_valid<='1';
    ex_is_load<='0'; ex_rd<="111"; ex_valid<='1';  -- no load-use
    id_stall_up<='1';
    wait for SETTLE;
    chk_sl(8,"LM stall: stall_if=1", stall_if,'1',pass_cnt,fail_cnt);
    chk_sl(8,"LM stall: stall_id=1", stall_id,'1',pass_cnt,fail_cnt);


    -- TC9: id_stall_up=1 → stall_rr=0 (RR not stalled by LM)

    chk_sl(9,"LM stall: stall_rr=0", stall_rr,'0',pass_cnt,fail_cnt);
    chk_sl(9,"LM stall: flush_rr=0", flush_rr,'0',pass_cnt,fail_cnt);
    chk_sl(9,"LM stall: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);


    -- TC10: Both load-use AND id_stall_up

    rr_ra<="011"; rr_rb<="100"; rr_valid<='1';
    ex_is_load<='1'; ex_rd<="011"; ex_valid<='1';  -- load-use on ra
    id_stall_up<='1';
    wait for SETTLE;
    chk_sl(10,"Both: stall_if=1", stall_if,'1',pass_cnt,fail_cnt);
    chk_sl(10,"Both: stall_id=1", stall_id,'1',pass_cnt,fail_cnt);
    chk_sl(10,"Both: stall_rr=0", stall_rr,'0',pass_cnt,fail_cnt);
    chk_sl(10,"Both: flush_rr=1", flush_rr,'1',pass_cnt,fail_cnt);
    chk_sl(10,"Both: flush_ex=0", flush_ex,'0',pass_cnt,fail_cnt);

    -- Summary
    wait for SETTLE;
    report "========================================" severity note;
    report "HAZARD_UNIT TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL HAZARD_UNIT TESTS PASSED" severity note;
    else report "SOME HAZARD_UNIT TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;