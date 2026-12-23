import shared from "./shared";

resource FirstBody {
    issuer shared::first() -> FirstBody;
    consume shared::read(FirstBody) -> i64;
    cleanup shared::close(FirstBody) -> bool;
}
resource SecondBody {
    issuer shared::second() -> SecondBody;
    consume shared::read(SecondBody) -> i64;
    cleanup shared::close(SecondBody) -> bool;
}

fn App() {
    let first = shared::first();
    let first1 = first; let first2 = first1; let first3 = first2; let first4 = first3;
    let first5 = first4; let first6 = first5; let first7 = first6; let first8 = first7;
    let first9 = first8; let first10 = first9;
    let second = shared::second();
    let second1 = second; let second2 = second1; let second3 = second2; let second4 = second3;
    let second5 = second4; let second6 = second5; let second7 = second6; let second8 = second7;
    let second9 = second8; let second10 = second9;
    let secondValue = shared::read(second10);
    let firstValue = shared::read(first10);
    return <p>{secondValue}:{firstValue}</p>;
}
