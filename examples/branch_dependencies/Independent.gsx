fn IndependentBranches() {
    signal useLeft = true;
    signal left = 1;
    signal right = 20;
    signal usePrimaryStock = true;
    signal primaryStockId = 7;
    signal backupStockId = 70;
    signal price = useLeft ? loadLeft(left): loadRight(right);
    signal stock = usePrimaryStock ? loadPrimaryStock(primaryStockId): loadBackupStock(
        backupStockId
    );

    return (
        <section>
            <h1>Independent selected async dependencies</h1>
            <p>Price branch: <strong>{useLeft}</strong></p>
            <p>Price: <strong>{price}</strong></p>
            <p>Stock branch: <strong>{usePrimaryStock}</strong></p>
            <p>Stock: <strong>{stock}</strong></p>
            <button onClick={() => useLeft = !useLeft}>Switch price</button>
            <button onClick={() => left++}>Change left</button>
            <button onClick={() => right++}>Change right</button>
            <button
                onClick={() => usePrimaryStock = !usePrimaryStock}
            >Switch stock</button>
            <button
                onClick={() => primaryStockId++}
            >Change primary stock</button>
            <button onClick={() => backupStockId++}>Change backup stock</button>
        </section>
    );
}
