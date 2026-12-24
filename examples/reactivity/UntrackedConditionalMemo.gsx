import conditional_helpers from "./conditional_helpers";

fn Selected(selector: bool, left: i64, right: i64) {
    signal chosen = selector ? left: right;
    signal negated = -(selector ? left: right);
    return (
        <p>{chosen}/{negated}</p>
    );
}

fn Middle(selector: bool, left: i64, right: i64) {
    return (
        <Selected selector={untrack(selector)} left={left} right={right} />
    );
}

fn Forwarded(selector: bool, left: i64, right: i64) {
    return (
        <Middle selector={selector} left={left} right={right} />
    );
}

fn ContextSelected() from(selector: bool, left: i64, right: i64) {
    signal contextual = selector ? left: right;
    return
    <p>{contextual}</p>
    ;
}

fn Provider(selector: bool, left: i64, right: i64, children: Children) {
    return
    <aside>{children}</aside>
    ;
}

fn App() {
    signal flag = true;
    signal left = 10;
    signal right = 20;
    signal unrelated = 0;
    signal direct = untrack(flag) ? left: right;
    signal unary = -(untrack(flag) ? left: right);
    signal tracked = flag ? left: right;

    return (
        <section>
            <p>{direct}/{unary}/{tracked}</p>
            <Forwarded selector={untrack(flag)} left={left} right={right} />
            <Selected
                selector={conditional_helpers::trace(flag)}
                left={left}
                right={right}
            />
            <Provider selector={untrack(flag)} left={left} right={right}>
                <ContextSelected />
            </Provider>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button onClick={() => flag = !flag}>Switch branch</button>
            <button onClick={() => unrelated++}>Unrelated</button>
        </section>
    );
}
