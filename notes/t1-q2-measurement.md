# T1 Q2 · Quicksort with 2 MiB of RAM

The [prediction](t1-q2.md) at `c2afb09` got the halt and exit code
right. It placed the first store eight bytes too high. The compiler
saved `s1` before `ra`. Both waveform headers identify
`head=dd88ada34eb5` and `pred=T1.Q2@c2afb09936`.

## Fault with the original executable

```text
sim: halted: cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819
make: *** [sim] Error 69
```

The harness returned 69 (64 + 5). The outer make command returned 2.
The log ends with two instruction records and a one-cycle idle interval.

```text
pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-
idle 1
end cycles=820 instret=819 halt=5
```

The linker sets `__stack_top` to the end of its 4 MiB region,
0x80400000. At cycle 818, `addi sp,sp,-32` set sp to 0x803fffe0.
At 819, `sw s1,20(sp)` targeted 0x803ffff4. The 2 MiB RAM ends at
0x80200000 exclusive. The failed store left no memory effect in
the log. The waveform shows the attempted address on the request.

No device matched. DataBus returned valid and error together.
MemoryAccess raised both done and fault. CPU selected BadAddress,
reported halt 5 with retire.valid high, held the PC and suppressed
commit. The harness counts that non-trap record in instret. At 820
the registered halted flag rose and retire.valid fell.

## Relink with one memory limit changed

A separate copy of the linker script changes only `LENGTH = 4M`
to `LENGTH = 2M`. Now sp starts at 0x80200000. At cycle 819 the
same store wrote 0x801ffff4 with error low and commit high. The
program printed `sorted=1 checksum=0xbbb77bac`, matched the expected
output and exited with code 0 after 31,237 cycles and 31,237
instructions. The model stayed at 2 MiB for both runs.

## Reproduce from the repository root

The first simulation should stop with Error 69.

```sh
make -C software quicksort
make -C 1-single-cycle verilator RAM_BYTES=2097152
make -C 1-single-cycle sim RAM_BYTES=2097152 ELF=../build/sw/mycpu/rv32i/quicksort.elf \
  SIM_ARGS="+retire-log=../build/t1/fault.log +trace=../build/t1/fault.fst"
```

Keep the original linker flags and substitute the script path.

```sh
sed 's/LENGTH = 4M/LENGTH = 2M/' software/runtime/link.ld > build/t1/ram2m.ld
flags=$(make -C software -pn quicksort | sed -n 's/^LDFLAGS := //p' | sed 's|runtime/link.ld|../build/t1/ram2m.ld|')
make -C software quicksort BUILD=../build/ram2m \
  LDFLAGS="$flags"
make -C 1-single-cycle sim RAM_BYTES=2097152 ELF=../build/ram2m/sw/mycpu/rv32i/quicksort.elf \
  SIM_ARGS="+retire-log=../build/t1/fixed.log +trace=../build/t1/fixed.fst"
```
