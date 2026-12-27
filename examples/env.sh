# Optional private prerelease SDK activation. From the repository root:
# source examples/env.sh
gandr_examples_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)" || return 1
gandr_examples_sdk_home="$(CDPATH= cd -- "$gandr_examples_dir/.." && pwd)/build/release-playground/sdk-home"
if [[ ! -f "$gandr_examples_sdk_home/env" ]]; then
    printf 'The private example SDK is missing: %s\n' "$gandr_examples_sdk_home" >&2
    unset gandr_examples_dir gandr_examples_sdk_home
    return 1
fi
source "$gandr_examples_sdk_home/env"
unset gandr_examples_dir gandr_examples_sdk_home
