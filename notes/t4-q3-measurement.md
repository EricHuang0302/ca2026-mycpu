# T4 Q3 · Reading minstret during a loop

[Prediction](t4-q3.md) · `eb38ad5` on origin/main before the first run.
[Program](../software/programs/csrloop/main.S#L12) · `counter_loop`.
The traces use `head=f01159e5ed5e`. The default wait settings do
not produce a `pred=` field.

The loop retires 16 groups of five instructions. The first decrement
and last branch both count. The event totals below count waveform
pulses inside this 80-instruction window.

| Variant | Retirement cycles | hpm4 | hpm5 | hpm8 | Cycles | Predicted CPI | Measured CPI |
|---|---|---:|---:|---:|---:|---:|---:|
| Stall | 170–343 | 0 | 30 | 64 | 174 | 2.175 | 2.175 |
| Forward | 156–329 | 0 | 30 | 64 | 174 | 2.175 | 2.175 |
| EarlyBranch | 133–291 | 0 | 15 | 64 | 159 | 1.9875 | 1.9875 |

## First iteration on Forward

The PCs below show the last byte. A dash marks an invalid stage.
The samples precede the rising edge of each cycle.

| Cycle | ID | EX | MEM | serial_wait | behind_serial | hazard.io_stall | HPM event |
|---:|---|---|---|---:|---:|---:|---:|
| 155 | 58 | 54 | 50 | 1 | 0 | 0 | – |
| 156 | 58 | – | 54 | 1 | 0 | 0 | – |
| 157 | 58 | – | – | 0 | 0 | 0 | 8 |
| 158 | 5c | 58 | – | 0 | 1 | 1 | 8 |
| 159 | 5c | – | 58 | 0 | 1 | 0 | – |
| 160 | 5c | – | – | 0 | 0 | 0 | 8 |
| 161 | 60 | 5c | – | 0 | 0 | 0 | 8 |
| 162 | 64 | 60 | 5c | 0 | 0 | 0 | – |

The decrement at 0x80000054 occupies EX and MEM on 155 and
156. The CSR read waits for both stages to clear. It leaves ID
on 157. The younger store then waits for the CSR read to leave
MEM on 159. On 160 WB presents the new x6 value and ID releases
the store. The store retires on 162.

```text
pc=80000054 inst=fff28293 next=80000058 rd=5 val=0000000f mem=- csr=- trap=- halt=0 mip=-
idle 2
pc=80000058 inst=b0202373 next=8000005c rd=6 val=00000065 mem=- csr=- trap=- halt=0 mip=-
idle 2
pc=8000005c inst=006e2023 next=80000060 rd=0 val=00000000 mem=w:80001cf0:4:00000065 csr=- trap=- halt=0 mip=-
```

The hazard unit also flags the store on 158. The
[issue logic](../4-pipeline/src/main/scala/mycpu/pipeline/CPU.scala#L474)
blocks every younger instruction while a serializing instruction
occupies EX or MEM. Even an independent instruction would wait.
The classifier therefore records the two gaps on each side of the
CSR read as event 8. All 16 reads account for 64 such cycles.

The counter samples run from 101 to 176 in steps of five on all
three variants. Bubbles do not retire instructions. Fifteen taken
branches add 30 flush cycles on Stall and Forward, or 15 on
EarlyBranch. These counts explain the entire CPI difference.

## Reproduction

```sh
make -C 4-pipeline software ARCH=rv32im_zicsr
for v in Stall Forward EarlyBranch
do
    make -C 4-pipeline sim VARIANT="$v" \
      ELF=../build/sw/mycpu/rv32im_zicsr/csrloop.elf \
      SIM_ARGS="+retire-log=../build/csrloop-$v.retire +trace=../build/csrloop-$v.fst"
done
```
