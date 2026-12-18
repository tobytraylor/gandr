# Evidence retained with the source

The first source publication keeps measured benchmark statistics and original
run manifests. Historical testing output and full execution archives remain
local or in external archival storage, rather than in Git. This storage decision
does not authorize rewriting old measurements or presenting them as fresh proof.

## Local archive

The complete pre-review `results/` tree is preserved in the sibling archive:

```text
../gandr-archives/results-before-initial-push-20261218.tar.gz
../gandr-archives/results-before-initial-push-20261218.tar.gz.sha256
```

The archive preserves original files and symlinks. Its checksum was recorded and
GNU tar compared the archived contents against the original tree successfully.
The local originals remain unchanged; ignoring an artifact is not deleting it.
Copy this archive and its checksum together when making an off-machine backup.
The archive is a local backup, not a published download or a Git submodule.

## What stays in Git

- Published benchmark JSON, raw samples, summaries and the original run manifests.
- Pinned dependency/source notices and benchmark provenance.

Website publication verifies the retained result bytes against their original
manifest hashes, recomputes statistics, and requires the complete expected
framework/case matrix. It rejects missing, altered, undeclared or invalid result
data and unsafe paths in the full manifest. It does not require or claim to
reverify traces, copied framework binaries or execution/source archives.
The generated index labels this scope `published-data`.

Full recordings and artifacts stay in the benchmark workspace and archival
storage. The exporter there checks a complete finalized run before copying only
its original manifest, raw result JSON and summary into Gandr. Full-archive
checks and browser timings are not silently replaced by a website rebuild.
Original manifests are retained unchanged, including hashes of separately
archived artifacts. New public hosting of archives remains a separate action.

The 602 website benchmark JSON downloads total approximately1.8MiB. Full
historical benchmark artifacts total approximately379MiB, including338MiB of
Chrome trace JSON. That full closure is preserved in the verified external
archive, rather than required in a source checkout. The initial Git candidate
set is approximately11MiB instead of731MiB after ignoring historical test reports,
screenshots, recordings and unused logo studies. Git's compressed transfer size
is different from its uncompressed working-tree size.

The large development-batch binaries, duplicate SDKs/source snapshots and caches
are excluded through `.gitignore`, along with historical test reports and screenshots. Old
manifests still describe the original runs. They are not rewritten with smaller
inventories or presented as fresh acceptance receipts. The local original files
remain unchanged; an optional later disk-cleanup pass can remove archived copies
after its own reviewed deletion plan.

Review inventories and verification logs are under `build/prepush-review/`.
No staging, commit, push or hosted release is performed by the review itself.
