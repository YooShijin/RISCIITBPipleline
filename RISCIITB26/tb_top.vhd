-- tb_top.vhd  --  Integration Testbench for IITB-RISC-26
-- Uses variables for pass/fail counters (no signal scheduling issues).
-- Observes WB writes directly via rf_wr_en/addr/data at each clock edge.

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

-- obs_reg_file: pipeline register file + extra async read ports
library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity obs_reg_file is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    rda_addr  : in  std_logic_vector(REG_W-1 downto 0);
    rda_data  : out std_logic_vector(WORD_W-1 downto 0);
    rdb_addr  : in  std_logic_vector(REG_W-1 downto 0);
    rdb_data  : out std_logic_vector(WORD_W-1 downto 0);
    rdc_addr  : in  std_logic_vector(REG_W-1 downto 0);
    rdc_data  : out std_logic_vector(WORD_W-1 downto 0);
    wr_en     : in  std_logic;
    wr_addr   : in  std_logic_vector(REG_W-1 downto 0);
    wr_data   : in  std_logic_vector(WORD_W-1 downto 0);
    pc_out    : out std_logic_vector(WORD_W-1 downto 0);
    pc_in     : in  std_logic_vector(WORD_W-1 downto 0);
    pc_wr     : in  std_logic;
    obs_addr1 : in  std_logic_vector(REG_W-1 downto 0);
    obs_data1 : out std_logic_vector(WORD_W-1 downto 0);
    obs_addr2 : in  std_logic_vector(REG_W-1 downto 0);
    obs_data2 : out std_logic_vector(WORD_W-1 downto 0)
  );
end entity obs_reg_file;
architecture rtl of obs_reg_file is
  type regfile_t is array(0 to 7) of std_logic_vector(WORD_W-1 downto 0);
  signal rf : regfile_t := (others => (others => '0'));
begin
  process(clk, rst)
  begin
    if rst = '1' then rf <= (others => (others => '0'));
    elsif rising_edge(clk) then
      -- R0 (PC) only updated via pc_wr, not normal wr_en (same as real reg_file)
      if wr_en = '1' and unsigned(wr_addr) /= 0 then
        rf(to_integer(unsigned(wr_addr))) <= wr_data;
      end if;
      if pc_wr = '1' then rf(0) <= pc_in; end if;
    end if;
  end process;
  rda_data  <= rf(to_integer(unsigned(rda_addr)));
  rdb_data  <= rf(to_integer(unsigned(rdb_addr)));
  rdc_data  <= rf(to_integer(unsigned(rdc_addr)));
  pc_out    <= rf(0);
  obs_data1 <= rf(to_integer(unsigned(obs_addr1)));
  obs_data2 <= rf(to_integer(unsigned(obs_addr2)));
end architecture rtl;

-- obs_data_mem: pipeline data memory + one extra read port
library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity obs_data_mem is
  generic ( DEPTH : integer := 2048 );
  port (
    clk     : in  std_logic;
    wr_en   : in  std_logic;
    addr    : in  std_logic_vector(WORD_W-1 downto 0);
    wr_data : in  std_logic_vector(WORD_W-1 downto 0);
    rd_data : out std_logic_vector(WORD_W-1 downto 0);
    obs_idx : in  integer range 0 to 2047 := 0;
    obs_out : out std_logic_vector(WORD_W-1 downto 0)
  );
end entity obs_data_mem;
architecture rtl of obs_data_mem is
  type mem_t is array(0 to DEPTH-1) of std_logic_vector(WORD_W-1 downto 0);
  signal mem   : mem_t := (others => (others => '0'));
  signal waddr : integer range 0 to DEPTH-1;
begin
  waddr <= to_integer(unsigned(addr(WORD_W-1 downto 1))) mod DEPTH;
  process(clk)
  begin
    if rising_edge(clk) then
      if wr_en = '1' then mem(waddr) <= wr_data; end if;
    end if;
  end process;
  rd_data <= mem(waddr);
  obs_out <= mem(obs_idx);
end architecture rtl;

-- Main testbench
library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity tb_top is
end entity tb_top;

architecture sim of tb_top is

  constant CLK_P : time := 10 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';

  signal ifid_pc, ifid_instr                         : std_logic_vector(WORD_W-1 downto 0);
  signal ifid_valid                                  : std_logic;
  signal idrr_pc   : std_logic_vector(WORD_W-1 downto 0);
  signal idrr_imm9 : std_logic_vector(IMM9_W-1 downto 0);
  signal idrr_ra, idrr_rb, idrr_rd                  : std_logic_vector(REG_W-1 downto 0);
  signal idrr_imm6                                   : std_logic_vector(IMM6_W-1 downto 0);
  signal idrr_use_imm, idrr_is_load, idrr_is_store  : std_logic;
  signal idrr_is_branch, idrr_is_jal, idrr_is_jlr   : std_logic;
  signal idrr_is_jri, idrr_is_lli, idrr_complement  : std_logic;
  signal idrr_reg_write, idrr_upd_flags, idrr_z_only: std_logic;
  signal idrr_alu_op                                 : std_logic_vector(2 downto 0);
  signal idrr_cond, idrr_br_type                     : std_logic_vector(1 downto 0);
  signal idrr_valid, id_stall_up                     : std_logic;
  signal rrex_pc, rrex_val_a, rrex_val_b             : std_logic_vector(WORD_W-1 downto 0);
  signal rrex_imm9 : std_logic_vector(IMM9_W-1 downto 0);
  signal rrex_ra, rrex_rb, rrex_rd                  : std_logic_vector(REG_W-1 downto 0);
  signal rrex_imm6                                   : std_logic_vector(IMM6_W-1 downto 0);
  signal rrex_use_imm, rrex_is_load, rrex_is_store  : std_logic;
  signal rrex_is_branch, rrex_is_jal, rrex_is_jlr   : std_logic;
  signal rrex_is_jri, rrex_is_lli, rrex_complement  : std_logic;
  signal rrex_reg_write, rrex_upd_flags, rrex_z_only: std_logic;
  signal rrex_alu_op                                 : std_logic_vector(2 downto 0);
  signal rrex_cond, rrex_br_type, rrex_flags         : std_logic_vector(1 downto 0);
  signal rrex_valid                                  : std_logic;
  signal exma_pc, exma_alu_result, exma_store_data   : std_logic_vector(WORD_W-1 downto 0);
  signal exma_rd                                     : std_logic_vector(REG_W-1 downto 0);
  signal exma_is_load, exma_is_store, exma_reg_write : std_logic;
  signal exma_upd_flags, exma_z_only                 : std_logic;
  signal exma_new_flags  : std_logic_vector(1 downto 0);
  signal exma_valid      : std_logic;
  signal mawb_pc, mawb_result                        : std_logic_vector(WORD_W-1 downto 0);
  signal mawb_rd                                     : std_logic_vector(REG_W-1 downto 0);
  signal mawb_reg_write, mawb_upd_flags, mawb_z_only : std_logic;
  signal mawb_new_flags  : std_logic_vector(1 downto 0);
  signal mawb_valid      : std_logic;
  signal stall_if_s, stall_id_s, stall_rr_s          : std_logic;
  signal flush_ex_s, flush_if_id_s                   : std_logic;
  signal branch_taken_s                              : std_logic;
  signal branch_target_s                             : std_logic_vector(WORD_W-1 downto 0);
  signal rf_wr_en                                    : std_logic;
  signal rf_wr_addr                                  : std_logic_vector(REG_W-1 downto 0);
  signal rf_wr_data                                  : std_logic_vector(WORD_W-1 downto 0);
  signal flags_wr_s, flags_z_only_s                  : std_logic;
  signal new_flags_s, flags_reg                      : std_logic_vector(1 downto 0) := "00";
  signal rf_val_a, rf_val_b, pc_current              : std_logic_vector(WORD_W-1 downto 0);
  signal imem_addr_s, imem_data_s                    : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_wr_en_s                                : std_logic;
  signal dmem_addr_s, dmem_wr_data_s, dmem_rd_data_s : std_logic_vector(WORD_W-1 downto 0);
  signal obs_addr_s                                  : std_logic_vector(REG_W-1 downto 0) := "000";
  signal obs_data_s                                  : std_logic_vector(WORD_W-1 downto 0);
  signal obs_addr2_s                                 : std_logic_vector(REG_W-1 downto 0) := "000";
  signal obs_data2_s                                 : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_obs_out                                : std_logic_vector(WORD_W-1 downto 0);

begin

  clk <= not clk after CLK_P/2;
  flush_if_id_s <= branch_taken_s;

  -- (the signal declaration above mistakenly used slv; fix binding below)

  -- pc_wr='1' always so R0 tracks the current PC (imem_addr = current PC from stage_if)
  u_rf : entity work.obs_reg_file
    port map (
      clk=>clk, rst=>rst,
      rda_addr=>idrr_ra, rda_data=>rf_val_a,
      rdb_addr=>idrr_rb, rdb_data=>rf_val_b,
      rdc_addr=>idrr_rd, rdc_data=>open,
      wr_en=>rf_wr_en, wr_addr=>rf_wr_addr, wr_data=>rf_wr_data,
      pc_out=>pc_current, pc_in=>(others=>'0'), pc_wr=>'0',
      obs_addr1=>obs_addr_s, obs_data1=>obs_data_s,
      obs_addr2=>obs_addr2_s, obs_data2=>obs_data2_s);

  u_dmem : entity work.obs_data_mem
    port map (
      clk=>clk, wr_en=>dmem_wr_en_s,
      addr=>dmem_addr_s, wr_data=>dmem_wr_data_s, rd_data=>dmem_rd_data_s,
      obs_idx=>0, obs_out=>dmem_obs_out);

  u_imem : entity work.instr_mem
    port map (addr=>imem_addr_s, instr=>imem_data_s);

  process(clk,rst)
  begin
    if rst='1' then flags_reg<="00";
    elsif rising_edge(clk) then
      if flags_wr_s='1' then
        if flags_z_only_s='1' then flags_reg(0)<=new_flags_s(0);
        else flags_reg<=new_flags_s; end if;
      end if;
    end if;
  end process;

  u_if : entity work.stage_if
    port map (clk=>clk, rst=>rst,
      stall=>stall_if_s, flush=>flush_if_id_s,
      branch_taken=>branch_taken_s, branch_target=>branch_target_s,
      imem_addr=>imem_addr_s, imem_data=>imem_data_s,
      ifid_pc=>ifid_pc, ifid_instr=>ifid_instr, ifid_valid=>ifid_valid);

  u_id : entity work.stage_id
    port map (clk=>clk, rst=>rst,
      flush=>flush_if_id_s, stall_dn=>stall_id_s,
      ifid_pc=>ifid_pc, ifid_instr=>ifid_instr, ifid_valid=>ifid_valid,
      stall_up=>id_stall_up,
      idrr_pc=>idrr_pc, idrr_ra=>idrr_ra, idrr_rb=>idrr_rb, idrr_rd=>idrr_rd,
      idrr_imm6=>idrr_imm6, idrr_imm9=>idrr_imm9,
      idrr_use_imm=>idrr_use_imm, idrr_is_load=>idrr_is_load,
      idrr_is_store=>idrr_is_store, idrr_is_branch=>idrr_is_branch,
      idrr_is_jal=>idrr_is_jal, idrr_is_jlr=>idrr_is_jlr,
      idrr_is_jri=>idrr_is_jri, idrr_is_lli=>idrr_is_lli,
      idrr_complement=>idrr_complement, idrr_reg_write=>idrr_reg_write,
      idrr_upd_flags=>idrr_upd_flags, idrr_z_only=>idrr_z_only,
      idrr_alu_op=>idrr_alu_op, idrr_cond=>idrr_cond,
      idrr_br_type=>idrr_br_type, idrr_valid=>idrr_valid);

  u_rr : entity work.stage_rr
    port map (clk=>clk, rst=>rst,
      flush=>flush_if_id_s, stall=>stall_rr_s,  -- branch flush only
      idrr_pc=>idrr_pc, idrr_ra=>idrr_ra, idrr_rb=>idrr_rb, idrr_rd=>idrr_rd,
      idrr_imm6=>idrr_imm6, idrr_imm9=>idrr_imm9,
      idrr_use_imm=>idrr_use_imm, idrr_is_load=>idrr_is_load,
      idrr_is_store=>idrr_is_store, idrr_is_branch=>idrr_is_branch,
      idrr_is_jal=>idrr_is_jal, idrr_is_jlr=>idrr_is_jlr,
      idrr_is_jri=>idrr_is_jri, idrr_is_lli=>idrr_is_lli,
      idrr_complement=>idrr_complement, idrr_reg_write=>idrr_reg_write,
      idrr_upd_flags=>idrr_upd_flags, idrr_z_only=>idrr_z_only,
      idrr_alu_op=>idrr_alu_op, idrr_cond=>idrr_cond,
      idrr_br_type=>idrr_br_type, idrr_valid=>idrr_valid,
      rf_val_a=>rf_val_a, rf_val_b=>rf_val_b, flags_in=>flags_reg,
      rrex_pc=>rrex_pc, rrex_val_a=>rrex_val_a, rrex_val_b=>rrex_val_b,
      rrex_ra=>rrex_ra, rrex_rb=>rrex_rb, rrex_rd=>rrex_rd,
      rrex_imm6=>rrex_imm6, rrex_imm9=>rrex_imm9,
      rrex_use_imm=>rrex_use_imm, rrex_is_load=>rrex_is_load,
      rrex_is_store=>rrex_is_store, rrex_is_branch=>rrex_is_branch,
      rrex_is_jal=>rrex_is_jal, rrex_is_jlr=>rrex_is_jlr,
      rrex_is_jri=>rrex_is_jri, rrex_is_lli=>rrex_is_lli,
      rrex_complement=>rrex_complement, rrex_reg_write=>rrex_reg_write,
      rrex_upd_flags=>rrex_upd_flags, rrex_z_only=>rrex_z_only,
      rrex_alu_op=>rrex_alu_op, rrex_cond=>rrex_cond,
      rrex_br_type=>rrex_br_type, rrex_flags=>rrex_flags,
      rrex_valid=>rrex_valid);

  u_ex : entity work.stage_ex
    port map (clk=>clk, rst=>rst, flush=>flush_ex_s,
      rrex_pc=>rrex_pc, rrex_val_a=>rrex_val_a, rrex_val_b=>rrex_val_b,
      rrex_ra=>rrex_ra, rrex_rb=>rrex_rb, rrex_rd=>rrex_rd,
      rrex_imm6=>rrex_imm6, rrex_imm9=>rrex_imm9,
      rrex_use_imm=>rrex_use_imm, rrex_is_load=>rrex_is_load,
      rrex_is_store=>rrex_is_store, rrex_is_branch=>rrex_is_branch,
      rrex_is_jal=>rrex_is_jal, rrex_is_jlr=>rrex_is_jlr,
      rrex_is_jri=>rrex_is_jri, rrex_is_lli=>rrex_is_lli,
      rrex_complement=>rrex_complement, rrex_reg_write=>rrex_reg_write,
      rrex_upd_flags=>rrex_upd_flags, rrex_z_only=>rrex_z_only,
      rrex_alu_op=>rrex_alu_op, rrex_cond=>rrex_cond,
      rrex_br_type=>rrex_br_type, rrex_flags=>rrex_flags,
      rrex_valid=>rrex_valid,
      fwd_ex_val=>exma_alu_result, fwd_ex_reg=>exma_rd, fwd_ex_en=>exma_reg_write,
      fwd_ma_val=>mawb_result,     fwd_ma_reg=>mawb_rd, fwd_ma_en=>mawb_reg_write,
      carry_flag=>flags_reg(1),
      branch_taken=>branch_taken_s, branch_target=>branch_target_s,
      exma_pc=>exma_pc, exma_alu_result=>exma_alu_result,
      exma_store_data=>exma_store_data, exma_rd=>exma_rd,
      exma_is_load=>exma_is_load, exma_is_store=>exma_is_store,
      exma_reg_write=>exma_reg_write, exma_upd_flags=>exma_upd_flags,
      exma_z_only=>exma_z_only, exma_new_flags=>exma_new_flags,
      exma_valid=>exma_valid);

  u_ma : entity work.stage_ma
    port map (clk=>clk, rst=>rst,
      exma_pc=>exma_pc, exma_alu_result=>exma_alu_result,
      exma_store_data=>exma_store_data, exma_rd=>exma_rd,
      exma_is_load=>exma_is_load, exma_is_store=>exma_is_store,
      exma_reg_write=>exma_reg_write, exma_upd_flags=>exma_upd_flags,
      exma_z_only=>exma_z_only, exma_new_flags=>exma_new_flags,
      exma_valid=>exma_valid,
      dmem_wr_en=>dmem_wr_en_s, dmem_addr=>dmem_addr_s,
      dmem_wr_data=>dmem_wr_data_s, dmem_rd_data=>dmem_rd_data_s,
      mawb_pc=>mawb_pc, mawb_result=>mawb_result, mawb_rd=>mawb_rd,
      mawb_reg_write=>mawb_reg_write, mawb_upd_flags=>mawb_upd_flags,
      mawb_z_only=>mawb_z_only, mawb_new_flags=>mawb_new_flags,
      mawb_valid=>mawb_valid);

  u_wb : entity work.stage_wb
    port map (clk=>clk, rst=>rst,
      mawb_result=>mawb_result, mawb_rd=>mawb_rd,
      mawb_reg_write=>mawb_reg_write, mawb_upd_flags=>mawb_upd_flags,
      mawb_z_only=>mawb_z_only, mawb_new_flags=>mawb_new_flags,
      mawb_valid=>mawb_valid,
      rf_wr_en=>rf_wr_en, rf_wr_addr=>rf_wr_addr, rf_wr_data=>rf_wr_data,
      flags_wr=>flags_wr_s, flags_z_only=>flags_z_only_s, new_flags=>new_flags_s);

  u_hazard : entity work.hazard_unit
    port map (
      rr_ra=>idrr_ra, rr_rb=>idrr_rb, rr_valid=>idrr_valid,
      ex_is_load=>rrex_is_load, ex_rd=>rrex_rd, ex_valid=>rrex_valid,
      id_stall_up=>id_stall_up,
      stall_if=>stall_if_s, stall_id=>stall_id_s,
      stall_rr=>stall_rr_s, flush_ex=>flush_ex_s);

  -- ==============================================================
  -- Diagnostic: print every WB register write (for timing debug)
  -- ==============================================================
  process(clk)
  begin
    if rising_edge(clk) then
      if rf_wr_en = '1' then
        report "WB_WRITE  R" & integer'image(to_integer(unsigned(rf_wr_addr))) &
               " = 0x" & to_hstring(rf_wr_data) severity note;
      end if;
    end if;
  end process;

  -- ==============================================================
  -- Stimulus: variable-based pass/fail, direct WB observation
  -- ==============================================================
  process
    variable pv : integer := 0;
    variable fv : integer := 0;

    procedure ck(tc:integer; nm:string; got,exp:std_logic_vector) is
    begin
      if got=exp then
        report "TC"&integer'image(tc)&" PASS  "&nm severity note; pv:=pv+1;
      else
        report "TC"&integer'image(tc)&" FAIL  "&nm&
               "  got=0x"&to_hstring(got)&" exp=0x"&to_hstring(exp)
               severity note; fv:=fv+1;
      end if;
    end procedure;

    procedure cn(n:integer) is
    begin
      for i in 1 to n loop wait until rising_edge(clk); end loop;
      wait for 1 ns;
    end procedure;

  begin
    -- Reset for 4 cycles
    rst <= '1'; cn(4); rst <= '0';

    -- Run 60 cycles: enough for 11 instructions + stalls + JAL flush to drain
    -- Word 0 enters IF at cycle 1, Word 10 exits WB at ~cycle 28.
    -- 60 cycles gives plenty of margin.
    cn(60);

    -- -------------------------------------------------------
    -- Check final register state via obs_reg_file
    -- obs_reg_file is an async-read RF that mirrors WB writes.
    -- All writes have completed after 60 cycles.
    -- -------------------------------------------------------
    -- Dump all registers unconditionally, then check
    obs_addr_s <= "000"; wait for 1 ns;
    report "REG R0=" & to_hstring(obs_data_s) severity note;
    obs_addr_s <= "001"; wait for 1 ns;
    report "REG R1=" & to_hstring(obs_data_s) severity note;
    ck(101,"R1=5",  obs_data_s, x"0005");
    obs_addr_s <= "010"; wait for 1 ns;
    report "REG R2=" & to_hstring(obs_data_s) severity note;
    ck(102,"R2=15", obs_data_s, x"000F");
    obs_addr_s <= "011"; wait for 1 ns;
    report "REG R3=" & to_hstring(obs_data_s) severity note;
    ck(103,"R3=8",  obs_data_s, x"0008");
    obs_addr_s <= "100"; wait for 1 ns;
    report "REG R4=" & to_hstring(obs_data_s) severity note;
    ck(104,"R4=8",  obs_data_s, x"0008");
    obs_addr_s <= "101"; wait for 1 ns;
    report "REG R5=" & to_hstring(obs_data_s) severity note;
    ck(105,"R5=13", obs_data_s, x"000D");
    obs_addr_s <= "110"; wait for 1 ns;
    report "REG R6=" & to_hstring(obs_data_s) severity note;
    ck(106,"R6=7",  obs_data_s, x"0007");
    obs_addr_s <= "111"; wait for 1 ns;
    report "REG R7=" & to_hstring(obs_data_s) severity note;
    ck(107,"R7=0x0012", obs_data_s, x"0012");
    report "MEM[0]=" & to_hstring(dmem_obs_out) severity note;
    ck(108,"mem[0]=8", dmem_obs_out, x"0008");

    report "========================================" severity note;
    report "INTEGRATION TB: PASS="&integer'image(pv)&
           "  FAIL="&integer'image(fv) severity note;
    if fv=0 then report "ALL INTEGRATION TESTS PASSED" severity note;
    else report "SOME INTEGRATION TESTS FAILED" severity failure; end if;
    wait;
  end process;
end architecture sim;