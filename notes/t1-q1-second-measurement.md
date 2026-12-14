# T1 Q1 · UART console at divider 68

The [second prediction](t1-q1-second.md) at `3945e74` gave 162,653
for both counts. The trace headers carry `head=3945e7423276` and
`pred=T1.Q1@c2afb09936`. The latter identifies the original Q1 file.
Both consoles printed the expected 232 bytes and exited with code 0.
The ELF files match the [divider 61 run](t1-q1-measurement.md) byte
for byte.

| Console | Cycles | Retired instructions | Cycles without retirement |
|---|---:|---:|---:|
| SimCtrl PUTC | 33,624 | 33,624 | 0 |
| UART | 162,653 | 162,653 | 0 |
| UART minus PUTC | 129,029 | 129,029 | 0 |

## Checking the difference two ways

The retire log shows 18,267 STATUS reads. Of these, 18,035 found
TX_READY clear. Relative to divider 61, the loop retried 2,140
more times. Seven instructions per retry account for the full
14,980-cycle increase. The last failed poll retired at cycle 162,526.
The successful read at 162,533 led to the final store at 162,540.

The waveform shows 224 frame starts by that store. Adjacent starts
normally lie 681 cycles apart. Between frames 211 and 212, both
`busy` and `send.valid` stayed low for 10,613 cycles, from 143,746
through 154,358. This gap shrank by 630 cycles. Across 223 intervals,
the net change was 223 × 70 − 630 = 14,980 cycles. The program
exited 113 cycles after its final store, with eight frames still
queued. The predicted counts match the measurements exactly.

## Reproduce from the repository root

```sh
make -C 1-single-cycle verilator UART_DIVIDER=68
make -C software strings
make -C software strings CONSOLE_UART=1 BUILD=../build/uart
make -C 1-single-cycle sim UART_DIVIDER=68 ELF=../build/sw/mycpu/rv32i/strings.elf
make -C 1-single-cycle sim UART_DIVIDER=68 ELF=../build/uart/sw/mycpu/rv32i/strings.elf \
  SIM_ARGS="+retire-log=../build/t1/uart68.log +trace=../build/t1/uart68.fst +uart-log=../build/t1/uart68.bin"
cmp build/t1/uart68.bin software/programs/strings/expected.txt
```
