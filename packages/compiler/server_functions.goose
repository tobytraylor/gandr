// Native registry and transport adapter for the bounded scalar server-function profile.
namespace server_function_compiler;
import std;
import common;
import async;
import sha256;
import json;
fn signature(typ: i32) -> gs::Text {
    var result = gs::type_name(typ);
    // Include enum membership in the endpoint identity. A renamed or
    // extended enum must never silently reuse an old RPC route.
    if typ >= gs::ENUM_BASE {
        result = gs::cat(result, gs::store("{")); var member = gs::imported_enums[typ - gs::ENUM_BASE].members.head;
        while member >= 0 { let item = gs::imported_members[gs::edges[member].value]; result = gs::cat(result, item.name, gs::store("="), gs::number(item.value), gs::store(",")); member = gs::edges[member].next; }
        result = gs::cat(result, gs::store("}"));
    }
    if typ >= gs::RECORD_BASE && typ < gs::ENUM_BASE {
        result = gs::cat(result, gs::store("{")); var p = gs::records[typ - gs::RECORD_BASE].fields.head;
        while p >= 0 { let member = gs::nodes[gs::edges[p].value]; result = gs::cat(result, member.text, gs::store(":"), gs::type_name(member.a as i32), gs::store(",")); p = gs::edges[p].next; }
        result = gs::cat(result, gs::store("}"));
    }
    return result;
}
fn prepare(module: gs::Text, schema: gs::Text) {
    for f, i in async_compiler::functions {
        if !f.server { continue; }
        var identity: u8[>..] = []; format(identity, if f.mutation { "gsx-action-v1\n" } else if async_compiler::wire_v5() { "gsx-rpc-v2\n" } else { "gsx-rpc-v1\n" }, gs::view(module), "\n", gs::view(f.name), "\n(");
        for p in f.public_arity { if p > 0 { identity.push(','); } identity.append(gs::view(signature(async_compiler::parameter_type(f, async_compiler::parameter_index(f, p))))); } format(identity, ")->", gs::view(signature(f.result_type)));
        let hash = sha256::hex(identity);
        async_compiler::server_urls[i] = gs::cat(gs::store(if async_compiler::wire_v5() { "/_gsx/rpc/v5/" } else { "/_gsx/rpc/" }), schema, gs::store("/"), gs::store(hash[..24]));
    }
}
fn manifest() -> u8[>..] {
    var out: u8[>..] = []; out.append(if async_compiler::wire_v5() { "{\"format\":5,\"profile\":\"typed-server-functions-v5\",\"requestBytes\":384,\"functions\":[" } else { "{\"format\":4,\"profile\":\"typed-server-functions-v4\",\"functions\":[" }); var first = true;
    for f, i in async_compiler::functions {
        if !f.server { continue; } if !first { out.push(','); } first = false;
        out.append("{\"name\":"); json::format_string(out, gs::view(f.name)); out.append(",\"kind\":"); json::format_string(out, if f.mutation { "action" } else { "read" }); out.append(",\"url\":"); json::format_string(out, gs::view(async_compiler::server_urls[i]));
        format(out, ",\"function\":", i, ",\"arguments\":["); for p in f.public_arity { if p > 0 { out.push(','); } json::format_string(out, gs::view(gs::type_name(async_compiler::parameter_type(f, async_compiler::parameter_index(f, p))))); } out.append("],\"result\":"); json::format_string(out, gs::view(gs::type_name(f.result_type))); out.push('}');
    }
    out.append("],\"records\":["); var first_record = true;
    for record, record_index in gs::records {
        if !first_record { out.push(','); } first_record = false; out.append("{\"name\":"); json::format_string(out, gs::view(record.name)); out.append(",\"fields\":["); var p = record.fields.head; var first_field = true;
        while p >= 0 { if !first_field { out.push(','); } first_field = false; let member = gs::nodes[gs::edges[p].value]; out.append("{\"name\":"); json::format_string(out, gs::view(member.text)); out.append(",\"type\":"); json::format_string(out, gs::view(gs::type_name(member.a as i32))); out.push('}'); p = gs::edges[p].next; }
        format(out, "],\"type\":", gs::RECORD_BASE + record_index, "}");
    }
    out.append("],\"limits\":{\"textBytes\":256,\"recordFields\":8,\"resultBytes\":4096}}\n"); return out;
}
fn emit(module: gs::Text, tasks: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    format(out, "namespace ", gs::view(module), ";\nimport std;\nimport ", gs::view(tasks), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_frames;\nimport async_tasks.async_values;namespace av=async_values;\nnamespace model=", gs::view(tasks), "; namespace q=async_tasks;\n");
    var needs_context = false; for f in async_compiler::functions { if f.server && f.context { needs_context = true; } }
    if needs_context || async_compiler::native_host { format(out, "import ", gs::view(async_compiler::support_namespace), ";\n"); }
    out.append("fn select(path:const u8[:]) -> i32 {\n");
    for f, i in async_compiler::functions { if f.server { format(out, "    if path==", gs::view(gs::quoted(async_compiler::server_urls[i])), " { return ", i, "; }\n"); } }
    out.append("    return -1;\n}\nfn arity(function:i32) -> i64 {\n");
    for f, i in async_compiler::functions { if f.server { format(out, "    if function==", i, " { return ", f.public_arity, "; }\n"); } }
    out.append("    return 0;\n}\n");
    out.append("fn argument_type(function:i32,index:i64) -> i32 {\n");
    for f, i in async_compiler::functions { if f.server {
        for p in f.public_arity { format(out, "    if function==", i, " && index==", p, " { return ", async_compiler::parameter_type(f, async_compiler::parameter_index(f, p)), "; }\n"); }
    } }
    format(out, "    return ", gs::INT_TYPE, ";\n}\n");
    out.append("fn context_required(function:i32) -> bool {\n");
    for f, i in async_compiler::functions { if f.server && async_compiler::requires_context(i) { format(out, "    if function==", i, " { return true; }\n"); } }
    out.append("    return false;\n}\n");
    out.append("""
extern fn r_now() -> i64;
extern fn r_get(id:i64,tag:i32,port:i32,path:const u8[:]) -> bool;
extern fn r_timer(id:i64,tag:i32,delay:i64) -> bool;
extern fn r_cancel(id:i64,tag:i32) -> bool;
extern fn r_request_body(id:i64,out:u8[>..]&) -> bool;
extern fn r_reply_type(id:i64,status:i32,mime:i32,body:const u8[:]) -> bool;
struct Binding { tag:i32=0,ticket:q::Token=q::Token{},continuation:bool=false }
struct Frame { id:i64=0,port:i32=0,function:i32=-1,program:model::Program=model::empty(),next:i32=1,bindings:Binding[64]=[Binding{};64] }
var frames:Frame[16];
fn drain(f:Frame&) {
    loop {
        let w,ok=q::take_work(f.program.scope); if !ok { break; }
        if w.kind==q::CANCEL_SCOPE {
            for i in 64 { if f.bindings[i].tag!=0 { r_cancel(f.id,f.bindings[i].tag); f.bindings[i]=Binding{}; } }
        } else if w.kind==q::CANCEL {
            for i in 64 { if f.bindings[i].tag!=0 && q::same(f.bindings[i].ticket,w.ticket) { r_cancel(f.id,f.bindings[i].tag); f.bindings[i]=Binding{}; } }
        } else if w.kind==q::CONTINUE {
            if f.next<=0 || f.next>=0x7fffffff || f.bindings[f.next%64].tag!=0 || !f.program.yielded {
                async_frames::stop(f.program,q::FAILED,q::Error{kind:q::CAPACITY}); model::service(f.program); continue;
            }
            let tag=f.next; f.next++;
            f.bindings[tag%64]=Binding{tag:tag,ticket:w.ticket,continuation:true};
            if !r_timer(f.id,tag,0) {
                f.bindings[tag%64]=Binding{}; async_frames::stop(f.program,q::FAILED,q::Error{kind:q::TRANSPORT,code:503}); model::service(f.program);
            }
        } else {
            if w.request.operation!=1 || f.next<=0 || f.next>=0x7fffffff || f.bindings[f.next%64].tag!=0 {
                q::reject(f.program.scope,w.ticket,q::Error{kind:q::CAPACITY}); model::service(f.program); continue;
            }
            let tag=f.next; f.next++;
            f.bindings[tag%64]=Binding{tag:tag,ticket:w.ticket};
            if !r_get(f.id,tag,f.port,w.request.bytes[..w.request.size]) {
                f.bindings[tag%64]=Binding{}; q::reject(f.program.scope,w.ticket,q::Error{kind:q::TRANSPORT,code:503}); model::service(f.program);
            }
        }
    }
}
fn publish(f:Frame&) {
    drain(f); r_cancel(f.id,-1);
    let result=f.program.outcome;
    if result.status==q::PENDING {
        let due=q::deadline(f.program.scope);
        if due>=0 && !r_timer(f.id,-1,max(0,due-r_now())) { model::dispose(f.program); drain(f); r_reply_type(f.id,503,0,"server function capacity"); }
        return;
    }
    if result.status!=q::SUCCEEDED { r_reply_type(f.id,if result.status==q::TIMED_OUT { 504 } else { 502 },0,"server function failed"); return; }
    var body:u8[>..]=[];
    if !model::encode_result(body,f.program,f.function) { r_reply_type(f.id,502,0,"invalid server result"); return; }
    r_reply_type(f.id,200,5,body);
}
fn decode_legacy(body:const u8[:],function:i32) -> i64[>..],bool {
    let expected=arity(function);
    var args:i64[>..]=[]; var count:i64=0; var start:i64=0;
    if expected<0 { return args,false; }
    args.resize(expected,0);
    if expected==0 { return args,body.len==0; }
    for end in body.len+1 {
        if end<body.len && body[end]!='\n' { continue; }
        if count>=expected { return args,false; }
        let text=body[start..end];
        if argument_type(function,count)==2 {
            if text!="true" && text!="false" { return args,false; }
            args[count]=if text=="true" { 1 } else { 0 };
        } else {
            let value,ok=parse_int(text); var canonical:u8[>..]=[];
            if ok { format(canonical,value); } if !ok || text!=canonical { return args,false; }
            @@ENUM_LEGACY@@
            args[count]=value;
        }
        count++; start=end+1;
    }
    return args,count==expected;
}
fn decode_owned(body:const u8[:],function:i32) -> i64[>..],av::Store,bool {
    var args:i64[>..]=[];var payloads=av::Store{};var r=av::Reader{at:6};let expected=arity(function);
    if expected<0 || body.len<6 || body.len>384 || body[..6]!="GSXA1\n" {return args,payloads,false;}
    args.resize(expected,0);
    for p in arity(function) {
        let typ=argument_type(function,p);
        if typ==3 {let t=av::string(r,body);if !r.ok{return args,payloads,false;}args[p]=av::put_text(payloads,av::view(t));if args[p]==0{return args,payloads,false;}}
        else if typ==2 {args[p]=av::boolean(r,body);}
        @@ENUM_FRAMED@@
        @@RECORD_BRANCH@@
        else {args[p]=av::integer(r,body);}
        if !r.ok {return args,payloads,false;}
    }
    return args,payloads,r.ok&&r.at==body.len;
}
fn handle(id:i64,port:i32,path:const u8[:]) -> bool {
    let function=select(path); if function<0 { return false; }
    var body:u8[>..]=[];
    if !r_request_body(id,body) { r_reply_type(id,405,0,"POST required"); return true; }
    @@DECODE@@
    if !ok { r_reply_type(id,400,0,"invalid typed arguments"); return true; }
    @@CONTEXT_CHECK@@
    let slot=id%16; if frames[slot].id!=0 { r_reply_type(id,503,0,"server function admission full"); return true; }
    frames[slot]=Frame{id:id,port:port,function:function,program:model::begin_arguments(function,args[..arity(function)],r_now(),model::DEFAULT_TIMEOUT_MS,payloads,id)}; publish(frames[slot]); return true;
}
fn complete(id:i64,tag:i32,status:i32,body:const u8[:]) -> bool {
    let slot=id%16; if frames[slot].id!=id { return false; }
    var frame:Frame& = frames[slot];
    if tag>0 {
        let binding=frame.bindings[tag%64]; if binding.tag!=tag { return true; }
        model::advance(frame.program,r_now()); frame.bindings[tag%64]=Binding{};
        if binding.continuation { let owner_ok=frame.program.scope.active && frame.program.scope.owner==binding.ticket.owner; if status==200 && frame.program.outcome.status==q::PENDING && owner_ok && frame.program.yielded && !frame.program.scope.continuation { model::continue_work(frame.program); } else if status!=200 && frame.program.outcome.status==q::PENDING && owner_ok { async_frames::stop(frame.program,q::FAILED,q::Error{kind:q::TRANSPORT,code:status}); } }
        else { model::complete(frame.program,binding.ticket,status,body); }
        publish(frame); return true;
    }
    if tag < -1 || tag == 0 { return true; }
    model::advance(frame.program,r_now());
    publish(frame); return true;
}
fn closed(id:i64) {
    let slot=id%16; if frames[slot].id!=id { return; }
    model::dispose(frames[slot].program); drain(frames[slot]); frames[slot]=Frame{};
}
""");
    var context_code: u8[>..] = []; if needs_context { format(context_code, "    if context_required(function) && !", gs::view(async_compiler::support_namespace), "::context_valid(id,port) { r_reply_type(id,403,0,\"request context rejected\"); return true; }\n"); }
    var context_marker = "@@CONTEXT_CHECK@@"; var context_at = find(out, context_marker); assert(context_at >= 0); var with_context: u8[>..] = []; with_context.append(out[..context_at]); with_context.append(context_code); with_context.append(out[context_at + context_marker.len..]); out.clear(); out.append(with_context);
    if async_compiler::native_host {
        var hosted: u8[>..] = []; var at: i64 = 0;
        let cancel = "r_cancel(f.id,f.bindings[i].tag)";
        while at < out.len { let offset = find(out[at..], cancel); if offset < 0 { hosted.append(out[at..]); break; } hosted.append(out[at..at + offset]); format(hosted, "if f.bindings[i].continuation { r_cancel(f.id,f.bindings[i].tag); } else { ", gs::view(async_compiler::support_namespace), "::cancel(f.id,f.bindings[i].tag); }"); at += offset + cancel.len; }
        out.clear(); out.append(hosted); hosted.clear();
        let operation_check = "w.request.operation!=1 || "; let g = find(out, operation_check); assert(g >= 0); hosted.append(out[..g]); hosted.append(out[g + operation_check.len..]); out.clear(); out.append(hosted); hosted.clear();
        let request = "r_get(f.id,tag,f.port,w.request.bytes[..w.request.size])"; let r = find(out, request); assert(r >= 0); hosted.append(out[..r]); format(hosted, gs::view(async_compiler::support_namespace), "::start(f.id,tag,f.port,w.request)"); hosted.append(out[r + request.len..]); out.clear(); out.append(hosted);
    }
    // Record request decoding is emitted as literal typed branches.  The
    // generated server module must not depend on compiler-only gs:: AST data.
    var record_branch: u8[>..] = []; var first_record = true;
    for record, record_index in gs::records {
        if first_record { record_branch.append("else if typ=="); first_record = false; }
        else { record_branch.append("else if typ=="); }
        format(record_branch, gs::RECORD_BASE + record_index, " { if r.at>=body.len || body[r.at]!='R' { r.ok=false; } if r.ok { r.at++; if r.at>=body.len || body[r.at]!='\\n' { r.ok=false; } else { r.at++; } } var cells:i64[8]=[0;8];");
        var field = record.fields.head; var member_index: i64 = 0;
        while field >= 0 {
            let member = gs::nodes[gs::edges[field].value];
            if member.a == gs::STRING_TYPE { format(record_branch, " {let text=av::string(r,body);if r.ok {cells[", member_index, "]=av::put_text(payloads,av::view(text));if cells[", member_index, "]==0 {r.ok=false;}}}"); }
            else if member.a == gs::BOOL_TYPE { format(record_branch, " cells[", member_index, "]=av::boolean(r,body);"); }
            else { format(record_branch, " cells[", member_index, "]=av::integer(r,body);"); }
            member_index++; field = gs::edges[field].next;
        }
        format(record_branch, " if r.ok {args[p]=av::object(payloads,", gs::RECORD_BASE + record_index, ",cells[..", record.fields.count, "]);if args[p]==0 {r.ok=false;}} }\n");
    }
    if first_record { record_branch.append("/* no record parameters */\n"); }
    var record_marker = "@@RECORD_BRANCH@@"; var record_at = find(out, record_marker); assert(record_at >= 0); var with_records: u8[>..] = []; with_records.append(out[..record_at]); with_records.append(record_branch); with_records.append(out[record_at + record_marker.len..]); out.clear(); out.append(with_records);
    // Enum arguments use the same bounded integer transport as i64, but the
    // generated dispatcher rejects values that are not members of the exact
    // imported fieldless enum. This keeps unknown values out of server code.
    var enum_legacy: u8[>..] = []; var enum_framed: u8[>..] = [];
    for enum_type, enum_index in gs::imported_enums {
        var checks: u8[>..] = []; var member = enum_type.members.head; var first = true;
        while member >= 0 { let item = gs::imported_members[gs::edges[member].value]; if !first { checks.append(" || "); } first = false; format(checks, "value==", item.value); member = gs::edges[member].next; }
        let check_text = gs::store(checks);
        format(enum_legacy, "if argument_type(function,count)==", enum_type.typ, " && !(", gs::view(check_text), ") { return args,false; }\n");
        format(enum_framed, "else if typ==", enum_type.typ, " { let value=av::integer(r,body); args[p]=value; if !(", gs::view(check_text), ") { r.ok=false; } }\n");
    }
    var enum_legacy_marker = "@@ENUM_LEGACY@@"; var enum_legacy_at = find(out, enum_legacy_marker); assert(enum_legacy_at >= 0); var with_enum_legacy: u8[>..] = []; with_enum_legacy.append(out[..enum_legacy_at]); with_enum_legacy.append(enum_legacy); with_enum_legacy.append(out[enum_legacy_at + enum_legacy_marker.len..]); out.clear(); out.append(with_enum_legacy);
    var enum_framed_marker = "@@ENUM_FRAMED@@"; var enum_framed_at = find(out, enum_framed_marker); assert(enum_framed_at >= 0); var with_enum_framed: u8[>..] = []; with_enum_framed.append(out[..enum_framed_at]); with_enum_framed.append(enum_framed); with_enum_framed.append(out[enum_framed_at + enum_framed_marker.len..]); out.clear(); out.append(with_enum_framed);
    var decode_marker: u8[>..] = "@@DECODE@@"; var decode_at = find(out, decode_marker); assert(decode_at >= 0); var decode_code: u8[>..] = [];
    if async_compiler::wire_v5() { decode_code.append("let args,payloads,ok=decode_owned(body,function);"); } else { decode_code.append("let args,ok=decode_legacy(body,function);let payloads=av::Store{};"); }
    var final: u8[>..] = []; final.append(out[..decode_at]); final.append(decode_code); final.append(out[decode_at + decode_marker.len..]); return final;
}
