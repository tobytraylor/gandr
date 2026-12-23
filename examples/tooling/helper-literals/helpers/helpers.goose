namespace helpers;

struct Labels { file_label:u8[..24], shader_label:u8[..24], embed_label:u8[..16], compile_label:u8[..16], eof:u8[..16], open:u8[..8], close:u8[..8], unicode:u8[..24] }
fn labels(value:i64)->Labels {
    /* compile embed_file embed_shader embed { <eof>
       /* Nested comment: } compile π 🪿 */
       The outer comment is still open here: embed_file {
    */
    let quoted_open = "/* compile {";
    let quoted_close = "*/ }";
    if value > 0 { if value == 1 { return Labels { file_label:"embed_file", shader_label:"embed_shader", embed_label:"embed", compile_label:"compile", eof:"<eof>", open:"{", close:"}", unicode:"π 🪿" }; } }
    return Labels { file_label:"", shader_label:"", embed_label:"", compile_label:"", eof:"", open:"", close:"", unicode:"" };
}
fn following(value:i64)->i64 { return value + 1; }
