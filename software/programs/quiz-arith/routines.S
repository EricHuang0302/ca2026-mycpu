// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    # Each partial product is truncated to the register width.
    .macro  accumulate_bit pos
    slli    t0, a1, 31-\pos
    bgez    t0, 1f
    slli    t0, a0, \pos
    add     t1, t1, t0
1:
    .endm
    srli    t0, a1, 16
    li      t1, 0
    beqz    t0, .Lm16
    srli    t0, a1, 24
    beqz    t0, .Lm24
    .irp    bit,31,30,29,28,27,26,25,24
    accumulate_bit \bit
    .endr
.Lm24:
    .irp    bit,23,22,21,20,19,18,17,16
    accumulate_bit \bit
    .endr
.Lm16:
    srli    t0, a1, 8
    beqz    t0, .Lm8
    .irp    bit,15,14,13,12,11,10,9,8
    accumulate_bit \bit
    .endr
.Lm8:
    .irp    bit,7,6,5,4,3,2,1,0
    accumulate_bit \bit
    .endr
    mv      a0, t1
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    # Bit 15 contributes a negative weight.
    srai    t1, a1, 31
    and     t1, t1, a0
    slli    t1, t1, 15
    neg     t1, t1
    .irp    bit,14,13,12,11,10,9,8,7,6,5,4,3,2,1,0
    accumulate_bit \bit
    .endr
    srai    t0, t1, 31
    lui     t2, 4
    add     t1, t1, t0
    add     t1, t1, t2
    srai    a0, t1, 15
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    # Test the shifted dividend first so the divisor cannot overflow.
    .macro  quotient_bit pos
    srli    t0, a0, \pos
    bltu    t0, a1, 1f
    slli    t0, a1, \pos
    .if     \pos < 11
    ori     t1, t1, (1 << \pos)
    .else
    li      t2, (1 << \pos)
    or      t1, t1, t2
    .endif
    sub     a0, a0, t0
1:
    .endm
    srli    t0, a0, 16
    li      t1, 0
    bltu    t0, a1, .Ldiv16
    srli    t0, a0, 24
    bltu    t0, a1, .Ldiv24
    .irp    bit,31,30,29,28,27,26,25,24
    quotient_bit \bit
    .endr
.Ldiv24:
    .irp    bit,23,22,21,20,19,18,17,16
    quotient_bit \bit
    .endr
.Ldiv16:
    srli    t0, a0, 8
    bltu    t0, a1, .Ldiv8
    .irp    bit,15,14,13,12,11,10,9,8
    quotient_bit \bit
    .endr
.Ldiv8:
    .irp    bit,7,6,5,4,3,2,1,0
    quotient_bit \bit
    .endr
    mv      a1, a0
    mv      a0, t1
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    mv      a1, a0
    li      a0, 0
    # One root bit consumes two bits of the radicand.
    .irp    bit,30,28,26,24,22,20,18,16,14,12,10,8,6,4,2,0
    .if     (\bit % 8) == 6
    srli    t0, a1, (\bit - 6)
    or      t0, t0, a0
    beqz    t0, 2f
    .endif
    .if     \bit >= 12
    lui     t1, (1 << (\bit - 12))
    or      t0, a0, t1
    .else
    ori     t0, a0, (1 << \bit)
    .endif
    srli    a0, a0, 1
    bltu    a1, t0, 1f
    sub     a1, a1, t0
    .if     \bit >= 12
    or      a0, a0, t1
    .else
    ori     a0, a0, (1 << \bit)
    .endif
1:
    .if     (\bit % 8) == 0
2:
    .endif
    .endr
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    slt     t0, a0, a1
    xor     t1, a0, a1
    neg     t0, t0
    and     t0, t0, t1
    xor     a0, a1, t0
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    srli    t0, a0, 16
    li      t1, 24
    beqz    t0, 1f
    mv      a0, t0
    li      t1, 8
1:
    srli    t0, a0, 8
    beqz    t0, 2f
    mv      a0, t0
    addi    t1, t1, -8
2:
    lui     t0, %hi(.Lbyte_clz)
    add     t0, t0, a0
    lbu     a0, %lo(.Lbyte_clz)(t0)
    add     a0, a0, t1
    ret
    .size quiz_clz5, .-quiz_clz5

    .section .rodata
.Lbyte_clz:
    .byte   8
    .irp    count,7,6,5,4,3,2,1,0
    .fill   1 << (7 - \count), 1, \count
    .endr
