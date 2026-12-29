// B010: bounded nested keyed ownership. Each team owns its member list and
// each member owns its scalar state; equal member keys under different teams
// remain independent.
struct Team { id: i64, label: i64 }
struct Member { id: i64, label: i64 }

fn teamKey(team: Team) -> i64 { return team.id; }
fn memberKey(member: Member) -> i64 { return member.id; }

fn MemberRow(member: Member) {
    signal count = untrack(member.id * 10);
    return (
        <li class="member" data-key={member.id}>
            <span>{member.label}</span>
            <span>{count}</span>
            <input
                onFocus={() => { count = count; flush(); }}
                onBlur={() => count = count}
            />
            <button onClick={() => count++}>Increment</button>
        </li>
    );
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
    signal members = untrack(
        [
            Member { id: 1, label: team.label + 1 },
            Member { id: 2, label: team.label + 2 }
        ]
    );
    return (
        <li class="team" data-key={team.id}>
            <span>{team.label}</span>
            <button onClick={
                () => members = members.len == 2 ? [members[1]]:[
                    Member { id: 1, label: team.label + 1 },
                    Member { id: 2, label: team.label + 2 }
                ]
            }>Toggle member</button>
            <button
                disabled={members.len < 2}
                onClick={
                    () => members = members.len == 3 ? [
                        members[2],
                        members[1],
                        members[0]
                    ]:
                    (members.len == 2 ? [members[1], members[0]]: members)
                }
            >Reverse members</button>
            <button
                class="grow-members"
                onClick={
                    () => members = members.len == 2 ? [
                        members[0],
                        members[1],
                        Member { id: 3, label: team.label + 3 }
                    ]: members
                }
            >Grow members</button>
            <Members members={members} />
        </li>
    );
}

fn App() {
    signal teams = [Team { id: 1, label: 10 }, Team { id: 2, label: 20 }];
    return (
        <main>
            <button
                id="reverse-teams"
                disabled={teams.len < 2}
                onClick={
                    () => teams = teams.len == 3 ? [
                        teams[2],
                        teams[1],
                        teams[0]
                    ]:
                    (teams.len == 2 ? [teams[1], teams[0]]: teams)
                }
            >Reverse teams</button>
            <button
                id="toggle-team"
                onClick={
                    () => teams = teams.len == 3 ? [teams[0], teams[1]]:
                    (
                        teams.len == 2 ? [teams[1]]:[
                            Team { id: 1, label: 10 },
                            Team { id: 2, label: 20 }
                        ]
                    )
                }
            >Toggle team</button>
            <button
                id="overflow-teams"
                onClick={
                    () => teams = [
                        Team { id: 1, label: 10 },
                        Team { id: 2, label: 20 },
                        Team { id: 3, label: 30 },
                        Team { id: 4, label: 40 },
                        Team { id: 5, label: 50 },
                        Team { id: 6, label: 60 }
                    ]
                }
            >Overflow teams</button>
            <button
                id="grow-teams"
                onClick={
                    () => teams = teams.len == 2 ? [
                        teams[0],
                        teams[1],
                        Team { id: 3, label: 30 }
                    ]: teams
                }
            >Grow teams</button>
            <ul>
                <For each={teams} keyed={teamKey}>
                    {team =>
                        <TeamRow team={team} />
                    }
                </For>
            </ul>
        </main>
    );
}
