# Local adaptation

Pinned upstream: db39c02739bc6e5301e1deedad0caba0e2f11188 (Apache-2.0).

The explicit directory-set capacity is increased from 256 to 1024, with its
matching descriptor map increased from 512 to 2048 i64 cells in watch.goose
and native/set.c. No notification, loss, ownership or syscall behavior changes.
The real website project plus imported dependencies already spans 283 directories.
Larger trees retain Gandr polling fallback; kernel watch limits still apply.
Propose configurable bounded set capacity upstream after local qualification.

The upstream watch.build generated source hash predates this capacity patch.
Gandr records actual shipped hashes in third_party/dependencies.json.
