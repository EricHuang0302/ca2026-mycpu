# T3 Q1 · Timer interrupts during division

The [prediction](t3-q1.md) and the trace both use `186b7d230105`.
The default timer has no `pred=` field. The handler in
[divirq](../software/programs/divirq/main.c) adds 1,201 to a fresh
sample of mtime. The checksum divides by a changing denominator.

```sh
make -C software divirq ARCH=rv32im_zicsr BUILD=../build/t3-lab
make -C 3-csr-trap sim ELF=../build/t3-lab/sw/mycpu/rv32im_zicsr/divirq.elf \
  SIM_ARGS="+retire-log=../build/t3/divirq.retire +trace=../build/t3/divirq.fst"
```

## Interrupts and restarts

Cycle 1 starts with mtime = 0. Each row samples the low phase before
the rising edge. The first compare value is 1,255. The edge ending
cycle 1,255 sets mtime to 1,255, so MTIP is high in cycle 1,256.
Record numbers start at one and include traps. Idle spans take cycles
but do not emit records. The log line counts idle spans as lines.

| IRQ | Sample cycle | mtime = mtimecmp | First cycle equal | Trap cycle | Record | Log line | Saved PC | Lost cycles | MRET | Resumed instruction retires |
|---:|---:|---:|---:|---:|---:|---:|---|---:|---:|---:|
| 1 | 55 | 1255 | 1256 | 1256 | 330 | 358 | 0x8000010c | 8 | 1324 | 1359 |
| 2 | 1295 | 2495 | 2496 | 2496 | 642 | 698 | 0x8000010c | 10 | 2564 | 2599 |
| 3 | 2535 | 3735 | 3736 | 3736 | 954 | 1038 | 0x8000010c | 10 | 3804 | 3839 |
| 4 | 3775 | 4975 | 4976 | 4976 | 1266 | 1378 | 0x8000010c | 10 | 5044 | 5079 |
| 5 | 5015 | 6215 | 6216 | 6216 | 1578 | 1718 | 0x8000010c | 10 | 6284 | 6319 |
| 6 | 6255 | 7455 | 7456 | 7456 | 1890 | 2058 | 0x8000010c | 10 | 7515 | 7550 |
| 7 | 131039 | 132239 | 132240 | 132242 | 28387 | 31412 | 0x800002f0 | 0 | 132307 | 132308 |
| 8 | 132278 | 133478 | 133479 | 133481 | 28460 | 31486 | 0x800002f0 | 0 | 133537 | 133538 |

Records 330, 642 and 954 all show cause 0x80000007 and mip = 0x80.
All six early interrupts precede `divu a3,a5,a4` at 0x8000010c.
The trap record carries an instruction word of zero. The record after
the return and wait identifies the interrupted instruction.

```text
pc=80000108 inst=010787b3 next=8000010c rd=15 val=5eb4de1d mem=- csr=- trap=- halt=0 mip=-
idle 8
pc=8000010c inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
pc=80000044 inst=fc010113 next=80000048 rd=2 val=803fffb0 mem=- csr=- trap=- halt=0 mip=00000080

pc=800000d0 inst=30200073 next=8000010c rd=0 val=00000000 mem=- csr=- trap=- halt=0 mip=-
idle 34
pc=8000010c inst=02e7d6b3 next=80000110 rd=13 val=03282989 mem=- csr=- trap=- halt=0 mip=-
```

The first request starts in cycle 1,248. The divider holds the CPU
through 1,255. In 1,256, take_interrupt and kill rise, commit stays
low and the divider drops eight cycles of work. MRET retires in 1,324.
The CPU issues DIVU again in 1,325. It waits through 1,358 and writes
a3 in 1,359. Each restart takes 34 wait cycles plus one retirement.

The prediction placed four or five interrupts inside a divide.
The run caught six. The first three traps came 1,201, 2,441 and
3,681 cycles after the sample in cycle 55. Each handler reads mtime
39 cycles after entry. The next deadline follows 1,201 cycles later.
The interval stays at 1,240 cycles. After the first return, the CPU
restarts at the same PC each time, so interrupts 2–6 each lose ten
cycles. The arrivals do not sample random points in the loop.

The two later matches wake WFI with global MIE clear. WFI retires,
the next instruction sets MIE, then the interrupt precedes
`csrc mstatus,a2` at 0x800002f0. The two wakes precede the trap
records by two cycles.

## Whole run

| Source | Calculation | Cycles without retirement |
|---|---|---:|
| Completed checksum divides | 3,000 × 34 | 102,000 |
| Output formatting at 0x80000c80 and 0x80000c98 | 15 REMU and 15 DIVU, each × 34 | 1,020 |
| Abandoned divides | 8 + 5 × 10 | 58 |
| WFI waits | 1,185 + 1,166 | 2,351 |
| Trap entries | 8 × 1 | 8 |
| Total | 136,990 − 31,553 | 105,437 |

The 105,500-cycle estimate exceeded the measured gap by 63 cycles.
The trap edge belongs to event 8. Counting it again as divider time
would double-count it. The simulator printed checksum ed9d1785 and
exited with code 0. Replay matched all 31,561 records.
