# Cloudflare Computer: filesystem and Git fit review

Review target: Cloudflare Computer source at commit
[`3e4f9cebbb84e19a268fc6cf0088e917aee0db25`](https://github.com/cloudflare/computer/tree/3e4f9cebbb84e19a268fc6cf0088e917aee0db25), checked out under
`/tmp/gandr-cloudflare-computer-review/source`. This note separates facts
observed in that source from recommendations and things not tested here.

## What the architecture provides

The Durable Object (DO) owns the authoritative SQLite-backed virtual
filesystem. The container is a separate Linux execution surface: `computerd`
projects the DO-side state into the container through a FUSE mount. The source
README describes this as “SQLite state” projected into a sandbox container,
and the VFS documentation identifies `SQLiteWorkspaceProvider` as the provider
that `computerd` mounts through FUSE.

Relevant source:

- [repository README](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/README.md)
- [VFS layout and container mount](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/docs/01_vfs.md)
- [DO/container backend boundary](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/docs/12_worker_backend.md)
- [FUSE injected service](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/docs/07_injected_service.md)
- [SQLite VFS provider](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/packages/dofs/README.md)

The source marks the container backend and `computerd` experimental. It also
documents that container-local VFS state is not currently an on-disk
persistence surface: a container restart loses unpulled local state, while
the DO-side store remains the durable authority and can rebuild the mirror.

## Git findings

The built-in `workspace.git` surface is an `isomorphic-git` dispatcher over
the SQLite VFS. It has both a typed API and an argv-style `cli` API. The
documented command list includes clone, checkout, branch, merge, stash, reset,
clean, status, and related operations. Its scope explicitly lists `worktrees`
among the omitted commands. A full source search also found no `git worktree`
command or linked-worktree implementation in this pinned revision; the
dispatcher has no such case. Submodules, hooks, and repository-maintenance
commands are likewise outside the shipped dispatcher surface.

The file named `packages/computer/src/git/worktree.ts` is not linked-worktree
support. Its header and exports show that it implements working-tree
manipulation: stash, reset, and clean. A repository-wide source search at this
commit found no implementation or reference for `git worktree`, `git worktree
add`, `commondir`, `GIT_COMMON_DIR`, or linked-worktree administration. The
name is therefore easy to misread but does not change the capability result.

Relevant source:

- [Git interface and explicit omissions](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/docs/13_git_interface.md)
- [isomorphic-git dispatcher](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/packages/computer/src/git/cli.ts)
- [working-tree helpers (stash/reset/clean)](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/packages/computer/src/git/worktree.ts)
- [typed `codemode:git` bridge](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/packages/computer/src/modules/git.ts)

The official Git documentation confirms that linked worktrees require shared
administrative state (`.git/worktrees`, or the location selected by
`GIT_COMMON_DIR`) and per-worktree administrative files:
[git-worktree](https://git-scm.com/docs/git-worktree) and
[gitrepository-layout](https://git-scm.com/docs/gitrepository-layout.html).
That is precisely the behavior not represented by this `isomorphic-git`
surface.

## Native Git on Computer's FUSE filesystem

### Plausible design

Computer's remote execution path is FUSE-backed, not OverlayFS-backed. The DO
stores filesystem metadata/content in SQLite; `computerd` runs in the Linux
container and exposes that state through FUSE. The source describes explicit
sync/pull steps and a container mirror, so a DO write should not be assumed to
be immediately visible in a running container until the applicable sync path
has pulled it. This is different from Gandr's local OverlayFS backend.

For a Computer deployment, a native-Git assessment would therefore mean
running Git against the container's FUSE-mounted path. It does not mean
putting Computer worktrees inside Gandr worker OverlayFS layers. The following
is a plausible design for the Computer side, not an implementation or test:

1. Install and version native Git in the chosen container image.
2. Keep the repository and any linked worktrees under the FUSE mount, with
   shared Git administrative state coordinated by the host/DO layer.
3. Run native Git consistently for worktree operations; do not mix it with
   the `isomorphic-git` API for the same repository unless compatibility is
   separately proven.
4. Exclude build output, compiler caches, `.goose-home`, and similar generated
   state from proposals. Keep them in worker-local paths.
5. Treat the container backend as experimental and verify FUSE, sync timing,
   and persistence behavior in the target deployment.

This source review did not test native Git against the Computer FUSE mount.
The local native linked-worktree proof uses ordinary filesystem directories.
The earlier OverlayFS proof is a separate experiment and does not use Git.
Neither is evidence about Computer's FUSE behavior.

There is also an alternative without FUSE in the source: the experimental
remote-exec path can push selected files before a command and pull changed
files afterward. That resembles Gandr's materialized-worker fallback, but it
is synchronization around command execution rather than a live FUSE mount or
linked-worktree implementation. Commands that synchronize within one context
take turns; parallel workers would need appropriately separated execution/sync
contexts. See the
[remote-exec implementation/status](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/packages/computer/README.md#remote-exec)
for the source's experimental boundary.

## Can Gandr build its own DO + FUSE service?

Not with a Durable Object alone. A DO can own metadata/content and coordinate
RPC, but it cannot itself mount kernel FUSE or run a Linux daemon. The FUSE
process must run in a Linux container with the required `/dev/fuse` and
privileges. Cloudflare documents general FUSE support in Containers and a
local-development path:

- [FUSE support in Containers](https://developers.cloudflare.com/changelog/post/2025-11-21-fuse-support-in-containers/)
- [Cloudflare Containers local development](https://developers.cloudflare.com/containers/guides/local-dev/)

Computer is MIT-licensed and already separates the reusable SQLite VFS
(`dofs`), RPC/sync pieces, and the `computerd` FUSE daemon into packages. A
Gandr-specific DO+FUSE service is therefore technically plausible, but
adapting those modular pieces is the sensible starting point; rewriting the
storage, sync protocol, and daemon would duplicate substantial work. No
deployment or native-FUSE test was performed here.

### What remains untested

This review did not deploy Cloudflare Computer, mount its FUSE filesystem, run
native Git against it, or test linked worktrees through its typed client. It
also did not test native Git inside a Cloudflare container image. The checked
in canonical container examples explicitly install `git` alongside FUSE and
other tools ([container Dockerfile](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/examples/container/Dockerfile),
[legacy container Dockerfile](https://github.com/cloudflare/computer/blob/3e4f9cebbb84e19a268fc6cf0088e917aee0db25/examples/container-legacy/Dockerfile)).
The development image is a separate build/test image and does not establish
the runtime image's complete tool policy. A Gandr deployment image that needs
native Git should still install and version Git explicitly.

The practical conclusion is narrow: Computer's DO/FUSE model could provide a
durable remote filesystem projection, but its current Git dispatcher has no
linked-worktree implementation. Keep the proven ordinary-filesystem worktree
workflow distinct from the OverlayFS backend, and treat Computer integration
as a separate execution-adapter experiment.
