# T3 Q3 · Which instruction enters the counter window?

The [prediction](t3-q3.md) at `186b7d230105` gave event 2 a count of
18. Both [tally](../software/programs/tally/main.c) builds report 18.
Their default traces carry `head=186b7d230105` without a `pred=` field.

```sh
make -C software tally ARCH=rv32im_zicsr BUILD=../build/t3-lab
make -C software tally ARCH=rv32im_zicsr BUILD=../build/t3-lab-late \
  CFLAGS_tally=-DLATE_FREEZE
for suffix in '' -late; do
  make -C 3-csr-trap sim \
    ELF="../build/t3-lab$suffix/sw/mycpu/rv32im_zicsr/tally.elf" \
    SIM_ARGS="+retire-log=../build/t3/tally$suffix.retire +trace=../build/t3/tally$suffix.fst"
done
```

## The loop and the eight events

The program sets mcountinhibit to 0x7fd, selects event n on
mhpmcounter(n + 2) and clears both halves of every counter. It
releases the counters, calls sum_fractions and freezes the counters
before reading them. The input is 100,003 and the sum is 204,773.

| Freeze | mcycle | minstret | E1 | E2 | E3 | E4 | E5 | E6 | E7 | E8 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Before NOP | 656 | 78 | 578 | 18 | 0 | 0 | 0 | 0 | 0 | 0 |
| After NOP | 657 | 79 | 578 | 18 | 0 | 0 | 0 | 0 | 0 | 0 |

The JAL at 0x80000134 enters the function. The loop divides by 3
through 19. Its BNE at 0x8000005c takes the branch 16 times, then
falls through. The return at 0x80000064 executes JALR. These give
1 + 16 + 1 = 18 for event 2. Each of the 17 DIVUs holds the CPU
for 34 cycles, so event 1 counts 578. No trap, other idle cycle
or pipeline stall occurs in the window. Both differences,
656 − 78 and 657 − 79, equal the sum of events 1 and 4 through 8.

## The freeze edge

Cycle 1 starts at the first instruction. Values below come from the
low phase before the rising edge. The release in cycle 69 still sees
the old inhibit mask. Counting starts at PC 0x8000012c in cycle 70.
The first window includes three instructions before function entry,
three setup instructions, 17 × 4 loop instructions, two at the end
of the function, the move at 0x80000138 and the freeze itself.

| Build | Cycle | PC | Instruction | Inhibit mask | mcycle | minstret |
|---|---:|---|---|---:|---:|---:|
| Original | 724 | 0x80000138 | MV | 0 | 654 | 76 |
| Original | 725 | 0x8000013c | CSRW | 0 | 655 | 77 |
| Original | 726 | 0x80000140 | NOP | 0x7fd | 656 | 78 |
| Original | 727 | 0x80000144 | CSRR | 0x7fd | 656 | 78 |
| Late | 724 | 0x80000138 | MV | 0 | 654 | 76 |
| Late | 725 | 0x8000013c | NOP | 0 | 655 | 77 |
| Late | 726 | 0x80000140 | CSRW | 0 | 656 | 78 |
| Late | 727 | 0x80000144 | CSRR | 0x7fd | 657 | 79 |

The two builds exchange only the CSRW and the NOP. CSRW counts
in both windows because the previous mask controls the current
edge. In the late build, the NOP retires while counting remains
enabled. It adds one to mcycle and one to minstret. It causes no
redirect, wait or trap, so all eight event counters stay unchanged.
The prediction matches both rows. Both programs execute the same
number of instructions overall and finish in 8,359 cycles with
6,285 retirements.
