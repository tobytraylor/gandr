# In-progress source checkpoint

`B338-native-build.patch` preserves the unfinished first-party website builder
work before reboot. It is a diff against the source in this same checkpoint;
`B338-native-build.json` records exact base and draft file hashes.

The normal builder and loader in the main tree have **not** been replaced by
this draft. Static-only checks passed earlier; the mixed-route dispatcher
currently returns empty HTML. Keep that failing assertion and diagnose it
before integration. The qualification JSON is historical/pending evidence,
not a release gate pass.

To resume, inspect the manifest and use `git apply --check` on the patch before
applying it in a small isolated source workspace. Share installed toolchains
read-only; never copy repository build caches or results into that workspace.
