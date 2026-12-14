// SPDX-License-Identifier: MIT
    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    la      t3, samples
    li      t0, 16
    .option push
    .option arch, +zicsr
counter_loop:
    addi    t0, t0, -1
    csrr    t1, minstret
    sw      t1, 0(t3)
    addi    t3, t3, 4
    bnez    t0, counter_loop
    .option pop

    la      t3, samples
    lw      t1, 0(t3)
    li      t0, 15
check_samples:
    lw      t2, 4(t3)
    addi    t3, t3, 4
    addi    t0, t0, -1
    bgeu    t1, t2, bad
    mv      t1, t2
    bnez    t0, check_samples
    la      a0, message
    call    puts
    li      a0, 0
    j       done
bad:
    li      a0, 1
done:
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size main, . - main

    .bss
    .balign 16
samples:
    .zero 64

    .section .rodata
message:
    .string "counter loop passed"
