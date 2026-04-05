
-- stage_wb.vhd  -  Stage 6: Write Back

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use work.constants_pkg.all;  -- WORD_W, REG_W constants

entity stage_wb is
  port (
    clk            : in  std_logic;
    rst            : in  std_logic;

    -- inputs from MA/WB pipeline register
    mawb_result    : in  std_logic_vector(WORD_W-1 downto 0);  -- data to write back
    mawb_rd        : in  std_logic_vector(REG_W-1 downto 0);   -- destination register
    mawb_reg_write : in  std_logic;
    mawb_upd_flags : in  std_logic;
    mawb_z_only    : in  std_logic;  -- if 1, only update Z flag, leave carry alone
    mawb_new_flags : in  std_logic_vector(1 downto 0);
    mawb_valid     : in  std_logic;

    -- register file write port
    rf_wr_en       : out std_logic;
    rf_wr_addr     : out std_logic_vector(REG_W-1 downto 0);
    rf_wr_data     : out std_logic_vector(WORD_W-1 downto 0);

    -- flag update signals going to flag register
    flags_wr       : out std_logic;
    flags_z_only   : out std_logic;
    new_flags      : out std_logic_vector(1 downto 0)
  );
end entity stage_wb;

architecture rtl of stage_wb is
begin

  process(clk, rst)
  begin
    if rst = '1' then
      -- clear all outputs on reset, no write should happen
      rf_wr_en     <= '0';
      rf_wr_addr   <= (others=>'0');
      rf_wr_data   <= (others=>'0');
      flags_wr     <= '0';
      flags_z_only <= '0';
      new_flags    <= "00";

    elsif rising_edge(clk) then
      -- default to no write, only override below if conditions are met
      rf_wr_en     <= '0';
      flags_wr     <= '0';
      flags_z_only <= '0';

      if mawb_valid = '1' then

        -- write result to register file only if reg_write is set
        if mawb_reg_write = '1' then
          rf_wr_en   <= '1';
          rf_wr_addr <= mawb_rd;
          rf_wr_data <= mawb_result;
        end if;

        -- update flags only if instruction asked for it
        -- z_only means preserve carry, just update zero flag
        if mawb_upd_flags = '1' then
          flags_wr     <= '1';
          flags_z_only <= mawb_z_only;
          new_flags    <= mawb_new_flags;
        end if;

      end if;
    end if;
  end process;

end architecture rtl;