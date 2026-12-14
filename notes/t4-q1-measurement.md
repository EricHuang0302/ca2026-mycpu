# T4 Q1 · Stall with two fetch waits and one data wait

The [prediction](t4-q1.md) reached the fork before the first run.
The local check found `eb38ad5` on origin/main at 01:37:43 Taipei
time on December 15. The first benchmark started at 01:38:08.
The successful trace has `head=f01159e5ed5e`, `nonce=81b7517879d4`
and `pred=T4.Q1@eb38ad5d1a`.
A repeat at `head=fad397993bd3` after the single-entry queue fix
produced the same benchmark CSV and retirement log byte for byte.

## The first store

The first benchmark stopped making progress after eight instructions.
The stalled run was stopped after 656,816,279 cycles.
A 10,000-cycle reproduction ended with `idle 9979`. The MEM stage held
the store at 0x80000020. These are the signals before each rising edge.

| Cycle | Core request | RAM-side reply | Core reply | req_sent | Commit |
|---|---:|---:|---:|---:|---:|
| 22, both versions | 1 | 0 | 0 | 0 | 0 |
| 23, original | 0 | 1 | 0 | 1 | 0 |
| 23, corrected | 0 | 1 | 1 | 1 | 1 |

The request fired on cycle 22. The CPU suppressed another request on
cycle 23. [DataBus](../1-single-cycle/src/main/scala/mycpu/singlecycle/DataBus.scala#L46)
also suppressed the reply because it required a new valid request.
The corrected mux passes the selected device's response. The address
stays stable while MEM waits. The unmapped path still requires a request.

## Dhrystone results

Both builds use rv32im_zicsr. The original estimate rounded 636,539
cycles to a CPI of about 2.6. The measured CPI rose by 0.749.

| Metric | Default | Prediction with waits | Measured with waits |
|---|---:|---:|---:|
| Benchmark instructions | 243,020 | 243,020 | 243,020 |
| Benchmark cycles | 449,539 | 636,539 | 631,548 |
| CPI | 1.850 | about 2.6 | 2.599 |
| HPM cycles | 449,587 | | 631,608 |
| HPM instructions | 243,041 | | 243,041 |
| Divider, hpm1 | 0 | 0 | 0 |
| Redirects, hpm2 | 43,509 | 43,509 | 43,509 |
| Traps, hpm3 | 0 | | 0 |
| Dependency bubbles, hpm4 | 119,500 | similar | 118,000 |
| Flush bubbles, hpm5 | 87,018 | similar | 87,018 |
| Fetch waits, hpm6 | 0 | about 87,000 | 87,018 |
| Data waits, hpm7 | 0 | about 100,000 | 96,503 |
| Other, hpm8 | 28 | | 28 |

The two retire logs contain the same sequence of PCs and access types
between counter enable and freeze. They show 58,000 RAM reads and
38,503 RAM writes. Each access adds one data wait. The estimate
overcounted them by 3,497.

The dependency count fell by 1,500. At 0x8000046c, 0x80000690 and
0x80000758, each of 500 visits per PC still shows one idle cycle
after the previous retirement. With waits, the intervening memory
operation gives the older producer time to reach WB. The consumer
pays its own data wait instead of a dependency bubble. For example,
the store at 0x80000690 waits in ID on cycles 26,103–26,104.
On cycle 26,105 its operands are ready, but MEM still holds the
preceding store. It enters EX on 26,106, waits in MEM on 26,107
and retires on 26,108. The default trace has a dependency bubble
on cycle 17,525, just before that same store retires.

The HPM interval gains 87,018 + 96,503 − 1,500 = 182,021 cycles.
The benchmark reads the cycle counter at 25,051 and 656,599.
The HPM window runs after 25,035 through 656,643. It adds 60
cycles outside the timing reads, compared with 48 by default.
The benchmark therefore gains 182,009 cycles, 4,991 fewer than
the estimate. All eight event counts match the waveform pulses.

## Fetch depth

[Fetch](../4-pipeline/src/main/scala/mycpu/pipeline/Fetch.scala#L87)
issues at cycle t and receives a reply at t + I_WAIT. The queue can
first send that word to ID at t + I_WAIT + 1. Its current count
still includes that word when fetch decides whether to issue.
With one request per cycle, the port needs room for I_WAIT words
in flight, one word at the queue head and one new request.
The minimum depth is I_WAIT + 2. Four entries suffice here.

The trace shows requests on cycles 1–5, the first response on 3
and the first word in ID on 4. The two extra empty cycles per
redirect explain all 2 × 43,509 = 87,018 fetch waits. The two
ordinary flush bubbles per redirect remain in hpm5.

## Reproduction

Run from the repository root. The default row comes from
`build/bench/t4.csv`. The assigned run writes a separate CSV.

```sh
make -C 4-pipeline bench
make -C 4-pipeline bench-one I_WAIT=2 D_WAIT=1 VARIANT=Stall BENCH_OUT=../build/q1.csv
elf=../build/sw/mycpu/rv32im_zicsr/dhrystone.elf
make -C 4-pipeline sim VARIANT=Stall ELF="$elf" \
  SIM_ARGS="+retire-log=../build/q1-ref.retire +trace=../build/q1-ref.fst"
make -C 4-pipeline sim VARIANT=Stall I_WAIT=2 D_WAIT=1 ELF="$elf" \
  SIM_ARGS="+retire-log=../build/q1.retire +trace=../build/q1.fst"
```
