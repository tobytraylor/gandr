fn Counter() {
    signal count = 0;
    return (
        <div>
            <div>
                <span>{count}</span>
            </div>
            <button onClick={() => count++}>+1</button>
            <button
                disabled={count == 0}
                onClick={() => count = 0}
            >Reset</button>
        </div>
    );
}
