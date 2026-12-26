#!/bin/sh
# Checks that the runtime of this checkout still compiles what the generators of earlier
# releases wrote, and that the checked-in clients still are what those releases promised.
#
#   scripts/check-generator-compat.sh                  # every tag in api/generator-compat.txt
#   scripts/check-generator-compat.sh REF...           # these tags, commits or trees instead
#   scripts/check-generator-compat.sh --coverage OUT   # whether SERVICES below still reaches
#                                                      # everything generated code uses
#
# `scripts/add-client.sh` writes generated code into a user's project. That code calls
# `aws.internal` and the derive attributes of the runtime, and it stays as it was written
# when the user moves to a newer release. So within a major version the runtime keeps
# compiling what the generator of any earlier release of that major wrote (the rule is at
# the top of api/generator-compat.txt), and this is where that is checked. For each REF it:
#
#   1. takes the sources of the REF (`git archive`; a tag that is not here is fetched);
#   2. builds the REF's generator, from the REF's sources, with the Blood the REF pins;
#   3. fetches the models of the services below at the commit the REF pins
#      (the REF's own scripts/fetch-models.sh), and generates their clients;
#   4. type-checks those clients together with the runtime of this checkout
#      (scripts/check-clients.sh);
#   5. compares the clients checked in at the REF with those of this checkout
#      (scripts/check-models-update.sh): a patch release may only add to them. A difference
#      that changes or removes fails when this checkout has the minor version of the REF
#      (`aws.VERSION`); when the minor differs it is printed, for the release notes.
#
# CI runs it for the list and, on every push, for the commit under test, so that steps 1 to
# 5 run before there is a release to list: the generator of the tree itself has to write
# what its own runtime compiles from a copy that holds nothing else.
#
# A list without a tag passes, and says that nothing was checked. MODELS_DIR names a `models`
# directory to generate from in place of step 3's fetch, for a machine without a network;
# the models are then not the ones the REF pins, which does not matter to step 4.
#
# --coverage OUT reads a workspace written by `scripts/generate.sh --all` (every service) and
# collects what generated code uses of the runtime: every `aws.` name outside comments and
# strings (the `aws.internal` functions, the traits and types, the Support namespaces), and
# every key of an `@aws....(...)` attribute, with its value where the value picks a path of
# the runtime (protocol, format, time, auth). It prints how many of those names the clients
# of SERVICES reach, and fails when one is reached by none, naming it and a service that
# uses it: add that service to SERVICES. CI runs it in the job that generates every client.
#
# When step 4 fails, a change to the runtime broke generated code that users have. Bring back
# what that code calls (an old function can stay beside the new one), or keep the change for
# the next major version.
set -eu

# Directories of AWS's models. Together their clients use every name --coverage collects
# (185 names over the 459 models on 2026-12-26). The first ten are the clients people use
# most, one for each protocol and kind of code: awsJson1.0, restXml with streamed bodies and
# presigning, awsQuery, ec2Query, restJson1 with an event stream, awsJson1.1 with endpoint
# discovery, rpcv2Cbor, a signed request event stream, a generated-only client, HTTP/2. The
# others each bring a name the first ten do not use, chosen as the smallest client that
# does: `--coverage` says which when one is missing.
SERVICES="sqs s3 iam ec2 lambda dynamodb eventbridgev2 bedrock-runtime kinesis
sagemaker-runtime-http2 connect redshift sso account-access-runtime sns timestream-query
wisdom dataexchange sagemaker sagemaker-gateway-runtime iot-data-plane medical-imaging
glacier connecthealth docdb assurance"

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
PATH="$HOME/.blood/bin:$PATH"
export PATH

if [ "${1:-}" = --coverage ]; then
    [ "$#" -eq 2 ] || { echo "usage: scripts/check-generator-compat.sh [REF... | --coverage OUT_DIR]" >&2; exit 2; }
    [ -d "$2/aws" ] || { echo "check-generator-compat.sh: no generated workspace at $2" >&2; exit 2; }
    command -v python3 >/dev/null 2>&1 || { echo "check-generator-compat.sh --coverage needs python3" >&2; exit 2; }
    LC_ALL=C
    PYTHONUTF8=1
    PYTHONDONTWRITEBYTECODE=1
    PYTHONPATH=$root/scripts
    export LC_ALL PYTHONUTF8 PYTHONDONTWRITEBYTECODE PYTHONPATH
    # shellcheck disable=SC2086
    exec python3 - "$2" $SERVICES <<'PY'
import glob, os, re, sys

from blood_decls import mask

REFERENCE = re.compile(r'(?<![\w.])aws\.(\w+)(?:\.(\w+))?')
ATTRIBUTE = re.compile(r'@(aws\.\w+)\(')
KEY = re.compile(r'[(,]\s*(\w+):')
# The keys whose value picks a path of the runtime.
VALUED = ('protocol', 'format', 'time', 'auth')


def sources(directory):
    return [f for f in sorted(glob.glob(os.path.join(directory, '*.blood')))
            if not f.endswith(('_tests.blood', '/package.blood'))]


def names_of(directory, packages):
    """What the package in `directory` uses of the runtime."""
    out = set()
    for path in sources(directory):
        code, bare = mask(open(path, encoding='utf8').read())
        for m in REFERENCE.finditer(bare):
            first, second = m.group(1), m.group(2)
            if first in packages:
                continue        # its own declarations, or another client's
            if second and (first[0].islower() or second[0].islower()):
                out.add(f'aws.{first}.{second}')
            else:
                out.add(f'aws.{first}')
        for m in ATTRIBUTE.finditer(bare):
            depth, end = 1, m.end()
            while depth and end < len(bare):
                depth += (bare[end] in '([{') - (bare[end] in ')]}')
                end += 1
            for k in KEY.finditer(bare, m.end() - 1, end - 1):
                out.add(f'@{m.group(1)}({k.group(1)})')
                value = re.match(r'\s*"([^"]*)"', code[k.end():end - 1])
                if value and k.group(1) in VALUED:
                    out.add(f'@{m.group(1)}({k.group(1)}: "{value.group(1)}")')
    return out


root = os.path.join(sys.argv[1], 'aws')
listed = [s.replace('-', '') for s in sys.argv[2:]]
packages = {d for d in os.listdir(root) if os.path.isfile(os.path.join(root, d, 'service.blood'))}
absent = [p for p in listed if p not in packages]
if absent:
    sys.exit(f'check-generator-compat.sh: SERVICES names what {sys.argv[1]} does not hold: {" ".join(absent)}')
uses = {p: names_of(os.path.join(root, p), packages) for p in sorted(packages)}
every = set().union(*uses.values())
reached = set().union(*(uses[p] for p in listed))
internal = {n for n in every if n.startswith('aws.internal.')}
print(f'The clients of SERVICES ({len(listed)} of the {len(packages)} generated) reach {len(reached)} of the '
      f'{len(every)} names generated code uses of the runtime ({len(reached & internal)} of {len(internal)} in aws.internal).')
if reached == every:
    print('ok: check-generator-compat.sh type-checks a client for every one of them')
    sys.exit(0)
size = lambda p: sum(os.path.getsize(f) for f in sources(os.path.join(root, p)) if not f.endswith('endpoint_rules.blood'))
print('Reached by no client of SERVICES:', file=sys.stderr)
for name in sorted(every - reached):
    users = sorted((p for p in uses if name in uses[p]), key=lambda p: (size(p), p))
    print(f'  {name}    used by {len(users)}, the smallest: {users[0]}', file=sys.stderr)
more = []
while reached != every:
    best = max(sorted(uses), key=lambda p: (len(uses[p] - reached), -size(p)))
    more.append(best)
    reached |= uses[best]
print(f'Add to SERVICES in scripts/check-generator-compat.sh (by the name of the model\'s directory): {" ".join(more)}', file=sys.stderr)
sys.exit(1)
PY
fi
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

# version_of DIR: the `aws.VERSION` of the sources in DIR.
version_of() {
    sed -n 's/^pub const VERSION: str = "\([0-9][0-9.]*\)".*/\1/p' "$1/aws/aws.blood"
}
version=$(version_of "$root")
[ -n "$version" ] || { echo "check-generator-compat.sh: aws/aws.blood states no VERSION" >&2; exit 1; }
services=$(echo $SERVICES)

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
        echo "for: $services. Users who generated a client with $ref have that code in their" >&2
        echo "projects: keep what it calls, or keep the change for the next major version." >&2
        exit 1
    fi

    # The clients checked in at the REF against those of this checkout.
    then_version=$(version_of "$then")
    echo "== the checked-in clients of $ref (${then_version:-no version}) against those of this checkout ($version)"
    status=0
    sh "$root/scripts/check-models-update.sh" "$then" "$root" || status=$?
    if [ "$status" -eq 1 ]; then
        if [ -n "$then_version" ] && [ "${then_version%.*}" != "${version%.*}" ]; then
            echo "$version is another minor version than $then_version: the lines above are for its release notes."
        else
            echo >&2
            echo "The checked-in clients change or remove what they declared at $ref, and this checkout" >&2
            echo "is $version, the same minor version: a patch release may only add to them. Either the" >&2
            echo "change is a mistake of the generator, or the release has to be the next minor" >&2
            echo "(aws.VERSION and the package.blood files), with those lines in its notes." >&2
            exit 1
        fi
    elif [ "$status" -ne 0 ]; then
        echo "check-generator-compat.sh: the checked-in clients of $ref could not be compared" >&2
        exit 1
    fi
    checked=$((checked + 1))
done
echo "ok: for $checked earlier generator(s) ($(echo $refs)) the runtime compiles the clients written for: $services"
