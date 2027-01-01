#!/bin/sh
# Says whether a tool that the checks of this repository fetch at a pinned version has a
# release newer than its pin, moves the pins to the newest releases, and keeps one pull
# request that does so. Dependabot keeps the actions of the workflows and the packages of
# the website current, and cannot see these: a version and a SHA-256 written in a script.
# .github/workflows/tools.yml runs it once a day.
#
#   scripts/watch-tools.sh [--out DIR]
#       Asks GitHub for the tags of each tool's repository. A release is a tag `v1.2.3`; any
#       other tag is not looked at (scripts/watch-lib.sh). When no tool has a release newer
#       than its pin, says so and ends. Otherwise fetches what the newer release is pinned
#       by, computes its sums (see "The sums"), and prints the title and the text of the
#       pull request. It runs nothing of what it fetched, and changes nothing in the
#       checkout.
#   scripts/watch-tools.sh --apply [DIR]
#       Moves the pins in this checkout: to what DIR says (the --out of a run above), or,
#       without DIR, to what it finds now. It commits nothing.
#   scripts/watch-tools.sh --pr DIR
#       Makes the pull requests of the repository say what DIR says: see "The pull request"
#       in scripts/watch-pr-lib.sh. Needs `gh`, GH_TOKEN, GH_REPO, and a checkout that may
#       push. Run with --print in place of --pr, it prints what it would push and the `gh`
#       commands that write, runs only those that read, and leaves the checkout as it is.
#   scripts/watch-tools.sh --self-test
#       Runs the move and the pull request on a repository and a `gh` it writes itself: no
#       network.
#
# The tools, and where each is pinned:
#
#   otelcol              VERSION and SHA256_LINUX_X86_64 of scripts/fetch-otelcol.sh: the
#                        OpenTelemetry Collector of scripts/check-telemetry.sh
#   aws-lambda-rie       RIE_TAG, RIE_SHA256_x86_64 and RIE_SHA256_arm64 of
#                        scripts/check-lambda.sh: AWS's emulator of the Lambda runtime interface
#   aws-otel-collector   the tag in COLLECTOR_IMAGE and COLLECTOR_DIGEST of
#                        aws-proof/parts/telemetry.sh: the AWS Distro for OpenTelemetry
#                        Collector of the proof on AWS
#
# AWS Emulator is not here: scripts/install-aws-emulator.sh installs the latest package of
# AWS's LTS channel, which is no pin.
#
# The sums. Each is computed here, over the bytes that were fetched: the archive of otelcol
# for Linux on x86-64 and the two programs of aws-lambda-rie, from the assets of the release
# on github.com; for aws-otel-collector the image index that public.ecr.aws answers for the
# tag, whose SHA-256 is the digest Docker pulls by. No release of the three carries a file
# of sums that could be held against them (the Collector's is looked for, and compared when
# it is there), so a sum says that the file is the one fetched that day, and not who built
# it: trust on first use, which the text of the pull request says. A release whose files
# are not there yet is left for the next run, and said.
#
# TOOLS_WATCH_PINS names a file that stands for the three pins, NAME|REPOSITORY|TAG|WHERE on
# a line, to see what the script says of others. TOOLS_WATCH_RUN_URL is linked in the text.
#
# DIR (--out) holds:
#
#   state      `current`, `moved`, or `waiting` (something is newer, and none of it could
#              be fetched yet)
#   moves      for `moved`: NAME|PINNED TAG|LATEST TAG|SUM|SECOND SUM, one line a tool. The
#              second sum is that of aws-lambda-rie for arm64, and empty for the others.
#   date       for `moved`: the day the sums were taken, which the scripts say beside them
#   title      for `moved`: Pinned tools: <tool> <version>, ...
#   body.md    for `moved`: the text of the pull request
#   summary    one line, for a log
#
# --apply and --pr take from DIR the lines of `moves` and the date, and hold each first: a
# tool is one of the three, at the tag the checkout pins; a tag is digits and dots after a
# `v`, and newer; a sum is sixty-four hexadecimal digits. Where a pin is written is said by
# this script, never by DIR.
#
# Status: 0 it could say what it found; 1 the self-test failed; 2 usage, or it could not
# look or could not write: GitHub did not answer, a script no longer has the pin where this
# reads it, DIR is not what a run wrote for this checkout, `git` or `gh` refused.
set -eu

me=watch-tools.sh
PREFIX='Pinned tools:'
BRANCH=deps/tools
PR_STARTS='ci.yml website.yml'
PR_CURRENT='No pinned tool has a release newer than its pin any more'
OTELCOL=scripts/fetch-otelcol.sh
RIE=scripts/check-lambda.sh
ADOT=aws-proof/parts/telemetry.sh

root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
# shellcheck source=scripts/watch-lib.sh
. "$root/scripts/watch-lib.sh"
# shellcheck source=scripts/watch-pr-lib.sh
. "$root/scripts/watch-pr-lib.sh"

usage() {
    {
        echo "usage: scripts/watch-tools.sh [--out DIR]"
        echo "       scripts/watch-tools.sh --apply [DIR]"
        echo "       scripts/watch-tools.sh --pr DIR | --print DIR"
        echo "       scripts/watch-tools.sh --self-test"
    } >&2
    exit 2
}

sha256() {
    if command -v sha256sum > /dev/null 2>&1; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d ' ' -f 1
}

is_sum() {
    printf '%s\n' "$1" | grep -Eq '^[0-9a-f]{64}$'
}

dots() {
    printf '%s' "$1" | sed 's/\./\\./g'
}

# newer OLD NEW: status 0 when the tag NEW is a later release than OLD.
newer() {
    printf '0000000000000000000000000000000000000000\trefs/tags/%s\n' "$2" | release_tags | after "$1" | grep -q .
}

# ---- repository_of NAME, pin_of NAME: where a tool is released, and the tag the checkout pins.
repository_of() {
    case $1 in
        otelcol) echo https://github.com/open-telemetry/opentelemetry-collector-releases ;;
        aws-lambda-rie) echo https://github.com/aws/aws-lambda-runtime-interface-emulator ;;
        aws-otel-collector) echo https://github.com/aws-observability/aws-otel-collector ;;
        *) return 1 ;;
    esac
}

where_of() {
    case $1 in
        otelcol) echo "$OTELCOL" ;;
        aws-lambda-rie) echo "$RIE" ;;
        aws-otel-collector) echo "$ADOT" ;;
        *) return 1 ;;
    esac
}

pin_of() {
    case $1 in
        otelcol) sed -n 's/^VERSION=\([0-9][0-9.]*\)$/v\1/p' "$root/$OTELCOL" ;;
        aws-lambda-rie) sed -n 's/^RIE_TAG=\(v[0-9][0-9.]*\)$/\1/p' "$root/$RIE" ;;
        aws-otel-collector) sed -n 's/^COLLECTOR_IMAGE=.*aws-otel-collector:\(v[0-9][0-9.]*\)@.*/\1/p' "$root/$ADOT" ;;
    esac
}

# ---- pins > NAME|REPOSITORY|TAG|WHERE, read from the three scripts.
pins() {
    if [ -n "${TOOLS_WATCH_PINS:-}" ]; then
        cat "$TOOLS_WATCH_PINS" || cannot "cannot read $TOOLS_WATCH_PINS"
        return 0
    fi
    for name in otelcol aws-lambda-rie aws-otel-collector; do
        tag=$(pin_of "$name")
        [ -n "$tag" ] || cannot "$(where_of "$name") no longer has the pin of $name where this script reads it"
        echo "$name|$(repository_of "$name")|$tag|$(where_of "$name")"
    done
}

get() {
    # get FILE URL: over HTTPS only, and a failure is a status, not a page of HTML.
    curl --proto '=https' --tlsv1.2 -fsSL --retry 3 --retry-all-errors --connect-timeout 30 --max-time 600 -o "$1" "$2" 2> "$work/get.log"
}

# ---- sums_of NAME TAG: prints SUM|SECOND SUM for the release TAG of the tool. Status 1,
# with the reason in the file $work/why, when its files are not there. The file
# $work/upstream gets what the release's own file of sums said, for the text.
sums_of() {
    mkdir -p "$work/fetched/$1"
    case $1 in
        otelcol)
            asset=otelcol_${2#v}_linux_amd64.tar.gz
            site=$(repository_of otelcol)/releases/download/$2
            if ! get "$work/fetched/$1/$asset" "$site/$asset"; then
                echo "the release $2 has no $asset to fetch yet, or GitHub did not answer" > "$work/why"
                return 1
            fi
            sum=$(sha256 "$work/fetched/$1/$asset")
            # The release's own sums, where it has them: the name GoReleaser gives the file.
            # 404 says that it has none; any other answer but the file is no answer.
            code=$(curl --proto '=https' --tlsv1.2 -sSL --retry 3 --connect-timeout 30 --max-time 120 -o "$work/fetched/$1/sums" -w '%{http_code}' \
                "$site/opentelemetry-collector-releases_otelcol_checksums.txt" 2> "$work/get.log") || code=000
            case $code in
                200)
                    theirs=$(awk -v name="$asset" '$2 == name { print $1 }' "$work/fetched/$1/sums")
                    if [ "$theirs" != "$sum" ]; then
                        echo "$asset has the SHA-256 $sum, and the file of sums of its release says '$(printf '%s' "$theirs" | tr -cd '0-9a-f' | cut -c1-64)'" > "$work/why"
                        return 1
                    fi
                    echo "the release's own \`opentelemetry-collector-releases_otelcol_checksums.txt\` names the same sum" > "$work/upstream"
                    ;;
                404) echo "the release carries no file of sums to hold it against" > "$work/upstream" ;;
                *)
                    echo "GitHub did not say whether the release $2 has a file of sums (HTTP $code)" > "$work/why"
                    return 1
                    ;;
            esac
            echo "$sum|"
            ;;
        aws-lambda-rie)
            site=$(repository_of aws-lambda-rie)/releases/download/$2
            for host in x86_64 arm64; do
                if ! get "$work/fetched/$1/$host" "$site/aws-lambda-rie-$host"; then
                    echo "the release $2 has no aws-lambda-rie-$host to fetch yet, or GitHub did not answer" > "$work/why"
                    return 1
                fi
            done
            echo "the release carries no file of sums to hold them against" > "$work/upstream"
            echo "$(sha256 "$work/fetched/$1/x86_64")|$(sha256 "$work/fetched/$1/arm64")"
            ;;
        aws-otel-collector)
            # The image index of the tag, as the registry of AWS answers it without an
            # account. It answers 429 at times: again, with a token of its own each time.
            image=aws-observability/aws-otel-collector
            tries=0
            while :; do
                tries=$((tries + 1))
                if get "$work/fetched/$1/token" "https://public.ecr.aws/token/?service=public.ecr.aws&scope=repository:$image:pull" &&
                    token=$(sed -n 's/.*"token" *: *"\([A-Za-z0-9+/=._-]*\)".*/\1/p' "$work/fetched/$1/token") && [ -n "$token" ] &&
                    curl --proto '=https' --tlsv1.2 -fsS --connect-timeout 30 --max-time 120 -o "$work/fetched/$1/index" \
                        -H "Authorization: Bearer $token" \
                        -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json' \
                        "https://public.ecr.aws/v2/$image/manifests/$2" 2> "$work/get.log"; then
                    break
                fi
                if [ "$tries" -ge 5 ]; then
                    echo "public.ecr.aws has no image index for the tag $2 yet, or did not answer in $tries tries" > "$work/why"
                    return 1
                fi
                sleep "${TOOLS_WATCH_WAIT:-20}"
            done
            # An index lists images for more than one processor; anything else is not what
            # the pin is the digest of.
            if ! grep -q '"manifests"' "$work/fetched/$1/index" ||
                ! grep -Eq '"mediaType" *: *"application/vnd\.(oci\.image\.index\.v1|docker\.distribution\.manifest\.list\.v2)\+json"' "$work/fetched/$1/index"; then
                echo "what public.ecr.aws answered for the tag $2 is no image index" > "$work/why"
                return 1
            fi
            echo "a registry serves an image by its digest, so Docker itself holds what it pulls against it" > "$work/upstream"
            echo "$(sha256 "$work/fetched/$1/index")|"
            ;;
        *)
            echo "there is no rule for the sums of $1" > "$work/why"
            return 1
            ;;
    esac
}

# ---- look: fills $out.
look() {
    pins > "$work/table"
    : > "$out/moves"
    : > "$work/rows"
    : > "$work/waiting"
    while IFS='|' read -r name repo tag where; do
        printf '%s\n' "$name" | grep -Eq '^[a-z0-9][a-z0-9-]{0,40}$' || cannot "'$name' is no name of a tool"
        is_tag "$tag" || cannot "the pin of $name, '$tag', is no version"
        remote_tags "$repo" > "$work/tags"
        after "$tag" < "$work/tags" > "$work/newer"
        [ -s "$work/newer" ] || continue
        new=$(tail -n 1 "$work/newer" | cut -d ' ' -f 2)
        is_tag "$new" || cannot "$repo gave '$new' for its newest release"
        # sums_of runs in a subshell: what it has to say besides the sums is in two files.
        : > "$work/why"
        : > "$work/upstream"
        if sums=$(sums_of "$name" "$new"); then
            echo "$name|$tag|$new|$sums" >> "$out/moves"
            echo "$name|$repo|$tag|$new|$where|$(cat "$work/upstream")" >> "$work/rows"
        else
            echo "$name|$repo|$tag|$new|$(cat "$work/why")" >> "$work/waiting"
            echo "$me: $name $new is not moved to: $(cat "$work/why")" >&2
        fi
    done < "$work/table" || exit 2
    tools=$(wc -l < "$work/table" | tr -d ' ')
    if [ ! -s "$out/moves" ] && [ ! -s "$work/waiting" ]; then
        rm -f "$out/moves"
        echo current > "$out/state"
        echo "no change: each of the $tools pinned tools is at its newest release" > "$out/summary"
        return 0
    fi
    if [ ! -s "$out/moves" ]; then
        rm -f "$out/moves"
        echo waiting > "$out/state"
        echo "a pinned tool has a newer release, and nothing of it could be fetched yet: $(awk -F '|' '{ printf "%s%s %s (%s)", (NR > 1 ? "; " : ""), $1, $4, $5 }' "$work/waiting")" > "$out/summary"
        if [ -n "${GITHUB_ACTIONS:-}" ]; then echo "::warning::$(cat "$out/summary")"; fi
        return 0
    fi
    echo moved > "$out/state"
    today > "$out/date"
    echo "$PREFIX $(awk -F '|' '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $1, substr($3, 2) }' "$out/moves")" > "$out/title"
    text > "$out/body.md"
    cat "$out/title" > "$out/summary"
}

# ---- text > the text of the pull request, from $work/rows, $work/waiting and $out/moves.
text() {
    echo "A tool that the checks of this repository fetch at a pinned version has a newer release. Dependabot does not see these pins: each is a version and a SHA-256 in a script. This moves each pin to the newest release."
    echo
    echo '| Tool | Pinned | Latest | What changed | Pinned in |'
    echo '|---|---|---|---|---|'
    while IFS='|' read -r name repo old new where _; do
        echo "| $name | [$old]($repo/releases/tag/$old) | [$new]($repo/releases/tag/$new) | [$old...$new]($repo/compare/$old...$new) | \`$where\` |"
    done < "$work/rows"
    echo
    echo '### What this pull request changes'
    echo
    echo "The version and the sums beside it, in the script that holds them, and the day the sums were taken where the script says it. \`scripts/watch-tools.sh --apply\` wrote them, and writes the same on a clone."
    echo
    while IFS='|' read -r name _ _ new where theirs; do
        sums=$(awk -F '|' -v name="$name" '$1 == name { print $4 "|" $5 }' "$out/moves")
        case $name in
            otelcol) echo "- **otelcol**, \`$where\`: \`VERSION\`, and \`SHA256_LINUX_X86_64\`, the SHA-256 of \`otelcol_${new#v}_linux_amd64.tar.gz\`: \`${sums%%|*}\`. Of the sum: $theirs." ;;
            aws-lambda-rie) echo "- **aws-lambda-rie**, \`$where\`: \`RIE_TAG\`, and the SHA-256 of the two programs of the release, \`RIE_SHA256_x86_64\` \`${sums%%|*}\` and \`RIE_SHA256_arm64\` \`${sums##*|}\`. Of the sums: $theirs." ;;
            aws-otel-collector) echo "- **aws-otel-collector**, \`$where\`: the tag in \`COLLECTOR_IMAGE\`, and \`COLLECTOR_DIGEST\`, the SHA-256 of the image index that \`public.ecr.aws\` answered for the tag $new: \`sha256:${sums%%|*}\`. Of the digest: $theirs." ;;
        esac
    done < "$work/rows"
    echo
    echo "**Each sum was computed by the job, over what it fetched on $(cat "$out/date").** That is trust on first use: a sum says that what the checks run from now on is the file that was fetched that day, and not who built it. The job ran none of what it fetched."
    if [ -s "$work/waiting" ]; then
        echo
        echo "Not moved in this pull request, and looked at again by the next run:"
        echo
        while IFS='|' read -r name repo old new why; do
            echo "- **$name** stays at $old: [$new]($repo/releases/tag/$new) is released, and $why."
        done < "$work/waiting"
    fi
    echo
    echo '### Before this is merged'
    echo
    echo "Nothing here is urgent by itself: these tools are what the library is checked against, and no program that uses the library runs them."
    echo
    echo "- [ ] **CI is green on this branch.** A comment below links the run. The job \"Telemetry workspace\" fetches otelcol and holds it against the new sum, and the jobs \"A function under AWS's Lambda emulator\" do the same for aws-lambda-rie: a sum that is not that of the release's file fails there."
    if grep -q '^aws-otel-collector|' "$out/moves"; then
        echo "- [ ] **The proof on AWS is run with the new aws-otel-collector**, since CI does not run it: \`gh workflow run aws-proof.yml -f parts=telemetry\` on this branch's commit once it is on \`main\`, or the weekly run that follows the merge."
    fi
    echo "- [ ] **The release notes above are read**, for an option the checks pass that changed its meaning."
    echo "- [ ] **The pages that name the old version** say what was tried with it, and are left or brought up to date: \`git grep\` finds them."
    echo
    bot_pr_note
    echo
    echo '---'
    echo
    if [ -n "${TOOLS_WATCH_RUN_URL:-}" ]; then where=" in [this run]($TOOLS_WATCH_RUN_URL)"; else where=''; fi
    echo "Written by \`scripts/watch-tools.sh\`$where on $(today). It looks once a day, rewrites this text while a pin is behind, and closes the pull request when none is. To see the same on a clone: \`scripts/watch-tools.sh\`, and \`scripts/watch-tools.sh --apply\` for the move."
}

# ---- moves_of DIR > the lines of DIR/moves, each held against the checkout. Sets $day.
moves_of() {
    held_file "$1/moves" 2000 "$1/moves"
    [ -s "$1/moves" ] || cannot "$1 has no moves"
    held_file "$1/date" 11 "$1/date"
    day=$(cat "$1/date")
    printf '%s\n' "$day" | grep -Eq '^20[0-9]{2}-[01][0-9]-[0-3][0-9]$' || cannot "$1/date is no date"
    : > "$work/moves"
    while IFS='|' read -r name old new sum second rest; do
        repository_of "$name" > /dev/null || cannot "$1/moves names '$(printf '%s' "$name" | tr -cd 'a-z0-9-' | cut -c1-40)', which is no pinned tool"
        if ! is_tag "$old" || ! is_tag "$new" || ! is_sum "$sum" || [ -n "$rest" ]; then cannot "a line of $1/moves is not NAME|TAG|TAG|SUM|SUM"; fi
        [ "$(pin_of "$name")" = "$old" ] || cannot "$1/moves moves $name from $old, and $(where_of "$name") pins $(pin_of "$name")"
        newer "$old" "$new" || cannot "$1/moves moves $name to $new, which is not newer than $old"
        case $name in
            aws-lambda-rie) is_sum "$second" || cannot "the line of $name in $1/moves has no second sum" ;;
            *) [ -z "$second" ] || cannot "the line of $name in $1/moves has a sum too many" ;;
        esac
        echo "$name|$old|$new|$sum|$second" >> "$work/moves"
    done < "$1/moves"
    [ "$(cut -d '|' -f 1 "$work/moves" | sort | uniq -d | wc -l)" -eq 0 ] || cannot "$1/moves names a tool twice"
}

# ---- apply MOVES DAY: writes the pins of the checkout. Says what it wrote.
apply() {
    while IFS='|' read -r name old new sum second; do
        file=$root/$(where_of "$name")
        case $name in
            otelcol)
                sed -e "s/^VERSION=$(dots "${old#v}")\$/VERSION=${new#v}/" \
                    -e "s/^SHA256_LINUX_X86_64=[0-9a-f]*\$/SHA256_LINUX_X86_64=$sum/" \
                    -e "s/\(sum was taken: on \)20[0-9-]*/\1$2/" "$file" > "$work/edited"
                if ! grep -qxF "VERSION=${new#v}" "$work/edited" || ! grep -qxF "SHA256_LINUX_X86_64=$sum" "$work/edited"; then
                    cannot "could not write the pin of $name into $(where_of "$name")"
                fi
                ;;
            aws-lambda-rie)
                sed -e "s/^RIE_TAG=$(dots "$old")\$/RIE_TAG=$new/" \
                    -e "s/^RIE_SHA256_x86_64=[0-9a-f]*\$/RIE_SHA256_x86_64=$sum/" \
                    -e "s/^RIE_SHA256_arm64=[0-9a-f]*\$/RIE_SHA256_arm64=$second/" "$file" > "$work/edited"
                if ! grep -qxF "RIE_TAG=$new" "$work/edited" || ! grep -qxF "RIE_SHA256_x86_64=$sum" "$work/edited" ||
                    ! grep -qxF "RIE_SHA256_arm64=$second" "$work/edited"; then
                    cannot "could not write the pin of $name into $(where_of "$name")"
                fi
                ;;
            aws-otel-collector)
                # The tag is in the line of the image and in the comment above it, which
                # also says the day the registry was asked.
                sed -e "s/\(aws-otel-collector:\)$(dots "$old")@/\1$new@/" \
                    -e "s/^\(# .*Collector \)$(dots "$old"),/\1$new,/" \
                    -e "s|^\(# .*aws-otel-collector/manifests/\)$(dots "$old")\$|\1$new|" \
                    -e "s/^COLLECTOR_DIGEST=sha256:[0-9a-f]*\$/COLLECTOR_DIGEST=sha256:$sum/" \
                    -e "s/^\(# answered on \)20[0-9-]*/\1$2/" "$file" > "$work/edited"
                if ! grep -qxF "COLLECTOR_DIGEST=sha256:$sum" "$work/edited" ||
                    ! grep -q "^COLLECTOR_IMAGE=.*aws-otel-collector:$(dots "$new")@" "$work/edited"; then
                    cannot "could not write the pin of $name into $(where_of "$name")"
                fi
                ;;
        esac
        # cat, and not mv: the file keeps its mode.
        cat "$work/edited" > "$file"
        echo "wrote $(where_of "$name"): $name $old -> $new"
    done < "$1"
}

# ---- What scripts/watch-pr-lib.sh asks for.
pr_allowed() {
    case $1 in
        "$OTELCOL" | "$RIE" | "$ADOT") return 0 ;;
        *) return 1 ;;
    esac
}

pr_check() {
    moves_of "$1"
    title="$PREFIX $(awk -F '|' '{ printf "%s%s %s", (NR > 1 ? ", " : ""), $1, substr($3, 2) }' "$work/moves")"
}

pr_move() {
    apply "$work/moves" "$day"
}

pr_message() {
    awk -F '|' '{ print $1 ": " $2 " -> " $3 }' "$work/moves"
    echo
    echo "Written by scripts/watch-tools.sh --apply, with the sums it computed over what it fetched on $day."
}

self_test() {
    dir=$(mktemp -d "${TMPDIR:-/tmp}/watch-tools.XXXXXX")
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
    # A repository with the three scripts as they are, and where the move is pushed from.
    tree=$dir/tree
    quiet git init --bare -b main "$dir/origin.git"
    quiet git init -b main "$tree"
    mkdir -p "$tree/scripts" "$tree/aws-proof/parts"
    cp "$root/scripts/watch-tools.sh" "$root/scripts/watch-lib.sh" "$root/scripts/watch-pr-lib.sh" "$root/$OTELCOL" "$root/$RIE" "$tree/scripts/"
    cp "$root/$ADOT" "$tree/aws-proof/parts/"
    (cd "$tree" && git add . && git -c user.name=somebody -c user.email=somebody@example.com commit -q -m first &&
        git remote add origin "$dir/origin.git" && quiet git push origin main)
    otelcol=$(pin_of otelcol)
    rie=$(pin_of aws-lambda-rie)
    adot=$(pin_of aws-otel-collector)
    a=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
    b=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
    c=cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
    d=dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd
    out=$dir/out
    mkdir "$out"
    {
        echo "otelcol|$otelcol|v98.0.1|$a|"
        echo "aws-lambda-rie|$rie|v99.2|$b|$c"
        echo "aws-otel-collector|$adot|v97.3.0|$d|"
    } > "$out/moves"
    echo moved > "$out/state"
    echo 2031-02-03 > "$out/date"
    echo "the text" > "$out/body.md"
    echo "summary" > "$out/summary"
    the_title="Pinned tools: otelcol 98.0.1, aws-lambda-rie 99.2, aws-otel-collector 97.3.0"

    fake_gh "$dir"
    asked() {
        # asked HOW OPEN CLOSED: what gh was asked, in $dir/asked; what was said, in $dir/said.
        printf '%s' "$2" > "$dir/prs"
        printf '%s' "$3" > "$dir/closed"
        : > "$dir/asked"
        status=0
        PATH="$dir/bin:$PATH" GH_LOG="$dir/asked" GH_PRS="$dir/prs" GH_CLOSED="$dir/closed" WATCH_WAIT=0 HOME="$dir" \
            sh "$tree/scripts/watch-tools.sh" "$1" "$out" > "$dir/said" 2>&1 || status=$?
    }
    branch() { git -C "$dir/origin.git" rev-parse -q --verify "refs/heads/$BRANCH" 2> /dev/null || true; }

    asked --print '' ''
    check "what --print says" "$dir/said" "would run: git push" "would run: gh pr create --head $BRANCH --base main" 'would run: gh workflow run ci.yml'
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
    check "a first pull request" "$dir/asked" "pr create --head $BRANCH --base main --title $the_title --body-file $out/body.md" \
        "workflow run ci.yml --ref $BRANCH" "workflow run website.yml --ref $BRANCH" "pr comment 7 --body Started on"
    if [ -z "$one" ]; then
        echo "self-test: --pr pushed no branch" >&2
        failed=1
    else
        git -C "$dir/origin.git" show "$one:$OTELCOL" > "$dir/otelcol"
        git -C "$dir/origin.git" show "$one:$RIE" > "$dir/rie"
        git -C "$dir/origin.git" show "$one:$ADOT" > "$dir/adot"
        check "scripts/fetch-otelcol.sh of the branch" "$dir/otelcol" "VERSION=98.0.1" "SHA256_LINUX_X86_64=$a" "sum was taken: on 2031-02-03,"
        check "scripts/check-lambda.sh of the branch" "$dir/rie" "RIE_TAG=v99.2" "RIE_SHA256_x86_64=$b" "RIE_SHA256_arm64=$c"
        # The dollar is text here: the line of the script names its own variable.
        # shellcheck disable=SC2016
        check "aws-proof/parts/telemetry.sh of the branch" "$dir/adot" "COLLECTOR_DIGEST=sha256:$d" \
            'aws-otel-collector:v97.3.0@$COLLECTOR_DIGEST' "Collector v97.3.0, by the digest" "aws-otel-collector/manifests/v97.3.0" "# answered on 2031-02-03"
        # Each file differs from the one of the checkout in the lines of its pin, and in no other.
        for pair in "otelcol:$OTELCOL:3" "rie:$RIE:3" "adot:$ADOT:5"; do
            name=${pair%%:*}
            rest=${pair#*:}
            if [ "$(diff "$root/${rest%%:*}" "$dir/$name" | grep -c '^>')" -ne "${rest##*:}" ] ||
                [ "$(wc -l < "$dir/$name")" -ne "$(wc -l < "$root/${rest%%:*}")" ]; then
                echo "self-test: ${rest%%:*} of the branch does not differ in ${rest##*:} lines from the checkout's" >&2
                diff "$root/${rest%%:*}" "$dir/$name" >&2 || true
                failed=1
            fi
        done
        if [ "$(git -C "$dir/origin.git" log -1 --format='%an <%ae>|%cn' "$one")" != "$BOT_NAME <$BOT_EMAIL>|$BOT_NAME" ] ||
            [ "$(git -C "$dir/origin.git" rev-parse "$one^")" != "$(git -C "$dir/origin.git" rev-parse main)" ] ||
            [ "$(git -C "$dir/origin.git" diff --name-only main "$one" | tr '\n' ' ')" != "$ADOT $RIE $OTELCOL " ]; then
            echo "self-test: the commit of the branch is not one commit of the bot on main, of the files of the move" >&2
            failed=1
        fi
        if [ "$(git -C "$dir/origin.git" ls-tree "$one" "$RIE" | cut -d ' ' -f 1)" != "$(git -C "$dir/origin.git" ls-tree main "$RIE" | cut -d ' ' -f 1)" ]; then
            echo "self-test: a script of the branch lost its mode" >&2
            failed=1
        fi
    fi
    (cd "$tree" && quiet git checkout main && git status --porcelain > "$dir/status")
    [ ! -s "$dir/status" ] || { echo "self-test: --pr left changes in the checkout" >&2; failed=1; }

    # The day after: the same moves. Nothing is pushed, the text is rewritten, nothing started.
    asked --pr '7
' ''
    check "a pull request that is open" "$dir/asked" "pr edit 7 --title"
    if [ "$(branch)" != "$one" ] || grep -q 'workflow run' "$dir/asked"; then
        echo "self-test: the same move was pushed, or CI started, a second time" >&2
        failed=1
    fi
    (cd "$tree" && quiet git checkout main)

    # One tool only: the other two files are as they were.
    cp "$out/moves" "$dir/moves.good"
    echo "aws-lambda-rie|$rie|v99.2|$b|$c" > "$out/moves"
    asked --pr '7
' ''
    two=$(branch)
    if [ "$two" = "$one" ] || [ "$(git -C "$dir/origin.git" diff --name-only main "$two" | tr '\n' ' ')" != "$RIE " ]; then
        echo "self-test: a move of one tool is not a commit of its one file" >&2
        sed 's/^/    /' "$dir/said" >&2
        failed=1
    fi
    check "the title of one tool" "$dir/asked" "pr edit 7 --title Pinned tools: aws-lambda-rie 99.2"
    (cd "$tree" && quiet git checkout main)

    # Moves that are not what the checkout pins, or not versions and sums, write nothing.
    for bad in "otelcol|v0.0.1|v98.0.1|$a|" "otelcol|$otelcol|v98.0.1;id|$a|" "otelcol|$otelcol|v0.0.1|$a|" "otelcol|$otelcol|v98.0.1|$a|$b" \
        "aws-lambda-rie|$rie|v99.2|$b|" "aws-lambda-rie|$rie|v99.2|$b|x" "nothing|v1.0.0|v2.2.0|$a|" "otelcol|$otelcol|v98.0.1|\$(id)|" \
        "otelcol|$otelcol|v98.0.1|$a||scripts/watch-tools.sh"; do
        echo "$bad" > "$out/moves"
        asked --pr '7
' ''
        if [ "$status" -eq 0 ] || [ "$(branch)" != "$two" ] || grep -q 'pr edit' "$dir/asked"; then
            echo "self-test: these moves were taken: $bad" >&2
            failed=1
        fi
        (cd "$tree" && quiet git checkout -f main)
    done
    cp "$dir/moves.good" "$out/moves"
    echo '2031-02-03; id' > "$out/date"
    asked --pr '7
' ''
    if [ "$status" -eq 0 ] || [ "$(branch)" != "$two" ]; then
        echo "self-test: a date that is more than a date was taken" >&2
        failed=1
    fi
    echo 2031-02-03 > "$out/date"
    (cd "$tree" && quiet git checkout -f main)

    # Releases that could not be fetched yet: nothing is touched.
    echo waiting > "$out/state"
    asked --pr '7
' ''
    check "a release whose files are not there yet" "$dir/said" 'nothing to do yet'
    if [ -s "$dir/asked" ] || [ "$(branch)" != "$two" ]; then
        echo "self-test: something was asked of gh or pushed while waiting" >&2
        failed=1
    fi

    # The pins caught up: the pull request is closed, and the job's own branch deleted.
    echo current > "$out/state"
    asked --pr '7
' ''
    check "pins that caught up" "$dir/asked" 'pr close 7'
    if [ -n "$(branch)" ]; then
        echo "self-test: the branch was not deleted when the pins were current" >&2
        sed 's/^/    /' "$dir/said" >&2
        failed=1
    fi

    [ "$failed" -eq 0 ] || exit 1
    echo "ok: watch-tools.sh moves the pins of the three tools, and keeps one branch and one pull request"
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
work=$(mktemp -d "${TMPDIR:-/tmp}/watch-tools.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM

case $mode in
    --pr) bot_pr "$dir" run ;;
    --print) bot_pr "$dir" print ;;
    apply)
        if [ -z "$dir" ]; then
            out=$work/out
            mkdir "$out"
            look
            cat "$out/summary"
            [ "$(cat "$out/state")" = moved ] || exit 0
            dir=$out
        fi
        if [ ! -f "$dir/state" ] || [ "$(cat "$dir/state")" != moved ]; then cannot "$dir says of no tool that it moved"; fi
        moves_of "$dir"
        apply "$work/moves" "$day"
        ;;
    look)
        if [ -z "$out" ]; then
            out=$work/out
            mkdir "$out"
        else
            mkdir -p "$out"
            out=$(CDPATH='' cd -- "$out" && pwd -P)
            rm -f "$out/state" "$out/moves" "$out/date" "$out/title" "$out/body.md" "$out/summary"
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
