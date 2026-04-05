-- stage_id.vhd  -  Stage 2: Instruction Decode

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;  -- all our custom constants like REG_W, WORD_W, opcodes etc.

entity stage_id is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;

    flush          : in  std_logic;   -- branch redirect, kills IF and ID both
    stall_dn       : in  std_logic;   -- stall from downstream (load-use or EX/MA full)

    -- inputs from IF/ID pipeline register
    ifid_pc        : in  std_logic_vector(WORD_W-1 downto 0);
    ifid_instr     : in  std_logic_vector(WORD_W-1 downto 0);
    ifid_valid     : in  std_logic;

    stall_up       : out std_logic;   -- we assert this to freeze IF during LM/SM expansion

    -- ID/RR pipeline register outputs
    idrr_pc        : out std_logic_vector(WORD_W-1 downto 0);

    -- register addresses
    idrr_ra        : out std_logic_vector(REG_W-1 downto 0);
    idrr_rb        : out std_logic_vector(REG_W-1 downto 0);
    idrr_rd        : out std_logic_vector(REG_W-1 downto 0);  -- destination register

    -- immediate fields
    idrr_imm6      : out std_logic_vector(IMM6_W-1 downto 0);
    idrr_imm9      : out std_logic_vector(IMM9_W-1 downto 0);

    -- control signals going to next stages
    idrr_use_imm   : out std_logic;   -- 1 means ALU uses imm6 as second operand
    idrr_is_load   : out std_logic;
    idrr_is_store  : out std_logic;
    idrr_is_branch : out std_logic;
    idrr_is_jal    : out std_logic;
    idrr_is_jlr    : out std_logic;
    idrr_is_jri    : out std_logic;
    idrr_is_lli    : out std_logic;
    idrr_complement: out std_logic;   -- negate RB before sending to ALU
    idrr_reg_write : out std_logic;
    idrr_upd_flags : out std_logic;
    idrr_z_only    : out std_logic;   -- only Z flag updates, carry stays same
    idrr_alu_op    : out std_logic_vector(2 downto 0);
    idrr_cond      : out std_logic_vector(1 downto 0);  -- predicate condition bits
    idrr_br_type   : out std_logic_vector(1 downto 0);  -- BEQ / BLT / BLE
    idrr_valid     : out std_logic
  );
end entity stage_id;

architecture rtl of stage_id is

  -- state machine for LM/SM expansion, only two states needed
  type lmsm_state_t is (S_IDLE, S_EXPAND);
  signal lmsm_state    : lmsm_state_t := S_IDLE;

  -- these hold the original LM/SM instruction fields while we expand it
  signal lmsm_is_load  : std_logic := '0';  -- 1 for LM, 0 for SM
  signal lmsm_mask     : std_logic_vector(MASK_W-1 downto 0) := (others=>'0');
  signal lmsm_base_reg : std_logic_vector(REG_W-1 downto 0)  := (others=>'0');
  signal lmsm_flag     : std_logic := '0';  -- 1 means LMF/SMF, flags word also in memory
  signal lmsm_offset   : unsigned(WORD_W-1 downto 0) := (others=>'0');
  signal lmsm_idx      : integer range 0 to 7 := 7;
  signal lmsm_pc       : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');

  -- scans mask from bit 7 down to 0, returns index of highest set bit at or below 'top'
  -- returns -1 if no bit is set, used to find which register to transfer next
  function find_highest_bit(
    mask : std_logic_vector(MASK_W-1 downto 0);
    top  : integer
  ) return integer is
  begin
    for i in 7 downto 0 loop
      if i <= top and mask(i) = '1' then
        return i;
      end if;
    end loop;
    return -1;
  end function;

  -- combinational decode signals, purely from ifid_instr
  signal dec_pc        : std_logic_vector(WORD_W-1 downto 0);
  signal dec_ra        : std_logic_vector(REG_W-1 downto 0);
  signal dec_rb        : std_logic_vector(REG_W-1 downto 0);
  signal dec_rd        : std_logic_vector(REG_W-1 downto 0);
  signal dec_imm6      : std_logic_vector(IMM6_W-1 downto 0);
  signal dec_imm9      : std_logic_vector(IMM9_W-1 downto 0);
  signal dec_use_imm   : std_logic;
  signal dec_is_load   : std_logic;
  signal dec_is_store  : std_logic;
  signal dec_is_branch : std_logic;
  signal dec_is_jal    : std_logic;
  signal dec_is_jlr    : std_logic;
  signal dec_is_jri    : std_logic;
  signal dec_is_lli    : std_logic;
  signal dec_is_lmsm   : std_logic;  -- 1 if instruction is LM/SM type
  signal dec_complement: std_logic;
  signal dec_reg_write : std_logic;
  signal dec_upd_flags : std_logic;
  signal dec_z_only    : std_logic;
  signal dec_alu_op    : std_logic_vector(2 downto 0);
  signal dec_cond      : std_logic_vector(1 downto 0);
  signal dec_br_type   : std_logic_vector(1 downto 0);
  signal dec_lm_is_load: std_logic;
  signal dec_lm_mask   : std_logic_vector(MASK_W-1 downto 0);
  signal dec_lm_flag   : std_logic;

  -- ID/RR pipeline register (registered versions of decode outputs)
  signal r_pc        : std_logic_vector(WORD_W-1 downto 0) := (others=>'0');
  signal r_ra        : std_logic_vector(REG_W-1 downto 0)  := (others=>'0');
  signal r_rb        : std_logic_vector(REG_W-1 downto 0)  := (others=>'0');
  signal r_rd        : std_logic_vector(REG_W-1 downto 0)  := (others=>'0');
  signal r_imm6      : std_logic_vector(IMM6_W-1 downto 0) := (others=>'0');
  signal r_imm9      : std_logic_vector(IMM9_W-1 downto 0) := (others=>'0');
  signal r_use_imm   : std_logic := '0';
  signal r_is_load   : std_logic := '0';
  signal r_is_store  : std_logic := '0';
  signal r_is_branch : std_logic := '0';
  signal r_is_jal    : std_logic := '0';
  signal r_is_jlr    : std_logic := '0';
  signal r_is_jri    : std_logic := '0';
  signal r_is_lli    : std_logic := '0';
  signal r_complement: std_logic := '0';
  signal r_reg_write : std_logic := '0';
  signal r_upd_flags : std_logic := '0';
  signal r_z_only    : std_logic := '0';
  signal r_alu_op    : std_logic_vector(2 downto 0) := ALU_NOP;
  signal r_cond      : std_logic_vector(1 downto 0) := CZ_00;
  signal r_br_type   : std_logic_vector(1 downto 0) := BR_NONE;
  signal r_valid     : std_logic := '0';

begin

  -- Combinational decoder, runs every time instruction changes
  -- just reads the bits out of ifid_instr and sets control signals
  process(ifid_instr, ifid_pc, ifid_valid)
    variable opcode : std_logic_vector(3 downto 0);
    variable ra_v   : std_logic_vector(REG_W-1 downto 0);
    variable rb_v   : std_logic_vector(REG_W-1 downto 0);
    variable rc_v   : std_logic_vector(REG_W-1 downto 0);
    variable cz_v   : std_logic_vector(1 downto 0);
    variable cpl_v  : std_logic;
  begin
    -- extract bit fields from instruction word
    opcode := ifid_instr(15 downto 12);
    ra_v   := ifid_instr(11 downto 9);
    rb_v   := ifid_instr( 8 downto 6);
    rc_v   := ifid_instr( 5 downto 3);
    cpl_v  := ifid_instr(2);
    cz_v   := ifid_instr(1 downto 0);

    -- set everything to NOP defaults first, then override per opcode
    dec_pc        <= ifid_pc;
    dec_ra        <= ra_v;
    dec_rb        <= rb_v;
    dec_rd        <= "000";
    dec_imm6      <= ifid_instr(5 downto 0);
    dec_imm9      <= ifid_instr(8 downto 0);
    dec_use_imm   <= '0';
    dec_is_load   <= '0';
    dec_is_store  <= '0';
    dec_is_branch <= '0';
    dec_is_jal    <= '0';
    dec_is_jlr    <= '0';
    dec_is_jri    <= '0';
    dec_is_lli    <= '0';
    dec_is_lmsm   <= '0';
    dec_complement<= '0';
    dec_reg_write <= '0';
    dec_upd_flags <= '0';
    dec_z_only    <= '0';
    dec_alu_op    <= ALU_NOP;
    dec_cond      <= CZ_00;
    dec_br_type   <= BR_NONE;
    dec_lm_is_load<= '0';
    dec_lm_mask   <= (others=>'0');
    dec_lm_flag   <= '0';

    if ifid_valid = '1' then
      case opcode is

        -- ADI: 0000 | RA[11:9] | RB[8:6] | imm6[5:0]
        -- RB = RA + sext(imm6), RB is destination here
        when OP_ADI =>
          dec_ra        <= ra_v;
          dec_rd        <= rb_v;
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_use_imm   <= '1';
          dec_alu_op    <= ALU_ADD;
          dec_reg_write <= '1';
          dec_upd_flags <= '1';
          dec_cond      <= CZ_00;

        -- ADD family: 0001 | RA | RB | RC | cpl | CZ
        -- cpl=1 means complement RB before ADD (gives SUB behaviour)
        -- CZ=11 means AWC (add with carry)
        when OP_ADD =>
          dec_ra        <= ra_v;
          dec_rb        <= rb_v;
          dec_rd        <= rc_v;
          dec_complement<= cpl_v;
          dec_cond      <= cz_v;
          dec_reg_write <= '1';
          dec_upd_flags <= '1';
          if cz_v = CZ_11 then
            dec_alu_op  <= ALU_ADDC;  -- AWC / ACW, add with carry
          else
            dec_alu_op  <= ALU_ADD;
          end if;

        -- NAND family: 0010 | RA | RB | RC | cpl | CZ
        -- only Z flag is updated, carry is not touched
        when OP_NDU =>
          dec_ra        <= ra_v;
          dec_rb        <= rb_v;
          dec_rd        <= rc_v;
          dec_complement<= cpl_v;
          dec_cond      <= cz_v;
          dec_alu_op    <= ALU_NAND;
          dec_reg_write <= '1';
          dec_upd_flags <= '1';
          dec_z_only    <= '1';

        -- LLI: 0011 | RA[11:9] | imm9[8:0]
        -- loads lower 9 bits into RA, upper bits zeroed
        when OP_LLI =>
          dec_rd        <= ra_v;
          dec_imm9      <= ifid_instr(8 downto 0);
          dec_is_lli    <= '1';
          dec_alu_op    <= ALU_PASS;
          dec_reg_write <= '1';
          dec_cond      <= CZ_00;

        -- LW: 0100 | RA(dest) | RB(base) | imm6
        -- address = RB + sext(imm6), result written to RA
        -- note: ra_v goes to rd, rb_v goes to ra (base for address calc)
        when OP_LW =>
          dec_ra        <= rb_v;  -- base register
          dec_rd        <= ra_v;  -- destination
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_use_imm   <= '1';
          dec_is_load   <= '1';
          dec_alu_op    <= ALU_ADD;
          dec_reg_write <= '1';
          dec_upd_flags <= '1';
          dec_z_only    <= '1';
          dec_cond      <= CZ_00;

        -- SW: 0101 | RA(src data) | RB(base) | imm6
        -- address = RB + sext(imm6), store RA to memory
        when OP_SW =>
          dec_ra        <= rb_v;  -- base for address
          dec_rb        <= ra_v;  -- data to store goes through RB port
          dec_rd        <= "000";
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_use_imm   <= '1';
          dec_is_store  <= '1';
          dec_alu_op    <= ALU_ADD;
          dec_reg_write <= '0';
          dec_cond      <= CZ_00;

        -- LM / LMF: 0110 | RA(base) | flag_bit | mask[7:0]
        -- we just capture the fields here, actual expansion happens in state machine
        when OP_LM =>
          dec_is_lmsm   <= '1';
          dec_lm_is_load<= '1';
          dec_lm_mask   <= ifid_instr(7 downto 0);
          dec_lm_flag   <= ifid_instr(8);  -- 1 = LMF, flags word also in memory
          dec_ra        <= ra_v;

        -- SM / SMF: 0111 | RA(base) | flag_bit | mask[7:0]
        when OP_SM =>
          dec_is_lmsm   <= '1';
          dec_lm_is_load<= '0';
          dec_lm_mask   <= ifid_instr(7 downto 0);
          dec_lm_flag   <= ifid_instr(8);
          dec_ra        <= ra_v;

        -- BEQ: 1000 | RA | RB | imm6
        -- branch if RA == RB, target = PC + sext(imm6)*2
        when OP_BEQ =>
          dec_ra        <= ra_v;
          dec_rb        <= rb_v;
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_is_branch <= '1';
          dec_alu_op    <= ALU_SUB;
          dec_br_type   <= BR_BEQ;
          dec_cond      <= CZ_00;

        -- BLT: 1001 | RA | RB | imm6
        -- branch if RA < RB (signed)
        when OP_BLT =>
          dec_ra        <= ra_v;
          dec_rb        <= rb_v;
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_is_branch <= '1';
          dec_alu_op    <= ALU_SUB;
          dec_br_type   <= BR_BLT;
          dec_cond      <= CZ_00;

        -- BLE: 1010 | RA | RB | imm6
        -- branch if RA <= RB (signed)
        when OP_BLE =>
          dec_ra        <= ra_v;
          dec_rb        <= rb_v;
          dec_imm6      <= ifid_instr(5 downto 0);
          dec_is_branch <= '1';
          dec_alu_op    <= ALU_SUB;
          dec_br_type   <= BR_BLE;
          dec_cond      <= CZ_00;

        -- JAL: 1100 | RA(link) | imm9
        -- jump to PC + sext(imm9)*2, save PC+2 into RA
        when OP_JAL =>
          dec_rd        <= ra_v;
          dec_imm9      <= ifid_instr(8 downto 0);
          dec_is_jal    <= '1';
          dec_reg_write <= '1';
          dec_cond      <= CZ_00;

        -- JLR: 1101 | RA(link) | RB(target) | 000000
        -- jump to address in RB, save PC+2 into RA
        when OP_JLR =>
          dec_ra        <= rb_v;  -- target address is in RB
          dec_rd        <= ra_v;  -- link register is RA
          dec_is_jlr    <= '1';
          dec_reg_write <= '1';
          dec_cond      <= CZ_00;

        -- JRI: 1111 | RA | imm9
        -- jump to RA + sext(imm9)*2, no link register
        when OP_JRI =>
          dec_ra        <= ra_v;
          dec_imm9      <= ifid_instr(8 downto 0);
          dec_is_jri    <= '1';
          dec_cond      <= CZ_00;

        when others =>
          null;  -- unknown opcode, all defaults apply so it becomes NOP
      end case;
    end if;
  end process;

  -- Registered pipeline stage + LM/SM expansion state machine
  --
  -- LM/SM are multi-cycle instructions, each set bit in the mask
  -- becomes one LW/SW micro-op. We stall IF while expanding and
  -- emit one micro-op per cycle to the downstream pipeline.
  -- Offset starts at 0 (or 2 if LMF/SMF) and increments by 2.
  process(clk, rst)
    variable next_bit  : integer;
    variable new_mask  : std_logic_vector(MASK_W-1 downto 0);
    variable off_slv   : std_logic_vector(IMM6_W-1 downto 0);
  begin
    if rst = '1' then
      lmsm_state    <= S_IDLE;
      lmsm_is_load  <= '0';
      lmsm_mask     <= (others=>'0');
      lmsm_base_reg <= (others=>'0');
      lmsm_flag     <= '0';
      lmsm_offset   <= (others=>'0');
      lmsm_idx      <= 7;
      lmsm_pc       <= (others=>'0');
      stall_up      <= '0';
      -- clear the ID/RR pipeline register
      r_pc        <= (others=>'0');
      r_ra        <= (others=>'0');
      r_rb        <= (others=>'0');
      r_rd        <= (others=>'0');
      r_imm6      <= (others=>'0');
      r_imm9      <= (others=>'0');
      r_use_imm   <= '0';
      r_is_load   <= '0';
      r_is_store  <= '0';
      r_is_branch <= '0';
      r_is_jal    <= '0';
      r_is_jlr    <= '0';
      r_is_jri    <= '0';
      r_is_lli    <= '0';
      r_complement<= '0';
      r_reg_write <= '0';
      r_upd_flags <= '0';
      r_z_only    <= '0';
      r_alu_op    <= ALU_NOP;
      r_cond      <= CZ_00;
      r_br_type   <= BR_NONE;
      r_valid     <= '0';

    elsif rising_edge(clk) then

      if flush = '1' then
        -- branch taken or redirect, kill ID stage and stop any expansion in progress
        lmsm_state <= S_IDLE;
        stall_up   <= '0';
        r_valid    <= '0';
        r_is_load  <= '0';
        r_is_store <= '0';
        r_reg_write<= '0';

      elsif stall_dn = '0' then
        -- only advance if downstream is not stalling us

        case lmsm_state is

          when S_IDLE =>

          -- normal decode or start of LM/SM expansion

            if dec_is_lmsm = '1' and ifid_valid = '1' then
              -- LM/SM detected, save fields and start expansion
              lmsm_is_load  <= dec_lm_is_load;
              lmsm_base_reg <= dec_ra;
              lmsm_flag     <= dec_lm_flag;
              lmsm_pc       <= dec_pc;
              lmsm_offset   <= (others=>'0');
              lmsm_idx      <= 7;
              stall_up      <= '1';  -- freeze IF, we need multiple cycles
              lmsm_mask     <= dec_lm_mask;

              -- find highest set bit in mask to emit first micro-op
              new_mask := dec_lm_mask;
              next_bit := -1;
              for i in 7 downto 0 loop
                if new_mask(i) = '1' and next_bit = -1 then
                  next_bit := i;
                end if;
              end loop;

              if next_bit >= 0 then
                -- emit first micro-op for the highest set bit
                r_pc        <= dec_pc;
                r_ra        <= dec_ra;
                r_rd        <= std_logic_vector(to_unsigned(next_bit, REG_W));
                r_rb        <= std_logic_vector(to_unsigned(next_bit, REG_W));
                -- LMF/SMF: first real data is at offset 2 (offset 0 = flags word)
                if dec_lm_flag = '1' then
                  r_imm6      <= std_logic_vector(to_unsigned(2, IMM6_W));
                  lmsm_offset <= to_unsigned(4, WORD_W);
                else
                  r_imm6      <= (others=>'0');
                  lmsm_offset <= to_unsigned(2, WORD_W);
                end if;
                r_use_imm   <= '1';
                r_is_load   <= dec_lm_is_load;
                r_is_store  <= not dec_lm_is_load;
                r_alu_op    <= ALU_ADD;
                r_reg_write <= dec_lm_is_load;
                r_upd_flags <= '0';
                r_z_only    <= '0';
                r_cond      <= CZ_00;
                r_is_branch <= '0';
                r_is_jal    <= '0';
                r_is_jlr    <= '0';
                r_is_jri    <= '0';
                r_is_lli    <= '0';
                r_complement<= '0';
                r_br_type   <= BR_NONE;
                r_valid     <= '1';

                -- clear this bit from mask and check if more remain
                new_mask(next_bit) := '0';
                lmsm_mask <= new_mask;

                next_bit := -1;
                for i in 7 downto 0 loop
                  if new_mask(i) = '1' and next_bit = -1 then
                    next_bit := i;
                  end if;
                end loop;

                if next_bit >= 0 then
                  lmsm_state <= S_EXPAND;  -- more bits remaining
                else
                  lmsm_state <= S_IDLE;    -- only one register in mask
                  stall_up   <= '0';
                end if;
              else
                -- empty mask, nothing to do, emit NOP bubble
                r_valid     <= '0';
                r_reg_write <= '0';
                r_is_load   <= '0';
                r_is_store  <= '0';
                lmsm_state  <= S_IDLE;
                stall_up    <= '0';
              end if;

            else
              -- normal instruction, just latch decoder outputs into pipeline register
              stall_up      <= '0';
              r_pc          <= dec_pc;
              r_ra          <= dec_ra;
              r_rb          <= dec_rb;
              r_rd          <= dec_rd;
              r_imm6        <= dec_imm6;
              r_imm9        <= dec_imm9;
              r_use_imm     <= dec_use_imm;
              r_is_load     <= dec_is_load;
              r_is_store    <= dec_is_store;
              r_is_branch   <= dec_is_branch;
              r_is_jal      <= dec_is_jal;
              r_is_jlr      <= dec_is_jlr;
              r_is_jri      <= dec_is_jri;
              r_is_lli      <= dec_is_lli;
              r_complement  <= dec_complement;
              r_reg_write   <= dec_reg_write;
              r_upd_flags   <= dec_upd_flags;
              r_z_only      <= dec_z_only;
              r_alu_op      <= dec_alu_op;
              r_cond        <= dec_cond;
              r_br_type     <= dec_br_type;
              r_valid       <= ifid_valid;
            end if;

          when S_EXPAND =>
          -- continuing LM/SM expansion, emit one micro-op per cycle
            new_mask := lmsm_mask;
            next_bit := -1;
            for i in 7 downto 0 loop
              if new_mask(i) = '1' and next_bit = -1 then
                next_bit := i;
              end if;
            end loop;

            if next_bit >= 0 then
              -- emit micro-op for this register
              off_slv := std_logic_vector(lmsm_offset(IMM6_W-1 downto 0));

              r_pc        <= lmsm_pc;
              r_ra        <= lmsm_base_reg;
              r_rd        <= std_logic_vector(to_unsigned(next_bit, REG_W));
              r_rb        <= std_logic_vector(to_unsigned(next_bit, REG_W));
              r_imm6      <= off_slv;
              r_use_imm   <= '1';
              r_is_load   <= lmsm_is_load;
              r_is_store  <= not lmsm_is_load;
              r_alu_op    <= ALU_ADD;
              r_reg_write <= lmsm_is_load;
              r_upd_flags <= '0';
              r_z_only    <= '0';
              r_cond      <= CZ_00;
              r_is_branch <= '0';
              r_is_jal    <= '0';
              r_is_jlr    <= '0';
              r_is_jri    <= '0';
              r_is_lli    <= '0';
              r_complement<= '0';
              r_br_type   <= BR_NONE;
              r_valid     <= '1';

              lmsm_offset <= lmsm_offset + 2;  -- each register is 2 bytes

              -- clear this bit and check if any more remain
              new_mask(next_bit) := '0';
              lmsm_mask <= new_mask;

              next_bit := -1;
              for i in 7 downto 0 loop
                if new_mask(i) = '1' and next_bit = -1 then
                  next_bit := i;
                end if;
              end loop;

              if next_bit < 0 then
                -- last micro-op just emitted, go back to idle
                lmsm_state <= S_IDLE;
                stall_up   <= '0';
              end if;

            else
              -- mask already empty, should not normally reach here
              lmsm_state  <= S_IDLE;
              stall_up    <= '0';
              r_valid     <= '0';
              r_reg_write <= '0';
              r_is_load   <= '0';
              r_is_store  <= '0';
            end if;

          when others =>
            lmsm_state <= S_IDLE;
            stall_up   <= '0';

        end case;
      end if;
    end if;
  end process;

  -- wire up registered signals to output ports
  idrr_pc        <= r_pc;
  idrr_ra        <= r_ra;
  idrr_rb        <= r_rb;
  idrr_rd        <= r_rd;
  idrr_imm6      <= r_imm6;
  idrr_imm9      <= r_imm9;
  idrr_use_imm   <= r_use_imm;
  idrr_is_load   <= r_is_load;
  idrr_is_store  <= r_is_store;
  idrr_is_branch <= r_is_branch;
  idrr_is_jal    <= r_is_jal;
  idrr_is_jlr    <= r_is_jlr;
  idrr_is_jri    <= r_is_jri;
  idrr_is_lli    <= r_is_lli;
  idrr_complement<= r_complement;
  idrr_reg_write <= r_reg_write;
  idrr_upd_flags <= r_upd_flags;
  idrr_z_only    <= r_z_only;
  idrr_alu_op    <= r_alu_op;
  idrr_cond      <= r_cond;
  idrr_br_type   <= r_br_type;
  idrr_valid     <= r_valid;

end architecture rtl;