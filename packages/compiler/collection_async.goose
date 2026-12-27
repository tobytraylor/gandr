// Per-generation task ownership for the shared collection renderer.
namespace collection_async;
import std;
import common;

fn runtime(function: i64, record: gs::Text, argument: gs::Text, handled: bool, reset_events: const i64[:]) -> gs::Text {
    var out: u8[>..] = [];
    out.append("""
struct __GsxAsyncRow {
    generation:i64=0, owner:i64=0, phase:i32=0,
    result:i64=0, candidate:i64=0, ready:bool=false,
    previous_result:i64=0, previous_ready:bool=false, refresh_requested:bool=false,
""");
    format(out, "argument:i64=0,published_item:", gs::view(record), "=", gs::view(record), "{},\n");
    if handled { out.append("error_visible:bool=false,previous_error_visible:bool=false,error_epoch:i64=0,previous_error_epoch:i64=0,error_info:failures::FailureInfo=failures::FailureInfo{},previous_error_info:failures::FailureInfo=failures::FailureInfo{},candidate_error:failures::FailureInfo=failures::FailureInfo{},\n"); }
    out.append("""
    program:tasks::Program=tasks::empty(),
}
var __gsx_async_rows:__GsxAsyncRow[>..]=[];
var __gsx_async_retained:bool[>..]=[];
var __gsx_async_now:i64=0;
var __gsx_async_busy=false;
extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:])->bool;
extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);
extern fn task_host_cancel_scope(owner:i64);
extern fn task_host_continue(owner:i64);
extern fn task_host_body(out:u8[>..]&);
extern fn task_host_result(bytes:const u8[:]);
fn __gsx_async_live(index:i64)->bool {
    index>=0 && index<__gsx_async_rows.len && index<plan.slots.len &&
    plan.slots[index].active && __gsx_async_rows[index].owner!=0 &&
    __gsx_async_rows[index].generation==plan.slots[index].generation
}
fn __gsx_async_request_refresh(index:i64,generation:i64)->bool {
    if disposed || __gsx_async_busy || !__gsx_async_live(index) ||
        __gsx_async_rows[index].generation!=generation ||
        (__gsx_async_rows[index].phase!=1 && __gsx_async_rows[index].phase!=2) {return false;}
    __gsx_async_rows[index].refresh_requested=true; return true;
}
fn __gsx_async_drain_one(index:i64) {
    loop {
        let work,present=q::take_work(__gsx_async_rows[index].program.scope);
        if !present {break;}
        let ticket=work.ticket;
        if work.kind==q::CANCEL_SCOPE {task_host_cancel_scope(ticket.owner);}
        else if work.kind==q::CANCEL {task_host_cancel(ticket.owner,ticket.slot,ticket.generation,ticket.store);}
        else if work.kind==q::CONTINUE {task_host_continue(ticket.owner);}
        else {
            let started=task_host_start(ticket.owner,ticket.slot,ticket.generation,ticket.store,work.request.operation,work.request.key,work.request.bytes[..work.request.size]);
            if disposed {return;}
            if !started {
                q::reject(__gsx_async_rows[index].program.scope,ticket,q::Error{kind:q::TRANSPORT,code:503});
                tasks::service(__gsx_async_rows[index].program);
            }
        }
    }
}
fn __gsx_async_stop_one(index:i64) {
    if __gsx_async_rows[index].phase==0 {return;}
    __gsx_async_rows[index].phase=3;
    tasks::dispose(__gsx_async_rows[index].program);
    __gsx_async_drain_one(index);
    __gsx_async_rows[index].phase=0;
}
fn __gsx_async_dispose() {
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase!=0 {
            __gsx_async_rows[index].phase=3;
            tasks::dispose(__gsx_async_rows[index].program);
        }
    }
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase==3 {
            __gsx_async_drain_one(index); __gsx_async_rows[index].phase=0;
        }
    }
}
fn __gsx_async_fail(index:i64,error:q::Error) {
    if disposed {return;}
    let owner=__gsx_async_rows[index].owner;
    let generation=__gsx_async_rows[index].generation;
    disposed=true; diagnostic_code=3;
    __gsx_async_dispose();
    var message:u8[>..]=[];
    format(message,"{\"type\":\"collection-row-error\",\"unhandled\":true,\"owner\":\"",owner,"\",\"slot\":",index,",\"generation\":\"",generation,"\",\"kind\":",error.kind,",\"code\":",error.code,"}");
    task_host_result(message);
}
fn __gsx_async_progress()->bool {
    if disposed || __gsx_async_busy {return false;}
    __gsx_async_busy=true;
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase!=0 {__gsx_async_drain_one(index);}
        if disposed {__gsx_async_busy=false; return false;}
    }
    var changed=false;
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase!=1 || !__gsx_async_live(index) {continue;}
        let status=__gsx_async_rows[index].program.outcome.status;
        if status==q::SUCCEEDED {
            __gsx_async_rows[index].candidate=__gsx_async_rows[index].program.outcome.value;
            __gsx_async_rows[index].phase=2; changed=true;
        } else if status==q::CANCELLED {__gsx_async_stop_one(index);}
        else if status!=q::PENDING {
            let failure=__gsx_async_rows[index].program.outcome.error;
            if __gsx_async_handle_failure(index,failure) {changed=true;}
            else {__gsx_async_busy=false; return false;}
        }
    }
    __gsx_async_busy=false; return changed;
}
fn __gsx_async_retire(keys:const i64[:]) {
    __gsx_async_retained.resize(plan.slots.len,false);
    for index in plan.order {__gsx_async_retained[index]=false;}
    for wanted in keys {let index=gx_collection::find_slot(plan,wanted); if index>=0 {__gsx_async_retained[index]=true;}}
    for index in plan.order {
        if !__gsx_async_retained[index] && index<__gsx_async_rows.len && __gsx_async_rows[index].phase!=0 {
            __gsx_async_rows[index].phase=3; tasks::dispose(__gsx_async_rows[index].program);
        }
    }
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase==3 {__gsx_async_drain_one(index); __gsx_async_rows[index].phase=0;}
    }
}
""");
    preparation(out, function, record, argument);
    out.append("""
export fn completed(owner:i64,slot:i32,generation:i64,store:i32,status:i32)->bool {
    if disposed || __gsx_async_busy {return false;}
    // Ticket slot/generation belong to the task, not the collection row.
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].owner!=owner || __gsx_async_rows[index].phase!=1 || !__gsx_async_live(index) {continue;}
        let ticket=q::Token{owner:owner,slot:slot,generation:generation,store:store};
        if !q::accepts(__gsx_async_rows[index].program.scope,ticket) || !__gsx_async_rows[index].program.scope.nodes[slot].dispatched {return false;}
        var body:u8[>..]=[]; task_host_body(body);
        let accepted=tasks::complete(__gsx_async_rows[index].program,ticket,status,body);
        let changed=__gsx_async_progress(); if changed && !disposed {gx_collection::host_schedule_flush();}
        return accepted;
    }
    return false;
}
export fn advance(value:i64)->bool {
    if disposed || __gsx_async_busy || value<__gsx_async_now {return false;}
    __gsx_async_now=value;
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase==1 && __gsx_async_live(index) {tasks::advance(__gsx_async_rows[index].program,value);}
    }
    let changed=__gsx_async_progress(); if changed && !disposed {gx_collection::host_schedule_flush();}
    return !disposed;
}
export fn deadline()->i64 {
    if disposed {return -1;}
    var due:i64=-1;
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].phase!=1 || !__gsx_async_live(index) {continue;}
        let next=q::deadline(__gsx_async_rows[index].program.scope);
        if next>=0 && (due<0 || next<due) {due=next;}
    }
    return due;
}
export fn continue_work(owner:i64)->bool {
    if disposed || __gsx_async_busy {return false;}
    for index in __gsx_async_rows.len {
        if __gsx_async_rows[index].owner!=owner || __gsx_async_rows[index].phase!=1 || !__gsx_async_live(index) {continue;}
        let accepted=tasks::continue_work(__gsx_async_rows[index].program);
        let changed=__gsx_async_progress(); if changed && !disposed {gx_collection::host_schedule_flush();}
        return accepted;
    }
    return false;
}
""");
    if handled { error_runtime(out, reset_events); }
    else { out.append("fn __gsx_async_handle_failure(index:i64,error:q::Error)->bool {__gsx_async_fail(index,error);return false;}\nfn __gsx_async_publish_error(index:i64)->bool {return false;}\n"); }
    return gs::store(out);
}

fn preparation(out: u8[>..]&, function: i64, record: gs::Text, argument: gs::Text) {
    format(out, "var __gsx_async_items:", gs::view(record), "[>..]=[];\nfn __gsx_async_prepare_and_publish(items:const ", gs::view(record), "[:])->bool {\n");
    out.append("""
if disposed {return false;}
assert(plan.slots.len<=32);
__gsx_async_rows.resize(plan.slots.len,__GsxAsyncRow{});
__gsx_async_busy=true;
for index,position in plan.order {
    let fresh=__gsx_async_rows[index].generation!=plan.slots[index].generation;
""");
    format(out, "    let argument=items[position].", gs::view(argument), ";\n");
    out.append("""
    if fresh || __gsx_async_rows[index].refresh_requested || __gsx_async_rows[index].argument!=argument {
        __gsx_async_stop_one(index); if disposed {break;}
        if fresh {__gsx_async_rows[index]=__GsxAsyncRow{generation:plan.slots[index].generation,published_item:items[position]};}
        __gsx_async_rows[index].phase=1;
        __gsx_async_rows[index].refresh_requested=false;
        __gsx_async_rows[index].argument=argument;
""");
    format(out, "        __gsx_async_rows[index].program=tasks::begin_arguments(", function, ",[argument],__gsx_async_now);\n");
    out.append("""
        __gsx_async_rows[index].owner=__gsx_async_rows[index].program.scope.owner;
        if disposed {__gsx_async_stop_one(index);break;}
    }
}
__gsx_async_busy=false;
if disposed {return false;}
__gsx_async_progress(); if disposed {return false;}
var changed=false; __gsx_async_items.clear();
for index,position in plan.order {
    let prior_item=__gsx_async_rows[index].published_item;
    __gsx_async_rows[index].previous_ready=__gsx_async_rows[index].ready;
    __gsx_async_rows[index].previous_result=__gsx_async_rows[index].result;
    if __gsx_async_rows[index].phase==2 {
        __gsx_async_rows[index].ready=true;
        __gsx_async_rows[index].result=__gsx_async_rows[index].candidate;
    }
""");
    format(out, "    if __gsx_async_rows[index].phase==4 && items[position].", gs::view(argument), "!=__gsx_async_rows[index].published_item.", gs::view(argument), " {__gsx_async_rows[index].ready=false;}\n");
    format(out, "    if __gsx_async_rows[index].phase==2 || __gsx_async_rows[index].phase==4 || items[position].", gs::view(argument), "==__gsx_async_rows[index].published_item.", gs::view(argument), " { __gsx_async_rows[index].published_item=items[position]; }\n");
    out.append("""
    if __gsx_async_publish_error(index) ||
        __gsx_async_rows[index].ready!=__gsx_async_rows[index].previous_ready ||
        __gsx_async_rows[index].result!=__gsx_async_rows[index].previous_result ||
        !same_row(prior_item,__gsx_async_rows[index].published_item) {changed=true;}
    __gsx_async_items.push(__gsx_async_rows[index].published_item);
}
return changed;
}
""");
}

fn error_runtime(out: u8[>..]&, reset_events: const i64[:]) {
    out.append("""
fn __gsx_async_handle_failure(index:i64,error:q::Error)->bool {
    let info,projectable=failures::default_projection(error);
    if !projectable {__gsx_async_fail(index,error);return false;}
    assert(failures::valid_info(info));
    __gsx_async_rows[index].candidate_error=info;
    __gsx_async_rows[index].phase=4; return true;
}
fn __gsx_async_error_changed(index:i64)->bool {
    return __gsx_async_rows[index].error_visible!=__gsx_async_rows[index].previous_error_visible ||
        __gsx_async_rows[index].error_epoch!=__gsx_async_rows[index].previous_error_epoch;
}
fn __gsx_async_publish_error(index:i64)->bool {
    __gsx_async_rows[index].previous_error_visible=__gsx_async_rows[index].error_visible;
    __gsx_async_rows[index].previous_error_epoch=__gsx_async_rows[index].error_epoch;
    __gsx_async_rows[index].previous_error_info=__gsx_async_rows[index].error_info;
    if __gsx_async_rows[index].phase==4 {
        __gsx_async_rows[index].error_visible=true;
        __gsx_async_rows[index].error_epoch=__gsx_async_rows[index].owner;
        __gsx_async_rows[index].error_info=__gsx_async_rows[index].candidate_error;
    } else if __gsx_async_rows[index].phase==2 {
        __gsx_async_rows[index].error_visible=false;
        __gsx_async_rows[index].error_epoch=0;
        __gsx_async_rows[index].error_info=failures::FailureInfo{};
    }
    return __gsx_async_error_changed(index);
}
export fn event_error(id:i32,slot:i32,generation:i64,epoch:i64)->bool {
    var allowed=false;
""");
    for id in reset_events { format(out, "if id==", id, " {allowed=true;}\n"); }
    out.append("""
    let index=slot as i64;
    if !allowed || disposed || __gsx_async_busy || !__gsx_async_live(index) ||
        __gsx_async_rows[index].generation!=generation ||
        __gsx_async_rows[index].phase!=4 || !__gsx_async_rows[index].error_visible ||
        __gsx_async_rows[index].error_epoch!=epoch || __gsx_async_rows[index].owner!=epoch ||
        __gsx_async_rows[index].refresh_requested {return false;}
    // Consume this failed attempt before the queued flush starts replacement
    // work. A repeated click cannot enqueue a second retry of the same cap.
    __gsx_async_rows[index].refresh_requested=true;
    gx_collection::host_schedule_flush(); return true;
}
""");
}
