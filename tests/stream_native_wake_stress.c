#define _GNU_SOURCE
#include <uv.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern bool gandr_stream_wake_attach(void *loop);
extern int64_t gandr_stream_wake_now(void);
extern bool gandr_stream_wake_arm(int64_t owner, int64_t generation, int64_t deadline_ms);
extern bool gandr_stream_wake_cancel(int64_t owner, int64_t generation);
extern bool gandr_stream_wake_take(int64_t *owner, int64_t *generation, int64_t *now_ms);
extern bool gandr_stream_wake_take_for(int64_t owner, int64_t generation, int64_t *now_ms);
extern uint32_t gandr_stream_wake_overflow(void);
extern uint32_t gandr_stream_wake_debug_count(void);
extern void gandr_stream_wake_close(void);

static int checks;
static void check(bool ok, const char *what) {
    ++checks;
    if (!ok) {
        fprintf(stderr, "FAIL %s\n", what);
        exit(1);
    }
}

static void drain(uv_loop_t *loop) {
    while (uv_run(loop, UV_RUN_NOWAIT)) {}
}

static void drain_events(void) {
    int64_t owner, generation, now;
    while (gandr_stream_wake_take(&owner, &generation, &now)) {}
}

static void test_churn_and_capacity(uv_loop_t *loop) {
    int64_t now = gandr_stream_wake_now();
    for (int i = 0; i < 240; ++i) {
        int64_t owner = 1000 + i;
        check(gandr_stream_wake_arm(owner, 1, now + 100000), "arm churn slot");
        check(gandr_stream_wake_cancel(owner, 1), "cancel churn slot");
    }
    check(gandr_stream_wake_debug_count() == 0, "cancel purges churn events");

    for (int i = 0; i < 64; ++i)
        check(gandr_stream_wake_arm(2000 + i, 1, now + 100000), "fill timer table");
    check(!gandr_stream_wake_arm(2064, 1, now + 100000), "timer table capacity failure");
    for (int i = 0; i < 64; ++i)
        check(gandr_stream_wake_cancel(2000 + i, 1), "release timer table slot");
}

static void test_two_owners(uv_loop_t *loop) {
    int64_t start = gandr_stream_wake_now();
    check(gandr_stream_wake_arm(3001, 7, start), "arm first owner");
    check(gandr_stream_wake_arm(3002, 9, start + 5), "arm second owner");
    uv_run(loop, UV_RUN_ONCE);
    int64_t owner = 0, generation = 0, event_now = 0;
    check(gandr_stream_wake_take(&owner, &generation, &event_now), "take first owner event");
    check(owner == 3001 && generation == 7, "first owner not stolen");
    check(!gandr_stream_wake_take_for(3002, 9, &event_now), "not-ready owner remains pending");
    uv_run(loop, UV_RUN_ONCE);
    check(gandr_stream_wake_take_for(3002, 9, &event_now), "take second owner event");
    check(!gandr_stream_wake_take_for(3001, 7, &event_now), "consumed owner is gone");
    check(gandr_stream_wake_cancel(3001, 7), "release first owner slot");
    check(gandr_stream_wake_cancel(3002, 9), "release second owner slot");
}

static void test_stale_and_overflow(uv_loop_t *loop) {
    for (int i = 0; i < 160; ++i) {
        int64_t owner = 4000 + (i % 8);
        int64_t generation = 100 + i;
        int64_t now = gandr_stream_wake_now();
        check(gandr_stream_wake_arm(owner, generation, now), "arm stale-cycle timer");
        check(gandr_stream_wake_cancel(owner, generation), "cancel queued-before-loop timer");
        check(gandr_stream_wake_debug_count() == 0, "cancel purges queued-before-loop event");
        check(!gandr_stream_wake_take_for(owner, generation, &now), "purged event is not delivered");
        now = gandr_stream_wake_now();
        check(gandr_stream_wake_arm(owner, generation, now), "arm stale-cycle delivery timer");
        uv_run(loop, UV_RUN_ONCE);
        int64_t event_now = 0;
        check(gandr_stream_wake_cancel(owner, generation), "cancel current generation");
        check(gandr_stream_wake_debug_count() == 0, "cancel purges queued generation");
        check(!gandr_stream_wake_take_for(owner, generation - 1, &event_now), "reject stale generation");
    }

    int64_t now = gandr_stream_wake_now();
    for (int i = 0; i < 64; ++i)
        check(gandr_stream_wake_arm(5000 + i, 1, now), "arm queue batch one");
    uv_run(loop, UV_RUN_ONCE);
    for (int i = 0; i < 64; ++i)
        check(gandr_stream_wake_arm(5000 + i, 1, gandr_stream_wake_now()), "rearm queue batch two");
    uv_run(loop, UV_RUN_ONCE);
    for (int i = 0; i < 64; ++i)
        check(gandr_stream_wake_arm(5000 + i, 1, gandr_stream_wake_now()), "rearm queue batch three");
    uv_run(loop, UV_RUN_ONCE);
    check(gandr_stream_wake_debug_count() == 128, "wake queue reaches bounded capacity");
    check(gandr_stream_wake_overflow() >= 64, "wake queue overflow is observable");
    drain_events();
    for (int i = 0; i < 64; ++i) check(gandr_stream_wake_cancel(5000 + i, 1), "cancel overflow timer");
}

static void test_delay_clock(uv_loop_t *loop) {
    int64_t before_pause = gandr_stream_wake_now();
    uv_sleep(10);
    int64_t start = gandr_stream_wake_now();
    check(start >= before_pause + 8, "host clock refreshes without pumping the loop");
    check(gandr_stream_wake_arm(6001, 1, start + 25), "arm elapsed delay");
    uv_run(loop, UV_RUN_ONCE);
    int64_t owner = 0, generation = 0, fired = 0;
    check(gandr_stream_wake_take(&owner, &generation, &fired), "take elapsed delay");
    check(owner == 6001 && generation == 1 && fired >= start + 20, "elapsed delay uses monotonic clock");
    check(gandr_stream_wake_cancel(6001, 1), "cancel elapsed timer");
}

#ifdef GANDR_STREAM_WAKE_STRESS_MAIN
int main(void) {
    uv_loop_t loop;
    check(uv_loop_init(&loop) == 0, "initialize libuv loop");
    check(gandr_stream_wake_attach(&loop), "attach first loop");
    test_churn_and_capacity(&loop);
    test_two_owners(&loop);
    test_stale_and_overflow(&loop);
    test_delay_clock(&loop);
    gandr_stream_wake_close();
    gandr_stream_wake_close();
    drain(&loop);
    check(uv_loop_close(&loop) == 0, "close first loop without handles");

    uv_loop_t second;
    check(uv_loop_init(&second) == 0, "initialize reattached loop");
    check(gandr_stream_wake_attach(&second), "reattach after close");
    int64_t now = gandr_stream_wake_now();
    check(gandr_stream_wake_arm(7001, 1, now), "arm reattached loop");
    uv_run(&second, UV_RUN_ONCE);
    int64_t owner = 0, generation = 0, event_now = 0;
    check(gandr_stream_wake_take(&owner, &generation, &event_now) && owner == 7001, "reattached event");
    gandr_stream_wake_close();
    gandr_stream_wake_close();
    drain(&second);
    check(uv_loop_close(&second) == 0, "close reattached loop without handles");
    printf("PASS native wake stress checks=%d overflow=%u\n", checks, gandr_stream_wake_overflow());
    return 0;
}
#endif
