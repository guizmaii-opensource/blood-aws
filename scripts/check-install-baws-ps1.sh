#!/bin/sh
# Checks scripts/install-baws.ps1, the bootstrap that installs `baws` on Windows, with the
# PowerShell of the machine (`pwsh`).
#
#   scripts/check-install-baws-ps1.sh                  # the script, against releases made up here
#   scripts/check-install-baws-ps1.sh --baws PROGRAM   # and PROGRAM, installed by it, runs
#
# It is scripts/check-install-baws.sh for the other script, and shorter: what the two
# scripts share in words is checked there, on the script for sh. Nothing outside a
# temporary directory is touched and nothing is fetched: the releases are directories this
# check makes, which the script reads through BAWS_RELEASE_BASE, the variable it has for
# its tests and for nothing else. On Windows this runs in Git Bash, as the steps of CI do.
#
# What is checked, on any system that has pwsh:
#
#   - the script is PowerShell: `[scriptblock]::Create` takes the whole of it;
#   - a version that is none ("latest", a path, a command, a blank) ends with status 2,
#     before anything is read; so do no version at all, an argument the script does not
#     have, and a BAWS_REPOSITORY that is none, or whose name is `.` or `..`;
#   - the line the script's header gives a user, as it is written there: `irm` and
#     `powershell` are played. When the download fails nothing is run, and not the file an
#     earlier run left under that name; when it succeeds the file is run with
#     -ExecutionPolicy Bypass and the version. It is the line `baws version` prints on
#     Windows (a test of the package holds the two together).
#
# On a system that is not Windows the script then has to end with status 3 and the line
# that builds baws from source, and that is all: the rest is for Windows.
#
# On Windows:
#
#   - a good install: baws.exe is in place, the bytes of the release; the lines that follow
#     say where it is, its SHA-256, and the `gh attestation verify` command with the
#     repository, the workflow and the tag in it; the first line says that
#     BAWS_RELEASE_BASE is set; nothing is left beside it; with --baws PROGRAM, which is
#     then the program of the release, the installed file runs and says its version;
#   - what it has to refuse, with status 1, and that it then leaves nothing, not the
#     directory it would have installed into either: a program that is another than
#     SHA256SUMS lists; SHA256SUMS without a line for it (which is what a release without a
#     baws for Windows looks like, and a release before 1.1.0: it says so), with two, with
#     one that is no SHA-256; a release without the program; a release without SHA256SUMS;
#   - a baws.exe that is there is replaced by a good install and left as it was by a
#     refused one;
#   - a BAWS_RELEASE_BASE that is not a directory by its full path, an https:// address
#     among them, ends with status 2.
#
# Status: 0 all of it holds; 1 something does not; 2 usage, or there is no pwsh.
set -eu

baws=''
while [ "$#" -gt 0 ]; do
  case $1 in
    --baws)
      [ "$#" -ge 2 ] || { echo "usage: check-install-baws-ps1.sh [--baws PROGRAM]" >&2; exit 2; }
      baws=$2
      shift
      ;;
    *)
      echo "usage: check-install-baws-ps1.sh [--baws PROGRAM]" >&2
      exit 2
      ;;
  esac
  shift
done

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
command -v pwsh >/dev/null 2>&1 || { echo "check-install-baws-ps1.sh: pwsh is not installed: it is what runs scripts/install-baws.ps1" >&2; exit 2; }
if [ -n "$baws" ]; then
  [ -f "$baws" ] || { echo "check-install-baws-ps1.sh: --baws: no such program: $baws" >&2; exit 2; }
fi

case $(uname -s) in
  MINGW* | MSYS* | CYGWIN*) on_windows=yes ;;
  *) on_windows=no ;;
esac
# native PATH: a path as the PowerShell of this system takes one. Git Bash rewrites the
# paths it knows in the arguments and the environment of a program of Windows, and one that
# is written for Windows already is left as it is.
native() {
  if [ "$on_windows" = yes ]; then cygpath -w "$1"; else printf '%s\n' "$1"; fi
}

work=$(mktemp -d "${TMPDIR:-/tmp}/baws-ps1-check.XXXXXX")
trap 'rm -rf "$work"' EXIT
script=$(native "$ROOT/scripts/install-baws.ps1")

fail() {
  printf 'check-install-baws-ps1.sh: %s\n' "$@" >&2
  exit 1
}
say() { echo "== $*"; }

# run ARGUMENTS...: the script, with what it says in $work/out and $work/err, lines ended
# as sh ends them, and its status in $status. The variables of the script are the caller's.
run() {
  status=0
  pwsh -NoProfile -NonInteractive -File "$script" "$@" >"$work/out.raw" 2>"$work/err.raw" </dev/null || status=$?
  tr -d '\r' <"$work/out.raw" >"$work/out"
  tr -d '\r' <"$work/err.raw" >"$work/err"
}
# expect STATUS TEXT WHAT: the last run ended with STATUS and said TEXT on its standard error.
expect() {
  if [ "$status" -ne "$1" ]; then
    fail "$3: status $status, not $1:" "$(cat "$work/out" "$work/err")"
  fi
  grep -q -F -e "$2" "$work/err" || fail "$3: it does not say '$2':" "$(cat "$work/out" "$work/err")"
  say "$3: status $1, \"$2\""
}

# 1. It is PowerShell.
# shellcheck disable=SC2016
SCRIPT_TO_READ=$script pwsh -NoProfile -NonInteractive -Command '[scriptblock]::Create((Get-Content -Raw -LiteralPath $env:SCRIPT_TO_READ)) | Out-Null' ||
  fail "scripts/install-baws.ps1 is not PowerShell that pwsh reads"
# shellcheck disable=SC2016
say "pwsh reads the whole script: $(pwsh -NoProfile -NonInteractive -Command '$PSVersionTable.PSVersion.ToString()' | tr -d '\r')"

# 2. Versions that are none, before anything is read: the release does not even exist.
BAWS_RELEASE_BASE=$(native "$work/none")
BAWS_INSTALL_DIR=$(native "$work/bin")
export BAWS_RELEASE_BASE BAWS_INSTALL_DIR
unset BAWS_REPOSITORY
for version in latest 2.2.0 v2.2 '../v2.2.0' 'v2.2.0; calc' 'v2.2.0 x' v2.2.0+build; do
  run -Version "$version"
  expect 2 "takes the tag of a release" "the version '$version'"
done
# No version, and more than a version: status 2 and the usage, and no prompt.
run
expect 2 "-Version is required" "no version"
grep -q -F 'usage: install-baws.ps1 -Version vX.Y.Z' "$work/err" || fail "no version: the usage is not printed"
run -Version v9.9.9 more
expect 2 "it takes -Version vX.Y.Z and nothing else" "an argument beside the version"
run -Version v9.9.9 -Latest
expect 2 "it takes -Version vX.Y.Z and nothing else" "a parameter the script does not have"
unset BAWS_RELEASE_BASE
for repository in 'no repository' 'a/..' 'a/.' 'owner/name/more' '-a/b'; do
  BAWS_REPOSITORY=$repository run -Version v9.9.9
  expect 2 "BAWS_REPOSITORY takes OWNER/NAME" "the BAWS_REPOSITORY '$repository'"
done
[ ! -e "$work/bin" ] || fail "a run that ended with status 2 made the directory to install into"

# 2b. The line a user is given: the one of the script's header, as it is written there.
# `irm` and `powershell` are played by functions, which write down what they were asked;
# TEMP is a directory of this check.
# shellcheck disable=SC2016
line=$(sed -n 's/^#   \(\$f = Join-Path \$env:TEMP .*\)$/\1/p' "$ROOT/scripts/install-baws.ps1")
if [ -z "$line" ] || [ "$(printf '%s\n' "$line" | wc -l)" -ne 1 ]; then fail "the header of scripts/install-baws.ps1 does not have the one line that installs:" "$line"; fi
tag=$(printf '%s\n' "$line" | sed -n "s/.*'install-baws-\(v[0-9][0-9A-Za-z.-]*\)\.ps1'.*/\1/p")
[ -n "$tag" ] || fail "the line names no file of a version: $line"
case $line in
  *"/blood-aws/$tag/scripts/install-baws.ps1 -OutFile \$f; powershell -NoProfile -ExecutionPolicy Bypass -File \$f -Version $tag } catch { throw }") ;;
  *) fail "the line does not fetch the script of $tag into the file and run that file with its version: $line" ;;
esac
mkdir "$work/temp"
TEMP=$(native "$work/temp")
export TEMP
# the_line HOW: the line, with an irm that fails (HOW is `fails`) or writes the file.
the_line() {
  rm -f "$work/asked"
  {
    echo "\$ErrorActionPreference = 'Continue'"
    echo "Remove-Item -Force -ErrorAction SilentlyContinue alias:irm"
    echo "\$asked = '$(native "$work/asked")'"
    # It fails as the command it plays fails: with an error that ends the statement and
    # not the script, so that what stops the next statement is the line's own `try`.
    echo "function irm { [CmdletBinding()] param([Parameter(Position = 0)][string]\$Uri, [string]\$OutFile)"
    echo "  Add-Content -LiteralPath \$asked -Value \"irm \$Uri -OutFile \$OutFile\""
    if [ "$1" = fails ]; then
      echo "  \$PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.Exception]::new('the download failed, as it is played'), 'Played', 'ConnectionError', \$Uri)) }"
    else
      echo "  Set-Content -LiteralPath \$OutFile -Value 'the script that was fetched' }"
    fi
    echo "function powershell { Add-Content -LiteralPath \$asked -Value \"powershell \$args\"; Add-Content -LiteralPath \$asked -Value (\"ran: \" + (Get-Content -Raw -LiteralPath \$args[4]).Trim()) }"
    printf '%s\n' "$line"
    echo "Add-Content -LiteralPath \$asked -Value 'the line ended without an error'"
  } >"$work/line.ps1"
  status=0
  pwsh -NoProfile -NonInteractive -File "$(native "$work/line.ps1")" >"$work/out.raw" 2>"$work/err.raw" </dev/null || status=$?
  tr -d '\r' <"$work/asked" >"$work/asked.lines"
}
# An earlier run left a file under the name: a download that fails must not run it.
printf 'a script an earlier run left\n' >"$work/temp/install-baws-$tag.ps1"
the_line fails
[ "$status" -ne 0 ] || fail "the line, with a download that fails: it ended with status 0"
if grep -q -e '^powershell' -e '^ran:' -e 'without an error' "$work/asked.lines"; then
  fail "the line, with a download that fails, went on to run a script:" "$(cat "$work/asked.lines")"
fi
[ "$(wc -l <"$work/asked.lines" | tr -d ' ')" -eq 1 ] || fail "the line, with a download that fails: more was asked than the download:" "$(cat "$work/asked.lines")"
say "the line of the header, with a download that fails: nothing is run, not the file an earlier run left"
the_line writes
[ "$status" -eq 0 ] || fail "the line, with a download that succeeds: status $status:" "$(cat "$work/out.raw" "$work/err.raw")"
file=$(native "$work/temp")
case $on_windows in yes) file="$file\\install-baws-$tag.ps1" ;; *) file="$file/install-baws-$tag.ps1" ;; esac
[ "$(sed -n 1p "$work/asked.lines")" = "irm https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/$tag/scripts/install-baws.ps1 -OutFile $file" ] ||
  fail "the line does not fetch the script of $tag into $file:" "$(cat "$work/asked.lines")"
[ "$(sed -n 2p "$work/asked.lines")" = "powershell -NoProfile -ExecutionPolicy Bypass -File $file -Version $tag" ] ||
  fail "the line does not run the file it fetched, allowed for that run, with the version:" "$(cat "$work/asked.lines")"
[ "$(sed -n 3p "$work/asked.lines")" = "ran: the script that was fetched" ] || fail "the file that is run is not the one that was fetched:" "$(cat "$work/asked.lines")"
say "the line of the header, with a download that succeeds: the fetched file is run with -ExecutionPolicy Bypass and -Version $tag"
unset TEMP

if [ "$on_windows" = no ]; then
  run -Version v9.9.9
  expect 3 "no release carries a baws for this system" "a system that is not Windows"
  grep -q -F 'blood build baws.main --release -o baws.exe' "$work/err" || fail "the line that builds from source is not there"
  [ ! -e "$work/bin" ] || fail "something was installed on a system that is not Windows"
  echo "check-install-baws-ps1.sh: ok (this is not Windows: the installs were not tried)"
  exit 0
fi

# 3. Releases, made up here.
version=v9.9.9
asset=baws-$version-windows-x86_64.exe
# release NAME: a new directory that stands in for the downloads of a repository, with the
# release $version in it: the program and its SHA256SUMS, as the release workflow writes them.
release() {
  mkdir -p "$work/$1/$version"
  if [ -n "$baws" ]; then
    cp "$baws" "$work/$1/$version/$asset"
  else
    printf 'a baws that is played\n' >"$work/$1/$version/$asset"
  fi
  good=$(cd "$work/$1/$version" && sha256sum "$asset" | cut -d' ' -f1)
  {
    echo "$(printf x | sha256sum | cut -d' ' -f1)  blood-aws-crt-$version-windows-x86_64.tar.gz"
    echo "$(printf y | sha256sum | cut -d' ' -f1)  baws-$version-linux-x86_64"
    echo "$good  $asset"
  } >"$work/$1/$version/SHA256SUMS"
}
# from NAME: the script reads the releases of $work/NAME, and installs into $work/bin.
from() {
  BAWS_RELEASE_BASE=$(native "$work/$1")
  export BAWS_RELEASE_BASE
}
# nothing_left WHAT: the directory to install into holds baws.exe at most.
nothing_left() {
  left=$(find "$work/bin" -mindepth 1 ! -name baws.exe 2>/dev/null | head -n 1)
  [ -z "$left" ] || fail "$1: something is left in the directory: $left"
}
BAWS_REPOSITORY=someone/somewhere
export BAWS_REPOSITORY

release good
from good
run -Version "$version"
[ "$status" -eq 0 ] || fail "a good install: status $status:" "$(cat "$work/out" "$work/err")"
cmp -s "$work/bin/baws.exe" "$work/good/$version/$asset" || fail "a good install: baws.exe is not the file of the release"
nothing_left "a good install"
grep -q -F "installed: $(native "$work/bin")\\baws.exe" "$work/out" || fail "a good install: it does not say where baws.exe is:" "$(cat "$work/out")"
grep -q -F "SHA-256:   $good  (as SHA256SUMS of $version lists it for $asset)" "$work/out" || fail "a good install: it does not say the SHA-256:" "$(cat "$work/out")"
grep -q -F -e "--repo someone/somewhere --signer-workflow someone/somewhere/.github/workflows/release-crt.yml --source-ref refs/tags/$version --deny-self-hosted-runners" "$work/out" ||
  fail "a good install: the gh attestation verify command is not the one the release workflow answers:" "$(cat "$work/out")"
grep -q '^    gh attestation verify .*baws\.exe' "$work/out" || fail "a good install: the command does not name the installed file"
grep -q -F 'BAWS_RELEASE_BASE IS SET' "$work/err" || fail "a good install: it does not say that BAWS_RELEASE_BASE is set"
grep -q -F 'is not on your PATH' "$work/out" || fail "a good install: it does not say that the directory is not on the PATH"
say "a good install: baws.exe is the file of the release, with its SHA-256 and the gh attestation verify command"
if [ -n "$baws" ]; then
  "$work/bin/baws.exe" version | tr -d '\r' >"$work/version"
  grep -q '^baws [0-9]' "$work/version" || fail "the installed baws.exe does not say its version:" "$(cat "$work/version")"
  # The line it prints is the one of the header, for its own version.
  own=$(sed -n 's/^baws \([0-9][0-9A-Za-z.-]*\)$/v\1/p' "$work/version")
  grep -q -x -F "    $(printf '%s\n' "$line" | sed "s/$tag/$own/g")" "$work/version" || fail "the installed baws.exe does not print the line of this script for $own:" "$(cat "$work/version")"
  say "the installed baws.exe runs: $(sed -n 1p "$work/version")"
fi

# What is there stays as it was through every refusal that follows.
cp "$work/bin/baws.exe" "$work/before"
# refused NAME TEXT WHAT: the release NAME is refused with status 1 and TEXT, and nothing changed.
refused() {
  from "$1"
  run -Version "$version"
  expect 1 "$2" "$3"
  grep -q -F 'nothing was installed' "$work/err" || fail "$3: it does not say that nothing was installed"
  cmp -s "$work/bin/baws.exe" "$work/before" || fail "$3: the baws.exe that was there is not as it was"
  nothing_left "$3"
}
release other
printf 'another program\n' >"$work/other/$version/$asset"
refused other "is not the file that was expected" "a program that is another than SHA256SUMS lists"
release unnamed
grep -v -F "$asset" "$work/unnamed/$version/SHA256SUMS" >"$work/sums" && cp "$work/sums" "$work/unnamed/$version/SHA256SUMS"
refused unnamed "has no line for $asset" "SHA256SUMS without a line for it, as a release without a baws for Windows has"
grep -q -F 'Releases before 1.1.0 carry no baws.' "$work/err" || fail "SHA256SUMS without a line for it: it does not say that releases before 1.1.0 carry no baws"
release twice
echo "$good *$asset" >>"$work/twice/$version/SHA256SUMS"
refused twice "has more than one line for $asset" "SHA256SUMS with two lines for it"
release nosum
echo "ABCDEF  $asset" >"$work/nosum/$version/SHA256SUMS"
refused nosum "is no SHA-256" "SHA256SUMS with a line that is no SHA-256"
release gone
rm "$work/gone/$version/$asset"
refused gone "has no file $asset" "a release without the program"
release nosums
rm "$work/nosums/$version/SHA256SUMS"
refused nosums "has no file SHA256SUMS" "a release without SHA256SUMS"
# A refused run makes no directory: the program is fetched and held to its sum elsewhere.
BAWS_INSTALL_DIR=$(native "$work/not/made")
for name in other unnamed gone nosums; do
  from "$name"
  run -Version "$version"
  [ "$status" -eq 1 ] || fail "the release '$name', into a directory that is not there: status $status, not 1"
  [ ! -e "$work/not" ] || fail "the release '$name' was refused, and the directory to install into was made"
done
say "a refused run makes no directory to install into"
# And a good one makes it.
from good
run -Version "$version"
[ "$status" -eq 0 ] || fail "a good install into a directory that is not there: status $status:" "$(cat "$work/out" "$work/err")"
cmp -s "$work/not/made/baws.exe" "$work/good/$version/$asset" || fail "a good install into a directory that is not there: baws.exe is not the file of the release"
[ -z "$(find "$work/not/made" -mindepth 1 ! -name baws.exe | head -n 1)" ] || fail "a good install into a directory that is not there left something beside baws.exe"
BAWS_INSTALL_DIR=$(native "$work/bin")

# A good install over what is there replaces it.
printf 'an older baws\n' >"$work/bin/baws.exe"
from good
run -Version "$version"
[ "$status" -eq 0 ] || fail "an install over a baws.exe that is there: status $status:" "$(cat "$work/out" "$work/err")"
cmp -s "$work/bin/baws.exe" "$work/good/$version/$asset" || fail "an install over a baws.exe that is there did not replace it"
nothing_left "an install over a baws.exe that is there"
say "a baws.exe that is there is replaced by a good install, and left as it was by each refusal"

# The test variable takes a directory of this machine and no address: nothing in the
# environment sends an install to another host.
cp "$work/bin/baws.exe" "$work/before"
for base in 'releases\here' 'https://example.invalid/releases' 'http://example.invalid/releases' "file://$work/good" "$(native "$work/absent")"; do
  BAWS_RELEASE_BASE=$base
  export BAWS_RELEASE_BASE
  run -Version "$version"
  expect 2 "takes a directory of this machine by its full path, and no address" "the BAWS_RELEASE_BASE '$base'"
  cmp -s "$work/bin/baws.exe" "$work/before" || fail "the BAWS_RELEASE_BASE '$base': the baws.exe that was there is not as it was"
done
echo "check-install-baws-ps1.sh: ok"
