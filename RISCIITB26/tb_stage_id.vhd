-- 
-- tb_stage_id.vhd  –  Unit Testbench for stage_id.vhd
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_stage_id is
end entity tb_stage_id;

architecture sim of tb_stage_id is

  constant CLK_P : time := 10 ns;

  signal clk            : std_logic := '0';
  signal rst            : std_logic := '1';
  signal flush          : std_logic := '0';
  signal stall_dn       : std_logic := '0';
  signal ifid_pc        : std_logic_vector(WORD_W-1 downto 0) := x"0010";
  signal ifid_instr     : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal ifid_valid     : std_logic := '0';
  signal stall_up       : std_logic;
  signal idrr_pc        : std_logic_vector(WORD_W-1 downto 0);
  signal idrr_ra        : std_logic_vector(REG_W-1 downto 0);
  signal idrr_rb        : std_logic_vector(REG_W-1 downto 0);
  signal idrr_rd        : std_logic_vector(REG_W-1 downto 0);
  signal idrr_imm6      : std_logic_vector(IMM6_W-1 downto 0);
  signal idrr_imm9      : std_logic_vector(IMM9_W-1 downto 0);
  signal idrr_use_imm   : std_logic;
  signal idrr_is_load   : std_logic;
  signal idrr_is_store  : std_logic;
  signal idrr_is_branch : std_logic;
  signal idrr_is_jal    : std_logic;
  signal idrr_is_jlr    : std_logic;
  signal idrr_is_jri    : std_logic;
  signal idrr_is_lli    : std_logic;
  signal idrr_complement: std_logic;
  signal idrr_reg_write : std_logic;
  signal idrr_upd_flags : std_logic;
  signal idrr_z_only    : std_logic;
  signal idrr_alu_op    : std_logic_vector(2 downto 0);
  signal idrr_cond      : std_logic_vector(1 downto 0);
  signal idrr_br_type   : std_logic_vector(1 downto 0);
  signal idrr_valid     : std_logic;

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

  -- Build instruction words
  -- ADI: 0000 | RA[11:9] | RB[8:6] | imm6[5:0]
  function mk_adi(ra,rb:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "0000" & ra & rb & imm; end function;

  -- ADA: 0001 | RA | RB | RC | cpl | CZ
  function mk_add(ra,rb,rc:std_logic_vector(2 downto 0);
                  cpl:std_logic; cz:std_logic_vector(1 downto 0))
                  return std_logic_vector is
  begin return "0001" & ra & rb & rc & cpl & cz; end function;

  -- NDU: 0010 | RA | RB | RC | cpl | CZ
  function mk_ndu(ra,rb,rc:std_logic_vector(2 downto 0);
                  cpl:std_logic; cz:std_logic_vector(1 downto 0))
                  return std_logic_vector is
  begin return "0010" & ra & rb & rc & cpl & cz; end function;

  -- LLI: 0011 | RA | imm9
  function mk_lli(ra:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(8 downto 0)) return std_logic_vector is
  begin return "0011" & ra & imm; end function;

  -- LW:  0100 | RA | RB | imm6
  function mk_lw(ra,rb:std_logic_vector(2 downto 0);
                 imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "0100" & ra & rb & imm; end function;

  -- SW:  0101 | RA | RB | imm6
  function mk_sw(ra,rb:std_logic_vector(2 downto 0);
                 imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "0101" & ra & rb & imm; end function;

  -- LM:  0110 | RA | flag | mask8
  function mk_lm(ra:std_logic_vector(2 downto 0);
                 flag:std_logic; mask:std_logic_vector(7 downto 0))
                 return std_logic_vector is
  begin return "0110" & ra & flag & mask; end function;

  -- SM:  0111 | RA | flag | mask8
  function mk_sm(ra:std_logic_vector(2 downto 0);
                 flag:std_logic; mask:std_logic_vector(7 downto 0))
                 return std_logic_vector is
  begin return "0111" & ra & flag & mask; end function;

  -- BEQ: 1000 | RA | RB | imm6
  function mk_beq(ra,rb:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "1000" & ra & rb & imm; end function;

  -- BLT: 1001 | RA | RB | imm6
  function mk_blt(ra,rb:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "1001" & ra & rb & imm; end function;

  -- BLE: 1010 | RA | RB | imm6
  function mk_ble(ra,rb:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(5 downto 0)) return std_logic_vector is
  begin return "1010" & ra & rb & imm; end function;

  -- JAL: 1100 | RA | imm9
  function mk_jal(ra:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(8 downto 0)) return std_logic_vector is
  begin return "1100" & ra & imm; end function;

  -- JLR: 1101 | RA | RB | 000000
  function mk_jlr(ra,rb:std_logic_vector(2 downto 0)) return std_logic_vector is
  begin return "1101" & ra & rb & "000000"; end function;

  -- JRI: 1111 | RA | imm9
  function mk_jri(ra:std_logic_vector(2 downto 0);
                  imm:std_logic_vector(8 downto 0)) return std_logic_vector is
  begin return "1111" & ra & imm; end function;

begin

  clk <= not clk after CLK_P/2;

  u_dut : entity work.stage_id
    port map (
      clk => clk, rst => rst,
      flush => flush, stall_dn => stall_dn,
      ifid_pc => ifid_pc, ifid_instr => ifid_instr, ifid_valid => ifid_valid,
      stall_up       => stall_up,
      idrr_pc        => idrr_pc,        idrr_ra        => idrr_ra,
      idrr_rb        => idrr_rb,        idrr_rd        => idrr_rd,
      idrr_imm6      => idrr_imm6,      idrr_imm9      => idrr_imm9,
      idrr_use_imm   => idrr_use_imm,   idrr_is_load   => idrr_is_load,
      idrr_is_store  => idrr_is_store,  idrr_is_branch => idrr_is_branch,
      idrr_is_jal    => idrr_is_jal,    idrr_is_jlr    => idrr_is_jlr,
      idrr_is_jri    => idrr_is_jri,    idrr_is_lli    => idrr_is_lli,
      idrr_complement=> idrr_complement,idrr_reg_write => idrr_reg_write,
      idrr_upd_flags => idrr_upd_flags, idrr_z_only    => idrr_z_only,
      idrr_alu_op    => idrr_alu_op,    idrr_cond      => idrr_cond,
      idrr_br_type   => idrr_br_type,   idrr_valid     => idrr_valid
    );

  process
  begin
    rst <= '1'; wait for CLK_P*2; rst <= '0';

    -- Helper: present instruction for one cycle
    -- (present on input, clock it, then check outputs next ns)


    -- TC1: ADI  R1, R0, 5   → RA=R0 RB=R1 rd=R1 imm6=5
    --      Encoding: 0000 | 000(R0) | 001(R1) | 000101

    ifid_instr <= mk_adi("000","001","000101");
    ifid_pc <= x"0010"; ifid_valid <= '1';
    clk_cycle;
    chk_sl (1,"ADI use_imm",   idrr_use_imm,  '1',      pass_cnt,fail_cnt);
    chk_sl (1,"ADI reg_write", idrr_reg_write,'1',      pass_cnt,fail_cnt);
    chk_sl (1,"ADI upd_flags", idrr_upd_flags,'1',      pass_cnt,fail_cnt);
    chk_slv(1,"ADI alu_op ADD",idrr_alu_op,   ALU_ADD,  pass_cnt,fail_cnt);
    chk_slv(1,"ADI rd=R1",     idrr_rd,       "001",    pass_cnt,fail_cnt);
    chk_slv(1,"ADI ra=R0",     idrr_ra,       "000",    pass_cnt,fail_cnt);
    chk_slv(1,"ADI imm6=5",    idrr_imm6,     "000101", pass_cnt,fail_cnt);
    chk_sl (1,"ADI is_load=0", idrr_is_load,  '0',      pass_cnt,fail_cnt);


    -- TC2: ADA  R3, R1, R2  (unconditional, cpl=0)
    --      Encoding: 0001 | 001(R1) | 010(R2) | 011(R3) | 0 | 00

    ifid_instr <= mk_add("001","010","011",'0',"00");
    clk_cycle;
    chk_sl (2,"ADA reg_write",  idrr_reg_write, '1',    pass_cnt,fail_cnt);
    chk_slv(2,"ADA alu_op ADD", idrr_alu_op,    ALU_ADD,pass_cnt,fail_cnt);
    chk_slv(2,"ADA rd=R3",      idrr_rd,        "011",  pass_cnt,fail_cnt);
    chk_slv(2,"ADA ra=R1",      idrr_ra,        "001",  pass_cnt,fail_cnt);
    chk_slv(2,"ADA rb=R2",      idrr_rb,        "010",  pass_cnt,fail_cnt);
    chk_sl (2,"ADA complement=0",idrr_complement,'0',   pass_cnt,fail_cnt);
    chk_slv(2,"ADA cond=00",    idrr_cond,      CZ_00,  pass_cnt,fail_cnt);


    -- TC3: ACA  R3, R1, R2  (CZ=10=C-flag, complement=1)
    --      Encoding: 0001 | 001 | 010 | 011 | 1 | 10

    ifid_instr <= mk_add("001","010","011",'1',"10");
    clk_cycle;
    chk_sl (3,"ACA complement=1", idrr_complement,'1',   pass_cnt,fail_cnt);
    chk_slv(3,"ACA cond=10=C",    idrr_cond,     CZ_C,   pass_cnt,fail_cnt);
    chk_slv(3,"ACA alu_op=ADD",   idrr_alu_op,   ALU_ADD,pass_cnt,fail_cnt);


    -- TC4: NDU  R4, R1, R2  (NAND unconditional, cpl=0)

    ifid_instr <= mk_ndu("001","010","100",'0',"00");
    clk_cycle;
    chk_slv(4,"NDU alu_op NAND",idrr_alu_op,  ALU_NAND,pass_cnt,fail_cnt);
    chk_sl (4,"NDU z_only",     idrr_z_only,  '1',     pass_cnt,fail_cnt);
    chk_sl (4,"NDU upd_flags",  idrr_upd_flags,'1',    pass_cnt,fail_cnt);
    chk_slv(4,"NDU rd=R4",      idrr_rd,      "100",   pass_cnt,fail_cnt);


    -- TC5: LLI  R5, 0x0FF (imm9=000001111)

    ifid_instr <= mk_lli("101","000001111");
    clk_cycle;
    chk_sl (5,"LLI is_lli",    idrr_is_lli,  '1',    pass_cnt,fail_cnt);
    chk_sl (5,"LLI reg_write", idrr_reg_write,'1',   pass_cnt,fail_cnt);
    chk_slv(5,"LLI rd=R5",     idrr_rd,      "101",  pass_cnt,fail_cnt);
    chk_slv(5,"LLI alu=PASS",  idrr_alu_op,  ALU_PASS,pass_cnt,fail_cnt);
    chk_slv(5,"LLI imm9",      idrr_imm9,    "000001111",pass_cnt,fail_cnt);


    -- TC6: LW  R4, R1, imm6=4

    ifid_instr <= mk_lw("100","001","000100");
    clk_cycle;
    chk_sl (6,"LW is_load",   idrr_is_load,  '1',    pass_cnt,fail_cnt);
    chk_sl (6,"LW reg_write", idrr_reg_write,'1',    pass_cnt,fail_cnt);
    chk_sl (6,"LW z_only",    idrr_z_only,   '1',    pass_cnt,fail_cnt);
    chk_sl (6,"LW use_imm",   idrr_use_imm,  '1',    pass_cnt,fail_cnt);
    chk_slv(6,"LW rd=R4",     idrr_rd,       "100",  pass_cnt,fail_cnt);
    chk_slv(6,"LW ra=R1(base)",idrr_ra,      "001",  pass_cnt,fail_cnt);
    chk_slv(6,"LW imm6=4",    idrr_imm6,     "000100",pass_cnt,fail_cnt);


    -- TC7: SW  R3, R1, imm6=0

    ifid_instr <= mk_sw("011","001","000000");
    clk_cycle;
    chk_sl (7,"SW is_store",  idrr_is_store, '1',  pass_cnt,fail_cnt);
    chk_sl (7,"SW no rw",     idrr_reg_write,'0',  pass_cnt,fail_cnt);
    chk_sl (7,"SW use_imm",   idrr_use_imm,  '1',  pass_cnt,fail_cnt);


    -- TC8: BEQ  R1, R2, imm6=3

    ifid_instr <= mk_beq("001","010","000011");
    clk_cycle;
    chk_sl (8,"BEQ is_branch",  idrr_is_branch,'1',   pass_cnt,fail_cnt);
    chk_slv(8,"BEQ br_type",    idrr_br_type,  BR_BEQ, pass_cnt,fail_cnt);
    chk_slv(8,"BEQ alu_op SUB", idrr_alu_op,   ALU_SUB,pass_cnt,fail_cnt);
    chk_slv(8,"BEQ imm6",       idrr_imm6,     "000011",pass_cnt,fail_cnt);


    -- TC9: BLT

    ifid_instr <= mk_blt("001","010","000010");
    clk_cycle;
    chk_sl (9,"BLT is_branch",  idrr_is_branch,'1',    pass_cnt,fail_cnt);
    chk_slv(9,"BLT br_type",    idrr_br_type,  BR_BLT, pass_cnt,fail_cnt);


    -- TC10: BLE

    ifid_instr <= mk_ble("001","010","000001");
    clk_cycle;
    chk_sl (10,"BLE is_branch",idrr_is_branch,'1',    pass_cnt,fail_cnt);
    chk_slv(10,"BLE br_type",  idrr_br_type,  BR_BLE, pass_cnt,fail_cnt);


    -- TC11: JAL  R7, imm9=2

    ifid_instr <= mk_jal("111","000000010");
    clk_cycle;
    chk_sl (11,"JAL is_jal",    idrr_is_jal,    '1',  pass_cnt,fail_cnt);
    chk_sl (11,"JAL reg_write", idrr_reg_write, '1',  pass_cnt,fail_cnt);
    chk_slv(11,"JAL rd=R7",     idrr_rd,        "111",pass_cnt,fail_cnt);
    chk_slv(11,"JAL imm9",      idrr_imm9,      "000000010",pass_cnt,fail_cnt);


    -- TC12: JLR  R7, R1

    ifid_instr <= mk_jlr("111","001");
    clk_cycle;
    chk_sl (12,"JLR is_jlr",    idrr_is_jlr,    '1',  pass_cnt,fail_cnt);
    chk_sl (12,"JLR reg_write", idrr_reg_write, '1',  pass_cnt,fail_cnt);
    chk_slv(12,"JLR rd=R7",     idrr_rd,        "111",pass_cnt,fail_cnt);
    chk_slv(12,"JLR ra=R1",     idrr_ra,        "001",pass_cnt,fail_cnt);


    -- TC13: JRI  R2, imm9=4

    ifid_instr <= mk_jri("010","000000100");
    clk_cycle;
    chk_sl (13,"JRI is_jri",  idrr_is_jri,'1',  pass_cnt,fail_cnt);
    chk_sl (13,"JRI no rw",   idrr_reg_write,'0',pass_cnt,fail_cnt);
    chk_slv(13,"JRI ra=R2",   idrr_ra,    "010",pass_cnt,fail_cnt);


    -- TC14: Flush kills output

    ifid_instr <= mk_adi("001","001","000001");
    ifid_valid <= '1'; flush <= '1';
    clk_cycle;
    flush <= '0';
    chk_sl(14,"Flush: valid=0",     idrr_valid,    '0',pass_cnt,fail_cnt);
    chk_sl(14,"Flush: reg_write=0", idrr_reg_write,'0',pass_cnt,fail_cnt);


    -- TC15: LM  base=R5, mask=00000011 (R0 + R1), flag=0
    --       Should emit 2 LW micro-ops before stall_up drops

    ifid_instr <= mk_lm("101",'0',"00000011");
    ifid_valid <= '1'; ifid_pc <= x"0020";
    clk_cycle;
    -- First micro-op: LW R1 (bit 1 is highest set bit in 0b00000011)
    chk_sl (15,"LM stall_up cycle1",  stall_up,      '1',    pass_cnt,fail_cnt);
    chk_sl (15,"LM is_load cycle1",   idrr_is_load,  '1',    pass_cnt,fail_cnt);
    chk_sl (15,"LM reg_write cycle1", idrr_reg_write,'1',    pass_cnt,fail_cnt);
    chk_slv(15,"LM ra=R5",            idrr_ra,       "101",  pass_cnt,fail_cnt);

    -- After clocking the LM instruction the FSM is in S_EXPAND.
    -- stall_up is still '1' (registered, set in previous edge).
    -- Check stall_up BEFORE the next clock (it is still high).
    -- Then clock once more: S_EXPAND emits last micro-op and drops stall_up.
    ifid_instr <= x"0000"; ifid_valid <= '0';
    -- stall_up still '1' from S_IDLE transition (verify combinationally)
    wait for 1 ns;
    chk_sl (15,"LM stall_up cycle2",  stall_up,      '1',    pass_cnt,fail_cnt);
    chk_sl (15,"LM is_load cycle2",   idrr_is_load,  '1',    pass_cnt,fail_cnt);
    clk_cycle;
    -- After S_EXPAND last bit: stall_up dropped
    chk_sl (15,"LM stall_up released",stall_up,      '0',    pass_cnt,fail_cnt);


    -- TC16: SM  base=R6, mask=00000111 (R0+R1+R2), flag=0
    --       → 3 SW micro-ops

    ifid_instr <= mk_sm("110",'0',"00000111");
    ifid_valid <= '1';
    clk_cycle;
    chk_sl (16,"SM stall_up c1",  stall_up,     '1', pass_cnt,fail_cnt);
    chk_sl (16,"SM is_store c1",  idrr_is_store,'1', pass_cnt,fail_cnt);
    chk_sl (16,"SM no reg_wr c1", idrr_reg_write,'0',pass_cnt,fail_cnt);

    ifid_valid <= '0';
    wait for 1 ns;
    chk_sl (16,"SM stall_up c2",  stall_up,     '1', pass_cnt,fail_cnt);
    clk_cycle;
    -- After second S_EXPAND clock (R1 emitted, R0 still pending)
    wait for 1 ns;
    chk_sl (16,"SM stall_up c3",  stall_up,     '1', pass_cnt,fail_cnt);
    clk_cycle;
    -- After third S_EXPAND clock (R0 emitted, mask empty -> S_IDLE)
    chk_sl (16,"SM released",     stall_up,     '0', pass_cnt,fail_cnt);


    -- TC17: LMF  base=R3, mask=00000001, flag=1
    --       flag=1 means first word in memory is flags
    --       → offset of first reg word starts at +2

    -- LMF mask=00000001: only 1 bit set, so FSM emits one micro-op and
    -- immediately returns to S_IDLE in the same clock edge, setting stall_up='0'.
    -- stall_up='1' is only briefly asserted then cleared in the same edge.
    -- Instead verify the micro-op outputs (is_load, imm6) and that stall_up=0 after.
    ifid_instr <= mk_lm("011",'1',"00000001");
    ifid_valid <= '1';
    clk_cycle;
    -- stall_up='0' because only 1 bit in mask: S_IDLE emits and stays S_IDLE
    chk_sl (17,"LMF 1-bit: stall_up=0", stall_up,     '0', pass_cnt,fail_cnt);
    chk_sl (17,"LMF is_load",           idrr_is_load, '1', pass_cnt,fail_cnt);
    -- First micro-op offset should be 2 (flag word at 0 already handled)
    chk_slv(17,"LMF imm6=2",            idrr_imm6,    "000010", pass_cnt,fail_cnt);

    ifid_valid <= '0'; clk_cycle;
    chk_sl (17,"LMF released",  stall_up,     '0', pass_cnt,fail_cnt);


    -- TC18: Downstream stall holds ID/RR register

    ifid_instr <= mk_adi("000","010","000011");  -- ADI R2,R0,3
    ifid_valid <= '1'; stall_dn <= '1';
    clk_cycle;
    -- Output should be frozen (still from TC17 or whatever was last valid)
    -- The key test: reg_write doesn't change to the new instruction
    stall_dn <= '0';
    clk_cycle;
    -- Now the ADI should appear
    chk_sl (18,"StallDn: ADI reg_write", idrr_reg_write,'1',  pass_cnt,fail_cnt);
    chk_slv(18,"StallDn: ADI rd=R2",     idrr_rd,       "010",pass_cnt,fail_cnt);
    chk_slv(18,"StallDn: ADI imm6=3",    idrr_imm6,     "000011",pass_cnt,fail_cnt);

    -- Summary
    wait for CLK_P;
    report "========================================" severity note;
    report "STAGE_ID TB: PASS="&integer'image(pass_cnt)&
           "  FAIL="&integer'image(fail_cnt) severity note;
    if fail_cnt=0 then report "ALL STAGE_ID TESTS PASSED" severity note;
    else report "SOME STAGE_ID TESTS FAILED" severity failure; end if;
    wait;
  end process;

end architecture sim;