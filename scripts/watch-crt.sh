#!/bin/sh
# Says whether a library of the AWS Common Runtime has a release newer than the one this
# repository pins (the table of scripts/build-crt.sh: each library with its tag and its
# commit), moves the pins to the newest releases, and keeps one pull request that does so.
# .github/workflows/crt.yml runs it once a day.
#
#   scripts/watch-crt.sh [--out DIR]
#       Asks GitHub for the tags of each pinned library. A release is a tag `v1.2.3`; any
#       other tag is not looked at (scripts/watch-lib.sh). When no library has a release
#       newer than its pin, says so and ends. Otherwise prints the title and the text of
#       the pull request, and for a library that has patches under aws/crt/patches says
#       whether each still applies to the newer sources, which it fetches and does not
#       build. It changes nothing in the checkout.
#   scripts/watch-crt.sh --apply [DIR]
#       Moves the pins in this checkout: to what DIR says (the --out of a run above), or,
#       without DIR, to what it finds now. See "The move" below. It commits nothing.
#   scripts/watch-crt.sh --pr DIR
#       Makes the pull requests of the repository say what DIR says: see "The pull request"
#       below. Needs `gh`, GH_TOKEN, GH_REPO, and a checkout that may push. Run with --print
#       in place of --pr, it prints what it would push and the `gh` commands that write,
#       runs only those that read, and leaves the checkout as it is.
#   scripts/watch-crt.sh --self-test
#       Runs the move and the pull request on a repository and a `gh` it writes itself: no
#       network, no Blood.
#
# CRT_WATCH_PINS names a file that stands for the table (what `scripts/build-crt.sh --pins`
# prints), to see what the script says of other pins. CRT_WATCH_RUN_URL is linked in the text.
#
# The move (--apply). Four files say which CRT this is, and all four are written:
#
#   scripts/build-crt.sh           the table: the tag and the commit of each library that moved
#   baws/crt_pins.blood            what `baws doctor` knows: the same rows, and the SHA-256 of
#                                  scripts/build-crt.sh, which changed with its table
#   docs/data/crt-history.json     which CRT each release has, and the table of README.md that
#   README.md                      is made from it: `node docs/scripts/crt-history.mjs --write`
#
# baws/crt_pins.blood is the file of scripts/crt-pins.sh, which is written in Blood. Here
# its rows are rewritten in place, so that a job without Blood can do it; where Blood is
# on the PATH, `scripts/crt-pins.sh --check` then has to agree, and CI runs that check in
# any case. Without `node` the last two are left, and that is said. Nothing else is
# touched: a patch under aws/crt/patches, and the sentences that name the release a patch
# was written against, are a person's to change.
#
# The pull request (--pr). There is one, from the branch `deps/aws-crt` to the default
# branch (CRT_WATCH_BASE, default main), for all the libraries that moved:
#
#   - `moved`: the move is made in the checkout and committed as github-actions[bot]. The
#     branch is made, or replaced by that one commit when its files are no longer those
#     (another release, or a default branch that went on); no other branch is pushed to.
#     The pull request is opened, or its title and text rewritten. When the branch was
#     pushed, or the pull request is new, CI and the build of the website are started on
#     the branch (`gh workflow run`), and a comment links the run of CI: a push made with
#     the token of a workflow starts no workflow by itself.
#   - `current`: an open pull request is closed with a comment, and the branch deleted.
#   - A branch that holds a commit of somebody else is left as it is, in both cases: a
#     person is at work on it. A pull request of the same title that a person closed
#     without merging is not opened again: the next release of a library changes the title.
#
# DIR (--out) holds:
#
#   state      `current` or `moved`
#   moves      for `moved`: NAME|REPOSITORY|PINNED TAG|LATEST TAG|ITS COMMIT, one line a library
#   patches    for `moved`: PATH|yes or no, for each patch of a library that moved
#   title      for `moved`: AWS Common Runtime: <library> <tag>, ...
#   body.md    for `moved`: the text of the pull request
#   summary    one line, for a log
#
# What comes from the libraries' repositories is tags and commits, and both are held to
# their shape (scripts/watch-lib.sh) where they are read, and again before --apply and --pr
# write them anywhere: digits and dots after a `v`, forty hexadecimal digits. The names and
# the addresses of the libraries are those of scripts/build-crt.sh, never those of DIR.
#
# Status: 0 it could say what it found; 1 the self-test failed; 2 usage, or it could not
# look or could not write: GitHub did not answer, the table is not what DIR was written
# for, `scripts/crt-pins.sh --check` does not agree, `git` or `gh` refused.
set -eu

me=watch-crt.sh
PREFIX='AWS Common Runtime:'
BRANCH=deps/aws-crt
BOT_NAME='github-actions[bot]'
BOT_EMAIL='41898282+github-actions[bot]@users.noreply.github.com'
FILES='scripts/build-crt.sh baws/crt_pins.blood docs/data/crt-history.json README.md'

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
# shellcheck source=scripts/watch-lib.sh
. "$root/scripts/watch-lib.sh"

usage() {
    {
        echo "usage: scripts/watch-crt.sh [--out DIR]"
        echo "       scripts/watch-crt.sh --apply [DIR]"
        echo "       scripts/watch-crt.sh --pr DIR | --print DIR"
        echo "       scripts/watch-crt.sh --self-test"
    } >&2
    exit 2
}

sha256() {
    if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1
}

# ---- pins > the table of the checkout, each line held to its shape.
pins() {
    if [ -n "${CRT_WATCH_PINS:-}" ]; then
        p_table=$(cat "$CRT_WATCH_PINS") || cannot "cannot read $CRT_WATCH_PINS"
    else
        p_table=$(sh "$root/scripts/build-crt.sh" --pins) || cannot "scripts/build-crt.sh --pins failed"
    fi
    [ -n "$p_table" ] || cannot "scripts/build-crt.sh pins no library"
    printf '%s\n' "$p_table" | while IFS='|' read -r name repo tag commit rest; do
        printf '%s\n' "$name" | grep -Eq '^[a-z0-9][a-z0-9-]{0,40}$' || cannot "the table has '$name' for the name of a library"
        printf '%s\n' "$repo" | grep -Eq '^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' ||
            cannot "the table has '$repo' for the repository of $name"
        if ! is_tag "$tag" || ! is_commit "$commit" || [ -n "$rest" ]; then cannot "the table's line for $name is not NAME|REPOSITORY|TAG|COMMIT"; fi
    done || exit 2
    printf '%s\n' "$p_table"
}

# ---- moves_of DIR > the lines of DIR/moves, each held against the table of the checkout:
# the library is one of the table, at the tag the line says it moves from, and the tag and
# the commit it moves to are a tag and a commit. The repository is the table's.
moves_of() {
    [ -s "$1/moves" ] || cannot "$1 has no moves"
    pins > "$work/table"
    : > "$work/moves"
    while IFS='|' read -r name _ old new commit rest; do
        if ! is_tag "$old" || ! is_tag "$new" || ! is_commit "$commit" || [ -n "$rest" ]; then
            cannot "a line of $1/moves is not NAME|REPOSITORY|TAG|TAG|COMMIT"
        fi
        repo=$(awk -F '|' -v name="$name" -v old="$old" '$1 == name && $3 == old { print $2 }' "$work/table")
        [ -n "$repo" ] || cannot "$1/moves moves $name from $old, and scripts/build-crt.sh does not pin $name at $old"
        echo "$name|$repo|$old|$new|$commit" >> "$work/moves"
    done < "$1/moves"
    [ "$(cut -d '|' -f 1 "$work/moves" | sort | uniq -d | wc -l)" -eq 0 ] || cannot "$1/moves names a library twice"
    cat "$work/moves"
}

# ---- look: fills $out.
look() {
    pins > "$work/table"
    : > "$out/moves"
    : > "$out/patches"
    : > "$work/between"
    while IFS='|' read -r name repo tag commit; do
        remote_tags "$repo" > "$work/tags"
        after "$tag" < "$work/tags" > "$work/newer"
        [ -s "$work/newer" ] || continue
        latest=$(tail -n 1 "$work/newer")
        new=$(echo "$latest" | cut -d ' ' -f 2)
        new_commit=$(echo "$latest" | cut -d ' ' -f 3)
        if ! is_tag "$new" || ! is_commit "$new_commit"; then cannot "$repo gave '$new' at '$new_commit' for its newest release"; fi
        echo "$name|$repo|$tag|$new|$new_commit" >> "$out/moves"
        echo "$name|$(cut -d ' ' -f 2 "$work/newer" | tr '\n' ' ')" >> "$work/between"
        # The patches of this library, against the newer sources: fetched, and not built.
        for patch in "$root/aws/crt/patches/$name"/*.patch; do
            [ -f "$patch" ] || continue
            if [ ! -d "$work/src/$name" ]; then
                mkdir -p "$work/src"
                git -c advice.detachedHead=false clone -q --depth 1 --branch "$new" "$repo" "$work/src/$name" 2> /dev/null ||
                    cannot "could not fetch $name at $new from $repo"
                [ "$(git -C "$work/src/$name" rev-parse HEAD)" = "$new_commit" ] ||
                    cannot "$repo has two answers for the commit of $new"
            fi
            if git -C "$work/src/$name" apply --check "$patch" 2> /dev/null; then applies=yes; else applies=no; fi
            echo "aws/crt/patches/$name/$(basename "$patch")|$applies" >> "$out/patches"
        done
    done < "$work/table" || exit 2
    libraries=$(wc -l < "$work/table" | tr -d ' ')
    if [ ! -s "$out/moves" ]; then
        rm -f "$out/moves" "$out/patches"
        echo current > "$out/state"
        echo "no change: each of the $libraries libraries scripts/build-crt.sh pins is at its newest release" > "$out/summary"
        return 0
    fi
    echo moved > "$out/state"
    echo "$PREFIX $(awk -F '|' '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $1, $4 }' "$out/moves")" > "$out/title"
    text "$libraries" > "$out/body.md"
    cat "$out/title" > "$out/summary"
}

# ---- text LIBRARIES > the text of the pull request, from $out/moves, $out/patches and $work/between.
text() {
    moved=$(wc -l < "$out/moves" | tr -d ' ')
    echo "AWS has released newer versions of $moved of the $1 libraries of the AWS Common Runtime that \`scripts/build-crt.sh\` pins. This moves each pin to the newest release, the tag and the commit the tag names."
    echo
    echo '| Library | Pinned | Latest | Its commit | What changed |'
    echo '|---|---|---|---|---|'
    while IFS='|' read -r name repo old new commit; do
        echo "| $name | [$old]($repo/releases/tag/$old) | [$new]($repo/releases/tag/$new) | [\`$(echo "$commit" | cut -c1-7)\`]($repo/commit/$commit) | [$old...$new]($repo/compare/$old...$new) |"
    done < "$out/moves"
    echo
    echo "The release notes to read, oldest first:"
    echo
    while IFS='|' read -r name repo _ _ _; do
        printf -- '- %s:' "$name"
        # Tags, which are words.
        # shellcheck disable=SC2013
        for tag in $(awk -F '|' -v name="$name" '$1 == name { print $2 }' "$work/between"); do
            printf ' [%s](%s/releases/tag/%s)' "$tag" "$repo" "$tag"
        done
        echo
    done < "$out/moves"
    echo
    echo "### What this pull request changes"
    echo
    echo "The four files that say which CRT this is, and nothing else: the table of \`scripts/build-crt.sh\`; \`baws/crt_pins.blood\`, which is what \`baws doctor\` knows; \`docs/data/crt-history.json\` and the table of \`README.md\` that is made from it. \`scripts/watch-crt.sh --apply\` wrote them, and writes the same on a clone."
    echo
    if [ -s "$out/patches" ]; then
        echo "### The patches"
        echo
        while IFS='|' read -r path applies; do
            if [ "$applies" = yes ]; then
                echo "- \`$path\` **still applies** to the newer sources. That says the lines around it are as they were, and not that it is still needed: its head says when to drop it."
            else
                echo "- \`$path\` **no longer applies** to the newer sources, so \`scripts/build-crt.sh\` stops there. Either the release has what the patch adds, and the file goes, as its head says; or the lines around it moved, and the patch is written anew."
            fi
        done < "$out/patches"
        echo
    fi
    echo "### Before this is merged"
    echo
    echo "A new CRT is new code under every request, so this is not merged on a green run alone:"
    echo
    echo "- [ ] **CI is green on this branch.** A comment below links the run, which the job started: see the note under the list. It builds the CRT from the new sources on the four systems, packs and installs the archives a release would carry (\"CRT archives\"), runs \`scripts/check-shim.sh\` plain and under the sanitizers, the tests, the examples against AWS Emulator, and \`scripts/crt-pins.sh --check\`."
    echo "- [ ] **The release notes above are read**, for a default that changed and for anything about TLS, the trust store or signing: \`aws/crt/shim.c\` is written against the behaviour of the pinned releases."
    if [ -s "$out/patches" ]; then
        echo "- [ ] **Each patch is looked at again**: whether the newer release has what the patch adds. A patch that goes, or changes, changes the CRT once more: \`scripts/crt-pins.sh\`, then \`node docs/scripts/crt-history.mjs --write\`, and the sentences that name the release it was written against (the head of the patch, \`aws/crt/crt_check.c\`, \`aws/crt/shim_check.c\`)."
    else
        echo "- [ ] **\`aws/crt/patches\` is looked at**: no library that moved has a patch there, so there is nothing to apply anew."
    fi
    echo "- [ ] **The first entry of \`docs/data/crt-history.json\` is right.** \`crt-history.mjs --write\` lists the new CRT as that of the next release. Where the version of the checkout was set and not yet tagged, its line is moved into the first entry by hand."
    echo "- [ ] **The notes of the release that carries this say so**: a pin may move in any release, and [the promise](https://github.com/guizmaii-opensource/blood-aws/blob/main/docs/project/compatibility.md#crt-promise) is that the notes name it. The archives of a release are built by its own workflow, from the pins of its tag: nothing of them is checked in here."
    echo
    echo "GitHub starts no workflow for a push or a pull request that a workflow made with its own token, so the checks below this text are those of the run of CI the job started on the branch (\`workflow_dispatch\`), which a comment links. GitHub also lists runs of the pull request itself that wait for an approval (\"action required\"): they are made for every pull request of a bot, need no approval, and would skip every job, since a pull request's own run is for forks only. A push by a person to this branch starts the workflows as any push does. This branch is the job's: it is replaced as a whole when another release appears or the default branch goes on, unless somebody else has committed to it, and then it is left alone."
    echo
    echo '---'
    echo
    if [ -n "${CRT_WATCH_RUN_URL:-}" ]; then where=" in [this run]($CRT_WATCH_RUN_URL)"; else where=''; fi
    echo "Written by \`scripts/watch-crt.sh\`$where on $(today). It looks once a day, rewrites this text while a pin is behind, and closes the pull request when none is. To see the same on a clone: \`scripts/watch-crt.sh\`, and \`scripts/watch-crt.sh --apply\` for the move."
}

# ---- apply MOVES: moves the pins of the checkout to what the file MOVES says (the lines
# of moves_of). Says what it wrote.
apply() {
    script=$root/scripts/build-crt.sh
    known=$root/baws/crt_pins.blood
    [ -f "$known" ] || cannot "no baws/crt_pins.blood"
    awk -F '|' '
        NR == FNR { tag[$1] = $4; commit[$1] = $5; from[$1] = $3; next }
        NF == 4 && ($1 in tag) && $3 == from[$1] && $2 ~ /^https:/ { print $1 "|" $2 "|" tag[$1] "|" commit[$1]; next }
        { print }
    ' "$1" "$script" > "$work/build-crt.sh"
    awk -F '|' -v sum="$(sha256 "$work/build-crt.sh")" '
        NR == FNR { tag[$1] = $4; commit[$1] = $5; next }
        {
            if (split($0, q, "\"") == 7 && q[1] == "    (" && (q[2] in tag) && q[7] == "),") {
                print "    (\"" q[2] "\", \"" tag[q[2]] "\", \"" commit[q[2]] "\"),"
                next
            }
            if ($0 ~ /^priv const CRT_BUILD_SCRIPT: str = "[0-9a-f]+"$/) {
                print "priv const CRT_BUILD_SCRIPT: str = \"" sum "\""
                next
            }
            print
        }
    ' "$1" "$known" > "$work/crt_pins.blood"
    # Each library that moves has its new row in both files, once.
    while IFS='|' read -r name repo _ new commit; do
        [ "$(grep -cxF -- "$name|$repo|$new|$commit" "$work/build-crt.sh")" -eq 1 ] ||
            cannot "could not write the row of $name into the table of scripts/build-crt.sh"
        [ "$(grep -cxF -- "    (\"$name\", \"$new\", \"$commit\")," "$work/crt_pins.blood")" -eq 1 ] ||
            cannot "could not write the row of $name into baws/crt_pins.blood"
    done < "$1"
    grep -qxF "priv const CRT_BUILD_SCRIPT: str = \"$(sha256 "$work/build-crt.sh")\"" "$work/crt_pins.blood" ||
        cannot "could not write the SHA-256 of scripts/build-crt.sh into baws/crt_pins.blood"
    # cat, and not mv: the files keep their modes.
    cat "$work/build-crt.sh" > "$script"
    cat "$work/crt_pins.blood" > "$known"
    echo "wrote scripts/build-crt.sh and baws/crt_pins.blood"
    if [ ! -f "$root/docs/scripts/crt-history.mjs" ] || ! command -v node > /dev/null 2>&1; then
        echo "left to do, for want of node: node docs/scripts/crt-history.mjs --write (docs/data/crt-history.json and the table of README.md)"
    else
        (cd "$root" && node docs/scripts/crt-history.mjs --write) || cannot "node docs/scripts/crt-history.mjs --write failed"
    fi
    if PATH="$HOME/.blood/bin:$PATH" command -v blood > /dev/null 2>&1 && [ -f "$root/docs/data/crt-history.json" ]; then
        (cd "$root" && sh scripts/crt-pins.sh --check) || cannot "scripts/crt-pins.sh --check does not agree with what was written"
    else
        echo "not run, for want of Blood: scripts/crt-pins.sh --check, which CI runs"
    fi
}

# ---- pr DIR HOW: HOW is `run` or `print`.
pr() {
    dir=$1
    how=$2
    base=${CRT_WATCH_BASE:-main}
    [ -f "$dir/state" ] || cannot "$dir is not what a run of this script wrote (no state in it)"
    state=$(cat "$dir/state")
    command -v gh > /dev/null 2>&1 || cannot "--pr needs gh"
    cd "$root"
    would() {
        printf 'would run:'
        for word in "$@"; do
            case $word in
                *[!A-Za-z0-9_./:=+-]* | '') printf " '%s'" "$word" ;;
                *) printf ' %s' "$word" ;;
            esac
        done
        printf '\n'
    }
    act() {
        if [ "$how" = print ]; then would gh "$@"; else gh "$@" || cannot "gh $1 $2 failed"; fi
    }
    number=$(gh pr list --head "$BRANCH" --state open --limit 10 --json number --jq 'sort_by(-.number) | .[0].number // empty') ||
        cannot "gh pr list failed"
    case $number in *[!0-9]*) cannot "gh pr list gave '$number' for a number" ;; esac
    remote=$(git ls-remote --heads origin "refs/heads/$BRANCH" | cut -f 1) || cannot "the repository did not say whether it has the branch $BRANCH"
    theirs=no
    if [ -n "$remote" ]; then
        is_commit "$remote" || cannot "the repository gave '$remote' for the branch $BRANCH"
        git fetch -q origin "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH" || cannot "could not fetch the branch $BRANCH"
        # Every commit of the branch that the checkout does not have is the job's own, or
        # the branch is somebody's.
        if git log --format=%ae "HEAD..refs/remotes/origin/$BRANCH" | grep -qvxF "$BOT_EMAIL"; then theirs=yes; fi
    fi
    case $state in
        current)
            if [ -n "$number" ]; then
                act pr close "$number" --comment "No library of the AWS Common Runtime has a release newer than its pin any more: $(head -n 1 "$dir/summary" | cut -c1-300 | tame)"
                echo "closed #$number: the pins are current"
            fi
            if [ -n "$remote" ] && [ "$theirs" = yes ]; then
                echo "left the branch $BRANCH as it is: it holds a commit that is not this job's"
            elif [ -n "$remote" ]; then
                if [ "$how" = print ]; then would git push origin --delete "$BRANCH"; else
                    git push -q origin --delete "$BRANCH" || cannot "could not delete the branch $BRANCH"
                fi
                echo "deleted the branch $BRANCH"
            elif [ -z "$number" ]; then
                echo "nothing to do: the pins are current, and there is no pull request and no branch"
            fi
            ;;
        moved)
            if [ ! -s "$dir/title" ] || [ ! -s "$dir/body.md" ]; then cannot "$dir has no title or no text"; fi
            moves_of "$dir" > "$work/checked"
            # The title is written here, from the moves that were just held to their shape.
            title="$PREFIX $(awk -F '|' '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $1, $4 }' "$work/checked")"
            [ "$(wc -c < "$dir/body.md")" -le 65000 ] || cannot "the text in $dir is longer than a pull request takes"
            # The text was written by the job that read the releases.
            tame_file "$dir/body.md"
            if [ "$theirs" = yes ]; then
                echo "left the branch $BRANCH as it is: it holds a commit that is not this job's. Wanted now: $title"
                return 0
            fi
            if [ -z "$number" ]; then
                declined=$(gh pr list --head "$BRANCH" --state closed --limit 30 --json title,mergedAt \
                    --jq '.[] | select(.mergedAt == null) | .title') || cannot "gh pr list failed"
                if printf '%s\n' "$declined" | grep -qxF -- "$title"; then
                    echo "nothing to do: a pull request \"$title\" was closed without being merged, and is not opened again"
                    return 0
                fi
            fi
            pushed=no
            if [ "$how" = print ]; then
                would git commit --author "$BOT_NAME <$BOT_EMAIL>" -m "$title" -- "the move of scripts/watch-crt.sh --apply"
                would git push --force-with-lease="refs/heads/$BRANCH:$remote" origin "HEAD:refs/heads/$BRANCH" -- "unless the branch has those files already"
                head=${remote:-HEAD}
                pushed=yes
            else
                [ -z "$(git status --porcelain)" ] || cannot "the checkout has changes of its own: --pr commits in it"
                git checkout -q --detach || cannot "git checkout --detach failed"
                apply "$work/checked"
                # The four files, and those only.
                for file in $FILES; do
                    if [ -f "$file" ]; then git add -- "$file" || cannot "git add failed"; fi
                done
                if git status --porcelain | grep -qv '^[MA]  '; then cannot "the move changed a file that is not one of its four"; fi
                {
                    echo "$title"
                    echo
                    awk -F '|' '{ print $1 ": " $3 " -> " $4 " (" $5 ")" }' "$work/checked"
                    echo
                    echo "Written by scripts/watch-crt.sh --apply."
                } > "$work/message"
                git -c user.name="$BOT_NAME" -c user.email="$BOT_EMAIL" commit -q --author "$BOT_NAME <$BOT_EMAIL>" -F "$work/message" ||
                    cannot "git commit failed"
                head=$(git rev-parse HEAD)
                if [ -n "$remote" ] && [ "$(git rev-parse "HEAD^{tree}")" = "$(git rev-parse "$remote^{tree}")" ]; then
                    head=$remote
                    echo "the branch $BRANCH has those files already"
                else
                    git push -q --force-with-lease="refs/heads/$BRANCH:$remote" origin "HEAD:refs/heads/$BRANCH" ||
                        cannot "could not push the branch $BRANCH"
                    pushed=yes
                    echo "pushed $BRANCH at $head"
                fi
            fi
            if [ -n "$number" ]; then
                act pr edit "$number" --title "$title" --body-file "$dir/body.md"
                echo "rewrote #$number: $title"
            elif [ "$how" = print ]; then
                would gh pr create --head "$BRANCH" --base "$base" --title "$title" --body-file "$dir/body.md"
                number=NUMBER
            else
                url=$(gh pr create --head "$BRANCH" --base "$base" --title "$title" --body-file "$dir/body.md" 2> "$work/gh.err") || {
                    cat "$work/gh.err" >&2
                    if grep -qi 'not permitted to create' "$work/gh.err"; then
                        cannot "GitHub Actions may not open pull requests in this repository. The branch $BRANCH is pushed. Switch on \"Allow GitHub Actions to create and approve pull requests\" (Settings, Actions, General, Workflow permissions), and run the workflow again"
                    fi
                    cannot "gh pr create failed"
                }
                number=${url##*/}
                case $number in *[!0-9]* | '') cannot "gh pr create gave '$url'" ;; esac
                pushed=yes
                echo "opened #$number: $title"
            fi
            if [ "$pushed" = yes ]; then
                # A push with the token of a workflow starts none: the job starts CI itself.
                # The website too: its build reads the pins this pull request changes.
                act workflow run ci.yml --ref "$BRANCH"
                act workflow run website.yml --ref "$BRANCH"
                run=''
                tries=0
                while [ "$how" = run ] && [ -z "$run" ] && [ "$tries" -lt 8 ]; do
                    sleep "${CRT_WATCH_WAIT:-5}"
                    run=$(gh run list --workflow ci.yml --branch "$BRANCH" --event workflow_dispatch --limit 5 --json url,headSha \
                        --jq "[.[] | select(.headSha == \"$head\")][0].url // empty") || run=''
                    tries=$((tries + 1))
                done
                case $run in
                    https://github.com/*/actions/runs/*) said="CI was started on \`$(echo "$head" | cut -c1-7)\`, the commit of this branch: $run" ;;
                    *) said="CI was started on this branch (\`gh workflow run ci.yml --ref $BRANCH\`). Its run is the newest of the branch in the Actions page: no address of it was there to link yet." ;;
                esac
                act pr comment "$number" --body "$said"
                echo "started CI on $BRANCH"
            fi
            ;;
        *) cannot "$dir/state says '$state'" ;;
    esac
}

self_test() {
    dir=$(mktemp -d "${TMPDIR:-/tmp}/watch-crt.XXXXXX")
    trap 'rm -rf "$dir"' EXIT
    failed=0
    check() {
        what=$1 file=$2
        shift 2
        for wanted in "$@"; do
            if ! grep -qF -- "$wanted" "$file"; then
                echo "self-test: $what does not say: $wanted" >&2
                sed 's/^/    /' "$file" >&2
                failed=1
            fi
        done
    }
    quiet() { "$@" > /dev/null 2>&1; }
    # A repository with what the move reads and writes, and where it is pushed from.
    tree=$dir/tree
    quiet git init --bare -b main "$dir/origin.git"
    quiet git init -b main "$tree"
    mkdir -p "$tree/scripts" "$tree/baws"
    cp "$root/scripts/watch-crt.sh" "$root/scripts/watch-lib.sh" "$root/scripts/build-crt.sh" "$tree/scripts/"
    cp "$root/baws/crt_pins.blood" "$tree/baws/"
    (cd "$tree" && git add . && git -c user.name=somebody -c user.email=somebody@example.com commit -q -m first &&
        git remote add origin "$dir/origin.git" && quiet git push origin main)
    sh "$tree/scripts/build-crt.sh" --pins > "$dir/table"
    first=$(sed -n 1p "$dir/table" | cut -d '|' -f 1)
    last=$(tail -n 1 "$dir/table" | cut -d '|' -f 1)
    c1=1111111111111111111111111111111111111111
    c2=2222222222222222222222222222222222222222
    out=$dir/out
    mkdir "$out"
    {
        awk -F '|' -v c="$c1" 'NR == 1 { print $1 "|" $2 "|" $3 "|v98.0.1|" c }' "$dir/table"
        awk -F '|' -v c="$c2" 'END { print $1 "|https://example.com/not/the/table|" $3 "|v99.2|" c }' "$dir/table"
    } > "$out/moves"
    echo moved > "$out/state"
    echo "AWS Common Runtime: $first v98.0.1, $last v99.2" > "$out/title"
    echo "the text" > "$out/body.md"
    echo "summary" > "$out/summary"

    fake_gh "$dir"
    asked() {
        # asked HOW OPEN CLOSED: what gh was asked, in $dir/asked; what was said, in $dir/said.
        printf '%s' "$2" > "$dir/prs"
        printf '%s' "$3" > "$dir/closed"
        : > "$dir/asked"
        status=0
        PATH="$dir/bin:$PATH" GH_LOG="$dir/asked" GH_PRS="$dir/prs" GH_CLOSED="$dir/closed" CRT_WATCH_WAIT=0 HOME="$dir" \
            sh "$tree/scripts/watch-crt.sh" "$1" "$out" > "$dir/said" 2>&1 || status=$?
    }
    branch() { git -C "$dir/origin.git" rev-parse -q --verify "refs/heads/$BRANCH" 2> /dev/null || true; }

    asked --print '' ''
    check "what --print says" "$dir/said" "would run: git push" "would run: gh pr create --head $BRANCH --base main" 'would run: gh workflow run ci.yml' 'would run: gh workflow run website.yml'
    if [ -n "$(branch)" ] || [ -n "$(git -C "$tree" status --porcelain)" ]; then
        echo "self-test: --print pushed or wrote something" >&2
        failed=1
    fi

    asked --pr '' ''
    if [ "$status" -ne 0 ]; then
        echo "self-test: --pr failed for a first pull request" >&2
        sed 's/^/    /' "$dir/said" >&2
        failed=1
    fi
    one=$(branch)
    check "a first pull request" "$dir/asked" \
        "pr create --head $BRANCH --base main --title AWS Common Runtime: $first v98.0.1, $last v99.2 --body-file $out/body.md" \
        "workflow run ci.yml --ref $BRANCH" "workflow run website.yml --ref $BRANCH" "pr comment 7 --body CI was started on"
    if [ -z "$one" ]; then
        echo "self-test: --pr pushed no branch" >&2
        failed=1
    else
        git -C "$dir/origin.git" show "$one:scripts/build-crt.sh" > "$dir/build-crt.sh"
        git -C "$dir/origin.git" show "$one:baws/crt_pins.blood" > "$dir/crt_pins.blood"
        sh "$dir/build-crt.sh" --pins > "$dir/table.after"
        check "the table of the branch" "$dir/table.after" "$first|" "|v98.0.1|$c1" "|v99.2|$c2"
        if grep -q 'example.com' "$dir/table.after" || [ "$(wc -l < "$dir/table.after")" -ne "$(wc -l < "$dir/table")" ]; then
            echo "self-test: the table of the branch took a repository from the moves, or lost a line" >&2
            failed=1
        fi
        check "baws/crt_pins.blood of the branch" "$dir/crt_pins.blood" "(\"$first\", \"v98.0.1\", \"$c1\")," "(\"$last\", \"v99.2\", \"$c2\")," \
            "priv const CRT_BUILD_SCRIPT: str = \"$(sha256 "$dir/build-crt.sh")\""
        if [ "$(wc -l < "$dir/crt_pins.blood")" -ne "$(wc -l < "$root/baws/crt_pins.blood")" ]; then
            echo "self-test: baws/crt_pins.blood of the branch gained or lost a line" >&2
            failed=1
        fi
        if [ "$(git -C "$dir/origin.git" log -1 --format='%an <%ae>|%cn' "$one")" != "$BOT_NAME <$BOT_EMAIL>|$BOT_NAME" ] ||
            [ "$(git -C "$dir/origin.git" rev-parse "$one^")" != "$(git -C "$dir/origin.git" rev-parse main)" ] ||
            [ "$(git -C "$dir/origin.git" diff --name-only main "$one" | tr '\n' ' ')" != "baws/crt_pins.blood scripts/build-crt.sh " ]; then
            echo "self-test: the commit of the branch is not one commit of the bot on main, of the files of the move" >&2
            failed=1
        fi
    fi
    (cd "$tree" && quiet git checkout main && git status --porcelain > "$dir/status")
    [ ! -s "$dir/status" ] || { echo "self-test: --pr left changes in the checkout" >&2; failed=1; }

    # The day after: the same moves. Nothing is pushed, the text is rewritten, no CI.
    asked --pr '7
' ''
    check "a pull request that is open" "$dir/asked" "pr edit 7 --title"
    if [ "$(branch)" != "$one" ] || grep -q 'workflow run' "$dir/asked"; then
        echo "self-test: the same move was pushed, or CI started, a second time" >&2
        failed=1
    fi
    (cd "$tree" && quiet git checkout main)

    # The default branch went on: the branch is replaced by one commit on it, and CI started.
    (cd "$tree" && echo more > other && git add other && git -c user.name=somebody -c user.email=somebody@example.com commit -q -m more && quiet git push origin main)
    asked --pr '7
' ''
    two=$(branch)
    if [ "$two" = "$one" ] || [ "$(git -C "$dir/origin.git" rev-parse "$two^")" != "$(git -C "$dir/origin.git" rev-parse main)" ] ||
        ! grep -q 'workflow run ci.yml' "$dir/asked"; then
        echo "self-test: the branch did not follow the default branch" >&2
        sed 's/^/    /' "$dir/said" >&2
        failed=1
    fi
    (cd "$tree" && quiet git checkout main)

    # A pull request of that title that a person closed is not opened again.
    asked --pr '' "AWS Common Runtime: $first v98.0.1, $last v99.2
"
    check "a pull request a person closed" "$dir/said" 'is not opened again'
    if grep -q 'pr create' "$dir/asked"; then
        echo "self-test: a pull request a person closed was opened again" >&2
        failed=1
    fi

    # Moves that are not what the table has, or not versions, write nothing.
    cp "$out/moves" "$dir/moves.good"
    for bad in "$first|x|v0.0.1|v98.0.1|$c1" "$first|x|$(sed -n 1p "$dir/table" | cut -d '|' -f 3)|v98.0.1;id|$c1" "nothing|x|v1.0.0|v2.2.0|$c1"; do
        echo "$bad" > "$out/moves"
        asked --pr '7
' ''
        if [ "$status" -eq 0 ] || [ "$(branch)" != "$two" ] || grep -q 'pr edit' "$dir/asked"; then
            echo "self-test: these moves were taken: $bad" >&2
            failed=1
        fi
    done
    cp "$dir/moves.good" "$out/moves"

    # Somebody commits to the branch: it is left, whatever the state.
    (cd "$tree" && quiet git fetch origin "$BRANCH" && quiet git checkout -q FETCH_HEAD && echo fix > fix && git add fix &&
        git -c user.name=somebody -c user.email=somebody@example.com commit -q -m fix && quiet git push origin "HEAD:refs/heads/$BRANCH" && quiet git checkout main)
    three=$(branch)
    asked --pr '7
' ''
    check "a branch somebody committed to" "$dir/said" 'it holds a commit that is not this job'
    echo current > "$out/state"
    asked --pr '7
' ''
    check "pins that caught up" "$dir/asked" 'pr close 7'
    if [ "$(branch)" != "$three" ]; then
        echo "self-test: a branch somebody committed to was pushed to or deleted" >&2
        failed=1
    fi
    # The job's own branch goes when the pins are current.
    (cd "$tree" && quiet git push --force origin "$two:refs/heads/$BRANCH")
    asked --pr '' ''
    if [ -n "$(branch)" ]; then
        echo "self-test: the branch was not deleted when the pins were current" >&2
        sed 's/^/    /' "$dir/said" >&2
        failed=1
    fi

    [ "$failed" -eq 0 ] || exit 1
    echo "ok: watch-crt.sh moves the pins, and keeps one branch and one pull request"
}

mode=look
out=''
dir=''
while [ "$#" -gt 0 ]; do
    case $1 in
        --out)
            [ "$#" -ge 2 ] || usage
            out=$2
            shift 2
            ;;
        --apply)
            if [ "$#" -gt 2 ] || [ -n "$out" ]; then usage; fi
            mode=apply
            dir=${2:-}
            break
            ;;
        --pr | --print)
            if [ "$#" -ne 2 ] || [ -n "$out" ]; then usage; fi
            mode=$1
            dir=$2
            break
            ;;
        --self-test)
            if [ "$#" -ne 1 ] || [ -n "$out" ]; then usage; fi
            self_test
            exit 0
            ;;
        *) usage ;;
    esac
done

GIT_TERMINAL_PROMPT=0
export GIT_TERMINAL_PROMPT
work=$(mktemp -d "${TMPDIR:-/tmp}/watch-crt.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM

case $mode in
    --pr) pr "$dir" run ;;
    --print) pr "$dir" print ;;
    apply)
        if [ -z "$dir" ]; then
            out=$work/out
            mkdir "$out"
            look
            cat "$out/summary"
            [ "$(cat "$out/state")" = moved ] || exit 0
            dir=$out
        fi
        if [ ! -f "$dir/state" ] || [ "$(cat "$dir/state")" != moved ]; then cannot "$dir says of no library that it moved"; fi
        moves_of "$dir" > "$work/checked"
        apply "$work/checked"
        ;;
    look)
        if [ -z "$out" ]; then
            out=$work/out
            mkdir "$out"
        else
            mkdir -p "$out"
            out=$(CDPATH='' cd -- "$out" && pwd -P)
            rm -f "$out/state" "$out/moves" "$out/patches" "$out/title" "$out/body.md" "$out/summary"
        fi
        look
        if [ "$(cat "$out/state")" = moved ]; then
            echo "title: $(cat "$out/title")"
            echo
            cat "$out/body.md"
        else
            cat "$out/summary"
        fi
        ;;
esac
