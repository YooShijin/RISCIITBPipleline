library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

-- 16-bit word data RAM
-- Sync write ,Asyc read

entity data_mem is
  generic (
    DEPTH : integer := 2048 --default 4kb data mem
  );
  port (
    clk     : in  std_logic;  -- sysclk (writes only)
    wr_en   : in  std_logic;  --1 means write only 0 mean read
    addr    : in  std_logic_vector(WORD_W-1 downto 0); 
    wr_data : in  std_logic_vector(WORD_W-1 downto 0);
    rd_data : out std_logic_vector(WORD_W-1 downto 0)
  );
end entity data_mem;

architecture rtl of data_mem is

  --init to all zero
  type mem_t is array(0 to DEPTH-1) of std_logic_vector(WORD_W-1 downto 0);
  signal mem : mem_t := (others => (others => '0'));

  signal waddr : integer range 0 to DEPTH-1;

begin

  --translation
  waddr <= to_integer(unsigned(addr(WORD_W-1 downto 1)));
  --sync write port
  process(clk)
  begin
    if rising_edge(clk) then
      if wr_en = '1' then
        mem(waddr) <= wr_data; --write
      end if;
    end if;
  end process;

  --read
  rd_data <= mem(waddr);

end architecture rtl;
