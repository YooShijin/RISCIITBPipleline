
-- stage_if.vhd  -  Stage 1: Instruction Fetch

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;  -- WORD_W constant

entity stage_if is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;

    -- hazard unit drives these to stall or flush the pipeline
    stall          : in  std_logic;
    flush          : in  std_logic;

    -- branch_taken and target come from EX stage
    branch_taken   : in  std_logic;
    branch_target  : in  std_logic_vector(WORD_W-1 downto 0);

    -- PC is sent to instruction memory to fetch next instruction
    imem_addr      : out std_logic_vector(WORD_W-1 downto 0);

    -- instruction memory sends back the fetched instruction
    imem_data      : in  std_logic_vector(WORD_W-1 downto 0);

    -- IF/ID pipeline register outputs
    ifid_pc        : out std_logic_vector(WORD_W-1 downto 0);
    ifid_instr     : out std_logic_vector(WORD_W-1 downto 0);
    ifid_valid     : out std_logic
  );
end entity stage_if;

architecture rtl of stage_if is

  -- PC register, starts at 0 on power up
  signal pc_reg : std_logic_vector(WORD_W-1 downto 0) := (others => '0');

begin

  -- imem_addr is directly connected to pc_reg, purely combinational
  imem_addr <= pc_reg;

  process(clk, rst)
  begin
    if rst = '1' then
      -- clear everything on reset
      pc_reg     <= (others => '0');
      ifid_pc    <= (others => '0');
      ifid_instr <= (others => '0');
      ifid_valid <= '0';

    elsif rising_edge(clk) then

      if flush = '1' then
        -- branch was taken, kill the instruction currently in fetch (insert bubble)
        ifid_instr <= (others => '0');
        ifid_valid <= '0';
        ifid_pc    <= pc_reg;
        -- redirect PC to branch target
        if branch_taken = '1' then
          pc_reg <= branch_target;
        end if;

      elsif stall = '0' then
        -- normal operation, latch current PC and instruction into IF/ID
        -- then advance PC by 2 (16-bit instructions, byte addressed)
        ifid_pc    <= pc_reg;
        ifid_instr <= imem_data;
        ifid_valid <= '1';
        pc_reg     <= std_logic_vector(unsigned(pc_reg) + 2);

      end if;
      -- if stall=1 and flush=0, do nothing, hold all registers as they are

    end if;
  end process;

end architecture rtl;