#!/bin/sh
# Checks that the runtime of this checkout still compiles what the generators of earlier
# releases wrote.
#
#   scripts/check-generator-compat.sh              # every tag in api/generator-compat.txt
#   scripts/check-generator-compat.sh REF...       # these tags or commits instead
#
# `scripts/add-client.sh` writes generated code into a user's project. That code calls
# `aws.internal` and the derive attributes of the runtime, and it stays as it was written
# when the user moves to a newer release. So within a major version the runtime keeps
# compiling what the generator of any earlier release of that major wrote, and this is
# where that is checked. For each tag it:
#
#   1. takes the sources of the tag (`git archive`; a tag that is not here is fetched);
#   2. builds the tag's generator, from the tag's sources, with the Blood the tag pins;
#   3. fetches the models of the services below at the commit the tag pins
#      (the tag's own scripts/fetch-models.sh), and generates their clients;
#   4. type-checks those clients together with the runtime of this checkout
#      (scripts/check-clients.sh).
#
# A list without a tag passes, and says that nothing was checked: that is how it is until
# the first release this has to hold for. MODELS_DIR names a `models` directory to generate
# from in place of step 3's fetch, for a machine without a network; the models are then not
# the ones the tag pins, which does not matter to what is checked here.
#
# When it fails, a change to the runtime broke generated code that users have. Bring back
# what that code calls (an old function can stay beside the new one), or keep the change for
# the next major version.
set -eu

# One awsJson client and the client with the most kinds of code in it: restXml, streamed
# bodies both ways, an event stream, presigning, waiters, pages, endpoint rules with a
# bucket in the host.
SERVICES="sqs s3"

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
PATH="$HOME/.blood/bin:$PATH"
export PATH

if [ "$#" -gt 0 ]; then
    refs=$*
else
    list="$root/api/generator-compat.txt"
    [ -f "$list" ] || { echo "check-generator-compat.sh: $list is missing" >&2; exit 2; }
    refs=$(sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$list")
fi
if [ -z "$refs" ]; then
    echo "ok: api/generator-compat.txt lists no release, so nothing was checked"
    exit 0
fi

blood_version=$(sed -n 's/.*toolchain: *"\([0-9][0-9.]*\)".*/\1/p' "$root/workspace.blood")
[ -n "$blood_version" ] || { echo "check-generator-compat.sh: workspace.blood pins no toolchain" >&2; exit 1; }

work=$(mktemp -d "${TMPDIR:-/tmp}/aws-generator-compat.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM

checked=0
for ref in $refs; do
    echo "== $ref"
    if ! git -C "$root" rev-parse -q --verify "$ref^{tree}" >/dev/null; then
        # A shallow checkout, as CI's, has no tags.
        git -C "$root" fetch -q --depth 1 origin "refs/tags/$ref:refs/tags/$ref" || {
            echo "check-generator-compat.sh: $ref is neither here nor a tag of origin" >&2
            exit 1
        }
    fi
    then="$work/src"
    rm -rf "$then" "$work/gen" "$work/ws" "$work/aws-codegen"
    mkdir -p "$then"
    git -C "$root" archive "$ref" | tar -x -C "$then"

    # The tag's generator, built the way the tag's scripts/generate.sh builds it: from a
    # copy of its sources and of its runtime, without their tests, with the tag's Blood.
    then_blood=$(sed -n 's/.*toolchain: *"\([0-9][0-9.]*\)".*/\1/p' "$then/workspace.blood")
    [ -n "$then_blood" ] || { echo "check-generator-compat.sh: the workspace.blood of $ref pins no toolchain" >&2; exit 1; }
    mkdir -p "$work/gen/codegen" "$work/gen/aws"
    printf 'Workspace { members: ["aws", "codegen"], toolchain: "%s" }\n' "$then_blood" > "$work/gen/workspace.blood"
    for file in "$then"/codegen/*.blood "$then"/aws/*.blood; do
        case $file in
            *_tests.blood) ;;
            *) cp "$file" "$work/gen/$(basename "$(dirname "$file")")/" ;;
        esac
    done
    (cd "$work/gen" && blood build aws.codegen.main --release -o "$work/aws-codegen" > /dev/null)

    if [ -n "${MODELS_DIR:-}" ]; then
        models=$MODELS_DIR
    else
        # shellcheck disable=SC2086
        sh "$then/scripts/fetch-models.sh" "$work/models-$checked" $SERVICES
        models="$work/models-$checked/models"
    fi

    # The clients, next to the runtime of this checkout.
    mkdir -p "$work/ws/aws"
    printf 'Workspace { members: ["aws", "aws/*"], toolchain: "%s" }\n' "$blood_version" > "$work/ws/workspace.blood"
    for file in "$root"/aws/*.blood; do
        case $file in
            *_tests.blood) ;;
            *) cp "$file" "$work/ws/aws/" ;;
        esac
    done
    for service in $SERVICES; do
        model=
        for candidate in "$models/$service"/service/*/"$service"-*.json; do
            if [ -f "$candidate" ]; then model=$candidate; fi
        done
        [ -n "$model" ] || { echo "check-generator-compat.sh: no model for $service under $models" >&2; exit 1; }
        "$work/aws-codegen" "$model" "$work/ws/aws/$(printf '%s' "$service" | tr -d '-')"
    done
    if ! sh "$root/scripts/check-clients.sh" "$work/ws"; then
        echo >&2
        echo "The runtime of this checkout does not compile what the generator of $ref wrote" >&2
        echo "for: $SERVICES. Users who generated a client with $ref have that code in their" >&2
        echo "projects: keep what it calls, or keep the change for the next major version." >&2
        exit 1
    fi
    checked=$((checked + 1))
done
echo "ok: the runtime compiles the clients ($SERVICES) written by the generator of $checked earlier release(s): $(echo $refs)"
