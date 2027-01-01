#!/bin/sh
# Checks scripts/install-baws.sh, the bootstrap that installs `baws` from a release.
#
#   scripts/check-install-baws.sh                  # the script, against releases made up here
#   scripts/check-install-baws.sh --baws PROGRAM   # and the line `PROGRAM version` prints
#
# Nothing outside a temporary directory is touched, and nothing is fetched: the releases are
# directories this check makes, which the script reads through BAWS_RELEASE_BASE, the
# variable it has for this check and for nothing else. What `baws` is in them does not
# matter to the script, so a small shell script plays it, or with --baws PROGRAM the
# program itself.
#
# What is checked:
#
#   - a good install: the program is in place, 0755, the bytes of the release; the lines
#     that follow say where it is, its SHA-256, and the `gh attestation verify` command with
#     the repository, the workflow and the tag in it;
#   - what it has to refuse, and that it then leaves nothing and makes nothing, not even
#     the directory baws was to go into: a program that is another than SHA256SUMS lists,
#     SHA256SUMS without a line for it (which says that releases before 1.1.0 carry no
#     baws), with two, with one that is no SHA-256; a release without the program, without
#     SHA256SUMS;
#   - versions that are none ("latest", no version, a path, a blank, a line end, a command),
#     with status 2 and before anything is read; a BAWS_REPOSITORY that is none, `a/..`
#     among them;
#   - a system no release carries a baws for (uname is played by a script): status 3 and the
#     line that builds baws from source, or on a Mac with an Intel processor the line that
#     says there is no baws for it; and each system one is carried for takes its own;
#   - a baws that is there is replaced in one step: the old file stays whole until the new
#     one is in its place (a hard link to the old one keeps its bytes), and a refused run
#     leaves the old one as it was;
#   - a directory with blanks and a quote in its name, which the lines it prints quote;
#   - the hint about PATH: there when the directory is not on it, absent when it is;
#   - without the test variable no address but GitHub's is read, and the test variable
#     takes a directory as file:///DIR and nothing else: an https:// address is refused too,
#     so that no variable sends an install to another host;
#   - the script on the standard input of sh, as `curl … | sh -s -- --version …` runs it,
#     in a directory with a program called `sh` in it, which nothing may run;
#   - with --baws PROGRAM: `PROGRAM version` prints, for this machine, the line
#     `curl --proto '=https' --tlsv1.2 -fsSL <raw address of the script at its tag> | sh -s
#     -- --version <its tag>`; the script accepts that tag, and what follows the `|` installs
#     PROGRAM from a release of that tag, which then says the same of itself.
set -eu

baws=''
while [ "$#" -gt 0 ]; do
  case $1 in
    --baws)
      [ "$#" -ge 2 ] || { echo "usage: check-install-baws.sh [--baws PROGRAM]" >&2; exit 2; }
      baws=$2
      shift
      ;;
    *)
      echo "usage: check-install-baws.sh [--baws PROGRAM]" >&2
      exit 2
      ;;
  esac
  shift
done

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
script=$ROOT/scripts/install-baws.sh
if [ -n "$baws" ]; then
  [ -f "$baws" ] || { echo "check-install-baws.sh: --baws: no such program: $baws" >&2; exit 2; }
  baws=$(CDPATH='' cd -- "$(dirname -- "$baws")" && pwd -P)/${baws##*/}
fi

case "$(uname -s) $(uname -m)" in
  "Linux x86_64") platform=linux-x86_64 ;;
  "Linux aarch64" | "Linux arm64") platform=linux-arm64 ;;
  "Darwin arm64") platform=macos-arm64 ;;
  *) echo "check-install-baws.sh: no baws is made for $(uname -s) $(uname -m): there is nothing to check here" >&2; exit 1 ;;
esac

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
say() { printf '== %s\n' "$*"; }
fail() {
  printf 'check-install-baws.sh: %s\n' "$@" >&2
  exit 1
}

work=$(mktemp -d "${TMPDIR:-/tmp}/baws-check.XXXXXX")
work=$(CDPATH='' cd -- "$work" && pwd -P)
finish() {
  chmod -R u+w "$work" 2>/dev/null || :
  rm -rf "$work"
}
trap finish EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM

# The temporary directory of the script is one of this check's, so that what it leaves can be seen.
mkdir "$work/tmp" "$work/home"
TMPDIR=$work/tmp
HOME=$work/home
export TMPDIR HOME
unset BAWS_INSTALL_DIR BAWS_REPOSITORY BAWS_RELEASE_BASE

# run COMMAND...: its status in $got, all it says in $work/out.
run() {
  set +e
  "$@" >"$work/out" 2>&1
  got=$?
  set -e
}

# expect STATUS TEXT WHAT: the last run ended with STATUS and said TEXT.
expect() {
  if [ "$got" -ne "$1" ] || ! grep -q -F -e "$2" "$work/out"; then
    echo "check-install-baws.sh: $3: expected status $1 and '$2', got status $got and:" >&2
    cat "$work/out" >&2
    exit 1
  fi
  say "$3: status $got, \"$(grep -F -e "$2" "$work/out" | head -n 1 | sed 's/^install-baws.sh: //' | cut -c1-110)\""
}

# clean WHAT [DIR]: the last run left nothing in the temporary directory, and nothing but
# what was there in DIR.
clean() {
  [ -z "$(ls -A "$work/tmp")" ] || fail "$1: left in the temporary directory: $(ls -A "$work/tmp")"
  if [ "$#" -ge 2 ] && [ -d "$2" ]; then
    left=$(find "$2" -name '.baws.new.*' | head -n 1)
    [ -z "$left" ] || fail "$1: left beside the place: $left"
  fi
}

# release NAME VERSION [PLATFORM...]: a release in $work/NAME/VERSION with a baws for each
# PLATFORM (default: this one) and their SHA256SUMS, as the release workflow writes it.
release() {
  rel=$work/$1/$2
  mkdir -p "$rel"
  v=$2
  shift 2
  [ "$#" -gt 0 ] || set -- "$platform"
  : >"$rel/SHA256SUMS"
  for p in "$@"; do
    if [ -n "$baws" ] && [ "$p" = "$platform" ]; then
      cp "$baws" "$rel/baws-$v-$p"
    else
      printf '#!/bin/sh\necho "baws %s for %s (a stand-in of check-install-baws.sh)"\n' "$v" "$p" >"$rel/baws-$v-$p"
    fi
    (cd "$rel" && printf '%s  %s\n' "$(sha256 "baws-$v-$p")" "baws-$v-$p" >>SHA256SUMS)
  done
  # What a release holds beside it: the archives of the CRT have lines of their own.
  printf '%s  %s\n' "$(printf 'crt' | { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; } | cut -d' ' -f1)" "blood-aws-crt-$v-$platform.tar.gz" >>"$rel/SHA256SUMS"
}

V=v2.2.0
asset=baws-$V-$platform
release good "$V"
base=file://$work/good

# installs DIR [ARGS]: runs the script into DIR against the good release.
installs() {
  to=$1
  shift
  run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$to" sh "$script" "$@"
}

# --- a good install -------------------------------------------------------------------------

bin=$work/bin
installs "$bin" --version "$V"
expect 0 "installed: $bin/baws" "a good install"
[ -x "$bin/baws" ] || fail "a good install: $bin/baws is not there, or cannot be run"
cmp -s "$bin/baws" "$work/good/$V/$asset" || fail "a good install: what is installed is not the bytes of the release"
# shellcheck disable=SC2012
mode=$(ls -ln "$bin/baws" | cut -c1-10)
[ "$mode" = "-rwxr-xr-x" ] || fail "a good install: the program is $mode, not -rwxr-xr-x"
sum=$(sha256 "$bin/baws")
grep -q -F "SHA-256:   $sum  (as SHA256SUMS of $V lists it for $asset)" "$work/out" || fail "a good install: the SHA-256 is not printed:" "$(cat "$work/out")"
verify="    gh attestation verify $bin/baws --repo guizmaii-opensource/blood-aws --signer-workflow guizmaii-opensource/blood-aws/.github/workflows/release-crt.yml --source-ref refs/tags/$V --deny-self-hosted-runners"
grep -q -x -F -e "$verify" "$work/out" || fail "a good install: the line that asks GitHub who built it is not:" "$verify" "but:" "$(cat "$work/out")"
grep -q -F "BAWS_RELEASE_BASE IS SET" "$work/out" || fail "a good install: the run does not say that the test variable is set"
clean "a good install" "$bin"
say "a good install: the bytes of the release, 0755, its SHA-256 and the gh attestation verify line"

# --version=V is --version V, and the default place is $HOME/.local/bin, which is made.
run env BAWS_RELEASE_BASE="$base" sh "$script" "--version=$V"
expect 0 "installed: $work/home/.local/bin/baws" "the default place"
[ -x "$work/home/.local/bin/baws" ] || fail "the default place: nothing is there"

# --- the hint about PATH --------------------------------------------------------------------

installs "$bin" --version "$V"
expect 0 "$bin is not on your PATH" "a directory that is not on the PATH"
grep -q -x -F -e "    export PATH=$bin:\"\$PATH\"" "$work/out" || fail "the hint about PATH is not the line that adds the directory:" "$(cat "$work/out")"
run env PATH="$bin:$PATH" BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$bin" sh "$script" --version "$V"
expect 0 "installed: $bin/baws" "a directory that is on the PATH"
if grep -q "PATH" "$work/out"; then fail "a directory that is on the PATH: the hint is printed all the same:" "$(cat "$work/out")"; fi
# With a slash at its end it is the same directory.
run env PATH="$bin:$PATH" BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$bin/" sh "$script" --version "$V"
expect 0 "installed: $bin/baws" "the directory named with a slash at its end"
if grep -q "PATH" "$work/out"; then fail "the directory named with a slash at its end: the hint is printed"; fi

# --- a directory with blanks and a quote ----------------------------------------------------

odd="$work/my programs/it's here"
installs "$odd" --version "$V"
expect 0 "installed: $odd/baws" "a directory with blanks and a quote in its name"
cmp -s "$odd/baws" "$work/good/$V/$asset" || fail "a directory with blanks: what is installed is not the bytes of the release"
# The two lines that are commands are ones a shell reads as they were meant: run for real,
# with a gh that says what it was given.
mkdir "$work/fakebin"
cat >"$work/fakebin/gh" <<'EOF'
#!/bin/sh
for a in "$@"; do printf '[%s]\n' "$a"; done
EOF
chmod +x "$work/fakebin/gh"
line=$(grep -F 'gh attestation verify' "$work/out" | sed 's/^ *//')
said=$(PATH="$work/fakebin:$PATH" sh -c "$line")
[ "$(printf '%s\n' "$said" | sed -n 3p)" = "[$odd/baws]" ] || fail "the gh line does not name the program as one word:" "$line" "$said"
line=$(grep -F 'export PATH=' "$work/out" | sed 's/^ *//')
first=$(sh -c "$line; printf '%s' \"\${PATH%%:*}\"")
[ "$first" = "$odd" ] || fail "the PATH line does not put the directory first:" "$line" "$first"
clean "a directory with blanks" "$odd"
say "a directory with blanks and a quote: both lines it prints are read by a shell as they were meant"

# --- what is refused ------------------------------------------------------------------------

# refused NAME TEXT WHAT: an install from the release NAME into a new directory ends with
# status 1 and TEXT, and leaves nothing: no program, no file beside it, nothing temporary.
refused() {
  rm -rf "$work/refused"
  run env BAWS_RELEASE_BASE="file://$work/$1" BAWS_INSTALL_DIR="$work/refused" sh "$script" --version "$V"
  expect 1 "$2" "$3"
  grep -q -F "nothing was installed." "$work/out" || fail "$3: it does not say that nothing was installed"
  # Not even the directory: it is made once the program is the one that was expected.
  [ ! -e "$work/refused" ] || fail "$3: the directory to install into was made: $(ls -A "$work/refused")"
  clean "$3"
}

release changed "$V"
printf 'another program\n' >>"$work/changed/$V/$asset"
refused changed "$asset is not the file that was expected." "a program that is another than SHA256SUMS lists"
grep -q -F "its SHA-256:  $(sha256 "$work/changed/$V/$asset")" "$work/out" || fail "a changed program: its SHA-256 is not printed"

release sums "$V"
printf '%s  %s\n' "$(printf 'x' | { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; } | cut -d' ' -f1)" "$asset" >"$work/sums/$V/SHA256SUMS"
refused sums "$asset is not the file that was expected." "sums that were changed"

release noline "$V"
grep -v -F "  $asset" "$work/noline/$V/SHA256SUMS" >"$work/noline/$V/SHA256SUMS.new"
mv "$work/noline/$V/SHA256SUMS.new" "$work/noline/$V/SHA256SUMS"
refused noline "SHA256SUMS of $V has no line for $asset" "SHA256SUMS without a line for the program"
# Which is what a release before 1.1.0 looks like: the run says so there too.
grep -q -F "Releases before 1.1.0 carry no baws" "$work/out" || fail "SHA256SUMS without a line for the program: it does not say that releases before 1.1.0 carry no baws:" "$(cat "$work/out")"

# A line for a longer name that ends with the program's, and one for a name it starts: neither is its line.
release near "$V"
sed "s/  $asset\$/  x$asset/" "$work/near/$V/SHA256SUMS" >"$work/near/$V/SHA256SUMS.new"
sed "s/  $asset\$/  $asset.sig/" "$work/near/$V/SHA256SUMS" >>"$work/near/$V/SHA256SUMS.new"
mv "$work/near/$V/SHA256SUMS.new" "$work/near/$V/SHA256SUMS"
refused near "SHA256SUMS of $V has no line for $asset" "SHA256SUMS with lines for names that only hold the program's"

release twice "$V"
again=$(grep -F "  $asset" "$work/twice/$V/SHA256SUMS")
printf '%s\n' "$again" >>"$work/twice/$V/SHA256SUMS"
refused twice "SHA256SUMS of $V has more than one line for $asset" "SHA256SUMS with two lines for the program"

release nosum "$V"
printf 'not-a-sum  %s\n' "$asset" >"$work/nosum/$V/SHA256SUMS"
refused nosum "is no SHA-256" "SHA256SUMS with a line that has no SHA-256"

release noasset "$V"
rm "$work/noasset/$V/$asset"
refused noasset "the release $V has no file $asset" "a release without the program"

release nosums "$V"
rm "$work/nosums/$V/SHA256SUMS"
refused nosums "the release $V has no file SHA256SUMS" "a release without SHA256SUMS"

# A release of another tag than the one that was asked for: there is none of that tag.
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/refused" sh "$script" --version v9.9.9
expect 1 "the release v9.9.9 has no file SHA256SUMS" "a version no release has"
clean "a version no release has"

# A star before the name, as `sha256sum -b` writes it, is the same line.
release star "$V"
sed "s/  $asset\$/ *$asset/" "$work/star/$V/SHA256SUMS" >"$work/star/$V/SHA256SUMS.new"
mv "$work/star/$V/SHA256SUMS.new" "$work/star/$V/SHA256SUMS"
run env BAWS_RELEASE_BASE="file://$work/star" BAWS_INSTALL_DIR="$work/star-bin" sh "$script" --version "$V"
expect 0 "installed: $work/star-bin/baws" "SHA256SUMS written with a star before the name"

# --- versions that are none -----------------------------------------------------------------

# Status 2, before anything is read: the release directory does not even exist.
nl='
'
for bad in latest "" 2.2.0 v2.2 v1 v2.2.0.0 "v2.2.0 " " v2.2.0" V2.2.0 "v2.2.0/../x" "../v2.2.0" "v2.2.0;id" "v2.2.0\$(id)" "v2.2.0-" "v2.2.0-rc 1" "v2.2.0${nl}v2.2.0" "v2.2.0${nl}" "-h1" "v2.2.0+build"; do
  rm -rf "$work/none"
  run env BAWS_RELEASE_BASE="file://$work/nowhere" BAWS_INSTALL_DIR="$work/none" sh "$script" --version "$bad"
  if [ "$got" -ne 2 ]; then
    echo "check-install-baws.sh: the version \"$bad\" is not refused with status 2, but $got:" >&2
    cat "$work/out" >&2
    exit 1
  fi
  [ ! -e "$work/none" ] || fail "the version \"$bad\": the directory was made"
  clean "the version \"$bad\""
done
say "versions that are none: latest, none, a path, a blank, a line end, a command: status 2, nothing read"
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/none" sh "$script"
expect 2 '--version is required' "no --version"
grep -q -F 'There is no "latest"' "$work/out" || fail "no --version: it does not say that there is no latest"
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/none" sh "$script" --version
expect 2 'usage: install-baws.sh --version vX.Y.Z' "--version without a value"
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/none" sh "$script" --version "$V" more
expect 2 'usage: install-baws.sh --version vX.Y.Z' "an argument too many"
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/none" sh "$script" --help
expect 0 'usage: install-baws.sh --version vX.Y.Z' "--help"
[ ! -e "$work/none" ] || fail "usage: the directory was made"
# A pre-release is a tag too.
release pre v2.2.0-rc.1
run env BAWS_RELEASE_BASE="file://$work/pre" BAWS_INSTALL_DIR="$work/pre-bin" sh "$script" --version v2.2.0-rc.1
expect 0 "installed: $work/pre-bin/baws" "the tag of a pre-release"

for bad in "nobody" "a/b/c" "a b/c" "a/b;id" "../x" "a/b${nl}c/d" "-x/y" "a/.." "a/." "owner/.."; do
  run env BAWS_REPOSITORY="$bad" BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/none" sh "$script" --version "$V"
  if [ "$got" -ne 2 ] || ! grep -q -F 'BAWS_REPOSITORY takes OWNER/NAME' "$work/out"; then
    fail "the repository \"$bad\" is not refused with status 2:" "$(cat "$work/out")"
  fi
done
# A name that only starts or ends with dots is one.
run env BAWS_REPOSITORY=someone/..x. BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/dots-bin" sh "$script" --version "$V"
expect 0 "--repo someone/..x. " "a repository whose name has dots in it"
say "a BAWS_REPOSITORY that is no OWNER/NAME, or whose NAME is . or ..: status 2"
run env BAWS_REPOSITORY=someone/fork BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/fork-bin" sh "$script" --version "$V"
expect 0 "--repo someone/fork --signer-workflow someone/fork/.github/workflows/release-crt.yml" "BAWS_REPOSITORY names the repository of the gh line"

run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="relative/bin" sh "$script" --version "$V"
expect 1 "BAWS_INSTALL_DIR takes a directory by its full path" "a place that is not named in full"
mkdir -p "$work/isdir/baws"
run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/isdir" sh "$script" --version "$V"
expect 1 "$work/isdir/baws is a directory" "a directory where the program goes"
clean "a directory where the program goes" "$work/isdir"

# --- the address ----------------------------------------------------------------------------

# The test variable takes a directory of this machine and nothing else: with an https://
# address in it, the environment alone would send an install to another host. curl is
# played, and has to stay unasked.
cat >"$work/fakebin/curl" <<'EOF'
#!/bin/sh
printf '%s\n' "$@" >"$CURL_SAID"
echo "curl: (6) played by check-install-baws.sh" >&2
exit 6
EOF
chmod +x "$work/fakebin/curl"
for bad in "https://example.invalid/releases" "https://github.com/someone/else/releases/download" "http://example.invalid/releases" "ftp://example.invalid/x" "$work/good" "file://relative" "file://"; do
  rm -f "$work/curl-said"
  run env PATH="$work/fakebin:$PATH" CURL_SAID="$work/curl-said" BAWS_RELEASE_BASE="$bad" BAWS_INSTALL_DIR="$work/none" sh "$script" --version "$V"
  if [ "$got" -ne 2 ] || ! grep -q -F 'takes a directory of this machine as file:///DIR, and no other address' "$work/out"; then
    fail "the address \"$bad\" is not refused with status 2:" "$(cat "$work/out")"
  fi
  [ ! -e "$work/curl-said" ] || fail "the address \"$bad\": curl was asked for $(tail -n 1 "$work/curl-said")"
done
say "a BAWS_RELEASE_BASE that is no file:///DIR, an https:// address among them: status 2, and nothing is fetched"
# Without the variable the address is GitHub's and no other, over HTTPS: a curl that says
# what it was asked stands in for the network.
run env PATH="$work/fakebin:$PATH" CURL_SAID="$work/curl-said" BAWS_INSTALL_DIR="$work/none" sh "$script" --version "$V"
expect 1 "could not fetch https://github.com/guizmaii-opensource/blood-aws/releases/download/$V/SHA256SUMS" "without the test variable the release is GitHub's"
for word in "-q" "--proto" "=https" "--proto-redir" "--tlsv1.2" "--max-filesize" "--" "https://github.com/guizmaii-opensource/blood-aws/releases/download/$V/SHA256SUMS"; do
  grep -q -x -F -e "$word" "$work/curl-said" || fail "curl is not asked with $word:" "$(cat "$work/curl-said")"
done
[ "$(sed -n 1p "$work/curl-said")" = "-q" ] || fail "curl: -q is not its first argument, so a ~/.curlrc is read"
if grep -q -F "BAWS_RELEASE_BASE" "$work/out"; then fail "without the test variable the run speaks of it"; fi
clean "without the test variable"
say "curl is asked over HTTPS alone, with TLS 1.2, redirects to HTTPS alone, a size limit, and no ~/.curlrc"

# --- another system -------------------------------------------------------------------------

# uname is played by a script: what the script takes for each system.
mkdir "$work/uname"
cat >"$work/uname/uname" <<'EOF'
#!/bin/sh
case ${1:-} in
  -s) echo "$FAKE_SYSTEM" ;;
  -m) echo "$FAKE_PROCESSOR" ;;
  *) echo "$FAKE_SYSTEM" ;;
esac
EOF
chmod +x "$work/uname/uname"
release all "$V" linux-x86_64 linux-arm64 macos-arm64
while read -r system processor takes; do
  rm -rf "$work/sys-bin"
  run env PATH="$work/uname:$PATH" FAKE_SYSTEM="$system" FAKE_PROCESSOR="$processor" BAWS_RELEASE_BASE="file://$work/all" BAWS_INSTALL_DIR="$work/sys-bin" sh "$script" --version "$V"
  expect 0 "lists it for baws-$V-$takes)" "$system on $processor takes $takes"
  cmp -s "$work/sys-bin/baws" "$work/all/$V/baws-$V-$takes" || fail "$system on $processor: what is installed is not baws-$V-$takes"
done <<EOF
Linux x86_64 linux-x86_64
Linux aarch64 linux-arm64
Linux arm64 linux-arm64
Darwin arm64 macos-arm64
EOF
while read -r system processor; do
  rm -rf "$work/sys-bin"
  run env PATH="$work/uname:$PATH" FAKE_SYSTEM="$system" FAKE_PROCESSOR="$processor" BAWS_RELEASE_BASE="file://$work/all" BAWS_INSTALL_DIR="$work/sys-bin" sh "$script" --version "$V"
  expect 3 "no release carries a baws for $system on $processor." "$system on $processor"
  grep -q -x -F -e "    blood build baws.main --release -o baws" "$work/out" || fail "$system on $processor: the line that builds baws from source is not printed:" "$(cat "$work/out")"
  [ ! -e "$work/sys-bin" ] || fail "$system on $processor: the directory was made"
  clean "$system on $processor"
done <<EOF
Linux riscv64
Linux i686
FreeBSD amd64
MINGW64_NT-10.0-20348 x86_64
EOF
# A Mac with an Intel processor: Blood has no toolchain for it, so nothing can be built there
# either, and the script names no build.
rm -rf "$work/sys-bin"
run env PATH="$work/uname:$PATH" FAKE_SYSTEM=Darwin FAKE_PROCESSOR=x86_64 BAWS_RELEASE_BASE="file://$work/all" BAWS_INSTALL_DIR="$work/sys-bin" sh "$script" --version "$V"
expect 3 "there is no baws for a Mac with an Intel processor: Blood has no toolchain for that system." "Darwin on x86_64"
if grep -q -F -e "blood build" "$work/out"; then fail "Darwin on x86_64: a build from source is named, which that system cannot do:" "$(cat "$work/out")"; fi
[ ! -e "$work/sys-bin" ] || fail "Darwin on x86_64: the directory was made"
clean "Darwin on x86_64"

# --- a baws that is there -------------------------------------------------------------------

rm -rf "$work/there"
mkdir "$work/there"
printf 'the baws of before\n' >"$work/there/baws"
chmod 700 "$work/there/baws"
ln "$work/there/baws" "$work/there/kept"
# A refused run leaves it as it was.
run env BAWS_RELEASE_BASE="file://$work/changed" BAWS_INSTALL_DIR="$work/there" sh "$script" --version "$V"
expect 1 "is not the file that was expected." "a refused install over a baws that is there"
[ "$(cat "$work/there/baws")" = "the baws of before" ] || fail "a refused install changed the baws that was there"
# shellcheck disable=SC2012
[ "$(ls -A "$work/there" | sort | tr '\n' ' ')" = "baws kept " ] || fail "a refused install left: $(ls -A "$work/there")"
# A good one replaces it by a rename: the file that was there is not written into, so the
# other name of it still has its bytes, and the new one is another file.
installs "$work/there" --version "$V"
expect 0 "installed: $work/there/baws" "an install over a baws that is there"
cmp -s "$work/there/baws" "$work/good/$V/$asset" || fail "an install over a baws: what is there is not the bytes of the release"
[ "$(cat "$work/there/kept")" = "the baws of before" ] || fail "an install over a baws wrote into the file that was there: no rename"
# shellcheck disable=SC2012
[ "$(ls -ln "$work/there/baws" | cut -c1-10)" = "-rwxr-xr-x" ] || fail "an install over a baws: the modes are those of the old file"
# shellcheck disable=SC2012
[ "$(ls -A "$work/there" | sort | tr '\n' ' ')" = "baws kept " ] || fail "an install over a baws left: $(ls -A "$work/there")"
# A link where the program goes is replaced, and what it leads to is not written.
rm -rf "$work/linked"
mkdir "$work/linked"
printf 'not to be written\n' >"$work/linked/elsewhere"
ln -s "$work/linked/elsewhere" "$work/linked/baws"
installs "$work/linked" --version "$V"
expect 0 "installed: $work/linked/baws" "an install over a symbolic link"
[ "$(cat "$work/linked/elsewhere")" = "not to be written" ] || fail "an install over a symbolic link wrote through it"
[ ! -L "$work/linked/baws" ] || fail "an install over a symbolic link left the link"
say "a baws that is there: replaced by a rename, left as it was by a refused run, and a link is not written through"

# A directory that cannot be written: refused, and said.
if [ "$(id -u)" -ne 0 ]; then
  mkdir "$work/locked"
  chmod 555 "$work/locked"
  run env BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/locked" sh "$script" --version "$V"
  expect 1 "no file could be made in $work/locked" "a directory that is not yours to write"
  clean "a directory that is not yours to write"
fi

# An interrupted run: the program that was checked is written beside its place by a cp
# that this check holds up, and the signal that then comes leaves nothing behind. The
# copies into the temporary directory, which fetch the release, go through.
mkdir "$work/slow" "$work/int-bin"
cat >"$work/slow/cp" <<EOF
#!/bin/sh
case \$2 in
  */.baws.new.*) ;;
  *) exec "$(command -v cp)" "\$@" ;;
esac
echo \$\$ >"$work/slow/started"
exec sleep 30
EOF
chmod +x "$work/slow/cp"
(
  exec env PATH="$work/slow:$PATH" BAWS_RELEASE_BASE="$base" BAWS_INSTALL_DIR="$work/int-bin" sh "$script" --version "$V" >"$work/int-out" 2>&1
) &
pid=$!
tries=0
while [ ! -e "$work/slow/started" ] && [ "$tries" -lt 100 ]; do
  sleep 0.1
  tries=$((tries + 1))
done
[ -e "$work/slow/started" ] || fail "an interrupted install: the fetch never started:" "$(cat "$work/int-out")"
[ -n "$(find "$work/int-bin" -name '.baws.new.*')" ] || fail "an interrupted install: no file beside the place while it is written"
# As a terminal does it: the signal goes to the script and to what it runs. A shell runs
# its trap once the program it waits for has ended.
kill -TERM "$pid"
kill -TERM "$(cat "$work/slow/started")" 2>/dev/null || :
set +e
wait "$pid"
got=$?
set -e
[ "$got" -eq 143 ] || fail "an interrupted install ends with status $got, not 143"
[ -z "$(ls -A "$work/int-bin")" ] || fail "an interrupted install left: $(ls -A "$work/int-bin")"
clean "an interrupted install" "$work/int-bin"
say "an interrupted install: status 143, nothing beside the place, nothing temporary"

# --- on the standard input of sh ------------------------------------------------------------

mkdir "$work/piped"
printf '#!/bin/sh\necho ran >"%s/piped/ran"\n' "$work" >"$work/piped/sh"
chmod +x "$work/piped/sh"
run sh -c "cd '$work/piped' && BAWS_RELEASE_BASE='$base' BAWS_INSTALL_DIR='$work/piped-bin' sh -s -- --version '$V' <'$script'"
expect 0 "installed: $work/piped-bin/baws" "the script on the standard input of sh"
[ ! -e "$work/piped/ran" ] || fail "on the standard input: the program sh of the directory was run"
cmp -s "$work/piped-bin/baws" "$work/good/$V/$asset" || fail "on the standard input: what is installed is not the bytes of the release"
# A download that breaks off runs nothing: every cut of the script that is not the whole
# of it installs nothing. (The last line is the call; the cuts are at each tenth of it.)
size=$(wc -c <"$script")
for tenth in 1 2 3 4 5 6 7 8 9; do
  rm -rf "$work/cut-bin"
  head -c "$((size * tenth / 10))" "$script" >"$work/cut.sh"
  run sh -c "BAWS_RELEASE_BASE='$base' BAWS_INSTALL_DIR='$work/cut-bin' sh -s -- --version '$V' <'$work/cut.sh'"
  [ ! -e "$work/cut-bin" ] || fail "a script cut at $tenth tenths installed something"
done
# Without its last line it is whole but for the call.
sed '$d' "$script" >"$work/cut.sh"
run sh -c "BAWS_RELEASE_BASE='$base' BAWS_INSTALL_DIR='$work/cut-bin' sh -s -- --version '$V' <'$work/cut.sh'"
[ ! -e "$work/cut-bin" ] || fail "a script without its last line installed something"
[ "$(tail -n 1 "$script")" = 'install_baws "$@"' ] || fail "the last line of the script is not the call of its one function"
say "a script that is cut short installs nothing: the last line is the call"

# --- the line baws version prints -----------------------------------------------------------

if [ -n "$baws" ]; then
  "$baws" version >"$work/version"
  own=$(sed -n '1s/^baws //p' "$work/version")
  [ -n "$own" ] || fail "\`baws version\` does not start with its version:" "$(cat "$work/version")"
  tag=v$own
  line=$(sed -n '/^install this version:$/{n;s/^    //;p;}' "$work/version")
  want="curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/$tag/scripts/install-baws.sh | sh -s -- --version $tag"
  [ "$line" = "$want" ] || fail "\`baws version\` does not print the line that installs it:" "    wanted: $want" "    got:    $line"
  # What follows the `|` is run as it is written, with this script where curl would put it,
  # against a release of that tag which holds this very program.
  release own "$tag"
  after=${line#* | }
  run sh -c "cd '$work' && BAWS_RELEASE_BASE='file://$work/own' BAWS_INSTALL_DIR='$work/own-bin' $after <'$script'"
  expect 0 "installed: $work/own-bin/baws" "what \`baws version\` prints after the | installs that version"
  cmp -s "$work/own-bin/baws" "$baws" || fail "the line of \`baws version\`: what is installed is not the program"
  "$work/own-bin/baws" version >"$work/version-installed"
  cmp -s "$work/version" "$work/version-installed" || fail "the installed baws says something else of itself than the one it was installed from"
  # And what precedes it asks curl as the script itself asks: HTTPS alone, TLS 1.2.
  before=${line% | *}
  run env PATH="$work/fakebin:$PATH" CURL_SAID="$work/curl-said" sh -c "$before"
  [ "$(tr '\n' ' ' <"$work/curl-said")" = "--proto =https --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/$tag/scripts/install-baws.sh " ] ||
    fail "what \`baws version\` prints before the | does not ask curl as it should:" "$(cat "$work/curl-said")"
  say "\`baws version\` prints the line that installs $tag, and the line does"
else
  say "(no --baws: the line \`baws version\` prints is not checked)"
fi

say "ok: install-baws.sh installs what a release holds, and refuses what it should"
