import std;
import owned_text from "../../../packages/runtime/tasks";
import text from "../../../packages/runtime/tasks/third_party/goose_text";
fn check(bytes: const u8[:], valid: bool, offset: i64 = -1) {
    assert(owned_text::utf8(bytes) == valid);
    assert(text::validate_utf8(bytes) == offset);
}
fn main() {
    check("", true); check("ASCII\0\r\n", true); check("Goose 🦢 café 世界", true);
    check([0x80 as u8], false, 0); check([0xc0 as u8, 0xaf], false, 0);
    check([0xc2 as u8], false, 0); check([0xe0 as u8, 0x9f, 0x80], false, 0);
    check([0xed as u8, 0xa0, 0x80], false, 0); check([0xf0 as u8, 0x8f, 0xbf, 0xbf], false, 0);
    check([0xf4 as u8, 0x90, 0x80, 0x80], false, 0); check([0xf5 as u8, 0x80, 0x80, 0x80], false, 0);
    check([65 as u8, 0xe2, 0x82], false, 1); check([0xe2 as u8, 65, 0x80], false, 0);
    check([0xc2 as u8, 0x80], true); check([0xe0 as u8, 0xa0, 0x80], true);
    check([0xf4 as u8, 0x8f, 0xbf, 0xbf], true);
    var value = owned_text::text("café\0"); assert(owned_text::valid(value));
    var output: u8[>..] = []; owned_text::display(output, value); assert(output == "café�");
    value.bytes[255] = 1; assert(!owned_text::valid(value)); value.bytes[255] = 0;
    value.len = 257; assert(!owned_text::valid(value)); value.len = -1; assert(!owned_text::valid(value));
    var full: u8[256] = [65; 256]; let maximum = owned_text::text(full); assert(owned_text::valid(maximum));
    print("UTF-8 validation and owned-text policies passed");
}
