# T4 Q2 · Address dependency in a store

[Prediction](t4-q2.md) · `eb38ad5` on origin/main before the first run.
[Program](../software/programs/addrloop/main.S#L11) · `addr_loop`.
All traces use `head=f01159e5ed5e`. Both wait settings are zero.
The tool emits no `pred=` field for these default settings.

The window starts when the first decrement retires. It ends when
the sixteenth branch retires. All three runs execute 80 instructions.
The window excludes setup, the verification pass and console output.

| Variant | Retirement cycles, inclusive | Stalls | Flushes | Predicted cycles | Measured cycles |
|---|---|---:|---:|---:|---:|
| Stall | 182–323 | 32 | 30 | 142 | 142 |
| Forward | 164–273 | 0 | 30 | 110 | 110 |
| EarlyBranch | 140–234 | 0 | 15 | 95 | 95 |

## First store on Stall

The waveform below samples the FST before each rising edge.
PCs show their last byte. A dash marks an invalid stage.
`60` is the add, `64` is the store and `6c` is the branch.

```text
Cycle               182 183 184 185 186 187 188 189 190 191
ID PC                64  64  64  68  6c  70   -  5c  60  64
EX PC                60   -   -  64  68  6c   -   -  5c  60
MEM PC               5c  60   -   -  64  68  6c   -   -  5c
hazard.io_stall       1   1   0   0   0   0   0   0   0   1
io_retire_valid       1   1   0   0   1   1   1   0   0   1
HPM event             -   -   4   4   -   -   2   5   5   -
```

On cycles 182 and 183 the store waits in ID for a1 while the add
moves from EX to MEM. On 184, WB presents x11 and the store issues.
It computes 0x80001d00 + 4 in EX on 185 and stores 0x40000e80 on
186. The two ID holds reach MEM as two empty cycles on 184 and 185.
The log records them between the producer and consumer.

```text
pc=80000060 inst=006305b3 next=80000064 rd=11 val=80001d00 mem=- csr=- trap=- halt=0 mip=-
idle 2
pc=80000064 inst=0065a223 next=80000068 rd=0 val=00000000 mem=w:80001d04:4:40000e80 csr=- trap=- halt=0 mip=-
```

Forward and EarlyBranch deliver the result from EX/MEM to the store
in EX. The add and store retire on 165–166 and 141–142 respectively.
Both logs have zero idle cycles between every such pair.

The first Stall branch retires on 188. Its target retires on 191.
Forward shows the same two-cycle gap after 168. EarlyBranch resolves
in ID and leaves one idle cycle after 144. The final branch falls
through. The other 15 branches account for all flush bubbles.

The trace contains 16 writes at addresses 0x80001d04 through
0x80001d40. Each address equals twice the stored word plus four.
All three verification passes returned zero.

## Reproduction

```sh
make -C 4-pipeline software ARCH=rv32im_zicsr
for v in Stall Forward EarlyBranch
do
    make -C 4-pipeline sim VARIANT="$v" \
      ELF=../build/sw/mycpu/rv32im_zicsr/addrloop.elf \
      SIM_ARGS="+retire-log=../build/addrloop-$v.retire +trace=../build/addrloop-$v.fst"
done
```
