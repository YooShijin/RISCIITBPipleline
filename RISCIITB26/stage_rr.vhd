
-- stage_rr.vhd  -  Stage 3: Register Read

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;  -- WORD_W, REG_W, IMM6_W, IMM9_W constants

entity stage_rr is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;
    flush          : in  std_logic;  -- kill instruction in this stage
    stall          : in  std_logic;  -- hold RR/EX, do not latch new values

    -- inputs from ID/RR pipeline register
    idrr_pc        : in  std_logic_vector(WORD_W-1 downto 0);
    idrr_ra        : in  std_logic_vector(REG_W-1 downto 0);
    idrr_rb        : in  std_logic_vector(REG_W-1 downto 0);
    idrr_rd        : in  std_logic_vector(REG_W-1 downto 0);
    idrr_imm6      : in  std_logic_vector(IMM6_W-1 downto 0);
    idrr_imm9      : in  std_logic_vector(IMM9_W-1 downto 0);
    idrr_use_imm   : in  std_logic;
    idrr_is_load   : in  std_logic;
    idrr_is_store  : in  std_logic;
    idrr_is_branch : in  std_logic;
    idrr_is_jal    : in  std_logic;
    idrr_is_jlr    : in  std_logic;
    idrr_is_jri    : in  std_logic;
    idrr_is_lli    : in  std_logic;
    idrr_complement: in  std_logic;
    idrr_reg_write : in  std_logic;
    idrr_upd_flags : in  std_logic;
    idrr_z_only    : in  std_logic;
    idrr_alu_op    : in  std_logic_vector(2 downto 0);
    idrr_cond      : in  std_logic_vector(1 downto 0);
    idrr_br_type   : in  std_logic_vector(1 downto 0);
    idrr_valid     : in  std_logic;

    -- register file read results, come directly from reg_file ports
    rf_val_a       : in  std_logic_vector(WORD_W-1 downto 0);
    rf_val_b       : in  std_logic_vector(WORD_W-1 downto 0);

    -- current flags snapshot, needed by EX for predicated instructions
    flags_in       : in  std_logic_vector(1 downto 0);  -- (1)=C (0)=Z

    -- RR/EX pipeline register outputs
    rrex_pc        : out std_logic_vector(WORD_W-1 downto 0);
    rrex_val_a     : out std_logic_vector(WORD_W-1 downto 0);  -- forwarded in EX if needed
    rrex_val_b     : out std_logic_vector(WORD_W-1 downto 0);
    rrex_ra        : out std_logic_vector(REG_W-1 downto 0);   -- ra and rb addresses kept for forwarding mux in EX
    rrex_rb        : out std_logic_vector(REG_W-1 downto 0);
    rrex_rd        : out std_logic_vector(REG_W-1 downto 0);
    rrex_imm6      : out std_logic_vector(IMM6_W-1 downto 0);
    rrex_imm9      : out std_logic_vector(IMM9_W-1 downto 0);
    rrex_use_imm   : out std_logic;
    rrex_is_load   : out std_logic;
    rrex_is_store  : out std_logic;
    rrex_is_branch : out std_logic;
    rrex_is_jal    : out std_logic;
    rrex_is_jlr    : out std_logic;
    rrex_is_jri    : out std_logic;
    rrex_is_lli    : out std_logic;
    rrex_complement: out std_logic;
    rrex_reg_write : out std_logic;
    rrex_upd_flags : out std_logic;
    rrex_z_only    : out std_logic;
    rrex_alu_op    : out std_logic_vector(2 downto 0);
    rrex_cond      : out std_logic_vector(1 downto 0);
    rrex_br_type   : out std_logic_vector(1 downto 0);
    rrex_flags     : out std_logic_vector(1 downto 0);  -- flags snapshot passed to EX
    rrex_valid     : out std_logic
  );
end entity stage_rr;

architecture rtl of stage_rr is
begin

  process(clk, rst)
  begin
    if rst = '1' then
      -- clear all RR/EX outputs on reset
      rrex_pc        <= (others=>'0');
      rrex_val_a     <= (others=>'0');
      rrex_val_b     <= (others=>'0');
      rrex_ra        <= (others=>'0');
      rrex_rb        <= (others=>'0');
      rrex_rd        <= (others=>'0');
      rrex_imm6      <= (others=>'0');
      rrex_imm9      <= (others=>'0');
      rrex_use_imm   <= '0';
      rrex_is_load   <= '0';
      rrex_is_store  <= '0';
      rrex_is_branch <= '0';
      rrex_is_jal    <= '0';
      rrex_is_jlr    <= '0';
      rrex_is_jri    <= '0';
      rrex_is_lli    <= '0';
      rrex_complement<= '0';
      rrex_reg_write <= '0';
      rrex_upd_flags <= '0';
      rrex_z_only    <= '0';
      rrex_alu_op    <= ALU_NOP;
      rrex_cond      <= CZ_00;
      rrex_br_type   <= BR_NONE;
      rrex_flags     <= "00";
      rrex_valid     <= '0';

    elsif rising_edge(clk) then

      if flush = '1' then
        -- insert bubble, kill all control signals so instruction does nothing
        rrex_valid     <= '0';
        rrex_reg_write <= '0';
        rrex_is_load   <= '0';
        rrex_is_store  <= '0';
        rrex_is_branch <= '0';
        rrex_is_jal    <= '0';
        rrex_is_jlr    <= '0';
        rrex_is_jri    <= '0';

      elsif stall = '0' then
        -- normal operation, latch all ID/RR inputs and register file values into RR/EX
        rrex_pc        <= idrr_pc;
        rrex_val_a     <= rf_val_a;  -- actual register data read this cycle
        rrex_val_b     <= rf_val_b;
        rrex_ra        <= idrr_ra;
        rrex_rb        <= idrr_rb;
        rrex_rd        <= idrr_rd;
        rrex_imm6      <= idrr_imm6;
        rrex_imm9      <= idrr_imm9;
        rrex_use_imm   <= idrr_use_imm;
        rrex_is_load   <= idrr_is_load;
        rrex_is_store  <= idrr_is_store;
        rrex_is_branch <= idrr_is_branch;
        rrex_is_jal    <= idrr_is_jal;
        rrex_is_jlr    <= idrr_is_jlr;
        rrex_is_jri    <= idrr_is_jri;
        rrex_is_lli    <= idrr_is_lli;
        rrex_complement<= idrr_complement;
        rrex_reg_write <= idrr_reg_write;
        rrex_upd_flags <= idrr_upd_flags;
        rrex_z_only    <= idrr_z_only;
        rrex_alu_op    <= idrr_alu_op;
        rrex_cond      <= idrr_cond;
        rrex_br_type   <= idrr_br_type;
        rrex_flags     <= flags_in;  -- snapshot current flags for predication check in EX
        rrex_valid     <= idrr_valid;

      end if;
      -- stall=1 and flush=0 means hold everything, do nothing this cycle

    end if;
  end process;

end architecture rtl;