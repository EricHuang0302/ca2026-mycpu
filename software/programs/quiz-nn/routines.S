// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    slli    t0, a0, 3
    add     t0, t0, a0
    slli    t1, t0, 7
    slli    t2, t0, 2
    add     a0, t0, a1
    add     t1, t1, t2
    add     a0, a0, t1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    slli    t0, a0, 7
    slli    a0, a0, 1
    lui     t1, %hi(quiz_states)
    add     a0, a0, t0
    addi    t1, t1, %lo(quiz_states)
    add     a0, a0, t1
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    slli    t0, a0, 7
    slli    t1, a1, 7
    lui     t2, %hi(quiz_states)
    slli    a0, a0, 1
    slli    a1, a1, 1
    addi    t2, t2, %lo(quiz_states)
    add     a0, a0, t0
    add     a1, a1, t1
    add     a0, a0, t2
    add     a1, a1, t2
    .irp    off,0,16,32,48,64,80,96,112
    lw      t0, \off(a1)
    lw      t1, \off+4(a1)
    lw      t2, \off+8(a1)
    lw      t3, \off+12(a1)
    sw      t0, \off(a0)
    sw      t1, \off+4(a0)
    sw      t2, \off+8(a0)
    sw      t3, \off+12(a0)
    .endr
    lhu     t0, 128(a1)
    sh      t0, 128(a0)
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    # The network keeps its loop state outside a0, a1, t0 and t1.
    bgez    a1, .Labs
    neg     a1, a1
    neg     a0, a0
.Labs:
    .macro  term pos
    slli    t0, a1, 31-\pos
    bgez    t0, 1f
    slli    t0, a0, \pos
    add     t1, t1, t0
1:
    .endm
    li      t1, 0
    srli    t0, a1, 8
    beqz    t0, .Lbyte
    .irp    bit,12,11,10,9,8
    term    \bit
    .endr
.Lbyte:
    srli    t0, a1, 4
    beqz    t0, .Lnibble
    .irp    bit,7,6,5,4
    term    \bit
    .endr
.Lnibble:
    .irp    bit,3,2,1
    term    \bit
    .endr
    andi    a1, a1, 1
    neg     a1, a1
    and     a0, a0, a1
    add     a0, a0, t1
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    lh      a4, 48(a1)
    mv      a2, a0
    mv      a3, a1
    slli    a4, a4, 12
    addi    a5, a1, 16
    mv      a7, ra
.Lneuron:
    lh      a0, 0(a3)
    mv      a1, a2
    jal     quiz_mul16
    lh      t2, 16(a3)
    srai    a0, a0, 12
    lui     t3, 4
    add     a0, a0, t2
    add     a0, a0, t3
    srli    t2, a0, 15
    bnez    t2, .Lclip
.Linterpolate:
    srli    t2, a0, 10
    slli    t2, t2, 1
    add     t2, t2, a5
    lh      a6, 34(t2)
    lh      t3, 36(t2)
    andi    a1, a0, 1023
    sub     a0, t3, a6
    jal     .Labs
    srai    a0, a0, 10
    add     a1, a6, a0
    lh      a0, 32(a3)
    addi    a3, a3, 2
    jal     quiz_mul16
    add     a4, a4, a0
    bne     a3, a5, .Lneuron
    srai    a0, a4, 12
    jr      a7
.Lclip:
    srai    a0, a0, 31
    not     a0, a0
    srli    a0, a0, 17
    j       .Linterpolate
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    beqz    a0, .Lbase
    addi    sp, sp, -16
    xor     t0, a0, a1
    sw      ra, 12(sp)
    sw      t0, 0(sp)
    addi    a0, a0, -1
    jal     quiz_dfs
    lw      t0, 0(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    add     a0, a0, t0
    ret
.Lbase:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
