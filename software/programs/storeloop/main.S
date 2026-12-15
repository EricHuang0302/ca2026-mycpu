// SPDX-License-Identifier: MIT
#ifndef SIMCTRL_PUTC
#define SIMCTRL_PUTC 4
#endif

    .macro stream name
    li      t0, 8
\name:
    addi    t0, t0, -1
    sw      t1, 0(a0)
    sw      t2, 0(a0)
    sw      t3, 0(a0)
    sw      t4, 0(a0)
    bnez    t0, \name
    .endm

    .text
    .globl main
    .type main, @function
main:
    li      t1, 'A'
    li      t2, 'X'
    li      t3, 'I'
    li      t4, 10
    li      a0, 0x10001000 + SIMCTRL_PUTC
    stream  putc_loop
    la      a0, cell
    stream  ram_loop
    lw      t0, 0(a0)
    xor     t0, t0, t4
    snez    a0, t0
    ret
    .size main, . - main

    .bss
    .balign 4
cell:
    .zero 4
