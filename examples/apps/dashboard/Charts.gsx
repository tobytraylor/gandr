fn TargetBar(value: i64, target: i64, label: string) {
    return (
        <div class="target-bar">
            <div class="target-caption">
                <span>Demo target {target}</span>
                <strong>{value >= target ? "Target reached": "Below target"}
                </strong>
            </div>
            <progress
                aria-label={label}
                max={target}
                value={value}
            />
        </div>
    );
}
