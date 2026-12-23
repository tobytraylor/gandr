namespace scalar;

fn score(value:i64)->i64 {
    /* compile { /* embed_file } */ <eof> */
    let quotient = value / 1;
    let marker = "compile";
    if value > 0 { if value == 41 { return quotient + 8; } }
    if marker == "}" { return value + 1; }
    return value;
}
