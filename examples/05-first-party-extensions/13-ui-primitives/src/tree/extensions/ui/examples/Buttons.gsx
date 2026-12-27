fn App() {
    signal activations = 0;
    signal toggled = false;
    signal progress = 0;
    signal draft = "Ada";
    signal accepted = false;
    fn activated(value: i64) { activations += value; progress += value * 10; }
    fn toggle(value: bool) { toggled = value; }
    fn edited(value: string) { draft = value; }
    fn changed(value: bool) { accepted = value; }
    return (
        <main>
            <Button disabled={false} onActivate={activated}>Save</Button>
            <Button disabled={true} onActivate={activated}>Disabled</Button>
            <IconButton label="Remove" disabled={false} onActivate={activated}>
                <span aria-hidden="true">×</span>
            </IconButton>
            <ToggleButton
                pressed={toggled}
                disabled={false}
                onToggle={toggle}
            >Pin</ToggleButton>
            <ToggleButton
                pressed={toggled}
                disabled={true}
                onToggle={toggle}
            >Disabled pin</ToggleButton>
            <Switch
                label="Notifications"
                checked={toggled}
                disabled={false}
                onToggle={toggle}
            >
                Notifications
            </Switch>
            <Checkbox
                checked={accepted}
                label="Accept terms"
                disabled={false}
                onChange={changed}
            />
            <Checkbox
                checked={accepted}
                label="Disabled terms"
                disabled={true}
                onChange={changed}
            />
            <Switch
                label="Disabled notifications"
                checked={toggled}
                disabled={true}
                onToggle={toggle}
            >
                Disabled notifications
            </Switch>
            <p>Activations: {activations}</p>
            <Progress value={progress} max={100} label="Activation progress" />
            <TextField
                value={draft}
                label="Name"
                disabled={false}
                onEdit={edited}
            />
            <TextField
                value={draft}
                label="Disabled name"
                disabled={true}
                onEdit={edited}
            />
            <p>Draft: {draft}</p>
            <p>Accepted: {accepted}</p>
            <Accordion title="Details">
                <p>Native disclosure content.</p>
            </Accordion>
        </main>
    );
}
