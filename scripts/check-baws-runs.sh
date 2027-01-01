#!/bin/sh
# Runs a built `baws` where there is nothing: an empty directory, an empty home and a bare
# environment, with no Blood on the PATH. It is what a machine that has only downloaded the
# program has.
#
#   scripts/check-baws-runs.sh PROGRAM                # `version` is held against the checkout
#   scripts/check-baws-runs.sh PROGRAM --tag v2.2.0   # and against the tag of a release
#
# What is checked:
#
#   - `PROGRAM version` prints `baws X.Y.Z`, where X.Y.Z is `aws.VERSION` of this checkout
#     (aws/aws.blood), and `written for Blood N`, where N is the toolchain workspace.blood
#     pins;
#   - with --tag: X.Y.Z is also the version the tag names. A release is tagged `v` and that
#     version, so `baws-v2.2.0-…` has to say `baws 2.2.0`; the tag of a rehearsal,
#     v2.2.0-rc.1, is of the commit that is to become v2.2.0 and names the same version.
#     The release workflow runs this on every program before it signs one: a tag that the
#     program does not name ends the release;
#   - `PROGRAM list sqs` prints the line of Amazon SQS;
#   - it wrote nothing into the directory it ran in, nor into the home.
#
# The program is run as it is: this builds nothing and needs no Blood. The steps of CI call
# it (.github/actions/baws, .github/workflows/crt-archives.yml).
#
# Status: 0 all of it holds; 1 something does not; 2 usage.
set -eu

usage() {
  echo "usage: check-baws-runs.sh PROGRAM [--tag vX.Y.Z]" >&2
  exit 2
}

program=''
tag=''
while [ "$#" -gt 0 ]; do
  case $1 in
    --tag)
      [ "$#" -ge 2 ] || usage
      tag=$2
      [ -n "$tag" ] || usage
      shift
      ;;
    -*) usage ;;
    *)
      [ -z "$program" ] || usage
      program=$1
      ;;
  esac
  shift
done
[ -n "$program" ] || usage
[ -f "$program" ] || { echo "check-baws-runs.sh: no such program: $program" >&2; exit 2; }

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
# By its full path: it is run from another directory.
case $program in
  */*) program=$(CDPATH='' cd -- "${program%/*}" && pwd -P)/${program##*/} ;;
  *) program=$(pwd -P)/$program ;;
esac

fail() {
  echo "check-baws-runs.sh: $*" >&2
  # Where a workflow runs this, the line is shown with the run.
  if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::error::$*"; fi
  exit 1
}

blood_version=$(sed -n 's/.*toolchain: *"\([0-9][0-9.]*\)".*/\1/p' "$ROOT/workspace.blood")
release=$(sed -n 's/^pub const VERSION: str = "\([0-9][0-9.]*\)".*/\1/p' "$ROOT/aws/aws.blood")
[ -n "$blood_version" ] || fail "workspace.blood pins no toolchain"
[ -n "$release" ] || fail "aws/aws.blood has no VERSION"

if [ -n "$tag" ]; then
  # As scripts/install-baws.sh reads a version; what follows the first `-` is the name of
  # a pre-release, which the program does not carry.
  if ! printf '%s\n' "$tag" | grep -E -q -x 'v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?'; then
    echo "check-baws-runs.sh: --tag takes the tag of a release, as v2.2.0 or v2.2.0-rc.1: $tag is none" >&2
    exit 2
  fi
  named=${tag#v}
  named=${named%%-*}
  if [ "$named" != "$release" ]; then
    fail "the tag $tag names the version $named, and aws.VERSION of its commit is $release: a release is tagged v and the version its packages carry (docs/project/contributing.md, Releasing)"
  fi
fi

bare=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/baws-bare.XXXXXX")
trap 'rm -rf "$bare"' EXIT
mkdir "$bare/home" "$bare/here"
cd "$bare/here"

# Nothing of the caller's environment: no Blood on the PATH, no toolchain in the home.
# Windows starts no program without the directory of the system.
run_bare() {
  if [ -n "${SYSTEMROOT:-}" ]; then
    env -i HOME="$bare/home" PATH=/usr/bin:/bin SYSTEMROOT="$SYSTEMROOT" "$program" "$@"
  else
    env -i HOME="$bare/home" PATH=/usr/bin:/bin "$program" "$@"
  fi
}

run_bare version >../version.raw || fail "\`${program##*/} version\` ended with status $?"
tr -d '\r' <../version.raw >../version
cat ../version
grep -q -x "baws $release" ../version ||
  fail "\`${program##*/} version\` does not say \`baws $release\`${tag:+, the version of the tag $tag}: it says \`$(sed -n 1p ../version)\`"
grep -q -x "written for Blood $blood_version" ../version ||
  fail "\`${program##*/} version\` does not say \`written for Blood $blood_version\`"

run_bare list sqs >../list.raw || fail "\`${program##*/} list sqs\` ended with status $?"
tr -d '\r' <../list.raw >../list
cat ../list
grep -q "^sqs	aws\.sqs	SQS	" ../list || fail "\`${program##*/} list sqs\` does not print the line of Amazon SQS"

# And it left nothing behind.
if [ -n "$(find "$bare/home" "$bare/here" -mindepth 1 | head -n 1)" ]; then
  ls -lA "$bare/home" "$bare/here" >&2
  fail "baws wrote into the directory it ran in, or into the home"
fi
echo "check-baws-runs.sh: ${program##*/} runs where there is nothing, and is baws $release${tag:+, as the tag $tag names it}"
