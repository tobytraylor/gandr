import std;
import native_results_owner from "../../../build/native-results";
import native_results_owner.native_results_native_values;
import async_tasks from "../../../packages/runtime/tasks";
import async_tasks.async_values;
namespace view = native_results_owner;
namespace values = native_results_native_values;
namespace q = async_tasks;
namespace av = async_values;
fn start(owner: view::Owner&) -> q::Work {
    loop { let work, ok = view::take_work(owner); assert(ok); if work.kind == q::START { return work; } }
}
fn main() {
    var owner = view::begin(); let work = start(owner);
    assert(work.request.operation == 16 && work.request.key == 1);
    var body: u8[>..] = [];
    let row = values::Record_Row { id: 7, name: av::text("Ada 🪿"), active: true };
    assert(values::encode_Record_Row(body, row));
    assert(view::complete(owner, work.ticket, 200, body));
    body.clear(); body.append("reused host storage");
    assert(owner.status == q::SUCCEEDED && owner.has_view);
    assert(owner.published.v1.id == 7 && owner.published.v1.active == 1);
    assert(av::view(owner.published.v1.name) == "Ada 🪿");
    var invalid = view::begin(); let bad = start(invalid);
    assert(view::complete(invalid, bad.ticket, 200, "GSX1\n7\n3:Ada\nyes\n"));
    assert(invalid.status == q::FAILED && invalid.error.kind == q::DECODE && !invalid.has_view);
    var cancelled = view::begin(); let late = start(cancelled); view::dispose(cancelled);
    assert(!view::complete(cancelled, late.ticket, 200, "GSX1\n7\n3:Ada\ntrue\n"));
    view::dispose(owner); view::dispose(invalid);
    print("PASS native async records use generated typed encoders, owned decoding and cancellation");
}
