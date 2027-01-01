---
title: "How async requests start / Gandr"
description: "Follow independent requests from GSX through generated Goose and the task event loop, before rendering."
eyebrow: "CONCEPTS"
---

# How async requests start

A component can start its async work before its result is ready to render. Independent parent and child requests start together.

## Watch requests and rendering separately

The rounded rectangles represent work, without component names or code. Dots travel to the right when requests start and return when results arrive. A spinner means an item is waiting; green means it is ready. The purple cursor shows the renderer moving through the items.

<!-- gandr:example {"ref":"AsyncIllustrationPlayer","kind":"illustration"} -->
```text
Start independent work -> render ready nodes
Pending node after shared wait -> emit a slot, continue
Result arrives -> fill its slot
```
<!-- /gandr:example -->

Play the timeline or use Step. Independent requests leave together. A child waiting for its parent's result becomes ready as soon as that result arrives, without waiting for another rendering visit.

**Stream as ready** is selected initially. Available static HTML is sent during
the first traversal, while requests are still pending. At a pending region, the
renderer can wait until the shared deadline. Once that expires, it emits a slot
and continues; a ready sibling further down the tree may therefore wait behind
that earlier region until the deadline. After the initial traversal, ready
deferred regions send patches for their slots. A result that arrives during the
traversal is retained until that patch phase. The lower panels summarize sent
regions and the resulting page using the same simple shapes.
Dashed blocks labeled **Placeholder** are empty slots, not completed results.
The **Static HTML** block can be sent before the async work is ready.

**Wait for all** is a buffered comparison: requests still overlap, but the
completed result is rendered only after all dependencies are ready. Starting
requests early and streaming HTML are separate choices. The supported streaming
profile supplies progressive HTML; ordinary buffered async routes do not
automatically become streaming routes.

This is a slowed teaching simulation, not a recording or performance measurement. The [streaming example](../building/streaming.md) runs the current bounded static implementation. General streaming UI boundaries and dynamic children remain outside that prototype.

## Inspect the real compiled example

The source-backed example below shows the actual component code behind a separate verified trace. A parent, two Metric instances and a Profile each call loadPair, which starts two independent numeric-adapter requests. Those eight calls are the actual verified compiler/runtime trace; the illustration above is an abstract deterministic simulation, not a recording of real HTTP traffic.

The trace's numbers are test inputs and arithmetic results. For example, adapter keys 3 and 4 return the integers 3 and 4; loadPair doubles their sum to 14. That 14 is a test result, not a request identifier, HTTP status or unexplained user record.

Open src/App.gsx below for the component code and src/Requests.gsx for loadPair. The generated files are actual Goose emitted by Gandr's compiler during this site's build. They are not a handwritten illustration of what a compiler might do. The displayed trace comes from executing that generated program natively. The browser Wasm is compiled from the same generated modules.

<!-- gandr:example {"ref":"ExampleAsyncDispatchPlayer"} -->

**`src/App.gsx`**

```gsx
fn Metric(input: i64) {
    signal metric = loadPair(input);
    return (
        <section>
            <h2>Nested metric</h2>
            <p>Metric: {metric}</p>
        </section>
    );
}

fn Profile(input: i64) {
    signal profile = loadPair(input);
    return (
        <section>
            <h2>Nested profile</h2>
            <p>Profile: {profile}</p>
        </section>
    );
}

fn App() {
    signal input = 3;
    signal summary = loadPair(input);
    return (
        <main>
            <h1>Async parent and child</h1>
            <p>Summary: {summary}</p>
            <Metric input={input + 10} />
            <Metric input={input + 20} />
            <Profile input={input + 30} />
            <button onClick={() => input++}>Next input</button>
        </main>
    );
}
```


**`src/Requests.gsx`**

```gsx
// Canonical async request pipeline for the compilation comparison.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return (first + second) * 2;
}

async fn App(id: i64) -> i64 {
    return loadPair(id);
}
```


**`src/sequential.js`**

```javascript
// A sequential JavaScript version: the second request starts after the first.
export async function loadPair(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = await fetchNumber(id + 1);
  return (first + second) * 2;
}
```


**`src/parallel.js`**

```javascript
// The concurrent JavaScript version: both independent requests start together.
export async function loadPair(id, fetchNumber) {
  const [first, second] = await Promise.all([
    fetchNumber(id),
    fetchNumber(id + 1),
  ]);
  return (first + second) * 2;
}
```


**`src/signal-capabilities.goose`**

```goose
namespace async_signal_model_support;
import std;
import async_tasks;
fn request(name: const u8[:], argument: i64) -> async_tasks::Request {
    var path: u8[>..] = []; format(path, "/compiled-async/input/", argument);
    return async_tasks::request(1, path, argument);
}
```


**`generated/async_parent_child_model.goose`**

```goose
// Generated by packages/compiler/gsxc.goose. Do not edit.
namespace async_parent_child_model;
import std;
import async_tasks.async_values;
namespace av=async_values;
import async_parent_child_model_tasks;
namespace gsx_async_functions=async_parent_child_model_tasks;
const READY:u64=31;
fn static_event_generation() -> i64 { return 1; }
const CLIENT_SUPPORTED: bool = true;
const SCHEMA: u64 = 0xf1bd8350f3050df2;
struct State {
    magic: u32 = 0x47535831, version: u32 = 1, schema: u64 = SCHEMA, active: i64 = 1,
    ready:u64=0,
    v0: i64 = 0,
    v1: i64 = 0,
    v2: i64 = 0,
    v3: i64 = 0,
    v4: i64 = 0,
}
struct InitialResult { state: State, ok: bool = true }
struct Writes {
    mask: u64 = 0,
    leaf_dirty: u64 = 0,
    refresh_mask: u64 = 0,
    enabled:u64=READY,
    p0: i64 = 0,
}
fn selected_bounds_source_field_0(s: const State&, q: const Writes&, next: const i64&) -> bool { return true; }
fn selected_bounds_index_field_0(s: const State&, q: const Writes&, next: i64) -> bool { return true; }
fn selected_bounds_reject(s:State&) {}
fn initial() -> State {
    var s = State {};
    if (s.ready & 0)==0 { s.v0=3; s.ready|=1; }
    return s;
}
fn valid(s: const State&) -> bool {
    return s.magic == 0x47535831 && s.version == 1 && s.schema == SCHEMA && s.active == 1 && s.ready==READY;
}
fn try_initial() -> InitialResult { return InitialResult { state: initial(), ok: true }; }
var preview_invalid:bool=false;
fn stage_projected<Flush>(s: State&, q: Writes&, event: i32, latest: const State&, generation: i64 = 0, checked: i32 = -1, input:const u8[:]=[], text_input:bool=false) -> u64 {
    if s.active == 0 || checked < -1 || checked > 1 { return 0; }
    preview_invalid=false;
    var published: u64 = 0;
    if event == 0 {
        if checked >= 0 || text_input { return 0; }
        let before_event = q;
        {
            let next: i64 = (((if (q.mask & 1) != 0 { q.p0 } else { s.v0 })) + (1));
            if preview_invalid { q = before_event; preview_invalid=false; return published; }
            q.p0 = next;
            if next != s.v0 { q.mask |= 1; }
            else { q.mask &= ~(1 as u64); }
        }
        return published | q.mask;
    }
    return 0;
}
fn stage<Flush>(s: State&, q: Writes&, event: i32, generation: i64 = 0, checked: i32 = -1, input:const u8[:]=[], text_input:bool=false) -> u64 {
    return stage_projected(s,q,event,s,generation,checked,input,text_input,Flush);
}
fn commit(s: State&, q: Writes&, enabled:u64=READY) -> u64 {
    if s.active == 0 { q.mask = 0; q.leaf_dirty = 0; return 0; }
    q.leaf_dirty = 0;
    var dirty: u64 = 0;
    if (q.mask & 1) != 0 && s.v0 != q.p0 { s.v0 = q.p0; dirty |= 1; }
    q.mask = 0; return settle(s, dirty, enabled & q.enabled);
}
fn apply(s: State&, event: i32) -> u64 {
    var q = Writes {};
    let published = stage(s, q, event, commit);
    return published | commit(s, q);
}
fn project(s: const State&, q: const Writes&, enabled:u64=READY) -> State {
    var result = s; var pending = q; commit(result, pending, enabled); return result;
}
fn settle(s: State&, var dirty: u64, enabled:u64=READY) -> u64 {
    if (enabled & 2)!=0 {
    if (dirty & 1)!=0 { s.ready &= ~(2 as u64); dirty|=2; }
    }
    if (enabled & 4)!=0 {
    if (dirty & 1)!=0 { s.ready &= ~(4 as u64); dirty|=4; }
    }
    if (enabled & 8)!=0 {
    if (dirty & 1)!=0 { s.ready &= ~(8 as u64); dirty|=8; }
    }
    if (enabled & 16)!=0 {
    if (dirty & 1)!=0 { s.ready &= ~(16 as u64); dirty|=16; }
    }
    return dirty;
}
fn read(s: const State&, index: i32) -> i64 {
    if index == 0 { return s.v0; }
    if index == 1 { return s.v1; }
    if index == 2 { return s.v2; }
    if index == 3 { return s.v3; }
    if index == 4 { return s.v4; }
    return 0;
}
fn preview_state(latest:const State&,q:const Writes&) -> State { var result=project(latest,q);
    if (latest.ready & 2)!=0 { result.v1=latest.v1; result.ready|=2; }
    if (latest.ready & 4)!=0 { result.v2=latest.v2; result.ready|=4; }
    if (latest.ready & 8)!=0 { result.v3=latest.v3; result.ready|=8; }
    if (latest.ready & 16)!=0 { result.v4=latest.v4; result.ready|=16; }
    return result; }
fn escaped(out: u8[>..]&, text: const u8[:]) {
    var start:i64=0; var i:i64=0;
    while i < text.len {
        let c=text[i];
        if c==0 || c==13 || c==38 || c==60 || c==62 || c==34 {
            if i>start { out.append(text[start..i]); }
            if c==0 { out.append("�"); }
            else if c==13 { out.append("&#13;"); }
            else if c==38 { out.append("&amp;"); }
            else if c==60 { out.append("&lt;"); }
            else if c==62 { out.append("&gt;"); }
            else { out.append("&quot;"); }
            i++; start=i;
        } else { i++; }
    }
    if start<text.len { out.append(text[start..]); }
}
fn html(out: u8[>..]&, s: const State&) {
    let include_nested = true;    assert(valid(s));

    out.append("<main data-gs-node=\"0\"><h1 data-gs-node=\"1\">Async parent and child</h1><p data-gs-node=\"2\">Summary: <span data-gs-text=\"0\">");
    format(out, s.v1);
    out.append("</span></p><section data-gs-node=\"3\"><h2 data-gs-node=\"4\">Nested metric</h2><p data-gs-node=\"5\">Metric: <span data-gs-text=\"1\">");
    format(out, s.v2);
    out.append("</span></p></section><section data-gs-node=\"6\"><h2 data-gs-node=\"7\">Nested metric</h2><p data-gs-node=\"8\">Metric: <span data-gs-text=\"2\">");
    format(out, s.v3);
    out.append("</span></p></section><section data-gs-node=\"9\"><h2 data-gs-node=\"10\">Nested profile</h2><p data-gs-node=\"11\">Profile: <span data-gs-text=\"3\">");
    format(out, s.v4);
    out.append("</span></p></section><button data-gs-node=\"12\" data-gs-click=\"0\">Next input</button></main>");
}
fn head(out:u8[>..]&) { out.append(""); }
```


**`generated/async_parent_child_model_owner.goose`**

```goose
namespace async_parent_child_model_owner;
import std;
import async_parent_child_model;
import async_parent_child_model_tasks;
import async_tasks from "../../../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_tasks.async_values;
import async_tasks.component_scopes;
import async_tasks.failure_scopes;
namespace failures=failure_scopes;
namespace av=async_values; namespace life=component_scopes; namespace q=async_tasks; namespace frames=async_frames;
namespace model=async_parent_child_model; namespace tasks=async_parent_child_model_tasks; namespace gsx_async_functions=async_parent_child_model_tasks;
const JOBS:i64=4;
const INSTANCES:i64=4;
const HAS_INLINE_FLUSH:bool=false;
const COMPUTATIONS:u64=30;
struct Job { phase:i32=0, program:tasks::Program, failure:failures::State=failures::State{}, waiting:bool=false, waiting_owner:i64=0 }
struct Owner {
    published:model::State, current:model::State, writes:model::Writes, jobs:Job[JOBS],
    children:life::Tree, lanes:u64[63]=[0;63], failed:u64=0, forced:u64=0,
    status:i32=q::PENDING, failure_status:i32=q::FAILED, error:q::Error=q::Error{}, has_view:bool=false, closed:bool=false,
    now:i64=0, dirty:u64=0, mount_error:u64=0, mount_failed:bool=false, flush_boundary:bool=false,    error_latched:bool=false,
}
fn empty() -> Owner {
    let job=Job{program:tasks::empty()}; let state=model::State{};
    Owner{published:state,current:state,writes:model::Writes{},jobs:[job;JOBS],children:life::empty()}
}
fn instance_fields(index:i32) -> u64 {    if index==0 { return 3; }
    if index==1 { return 4; }
    if index==2 { return 8; }
    if index==3 { return 16; }
    return 0;
}
fn event_instance(index:i32) -> i32 {
    if index==0 { return 0; }
    return -1;
}
fn live_fields(m:const Owner&) -> u64 { var mask:u64=0; for i in INSTANCES { if life::live(m.children,i as i32) { mask|=instance_fields(i as i32); } } return mask; }
fn impact(var mask:u64) -> u64 { for pass in 63 { let before=mask;
    if (mask & 1)!=0 { mask|=2; }
    if (mask & 1)!=0 { mask|=4; }
    if (mask & 1)!=0 { mask|=8; }
    if (mask & 1)!=0 { mask|=16; }
    if mask==before { break; } } return mask;
}
fn copy_fields(dst:model::State&,src:const model::State&,mask:u64) {
    if (mask & 1)!=0 { dst.v0=src.v0; }
    if (mask & 2)!=0 { dst.v1=src.v1; }
    if (mask & 4)!=0 { dst.v2=src.v2; }
    if (mask & 8)!=0 { dst.v3=src.v3; }
    if (mask & 16)!=0 { dst.v4=src.v4; }
    dst.ready=(dst.ready & ~mask)|(src.ready & mask);
}
fn queued_matches_mask(m:const Owner&,s:const model::State&,mask:u64) -> bool {
    if (mask & 1)!=0 && s.v0 != (if (m.writes.mask & 1)!=0 { m.writes.p0 } else { m.published.v0 }) { return false; }
    return true;
}
fn queued_matches(m:const Owner&,s:const model::State&) -> bool { queued_matches_mask(m,s,live_fields(m)) }
fn differences(a:const model::State&,b:const model::State&) -> u64 { var mask:u64=0;
    if a.v0!=b.v0 { mask|=1; }
    if a.v1!=b.v1 { mask|=2; }
    if a.v2!=b.v2 { mask|=4; }
    if a.v3!=b.v3 { mask|=8; }
    if a.v4!=b.v4 { mask|=16; }
    return mask;
}
fn source_differences(a:const model::State&,b:const model::State&) -> u64 { var mask:u64=0;
    if a.v0!=b.v0 { mask|=1; }
    return mask;
}
fn retire_mask(m:Owner&,mask:u64) {
    if (mask & 2)!=0 && m.jobs[0].phase==1 { cancel_failure(m,0); tasks::dispose(m.jobs[0].program); m.jobs[0].phase=2; m.jobs[0].waiting=false; m.jobs[0].waiting_owner=0; }
    if (mask & 4)!=0 && m.jobs[1].phase==1 { cancel_failure(m,1); tasks::dispose(m.jobs[1].program); m.jobs[1].phase=2; m.jobs[1].waiting=false; m.jobs[1].waiting_owner=0; }
    if (mask & 8)!=0 && m.jobs[2].phase==1 { cancel_failure(m,2); tasks::dispose(m.jobs[2].program); m.jobs[2].phase=2; m.jobs[2].waiting=false; m.jobs[2].waiting_owner=0; }
    if (mask & 16)!=0 && m.jobs[3].phase==1 { cancel_failure(m,3); tasks::dispose(m.jobs[3].program); m.jobs[3].phase=2; m.jobs[3].waiting=false; m.jobs[3].waiting_owner=0; }
}
fn retire(m:Owner&) { retire_mask(m,model::READY); }
fn join_lane(m:Owner&,var mask:u64,structural_mask:u64=0) -> u64 {
    mask=(mask & live_fields(m)) | structural_mask; if mask==0 { return 0; }
    for pass in 63 {
        let before=mask;
        for i in 63 { if (m.lanes[i] & mask)!=0 { mask|=m.lanes[i]; m.lanes[i]=0; } }
        if mask==before { break; }
    }
    for i in 63 { if m.lanes[i]==0 { m.lanes[i]=mask; return mask; } }
    assert(false); return 0;
}
fn invalidate(m:Owner&,mask:u64) {
    error_invalidate(m,mask); retire_mask(m,mask); prepare_failures(m,mask); m.current.ready &= ~(mask & COMPUTATIONS);
}
fn update_status(m:Owner&) {
    if m.closed { m.status=q::CANCELLED; return; }
    if m.mount_failed { m.status=q::FAILED; return; }
    if m.failed!=0 { m.status=m.failure_status; return; }
    for mask in m.lanes { if mask!=0 { m.status=q::PENDING; return; } }
    m.status=q::SUCCEEDED; m.error=q::Error{};
}
fn fail(m:Owner&,field:u64,error:q::Error,status:i32=q::FAILED) {
    if handle_error(m,field,error,status) { return; }
    var mask=field;
    for lane in m.lanes { if (lane & field)!=0 { mask|=lane; } }
    m.failed|=field; m.error=error; m.failure_status=status; retire_mask(m,mask);
}
fn blocked(m:const Owner&) -> u64 {
    var mask:u64=error_mask(m); for lane in m.lanes { if (lane & (m.failed & ~error_mask(m)))!=0 { mask|=lane; } } return mask;
}
fn publish_ready(m:Owner&) -> bool {
    if m.mount_failed { return false; }
    var changed=false;
    for i in 63 {
        let pending=m.lanes[i];
        var mask=pending;        mask=error_publish_mask(m,pending,mask);        if mask==0 || ((m.failed & ~error_mask(m)) & pending)!=0 || ((m.current.ready | error_mask(m)) & mask)!=mask ||
            (m.writes.refresh_mask & mask)!=0 || !queued_matches_mask(m,m.current,mask) { continue; }
        m.dirty|=if m.has_view { differences(m.published,m.current) & mask } else { mask };
        publish_error(m,mask);
        copy_fields(m.published,m.current,mask); m.writes.mask &= ~mask;
        m.forced &= ~mask; m.lanes[i] &= ~mask; changed=true;
    }    if !m.has_view && m.published.ready==model::READY { m.has_view=true; }
    for i in INSTANCES {
        let fields=instance_fields(i as i32);
        if life::live(m.children,i as i32) && (m.published.ready & fields)==fields {
            life::initial_done(m.children,life::handle(m.children,i as i32));
        }
    }
    update_status(m); return changed;
}
fn service(m:Owner&) {
    if m.closed || m.mount_failed { return; }
    for pass in 64 {
        var changed=false; model::settle(m.current,0,live_fields(m));        if life::live(m.children,0) && m.jobs[0].phase==1 {
            tasks::service(m.jobs[0].program); let result=m.jobs[0].program.outcome;
            if result.status==q::SUCCEEDED {
                m.current.v1=result.value;
                success_failure(m,0); m.current.ready|=2; model::settle(m.current,2,live_fields(m)); m.jobs[0].phase=2; changed=true;
            } else if result.status!=q::PENDING { record_failure(m,0,result.error,result.status); fail(m,2,result.error,result.status); changed=true; }
        }
        if life::live(m.children,0) && (blocked(m) & 2)==0 && m.jobs[0].phase==0 && (m.current.ready & 2)==0 && (m.current.ready & 1)==1 {
            let s:const model::State& =m.current; var arguments_payloads=av::Store{};let arguments:i64[1]=[s.v0];
            begin_failure(m,0); m.jobs[0].program=tasks::begin_arguments(1,arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads); m.jobs[0].phase=1; changed=true;
        }
        if life::live(m.children,1) && m.jobs[1].phase==1 {
            tasks::service(m.jobs[1].program); let result=m.jobs[1].program.outcome;
            if result.status==q::SUCCEEDED {
                m.current.v2=result.value;
                success_failure(m,1); m.current.ready|=4; model::settle(m.current,4,live_fields(m)); m.jobs[1].phase=2; changed=true;
            } else if result.status!=q::PENDING { record_failure(m,1,result.error,result.status); fail(m,4,result.error,result.status); changed=true; }
        }
        if life::live(m.children,1) && (blocked(m) & 4)==0 && m.jobs[1].phase==0 && (m.current.ready & 4)==0 && (m.current.ready & 1)==1 {
            let s:const model::State& =m.current; var arguments_payloads=av::Store{};let arguments:i64[1]=[((s.v0) + (10))];
            begin_failure(m,1); m.jobs[1].program=tasks::begin_arguments(1,arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads); m.jobs[1].phase=1; changed=true;
        }
        if life::live(m.children,2) && m.jobs[2].phase==1 {
            tasks::service(m.jobs[2].program); let result=m.jobs[2].program.outcome;
            if result.status==q::SUCCEEDED {
                m.current.v3=result.value;
                success_failure(m,2); m.current.ready|=8; model::settle(m.current,8,live_fields(m)); m.jobs[2].phase=2; changed=true;
            } else if result.status!=q::PENDING { record_failure(m,2,result.error,result.status); fail(m,8,result.error,result.status); changed=true; }
        }
        if life::live(m.children,2) && (blocked(m) & 8)==0 && m.jobs[2].phase==0 && (m.current.ready & 8)==0 && (m.current.ready & 1)==1 {
            let s:const model::State& =m.current; var arguments_payloads=av::Store{};let arguments:i64[1]=[((s.v0) + (20))];
            begin_failure(m,2); m.jobs[2].program=tasks::begin_arguments(1,arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads); m.jobs[2].phase=1; changed=true;
        }
        if life::live(m.children,3) && m.jobs[3].phase==1 {
            tasks::service(m.jobs[3].program); let result=m.jobs[3].program.outcome;
            if result.status==q::SUCCEEDED {
                m.current.v4=result.value;
                success_failure(m,3); m.current.ready|=16; model::settle(m.current,16,live_fields(m)); m.jobs[3].phase=2; changed=true;
            } else if result.status!=q::PENDING { record_failure(m,3,result.error,result.status); fail(m,16,result.error,result.status); changed=true; }
        }
        if life::live(m.children,3) && (blocked(m) & 16)==0 && m.jobs[3].phase==0 && (m.current.ready & 16)==0 && (m.current.ready & 1)==1 {
            let s:const model::State& =m.current; var arguments_payloads=av::Store{};let arguments:i64[1]=[((s.v0) + (30))];
            begin_failure(m,3); m.jobs[3].program=tasks::begin_arguments(1,arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads); m.jobs[3].phase=1; changed=true;
        }
        recover_error(m);
        if publish_ready(m) { changed=true; }
        if !changed { return; }
    }
    fail(m,live_fields(m),q::Error{kind:q::CAPACITY}); update_status(m);
}
fn initialize_children(m:Owner&) {
    m.children=life::begin();    life::add(m.children,-1);
    life::add(m.children,0);
    life::add(m.children,0);
    life::add(m.children,0);
}fn fallback_latest(m:const Owner&,latest:model::State) -> model::State {
    var result=latest;
    if (result.ready & 2)==0 && (m.published.ready & 2)!=0 { result.v1=m.published.v1; result.ready|=2; }
    if (result.ready & 4)==0 && (m.published.ready & 4)!=0 { result.v2=m.published.v2; result.ready|=4; }
    if (result.ready & 8)==0 && (m.published.ready & 8)!=0 { result.v3=m.published.v3; result.ready|=8; }
    if (result.ready & 16)==0 && (m.published.ready & 16)!=0 { result.v4=m.published.v4; result.ready|=16; }
    return result;
}
fn latest_state(m:const Owner&) -> model::State {
    var result=model::State{};
    if m.closed { result.ready=0; result.active=0; return result; }
    if m.mount_failed { return m.published; }
    var latest=m.current; var pending=m.writes; model::commit(latest,pending);
    return fallback_latest(m,latest);
}
fn begin(now:i64=0) -> Owner {
    var m=empty(); if now<0 { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
    m.now=now; m.current=model::initial(); m.published=m.current; initialize_children(m);    m.lanes[0]=initial_fields(m); service(m); return m;
}
fn restore(state:model::State) -> Owner {
    var m=empty(); if !model::valid(state) { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
    m.published=state; m.current=state; initialize_children(m); m.status=q::SUCCEEDED; m.has_view=true;
    restore_error(m); publish_ready(m); return m;
}
fn child(m:const Owner&,index:i32) -> life::Handle { life::handle(m.children,index) }
fn event_flush<Publish>(s:model::State&,q:model::Writes&,m:Owner&,event:i32,handle:life::Handle) -> u64 {
    if m.closed || m.mount_failed || !m.has_view { return 0; }
    if !accepts_event(m,event,handle) { s.active=0; return 0; }
    m.writes=q; flush(m);
    let dirty=m.dirty; m.flush_boundary=dirty!=0; Publish(0);
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { s.active=0; return 0; } q=m.writes; s=m.published; return dirty;
}
fn stage_scoped_with_publish<Publish>(m:Owner&,event:i32,handle:life::Handle,input:const u8[:],text_input:bool,checked:i32) -> u64 {
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { return 0; }
    if !visible(m,handle.slot) { return 0; }
    let latest=latest_state(m);
    if !HAS_INLINE_FLUSH { return model::stage_projected(m.published,m.writes,event,latest,0,checked,input,text_input,model::commit); }
    var projected=m.published; var event_writes=m.writes;
    let result=model::stage_projected(projected,event_writes,event,latest,0,checked,input,text_input) { s,q => event_flush(s,q,m,event,handle) { ignored => Publish(ignored) } };
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { return 0; }
    m.writes=event_writes;
    return result;
}
fn stage_scoped(m:Owner&,event:i32,handle:life::Handle,input:const u8[:]=[],text_input:bool=false,checked:i32=-1) -> u64 { return stage_scoped_with_publish(m,event,handle,input,text_input,checked) { ignored => 0 }; }
fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32) -> u64 { var handle=child(m,event_instance(event)); handle.generation=event_generation(m,handle.slot); return stage_scoped_with_publish(m,event,handle,input,text_input,checked) { ignored => Publish(ignored) }; }
fn stage(m:Owner&,event:i32,input:const u8[:]=[],text_input:bool=false,checked:i32=-1) -> u64 { return stage_with_publish(m,event,input,text_input,checked) { ignored => 0 }; }
fn flush_pending(m:const Owner&) -> bool { return m.flush_boundary; }
fn valid_refresh(m:const Owner&,field:i32) -> bool {
    if m.closed || m.mount_failed || !m.has_view { return false; }    if field==1 { return visible(m,0); }
    if field==2 { return visible(m,1); }
    if field==3 { return visible(m,2); }
    if field==4 { return visible(m,3); }
    return false;
}
fn refresh_impact(field:i32) -> u64 {
    if field==1 { return impact(2); }
    if field==2 { return impact(4); }
    if field==3 { return impact(8); }
    if field==4 { return impact(16); }
    return 0;
}
fn flush(m:Owner&) {
    if m.closed || m.mount_failed || !m.has_view { return; }
    m.flush_boundary=false;
    let reset=take_reset(m);
    let before_active=live_fields(m); m.writes.mask &= before_active; m.writes.refresh_mask &= before_active;
    let desired=desired_state(m);
    let sources=source_differences(m.current,desired) & before_active;
    var requested:u64=0;    if (m.writes.refresh_mask & 2)!=0 { requested |= refresh_impact(1); }
    if (m.writes.refresh_mask & 4)!=0 { requested |= refresh_impact(2); }
    if (m.writes.refresh_mask & 8)!=0 { requested |= refresh_impact(3); }
    if (m.writes.refresh_mask & 16)!=0 { requested |= refresh_impact(4); }
    m.writes.refresh_mask=0;
    copy_fields(m.current,desired,sources); model::settle(m.current,sources,before_active);
    let structure=sync_branches(m);
    if m.mount_failed {
        retire(m); close_failures(m,model::READY); m.writes=model::Writes{}; m.mount_error=0; m.dirty=0; m.flush_boundary=false;
        m.status=q::FAILED; m.error=q::Error{kind:q::CAPACITY}; return;
    }
    let active=live_fields(m); let structural=structure & ~active;
    let affected=(impact(sources|requested)|structure) & active;
    if affected==0 && structural==0 { reset_error(m,reset); return; }
    let lane=join_lane(m,affected,structural); m.failed &= ~lane; m.failed |= m.mount_error; m.mount_error=0;
    invalidate(m,affected); m.forced |= requested;
    // Reverting a pending source change can reuse its last committed view.
    if error_mask(m)==0 && !error_retained(m) && structure==0 && matches_structure(m) && (m.forced & lane)==0 && (source_differences(m.current,m.published) & lane)==0 {
        retire_mask(m,lane); copy_fields(m.current,m.published,lane);
    }
    service(m); reset_error(m,reset);
}
fn refresh(m:Owner&,field:i32) -> bool {
    if !valid_refresh(m,field) { return false; }
    m.writes.refresh_mask |= (1 as u64)<<field; flush(m); return true;
}
fn take_work(m:Owner&) -> q::Work,bool {
    for pass in 8 {
        var changed=false;
        for i in JOBS {
            let work,ok=q::take_work(m.jobs[i].program.scope);
            // A prior drained slot may have become reusable before this work
            // was selected. Service it before returning, or its wakeup is lost.
            if ok { if work.kind==q::CONTINUE { m.jobs[i].waiting=true; m.jobs[i].waiting_owner=work.ticket.owner; } if changed { service(m); } return work,true; }
            if m.jobs[i].phase==2 { m.jobs[i].phase=0; m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0; changed=true; }
        }
        if !changed { return q::Work{},false; } service(m);
    }
    return q::Work{},false;
}
fn complete(m:Owner&,ticket:q::Token,status:i32,body:const u8[:]) -> bool {
    if m.closed || m.mount_failed { return false; }
    for i in JOBS {
        if m.jobs[i].phase!=1 || !q::accepts(m.jobs[i].program.scope,ticket) { continue; }
        let accepted=tasks::complete(m.jobs[i].program,ticket,status,body); service(m); return accepted;
    }
    return false;
}
fn advance(m:Owner&,now:i64) -> bool {
    if m.closed || m.mount_failed || now<m.now { return false; } m.now=now;
    for i in JOBS { if m.jobs[i].phase==1 { tasks::advance(m.jobs[i].program,now); } }
    service(m); return true;
}
fn has_continuations(m:const Owner&) -> bool { if m.closed || m.mount_failed { return false; } for i in JOBS { if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].program.scope.active && m.jobs[i].program.yielded { return true; } } return false; }
fn continue_work(m:Owner&,owner:i64) -> bool {
    if m.closed || m.mount_failed { return false; }
    for i in JOBS {
        if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].waiting_owner==owner && m.jobs[i].program.scope.owner==owner && m.jobs[i].program.scope.active && m.jobs[i].program.yielded && !m.jobs[i].program.scope.continuation {
            m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0; let accepted=tasks::continue_work(m.jobs[i].program); service(m); return accepted;
        }
    }
    return false;
}
fn continue_pending(m:Owner&) -> i64 {
    if m.closed || m.mount_failed { return 0; }
    var pending:i64[JOBS]=[0;JOBS]; var count:i64=0; for i in JOBS { if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].program.scope.active && m.jobs[i].program.yielded { pending[count]=m.jobs[i].waiting_owner; count+=1; } }
    var accepted:i64=0; for i in count { if continue_work(m,pending[i]) { accepted+=1; } } return accepted;
}
fn deadline(m:const Owner&) -> i64 {
    var due:i64=-1; for i in JOBS { let next=q::deadline(m.jobs[i].program.scope); if next>=0 && (due<0 || next<due) { due=next; } } return due;
}
fn published(m:Owner&) -> u64 { let mask=m.dirty; m.dirty=0; m.flush_boundary=false; return mask; }
fn dispose_child(m:Owner&,handle:life::Handle) -> bool {
    if m.closed || !m.has_view || !life::accepts(m.children,handle) { return false; }
    if handle.slot==0 { dispose(m); return true; }
    if !allows_manual_retirement() { return false; }
    var closing:u64=0; for i in INSTANCES { if life::live(m.children,i as i32) && life::descendant(m.children,i as i32,handle.slot) { closing|=instance_fields(i as i32); } }
    close_failures(m,closing);
    let removed=life::retire(m.children,handle); var fields:u64=0;
    for i in INSTANCES { if (removed & ((1 as u64)<<i))!=0 { fields|=instance_fields(i as i32); } }
    retire_mask(m,fields); copy_fields(m.current,m.published,fields);
    m.writes.enabled &= ~fields; m.writes.mask &= ~fields; m.writes.refresh_mask &= ~fields; m.failed &= ~fields; m.forced &= ~fields; m.dirty &= ~fields;
    for i in 63 { m.lanes[i] &= ~fields; } service(m); return true;
}
fn dispose(m:Owner&) {
    if m.closed { return; } retire(m); close_failures(m,model::READY); life::retire(m.children,child(m,0)); m.closed=true;
    m.status=q::CANCELLED; m.writes=model::Writes{}; m.published.active=0; m.current.active=0;
}fn visible(m:const Owner&,index:i32) -> bool { life::live(m.children,index) && errored_visible(m,index) }
fn sync_branches(m:Owner&) -> u64 { 0 }
fn initial_fields(m:const Owner&) -> u64 { model::READY }
fn allows_manual_retirement() -> bool { true }
fn desired_state(m:const Owner&) -> model::State { model::project(m.published,m.writes,live_fields(m)) }
fn matches_structure(m:const Owner&) -> bool { true }
fn refresh_failed_job(m:Owner&,field:i32) -> bool {
    if m.closed || m.mount_failed { return false; }
    let requested=refresh_impact(field) & live_fields(m); if requested==0 { return false; }
    let lane=join_lane(m,requested); m.failed &= ~lane;
    invalidate(m,requested); m.forced |= (1 as u64)<<field;
    service(m); return true;
}fn error_mask(m:const Owner&) -> u64 { 0 }
fn retire_error_branch(m:Owner&,fields:u64) {}
fn error_invalidate(m:Owner&,mask:u64) {}
fn handle_error(m:Owner&,field:u64,error:q::Error,status:i32) -> bool { false }
fn error_publish_mask(m:const Owner&,pending:u64,mask:u64) -> u64 { mask }
fn publish_error(m:Owner&,mask:u64) {}
fn recover_error(m:Owner&) {}
fn restore_error(m:Owner&) {}
fn take_reset(m:Owner&) -> i64 { 0 }
fn reset_error(m:Owner&,epoch:i64) {}fn accepts_event(m:const Owner&,event:i32,handle:life::Handle) -> bool { !m.mount_failed && life::accepts(m.children,handle) && handle.slot==event_instance(event) }
fn event_generation(m:const Owner&,index:i32) -> i64 { child(m,index).generation }
fn errored_visible(m:const Owner&,index:i32) -> bool { true }
fn error_retained(m:const Owner&) -> bool { false }
fn failure_instance(index:i32) -> i32 {
    if index==0 { return 0; }
    if index==1 { return 1; }
    if index==2 { return 2; }
    if index==3 { return 3; }
    return -1;
}
fn failure_job(field:i32) -> i32 {
    if field==1 { return 0; }
    if field==2 { return 1; }
    if field==3 { return 2; }
    if field==4 { return 3; }
    return -1;
}
fn begin_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    let previous=m.jobs[index].failure.component;
    if m.jobs[index].failure.state_id!=0 && previous.tree==handle.tree && previous.slot==handle.slot && previous.generation==handle.generation && m.jobs[index].failure.phase!=failures::PHASE_CLOSED {
        if m.jobs[index].failure.phase!=failures::PHASE_PENDING { assert(failures::restart(m.jobs[index].failure,m.children,handle)); }
    } else { m.jobs[index].failure=failures::begin(m.children,handle,1); }
    assert(m.jobs[index].failure.phase==failures::PHASE_PENDING);
}
fn success_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    assert(failures::complete(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt));
}
fn record_failure(m:Owner&,index:i32,error:q::Error,status:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    if status==q::CANCELLED || error.kind==q::CANCELLATION || error.kind==q::DISPOSED {
        failures::cancel(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt,error); return;
    }
    let info,ok=failures::default_projection(error);
    if ok { assert(failures::fail(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt,error,info)); }
    else { failures::dispose(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt); }
}
fn cancel_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    failures::cancel(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt);
}
fn prepare_failures(m:Owner&,mask:u64) {    if (mask & 2)!=0 && m.jobs[0].failure.state_id!=0 && m.jobs[0].failure.phase!=failures::PHASE_PENDING && m.jobs[0].failure.phase!=failures::PHASE_CLOSED && life::accepts(m.children,m.jobs[0].failure.component) { assert(failures::restart(m.jobs[0].failure,m.children,m.jobs[0].failure.component)); }
    if (mask & 4)!=0 && m.jobs[1].failure.state_id!=0 && m.jobs[1].failure.phase!=failures::PHASE_PENDING && m.jobs[1].failure.phase!=failures::PHASE_CLOSED && life::accepts(m.children,m.jobs[1].failure.component) { assert(failures::restart(m.jobs[1].failure,m.children,m.jobs[1].failure.component)); }
    if (mask & 8)!=0 && m.jobs[2].failure.state_id!=0 && m.jobs[2].failure.phase!=failures::PHASE_PENDING && m.jobs[2].failure.phase!=failures::PHASE_CLOSED && life::accepts(m.children,m.jobs[2].failure.component) { assert(failures::restart(m.jobs[2].failure,m.children,m.jobs[2].failure.component)); }
    if (mask & 16)!=0 && m.jobs[3].failure.state_id!=0 && m.jobs[3].failure.phase!=failures::PHASE_PENDING && m.jobs[3].failure.phase!=failures::PHASE_CLOSED && life::accepts(m.children,m.jobs[3].failure.component) { assert(failures::restart(m.jobs[3].failure,m.children,m.jobs[3].failure.component)); }
}
fn close_failures(m:Owner&,mask:u64) {    if (mask & 2)!=0 { let handle=life::handle(m.children,0); failures::dispose(m.jobs[0].failure,m.children,handle,m.jobs[0].failure.attempt); }
    if (mask & 4)!=0 { let handle=life::handle(m.children,1); failures::dispose(m.jobs[1].failure,m.children,handle,m.jobs[1].failure.attempt); }
    if (mask & 8)!=0 { let handle=life::handle(m.children,2); failures::dispose(m.jobs[2].failure,m.children,handle,m.jobs[2].failure.attempt); }
    if (mask & 16)!=0 { let handle=life::handle(m.children,3); failures::dispose(m.jobs[3].failure,m.children,handle,m.jobs[3].failure.attempt); }
}
// Internal lifecycle interop. Not a GSX fallback/callback or error-image ABI.
fn failure(m:const Owner&,field:i32) -> failures::State {
    let index=failure_job(field);if index<0 || m.closed { return failures::empty(); }
    let value=m.jobs[index].failure;
    if !life::accepts(m.children,value.component) { return failures::empty(); }
    return value;
}
fn reset_failure(m:Owner&,field:i32,cap:failures::Reset) -> bool {
    let index=failure_job(field);
    if m.closed || index<0 || !failures::accepts_reset(m.jobs[index].failure,m.children,cap) { return false; }
    // Publish already queued source edits first; a changed attempt invalidates cap.
    if m.has_view && m.writes.mask!=0 { flush(m); }
    if !failures::reset_with(m.jobs[index].failure,m.children,cap) { return false; }
    return refresh_failed_job(m,field);
}
```


**`generated/async_parent_child_model_tasks.goose`**

```goose
// Compiler-generated scalar async frames. No handwritten application graph.
namespace async_parent_child_model_tasks;
import std;
import async_tasks from "../../../../packages/runtime/tasks";
import async_tasks.async_frames;
import async_tasks.async_values;
namespace av=async_values;
import json;
import async_parent_child_model_support;
namespace q=async_tasks; namespace f=async_frames;
const FRAMES:i64=2; const VALUES:i64=8; const YIELDS:bool=true;
struct Frame { active:bool=false,function:i32=-1,pc:i32=0,argument_base:i64=0,result:q::Task<i64> = q::Task<i64> {},returning:bool=false,returned:i64=0,values:i64[8]=[0;8],ready:bool[8]=[false;8],enabled:bool[8]=[false;8],started:bool[8]=[false;8],waiting:bool[8]=[false;8],tasks:q::Task<i64>[8]=[q::Task<i64> {};8] }
struct Program { payloads:av::Store=av::Store{},context:i64=0,argument_capacity:i64=1,arguments:i64[2]=[0;2],scope:q::Scope,pool:q::Store<i64>,frames:Frame[2],root:q::Task<i64>,outcome:q::Outcome<i64>,changed:bool=false,yielded:bool=false }
fn empty() -> Program { Program { argument_capacity:1,arguments:[0;2],scope:q::Scope{},pool:q::Store<i64>{owner:0,id:0,seed:0,cells:[q::Cell<i64>{value:0};32]},frames:[Frame{};2],root:q::Task<i64>{},outcome:q::Outcome<i64>{status:q::PENDING,value:0} } }
fn return_type(function:i32) -> i32 {
    if function==1 { return 1; }
    if function==2 { return 1; }
    return 1;
}
fn response_function(m:const Program&,ticket:q::Token) -> i32 {
    return -1;
}
fn decode_payload(m:Program&,function:i32,body:const u8[:]) -> i64,bool {
    if body.len>4096 { return 0,false; } var r=av::Reader{};
    return 0,false;
}
fn encode_result(out:u8[>..]&,m:const Program&,function:i32) -> bool {
    let value=m.outcome.value; let typ=return_type(function);
    if typ==1 { format(out,value); return true; }
    if typ==2 { if value!=0 && value!=1 { return false; } format(out,value!=0); return true; }
    out.append("GSX1\n");
    if typ==3 { if !av::has(m.payloads,value,3,2) { return false; } let text=av::get_text(m.payloads,value); av::write_string(out,text); return true; }
    return false;
}
fn json_result(out:u8[>..]&,m:const Program&,typ:i32,value:i64) {
    if typ==3 { let text=av::get_text(m.payloads,value); json::format_string(out,av::view(text)); return; }
    if typ==2 { format(out,value!=0); } else { format(out,value); }
}
fn boolean_response(m:const Program&,ticket:q::Token) -> bool {
    return false;
}
fn eval_0(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[0] { return true; }
    m.frames[slot].enabled[0]=true;
    m.frames[slot].values[0]=m.arguments[m.frames[slot].argument_base+0];
    if !f::running(m) { return false; }
    m.frames[slot].ready[0]=true; m.changed=true; return true;
}
fn eval_1(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[1] { return true; }
    m.frames[slot].enabled[1]=true;
    var arguments_ready=true;
    if !eval_0(m,slot) { arguments_ready=false; }
    if !arguments_ready { return false; }
    if !m.frames[slot].started[1] {
        let task=q::start(m.scope,m.pool,async_parent_child_model_support::request("fetchNumber",m.frames[slot].values[0]));
        if !f::running(m) { return false; }
        m.frames[slot].tasks[1]=task; m.frames[slot].started[1]=true; m.frames[slot].waiting[1]=true; m.changed=true;
    }
    return f::value(m,slot,1);
}
fn eval_2(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[2] { return true; }
    m.frames[slot].enabled[2]=true;
    m.frames[slot].values[2]=1;
    if !f::running(m) { return false; }
    m.frames[slot].ready[2]=true; m.changed=true; return true;
}
fn eval_3(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[3] { return true; }
    m.frames[slot].enabled[3]=true;
    var operands_ready=true;
    if !eval_0(m,slot) { operands_ready=false; }
    if !eval_2(m,slot) { operands_ready=false; }
    if !operands_ready { return false; }
    m.frames[slot].values[3]=(m.frames[slot].values[0]+m.frames[slot].values[2]);
    if !f::running(m) { return false; }
    m.frames[slot].ready[3]=true; m.changed=true; return true;
}
fn eval_4(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[4] { return true; }
    m.frames[slot].enabled[4]=true;
    var arguments_ready=true;
    if !eval_3(m,slot) { arguments_ready=false; }
    if !arguments_ready { return false; }
    if !m.frames[slot].started[4] {
        let task=q::start(m.scope,m.pool,async_parent_child_model_support::request("fetchNumber",m.frames[slot].values[3]));
        if !f::running(m) { return false; }
        m.frames[slot].tasks[4]=task; m.frames[slot].started[4]=true; m.frames[slot].waiting[4]=true; m.changed=true;
    }
    return f::value(m,slot,4);
}
fn eval_5(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[5] { return true; }
    m.frames[slot].enabled[5]=true;
    var operands_ready=true;
    if !eval_1(m,slot) { operands_ready=false; }
    if !eval_4(m,slot) { operands_ready=false; }
    if !operands_ready { return false; }
    m.frames[slot].values[5]=(m.frames[slot].values[1]+m.frames[slot].values[4]);
    if !f::running(m) { return false; }
    m.frames[slot].ready[5]=true; m.changed=true; return true;
}
fn eval_6(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[6] { return true; }
    m.frames[slot].enabled[6]=true;
    m.frames[slot].values[6]=2;
    if !f::running(m) { return false; }
    m.frames[slot].ready[6]=true; m.changed=true; return true;
}
fn eval_7(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[7] { return true; }
    m.frames[slot].enabled[7]=true;
    var operands_ready=true;
    if !eval_5(m,slot) { operands_ready=false; }
    if !eval_6(m,slot) { operands_ready=false; }
    if !operands_ready { return false; }
    m.frames[slot].values[7]=(m.frames[slot].values[5]*m.frames[slot].values[6]);
    if !f::running(m) { return false; }
    m.frames[slot].ready[7]=true; m.changed=true; return true;
}
fn step_1(m:Program&,slot:i64) {
    if m.yielded { return; }
    if m.frames[slot].enabled[0] && !m.frames[slot].ready[0] { eval_0(m,slot); }
    if m.frames[slot].enabled[1] && !m.frames[slot].ready[1] { eval_1(m,slot); }
    if m.frames[slot].enabled[2] && !m.frames[slot].ready[2] { eval_2(m,slot); }
    if m.frames[slot].enabled[3] && !m.frames[slot].ready[3] { eval_3(m,slot); }
    if m.frames[slot].enabled[4] && !m.frames[slot].ready[4] { eval_4(m,slot); }
    if m.frames[slot].enabled[5] && !m.frames[slot].ready[5] { eval_5(m,slot); }
    if m.frames[slot].enabled[6] && !m.frames[slot].ready[6] { eval_6(m,slot); }
    if m.frames[slot].enabled[7] && !m.frames[slot].ready[7] { eval_7(m,slot); }
    if !f::running(m) { return; }
    if m.frames[slot].returning { f::finish(m,slot); return; }
    for turn in 64 {
        if m.frames[slot].pc==0 {
            eval_1(m,slot);
            if !f::running(m) { return; }
            m.frames[slot].pc=1;
            m.changed=true; continue;
        }
        if m.frames[slot].pc==1 {
            eval_4(m,slot);
            if !f::running(m) { return; }
            m.frames[slot].pc=2;
            m.changed=true; continue;
        }
        if m.frames[slot].pc==2 {
            if !eval_7(m,slot) { return; }
            m.frames[slot].returning=true; m.frames[slot].returned=m.frames[slot].values[7]; m.changed=true; f::finish(m,slot); return;
        }
        f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return;
    }
}
fn eval_8(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[0] { return true; }
    m.frames[slot].enabled[0]=true;
    m.frames[slot].values[0]=m.arguments[m.frames[slot].argument_base+0];
    if !f::running(m) { return false; }
    m.frames[slot].ready[0]=true; m.changed=true; return true;
}
fn eval_9(m:Program&,slot:i64) -> bool {
    if !f::running(m) { return false; }
    if m.frames[slot].ready[1] { return true; }
    m.frames[slot].enabled[1]=true;
    var arguments_ready=true;
    if !eval_8(m,slot) { arguments_ready=false; }
    if !arguments_ready { return false; }
    if !m.frames[slot].started[1] {
        let task=f::spawn_arguments(m,1,[m.frames[slot].values[0]]);
        if !f::running(m) { return false; }
        m.frames[slot].tasks[1]=task; m.frames[slot].started[1]=true; m.frames[slot].waiting[1]=true; m.changed=true;
    }
    return f::value(m,slot,1);
}
fn step_2(m:Program&,slot:i64) {
    if m.yielded { return; }
    if m.frames[slot].enabled[0] && !m.frames[slot].ready[0] { eval_8(m,slot); }
    if m.frames[slot].enabled[1] && !m.frames[slot].ready[1] { eval_9(m,slot); }
    if !f::running(m) { return; }
    if m.frames[slot].returning { f::finish(m,slot); return; }
    for turn in 64 {
        if m.frames[slot].pc==0 {
            if !eval_9(m,slot) { return; }
            m.frames[slot].returning=true; m.frames[slot].returned=m.frames[slot].values[1]; m.changed=true; f::finish(m,slot); return;
        }
        f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return;
    }
}
fn service(m:Program&) {
    f::settle(m); if m.yielded { return; }
    for pass in 64 {
        if !f::running(m) { return; }
        m.changed=false;
        for slot in m.frames.len {
            if !f::running(m) { return; }
            if !m.frames[slot].active { continue; }
            if m.frames[slot].function==1 { step_1(m,slot); }
            if m.frames[slot].function==2 { step_2(m,slot); }
        }
        f::settle(m);
        if !m.changed { return; }
    }
    if f::running(m) { if YIELDS { m.yielded=true; if !q::continue_later(m.scope) { m.yielded=false; f::stop(m,q::FAILED,m.scope.fatal); } } else { f::stop(m,q::FAILED,q::Error{kind:q::CAPACITY}); } }
}
const DEFAULT_TIMEOUT_MS:i64=1000;
fn begin_arguments(function:i32,arguments:const i64[:],now:i64=0,timeout_ms:i64=DEFAULT_TIMEOUT_MS,payloads:av::Store=av::Store{},context:i64=0) -> Program {
    var m=empty();m.context=context;m.payloads=payloads; m.scope=q::scope(); var valid=false;
    if function==1 && arguments.len==1 { valid=true; }
    if function==2 && arguments.len==1 { valid=true; }
    if !valid || !q::advance(m.scope,now) { f::stop(m,q::FAILED,q::Error{kind:q::INVALID}); return m; } m.pool=q::store(m.scope,0 as i64); var launch:i64[1]=[0;1]; var launch_count:i64=0;
    if function==1 { launch[0]=arguments[0]; launch_count=1; }
    if function==2 { launch[0]=arguments[0]; launch_count=1; }
    m.root=f::spawn_arguments(m,function,launch[..launch_count],timeout_ms); service(m); return m;
}
fn begin_function(function:i32,argument:i64,now:i64=0,timeout_ms:i64=DEFAULT_TIMEOUT_MS) -> Program { begin_arguments(function,[argument],now,timeout_ms) }
fn begin(argument:i64, now:i64=0, timeout_ms:i64=DEFAULT_TIMEOUT_MS) -> Program { begin_function(1,argument,now,timeout_ms) }
fn complete(m:Program&,ticket:q::Token,status:i32,body:const u8[:]) -> bool {
    if !f::running(m) || !q::accepts(m.scope,ticket) { return false; }
    if !m.scope.nodes[ticket.slot].dispatched { return false; }
    var accepted=false;
    if status!=200 { accepted=q::reject(m.scope,ticket,q::Error{kind:q::TRANSPORT,code:status}); }
    else if return_type(response_function(m,ticket))>=3 {
        let value,ok=decode_payload(m,response_function(m,ticket),body);
        if ok { accepted=q::resolve(m.scope,m.pool,ticket,value); } else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); }
    } else if boolean_response(m,ticket) {
        if body=="true" || body=="false" { accepted=q::resolve(m.scope,m.pool,ticket,if body=="true" { 1 as i64 } else { 0 as i64 }); }
        else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); }
    } else { let value,ok=parse_int(body); if ok { accepted=q::resolve(m.scope,m.pool,ticket,value); } else { accepted=q::reject(m.scope,ticket,q::Error{kind:q::DECODE}); } }
    service(m); return accepted;
}
fn advance(m:Program&,now:i64) -> bool {
    if now<m.scope.now { return false; } if !f::running(m) { return true; }
    q::advance(m.scope,now); service(m); return true;
}
fn continue_work(m:Program&) -> bool { if !f::running(m) || !m.yielded || m.scope.continuation { return false; } m.yielded=false; service(m); return true; }
fn dispose(m:Program&) { f::stop(m,q::CANCELLED,q::Error{kind:q::CANCELLATION}); }
fn render(out:u8[>..]&,m:const Program&) {
    format(out,"{\"status\":",m.outcome.status,",\"error\":",m.outcome.error.kind,",\"value\":");
    let typ=return_type(m.frames[0].function);
    if typ>=3 && m.outcome.status!=q::SUCCEEDED { out.append("null"); } else { json_result(out,m,typ,m.outcome.value); } out.push('}');
}
```


**`generated/client.goose`**

```goose
import std;
import async_parent_child_model;
import async_parent_child_model_owner;
import async_tasks from "../../../../packages/runtime/tasks";
import async_tasks.async_values;
namespace av=async_values;
namespace model=async_parent_child_model; namespace owner=async_parent_child_model_owner; namespace q=async_tasks;
import async_parent_child_model_tasks;
namespace gsx_async_functions=async_parent_child_model_tasks;
var image:model::State[1]=[model::State{}]; var resumed=false; var state=owner::empty();
fn restore_branches() {}
fn restore_loading() {}
fn restore_errored() {}
extern fn host_copy_frame_v1(destination:u8[:]) -> i64;
fn restore_state_frame(image:async_parent_child_model::State[1]&) -> bool {
    var state_frame:u8[>..]=[];
    state_frame.resize(bytes_of(image).len + 10, 0);
    let size=host_copy_frame_v1(state_frame);
    if size<=0 || size>state_frame.len { return false; }
    let loaded,ok=from_bytes<async_parent_child_model::State[>..]>(state_frame[..size]);
    if !ok || loaded.len!=1 || !async_parent_child_model::valid(loaded[0]) { return false; }
    image[0]=loaded[0]; return true;
}
extern fn host_text(id:i32,text:const u8[:]);
extern fn host_attribute(id:i32,name:const u8[:],value:const u8[:]);
extern fn host_property(id:i32,name:const u8[:],value:bool);
extern fn host_remove();
extern fn host_schedule_flush();
extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:]) -> bool;
extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);
extern fn task_host_cancel_scope(owner:i64);
extern fn task_host_continue(owner:i64);
extern fn task_host_body(out:u8[>..]&);
extern fn task_host_result(text:const u8[:]);
fn drain() {
    loop {
        let work,ok=owner::take_work(state); if !ok { break; } let t=work.ticket;
        if work.kind==q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if work.kind==q::CANCEL { task_host_cancel(t.owner,t.slot,t.generation,t.store); }
        else if work.kind==q::CONTINUE { task_host_continue(t.owner); }
        else if !task_host_start(t.owner,t.slot,t.generation,t.store,work.request.operation,work.request.key,work.request.bytes[..work.request.size]) {
            owner::complete(state,t,503,"");
        }
    }
}
fn diagnostics() { var text:u8[>..]=[]; format(text,"{\"status\":",state.status,",\"error\":",state.error.kind,",\"heldWrites\":",state.writes.mask,"}"); task_host_result(text); }fn update() -> u64 {drain();let dirty=owner::published(state);if dirty!=0 {image[0]=state.published;publish(dirty);}diagnostics();return dirty;}
export fn resume() -> bool {
    if resumed || !restore_state_frame(image) { return false; }
    state=owner::restore(image[0]); resumed=true;    restore_branches(); restore_loading(); restore_errored(); run_effects(0); diagnostics(); return true;
}
export fn event(id:i32) -> u64 {
    if !resumed || state.closed { return 0; } let mask=owner::stage_with_publish(state,id,[],false,-1) { ignored => update() };
    if state.writes.mask!=0 || state.writes.refresh_mask!=0 || reset_pending() || !owner::queued_matches(state,state.current) { host_schedule_flush(); } return mask;
}
export fn event_checked(id:i32,checked:i32) -> u64 {
    if !resumed || state.closed || checked<0 || checked>1 { return 0; }
    let mask=owner::stage_with_publish(state,id,[],false,checked) { ignored => update() };
    if owner::flush_pending(state) { return mask | update(); } if state.writes.mask!=0 || state.writes.refresh_mask!=0 || reset_pending() || !owner::queued_matches(state,state.current) { host_schedule_flush(); } return mask;
}
export fn flush() -> u64 { if !resumed || state.closed { return 0; } owner::flush(state); return update(); }
export fn refresh(index:i32) -> bool { if !resumed || state.closed { return false; } let accepted=owner::refresh(state,index); update(); return accepted; }
export fn completed(id:i64,slot:i32,generation:i64,store:i32,status:i32) -> bool {
    if !resumed || state.closed { return false; } var body:u8[>..]=[]; task_host_body(body);
    let accepted=owner::complete(state,q::Token{owner:id,slot:slot,generation:generation,store:store},status,body); update(); return accepted;
}
export fn continue_work(owner_id:i64) -> bool { if !resumed || state.closed { return false; } let accepted=owner::continue_work(state,owner_id); if !accepted { return false; } update(); return true; }
export fn advance(now:i64) -> bool { if state.closed { return false; } if !owner::advance(state,now) { return false; } if resumed { update(); } return true; }
export fn deadline() -> i64 { owner::deadline(state) }
export fn status() -> i32 { state.status }
export fn error() -> i32 { state.error.kind }
export fn pending() -> u64 { state.writes.mask }
export fn read(index:i32) -> i64 { model::read(image[0],index) }
export fn read_latest(index:i32) -> i64 {
    assert(index>=0 && index<63); let projected=model::project(image[0],state.writes);
    assert((projected.ready & ((1 as u64)<<index))!=0); return model::read(projected,index);
}
export fn snapshot_size() -> i64 { to_bytes(image).len }export fn dispose() { if !state.closed { owner::dispose(state); drain(); image[0].active=0; if resumed { host_remove(); } } }
// Renderer/lifecycle interop only. Static GSX has no dynamic mounting syntax yet.
export fn component_generation(index:i32) -> i64 { event_generation(index) }
export fn dispose_child(index:i32,generation:i64) -> bool {
    var handle=owner::child(state,index); if handle.generation!=generation { return false; }
    let accepted=owner::dispose_child(state,handle); if accepted { update(); } return accepted;
}export fn event_checked_scoped(id:i32,generation:i64,checked:i32) -> u64 { if !resumed || state.closed || checked<0 || checked>1 { return 0; }
    let instance=owner::event_instance(id);if instance<0 {return 0;}var handle=owner::child(state,instance);if event_generation(handle.slot)!=generation {return 0;}handle.generation=generation;let mask=owner::stage_scoped_with_publish(state,id,handle,[],false,checked) { ignored => update() };if state.writes.mask!=0 {host_schedule_flush();}return mask;}
fn reset_pending() -> bool { false }
fn event_generation(index:i32) -> i64 { owner::child(state,index).generation }
fn publish(dirty: u64, leaf_dirty: u64 = 0) {
    let s: const async_parent_child_model::State& = image[0];
    var text: u8[>..] = [];
    if owner::child(state,0).slot>=0 {
    if (true) && (((dirty & 2) != 0) || ((dirty & 0) != 0 && (leaf_dirty & 0) != 0)) {
        text.clear(); format(text, s.v1);
        host_text(0, text);
    }
    }
    if owner::child(state,1).slot>=0 {
    if (true) && (((dirty & 4) != 0) || ((dirty & 0) != 0 && (leaf_dirty & 0) != 0)) {
        text.clear(); format(text, s.v2);
        host_text(1, text);
    }
    }
    if owner::child(state,2).slot>=0 {
    if (true) && (((dirty & 8) != 0) || ((dirty & 0) != 0 && (leaf_dirty & 0) != 0)) {
        text.clear(); format(text, s.v3);
        host_text(2, text);
    }
    }
    if owner::child(state,3).slot>=0 {
    if (true) && (((dirty & 16) != 0) || ((dirty & 0) != 0 && (leaf_dirty & 0) != 0)) {
        text.clear(); format(text, s.v4);
        host_text(3, text);
    }
    }
    run_effects(dirty);
}
fn run_effects(dirty: u64) {
    if !resumed || image[0].active == 0 { return; }
    let s: const async_parent_child_model::State& = image[0];
}
fn main() {}
```


**`async_trace_fixture.goose`**

```goose
import std;
import os;
import async_parent_child_model from "./compile/model";
import async_parent_child_model_owner from "./compile/owner";
import async_parent_child_model_tasks from "./compile/tasks";
import async_parent_child_model_support from "./compile/support";
import async_tasks from "../../../packages/runtime/tasks";
namespace model = async_parent_child_model;
namespace view = async_parent_child_model_owner;
namespace q = async_tasks;
fn drain(state: view::Owner&, tokens: q::Token[16]&, count: i64&, trace: u8[>..]&) {
    loop { let work, ok = view::take_work(state); if !ok { break; }
        if work.kind == q::START { assert(count < 16); tokens[count] = work.ticket; count++; format(trace, "start owner=", work.ticket.owner, " slot=", work.ticket.slot, " store=", work.ticket.store, " gen=", work.ticket.generation, " key=", work.request.key, "\n"); }
    }
}
fn complete_one(state: view::Owner&, token: q::Token, value: i64, trace: u8[>..]&, tokens: q::Token[16]&, count: i64&) {
    var body: u8[>..] = []; format(body, value);
    let accepted = view::complete(state, token, 200, body);
    assert(accepted);
    format(trace, "complete owner=", token.owner, " slot=", token.slot, " store=", token.store, " gen=", token.generation, " accepted=", accepted, "\n"); assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace)); drain(state, tokens, count, trace);
}
var state = view::empty();
fn main() {
    state = view::begin(0); var tokens: q::Token[16] = [q::Token{};16]; var count: i64 = 0; var trace: u8[>..] = [];
    drain(state, tokens, count, trace); assert(write_file("build/compilation/async-static/dispatch-initial.txt", trace)); assert(count == 8);
    complete_one(state, tokens[7], 34, trace, tokens, count); complete_one(state, tokens[1], 4, trace, tokens, count);
    complete_one(state, tokens[5], 24, trace, tokens, count); complete_one(state, tokens[0], 3, trace, tokens, count);
    complete_one(state, tokens[6], 33, trace, tokens, count); complete_one(state, tokens[3], 14, trace, tokens, count);
    complete_one(state, tokens[4], 23, trace, tokens, count); complete_one(state, tokens[2], 13, trace, tokens, count);
    assert(state.has_view && state.status == q::SUCCEEDED && model::valid(state.published));
    assert(state.published.v1 == 14 && state.published.v2 == 54 && state.published.v3 == 94 && state.published.v4 == 134);
    format(trace, "before-render status=", state.status, " has_view=", state.has_view, " valid=", model::valid(state.published), " values=", state.published.v1, ",", state.published.v2, ",", state.published.v3, ",", state.published.v4, "\n");
    assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
    var html: u8[>..] = []; model::html(html, state.published); trace.append("render model::html\n");
    assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
    assert(write_file("build/compilation/async-static/execution.html", html)); assert(write_file("build/compilation/async-static/dispatch-trace.txt", trace));
}
```


**`dispatch-trace.txt`**

```text
start owner=3 slot=1 store=1 gen=1 key=3
start owner=3 slot=2 store=1 gen=1 key=4
start owner=5 slot=1 store=1 gen=1 key=13
start owner=5 slot=2 store=1 gen=1 key=14
start owner=7 slot=1 store=1 gen=1 key=23
start owner=7 slot=2 store=1 gen=1 key=24
start owner=9 slot=1 store=1 gen=1 key=33
start owner=9 slot=2 store=1 gen=1 key=34
complete owner=9 slot=2 store=1 gen=1 accepted=true
complete owner=3 slot=2 store=1 gen=1 accepted=true
complete owner=7 slot=2 store=1 gen=1 accepted=true
complete owner=3 slot=1 store=1 gen=1 accepted=true
complete owner=9 slot=1 store=1 gen=1 accepted=true
complete owner=5 slot=2 store=1 gen=1 accepted=true
complete owner=7 slot=1 store=1 gen=1 accepted=true
complete owner=5 slot=1 store=1 gen=1 accepted=true
before-render status=2 has_view=true valid=true values=14,54,94,134
render model::html
```
<!-- /gandr:example -->

## Why the two requests start together

In loadPair, `let first = fetchNumber(id)` names the eventual result. It does not block the whole function until the response arrives. The next request uses only id, so the compiler can start it immediately too. The expression `first + second` is the join: it cannot run until both values are ready. You do not write a Promise.all wrapper around these independent calls.

The compiler knows these calls are asynchronous from their async declarations. An ordinary blocking function is not automatically made nonblocking; an external I/O adapter must use the host's asynchronous capabilities.

## JavaScript and GSX, side by side

These are real source files, not alternate pseudocode. The JavaScript functions take fetchNumber as a parameter so the checks can control exactly when each request resolves. All three versions produce the same arithmetic result; their startup order is the difference.

<!-- gandr:example {"ref":"AsyncComparisonPlayer"} -->
```javascript
// A sequential JavaScript version: the second request starts after the first.
export async function loadPair(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = await fetchNumber(id + 1);
  return (first + second) * 2;
}
```

```javascript
// The concurrent JavaScript version: both independent requests start together.
export async function loadPair(id, fetchNumber) {
  const [first, second] = await Promise.all([
    fetchNumber(id),
    fetchNumber(id + 1),
  ]);
  return (first + second) * 2;
}
```

```gsx
// Canonical async request pipeline for the compilation comparison.
extern async fn fetchNumber(id: i64) -> i64;

async fn loadPair(id: i64) -> i64 {
    let first = fetchNumber(id);
    let second = fetchNumber(id + 1);
    return (first + second) * 2;
}

async fn App(id: i64) -> i64 {
    return loadPair(id);
}
```
<!-- /gandr:example -->

The sequential JavaScript version is normal language behavior, not a limitation that Solid adds. A React or Solid application can use the Promise.all version, and Solid2 can declare separate eager memos. Gandr supplies the scheduling for these independent async let bindings. Use explicit await in GSX when you actually require sequencing. A request that needs the first result must still wait in every version.

## Dependency ordering in ordinary functions

Each JavaScript comparison is also a real source file executed with controlled
promise completions. Its fetchNumber parameter supplies a deterministic request
adapter. The Code displays come from those tested files; JavaScript expresses
the same successful dependency order with explicit promise wiring. Failure and
cancellation rules are discussed separately.

### A synchronous helper does not stop independent work

The following examples are complete files compiled and executed with controlled
completions on native and Wasm targets. The numeric request inputs make the
dependency order visible; these are not latency measurements or real database
calls. The extern declaration connects fetchNumber to the same ordinary-Goose
capability adapter as the compiled-functions example.

<!-- gandr:example {"ref":"ExampleAsyncDependenciesSource"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

fn twice(value: i64) -> i64 {
    return value * 2;
}

async fn App(id: i64) -> i64 {
    let a = twice(fetchNumber(id));
    let b = fetchNumber(id + 1);
    return a + b;
}
```
<!-- /gandr:example -->

Both fetchNumber calls start before either completes. Wrapping the first call
in twice does not prevent the second declaration from starting. The compiler
retains the pending computation for a, then advances to the independent b.
Once the first result arrives, twice runs with that resolved value. It does
not enter early and pause inside its body. The final addition waits for both a
and b. Completion order can differ from declaration order without changing which
result belongs to which name.

This is dependency scheduling, not unrestricted reordering of ordinary Goose
code. Synchronous CPU work still executes on the current worker and can delay
other work if it runs for a long time.

Equivalent successful JavaScript scheduling uses the same `id` and `id + 1`
inputs. Both promises are started before either result is awaited:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile6Source"} -->
```javascript
function twice(value) {
  return value * 2;
}

export async function App(id, fetchNumber) {
  const a = fetchNumber(id).then(twice);
  const b = fetchNumber(id + 1);
  const [aValue, bValue] = await Promise.all([a, b]);
  return aValue + bValue;
}
```
<!-- /gandr:example -->

### A pipeline can advance before a sibling finishes

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile1Source"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = fetchNumber(id);
    let sibling = fetchNumber(id + 1);
    let next = fetchNumber(first);
    return next + sibling;
}
```
<!-- /gandr:example -->

The first and sibling requests start together. The next request needs first,
so it waits for that value only. It does not wait for sibling. In the controlled
check, requests 10 and 11 start; request 10 returns the value 20, which starts
request 20 while request 11 is still pending. The number 20 is the returned
value used as the next input, not an elapsed time. The final addition is the
join for next and sibling.

There is no whole-stage barrier between the first two declarations and the
third. A JavaScript implementation can express this with promise chaining too;
Gandr makes it part of these async function bindings without explicit promise
plumbing. Independent work is overlapped, not necessarily run on separate CPU
threads.

The matching JavaScript starts both first-stage calls, then starts `next` when
the promise for `first` resolves:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile7Source"} -->
```javascript
export async function App(id, fetchNumber) {
  const first = fetchNumber(id);
  const sibling = fetchNumber(id + 1);
  const next = first.then(value => fetchNumber(value));
  const [nextValue, siblingValue] = await Promise.all([next, sibling]);
  return nextValue + siblingValue;
}
```
<!-- /gandr:example -->

### Arguments to one synchronous call can start together

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile2Source"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

fn add(left: i64, right: i64) -> i64 {
    return left + right;
}

async fn App(id: i64) -> i64 {
    return add(fetchNumber(id), fetchNumber(id + 1));
}
```
<!-- /gandr:example -->

Both argument requests start before add is invoked, even though they appear
inside one return expression. add runs only after both argument values are
ready. Passing the same request arguments twice would still start two separate
operations: this model does not imply request deduplication or caching.

The equivalent JavaScript evaluates both argument promises before invoking
`add`:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile8Source"} -->
```javascript
function add(left, right) {
  return left + right;
}

export async function App(id, fetchNumber) {
  const left = fetchNumber(id);
  const right = fetchNumber(id + 1);
  const [a, b] = await Promise.all([left, right]);
  return add(a, b);
}
```
<!-- /gandr:example -->

### Explicit await deliberately sequences later work

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile3Source"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let first = await fetchNumber(id);
    let second = fetchNumber(id + 1);
    return first + second;
}
```
<!-- /gandr:example -->

Here only the first request starts initially. Explicit await prevents the
second declaration from being reached until the first finishes. Use it when
sequencing is required, even if the later request's arguments do not depend on
the earlier result. The worker remains available for other tasks while this
function is suspended.

The same explicit barrier in JavaScript reaches the second call only after the
first result is available:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile9Source"} -->
```javascript
export async function App(id, fetchNumber) {
  const first = await fetchNumber(id);
  const second = fetchNumber(id + 1);
  return first + await second;
}
```
<!-- /gandr:example -->

### An unresolved branch preserves control flow

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile4Source"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let condition = fetchNumber(id);
    if condition > 0 {
        return fetchNumber(id + 1);
    }
    return fetchNumber(id + 2);
}
```
<!-- /gandr:example -->

Only the condition request starts initially. The if waits for its condition,
and only the selected request starts. The compiler does not speculate both
branches or move later statements through an unresolved ordinary if. Put known
independent declarations before that branch when their work should start early.

The matching JavaScript resolves the same condition and selects the same
`id + 1` or `id + 2` request:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile10Source"} -->
```javascript
export async function App(id, fetchNumber) {
  const condition = await fetchNumber(id);
  if (condition > 0) return await fetchNumber(id + 1);
  return await fetchNumber(id + 2);
}
```
<!-- /gandr:example -->

### An unused result is still owned work

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile5Source"} -->
```gsx
extern async fn fetchNumber(id: i64) -> i64;

async fn App(id: i64) -> i64 {
    let unused = fetchNumber(id);
    let used = fetchNumber(id + 1);
    return used;
}
```
<!-- /gandr:example -->

Both requests start, but the function does not finish merely because used is
ready. It joins its unfinished owned request too. If that unused request fails,
the function fails rather than silently discarding the error. An unused binding
is not fire-and-forget work. This concerns function completion; it does not mean
a renderer must hold an entire page until every component finishes.

JavaScript can start the same `unused` and `used` operations eagerly and
explicitly join them before returning the second result:

<!-- gandr:example {"ref":"ExampleAsyncDependenciesFile11Source"} -->
```javascript
export async function App(id, fetchNumber) {
  const unused = fetchNumber(id);
  const used = fetchNumber(id + 1);
  const [, value] = await Promise.all([unused, used]);
  return value;
}
```
<!-- /gandr:example -->

This matches successful startup and completion order. Returning used alone
would not join unused. Promise.all observes both operations, but rejects as soon
as one fails; it does not cancel or drain unfinished operations. Matching the
structured failure policy requires explicit cancellation and settlement logic.

This also explains a function-boundary consequence: extracting these operations
into an async helper that returns used does not make used available to its caller
before the helper's owned work finishes. Keeping the declarations in the caller
allows a computation depending only on used to advance while unused is pending.
Moving code into a helper can therefore change concurrency under the current
completion rule.

Browse [all six files](../../../examples/async_dependencies/Wrapped.gsx) together. Each is its
own standalone async program. Their native/Wasm checks control completion order
and verify the startup and joining behavior described here.

## What the compiler does

First, the compiler identifies the statically known component instances and their signals. Two Metric tags create two distinct instances, even though they use the same function definition. The compiler emits their input expressions and async initializers into generated component setup. Finding those instances does not wait for the renderer to serialize their HTML. In this profile, the compiler expands the known component tree during the build. The HTML serializer does not call Metric, wait for its request, then discover the next child.

Next, it lowers async functions into resumable frames. A frame records which steps have started, which results are ready and what must happen next. The two independent calls inside loadPair become separately startable task operations; the addition that uses their results waits for both. This is where dependency ordering becomes executable code. Ordinary synchronous expressions still run directly; they do not each become a background worker.

Look in generated/async_parent_child_model_owner.goose for begin and service. The generated service function checks ready inputs and starts each eligible async initializer. In generated/async_parent_child_model_tasks.goose, the generated function steps start the external calls and retain their continuation state when results are pending.

## What the runtime and event loop do

Starting the page calls the generated begin function. It initializes component state and services ready work. Every eligible initializer can advance until it needs an unavailable result. A pending request stores its continuation and yields; it does not block the thread while waiting for the network.

The task layer queues start commands for the host I/O adapter. The host submits those operations to its nonblocking transport. When a response arrives, the event loop delivers its completion to the right task, services newly ready continuations and starts any work they have unlocked. Independent requests can remain in flight together on the same event-loop thread; overlap does not require one operating-system thread per component.

The walkthrough uses a controlled adapter to make the order reproducible. It records all eight start commands before supplying any completion, and before the first HTML rendering call. These are execution steps, not measured network latency or a promise of a particular millisecond startup time.

## Rendering consumes the results

Rendering is separate from starting requests. The generated model's html function serializes the state it is given; calling it is not what discovers these components or launches their requests. On the browser, completed updates similarly reach the DOM through the generated client bindings.

Loading and Reveal control what becomes visible while work is pending and in which order it is revealed. They are presentation rules layered over work that can already be running. The walkthrough tests dispatch without invoking rendering first, so this distinction is observable rather than implied.

## What still has to wait

A request whose input comes from another result must wait for that result. An ordinary if must resolve its condition before entering a branch; the unused branch is not started speculatively. An explicit await is a sequencing barrier. The compiler does not move arbitrary effects across these boundaries simply because a later request exists in the source.

A child whose required input is the parent's still-pending result also waits for that input. Early dispatch applies to reached work with ready inputs. It does not turn an actual data dependency into independent work.

## Read the recorded trace

Choose a trace file in the file list. The run first records the eight request starts with rendering still uncalled. The harness then completes requests in a controlled order, lets their continuations finish and finally renders the result. The fixture source is included alongside the trace so you can inspect the exact sequence and assertions.

This example uses the current static async component profile with four async signals. It demonstrates early dispatch and execution overlap, rather than a general dynamic component renderer or streaming HTTP response. For the full signal-to-DOM interaction, see [async signals](../../../examples/async/Signals.gsx). For update and cancellation behavior, see [async component lifecycle](ownership.md).


## How this compares with Solid2

Early concurrent requests and separate visibility rules are also available in Solid2. Its memos start eagerly by default; visiting component A before B does not imply waiting for A's response before starting B. See Solid's [createMemo reference](https://docs.solidjs.com/reference/solid-js/reactivity/create-memo/).

Gandr's useful language-level difference is automatic scheduling of independent async let bindings. Sequential JavaScript await statements can serialize requests; a Solid developer can achieve overlap with separate eager memos, upfront requests or Promise.all. Solid also documents a more specific waterfall: reading a pending value can stop execution before a later request is reached. See its [waterfall guidance](https://docs.solidjs.com/reference/solid-js/diagnostics/async-waterfall/) and [SSR counterpart](https://docs.solidjs.com/reference/solid-js/diagnostics/ssr-boundary-waterfall/). We do not claim a universal speedup or that every Solid waterfall disappears in Gandr. Actual input dependencies, branch decisions and explicit sequencing still matter here.

Gandr's tradeoffs are substantial today: this walkthrough uses four async
signals, while the current widened static async-view profile accepts up to
eight;
both remain limited to known static instances and restricted argument/result
types. The profile does not provide general compiler-generated streaming SSR.
Solid2 supports a much broader JavaScript component model and already exposes
streaming rendering. Our current runtime also uses bounded readiness scans;
preparing the graph does not make scheduling bookkeeping free. These are
implementation limits, not advantages of our language.
