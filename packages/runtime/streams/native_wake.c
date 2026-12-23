#define _GNU_SOURCE
#include <uv.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>

#define GANDR_STREAM_WAKE_SLOTS 64
#define GANDR_STREAM_WAKE_QUEUE 128

typedef struct {
    uv_timer_t timer;
    int used;
    int initialized;
    int closing;
    int64_t owner;
    int64_t generation;
} gandr_wake_slot;
typedef struct { int64_t owner, generation, now_ms; } gandr_wake_event;

static uv_loop_t *g_loop;
static gandr_wake_slot g_slots[GANDR_STREAM_WAKE_SLOTS];
static gandr_wake_event g_queue[GANDR_STREAM_WAKE_QUEUE];
static uint32_t g_head, g_count, g_overflow;

static gandr_wake_slot *find_slot(int64_t owner, int64_t generation) {
    for (int i = 0; i < GANDR_STREAM_WAKE_SLOTS; ++i)
        if (g_slots[i].used && g_slots[i].owner == owner && g_slots[i].generation == generation)
            return &g_slots[i];
    return NULL;
}
static gandr_wake_slot *free_slot(void) {
    for (int i = 0; i < GANDR_STREAM_WAKE_SLOTS; ++i)
        if (!g_slots[i].used && !g_slots[i].closing) return &g_slots[i];
    return NULL;
}
static void purge_events(int64_t owner, int64_t generation) {
    uint32_t kept = 0;
    for (uint32_t offset = 0; offset < g_count; ++offset) {
        uint32_t index = (g_head + offset) % GANDR_STREAM_WAKE_QUEUE;
        if (g_queue[index].owner == owner && g_queue[index].generation == generation) continue;
        g_queue[(g_head + kept) % GANDR_STREAM_WAKE_QUEUE] = g_queue[index]; ++kept;
    }
    g_count = kept;
}

static void wake_cb(uv_timer_t *timer) {
    gandr_wake_slot *slot = (gandr_wake_slot *)timer->data;
    if (!slot || !slot->used || g_count >= GANDR_STREAM_WAKE_QUEUE) { if (g_overflow < UINT32_MAX) ++g_overflow; return; }
    uint32_t index = (g_head + g_count) % GANDR_STREAM_WAKE_QUEUE;
    g_queue[index] = (gandr_wake_event){slot->owner, slot->generation, (int64_t)uv_now(g_loop)};
    ++g_count;
    uv_timer_stop(timer);
}

bool gandr_stream_wake_attach(void *loop) {
    if (g_loop && g_loop != (uv_loop_t *)loop) return false;
    g_loop = (uv_loop_t *)loop;
    return g_loop != NULL;
}

int64_t gandr_stream_wake_now(void) {
    if (!g_loop) return -1;
    uv_update_time(g_loop);
    return (int64_t)uv_now(g_loop);
}

bool gandr_stream_wake_arm(int64_t owner, int64_t generation, int64_t deadline_ms) {
    if (!g_loop || owner == 0 || generation <= 0 || deadline_ms < 0) return false;
    gandr_wake_slot *slot = find_slot(owner, generation);
    if (!slot) {
        slot = free_slot();
        if (slot && !slot->initialized) {
            if (uv_timer_init(g_loop, &slot->timer)) return false;
            slot->timer.data = slot; slot->initialized = 1;
        }
    }
    if (!slot) return false;
    slot->used = 1; slot->owner = owner; slot->generation = generation;
    int64_t now_ms = gandr_stream_wake_now();
    uint64_t delay = deadline_ms > now_ms ? (uint64_t)(deadline_ms - now_ms) : 0;
    return uv_timer_start(&slot->timer, wake_cb, delay, 0) == 0;
}

bool gandr_stream_wake_cancel(int64_t owner, int64_t generation) {
    gandr_wake_slot *slot = find_slot(owner, generation);
    purge_events(owner, generation);
    if (!slot) return true;
    uv_timer_stop(&slot->timer); slot->used = 0; slot->owner = 0; slot->generation = 0;
    return true;
}

bool gandr_stream_wake_take(int64_t *owner, int64_t *generation, int64_t *now_ms) {
    if (!owner || !generation || !now_ms || !g_count) return false;
    gandr_wake_event event = g_queue[g_head]; g_head = (g_head + 1) % GANDR_STREAM_WAKE_QUEUE; --g_count;
    *owner = event.owner; *generation = event.generation; *now_ms = event.now_ms; return true;
}

bool gandr_stream_wake_take_for(int64_t owner, int64_t generation, int64_t *now_ms) {
    if (!now_ms) return false;
    for (uint32_t offset = 0; offset < g_count; ++offset) {
        uint32_t index = (g_head + offset) % GANDR_STREAM_WAKE_QUEUE;
        if (g_queue[index].owner != owner || g_queue[index].generation != generation) continue;
        *now_ms = g_queue[index].now_ms;
        for (uint32_t move = offset; move + 1 < g_count; ++move) {
            uint32_t from = (g_head + move + 1) % GANDR_STREAM_WAKE_QUEUE;
            uint32_t to = (g_head + move) % GANDR_STREAM_WAKE_QUEUE;
            g_queue[to] = g_queue[from];
        }
        --g_count; return true;
    }
    return false;
}

uint32_t gandr_stream_wake_overflow(void) { return g_overflow; }
uint32_t gandr_stream_wake_debug_count(void) { return g_count; }

static void close_cb(uv_handle_t *handle) {
    gandr_wake_slot *slot = (gandr_wake_slot *)handle->data;
    if (slot) { slot->closing = 0; slot->used = 0; slot->initialized = 0; }
}

void gandr_stream_wake_close(void) {
    if (!g_loop) return;
    for (int i = 0; i < GANDR_STREAM_WAKE_SLOTS; ++i) {
        gandr_wake_slot *slot = &g_slots[i];
        if (!slot->initialized || slot->closing) continue;
        uv_timer_stop(&slot->timer); slot->used = 0; slot->closing = 1;
        uv_close((uv_handle_t *)&slot->timer, close_cb);
    }
    g_head = g_count = 0; g_loop = NULL;
}
