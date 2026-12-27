# Reproducible failures and sensitive reports

## Ordinary compiler, SDK or runtime failures

Use the issue tracker at `https://github.com/tobytraylor/gandr/issues` when your
account has access. A private beta requires repository access; an unavailable
tracker is not evidence that your installation is broken. Use your existing
beta-maintainer contact to request access or deliver a report. No response-time
or support SLA is promised.

Include:

- `gandr --version`, `gandr doctor`, the project's `.gandr-version`, OS/CPU and
  actual browser version when relevant.
- The compiler profile and exact command, input/configuration files and a small
  reproducible source example. Include required helper/function modules.
- Expected behavior, actual behavior, full diagnostic code/location and relevant
  stderr. Retain the first failure rather than replacing it with a later pass.
- Whether the failure occurs on a fresh build, native execution, Wasm execution
  or a real browser. A Wasm compile alone is not a browser test.
- If reporting an SDK mismatch, the archive checksum, `manifest.json` identity
  and mismatched relative file path. Do not edit a manifest to make a check pass.

Redact credentials, tokens, private URLs, user data and environment secrets.
Do not upload a complete home directory, browser profile, production database,
unreviewed environment dump or unrelated build tree. Keep original private logs
locally when redacting a copy.

## Potential vulnerabilities

Do not post exploit details, secrets or private data in a public issue or chat.
The selected channel is **GitHub private vulnerability reporting, once enabled**.
Open the repository's Security/Advisories area and use **Report a vulnerability**
when that control is available. Include the affected SDK version, impact,
minimal reproduction and relevant sanitized logs. Do not publish the report as
an ordinary issue.

This local release preparation has not enabled or verified the repository
setting. GitHub documents this feature for public repositories and requires
explicit enablement; see [GitHub's reporting instructions](https://docs.github.com/en/code-security/how-tos/report-and-fix-vulnerabilities/report-privately).
While the beta remains private or the control is unavailable, use an established
private maintainer contact to request a confidential route before transmitting
sensitive details. If you have no such contact, request one without disclosing
the vulnerability. The ordinary issue tracker and community Discord are not
confidential fallback routes.

Before public publication, enable the selected GitHub feature and verify that
the reporting control works for the intended audience. No mailbox, disclosure
deadline, bounty or support SLA is invented here. General hardening and
security review remain separate work.
