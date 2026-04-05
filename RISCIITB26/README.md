# IITB-RISC-26 — 6-Stage Pipelined Processor (VHDL)

A 16-bit pipelined CPU built in VHDL. 6 stages, 8 registers, no fancy abstractions — every wire is named and visible.

---

## Files

| File | What it does |
|------|-------------|
| `constants_pkg.vhd` | All shared magic numbers — opcodes, ALU codes, condition bits |
| `reg_file.vhd` | 8 registers, 3 read ports, 1 write port |
| `alu.vhd` | Does ADD, ADD+carry, NAND, pass-through, subtract |
| `instr_mem.vhd` | Instruction ROM with a small test program baked in |
| `data_mem.vhd` | Data RAM — write on clock edge, read instantly |
| `stage_if.vhd` | **Stage 1** — fetch the next instruction |
| `stage_id.vhd` | **Stage 2** — decode it, handle LM/SM expansion |
| `stage_rr.vhd` | **Stage 3** — read the registers |
| `stage_ex.vhd` | **Stage 4** — run the ALU, resolve branches, handle forwarding |
| `stage_ma.vhd` | **Stage 5** — hit memory if needed |
| `stage_wb.vhd` | **Stage 6** — write the result back to a register |
| `hazard_unit.vhd` | Detects load-use hazards and stalls the pipeline |
| `iitb_risc26_top.vhd` | Wires everything together |
| `tb_iitb_risc26.vhd` | Testbench |

---

## Three things worth understanding

### 1. No records — everything is a plain signal

Every value that passes between stages is an explicitly named signal. Verbose, but you can always see exactly what's going on. No hunting through record definitions.

```vhdl
signal ifid_pc    : std_logic_vector(15 downto 0);
signal ifid_instr : std_logic_vector(15 downto 0);
signal ifid_valid : std_logic;
```

### 2. LM/SM expand in the decode stage

LM and SM load/store multiple registers at once. Rather than complicating the memory stage, the decode stage has a small state machine that breaks each LM/SM into individual LW/SW operations, one per cycle, while freezing the fetch stage.

```
IDLE ──(sees LM/SM)──► EXPAND ──(one reg per cycle)──► IDLE
                          │ stalls IF while running │
```

Each emitted micro-op is just a plain LW or SW with the next register and an auto-incrementing address offset.

### 3. Conditional (predicated) R-type instructions

ADD and NAND instructions carry a 2-bit condition code. The instruction only writes its result if the condition matches the current flags. If not — it silently does nothing, no branch needed.

| CZ | Executes when |
|----|--------------|
| 00 | Always |
| 01 | Zero flag set |
| 10 | Carry flag set |
| 11 | Add-with-carry mode |

---

## Pipeline layout

```
Cycle:  1    2    3    4    5    6
        IF   ID   RR   EX   MA   WB    ← instruction N
             IF   ID   RR   EX   MA   WB
                  IF   ID   RR   EX   MA   WB
```

## Hazards and how they're handled

| Problem | Fix |
|---------|-----|
| ALU result needed before writeback | Forward directly from EX or MA output |
| Load result needed next cycle | Stall one cycle + insert bubble |
| Branch taken | Flush the two instructions already fetched |
| LM/SM multi-cycle | Decode stage stalls fetch until done |

---

## Build and simulate

**GHDL:**
```bash
ghdl -a --std=08 constants_pkg.vhd
ghdl -a --std=08 reg_file.vhd alu.vhd instr_mem.vhd data_mem.vhd
ghdl -a --std=08 stage_if.vhd stage_id.vhd stage_rr.vhd stage_ex.vhd stage_ma.vhd stage_wb.vhd hazard_unit.vhd
ghdl -a --std=08 iitb_risc26_top.vhd tb_iitb_risc26.vhd
ghdl -e --std=08 tb_iitb_risc26
ghdl -r --std=08 tb_iitb_risc26 --vcd=wave.vcd --stop-time=700ns
gtkwave wave.vcd
```

**ModelSim:**
```tcl
vcom -2008 constants_pkg.vhd reg_file.vhd alu.vhd instr_mem.vhd data_mem.vhd
vcom -2008 stage_if.vhd stage_id.vhd stage_rr.vhd stage_ex.vhd stage_ma.vhd stage_wb.vhd hazard_unit.vhd
vcom -2008 iitb_risc26_top.vhd tb_iitb_risc26.vhd
vsim tb_iitb_risc26
run 700ns
```

---

## Instruction formats (quick reference)

```
ADI   0000   RA, RB(dest), imm6
ADD   0001   RA, RB, RC(dest), cpl, CZ
NAND  0010   RA, RB, RC(dest), cpl, CZ
LLI   0011   RA(dest), imm9
LW    0100   RA(dest), RB(base), imm6
SW    0101   RA(src),  RB(base), imm6
LM    0110   RA(base), flag-bit, 8-bit mask
SM    0111   RA(base), flag-bit, 8-bit mask
BEQ   1000   RA, RB, imm6
BLT   1001   RA, RB, imm6
BLE   1010   RA, RB, imm6
JAL   1100   RA(link), imm9
JLR   1101   RA(link), RB(target)
JRI   1111   RA(base), imm9
```

---

## Quick notes

- **R0 is the PC** — reading R0 gives you the program counter
- All addresses are byte addresses — hardware divides by 2 internally to get the word index
- ADD updates both C and Z flags; NAND and LW update Z only; branches never touch flags
- Forwarding skips R0 — branches use the PC value latched at register-read time, which is correct for relative jumps