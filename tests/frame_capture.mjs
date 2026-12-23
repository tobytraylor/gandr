// Test-only bridge for framed generated-client state. This file is never
// shipped with the browser bridge and only exists to preserve byte-parity
// assertions while host_copy_frame_v1 uses a transient destination.
import {readFileSync, writeFileSync} from 'node:fs';

// Return the payload view of a trusted native frame without rebuilding its
// ULEB prefix. Callers may mutate this view for fixed-size invalid-state tests.
export function framePayload(frame) {
  let length = 0, shift = 0, index = 0, byte;
  do {
    if (index >= frame.length || shift > 63) throw Error('invalid ULEB frame');
    byte = frame[index++];
    length += (byte & 0x7f) * (2 ** shift);
    shift += 7;
  } while (byte & 0x80);
  if (index + length !== frame.length) throw Error('invalid framed payload length');
  return frame.subarray(index);
}

export function appendFrameCapture(clientPath) {
  let source = readFileSync(clientPath, 'utf8');
  if (!source.includes('host_test_state_frame')) {
    const helper = 'extern fn host_test_state_frame(bytes:const u8[:]);\nexport fn test_capture_state(){var frame=to_bytes(image);host_test_state_frame(frame);}\n';
    const marker = 'fn main() {}';
    if (!source.includes(marker)) throw Error(`generated client lacks test insertion marker: ${clientPath}`);
    source = source.replace(marker, helper + marker);
    writeFileSync(clientPath, source);
  }
}

export function installFrameHost({env, mem, frame}) {
  let captured = null;
  env.host_copy_frame_v1 = (...args) => {
    const destination = mem.readSliceView(args);
    if (frame.length > destination.len) return 0n;
    destination.view.set(frame);
    return BigInt(frame.length);
  };
  env.host_test_state_frame = (...args) => { captured = Buffer.from(mem.readSlice(args).bytes); };
  return () => captured;
}
