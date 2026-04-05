
-- stage_ma.vhd  -  Stage 5: Memory Access

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;  -- WORD_W, REG_W constants

entity stage_ma is
  port (
    clk             : in  std_logic;
    rst             : in  std_logic;

    -- inputs from EX/MA pipeline register
    exma_pc         : in  std_logic_vector(WORD_W-1 downto 0);
    exma_alu_result : in  std_logic_vector(WORD_W-1 downto 0);  -- also used as dmem address
    exma_store_data : in  std_logic_vector(WORD_W-1 downto 0);  -- data to write for SW
    exma_rd         : in  std_logic_vector(REG_W-1 downto 0);
    exma_is_load    : in  std_logic;
    exma_is_store   : in  std_logic;
    exma_reg_write  : in  std_logic;
    exma_upd_flags  : in  std_logic;
    exma_z_only     : in  std_logic;
    exma_new_flags  : in  std_logic_vector(1 downto 0);
    exma_valid      : in  std_logic;

    -- data memory ports
    dmem_wr_en      : out std_logic;
    dmem_addr       : out std_logic_vector(WORD_W-1 downto 0);
    dmem_wr_data    : out std_logic_vector(WORD_W-1 downto 0);
    dmem_rd_data    : in  std_logic_vector(WORD_W-1 downto 0);  -- data coming back from memory for LW

    -- MA/WB pipeline register outputs
    mawb_pc         : out std_logic_vector(WORD_W-1 downto 0);
    mawb_result     : out std_logic_vector(WORD_W-1 downto 0);  -- either dmem data or ALU result
    mawb_rd         : out std_logic_vector(REG_W-1 downto 0);
    mawb_reg_write  : out std_logic;
    mawb_upd_flags  : out std_logic;
    mawb_z_only     : out std_logic;
    mawb_new_flags  : out std_logic_vector(1 downto 0);
    mawb_valid      : out std_logic
  );
end entity stage_ma;

architecture rtl of stage_ma is
begin

  -- memory address and write data are combinational, no clock needed
  -- dmem_wr_en is gated with valid so we dont accidentally write garbage
  dmem_addr    <= exma_alu_result;
  dmem_wr_data <= exma_store_data;
  dmem_wr_en   <= exma_is_store and exma_valid;

  process(clk, rst)
  begin
    if rst = '1' then
      -- clear all MA/WB register outputs on reset
      mawb_pc        <= (others=>'0');
      mawb_result    <= (others=>'0');
      mawb_rd        <= (others=>'0');
      mawb_reg_write <= '0';
      mawb_upd_flags <= '0';
      mawb_z_only    <= '0';
      mawb_new_flags <= "00";
      mawb_valid     <= '0';

    elsif rising_edge(clk) then
      -- latch everything into MA/WB pipeline register
      mawb_pc        <= exma_pc;
      mawb_rd        <= exma_rd;
      mawb_reg_write <= exma_reg_write and exma_valid;  -- suppress write if invalid
      mawb_upd_flags <= exma_upd_flags and exma_valid;  -- suppress flag update if invalid
      mawb_z_only    <= exma_z_only;
      mawb_new_flags <= exma_new_flags;
      mawb_valid     <= exma_valid;

      -- for LW, pass memory read data to WB
      -- for everything else, pass ALU result directly
      if exma_is_load = '1' then
        mawb_result <= dmem_rd_data;
      else
        mawb_result <= exma_alu_result;
      end if;

    end if;
  end process;

end architecture rtl;