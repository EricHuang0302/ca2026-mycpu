// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.

    .text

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

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:
    lui     t5, %hi(.Lquarters)
    slli    a2, a0, 1
    srli    a3, a0, 7
    srli    a4, a0, 15
    srli    a5, a0, 23
    andi    a2, a2, 510
    andi    a3, a3, 510
    andi    a4, a4, 510
    andi    a5, a5, 510
    add     a2, a2, t5
    add     a3, a3, t5
    add     a4, a4, t5
    add     a5, a5, t5
    # Each byte of b contributes to one fewer diagonal modulo 2^32.
    .macro  next_byte
    slli    a0, a1, 1
    srli    a1, a1, 8
    andi    a0, a0, 510
    .endm
    .macro  pair base, plus, minus
    add     \plus, \base, a0
    sub     \minus, \base, a0
    .endm
    .macro  fetch_pairs regs:vararg
    .irp    reg,\regs
    lhu     \reg, %lo(.Lquarters)(\reg)
    .endr
    .endm

    next_byte
    pair    a2, a6, a7
    pair    a3, t4, t5
    pair    a4, t6, t2
    pair    a5, t3, a5
    fetch_pairs a6,a7,t4,t5,t6,t2,t3,a5
    sub     t0, a6, a7
    sub     t1, t4, t5
    sub     t2, t6, t2
    sub     t3, t3, a5
    beqz    a1, .Lsum

    next_byte
    pair    a2, a6, a7
    pair    a3, t4, t5
    pair    a4, t6, a4
    fetch_pairs a6,a7,t4,t5,t6,a4
    sub     a6, a6, a7
    sub     t4, t4, t5
    sub     t6, t6, a4
    add     t1, t1, a6
    add     t2, t2, t4
    add     t3, t3, t6
    beqz    a1, .Lsum

    next_byte
    pair    a2, a6, a7
    pair    a3, t4, t5
    fetch_pairs a6,a7,t4,t5
    sub     a6, a6, a7
    sub     t4, t4, t5
    add     t2, t2, a6
    add     t3, t3, t4
    beqz    a1, .Lsum

    slli    a0, a1, 1
    pair    a2, a6, a7
    fetch_pairs a6,a7
    sub     a6, a6, a7
    add     t3, t3, a6
.Lsum:
    slli    t1, t1, 8
    slli    t2, t2, 16
    slli    t3, t3, 24
    add     t0, t0, t1
    add     t2, t2, t3
    add     a0, t0, t2
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:
    # Adding 16383 for negative products rounds halfway cases away from zero.
    lui     t5, %hi(.Lquarters)
    product16 srai
    srai    t0, a0, 31
    lui     t2, 4
    add     a0, a0, t0
    add     a0, a0, t2
    srai    a0, a0, 15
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
