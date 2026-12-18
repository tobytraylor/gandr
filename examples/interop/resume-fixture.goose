// Independent native fixture producer/consumer for layout compatibility tests.
import std;
import os;
import resume_state;

fn main() {
    let argv = args();
    if argv.len < 3 { abort("usage: resume-fixture write|verify filename"); }
    if argv[1] == "write" {
        let snapshots: resume_state::Snapshot[1] = [resume_state::initial()];
        assert(write_file(argv[2], bytes_of(snapshots)));
        print(bytes_of(snapshots).len);
    } else if argv[1] == "verify" {
        var raw: u8[>..] = [];
        assert(read_file(argv[2], raw));
        // bytes_of's framing is one varint byte count before the payload.
        var framed: u8[>..] = [];
        var n = raw.len as u64;
        while n >= 128 { framed.push(((n & 127) | 128) as u8); n >>= 7; }
        framed.push(n as u8);
        framed.append(raw);
        let snapshots, ok = from_bytes<resume_state::Snapshot[>..]>(framed);
        assert(ok && snapshots.len == 1 && resume_state::valid(snapshots[0]));
        let s: const resume_state::Snapshot& = snapshots[0];
        print("{\"count\":", s.count, ",\"items\":", s.item_count, ",\"seed_calls\":", s.server_seed_calls, "}");
    } else { abort("expected write or verify"); }
}
