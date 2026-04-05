-- reg_file.vhd

-- bringing in the standard IEEE libraries, always needed
library IEEE;
use IEEE.STD_LOGIC_1164.all;   -- for std_logic and std_logic_vector
use IEEE.NUMERIC_STD.all;      -- for unsigned(), to_integer() etc
use work.constants_pkg.all;    -- our own package, has REG_W and WORD_W defined

-- entity is basically the "black box" - just ports, no internal logic here
entity reg_file is
  port (
    clk        : in  std_logic;   -- system clock
    rst        : in  std_logic;   -- active high reset (async)

    -- Read Asynchronous port A
    -- give address, get data immediately (no clock needed)
    rda_addr   : in  std_logic_vector(REG_W-1 downto 0);
    rda_data   : out std_logic_vector(WORD_W-1 downto 0);

    -- Read Asynchronous port B
    rdb_addr   : in  std_logic_vector(REG_W-1 downto 0);
    rdb_data   : out std_logic_vector(WORD_W-1 downto 0);

    -- Read Asynchronous port C
    -- this one is used for store data / LM-SM operations mostly
    rdc_addr   : in  std_logic_vector(REG_W-1 downto 0);
    rdc_data   : out std_logic_vector(WORD_W-1 downto 0);

    -- Synchronous Write port (WB)
    -- write only happens on rising edge, this is the WB stage write
    wr_en      : in  std_logic;   -- write enable, must be 1 to write
    wr_addr    : in  std_logic_vector(REG_W-1 downto 0);
    wr_data    : in  std_logic_vector(WORD_W-1 downto 0);

    -- PC port
    -- R0 is our PC so giving it separate dedicated ports
    pc_out     : out std_logic_vector(WORD_W-1 downto 0);  -- fetch stage reads this
    pc_in      : in  std_logic_vector(WORD_W-1 downto 0);  -- branch/next PC comes here
    pc_wr      : in  std_logic    -- set to 1 to update the PC
  );
end entity reg_file;

architecture rtl of reg_file is

  -- Internal storage declaration (Register file - 8 registers)
  -- making a custom array type first, then declaring the actual signal
  -- rf(0) = R0 = PC, rf(1) to rf(7) = general purpose
  type regfile_t is array(0 to 7) of std_logic_vector(WORD_W-1 downto 0);
  signal rf : regfile_t := (others => (others => '0'));  -- all regs start at 0

begin

  -- Synchronous write process (rising edge, WB stage)
  -- rst is in sensitivity list because it is asynchronous reset
  process(clk, rst)
  begin
    if rst = '1' then
      -- clear all 8 registers immediately, no need to wait for clock
      rf <= (others => (others => '0'));

    elsif rising_edge(clk) then

      -- normal WB write, only if write enable is high
      if wr_en = '1' then
        -- to_integer(unsigned(...)) converts std_logic_vector to array index
        rf(to_integer(unsigned(wr_addr))) <= wr_data;
      end if;

      -- PC update is separate from normal write
      -- NOTE: if wr_en=1 and wr_addr=0 and pc_wr=1 at same time,
      -- pc_in wins because it is the last assignment in this process
      if pc_wr = '1' then
        rf(0) <= pc_in;
      end if;

    end if;
  end process;

  -- Asynchronous reads process
  -- these are concurrent signal assignments, not inside any process
  -- they update instantly whenever rf or the address inputs change
  -- no clock edge needed, this is purely combinational
  rda_data <= rf(to_integer(unsigned(rda_addr)));
  rdb_data <= rf(to_integer(unsigned(rdb_addr)));
  rdc_data <= rf(to_integer(unsigned(rdc_addr)));
  pc_out   <= rf(0);   -- PC is always rf(0), direct tap, no address needed

end architecture rtl;