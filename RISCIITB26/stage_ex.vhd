
-- stage_ex.vhd  -  Stage 4: Execute

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;  -- REG_W, WORD_W, IMM6_W, IMM9_W and condition constants

entity stage_ex is
  port (
    clk             : in  std_logic;
    rst             : in  std_logic;
    flush           : in  std_logic;  -- flush on branch taken or hazard

    -- inputs coming from RR/EX pipeline register
    rrex_pc         : in  std_logic_vector(WORD_W-1 downto 0);
    rrex_val_a      : in  std_logic_vector(WORD_W-1 downto 0);
    rrex_val_b      : in  std_logic_vector(WORD_W-1 downto 0);
    rrex_ra         : in  std_logic_vector(REG_W-1 downto 0);
    rrex_rb         : in  std_logic_vector(REG_W-1 downto 0);
    rrex_rd         : in  std_logic_vector(REG_W-1 downto 0);
    rrex_imm6       : in  std_logic_vector(IMM6_W-1 downto 0);
    rrex_imm9       : in  std_logic_vector(IMM9_W-1 downto 0);
    rrex_use_imm    : in  std_logic;
    rrex_is_load    : in  std_logic;
    rrex_is_store   : in  std_logic;
    rrex_is_branch  : in  std_logic;
    rrex_is_jal     : in  std_logic;
    rrex_is_jlr     : in  std_logic;
    rrex_is_jri     : in  std_logic;
    rrex_is_lli     : in  std_logic;
    rrex_complement : in  std_logic;  -- if 1, B operand is bitwise complemented
    rrex_reg_write  : in  std_logic;
    rrex_upd_flags  : in  std_logic;
    rrex_z_only     : in  std_logic;  -- only update Z flag, preserve carry
    rrex_alu_op     : in  std_logic_vector(2 downto 0);
    rrex_cond       : in  std_logic_vector(1 downto 0);
    rrex_br_type    : in  std_logic_vector(1 downto 0);
    rrex_flags      : in  std_logic_vector(1 downto 0);  -- C(1) Z(0)
    rrex_valid      : in  std_logic;

    -- forwarding from EX/MA (one stage ahead), higher priority
    fwd_ex_val      : in  std_logic_vector(WORD_W-1 downto 0);
    fwd_ex_reg      : in  std_logic_vector(REG_W-1 downto 0);
    fwd_ex_en       : in  std_logic;

    -- forwarding from MA/WB (two stages ahead), lower priority
    fwd_ma_val      : in  std_logic_vector(WORD_W-1 downto 0);
    fwd_ma_reg      : in  std_logic_vector(REG_W-1 downto 0);
    fwd_ma_en       : in  std_logic;

    carry_flag      : in  std_logic;  -- current carry, needed for AWC/ACW

    -- branch result goes back to IF stage to redirect fetch
    branch_taken    : out std_logic;
    branch_target   : out std_logic_vector(WORD_W-1 downto 0);

    -- EX/MA pipeline register outputs
    exma_pc         : out std_logic_vector(WORD_W-1 downto 0);
    exma_alu_result : out std_logic_vector(WORD_W-1 downto 0);
    exma_store_data : out std_logic_vector(WORD_W-1 downto 0);  -- for SW
    exma_rd         : out std_logic_vector(REG_W-1 downto 0);
    exma_is_load    : out std_logic;
    exma_is_store   : out std_logic;
    exma_reg_write  : out std_logic;
    exma_upd_flags  : out std_logic;
    exma_z_only     : out std_logic;
    exma_new_flags  : out std_logic_vector(1 downto 0);
    exma_valid      : out std_logic
  );
end entity stage_ex;

architecture rtl of stage_ex is

  -- forwarded values of A and B after mux selection
  signal a_fwd  : std_logic_vector(WORD_W-1 downto 0);
  signal b_fwd  : std_logic_vector(WORD_W-1 downto 0);

  -- B after optional bitwise complement
  signal b_comp : std_logic_vector(WORD_W-1 downto 0);

  -- final B going into ALU (register, imm6 or imm9)
  signal b_eff  : std_logic_vector(WORD_W-1 downto 0);

  -- sign/zero extended immediates to full word width
  signal imm6_sext : std_logic_vector(WORD_W-1 downto 0);
  signal imm9_sext : std_logic_vector(WORD_W-1 downto 0);
  signal imm9_zext : std_logic_vector(WORD_W-1 downto 0);

  -- ALU outputs
  signal alu_res   : std_logic_vector(WORD_W-1 downto 0);
  signal alu_cout  : std_logic;
  signal alu_zout  : std_logic;

  -- 1 if predication condition is satisfied, 0 means instruction acts as NOP
  signal cond_ok   : std_logic;

begin

  -- Forwarding mux: EX/MA has priority over MA/WB
  -- if neither forwarding source matches, use register file value
  a_fwd <= fwd_ex_val when (fwd_ex_en = '1' and fwd_ex_reg = rrex_ra) else
           fwd_ma_val when (fwd_ma_en = '1' and fwd_ma_reg = rrex_ra) else
           rrex_val_a;

  b_fwd <= fwd_ex_val when (fwd_ex_en = '1' and fwd_ex_reg = rrex_rb) else
           fwd_ma_val when (fwd_ma_en = '1' and fwd_ma_reg = rrex_rb) else
           rrex_val_b;

  -- complement B if instruction needs it (ACA, ACW, NCC etc.)
  b_comp <= not b_fwd when rrex_complement = '1' else b_fwd;

  -- sign extend imm6, sign extend imm9, zero extend imm9
  -- LLI uses zero extended imm9, branches use sign extended imm6
  imm6_sext <= (WORD_W-1 downto IMM6_W => rrex_imm6(IMM6_W-1)) & rrex_imm6;
  imm9_sext <= (WORD_W-1 downto IMM9_W => rrex_imm9(IMM9_W-1)) & rrex_imm9;
  imm9_zext <= (WORD_W-1 downto IMM9_W => '0')                  & rrex_imm9;

  -- select final B operand for ALU
  -- LLI gets zero extended imm9, other imm instructions get sext imm6
  b_eff <= imm6_sext when rrex_use_imm = '1' and rrex_is_lli = '0' else
           imm9_zext when rrex_is_lli  = '1' else
           b_comp;

  -- ALU instance
  u_alu : entity work.alu
    port map (
      alu_op    => rrex_alu_op,
      a         => a_fwd,
      b         => b_eff,
      carry_in  => carry_flag,
      result    => alu_res,
      carry_out => alu_cout,
      zero_out  => alu_zout
    );

  -- Predication: check if condition bits are satisfied
  -- if not satisfied, reg_write/is_load/is_store will be suppressed
  process(rrex_cond, rrex_flags)
  begin
    case rrex_cond is
      when CZ_00  => cond_ok <= '1';            -- unconditional, always execute
      when CZ_Z   => cond_ok <= rrex_flags(0);  -- execute only if Z = 1
      when CZ_C   => cond_ok <= rrex_flags(1);  -- execute only if C = 1
      when CZ_11  => cond_ok <= '1';            -- AWC always executes
      when others => cond_ok <= '1';
    end case;
  end process;

  -- Sequential: branch resolution + latch EX/MA pipeline register
  process(clk, rst)
    variable taken    : std_logic;
    variable tgt      : std_logic_vector(WORD_W-1 downto 0);
    variable sub_r    : signed(WORD_W-1 downto 0);
    variable eff_rw   : std_logic;
    variable eff_load : std_logic;
    variable eff_store: std_logic;
    variable new_c    : std_logic;
    variable new_z    : std_logic;
  begin
    if rst = '1' then
      -- clear everything on reset
      branch_taken    <= '0';
      branch_target   <= (others=>'0');
      exma_pc         <= (others=>'0');
      exma_alu_result <= (others=>'0');
      exma_store_data <= (others=>'0');
      exma_rd         <= (others=>'0');
      exma_is_load    <= '0';
      exma_is_store   <= '0';
      exma_reg_write  <= '0';
      exma_upd_flags  <= '0';
      exma_z_only     <= '0';
      exma_new_flags  <= "00";
      exma_valid      <= '0';

    elsif rising_edge(clk) then

      if flush = '1' then
        -- pipeline flush: kill this instruction, act as NOP
        branch_taken   <= '0';
        exma_valid     <= '0';
        exma_reg_write <= '0';
        exma_is_load   <= '0';
        exma_is_store  <= '0';
        exma_upd_flags <= '0';

      else
        taken := '0';
        tgt   := (others=>'0');

        -- predication: if condition not met, suppress all writes
        -- instruction effectively becomes a NOP
        if cond_ok = '1' then
          eff_rw    := rrex_reg_write;
          eff_load  := rrex_is_load;
          eff_store := rrex_is_store;
        else
          eff_rw    := '0';
          eff_load  := '0';
          eff_store := '0';
        end if;

        -- compute new flags
        -- z_only means only Z updates, carry is preserved as is
        if rrex_z_only = '1' then
          new_c := rrex_flags(1);  -- carry unchanged
          new_z := alu_zout;
        else
          new_c := alu_cout;
          new_z := alu_zout;
        end if;

        -- Branch evaluation: BEQ, BLT, BLE
        -- target = PC + sext(imm6) * 2
        if rrex_is_branch = '1' and rrex_valid = '1' then
          sub_r := signed(a_fwd) - signed(b_fwd);
          case rrex_br_type is
            when BR_BEQ =>
              if a_fwd = b_fwd   then taken := '1'; end if;
            when BR_BLT =>
              if sub_r < 0       then taken := '1'; end if;
            when BR_BLE =>
              if sub_r <= 0      then taken := '1'; end if;
            when others => null;
          end case;
          tgt := std_logic_vector(
                   unsigned(rrex_pc) +
                   unsigned(resize(signed(rrex_imm6) * 2, WORD_W)));
        end if;

        -- JAL: jump and link, target = PC + sext(imm9) * 2
        -- link value (PC+2) is stored in rd, handled below
        if rrex_is_jal = '1' and rrex_valid = '1' then
          taken := '1';
          tgt := std_logic_vector(
                   unsigned(rrex_pc) +
                   unsigned(resize(signed(rrex_imm9) * 2, WORD_W)));
        end if;

        -- JLR: jump to address in register RA
        if rrex_is_jlr = '1' and rrex_valid = '1' then
          taken := '1';
          tgt   := a_fwd;
        end if;

        -- JRI: jump to RA + sext(imm9) * 2
        if rrex_is_jri = '1' and rrex_valid = '1' then
          taken := '1';
          tgt := std_logic_vector(
                   unsigned(a_fwd) +
                   unsigned(resize(signed(rrex_imm9) * 2, WORD_W)));
        end if;

        branch_taken  <= taken;
        branch_target <= tgt;

        -- latch outputs into EX/MA pipeline register
        exma_pc         <= rrex_pc;
        exma_rd         <= rrex_rd;
        exma_is_load    <= eff_load;
        exma_is_store   <= eff_store;
        exma_reg_write  <= eff_rw;
        exma_upd_flags  <= rrex_upd_flags and cond_ok;
        exma_z_only     <= rrex_z_only;
        exma_new_flags  <= new_c & new_z;
        exma_valid      <= rrex_valid;
        exma_store_data <= b_fwd;  -- store uses the actual register value, not ALU result

        -- JAL and JLR write PC+2 as link address into rd, not the ALU result
        if rrex_is_jal = '1' or rrex_is_jlr = '1' then
          exma_alu_result <= std_logic_vector(unsigned(rrex_pc) + 2);
        else
          exma_alu_result <= alu_res;
        end if;

      end if;
    end if;
  end process;

end architecture rtl;