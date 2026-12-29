struct Member { id: i64, active: bool, label: string }
struct Team { id: i64, members: Member[>..] }
fn teamKey(team: Team) -> i64 { return team.id; }
fn memberKey(member: Member) -> i64 { return member.id; }
fn MemberRow(member: Member) {
    signal count = untrack(member.id * 10);
    return
    <li class="member">
        <span>{member.label}</span>
        <span>{count}</span>
        <button onClick={() => count++}>Increment</button>
    </li>
    ;
}
fn Members(members: Member[>..]) {
    return
    <ul>
        <For each={members} keyed={memberKey}>
            {member =>
                <MemberRow member={member} />
            }
        </For>
    </ul>
    ;
}
fn TeamRow(team: Team) {
    return
    <li class="team">
        <Members members={team.members} />
    </li>
    ;
}
fn App() {
    signal teams = [
        Team {
            id: 1,
            members:[
                Member { id: 1, active: true, label: "é 🦆" },
                Member { id: 2, active: false, label: "second" }
            ]
        },
        Team {
            id: 2,
            members:[Member { id: 1, active: false, label: "sibling" }]
        }
    ];
    return
    <main>
        <button onClick={
            () => update(teams) {
                draft => draft[0].members = [
                    teams[0].members[1],
                    teams[0].members[0]
                ];
            }
        }>Reverse members</button>
        <button onClick={
            () => update(teams) {
                draft => draft[0].members = [
                    Member { id: 1, active: true, label: "bad" },
                    Member { id: 1, active: false, label: "duplicate" }
                ];
            }
        }>Reject duplicate</button>
        <button onClick={
            () => teams = [
                Team {
                    id: 1,
                    members:[Member { id: 1, active: true, label: "bad" }]
                },
                Team { id: 1, members:[] }
            ]
        }>Reject parent duplicate</button>
        <button onClick={
            () => update(teams) { draft => draft[0].members = []; }
        }>Clear members</button>
        <button onClick={
            () => teams = [
                Team {
                    id: 1,
                    members:[Member { id: 3, active: true, label: "fresh" }]
                }
            ]
        }>Replace teams</button>
        <ul>
            <For each={teams} keyed={teamKey}>
                {team =>
                    <TeamRow team={team} />
                }
            </For>
        </ul>
    </main>
    ;
}
