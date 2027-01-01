#!/bin/sh
# Type-checks a workspace written by `scripts/generate.sh --all`:
#
#     scripts/check-clients.sh OUT_DIR          # every package
#     scripts/check-clients.sh OUT_DIR 2/8      # the second of eight shards
#
#     scripts/check-clients.sh --test OUT_DIR 2/8   # the same clients, each with the
#                                                   # package of its test layer
#
# Shard K/N is every Nth client in name order, starting at the Kth, type-checked together
# with the runtime. The package of a client's test layer (`aws/sqstest` beside `aws/sqs`,
# what `aws.codegen --test` writes) is no client: it is checked with its client, and only
# with --test, since the layers of the large services take minutes to check. Without a shard,
# and without --test, every package of the workspace is checked, the layers too. CI checks the shards in parallel jobs. The script rewrites
# OUT_DIR/workspace.blood to name the packages it checks. A workspace or a shard without a
# package is an error: nothing would have been checked.
set -eu

usage() {
    echo "usage: scripts/check-clients.sh [--test] OUT_DIR [SHARD/SHARDS]" >&2
    exit 2
}

# Which of the test layers are checked: those of the picked clients (--test), none (a shard
# without it), or all of them (neither).
layers=all
if [ "${1:-}" = --test ]; then
    layers=picked
    shift
elif [ "$#" -eq 2 ]; then
    layers=none
fi
[ "$#" -eq 1 ] || [ "$#" -eq 2 ] || usage
out=$1
shard=${2:-1/1}
case $shard in
    */*) ;;
    *) usage ;;
esac
k=${shard%/*}
n=${shard#*/}
case "$k$n" in
    *[!0-9]* | '') usage ;;
esac
[ "$k" -ge 1 ] && [ "$k" -le "$n" ] || usage
[ -d "$out/aws" ] || { echo "check-clients.sh: no generated workspace at $out" >&2; exit 2; }

PATH="$HOME/.blood/bin:$PATH"
LC_ALL=C
export PATH LC_ALL

members='"aws"'
seen=0
picked=0
with_layer=0
for dir in "$out"/aws/*/; do
    [ -f "${dir}package.blood" ] || continue
    # The package of a test layer is taken with its client, below.
    [ -f "${dir}service.blood" ] || [ ! -f "${dir}test.blood" ] || continue
    if [ $((seen % n)) -eq $((k - 1)) ]; then
        name=$(basename "$dir")
        members="$members, \"aws/$name\""
        picked=$((picked + 1))
        if [ "$layers" != none ] && [ -f "$out/aws/${name}test/test.blood" ] && [ ! -f "$out/aws/${name}test/service.blood" ]; then
            members="$members, \"aws/${name}test\""
            with_layer=$((with_layer + 1))
        fi
    fi
    seen=$((seen + 1))
done
# Every client, not only some: the jobs that run this say "the test layers of all clients".
if [ "$layers" = picked ] && [ "$with_layer" -ne "$picked" ]; then
    echo "check-clients.sh: --test, and only $with_layer of the $picked clients of shard $k/$n in $out have a test layer: generate them with scripts/generate.sh --all --test" >&2
    exit 1
fi
# The pin is the one `generate.sh --all` gave the workspace: the Blood of the repository the
# packages were generated from.
blood_version=$(sed -n 's/.*toolchain: *"\([0-9][0-9.]*\)".*/\1/p' "$out/workspace.blood")
if [ -z "$blood_version" ]; then
    echo "check-clients.sh: $out/workspace.blood pins no toolchain: generate it again" >&2
    exit 1
fi
printf 'Workspace { members: [%s], toolchain: "%s" }\n' "$members" "$blood_version" > "$out/workspace.blood"

if [ "$picked" -eq 0 ]; then
    echo "check-clients.sh: shard $k/$n of the $seen packages in $out holds none" >&2
    exit 1
fi
if [ "$with_layer" -gt 0 ]; then
    echo "== type-checking $picked of $seen packages in $out (shard $k/$n), and the test layers of $with_layer"
else
    echo "== type-checking $picked of $seen packages in $out (shard $k/$n)"
fi
(cd "$out" && blood check)
