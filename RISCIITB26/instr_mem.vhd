library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity instr_mem is
  generic (
    DEPTH : integer := 1024  --2 KB of program space
  );
  port (
    addr  : in  std_logic_vector(WORD_W-1 downto 0); -- byte address from PC
    instr : out std_logic_vector(WORD_W-1 downto 0)  -- instruction word out
  );
end entity instr_mem;

architecture rtl of instr_mem is

  type mem_t is array(0 to DEPTH-1) of std_logic_vector(WORD_W-1 downto 0);

  -- Hard-coded test program — exercises the main pipeline paths:
  --basic ALU ops and forwarding  (words 0-2)
  --store then load               (words 3-4)
  --load-use hazard               (word 5 reads R4 one cycle after LW)
  --branch not taken              (word 6)
  --JAL / jump-and-link           (word 8, skips word 9)
  --rrival target of JAL         (word 10)
  --everything else is NOP        (ADI R0,R0,0 = 0x0000)
  signal mem : mem_t := (

    -- word 0 : ADI R1, R0, 5   → R1 = 5
    -- encoding: 0000_000_001_000101  (opc=0000, ra=R0, rd=R1, imm6=5)
    0  => x"0045",

    -- word 1 : ADI R2, R0, 3   → R2 = 3
    1  => x"0083",

    -- word 2 : ADD R3, R1, R2  → R3 = 8  (tests EX→EX forwarding from words 0&1)
    -- encoding: 0001_001_010_011_0_00
    2  => x"1298",

    -- word 3 : SW R3, R0+0     → mem[0] = 8
    -- encoding: 0101_011_000_000000
    3  => x"5600",

    -- word 4 : LW R4, R0+0     → R4 = 8  (loads what word 3 just stored)
    -- encoding: 0100_100_000_000000
    4  => x"4800",

    -- word 5 : ADD R5, R4, R1  → R5 = 13
    -- R4 isn't ready yet when this reaches RR — hazard unit inserts a stall here
    -- encoding: 0001_100_001_101_0_00
    5  => x"1868",

    -- word 6 : BEQ R1, R2, +1  → not taken (R1=5 ≠ R2=3), just falls through
    -- encoding: 1000_001_010_000001
    6  => x"8281",

    -- word 7 : ADI R6, R0, 7   → R6 = 7  (executes normally, branch not taken)
    -- encoding: 0000_000_110_000111
    7  => x"0187",

    -- word 8 : JAL R7, +2      → R7 = PC+1 = 9 (return address), jump to word 10
    -- encoding: 1100_111_000000010
    8  => x"CE02",

    -- word 9 : (skipped by JAL above — never executes)
    9  => x"0000",

    -- word 10: ADI R2, R0, 15  → R2 = 15  (first instruction after the JAL lands here)
    -- encoding: 0000_000_010_001111
    10 => x"008F",

    -- everything else: NOP = ADI R0, R0, 0 (writes R0 which is hardwired to zero)
    others => x"0000"
  );

begin
  -- Drop bit 0 to convert byte address → word index 
  instr <= mem(to_integer(unsigned(addr(WORD_W-1 downto 1))));

end architecture rtl;