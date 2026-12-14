# T1 Q3 · Dhrystone counter windows

The [prediction](t1-q3.md) at `c2afb09` estimated 500 cycles per loop
and 30 fixed cycles. Both runs reported `check: PASS`. The trace
headers record `head=793201484f8c`. The stamp has no `pred=` field
for this software build parameter.

| LOOPS | Predicted cycles | perf cycles | perf instret | cycles/loop | Whole run cycles = instret |
|---:|---:|---:|---:|---:|---:|
| 500 | 250,030 | 244,583 | 244,582 | 489 | 276,699 |
| 700 | 350,030 | 342,383 | 342,382 | 489 | 374,667 |

The extra 200 passes took 97,800 cycles. The slope is
97,800 / 200 = 489 cycles per loop. The fixed cost is
244,583 − 500 × 489 = 83 cycles. Both divisions of the measured
cycles by LOOPS leave a remainder of 83. Integer division discards
it, so both builds print 489. The estimate ran high by 5,447 and
7,647 cycles respectively. Each loop took 11 fewer cycles than
estimated, and the fixed cost grew by 53.

## Where one instruction went

Each counter read loads the high word, the low word and the high
word again. Both high words read zero every time. The table counts
only instruction records, starting at one and excluding mark lines.
The four low-word loads below all executed at PC 0x80000044 in the
500-loop build.

| Point | Register | Address | Record | Value |
|---|---|---|---:|---:|
| Start | CYCLE | 0x10001008 | 11,052 | 11,051 |
| Start | INSTRET | 0x10001010 | 11,092 | 11,091 |
| End | CYCLE | 0x10001008 | 255,635 | 255,634 |
| End | INSTRET | 0x10001010 | 255,674 | 255,673 |

The two start loads are 40 records apart (39 strictly between).
The two end loads are 39 apart (38 strictly between). The INSTRET
window opens 40 instructions later and closes only 39 later.
That shortens the window by one, exactly as predicted. At 700 loops
the last two loads move to records 353,435 and 353,474. The gaps
stay the same. No cycle lacks a retire record in either run.

The two mark lines in the 500-loop run span 255,696 − 11,030 =
244,666 cycles and the same number of instructions. These markers
also include work outside the counter reads.

## Reproduce from the repository root

```sh
for n in 700 500; do
  make -C software dhrystone LOOPS="$n" BUILD="../build/loops$n"
  make -C 1-single-cycle sim ELF="../build/loops$n/sw/mycpu/rv32i/dhrystone.elf" \
    SIM_ARGS="+retire-log=../build/t1/$n.retire +trace=../build/t1/$n.fst"
  awk '/^pc=/{i++} /mem=r:100010(08|10):/{print i, $0}' "build/t1/$n.retire"
done
```
