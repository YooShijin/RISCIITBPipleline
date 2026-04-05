library IEEE;
use IEEE.STD_LOGIC_1164.all;
use work.constants_pkg.all;

entity hazard_unit is
  port (
      --regs the RR-stage inst wants to read
    rr_ra       : in  std_logic_vector(REG_W-1 downto 0);
    rr_rb       : in  std_logic_vector(REG_W-1 downto 0);
    rr_valid    : in  std_logic;  --0 if rr holds a bubble, skip hazard check

    -- ex 
    ex_is_load  : in  std_logic;  --1 if ex holds a LW instruction
    ex_rd       : in  std_logic_vector(REG_W-1 downto 0); -- register LW will write
    ex_valid    : in  std_logic;  --0 if ex holds a bubble, skip hazard check

    -- stall request bubbling up from later pipeline stages
    id_stall_up : in  std_logic;

     -- pipeline control out
    stall_if    : out std_logic;  -- freeze the PC and IF/ID register
    stall_id    : out std_logic;  -- freeze the ID/RR register
    stall_rr    : out std_logic;  -- freeze the RR/EX register (never needed here)
    flush_rr    : out std_logic;  -- clear RR/EX to inject a bubble
    flush_ex    : out std_logic   -- clear EX/MEM (never needed here)
  );
end entity hazard_unit;

architecture rtl of hazard_unit is
  signal load_use : std_logic;  --1 when a load-use hazard is detected
begin

  load_use <= '1' when (
                ex_valid    = '1' and
                ex_is_load  = '1' and
                rr_valid    = '1' and
                (ex_rd = rr_ra or ex_rd = rr_rb)
              ) else '0';

  stall_if <= load_use or id_stall_up;
  stall_id <= load_use or id_stall_up;

  -- rr never frozen by this unit:either gets flushed advances — holding would 2Xstall the pipeline.
  stall_rr <= '0';

  -- Replace inst in RR/EX with a bubble for 1 ycle,giving LW extra cycle to reach MEM and produce result.
  flush_rr <= load_use;

  -- ex must not be flushed ,LW in flight must complete normally.
  flush_ex <= '0';

end architecture rtl;