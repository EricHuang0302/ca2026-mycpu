# T5 Q3 · A byte on the console costs one extra cycle

The [prediction](t5-q3.md) reached the fork before the run. The
remote check finished at 10:14:41 Taipei time on December 15.
The Forward run started at 10:15:47 with `RAM_WAIT=0`. Its stamp
has `head=2c59066dba6b` and `nonce=0e05fdcdea71`. This default
configuration carries no `pred=` field.

## Retirements

Both [loops](../software/programs/storeloop/main.S#L6) execute the same
six instructions eight times. The destination in a0 changes. The counts
include the first addi and last bnez and exclude address setup and checking.
Cycle 1 is the first cycle after reset.

| Destination | Address | First addi | Last bnez | Cycles | Stores | Predicted | Measured cycles/store |
|---|---|---:|---:|---:|---:|---:|---:|
| SimCtrl PUTC | 0x10001004 | 76 | 208 | 133 | 32 | 4.2 | 4.15625 |
| RAM | 0x80001cc8 | 211 | 311 | 101 | 32 | 3.2 | 3.15625 |

The retire log contains 147 instructions in 336 cycles and exit code
zero. PUTC printed eight lines of AXI. Within each group of four,
successive stores retire three cycles apart on PUTC and two on RAM.
Each loop also spends 16 cycles on the counter and branch instructions
and 21 cycles refilling after seven taken branches. The exact counts
match the formulas in the prediction. Rounding to one decimal place
accounts for the difference in the table.

## One transaction on each destination

The table shows the data master before each rising edge. Each pair gives
VALID then READY. The device column is SimCtrl's request VALID.

| Cycle | Destination | AW | W | B | Device | Retires |
|---:|---|---|---|---|---:|---:|
| 77 | PUTC | 11 | 11 | 01 | 0 | 0 |
| 78 | PUTC | 00 | 00 | 01 | 1 | 0 |
| 79 | PUTC | 00 | 00 | 11 | 0 | 1 |
| 212 | RAM | 11 | 11 | 01 | 0 | 0 |
| 213 | RAM | 01 | 00 | 11 | 0 | 1 |

At 77 the [device adapter](../5-soc/src/main/scala/mycpu/soc/MemPortSlave.scala#L43)
queues the address and data separately. At 78 both entries are visible.
The adapter sends one request to SimCtrl and registers the reply.
BREADY stays high, but the transfer needs BVALID as well. At 79 the
[crossbar](../5-soc/src/main/scala/mycpu/soc/Axi4LiteXbar.scala#L109)
routes B back to the waiting master. The store at 0x80000064 retires.
The RAM takes both channels at 212 and returns B at 213 without the
device request stage. Checking all 64 stores gives the same pattern
for each destination.

```sh
make -C 5-soc software
make -C 5-soc sim VARIANT=Forward ELF=../build/sw/mycpu/rv32im_zicsr/storeloop.elf \
  SIM_ARGS="+retire-log=../build/q3.retire +trace=../build/q3.fst"
```

A second run at `6cd2e86` produced an identical retirement log after
the master started comparing both response bits.
