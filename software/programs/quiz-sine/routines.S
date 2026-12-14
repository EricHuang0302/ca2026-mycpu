// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    srli    t0, a0, 16
    li      t1, 32767
    andi    t0, t0, 1
    add     a0, a0, t1
    add     a0, a0, t0
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    srli    a1, a0, 11
    andi    a0, a0, 2047
    li      t0, 1024
    andi    a1, a1, 1
    bgeu    t0, a0, 1f
    neg     a0, a0
    andi    a0, a0, 2047
1:
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    # The smaller factor fits in 16 bits for any nonzero product.
    bgeu    a0, a1, 1f
    mv      t0, a1
    mv      a1, a0
    mv      a0, t0
1:
    .macro  partial pos
    slli    t0, a1, 31-\pos
    bgez    t0, 1f
    slli    t0, a0, \pos
    add     t1, t1, t0
1:
    .endm
    li      t1, 0
    srli    t0, a1, 8
    beqz    t0, .Llow
    .irp    bit,15,14,13,12,11,10,9,8
    partial \bit
    .endr
.Llow:
    srli    t0, a1, 4
    beqz    t0, .Llast
    .irp    bit,7,6,5,4
    partial \bit
    .endr
.Llast:
    .irp    bit,3,2,1,0
    partial \bit
    .endr
    srli    a0, t1, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    # With u = x << 5, u2 = x*x >> 5.
    mv      a1, a0
    mv      a2, a0
    li      t1, 0
    jal     t3, .Ltimes11
    srli    a1, t1, 5

    # C = (3 * (A - 32768) - A) / 2 = 2269, B = 20922.
    slli    t0, a1, 3
    add     t0, t0, a1
    slli    t2, t0, 8
    slli    t0, a1, 5
    sub     t2, t2, t0
    slli    t0, a1, 1
    add     t0, t0, a1
    sub     t2, t2, t0
    srli    t2, t2, 15
    li      a0, 20922
    sub     a0, a0, t2

    li      t1, 0
    .irp    bit,15,14,13,12,11
    partial \bit
    .endr
    jal     t3, .Ltimes11
    li      a0, 51421
    srli    t2, t1, 15
    mv      a1, a2
    sub     a0, a0, t2
    li      t1, 0
    jal     t3, .Ltimes11
    srli    a0, t1, 10
    ret

.Ltimes11:
    .irp    bit,10,9,8,7,6,5,4,3,2,1,0
    partial \bit
    .endr
    jr      t3
    .size quiz_sinq, .-quiz_sinq
