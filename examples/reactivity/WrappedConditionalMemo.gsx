import conditional_helpers from "./conditional_helpers";

fn App() {
    signal useLeft = true;
    signal left = 10;
    signal right = 20;
    signal offset = 2;
    signal unrelated = 0;
    signal negated = -(useLeft ? left: right);
    signal total =(useLeft ? left: right) + offset;
    signal compared =(useLeft ? left: right) > offset;
    signal nested = -((useLeft ? left: right) + offset);
    signal logical = useLeft &&((useLeft ? left: right) > offset);
    signal opaque = conditional_helpers::trace(useLeft) ? left: right;
    signal guarded = useLeft ||((10 / unrelated > 0) ? true: false);
    signal pair =(useLeft ? left: right) +(useLeft ? offset: unrelated);

    return (
        <section>
            <p>{negated} / {total} / {compared} / {nested}</p>
            <p>{logical} / {opaque} / {guarded} / {pair} / {unrelated}</p>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => offset++}>Change offset</button>
            <button onClick={() => useLeft = !useLeft}>Switch branch</button>
            <button onClick={() => unrelated++}>Change unrelated</button>
        </section>
    );
}
