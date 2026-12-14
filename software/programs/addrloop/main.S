// SPDX-License-Identifier: MIT
    .text
    .globl main
    .type main, @function
main:
    addi    sp, sp, -16
    sw      ra, 12(sp)
    la      t1, cells
    srli    t1, t1, 1
    li      t0, 16
addr_loop:
    addi    t0, t0, -1
    add     a1, t1, t1
    sw      t1, 4(a1)
    addi    t1, t1, 2
    bnez    t0, addr_loop

    la      t2, cells
    srli    t1, t2, 1
    li      t0, 16
check_cells:
    lw      t3, 4(t2)
    addi    t2, t2, 4
    addi    t0, t0, -1
    bne     t3, t1, bad
    addi    t1, t1, 2
    bnez    t0, check_cells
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
cells:
    .zero 68

    .section .rodata
message:
    .string "address loop passed"
