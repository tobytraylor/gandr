import enum_modes from "./enum_modes";

extern async fn fetchNumber(id:i64)->i64;

async fn loadMode(id:i64)->enum_modes::Mode {
    let value=await fetchNumber(id);
    if value>0 { return enum_modes::Mode.warm; }
    return enum_modes::Mode.cold;
}

// Immediate async completion exercises the owner service/flush fast path.
async fn readyMode(id:i64)->enum_modes::Mode {
    if id>0 { return enum_modes::Mode.warm; }
    return enum_modes::Mode.cold;
}
