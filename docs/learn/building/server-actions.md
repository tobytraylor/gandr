---
title: "Server actions / Gandr"
description: "Submit a typed native backend write from an explicit form handler."
eyebrow: "BUILDING APPS"
---

# Server actions

Keep editing local. Invoke the backend write when the user submits.

1. Edit the draft in the form. Its values stay in local state.
2. Submit to capture those values and invoke the typed server action.
3. While the write runs, show pending state and keep the last confirmed result visible.
4. When the server confirms the write, publish its returned value to the result signal.

## A working backend form

The [server-action example](../../../examples/actions/Component.gsx) has a controlled name,
plan and contact method. Its Code tab also exposes the actual server declaration
and ordinary Goose backend. The running form uses that same source:

<!-- gandr:example {"ref":"ExampleServerActionsPlayer"} -->

**`Component.gsx`**

```gsx
// One explicit server action owns this form submission. Reads and edits stay local.
fn ActionPreferences() {
    signal name = "Toby";
    signal plan = "pro";
    signal contact = "email";
    signal response = 0;
    return (
        <main>
            <h1>Server action preferences</h1>
            <form
                onSubmit={() => response = savePreferences(name, plan, contact)}
            >
                <fieldset disabled={isPending(response)}>
                    <label>Name<input
                            type="text"
                            name="name"
                            required={true}
                            value={name}
                            onInput={
                                (event) => name = event.currentTarget.value
                            }
                        />
                    </label>
                    <label>Plan<select
                            name="plan"
                            value={plan}
                            onChange={
                                (event) => plan = event.currentTarget.value
                            }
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
                    <button type="submit">Save on server</button>
                </fieldset>
            </form>
            <p>{isPending(response) ? "Saving…": "Ready"}</p>
            <p>Last confirmed revision: {response}</p>
        </main>
    );
}
```


**`Server.gsx`**

```gsx
// Public action declaration; the native capability stays in Backend.goose.
extern fn persistPreferences(name: string, plan: string, contact: string) -> i64;

server action fn savePreferences(name: string, plan: string, contact: string) -> i64 {
    return persistPreferences(name, plan, contact);
}
```


**`Backend.goose`**

```goose
// Native-only process-memory backend for the action proof. This is not a DB.
namespace action_model_support;
import std;
const SERVER_ONLY_ACTION_BACKEND = "SERVER_ONLY_ACTION_BACKEND_5b9d";
struct Preferences { name: u8[256] = [0; 256], name_len: i64 = 0, plan: u8[32] = [0; 32], plan_len: i64 = 0, contact: u8[32] = [0; 32], contact_len: i64 = 0, revision: i64 = 0 }
var saved: Preferences;
fn copy_text(dst: u8[:], value: const u8[:]) -> bool {
    if value.len == 0 || value.len >= dst.len { return false; }
    var i: i64 = 0; while i < dst.len { dst[i] = 0; i++; }
    i = 0; while i < value.len { dst[i] = value[i]; i++; }
    return true;
}
fn persistPreferences(name: const u8[:], plan: const u8[:], contact: const u8[:]) -> i64 {
    if plan != "basic" && plan != "pro" { return -2; }
    if contact != "email" && contact != "sms" { return -3; }
    if name.len == 0 || name.len >= saved.name.len { return -1; }
    if !copy_text(saved.name, name) || !copy_text(saved.plan, plan) || !copy_text(saved.contact, contact) { return -1; }
    saved.name_len = name.len; saved.plan_len = plan.len; saved.contact_len = contact.len; saved.revision++;
    return saved.revision;
}
fn safe_text(out: u8[>..]&, value: const u8[:]) {
    for c in value {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else { out.push(c); }
    }
}
fn state_html(out: u8[>..]&) {
    out.append("<p>Name: "); safe_text(out, saved.name[..saved.name_len]); out.append("</p><p>Plan: "); safe_text(out, saved.plan[..saved.plan_len]); out.append("</p><p>Contact: "); safe_text(out, saved.contact[..saved.contact_len]); format(out, "</p><p>Revision: ", saved.revision, "</p>");
}
```


**`Functions.gsx`**

```gsx
// Shared input is intentionally empty: the mutation is server-only.
```
<!-- /gandr:example -->

## Submit an explicit write

The form handler assigns `savePreferences(name, plan, contact)` to `response`.
The called function is declared with `server action fn` in the server input.
The compiler captures the committed arguments, starts an owned task and routes
the browser call through the generated typed POST endpoint. Editing the fields,
rendering the page and restoring browser state do not invoke the write.

The demo backend validates and copies the values, then returns a positive
revision. **Save on server** publishes that confirmed result without navigation.
This is process-memory storage shared by the local demo: restarting the server
clears it. There is no database or user-account isolation in this example.

## Show pending state

`isPending(response)` follows the action associated with that result signal.
The fieldset disables its controls and the status changes to Saving while the
request is outstanding. The previous confirmed result remains visible. Pending
and completion changes use ordinary staged publication, including derived values.

A second dispatch for the same busy result is ignored. A transport failure
clears pending and retains the last confirmed result; the current prototype
exposes a coarse failure through its diagnostic interface. Rich application
error presentation is outside this profile. No action is automatically retried.

## Keep native code on the server

The server declaration calls an explicitly native capability. Its implementation
and private helpers are omitted from the browser task program. The browser
receives the matched typed reference and codec. Arguments are still untrusted:
the native backend validates the submitted domain values before changing state.

Native rendering initializes the form; it does not run the action. Cancelling a
browser request cannot undo a write that the backend has already committed.

## Current scope

This separate action profile supports one static component, up to four result
targets, zero to four bounded integer/boolean/string arguments and scalar
integer/boolean results. A handler contains one action result assignment.
General async handler continuations, reactive async reads in this profile,
optimistic updates, automatic revalidation, rich errors, auth context and durable
database transactions are outside this profile.

See the [action reference](../../reference/actions.md),
[local forms](forms.md) and
[server reads](server-functions.md).
