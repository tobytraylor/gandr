---
title: "Installation and SDK versions / Gandr"
description: "Install a matched Linux SDK and keep each project on its selected version."
eyebrow: "GETTING STARTED"
---

# Installation and SDK versions

**Beta:** Gandr is under active development. APIs and supported features may
change between SDK versions. Pin each project's SDK as described below.

The current beta supports Linux x86_64. Each SDK contains the
Gandr commands, framework sources and paired Goose native/browser-Wasm tools.
Application development requires Bash, a C compiler and its assembler/linker,
`pkg-config` and libuv development files. The installer additionally uses curl,
tar and sha256sum. Consumer commands do not require Python or Node.

## Install the beta SDK

Download the installer from [Gandr's GitHub Releases](https://github.com/tobytraylor/gandr/releases).
The repository is currently private: your GitHub account needs repository access,
and [GitHub CLI](https://cli.github.com/) must be installed and authenticated:

```sh
gh auth login
```

Then copy this one line:

```sh
gh release download beta --repo tobytraylor/gandr --pattern install.sh --output - | bash
```

The beta channel selects a versioned, matched SDK. Installation and SDK updates
use authenticated GitHub downloads while the repository is private. GitHub CLI
is not needed to build or run an application after installation.

The installer checks the archive checksum, verifies the extracted SDK manifest
and installs beneath `~/.gandr`. It leaves shell startup files alone. Enable the
command in your current Bash shell:

```sh
source "$HOME/.gandr/env"
gandr doctor
```

The env file can also be sourced from your Bash startup file. Set `GANDR_HOME`
to an absolute path before installation to choose another location. The
installer prints that location's env-file command. To request an exact available
SDK, set `GANDR_VERSION` on the Bash side of the installation pipeline.

## Each project selects its SDK

`gandr new` writes `.gandr-version` containing the exact SDK version used to
create the project. Keep this small text file with the project source.

The installed `gandr` launcher looks for the nearest `.gandr-version`, walking
upward from the project directory. For `check`, `plan`, `build`, `export` and
`dev`, an explicitly supplied target project controls selection even when you
run the command from another project. Without a pin, it uses the installed
default SDK. Ordinary builds do not fetch a missing version automatically.

The version selects the whole matched compiler/runtime/browser bridge and
native/Wasm toolchain bundle. It is separate from application dependency pins.

## Install and select another version

`VERSION` below means an exact version available from the configured download
source. Installed versions remain side by side:

```sh
gandr sdk list
gandr sdk current
gandr sdk install VERSION
gandr sdk use VERSION
```

`use` writes a pin in the current directory. An optional directory argument
selects another project explicitly: `gandr sdk use VERSION /path/to/project`.
After changing the pin, run that project's normal check/build commands.
An unavailable or malformed pin produces an error rather than silently using
the default. A bare copied SDK can still be invoked through its explicit path;
project selection belongs to the managed launcher.

## Update and return to an older SDK

```sh
gandr sdk update
```

This downloads and verifies the latest SDK advertised by the configured source,
retains installed older versions and changes the default. Existing project pins
stay unchanged. `gandr sdk update VERSION` chooses an explicit available SDK.

To upgrade a particular project, explicitly select the newly installed version
with `gandr sdk use VERSION`. Select an older installed version with the same
command to return to that toolchain. Source code using newer features still
needs to compile against the version you select; selecting an SDK is not a
source migration or state-preserving application reload.

The installer records its download base for later explicit operations.
`GANDR_DIST_URL` can override it for a selected installation/update operation.
HTTPS is the release transport; loopback HTTP and local file sources support
local testing. A checksum detects changed download bytes; the preview does not
claim signed release provenance.

Optional extension source/version management is separate. The current UI
scaffold copies the SDK-provided component source. There is no independent
extension updater or dependency-version solver in this preview.
