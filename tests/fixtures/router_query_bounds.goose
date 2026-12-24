import std;
import query from "../../packages/routing/query";
import url from "../../packages/routing/query/third_party/goose-url";
import text from "../../packages/runtime/tasks/third_party/goose_text";

fn repeated(byte: u8, count: i64) -> u8[>..] {
    var out: u8[>..] = [];
    for i in 0..count { out.push(byte); }
    return out;
}

fn many_pairs(count: i64) -> u8[>..] {
    var out: u8[>..] = [];
    for i in 0..count {
        if i > 0 { out.push('&'); }
        format(out, "k", i, "=v");
    }
    return out;
}

fn main() {
    let malformed = query::parse("ok=1&x=%GG");
    assert(!malformed.valid && malformed.pairs.len == 0 && query::serialize(malformed).len == 0);
    let short_escape = query::parse("x=%A");
    assert(!short_escape.valid && query::serialize(short_escape).len == 0);
    let invalid_bytes = query::parse("x=%FF");
    let invalid_text = query::text_value(invalid_bytes, "x");
    assert(invalid_bytes.valid && invalid_text.state == query::ReadState.Invalid);
    assert(query::serialize(invalid_bytes) == "x=%FF");
    let exactly_max_pairs = query::parse(many_pairs(1024));
    let too_many_pairs = query::parse(many_pairs(1025));
    assert(exactly_max_pairs.valid && exactly_max_pairs.pairs.len == 1024);
    assert(!too_many_pairs.valid && too_many_pairs.pairs.len == 0);
    var raw_max:  u8[>..] = []; raw_max.append("x="); raw_max.append(repeated('a', 65534));
    var raw_over: u8[>..] = []; raw_over.append(raw_max); raw_over.push('a');
    assert(raw_max.len == 65536 && query::parse(raw_max).valid);
    assert(raw_over.len == 65537 && !query::parse(raw_over).valid);
    var bounded = query::parse("x=old");
    var text_256: u8[>..] = [];
    for i in 0..64 { assert(text::append_utf8(text_256, 0x1F997)); }
    var text_257: u8[>..] = []; text_257.append(text_256); text_257.push('x');
    assert(query::set_text(bounded, "x", text_256));
    let read_256 = query::text_value(bounded, "x");
    assert(read_256.state == query::ReadState.Valid && read_256.value == text_256);
    let before_oversize = query::serialize(bounded);
    assert(!query::set_text(bounded, "x", text_257));
    var bounded_count = 0; for pair in bounded.pairs { bounded_count++; assert(pair.key == "x" && pair.value.len == 256); }
    assert(query::serialize(bounded) == before_oversize && bounded_count == 1);
    var invalid_value: u8[>..] = []; invalid_value.push(255);
    let before_invalid = query::serialize(bounded);
    assert(!query::set_text(bounded, "x", invalid_value));
    bounded_count = 0; for pair in bounded.pairs { bounded_count++; assert(pair.key == "x" && pair.value.len == 256); }
    assert(query::serialize(bounded) == before_invalid && bounded_count == 1);

    var wide_raw: u8[>..] = []; wide_raw.append("y=");
    for i in 0..21830 { wide_raw.append("%FF"); }
    wide_raw.append(repeated('a', 17));
    wide_raw.append("&x=old&mid=v&x=dup&tail=end");
    let wide = query::parse(wide_raw);
    assert(wide.valid && wide_raw.len == 65536);
    let wide_before = query::serialize(wide);
    assert(wide_before.len == 65536);
    assert(!query::set_text(wide, "x", text_256));
    assert(query::serialize(wide) == wide_before);
    var wi = 0;
    for pair in wide.pairs {
        if wi == 0 { assert(pair.key == "y" && pair.value.len == 21847 && pair.value[0] == 255); }
        if wi == 1 { assert(pair.key == "x" && pair.value == "old"); }
        if wi == 2 { assert(pair.key == "mid" && pair.value == "v"); }
        if wi == 3 { assert(pair.key == "x" && pair.value == "dup"); }
        if wi == 4 { assert(pair.key == "tail" && pair.value == "end"); }
        wi++;
    }
    assert(wi == 5);

    var dupquery = query::parse("a=1&x=old&x=dup&z=3");
    let dup_before = query::serialize(dupquery);
    var empty_key: u8[>..] = [];
    let too_long_key = repeated('k', 257);
    var bad_key: u8[>..] = []; bad_key.push(255);
    assert(!query::set_text(dupquery, empty_key, "new"));
    assert(query::serialize(dupquery) == dup_before);
    assert(!query::set_text(dupquery, too_long_key, "new"));
    assert(query::serialize(dupquery) == dup_before);
    assert(!query::set_text(dupquery, bad_key, "new"));
    assert(query::serialize(dupquery) == dup_before);
    var di = 0; for pair in dupquery.pairs {
        if di == 0 { assert(pair.key == "a" && pair.value == "1"); }
        if di == 1 { assert(pair.key == "x" && pair.value == "old"); }
        if di == 2 { assert(pair.key == "x" && pair.value == "dup"); }
        if di == 3 { assert(pair.key == "z" && pair.value == "3"); }
        di++;
    }
    assert(di == 4);

    var empty_segments: u8[>..] = [];
    for i in 0..1024 { empty_segments.push('&'); }
    empty_segments.append("k=v");
    let empty_control = query::parse(empty_segments);
    assert(empty_control.valid && empty_control.pairs.len == 1);

    var constructed: url::QueryParam[>..] = [];
    var key:         u8[>..]              = []; key.append("x");
    let encoded_over = repeated(255, 21846);
    constructed.push(url::QueryParam { key: copy(key), value: copy(encoded_over) });
    let constructed_params = query::Params { pairs: copy(constructed) };
    assert(constructed_params.valid && query::serialize(constructed_params).len == 0);
    var old_key: u8[>..] = []; var old_value: u8[>..] = [];
    for pair in constructed { old_key = copy(pair.key); old_value = copy(pair.value); }
    assert(!url::query_set(constructed, "y", "z"));
    var constructed_count = 0; for pair in constructed { constructed_count++; assert(pair.key == old_key && pair.value == old_value); }
    assert(constructed_count == 1);
    print("PASS B017 query boundary and transactional failure proof");
}
