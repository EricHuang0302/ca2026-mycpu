# T3 Q2 · Clock cycles per timer tick

The [prediction](t3-q2.md) at `186b7d230105` estimated 500,000 cycles
for irqtrap at TICK_DIVISOR = 41. The model took 496,005 cycles,
3,995 fewer than predicted. Both traces at 41 carry
`head=186b7d230105` and `pred=T3.Q2@186b7d2301`. Both default traces
carry the same head. They use the same two ELFs as the runs at 41.

```sh
make -C 3-csr-trap software-rv32im_zicsr
make -C 3-csr-trap verilator TICK_DIVISOR=41
for p in irqtrap perf; do
  elf=../build/sw/mycpu/rv32im_zicsr/$p.elf
  make -C 3-csr-trap sim ELF="$elf" \
    SIM_ARGS="+retire-log=../build/t3/$p.retire +trace=../build/t3/$p.fst"
  make -C 3-csr-trap sim TICK_DIVISOR=41 ELF="$elf" \
    SIM_ARGS="+retire-log=../build/t3-tick41/$p.retire +trace=../build/t3-tick41/$p.fst"
done
make -C 3-csr-trap cosim-programs TICK_DIVISOR=41
```

## Where the extra cycles went

| Divisor | Cycles | Instret | Gap | Poll pairs | WFI 1 idle | WFI 2 idle |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 35,528 | 31,550 | 3,978 | 1 | 1,485 | 1,465 |
| 41 | 496,005 | 372,072 | 123,933 | 170,271 | 61,478 | 61,427 |

Cycle 1 starts with mtime = 0. The table gives the first cycle
that sees each new deadline. The initial low-word read in cycle 56
returns 55 at divisor 1 and 1 at divisor 41. The code adds 1,500 ticks.
The first match at 41 therefore occurs in cycle 1 + 1,501 × 41.

| Divisor | Match 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 1,556 | 3,095 | 4,634 | 6,173 | 7,712 | 9,251 | 30,478 | 32,016 |
| 41 | 61,542 | 123,042 | 184,542 | 246,042 | 307,542 | 369,042 | 430,993 | 492,493 |

| Divisor | Trap 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 1,556 | 3,095 | 4,634 | 6,173 | 7,712 | 9,251 | 30,480 | 32,018 |
| 41 | 61,542 | 123,042 | 184,542 | 246,042 | 307,542 | 369,042 | 430,995 | 492,495 |

The first six deadlines at 41 are 61,500 cycles apart. The handler
reads mtime 36 cycles after the interrupt, still in the same tick.
The checksum and its output finish before the first interrupt.
The load at 0x80000264 and the branch at 0x80000268 now poll
`ticks` 170,270 extra times. Six handlers each skip the three
instructions at 0x80000110–0x80000118 that increment `in_work`.
The net increase is 340,540 − 18 = 340,522 retired instructions.

The program arms the last two deadlines separately from the first
six. At divisor 41 it samples mtime in cycle 369,500, then reaches
WFI in cycle 369,515. MTIP wakes it in 430,993. The second wait
spans cycles 431,066 through 492,492. Each WFI retires on wake,
then the next instruction sets MIE. The trap follows one cycle later.
The two idle spans add 122,905 − 2,950 = 119,955 cycles to the run.

Both runs also spend 1,020 cycles waiting for divides and eight
cycles entering traps. These terms cancel in the difference.
The increase is 340,522 + 119,955 = 460,477 cycles. Adding it to
35,528 gives 496,005. Eight nominal periods cost 492,000 cycles.
The first match occurs 42 cycles after
61,500, the interval from match 6 to 7 adds 451 beyond one period,
and 3,512 cycles remain after match 8. These account for the
remaining 4,005 cycles.

## Console output and replay

Both irqtrap runs printed these four lines.

```text
checksum: 88080046
ticks: 6
wfi: 2 more ticks, woken at least twice
mie: 00000000, mip.MTIP: 1, bad causes: 0
```

Only the program's final line changed, from
`perf: 6 of 8 ticks landed in the checksum` to
`perf: 0 of 8 ticks landed in the checksum`. The timer still signals
eight times. Only the first run interrupts the computation.

The separate perf program never waits for mtime. Its output and
retire logs match byte for byte. Both runs report work 50cc2483,
mcycle 3,552, minstret 1,410 and events 2,142, 128, 0, 0, 0, 0, 0, 0.
The whole program takes 17,028 cycles and retires 12,846 instructions.

The standard replay at 41 matched 23,690,904 records across 16 programs,
including 372,080 records for irqtrap. RetireLogCheck passes the tick
divisor to the model. [CoSim2](../common/src/main/scala/mycpu/common/CoSim2.scala)
samples MTIP from the recorded mip and decides whether to enter a trap
using the enables and interrupt priority. It checks sampled counter reads
against elapsed-cycle bounds. The waveform independently confirms the
exact timer phase at each deadline.
