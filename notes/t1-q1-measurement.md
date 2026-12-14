# T1 Q1 · UART console at divider 61

[Prediction](t1-q1.md) at `c2afb099367c`. Both trace headers carry
`head=c2afb099367c` and `pred=T1.Q1@c2afb09936`. Both builds of
`strings` printed the expected 232 bytes and exited with code 0.

| Console | Cycles | Retired instructions | Cycles without retirement |
|---|---:|---:|---:|
| SimCtrl PUTC | 33,624 | 33,624 | 0 |
| UART | 147,673 | 147,673 | 0 |
| UART minus PUTC | 114,049 | 114,049 | 0 |

The prediction got the stall count right. The UART run took 7,673
cycles more than the estimate of 140,000. The CPU kept retiring
instructions while the software waited for space in the transmit FIFO.

## Where the extra instructions went

The trace contains 16,127 reads of STATUS at `0x10000008`. Of these,
15,895 returned a clear TX_READY bit. Each retry executed seven
instructions from `0x8000133c` through `0x80001354`, for 111,265
instructions. With one successful poll and no retry, the UART output
path took 16 instructions per byte versus four for PUTC. The difference
adds 232 × 12 = 2,784 instructions. The two counts sum to 114,049.

The final unsuccessful read retired at cycle 147,546. The branch at
147,552 took the loop back to STATUS. At 147,553 the UART reported
space. Cycle 147,560 wrote the newline to TXDATA at `0x10000000`.

## Why the transmitter did not stay busy

The first frame started at cycle 55. Adjacent frames normally started
611 cycles apart, with 610 busy cycles and one cycle to accept a byte.
Between frames 211 and 212 the FIFO ran empty. The waveform shows
`busy=0` and `send.valid=0` from cycles 128,976 through 140,218.
The CPU spent most of that interval in arithmetic for the final
unsigned decimal field. This gap added 11,243 cycles to the frame
schedule. The program exited 113 cycles after its final store.
The harness drained the remaining output after saving the counters.

## Reproduce from the repository root

```sh
make -C 1-single-cycle verilator UART_DIVIDER=61
make -C software strings CONSOLE_UART=1 BUILD=../build/uart
make -C software strings
make -C 1-single-cycle sim UART_DIVIDER=61 ELF=../build/sw/mycpu/rv32i/strings.elf \
  SIM_ARGS="+retire-log=../build/t1/putc.retire +trace=../build/t1/putc.fst"
make -C 1-single-cycle sim UART_DIVIDER=61 ELF=../build/uart/sw/mycpu/rv32i/strings.elf \
  SIM_ARGS="+retire-log=../build/t1/uart.retire +trace=../build/t1/uart.fst +uart-log=../build/t1/uart.bin"
cmp build/t1/uart.bin software/programs/strings/expected.txt
```
