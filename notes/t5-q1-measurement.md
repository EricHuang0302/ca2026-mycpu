# T5 Q1 · What the bus costs on QR table M

The fork contained [the prediction](t5-q1.md) at `2c59066` when checked
at 10:14:41 Taipei time on December 15. The benchmark started at 10:15:28.
All rows below use `rv32im_zicsr`, the table implementation and no added
RAM delay. The trace headers identify `head=2c59066dba6b`. The default
runs carry no `pred=` field.

## Counter comparison

| Event | Stall T4 | Stall T5 | Forward T4 | Forward T5 |
|---|---:|---:|---:|---:|
| HPM instructions | 637732 | 637732 | 637732 | 637732 |
| 1 · divider | 92548 | 92548 | 92548 | 92548 |
| 2 · redirects | 83770 | 83770 | 83770 | 83770 |
| 3 · traps | 0 | 0 | 0 | 0 |
| 4 · dependency | 394320 | 390250 | 43225 | 43225 |
| 5 · flush | 167540 | 167540 | 167540 | 167540 |
| 6 · instruction wait | 0 | 83770 | 0 | 83770 |
| 7 · data wait | 0 | 133679 | 0 | 133679 |
| 8 · other | 34 | 34 | 34 | 34 |
| HPM cycles | 1292174 | 1505553 | 941079 | 1158528 |

Each redirect flushes two slots and adds one fetch wait. Event 2 counts
the redirect itself and stays outside the sum of lost cycles. The
retirement log contains 98,639 loads and 35,040 stores in the M region.
Each costs one extra MEM cycle. Those 133,679 waits match T4's earlier
D_WAIT=1 count exactly. The two pipelines retire the same sequence.

The prediction added 84,000 fetch waits and 134,000 data waits to T4.
Using those unrounded sums gives 1,510,174 on Stall and 1,159,079 on
Forward. Rounding the two wait counts accounts for 230 + 321 = 551
excess cycles in both estimates. Stall also loses 4,070 fewer cycles
to dependencies. Its total error is 4,621 cycles. Forward keeps its
original event 4 count, leaving an error of 551 cycles.

## Where one bubble went

The comparison aligns the two Stall traces by retirement ordinal between
the writes that start and stop the counters. The sequences of PCs and
instructions agree. Exactly 4,070 intervals lose one event 4 cycle each.
Every one follows an instruction with a data wait on T5.

In the first such interval, `lbu` at 0x80000dd0 writes a3, another
`lbu` at 0x80000dd4 writes a2, and `add` at 0x80000dd8 reads a3.
The table gives the low PC digits before each rising edge. A dash
means the slot is empty.

| Model | Cycle | ID | EX | MEM | Hazard | MEM free | Event 4 | Event 7 |
|---|---:|---|---|---|---:|---:|---:|---:|
| T4 | 1342089 | dd8 | dd4 | dd0 | 1 | 1 | 0 | 0 |
| T4 | 1342090 | dd8 | – | dd4 | 0 | 1 | 0 | 0 |
| T4 | 1342091 | ddc | dd8 | – | 1 | 1 | 1 | 0 |
| T4 | 1342092 | ddc | – | dd8 | 1 | 1 | 0 | 0 |
| T5 | 1567115 | dd8 | dd4 | dd0 | 1 | 0 | 0 | 1 |
| T5 | 1567116 | dd8 | dd4 | dd0 | 1 | 1 | 0 | 0 |
| T5 | 1567117 | dd8 | – | dd4 | 0 | 0 | 0 | 1 |
| T5 | 1567118 | ddc | dd8 | dd4 | 1 | 1 | 0 | 0 |
| T5 | 1567119 | ddc | – | dd8 | 1 | 1 | 0 | 0 |

On T4 the empty EX slot reaches MEM at 1,342,091. On T5 the second
load still occupies MEM at 1,567,117. The add enters the empty EX
slot while the second load waits. No empty MEM slot separates them.
The [pipeline](../4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L475)
charges a dependency when its bubble reaches MEM. Counting every cycle
with the hazard signal high would overstate that cost.

## Reproduce

Run from the repository root with the prediction on the remote branch.

```sh
make -C 5-soc bench
elf=../build/sw/mycpu/rv32im_zicsr/qrcode.elf
make -C 4-pipeline sim VARIANT=Stall ELF="$elf" \
  SIM_ARGS="+retire-log=../build/q1t4.retire +trace=../build/q1t4.fst +trace-start=1000000"
make -C 5-soc sim VARIANT=Stall ELF="$elf" \
  SIM_ARGS="+retire-log=../build/q1t5.retire +trace=../build/q1t5.fst +trace-start=1557700"
make -C 5-soc sim VARIANT=Forward ELF="$elf" SIM_ARGS="+retire-log=../build/q1f.retire"
```

Use the M region, the second counter interval in each QR run. Its
Stall counter boundaries are 1,334,007 and 2,626,181 on T4 and
1,557,804 and 3,063,357 on T5. The inner T5 timing reads give
1,505,529 cycles on Stall and 1,158,504 on Forward. Both intervals
exclude 24 cycles included by the outer counters.

After the response decoder change in `6cd2e86`, the full 60-row CSV
and both QR retirement logs matched their earlier copies byte for byte.
