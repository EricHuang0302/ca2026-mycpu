# T5 Q2 · The two RAM ports with three wait states

The [prediction](t5-q2.md) used Forward and QR table L on
`rv32im_zicsr`. The remote check confirmed `2c59066` at 10:14:41
Taipei time on December 15. The wait-state benchmark started at 10:16:27.
The FST stamp has `head=2c59066dba6b`, `nonce=410433597b08` and
`pred=T5.Q2@2c59066dba`.

## Measured CPI

The inner timing reads span 2,998,403 cycles and 630,122 instructions.
That gives 4.758 cycles per instruction, about 0.058 above the predicted
4.7. The outer counter window includes another 40 cycles and 16
instructions. The following table compares the outer windows.

| Counter | RAM_WAIT=0 | RAM_WAIT=3 | Change |
|---|---:|---:|---:|
| HPM cycles | 1145992 | 2998443 | +1852451 |
| HPM instructions | 630138 | 630138 | 0 |
| 1 · divider | 92174 | 92174 | 0 |
| 2 · redirects | 83410 | 83410 | 0 |
| 3 · traps | 0 | 0 | 0 |
| 4 · dependencies | 43334 | 43334 | 0 |
| 5 · flush | 166820 | 166820 | 0 |
| 6 · instruction wait | 83410 | 1545649 | +1462239 |
| 7 · data wait | 130082 | 520328 | +390246 |
| 8 · other | 34 | 0 | -34 |

The same instructions retire in both runs. Event 4 stayed at 43,334
despite the predicted decrease. An empty slot tagged as a dependency
still counts when it reaches MEM. Event 7 rises by exactly three cycles
for each of the 130,082 accesses. The wide fetch gaps leave no cycles
in the residual category. The increase in event 6 plus the increase in
event 7 less those 34 cycles gives the entire cycle difference.

## Counting transfers in the FST

The L counter window runs from just after cycle 30,996 through cycle
3,029,439. The data port accepts 96,262 reads and 33,820 writes. The
static estimate of 80,000 and 50,000 missed the dynamic mix but the
total was close. Every read and write takes four cycles from address
transfer to response. That gives 520,328 data waits against the
predicted 520,000. Each four-cycle wait overlaps a fetch request.

The instruction port accepts 735,378 addresses. The prediction allowed
713,000. The response queue rejects 98,495 responses. Redirects also
discard 6,745 entries already in the queue. The queue is empty at both
boundaries, so 735,378 − 98,495 − 6,745 = 630,138 instructions retire.
A single discarded word per redirect underestimated this work.

The first request falls on the first cycle of the window and the last
one has four cycles left including its own. Of the gaps between them,
732,666 last four cycles and 2,711 last 25 cycles. The divider is busy
throughout each long gap. Counting only the extra 21 cycles per long
gap gives 735,378 × 4 + 2,711 × 21 = 2,998,443 cycles. The prediction
budgeted 90,000 extra cycles for division. Only 56,931 extend this
fetch schedule. Charging the full divider time on top of the schedule
would count overlapping cycles twice.

## A load and an instruction fetch

Each pair below gives VALID then READY, sampled before the rising edge
on the corresponding RAM port. Cycle 1 is the first cycle after reset.
The load at PC 0x800000f8 reads 0x803fff74. The fetch reads 0x80000100.

| Cycle | I AR | I R | D AR | D R | Transfer |
|---:|---|---|---|---|---|
| 31040 | 00 | 01 | 11 | 00 | Load address |
| 31041 | 11 | 11 | 00 | 01 | Fetch address and previous fetch response |
| 31042 | 00 | 01 | 00 | 01 | None |
| 31043 | 00 | 01 | 00 | 01 | None |
| 31044 | 00 | 01 | 01 | 11 | Load response |
| 31045 | 11 | 11 | 11 | 00 | Fetch response and both next addresses |

Both requests see the base response cycle plus three extra cycles.
AR and R can transfer on the same edge for different instructions.

```sh
make -C 5-soc bench-one VARIANT=Forward RAM_WAIT=3 BENCH_OUT=../build/q2.csv
make -C 5-soc sim VARIANT=Forward RAM_WAIT=3 \
  ELF=../build/sw/mycpu/rv32im_zicsr/qrcode.elf \
  SIM_ARGS="+retire-log=../build/q2.retire +trace=../build/q2.fst +trace-start=15000"
```

The repeat at `6cd2e86` kept the original prediction stamp. Its ten
benchmark rows and full QR retirement log exactly matched the first run.
