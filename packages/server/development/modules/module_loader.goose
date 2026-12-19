// Native page-module platform boundary. References always belong to the host;
// the C shim immediately copies bytes borrowed from an independent runtime.
namespace module_loader;
import std;
extern fn gm_page_load(path: const u8[:], identity: const u8[:], schema: i64) -> i32;
extern fn gm_page_prepare(slot: i32, target: const u8[:]) -> bool;
extern fn gm_page_bytes(slot: i32, operation: i32, out: u8[>..]&) -> bool;
extern fn gm_page_shutdown();
fn load(path: const u8[:], identity: const u8[:], schema: i64) -> i32 { gm_page_load(path, identity, schema) }
fn prepare(slot: i32, target: const u8[:]) -> bool { gm_page_prepare(slot, target) }
fn bytes(slot: i32, operation: i32, out: u8[>..]&) -> bool { gm_page_bytes(slot, operation, out) }
fn shutdown() { gm_page_shutdown(); }
