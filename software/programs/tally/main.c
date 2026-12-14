// SPDX-License-Identifier: MIT
// T3 Q3. Compare two adjacent positions of the final counter freeze.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define ZICSR_ON ".option push\n.option arch, +zicsr\n"
#define ZICSR_OFF "\n.option pop"
#define MASK 0x7fdu
#define WRITE(csr, value)                                   \
    __asm__ volatile(ZICSR_ON "csrw " #csr ", %0" ZICSR_OFF \
                     :                                      \
                     : "r"(value)                           \
                     : "memory")
#define READ(csr, dst)                                   \
    __asm__ volatile(ZICSR_ON "csrr %0, " #csr ZICSR_OFF \
                     : "=r"(dst)                         \
                     :                                   \
                     : "memory")
#define EVENT(n, id)                 \
    do {                             \
        WRITE(mhpmevent##n, id);     \
        WRITE(mhpmcounter##n##h, 0); \
        WRITE(mhpmcounter##n, 0);    \
    } while (0)

static volatile uint32_t input = 100003;

__attribute__((noinline)) static uint32_t sum_fractions(uint32_t x)
{
    uint32_t sum = 0;
    for (uint32_t n = 3; n < 20; ++n)
        sum += x / n;
    return sum;
}

static void prepare(void)
{
    WRITE(mcountinhibit, MASK);
    EVENT(3, HPM_EVENT_DIVIDER_BUSY);
    EVENT(4, HPM_EVENT_TAKEN_BRANCH);
    EVENT(5, HPM_EVENT_TRAP_TAKEN);
    EVENT(6, HPM_EVENT_LOAD_USE_STALL);
    EVENT(7, HPM_EVENT_FLUSH_BUBBLE);
    EVENT(8, HPM_EVENT_INSTRUCTION_WAIT);
    EVENT(9, HPM_EVENT_DATA_WAIT);
    EVENT(10, HPM_EVENT_OTHER);
    WRITE(mcycleh, 0);
    WRITE(mcycle, 0);
    WRITE(minstreth, 0);
    WRITE(minstret, 0);
}

int main(void)
{
    uint32_t cycles, retired, events[8];

    prepare();
    WRITE(mcountinhibit, 0);
    uint32_t sum = sum_fractions(input);

    __asm__ volatile(ZICSR_ON
#ifdef LATE_FREEZE
                     "nop\n\tcsrw mcountinhibit, %0"
#else
                     "csrw mcountinhibit, %0\n\tnop"
#endif
                     ZICSR_OFF
                     :
                     : "r"(MASK), "r"(sum)
                     : "memory");

    READ(mcycle, cycles);
    READ(minstret, retired);
    READ(mhpmcounter3, events[0]);
    READ(mhpmcounter4, events[1]);
    READ(mhpmcounter5, events[2]);
    READ(mhpmcounter6, events[3]);
    READ(mhpmcounter7, events[4]);
    READ(mhpmcounter8, events[5]);
    READ(mhpmcounter9, events[6]);
    READ(mhpmcounter10, events[7]);
    WRITE(mcountinhibit, 0);

    uint32_t waits = events[0];
    for (int i = 3; i < 8; ++i)
        waits += events[i];

    printf("sum: %u\n", (unsigned) sum);
    printf("perf: mcycle %u minstret %u\n", (unsigned) cycles,
           (unsigned) retired);
    for (int i = 0; i < 8; ++i)
        printf("perf: event %d %u\n", i + 1, (unsigned) events[i]);
    int ok = cycles - retired == waits;
    printf("partition: %s\n", ok ? "pass" : "fail");
    return ok ? 0 : 1;
}
