-- all inter-stage connections are FLAT signals.
library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity iitb_risc26_top is
  port (
    clk : in std_logic;
    rst : in std_logic
  );
end entity iitb_risc26_top;

-- Hazard handling:
--   1. RAW data hazards      → full forwarding (EX→EX, MA→EX)
--   2. Load-use hazard       → 1-cycle stall + bubble (hazard_unit)
--   3. Branch / Jump         → 2-cycle flush (resolved in EX)
--   4. LM/SM multi-register  → ID state machine stalls IF,issues one LW/SW per cycle

architecture rtl of iitb_risc26_top is

  -- IF / ID  inter-stage signals
  signal ifid_pc        : std_logic_vector(WORD_W-1 downto 0);
  signal ifid_instr     : std_logic_vector(WORD_W-1 downto 0);
  signal ifid_valid     : std_logic;

  -- ID / RR  inter-stage signals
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

  -- RR / EX  inter-stage signals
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

  -- EX / MA  inter-stage signals
  signal exma_pc         : std_logic_vector(WORD_W-1 downto 0);
  signal exma_alu_result : std_logic_vector(WORD_W-1 downto 0);
  signal exma_store_data : std_logic_vector(WORD_W-1 downto 0);
  signal exma_rd         : std_logic_vector(REG_W-1 downto 0);
  signal exma_is_load    : std_logic;
  signal exma_is_store   : std_logic;
  signal exma_reg_write  : std_logic;
  signal exma_upd_flags  : std_logic;
  signal exma_z_only     : std_logic;
  signal exma_new_flags  : std_logic_vector(1 downto 0);
  signal exma_valid      : std_logic;


  -- MA / WB  inter-stage signals
  signal mawb_pc         : std_logic_vector(WORD_W-1 downto 0);
  signal mawb_result     : std_logic_vector(WORD_W-1 downto 0);
  signal mawb_rd         : std_logic_vector(REG_W-1 downto 0);
  signal mawb_reg_write  : std_logic;
  signal mawb_upd_flags  : std_logic;
  signal mawb_z_only     : std_logic;
  signal mawb_new_flags  : std_logic_vector(1 downto 0);
  signal mawb_valid      : std_logic;

  -- Hazard / control signals
  signal stall_if_s      : std_logic;
  signal stall_id_s      : std_logic;
  signal stall_rr_s      : std_logic;
  signal flush_ex_s      : std_logic;
  signal flush_rr_s      : std_logic;
  signal id_stall_up_s   : std_logic;   -- LM/SM expansion stall
  signal branch_taken_s  : std_logic;
  signal branch_target_s : std_logic_vector(WORD_W-1 downto 0);
  -- flush IF and ID on branch taken
  signal flush_if_id_s   : std_logic;


  -- Register file connections
  signal rf_val_a       : std_logic_vector(WORD_W-1 downto 0);
  signal rf_val_b       : std_logic_vector(WORD_W-1 downto 0);
  signal rf_wr_en       : std_logic;
  signal rf_wr_addr     : std_logic_vector(REG_W-1 downto 0);
  signal rf_wr_data     : std_logic_vector(WORD_W-1 downto 0);
  signal pc_out_s       : std_logic_vector(WORD_W-1 downto 0);


  -- Flags register
  signal flags_reg      : std_logic_vector(1 downto 0) := "00";
  signal flags_wr_s     : std_logic;
  signal flags_z_only_s : std_logic;
  signal new_flags_s    : std_logic_vector(1 downto 0);

  -- Memory signals
  signal imem_addr_s    : std_logic_vector(WORD_W-1 downto 0);
  signal imem_data_s    : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_wr_en_s   : std_logic;
  signal dmem_addr_s    : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_wr_data_s : std_logic_vector(WORD_W-1 downto 0);
  signal dmem_rd_data_s : std_logic_vector(WORD_W-1 downto 0);

begin


  -- Flush signal: branch taken flushes IF and ID
  flush_if_id_s <= branch_taken_s;
  -- flush_rr_s handled by hazard unit directly

 
  -- Inst mem
  u_imem : entity work.instr_mem
    port map (
      addr  => imem_addr_s,
      instr => imem_data_s
    );


  -- Data Memory
  u_dmem : entity work.data_mem
    port map (
      clk     => clk,
      wr_en   => dmem_wr_en_s,
      addr    => dmem_addr_s,
      wr_data => dmem_wr_data_s,
      rd_data => dmem_rd_data_s
    );

  
  -- RF,read addresses come from ID/RR register.
  u_rf : entity work.reg_file
    port map (
      clk      => clk,
      rst      => rst,
      rda_addr => idrr_ra,
      rda_data => rf_val_a,
      rdb_addr => idrr_rb,
      rdb_data => rf_val_b,
      rdc_addr => idrr_rd,     -- used for SM: store data of target reg
      rdc_data => open,
      wr_en    => rf_wr_en,
      wr_addr  => rf_wr_addr,
      wr_data  => rf_wr_data,
      pc_out   => pc_out_s,
      pc_in    => branch_target_s,
      pc_wr    => branch_taken_s
    );


  -- Flags
  process(clk, rst)
  begin
    if rst = '1' then
      flags_reg <= "00";
    elsif rising_edge(clk) then
      if flags_wr_s = '1' then
        if flags_z_only_s = '1' then
          flags_reg(0) <= new_flags_s(0);   -- Z only
        else
          flags_reg    <= new_flags_s;       -- C and Z
        end if;
      end if;
    end if;
  end process;

--IF
  u_if : entity work.stage_if
    port map (
      clk           => clk,
      rst           => rst,
      stall         => stall_if_s,
      flush         => flush_if_id_s,
      branch_taken  => branch_taken_s,
      branch_target => branch_target_s,
      imem_addr     => imem_addr_s,
      imem_data     => imem_data_s,
      ifid_pc       => ifid_pc,
      ifid_instr    => ifid_instr,
      ifid_valid    => ifid_valid
    );

--ID
  u_id : entity work.stage_id
    port map (
      clk            => clk,
      rst            => rst,
      flush          => flush_if_id_s,
      stall_dn       => stall_id_s,
      ifid_pc        => ifid_pc,
      ifid_instr     => ifid_instr,
      ifid_valid     => ifid_valid,
      stall_up       => id_stall_up_s,
      idrr_pc        => idrr_pc,
      idrr_ra        => idrr_ra,
      idrr_rb        => idrr_rb,
      idrr_rd        => idrr_rd,
      idrr_imm6      => idrr_imm6,
      idrr_imm9      => idrr_imm9,
      idrr_use_imm   => idrr_use_imm,
      idrr_is_load   => idrr_is_load,
      idrr_is_store  => idrr_is_store,
      idrr_is_branch => idrr_is_branch,
      idrr_is_jal    => idrr_is_jal,
      idrr_is_jlr    => idrr_is_jlr,
      idrr_is_jri    => idrr_is_jri,
      idrr_is_lli    => idrr_is_lli,
      idrr_complement=> idrr_complement,
      idrr_reg_write => idrr_reg_write,
      idrr_upd_flags => idrr_upd_flags,
      idrr_z_only    => idrr_z_only,
      idrr_alu_op    => idrr_alu_op,
      idrr_cond      => idrr_cond,
      idrr_br_type   => idrr_br_type,
      idrr_valid     => idrr_valid
    );

--RR
  u_rr : entity work.stage_rr
    port map (
      clk            => clk,
      rst            => rst,
      flush          => flush_rr_s,
      stall          => stall_rr_s,
      idrr_pc        => idrr_pc,
      idrr_ra        => idrr_ra,
      idrr_rb        => idrr_rb,
      idrr_rd        => idrr_rd,
      idrr_imm6      => idrr_imm6,
      idrr_imm9      => idrr_imm9,
      idrr_use_imm   => idrr_use_imm,
      idrr_is_load   => idrr_is_load,
      idrr_is_store  => idrr_is_store,
      idrr_is_branch => idrr_is_branch,
      idrr_is_jal    => idrr_is_jal,
      idrr_is_jlr    => idrr_is_jlr,
      idrr_is_jri    => idrr_is_jri,
      idrr_is_lli    => idrr_is_lli,
      idrr_complement=> idrr_complement,
      idrr_reg_write => idrr_reg_write,
      idrr_upd_flags => idrr_upd_flags,
      idrr_z_only    => idrr_z_only,
      idrr_alu_op    => idrr_alu_op,
      idrr_cond      => idrr_cond,
      idrr_br_type   => idrr_br_type,
      idrr_valid     => idrr_valid,
      rf_val_a       => rf_val_a,
      rf_val_b       => rf_val_b,
      flags_in       => flags_reg,
      rrex_pc        => rrex_pc,
      rrex_val_a     => rrex_val_a,
      rrex_val_b     => rrex_val_b,
      rrex_ra        => rrex_ra,
      rrex_rb        => rrex_rb,
      rrex_rd        => rrex_rd,
      rrex_imm6      => rrex_imm6,
      rrex_imm9      => rrex_imm9,
      rrex_use_imm   => rrex_use_imm,
      rrex_is_load   => rrex_is_load,
      rrex_is_store  => rrex_is_store,
      rrex_is_branch => rrex_is_branch,
      rrex_is_jal    => rrex_is_jal,
      rrex_is_jlr    => rrex_is_jlr,
      rrex_is_jri    => rrex_is_jri,
      rrex_is_lli    => rrex_is_lli,
      rrex_complement=> rrex_complement,
      rrex_reg_write => rrex_reg_write,
      rrex_upd_flags => rrex_upd_flags,
      rrex_z_only    => rrex_z_only,
      rrex_alu_op    => rrex_alu_op,
      rrex_cond      => rrex_cond,
      rrex_br_type   => rrex_br_type,
      rrex_flags     => rrex_flags,
      rrex_valid     => rrex_valid
    );

 --EX
  u_ex : entity work.stage_ex
    port map (
      clk             => clk,
      rst             => rst,
      flush           => flush_ex_s,
      rrex_pc         => rrex_pc,
      rrex_val_a      => rrex_val_a,
      rrex_val_b      => rrex_val_b,
      rrex_ra         => rrex_ra,
      rrex_rb         => rrex_rb,
      rrex_rd         => rrex_rd,
      rrex_imm6       => rrex_imm6,
      rrex_imm9       => rrex_imm9,
      rrex_use_imm    => rrex_use_imm,
      rrex_is_load    => rrex_is_load,
      rrex_is_store   => rrex_is_store,
      rrex_is_branch  => rrex_is_branch,
      rrex_is_jal     => rrex_is_jal,
      rrex_is_jlr     => rrex_is_jlr,
      rrex_is_jri     => rrex_is_jri,
      rrex_is_lli     => rrex_is_lli,
      rrex_complement => rrex_complement,
      rrex_reg_write  => rrex_reg_write,
      rrex_upd_flags  => rrex_upd_flags,
      rrex_z_only     => rrex_z_only,
      rrex_alu_op     => rrex_alu_op,
      rrex_cond       => rrex_cond,
      rrex_br_type    => rrex_br_type,
      rrex_flags      => rrex_flags,
      rrex_valid      => rrex_valid,
      -- Forwarding: EX/MA (one stage ahead)
      fwd_ex_val      => exma_alu_result,
      fwd_ex_reg      => exma_rd,
      fwd_ex_en       => exma_reg_write,
      -- Forwarding: MA/WB (two stages ahead)
      fwd_ma_val      => mawb_result,
      fwd_ma_reg      => mawb_rd,
      fwd_ma_en       => mawb_reg_write,
      carry_flag      => flags_reg(1),
      branch_taken    => branch_taken_s,
      branch_target   => branch_target_s,
      exma_pc         => exma_pc,
      exma_alu_result => exma_alu_result,
      exma_store_data => exma_store_data,
      exma_rd         => exma_rd,
      exma_is_load    => exma_is_load,
      exma_is_store   => exma_is_store,
      exma_reg_write  => exma_reg_write,
      exma_upd_flags  => exma_upd_flags,
      exma_z_only     => exma_z_only,
      exma_new_flags  => exma_new_flags,
      exma_valid      => exma_valid
    );

--MA
  u_ma : entity work.stage_ma
    port map (
      clk             => clk,
      rst             => rst,
      exma_pc         => exma_pc,
      exma_alu_result => exma_alu_result,
      exma_store_data => exma_store_data,
      exma_rd         => exma_rd,
      exma_is_load    => exma_is_load,
      exma_is_store   => exma_is_store,
      exma_reg_write  => exma_reg_write,
      exma_upd_flags  => exma_upd_flags,
      exma_z_only     => exma_z_only,
      exma_new_flags  => exma_new_flags,
      exma_valid      => exma_valid,
      dmem_wr_en      => dmem_wr_en_s,
      dmem_addr       => dmem_addr_s,
      dmem_wr_data    => dmem_wr_data_s,
      dmem_rd_data    => dmem_rd_data_s,
      mawb_pc         => mawb_pc,
      mawb_result     => mawb_result,
      mawb_rd         => mawb_rd,
      mawb_reg_write  => mawb_reg_write,
      mawb_upd_flags  => mawb_upd_flags,
      mawb_z_only     => mawb_z_only,
      mawb_new_flags  => mawb_new_flags,
      mawb_valid      => mawb_valid
    );

--WB
  u_wb : entity work.stage_wb
    port map (
      clk            => clk,
      rst            => rst,
      mawb_result    => mawb_result,
      mawb_rd        => mawb_rd,
      mawb_reg_write => mawb_reg_write,
      mawb_upd_flags => mawb_upd_flags,
      mawb_z_only    => mawb_z_only,
      mawb_new_flags => mawb_new_flags,
      mawb_valid     => mawb_valid,
      rf_wr_en       => rf_wr_en,
      rf_wr_addr     => rf_wr_addr,
      rf_wr_data     => rf_wr_data,
      flags_wr       => flags_wr_s,
      flags_z_only   => flags_z_only_s,
      new_flags      => new_flags_s
    );

  -- Hazard Detection Unit
  u_hazard : entity work.hazard_unit
    port map (
      rr_ra       => idrr_ra,
      rr_rb       => idrr_rb,
      rr_valid    => idrr_valid,
      ex_is_load  => rrex_is_load,
      ex_rd       => rrex_rd,
      ex_valid    => rrex_valid,
      id_stall_up => id_stall_up_s,
      stall_if    => stall_if_s,
      stall_id    => stall_id_s,
      stall_rr    => stall_rr_s,
      flush_rr    => flush_rr_s,
      flush_ex    => flush_ex_s
    );

end architecture rtl;