// Native tooling only. Keep the existing SHA-256 byte identity and check all
// contents on every validation; CPU dispatch is supplied by the pinned library.
namespace build_hash;
import std;
import hash;

fn hex(input: const u8[:]) -> u8[64] {
    let digest = hash::sha256(input);
    var output: u8[64] = [0; 64];
    for byte, i in digest {
        output[i * 2] = "0123456789abcdef"[byte >> 4];
        output[i * 2 + 1] = "0123456789abcdef"[byte & 15];
    }
    return output;
}
