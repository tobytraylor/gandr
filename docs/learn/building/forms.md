---
title: "Forms / Gandr"
description: "Controlled selects, radio groups and local form submission."
eyebrow: "BUILDING APPS"
---

# Forms and submission

Keep field values in signals and handle submission through the ordinary staged event model.

## A working preferences form

The [live example](../../../examples/forms/Preferences.gsx) combines a text field, single select and
radio group. The current values and the submitted values are separate signals.
This is the actual compiled source:

<!-- gandr:example {"ref":"ExampleFormsPlayer"} -->

**`examples/forms/Preferences.gsx`**

```gsx
fn FormsDemo() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal savedName = "";
    signal savedPlan = "";
    signal savedContact = "";
    signal submissions = 0;
    return (
        <main>
            <h1>Preferences</h1>
            <form
                onSubmit={
                    () => {
                        savedName = name;
                        savedPlan = plan;
                        savedContact = contact;
                        submissions++;
                    }
                }
            >
                <label>Name<input
                        type="text"
                        name="name"
                        required={true}
                        value={name}
                        onInput={(event) => name = event.currentTarget.value}
                    />
                </label>
                <label>Plan<select
                        name="plan"
                        value={plan}
                        onChange={(event) => plan = event.currentTarget.value}
                    >
                        <option value="basic">Basic</option>
                        <option value="pro">Pro</option>
                    </select>
                </label>
                <fieldset>
                    <legend>Contact</legend>
                    <label><input
                            type="radio"
                            name="contact"
                            value="email"
                            checked={contact == "email"}
                            onChange={
                                (event) => contact = event.currentTarget.value
                            }
                        />Email</label>
                    <label><input
                            type="radio"
                            name="contact"
                            value="sms"
                            checked={contact == "sms"}
                            onChange={
                                (event) => contact = event.currentTarget.value
                            }
                        />SMS</label>
                </fieldset>
                <button type="submit">Save preferences</button>
                <button
                    type="button"
                    onClick={
                        () => {
                            name = "Goose";
                            plan = "basic";
                            contact = "sms";
                        }
                    }
                >Use defaults</button>
            </form>
            <p>Submissions: {submissions}</p>
            <p>Saved name: {savedName}</p>
            <p>Saved plan: {savedPlan}</p>
            <p>Saved contact: {savedContact}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Focus and touched state

The bounded synchronous DOM-events increment adds no-argument `onFocus` and
`onBlur` handlers for static focusable controls. Writes are staged through the
same microtask commit used by other events, so the focused and touched signals
update without replacing the input node. The live preview and displayed source
come from the catalog entry for the actual `examples/forms/Focus.gsx` file:

<!-- gandr:example {"ref":"ExampleFocusEventsPlayer"} -->

**`examples/forms/Focus.gsx`**

```gsx
fn App() {
    signal focused = false;
    signal touched = false;
    return (
        <main>
            <label>Name</label>
            <input
                type="text"
                onFocus={() => focused = true}
                onBlur={() => { focused = false; touched = true; }}
            />
            <p>Focused: {focused}</p>
            <p>Touched: {touched}</p>
        </main>
    );
}
```
<!-- /gandr:example -->

## Edit and save

Select Preview, change the name, choose a plan and select a contact method.
**Save preferences** snapshots the current committed values into local signals.
The page stays open. Pressing Enter in the name field follows the same native
form submission path. Clearing the required name prevents submission through
browser constraint validation.

An authored `onSubmit={() => ...}` owns client-side submission, so Gandr prevents
the form's native navigation automatically. It does not send an HTTP request.
Forms without a handler retain native browser behavior. Explicit [server actions](server-actions.md) use a separate profile
for backend writes; they are not rerunnable async signal reads.

## Read values from the typed target

Text inputs use `onInput`; selects and radios use `onChange`. Both receive
`event.currentTarget.value` as bounded owned text. Radio changes are delivered
for the newly checked option. Radio `name` defines the native group, `value`
identifies its option, and `checked={...}` reflects signal state.

A select owns one string `value` and direct static `option` children with explicit
string values. Native rendering marks the matching option selected, even when
it is not first. Browser updates write the select's value property.

## Write signals to update controls

Choose **Use defaults**. The handler assigns ordinary source signals; the
compiler updates the text value, selected option and radio properties. This
button has `type="button"`, so it does not submit the form. Writes still commit
at the normal microtask boundary; event reads use committed values.

The example's saved values are local and disappear on reload. It demonstrates
form behavior, not persistence or a backend mutation.

## Current scope

This slice supports the default static profile, single selects with direct
static options, string radio values, submit buttons/Enter and boolean `required`.
Multi-select, dynamic options, keyed/async controls, files, native reset/state
adoption and general FormData are outside this profile. Explicit server writes are
covered separately by the action profile. Broader
validation policies and hardening are deferred while the functional path grows.

See [the form reference](../../reference/forms.md),
[text inputs](../concepts/text.md), and [checkboxes](checkboxes.md).
