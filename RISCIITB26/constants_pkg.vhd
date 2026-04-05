library IEEE;
use IEEE.STD_LOGIC_1164.all;

package constants_pkg is
  --sub-feilds of ISA
  constant WORD_W  : integer := 16;
  constant REG_W   : integer :=  3;   -- 8 registers R0-R7
  constant IMM6_W  : integer :=  6;
  constant IMM9_W  : integer :=  9;
  constant MASK_W  : integer :=  8;   -- LM/SM register mask

  
  -- 4-bit opcodes (15:12 of inst)
  constant OP_ADI  : std_logic_vector(3 downto 0) := "0000"; -- ADI
  constant OP_ADD  : std_logic_vector(3 downto 0) := "0001"; -- ADD family
  constant OP_NDU  : std_logic_vector(3 downto 0) := "0010"; -- NAND family
  constant OP_LLI  : std_logic_vector(3 downto 0) := "0011"; -- LLI
  constant OP_LW   : std_logic_vector(3 downto 0) := "0100"; -- LW
  constant OP_SW   : std_logic_vector(3 downto 0) := "0101"; -- SW
  constant OP_LM   : std_logic_vector(3 downto 0) := "0110"; -- LM / LMF
  constant OP_SM   : std_logic_vector(3 downto 0) := "0111"; -- SM / SMF
  constant OP_BEQ  : std_logic_vector(3 downto 0) := "1000"; -- BEQ
  constant OP_BLT  : std_logic_vector(3 downto 0) := "1001"; -- BLT
  constant OP_BLE  : std_logic_vector(3 downto 0) := "1010"; -- BLE
  constant OP_JAL  : std_logic_vector(3 downto 0) := "1100"; -- JAL
  constant OP_JLR  : std_logic_vector(3 downto 0) := "1101"; -- JLR
  constant OP_JRI  : std_logic_vector(3 downto 0) := "1111"; -- JRI

  
  -- cz condition field (1:0 for R-type)
  constant CZ_00 : std_logic_vector(1 downto 0) := "00"; -- unconditional / AWC
  constant CZ_Z  : std_logic_vector(1 downto 0) := "01"; -- exec if Z=1
  constant CZ_C  : std_logic_vector(1 downto 0) := "10"; -- exec if C=1
  constant CZ_11 : std_logic_vector(1 downto 0) := "11"; -- add-with-carry / BLE

  -- ALU operation codes (internal 3-bit)
  constant ALU_ADD  : std_logic_vector(2 downto 0) := "000"; -- a+b
  constant ALU_ADDC : std_logic_vector(2 downto 0) := "001"; -- a+b+cin
  constant ALU_NAND : std_logic_vector(2 downto 0) := "010"; -- a nand b
  constant ALU_PASS : std_logic_vector(2 downto 0) := "011"; -- pass b (LLI)
  constant ALU_SUB  : std_logic_vector(2 downto 0) := "100"; -- a-b(branch)
  constant ALU_NOP  : std_logic_vector(2 downto 0) := "111";


  -- branch-type encoding (internal 2-bit, carried through pipeline)
  constant BR_NONE : std_logic_vector(1 downto 0) := "00";
  constant BR_BEQ  : std_logic_vector(1 downto 0) := "01";
  constant BR_BLT  : std_logic_vector(1 downto 0) := "10";
  constant BR_BLE  : std_logic_vector(1 downto 0) := "11";

end package constants_pkg;
