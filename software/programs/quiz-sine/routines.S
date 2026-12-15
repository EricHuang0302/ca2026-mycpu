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

    # Byte offsets are doubled. Each load adds the low part of the table address.
    .macro  product16 high
    slli    a2, a0, 1
    slli    a3, a1, 1
    \high   a4, a0, 8
    \high   a5, a1, 8
    andi    a2, a2, 510
    andi    a3, a3, 510
    slli    a4, a4, 1
    slli    a5, a5, 1
    add     a2, a2, t5
    add     a4, a4, t5
    add     t0, a2, a3
    sub     t1, a2, a3
    add     t2, a4, a5
    sub     t3, a4, a5
    add     a0, a2, a5
    sub     a1, a2, a5
    add     a6, a4, a3
    sub     a7, a4, a3
    .irp    reg,t0,t1,t2,t3,a0,a1,a6,a7
    lhu     \reg, %lo(.Lquarters)(\reg)
    .endr
    sub     t2, t2, t3
    sub     t0, t0, t1
    sub     a0, a0, a1
    sub     a6, a6, a7
    slli    t2, t2, 16
    add     a0, a0, a6
    add     t0, t0, t2
    slli    a0, a0, 8
    add     a0, t0, a0
    .endm

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:
    or      t0, a0, a1
    lui     t5, %hi(.Lquarters)
    srli    t0, t0, 16
    srli    a4, a0, 8
    bnez    t0, .Lwide
    beqz    a4, .Lbyte
    product16 srli
    srli    a0, a0, 15
    ret
.Lbyte:
    # One byte times two bytes needs only two partial products.
    slli    a2, a0, 1
    slli    a3, a1, 1
    srli    a5, a1, 8
    add     a2, a2, t5
    andi    a3, a3, 510
    slli    a5, a5, 1
    add     t0, a2, a3
    sub     t1, a2, a3
    add     t2, a2, a5
    sub     t3, a2, a5
    .irp    reg,t0,t1,t2,t3
    lhu     \reg, %lo(.Lquarters)(\reg)
    .endr
    sub     t2, t2, t3
    sub     t0, t0, t1
    slli    t2, t2, 8
    add     a0, t0, t2
    srli    a0, a0, 15
    ret
.Lwide:
    # A factor may exceed 16 bits when the product fits in 32.
    li      t0, 0
1:
    andi    t1, a1, 1
    srli    a1, a1, 1
    beqz    t1, 2f
    add     t0, t0, a0
2:
    slli    a0, a0, 1
    bnez    a1, 1b
    srli    a0, t0, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:
    # u2 = x*x >> 5. Keep the original x in t6.
    lui     t5, %hi(.Lquarters)
    mv      t6, a0
    mv      a1, a0
    product16 srli
    srli    a1, a0, 5
    # A = 51421, C = A - 3*32768/2, B = A + C - 32768.
    # C = 2048 + 256 - 32 - 2 - 1.
    slli    t0, a1, 11
    slli    t1, a1, 8
    slli    t2, a1, 5
    slli    t3, a1, 1
    add     t0, t0, t1
    add     t2, t2, a1
    sub     t0, t0, t3
    sub     t0, t0, t2
    srli    t0, t0, 15
    li      a0, 20922
    sub     a0, a0, t0
    product16 srli
    srli    t0, a0, 15
    li      a0, 51421
    mv      a1, t6
    sub     a0, a0, t0
    product16 srli
    srli    a0, a0, 10
    ret
    .size quiz_sinq, .-quiz_sinq

    .section .rodata
    .balign 4
    # floor((x+y)^2/4) - floor((x-y)^2/4) = x*y for byte pairs.
    .set    idx, -384
    .rept   384
    .half   (idx * idx) / 4
    .set    idx, idx + 1
    .endr
.Lquarters:
    .rept   511
    .half   (idx * idx) / 4
    .set    idx, idx + 1
    .endr
