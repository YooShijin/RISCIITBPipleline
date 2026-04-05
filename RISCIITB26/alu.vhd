-- ops : ADD, ADD+Carry, NAND, PASS-B (LLI), SUB (branch)
-- takes two 16-bit numbers, ops selector,optional carry bit,
-- produces result,carry flag,zero flag.

library IEEE;
use IEEE.STD_LOGIC_1164.all;
use IEEE.NUMERIC_STD.all;
use work.constants_pkg.all;

entity alu is
  port (
    alu_op    : in  std_logic_vector(2 downto 0);  -- 3 bit op selector
    a         : in  std_logic_vector(WORD_W-1 downto 0); --input operand
    b         : in  std_logic_vector(WORD_W-1 downto 0); --input operand 
    carry_in  : in  std_logic;   --carry flag from the flag register
    result    : out std_logic_vector(WORD_W-1 downto 0);  --16 bit output
    carry_out : out std_logic;  --bit 16th of the computation - overflow or carry
    zero_out  : out std_logic  --if result is zero then set to 1
  );
end entity alu;

architecture rtl of alu is
  signal res17 : unsigned(WORD_W downto 0);   --16th bit is carry out 
  --one extra bit to capture carry or overflow

begin

  --main process : compute on any time input chnages 
  process(alu_op, a, b, carry_in)
  -- Zero-extended versions of a and b, widened to 17 bits so arithmetic
    variable va : unsigned(WORD_W downto 0);
    variable vb : unsigned(WORD_W downto 0);
    variable r  : unsigned(WORD_W downto 0);
  begin
    --16->17 (zero-extend, not sign-extend).
    va := resize(unsigned(a), WORD_W+1);
    vb := resize(unsigned(b), WORD_W+1);

    case alu_op is
      when ALU_ADD  => r := va + vb;
      when ALU_ADDC => r := va + vb + ("0000000000000000" & carry_in);  
      when ALU_NAND => r := resize(unsigned(not (a and b)), WORD_W+1);  --bitwise NOT - carry is always 0 for logic ops
      when ALU_PASS => r := vb;                  -- pass B through (LLI)
      when ALU_SUB  => r := va + (not vb) + 1;  -- A - B
      when others   => r := (others => '0');   --undefined opcode produces zero instead of undefined.
    end case;

    res17 <= r;
  end process;

  result    <= std_logic_vector(res17(WORD_W-1 downto 0)); --remove extra bit 
  carry_out <= res17(WORD_W); --last bit 1 means overflow
  zero_out  <= '1' when res17(WORD_W-1 downto 0) = 0 else '0';

end architecture rtl;
