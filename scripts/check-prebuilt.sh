#!/bin/sh
# Checks the archive of the CRT that scripts/package-crt.sh made for this machine, and the
# installer that takes it: `scripts/install-crt.sh --prebuilt`.
#
#   scripts/package-crt.sh v2.2.0 OUT
#   scripts/check-prebuilt.sh OUT v2.2.0                # the installer, into scratch directories
#   scripts/check-prebuilt.sh --install OUT v2.2.0      # and the archive under /usr/local, for real
#   scripts/check-prebuilt.sh --install OUT v2.2.0 github:OWNER/NAME COMMIT
#   scripts/check-prebuilt.sh --baws PROGRAM [--install] OUT v2.2.0 [...]
#
# With --baws PROGRAM the same is asked of `baws crt install`, `baws crt verify` and `baws crt
# remove` (baws/crt.blood), which are this installer's --prebuilt, --provenance and --remove
# in a program: every attempt below is made with PROGRAM in place of the script, and has to
# end with the same status and the same words. What only the script has is then left out,
# and said: an install from a build of this machine (CRT_PREFIX), the script on the standard
# input of sh, and what scripts/build-crt.sh does with a directory. `baws` reads the tar
# itself, and reads the one format scripts/package-crt.sh writes, ustar; the script holds
# an archive to ending where the entries tar lists end, which the headers of another format
# (a long name of GNU tar, a pax header) do not let it tell. So the archives this check
# packs are written in that format for both, where the tar of the system has another of
# its own by default.
#
# Without --install nothing outside a temporary directory is touched: every install goes
# into a directory of its own (CRT_INSTALL_ROOT), or with --vendor into a scratch copy of
# what the installer reads of this checkout, never into its aws/crt/vendor. That is the
# whole of the installer's checking:
#
#   - what it has to refuse, and that it then leaves nothing: an archive that was changed,
#     sums that were changed, a sum given with --sha256 that is another; an archive with a
#     file outside its directory, with an absolute name, with a name through "..", with a
#     symbolic link, a hard link, a pipe or a directory with modes of its own in it; one that
#     unpacks to too much or to too many files; one that is not the one gzip member and the
#     one tar a release packs: a checksum that does not hold, bytes behind the stream, a tar
#     cut in two members, a second member with an entry of its own, a tar without its end
#     or with half of it, an entry or other bytes behind its end (and, for baws, a member
#     that holds nothing in front); a manifest or sums whose lines end as Windows ends
#     them; one whose manifest does not list a file,
#     lists another SHA-256 for one, or has a name with a blank; one without the libraries;
#     one that says it is of another version; one that needs a newer system; a directory without an archive; a
#     version that is none;
#   - provenance: `gh` is played by a script here, so what is checked is what this installer
#     asks it and does with its answer, not GitHub. A gh that is not there (also where a
#     real one is installed), one that is not logged in, one that finds nothing, one that
#     could not ask (it has not verified, and GitHub is not said to have no proof), one that
#     verifies; and that the last line says in capitals when nothing was checked;
#   - --vendor: aws/crt/vendor of the copy becomes what the archive holds and nothing else,
#     over what was there; a directory with a build of the machine in it, an archive of
#     other pins or of other patches than the checkout's, a vendor directory that is a
#     symbolic link, and the script on the standard input of sh are refused; and
#     scripts/build-crt.sh clears a directory for its build only when it holds the manifest of
#     an archive and no build;
#   - what a good install leaves: the bytes of the archive, file for file, as 0755
#     directories and 0644 files whatever the umask and the modes in the archive; nothing of
#     an interrupted install beside it, and nothing where a link left beside it points; the
#     line that says whose it is, and the warning where others than root can write the
#     directory it is in; sudo is asked for when a place or the directory it is in is not
#     yours to write, and only then (played by a script, and not tried as root); and --remove
#     takes it all away;
#   - the script read from the standard input of sh, in a directory with a program called
#     `sh` in it, which nothing may run.
#
# On Windows the installer has --vendor and nothing else, so every attempt above is made
# with it, the last two points do not exist, and that anything else is refused is checked.
#
# With --install, which is not for Windows, the archive is then installed for real, in the
# place Blood reads: /usr/local/include/blood-aws-crt and /usr/local/lib/blood-aws-crt
# (through sudo when that is not yours to write, as the installer does it). THE CRT THAT IS
# INSTALLED THERE IS REPLACED for the time of the check: scripts/check-consumer.sh, with the
# arguments that follow the version, builds and runs a program outside the workspace on the
# archive. Afterwards what was installed before is put back, or, if nothing was, the archive
# is removed again. CI passes --install.
set -eu

usage() {
  echo "usage: check-prebuilt.sh [--baws PROGRAM] [--install] DIR VERSION [REPOSITORY COMMIT|TAG]" >&2
  exit 2
}
real=no
baws=''
while [ "$#" -gt 0 ]; do
  case $1 in
    --install) real=yes ;;
    --baws)
      [ "$#" -ge 2 ] || usage
      baws=$2
      shift
      ;;
    *) break ;;
  esac
  shift
done
case $# in
  2 | 4) ;;
  *) usage ;;
esac
dir=$(CDPATH='' cd -- "$1" && pwd -P)
version=$2
shift 2

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
install=$ROOT/scripts/install-crt.sh
# What is asked, and how each thing is asked of it: the script, or with --baws the program.
# $prebuilt, $provenance and $remove are words of a command, and are written without quotes.
if [ -n "$baws" ]; then
  [ -f "$baws" ] || { echo "check-prebuilt.sh: --baws: no such program: $baws" >&2; exit 2; }
  tool=$(CDPATH='' cd -- "$(dirname -- "$baws")" && pwd -P)/${baws##*/}
  prebuilt='crt install'
  provenance='crt verify'
  remove='crt remove'
  named=baws
  only_vendor='on Windows only crt install --version vX.Y.Z --vendor exists'
else
  tool=$install
  prebuilt=--prebuilt
  provenance=--provenance
  remove=--remove
  named='install-crt.sh'
  only_vendor='on Windows only --prebuilt --version vX.Y.Z --vendor exists'
fi

case "$(uname -s) $(uname -m)" in
  "Linux x86_64") platform=linux-x86_64 ;;
  "Linux aarch64" | "Linux arm64") platform=linux-arm64 ;;
  "Darwin arm64") platform=macos-arm64 ;;
  MINGW*" x86_64" | MSYS*" x86_64" | CYGWIN*" x86_64") platform=windows-x86_64 ;;
  *) echo "check-prebuilt.sh: no archive is made for $(uname -s) $(uname -m)" >&2; exit 1 ;;
esac
case $platform in
  windows-*) on_windows=yes ext=lib probe=aws-c-auth.lib ;;
  *) on_windows=no ext=a probe=libaws-c-auth.a ;;
esac
base=blood-aws-crt-$version-$platform
archive=$base.tar.gz
if [ "$real" = yes ] && [ "$on_windows" = yes ]; then
  echo "check-prebuilt.sh: --install is not for Windows: nothing is installed outside a clone there" >&2
  exit 2
fi
if [ ! -f "$dir/$archive" ] || [ ! -f "$dir/SHA256SUMS" ]; then
  echo "check-prebuilt.sh: $dir holds no $archive with its SHA256SUMS: run scripts/package-crt.sh $version $dir" >&2
  exit 1
fi

sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
say() { printf '== %s\n' "$*"; }
fail() {
  printf 'check-prebuilt.sh: %s\n' "$@" >&2
  exit 1
}

work=$(mktemp -d "${TMPDIR:-/tmp}/crt-check.XXXXXX")
# What --install has to put back when this ends, however it ends: see the end of this file.
replaced=no
restore() { :; }

# Until --install says otherwise (17), nothing here installs under /usr/local: every install
# goes into a directory of this check. crt_state says what is under /usr/local of a CRT,
# name by name with sizes and times, and unchanged ends this check at once when that is no
# longer what it was at the start: an attempt that forgot its CRT_INSTALL_ROOT, run as
# root, would otherwise have replaced the CRT of this machine without a word.
crt_state() {
  # shellcheck disable=SC2012
  { ls -lnR /usr/local/include/blood-aws-crt /usr/local/lib/blood-aws-crt 2>&1 || :; } | cksum
}
crt_before=$(crt_state)
guarded=yes
unchanged() {
  if [ "$guarded" = yes ] && [ "$(crt_state)" != "$crt_before" ]; then
    echo "check-prebuilt.sh: /usr/local/include/blood-aws-crt or /usr/local/lib/blood-aws-crt CHANGED during a part of this check that installs nothing there: the CRT of this machine may have been replaced${1:+ (seen after: $1)}. Install yours again: scripts/install-crt.sh" >&2
    return 1
  fi
}
finish() {
  status=$?
  restore
  # (One check takes the right to write from directories it made.)
  chmod -R u+w "$work" 2>/dev/null || :
  rm -rf "$work"
  unchanged "the end of the check" || status=1
  exit "$status"
}
trap finish EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM
echo 0 >"$work/count"

# run COMMAND...: its status in $got, all it says in $work/out.
run() {
  set +e
  "$@" >"$work/out" 2>&1
  got=$?
  set -e
  unchanged "$*" || exit 1
}

# expect STATUS TEXT WHAT: the last run ended with STATUS and said TEXT.
expect() {
  if [ "$got" -ne "$1" ] || ! grep -q -e "$2" "$work/out"; then
    echo "check-prebuilt.sh: $3: expected status $1 and '$2', got status $got and:" >&2
    cat "$work/out" >&2
    exit 1
  fi
  say "$3: status $got, \"$(grep -e "$2" "$work/out" | head -n 1 | sed "s/^$named: //; s/^== //" | cut -c1-110)\""
}

# next_root: a directory that is not there yet, in $root, for one install.
next_root() {
  # Counted in a file: some attempts run in a subshell, with a PATH of their own.
  count=$(($(cat "$work/count") + 1))
  echo "$count" >"$work/count"
  root=$work/root-$count
}

# For --vendor: what the installer reads of a checkout, in a copy, with the installer in it.
clone=$work/clone
vendor=$clone/aws/crt/vendor
mkdir -p "$clone/scripts" "$clone/aws/crt"
cp "$install" "$ROOT/scripts/build-crt.sh" "$clone/scripts/"
cp "$ROOT/aws/crt/shim.c" "$clone/aws/crt/"
cp -R "$ROOT/aws/crt/patches" "$clone/aws/crt/patches"
# into_clone ARGUMENTS...: the installer of the copy, with --prebuilt --vendor; with --baws
# the program, told where the copy is.
into_clone() {
  if [ -n "$baws" ]; then
    run "$tool" crt install --vendor --project "$clone" "$@"
  else
    run "$clone/scripts/install-crt.sh" --prebuilt --vendor "$@"
  fi
}

# attempt STATUS TEXT WHAT -- ARGUMENTS...: the installer, into a root of its own or, on
# Windows, into the copy of the checkout, ends with STATUS and says TEXT. With a status
# other than 0 it has installed nothing.
attempt() {
  status=$1 text=$2 what=$3
  shift 4
  if [ "$on_windows" = yes ]; then
    root=$vendor
    into_clone "$@"
  else
    next_root
    # shellcheck disable=SC2086
    run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt "$@"
  fi
  expect "$status" "$text" "$what"
  if [ "$status" -ne 0 ] && [ -e "$root" ]; then
    echo "check-prebuilt.sh: $what: it was refused, and yet something was installed:" >&2
    find "$root" | head -n 20 >&2
    exit 1
  fi
  rm -rf "$vendor"
}

# sums DIRECTORY: its SHA256SUMS, written again for the archive that is in it.
sums() {
  for file in "$1"/blood-aws-crt-*.tar.gz; do
    printf '%s  %s\n' "$(sha256 "$file")" "${file##*/}"
  done >"$1/SHA256SUMS"
}

# Every tar here reads and writes its standard input and output: GNU tar takes a name with
# a colon in it, as a path of Windows has, for a file on another machine.

# repacked NAME: a directory $work/NAME with the archive unpacked in $work/NAME.tree, for a
# test to change before it calls pack NAME.
repacked() {
  mkdir "$work/$1" "$work/$1.tree"
  gzip -dc <"$dir/$archive" | (cd "$work/$1.tree" && tar -xf -)
}
# pack NAME [ARCHIVE]: files, links and pipes only, as the real archive has no entry for a
# directory; then, with modes and all, what $work/NAME.more lists (a name on each line, each
# added as it is written, without what is in it).
pack() {
  (
    cd "$work/$1.tree"
    find . ! -type d | sed 's|^\./||' | LC_ALL=C sort >"$work/$1.list"
    if [ -f "$work/$1.more" ]; then cat "$work/$1.more" >>"$work/$1.list"; fi
    # shellcheck disable=SC2086
    if tar --version 2>/dev/null | grep -q 'GNU tar'; then
      tar -cf - $format -P --no-recursion -T "$work/$1.list"
    else
      tar -cf - $format -P -n -T "$work/$1.list"
    fi
  ) | gzip >"$work/$1/${2:-$archive}"
  sums "$work/$1"
}
# The format the archives of this check are packed in: the one a release is packed in, as
# scripts/package-crt.sh names it to each tar. Both installers hold an archive to it.
if tar --version 2>/dev/null | grep -q 'GNU tar'; then format=--format=ustar; else format='--format ustar'; fi
# kind NAME LETTER: the archive $work/NAME has an entry of that kind (as tar -tv begins its
# line). Where this system could not make one, there is nothing to try.
kind() {
  gzip -dc <"$work/$1/$archive" | tar -tvf - 2>/dev/null | cut -c1 | grep -q -x "$2"
}
# manifest NAME: writes the manifest of $work/NAME.tree again, for the files that are there.
relist() {
  (
    cd "$work/$1.tree/$base"
    grep -v '^file: ' MANIFEST.txt >"$work/manifest"
    find include lib licenses -type f | LC_ALL=C sort | while IFS= read -r file; do
      echo "file: $(sha256 "$file")  $file"
    done >>"$work/manifest"
    cp "$work/manifest" MANIFEST.txt
  )
}

good=$(sha256 "$dir/$archive")

# 1. The archive is not the one the sums are of.
mkdir "$work/changed"
cp "$dir/SHA256SUMS" "$work/changed/"
{ cat "$dir/$archive"; printf 'x'; } >"$work/changed/$archive"
attempt 1 "is not the file that was expected" "an archive that was changed" -- --version "$version" --from "$work/changed" --attestation skip

# 2. The sums are not those of the archive.
mkdir "$work/sums"
cp "$dir/$archive" "$work/sums/"
printf '%064d  %s\n' 0 "$archive" >"$work/sums/SHA256SUMS"
attempt 1 "is not the file that was expected" "sums that were changed" -- --version "$version" --from "$work/sums" --attestation skip

# 3. The sum the caller gives is another; and the right one needs no SHA256SUMS.
mkdir "$work/alone"
cp "$dir/$archive" "$work/alone/"
attempt 1 "the SHA-256 given with --sha256" "a sum given with --sha256 that is another" -- --version "$version" --from "$work/alone" --attestation skip --sha256 "$(printf '%064d' 1)"
attempt 0 "the SHA-256 given with --sha256" "the right sum given with --sha256, and no SHA256SUMS" -- --version "$version" --from "$work/alone" --attestation skip --sha256 "$good"

# 4. Names that lead out of the archive's directory. The sums are right each time.
repacked outside
echo x >"$work/outside.tree/beside"
pack outside
attempt 1 "holds files outside" "an archive with a file outside its directory" -- --version "$version" --from "$work/outside" --attestation skip
repacked dotdot
echo x >"$work/dotdot.file"
echo "$base/../../dotdot.file" >"$work/dotdot.more"
pack dotdot
if gzip -dc <"$work/dotdot/$archive" | tar -tf - 2>/dev/null | grep -q -x -F "$base/../../dotdot.file"; then
  attempt 1 "holds files outside" "an archive with a name through .." -- --version "$version" --from "$work/dotdot" --attestation skip
else
  say "an archive with a name through ..: not tried, this tar writes no such name"
fi
repacked absolute
echo x >"$work/absolute.file"
echo "$work/absolute.file" >"$work/absolute.more"
pack absolute
if gzip -dc <"$work/absolute/$archive" | tar -tf - 2>/dev/null | grep -q '^/'; then
  attempt 1 "holds files outside" "an archive with an absolute name" -- --version "$version" --from "$work/absolute" --attestation skip
else
  say "an archive with an absolute name: not tried, this tar writes no such name"
fi

# 5. What is not a plain file.
repacked link
# (To nowhere: where a link cannot be made, Git Bash copies what it points to instead.)
ln -s nowhere "$work/link.tree/$base/include/elsewhere" 2>/dev/null || :
pack link
if kind link l; then
  attempt 1 "is not a plain file" "an archive with a symbolic link in it" -- --version "$version" --from "$work/link" --attestation skip
else
  say "an archive with a symbolic link in it: not tried, this system makes none here"
fi
repacked hard
ln "$work/hard.tree/$base/lib/$probe" "$work/hard.tree/$base/lib/zz-again.$ext" 2>/dev/null || :
pack hard
if kind hard h; then
  attempt 1 "is not a plain file" "an archive with a hard link in it" -- --version "$version" --from "$work/hard" --attestation skip
else
  say "an archive with a hard link in it: not tried, this system or its tar makes none here"
fi
repacked pipe
mkfifo "$work/pipe.tree/$base/include/pipe" 2>/dev/null || :
pack pipe
if kind pipe p; then
  attempt 1 "is not a plain file" "an archive with a pipe in it" -- --version "$version" --from "$work/pipe" --attestation skip
else
  say "an archive with a pipe in it: not tried, this system makes none here"
fi
repacked setuid
chmod 6777 "$work/setuid.tree/$base/include" 2>/dev/null || :
echo "$base/include" >"$work/setuid.more"
pack setuid
if kind setuid d; then
  attempt 1 "is not a plain file" "an archive with a directory that has modes of its own (6777)" -- --version "$version" --from "$work/setuid" --attestation skip
else
  say "an archive with a directory in it: not tried, this tar writes none"
fi

# 6. More than a release holds: too many files, and too many bytes once unpacked.
repacked many
mkdir "$work/many.tree/$base/include/many"
(
  cd "$work/many.tree/$base/include/many"
  n=0
  while [ "$n" -lt 2100 ]; do
    : >"h$n.h"
    n=$((n + 1))
  done
)
relist many
pack many
attempt 1 "more than 2000" "an archive with 2100 more files" -- --version "$version" --from "$work/many" --attestation skip
repacked big
dd if=/dev/zero of="$work/big.tree/$base/include/zeros.h" bs=1048576 count=201 2>/dev/null
relist big
pack big
attempt 1 "unpacks to more than" "an archive that unpacks to more than 200 MiB" -- --version "$version" --from "$work/big" --attestation skip
rm -rf "$work/big.tree" "$work/big"

# 6b. Not what scripts/package-crt.sh writes: one gzip member, of one tar that ends where tar
# stops reading. Each of these holds a good archive and something tar and gzip pass over
# without a word; the sums are right each time.
gzip -dc <"$dir/$archive" >"$work/good.tar"
tar_size=$(wc -c <"$work/good.tar" | tr -d ' ')
# Where its entries end: behind the last byte that is not zero, at the next block of 512.
# What ends an archive, and fills its last record, is less than the 20480 bytes looked at.
kept=$(tail -c 20480 "$work/good.tar" | od -An -v -tx1 | tr -d ' \n' | sed 's/\(00\)*$//' | wc -c | tr -d ' ')
entries_end=$((tar_size - 20480 + (kept / 2 + 511) / 512 * 512))
if [ "$tar_size" -le 20480 ] || [ "$entries_end" -gt "$((tar_size - 1024))" ]; then fail "the archive does not end as a tar ends: $entries_end of $tar_size bytes are entries"; fi
# One more entry, as an archive of its own (with its end), and the bytes of its entry alone.
mkdir -p "$work/late.tree/$base/include"
echo 'int late;' >"$work/late.tree/$base/include/late.h"
# shellcheck disable=SC2086
(cd "$work/late.tree" && tar -cf - $format "$base/include/late.h") >"$work/late.tar"
# malformed NAME WHAT: the archive on the standard input, in a directory of its own with
# sums that are right, is refused as no gzipped tar archive.
malformed() {
  mkdir "$work/$1"
  cat >"$work/$1/$archive"
  sums "$work/$1"
  attempt 1 "$archive is not a gzipped tar archive" "$2" -- --version "$version" --from "$work/$1" --attestation skip
}
packed_size=$(wc -c <"$dir/$archive" | tr -d ' ')
{
  head -c "$((packed_size - 8))" "$dir/$archive"
  printf 'XXXX'
  tail -c 4 "$dir/$archive"
} | malformed gz-crc "an archive whose checksum does not hold"
{
  cat "$dir/$archive"
  printf 'TRAILING BYTES'
} | malformed gz-trailing "an archive with bytes behind the gzip stream"
{
  head -c 1024 "$work/good.tar" | gzip
  tail -c "+1025" "$work/good.tar" | gzip
} | malformed gz-two "a good tar cut into two gzip members"
{
  cat "$dir/$archive"
  gzip <"$work/late.tar"
} | malformed gz-second "an archive with a second gzip member that holds an entry of its own"
head -c "$entries_end" "$work/good.tar" | gzip | malformed tar-no-end "a tar without the blocks that end it"
{
  head -c "$entries_end" "$work/good.tar"
  head -c 512 /dev/zero
} | gzip | malformed tar-half-end "a tar with one of the two blocks that end it"
cat "$work/good.tar" "$work/late.tar" | gzip | malformed tar-after-end "a tar with an entry behind its end"
{
  cat "$work/good.tar"
  head -c 512 /dev/zero | tr '\000' 'A'
} | gzip | malformed tar-garbage "a tar with other bytes behind its end"
if [ -n "$baws" ]; then
  # A member that holds nothing adds no byte to what is read: the script cannot tell it
  # apart (its header says so), and baws, which counts the members, refuses it.
  {
    printf '' | gzip
    cat "$dir/$archive"
  } | malformed gz-empty-first "an archive behind a gzip member that holds nothing"
fi
rm -rf "$work/good.tar" "$work/late.tar" "$work/late.tree"
say "an archive that is not one gzip member of one tar that ends where tar stops reading is refused"

# 6c. Lines that end as Windows ends them: no value of such a manifest is read, and such
# sums name no archive.
# The script on Windows is left out: the tools of Git for Windows read such lines as if they
# ended as Unix ends them, so it takes both. baws reads the bytes itself, and refuses there too.
if [ "$on_windows" = yes ] && [ -z "$baws" ]; then
  say "lines that end as Windows ends them: not tried, the tools this script reads with take them here"
else
cr=$(printf '\r')
repacked crlf
sed "s/\$/$cr/" "$work/crlf.tree/$base/MANIFEST.txt" >"$work/manifest"
cp "$work/manifest" "$work/crlf.tree/$base/MANIFEST.txt"
pack crlf
attempt 1 "has a manifest this" "an archive whose manifest ends its lines as Windows does" -- --version "$version" --from "$work/crlf" --attestation skip
mkdir "$work/crlf-sums"
cp "$dir/$archive" "$work/crlf-sums/$archive"
printf '%s  %s\r\n' "$good" "$archive" >"$work/crlf-sums/SHA256SUMS"
attempt 3 "there is no archive for this system" "sums that end their lines as Windows does" -- --version "$version" --from "$work/crlf-sums" --attestation skip
fi

# 7. The manifest: a file it does not list, one it lists with another sum, a name with a blank.
repacked unlisted
echo 'int planted;' >"$work/unlisted.tree/$base/include/planted.h"
pack unlisted
attempt 1 "does not hold what its manifest lists" "an archive with a file its manifest does not list" -- --version "$version" --from "$work/unlisted" --attestation skip
repacked edited
echo '/* changed */' >>"$work/edited.tree/$base/include/aws/common/common.h"
pack edited
attempt 1 "does not hold what its manifest lists" "an archive with a header that was changed" -- --version "$version" --from "$work/edited" --attestation skip
repacked program
echo x >"$work/program.tree/$base/run-me"
pack program
attempt 1 "no header, no library" "an archive with a file beside include, lib and licenses" -- --version "$version" --from "$work/program" --attestation skip
repacked blank
echo x >"$work/blank.tree/$base/include/a b.h"
relist blank
pack blank
attempt 1 "holds a name with more than" "an archive with a blank in a name" -- --version "$version" --from "$work/blank" --attestation skip
# Headers and licences, each as its manifest lists it, and no library.
repacked bare
rm "$work/bare.tree/$base"/lib/*."$ext"
relist bare
pack bare
attempt 1 "holds no lib/$probe" "an archive without the libraries" -- --version "$version" --from "$work/bare" --attestation skip
grep -q 'nothing was installed' "$work/out" || fail "an archive without the libraries: it does not say that nothing was installed"

# 8. The archive of one version under the name of another, and versions that are none.
repacked renamed
mv "$work/renamed.tree/$base" "$work/renamed.tree/blood-aws-crt-v999.0.0-$platform"
(
  cd "$work/renamed.tree"
  # shellcheck disable=SC2086
  find . ! -type d | sed 's|^\./||' | LC_ALL=C sort | tar -cf - $format -T -
) | gzip >"$work/renamed/blood-aws-crt-v999.0.0-$platform.tar.gz"
sums "$work/renamed"
attempt 1 "says it is of $version, not of v999.0.0" "an archive that is of another version" -- --version v999.0.0 --from "$work/renamed" --attestation skip
for bad in v9.. v9 9.0.0 v1.2.3.4 v1.2.x v2.2.0-; do
  attempt 2 "is not a version" "the version $bad" -- --version "$bad" --from "$dir" --attestation skip
done
attempt 2 "holds more than letters" "the version v1.2.3/.." -- --version "v1.2.3/.." --from "$dir" --attestation skip

# 9. Built for a newer system than this one.
case $platform in
  linux-* | macos-*)
    repacked newer
    sed -e 's/^glibc-min: .*/glibc-min: 999.0/' -e 's/^macos-min: .*/macos-min: 999.0/' \
      "$work/newer.tree/$base/MANIFEST.txt" >"$work/manifest"
    cp "$work/manifest" "$work/newer.tree/$base/MANIFEST.txt"
    pack newer
    attempt 3 "999.0 or newer" "an archive that needs a newer system" -- --version "$version" --from "$work/newer" --attestation skip
    ;;
esac

# 10. Nothing to take: no sums, and sums that name no archive for this system.
mkdir "$work/empty"
attempt 3 "has no SHA256SUMS: it carries no archives" "a directory with no archives" -- --version "$version" --from "$work/empty" --attestation skip
mkdir "$work/other"
echo "$good  blood-aws-crt-$version-plan9-mips.tar.gz" >"$work/other/SHA256SUMS"
attempt 3 "there is no archive for this system" "sums that name no archive for this system" -- --version "$version" --from "$work/other" --attestation skip

# 11. Provenance. Each `gh` below is a script that answers as said and writes down what it
# was asked (for baws on Windows, the same as a program: see below). Its fourth argument is
# what it says of an attestation, where that is to be more than the words of a play: letters
# and spaces.
gh_that() {
  answer=${4:-the answer of a gh that is played}
  mkdir -p "$work/gh-$1"
  {
    echo '#!/bin/sh'
    echo "echo \"\$*\" >>'$work/gh-$1/asked'"
    echo "case \$1 in"
    echo "  auth) echo 'You are not logged into any GitHub hosts, says a gh that is played' >&2; exit $2 ;;"
    echo "  attestation) echo '$answer'; exit $3 ;;"
    echo "esac"
  } >"$work/gh-$1/gh"
  chmod +x "$work/gh-$1/gh"
  # On Windows baws starts the file it finds on the PATH itself, gh.exe or gh.com, as
  # Windows would: a script for sh is no program there, and the gh of the machine would be
  # asked in place of the one that is played (it is not logged in on a runner, so half of
  # what follows passed by chance and the rest could not). So there the same gh is also a
  # program, compiled here; its lines end as a program of Windows ends them.
  if [ "$on_windows" = yes ] && [ -n "$baws" ]; then
    {
      echo '#include <stdio.h>'
      echo '#include <string.h>'
      echo 'int main(int argc, char **argv) {'
      echo "  FILE *asked = fopen(\"$(cygpath -m "$work/gh-$1/asked")\", \"ab\");"
      echo '  if (asked == NULL) return 97;'
      echo '  for (int i = 1; i < argc; i++) fprintf(asked, "%s%s", i > 1 ? " " : "", argv[i]);'
      echo '  fputc(10, asked);'
      echo '  fclose(asked);'
      echo '  if (argc > 1 && strcmp(argv[1], "auth") == 0) {'
      echo '    fputs("You are not logged into any GitHub hosts, says a gh that is played", stderr);'
      echo '    fputc(10, stderr);'
      echo "    return $2;"
      echo '  }'
      echo '  if (argc > 1 && strcmp(argv[1], "attestation") == 0) {'
      echo "    puts(\"$answer\");"
      echo "    return $3;"
      echo '  }'
      echo '  return 0;'
      echo '}'
    } >"$work/gh-$1/gh.c"
    # The compiler Blood itself needs on Windows, with its linker or with Visual Studio's.
    "${CC:-clang}" -fuse-ld=lld -o "$work/gh-$1/gh.exe" "$work/gh-$1/gh.c" >"$work/gh-$1/cc.log" 2>&1 ||
      "${CC:-clang}" -o "$work/gh-$1/gh.exe" "$work/gh-$1/gh.c" >>"$work/gh-$1/cc.log" 2>&1 ||
      fail "the gh that is played could not be compiled for baws on Windows:" "$(cat "$work/gh-$1/cc.log")"
    # It answers as the script does, or what follows would say nothing about baws.
    : >"$work/gh-$1/asked"
    status=0
    "$work/gh-$1/gh.exe" auth status >"$work/gh-$1/tried" 2>&1 || status=$?
    if [ "$status" -ne "$2" ] || ! grep -q 'says a gh that is played' "$work/gh-$1/tried" || ! grep -q -x 'auth status' "$work/gh-$1/asked"; then
      fail "the gh that is played, compiled for Windows, does not answer as its script does (status $status):" "$(cat "$work/gh-$1/tried")"
    fi
    : >"$work/gh-$1/asked"
  fi
}
# last WHAT: the last line of the last run is the notice in capitals.
last() {
  case "$(tail -n 1 "$work/out")" in
    "BUILD PROVENANCE: NOT CHECKED ("*) ;;
    *)
      echo "check-prebuilt.sh: $1: the last line does not say BUILD PROVENANCE: NOT CHECKED:" >&2
      cat "$work/out" >&2
      exit 1
      ;;
  esac
  case "$(tail -n 1 "$work/out")" in
    *"To check it: "*) ;;
    *) fail "$1: the last line does not say how to check" ;;
  esac
}
gh_that out 1 1
# The one that finds no attestation says so as gh does; the one that is not logged in says
# something else, and so does one that could not ask at all.
gh_that no 0 1 'No attestations found for subject'
gh_that cannot 0 1 'error creating Sigstore verifier'
gh_that yes 0 0
commit=0123456789abcdef0123456789abcdef01234567
(
  PATH="$work/gh-out:$PATH"
  # Asked to require it, the installer asks gh at once: its answer is the refusal, and that it
  # is not logged in is said beside it.
  attempt 1 "gh auth status. fails too" "--attestation require, and a gh that is not logged in" -- --version "$version" --from "$dir" --attestation require
  attempt 0 "build provenance: NOT CHECKED" "the same gh, and nothing said about attestation" -- --version "$version" --from "$dir"
  last "a gh that is not logged in"
  grep -q 'gh auth status. fails, and says' "$work/out" && grep -q 'says a gh that is played' "$work/out" ||
    fail "a gh that is not logged in: what gh auth status said was not shown"
  attempt 1 "could not be verified as built by" "--source-digest, which makes the check required, and that gh" -- --version "$version" --from "$dir" --source-digest "$commit"
  if grep -q 'GitHub has no proof' "$work/out"; then fail "a gh that is not logged in and says nothing of attestations: and yet GitHub is said to have no proof"; fi
)
(
  PATH="$work/gh-no:$PATH"
  attempt 1 "GitHub has no proof" "a gh that finds no attestation" -- --version "$version" --from "$dir"
)
(
  # A gh that could not ask: the archive is not verified, the status is the same, and
  # nothing is said of what GitHub has.
  PATH="$work/gh-cannot:$PATH"
  attempt 1 "could not be verified as built by" "a gh that could not make its verifier" -- --version "$version" --from "$dir"
  grep -q 'error creating Sigstore verifier' "$work/out" || fail "a gh that could not make its verifier: what it said was not shown"
  if grep -q 'GitHub has no proof' "$work/out"; then fail "a gh that could not make its verifier: and yet GitHub is said to have no proof"; fi
  # shellcheck disable=SC2086
  run "$tool" $provenance "$dir/$archive" --version "$version"
  expect 1 "could not be verified as built by" "--provenance, with a gh that could not make its verifier"
)
(
  PATH="$work/gh-yes:$PATH"
  CRT_REPOSITORY=someone/somewhere
  export CRT_REPOSITORY
  attempt 0 "build provenance: built by" "a gh that verifies" -- --version "$version" --from "$dir" --attestation require
  if grep -q 'NOT CHECKED' "$work/out"; then fail "a gh that verifies: and yet it says NOT CHECKED"; fi
  attempt 0 "at commit $commit" "a gh that verifies, asked for the commit too" -- --version "$version" --from "$dir" --source-digest "$commit"
  # The same question, about any archive, without an install: what the release workflow asks.
  # shellcheck disable=SC2086
  run "$tool" $provenance "$dir/$archive" --version "$version" --source-digest "$commit"
  expect 0 "build provenance: built by" "--provenance, with that gh"
)
(
  PATH="$work/gh-no:$PATH"
  # shellcheck disable=SC2086
  run "$tool" $provenance "$dir/$archive" --version "$version"
  expect 1 "GitHub has no proof" "--provenance, with a gh that finds no attestation"
  if [ -n "$baws" ]; then
    # `crt verify` installs nothing, and ends with that the archive is not verified: no
    # word of an install, and none of an option that only an install has.
    [ "$(tail -n 1 "$work/out")" = "baws: not verified." ] || fail "crt verify, with a gh that finds no attestation: its last line is not 'baws: not verified.':" "$(cat "$work/out")"
    if grep -q -e 'installed' -e '--attestation' "$work/out"; then fail "crt verify, with a gh that finds no attestation, speaks of an install:" "$(cat "$work/out")"; fi
  else
    grep -q -x 'install-crt.sh: nothing was installed.' "$work/out" || fail "--provenance, with a gh that finds no attestation: it does not end as the script ends a refusal"
  fi
)
# What was asked: an install, an install with the commit, --provenance with the commit. All
# three in the same words but for the commit.
grep '^attestation verify' "$work/gh-yes/asked" >"$work/asked"
[ "$(wc -l <"$work/asked" | tr -d ' ')" -eq 3 ] || fail "gh was not asked three times: $(cat "$work/asked")"
for part in "--repo someone/somewhere" "--signer-workflow someone/somewhere/.github/workflows/release-crt.yml" \
  "--source-ref refs/tags/$version" "--deny-self-hosted-runners"; do
  [ "$(grep -c -e "$part" "$work/asked")" -eq 3 ] || fail "gh was not asked for '$part' each time:" "$(cat "$work/asked")"
done
[ "$(grep -c -e "--source-digest $commit" "$work/asked")" -eq 2 ] || fail "gh was not asked for the commit:" "$(cat "$work/asked")"
[ "$(sed -n 2p "$work/asked" | sed 's|^attestation verify [^ ]*||')" = "$(sed -n 3p "$work/asked" | sed 's|^attestation verify [^ ]*||')" ] ||
  fail "--provenance does not ask what an install asks:" "$(cat "$work/asked")"
say "gh was asked the same of an install and of --provenance:$(sed -n 3p "$work/asked" | sed 's|^attestation verify [^ ]*||')"

# No gh at all, also where a real one is installed: a PATH without it. On Windows gh has a
# directory of its own, which is left out; elsewhere it lies among the system's programs,
# so directories of links to all of them but gh take the place of those of PATH.
(
  if [ "$on_windows" = yes ]; then
    without=''
    old=$IFS
    IFS=:
    for place in $PATH; do
      if [ ! -e "$place/gh" ] && [ ! -e "$place/gh.exe" ]; then without=${without:+$without:}$place; fi
    done
    IFS=$old
  else
    # One directory of links for each directory of PATH, in its order: a program that
    # looks for the next one of its name behind itself still finds it.
    mkdir "$work/programs"
    without=''
    n=0
    old=$IFS
    IFS=:
    for place in $PATH; do
      [ -d "$place" ] || continue
      n=$((n + 1))
      mkdir "$work/programs/$n"
      ln -s "$place"/* "$work/programs/$n/" 2>/dev/null || :
      rm -f "$work/programs/$n/gh"
      without=${without:+$without:}$work/programs/$n
    done
    IFS=$old
  fi
  PATH=$without
  if command -v gh >/dev/null 2>&1; then
    say "no gh: not tried, gh could not be taken off PATH"
  else
    attempt 0 "NOT CHECKED: GitHub's CLI, gh, is not installed" "no gh on PATH, and nothing said about attestation" -- --version "$version" --from "$dir"
    last "no gh on PATH"
    attempt 1 "cannot be checked: GitHub's CLI, gh, is not installed" "no gh on PATH, and --attestation require" -- --version "$version" --from "$dir" --attestation require
  fi
)

# 12. --vendor: aws/crt/vendor of a checkout, here of the copy, becomes what the archive
# holds, over an older directory and what an interrupted run left beside it.
repacked good
tree=$work/good.tree/$base
# unpacked WHAT: the directory is the archive's, file for file, and nothing is beside it.
unpacked() {
  if ! diff -r "$tree" "$vendor" >"$work/diff" 2>&1; then
    echo "check-prebuilt.sh: $1: aws/crt/vendor is not what the archive holds:" >&2
    head -n 20 "$work/diff" >&2
    exit 1
  fi
  # shellcheck disable=SC2012
  [ "$(ls -A "$clone/aws/crt" | tr '\n' ' ')" = "patches shim.c vendor " ] ||
    fail "$1: something is left beside aws/crt/vendor:" "$(ls -A "$clone/aws/crt")"
}
mkdir -p "$vendor/include" "$clone/aws/crt/vendor.old.123"
echo stale >"$vendor/include/gone-in-this-version.h"
into_clone --version "$version" --from "$dir" --attestation skip
expect 0 "unpacked into" "--vendor, over an older directory and what an interrupted run left"
last "--vendor"
unpacked "--vendor"
if [ "$on_windows" = no ] &&
  [ -n "$(find "$vendor" \( -type d ! -perm 755 \) -o \( -type f ! -perm 644 \) | head -n 1)" ]; then
  fail "--vendor: not 0755 directories and 0644 files"
fi
say "--vendor: $(find "$vendor" -type f | wc -l | tr -d ' ') files, those of the archive, and none of the .built-NAME files of a build"
# What scripts/build-crt.sh built is not replaced, and stays as it was.
: >"$vendor/.built-aws-c-common"
into_clone --version "$version" --from "$dir" --attestation skip
expect 1 "holds a build of this machine" "--vendor, where a build of this machine is"
rm "$vendor/.built-aws-c-common"
unpacked "--vendor, where a build of this machine is"
rm -rf "$vendor"
# A checkout that pins another aws-c-common, one with a patch the archive was not built
# with, and one whose shim.c is another, which is no reason to refuse.
sed 's/^\(aws-c-common|[^|]*\)|[^|]*|/\1|v0.0.0|/' "$ROOT/scripts/build-crt.sh" >"$clone/scripts/build-crt.sh"
into_clone --version "$version" --from "$dir" --attestation skip
expect 1 "this checkout: aws-c-common v0.0.0 " "--vendor, in a checkout that pins another aws-c-common"
[ ! -e "$vendor" ] || fail "--vendor, in a checkout that pins another aws-c-common: it was refused, and yet something was unpacked"
cp "$ROOT/scripts/build-crt.sh" "$clone/scripts/build-crt.sh"
mkdir -p "$clone/aws/crt/patches/aws-c-common"
echo x >"$clone/aws/crt/patches/aws-c-common/another.patch"
into_clone --version "$version" --from "$dir" --attestation skip
expect 1 "was built with other patches" "--vendor, in a checkout with a patch the archive was not built with"
[ ! -e "$vendor" ] || fail "--vendor, in a checkout with another patch: it was refused, and yet something was unpacked"
rm -rf "$clone/aws/crt/patches"
cp -R "$ROOT/aws/crt/patches" "$clone/aws/crt/patches"
echo '/* changed */' >>"$clone/aws/crt/shim.c"
into_clone --version "$version" --from "$dir" --attestation skip
expect 0 "shim.c of this checkout is not the one of $version" "--vendor, in a checkout whose shim.c is another"
unpacked "--vendor, in a checkout whose shim.c is another"
rm -rf "$vendor"
cp "$ROOT/aws/crt/shim.c" "$clone/aws/crt/shim.c"
# A vendor directory that is a link, here to a build of this machine: the link is not
# replaced, and what it points to is not touched.
mkdir "$work/linked-to"
: >"$work/linked-to/.built-aws-c-common"
ln -s "$work/linked-to" "$vendor" 2>/dev/null || :
if [ -L "$vendor" ]; then
  into_clone --version "$version" --from "$dir" --attestation skip
  expect 1 "is a symbolic link" "--vendor, where aws/crt/vendor is a symbolic link"
  [ -L "$vendor" ] || fail "--vendor, where aws/crt/vendor is a symbolic link: it was refused, and yet the link was replaced"
  [ "$(ls -A "$work/linked-to")" = .built-aws-c-common ] ||
    fail "--vendor, where aws/crt/vendor is a symbolic link: what it points to was changed"
  rm "$vendor"
else
  rm -rf "$vendor"
  say "--vendor, where aws/crt/vendor is a symbolic link: not tried, this system makes none here"
fi
# scripts/build-crt.sh clears a directory for its build only when that holds the manifest of
# an archive and nothing it built itself. Both times it stops before it fetches anything.
if [ -n "$baws" ]; then
  say "scripts/build-crt.sh and a directory that holds a manifest: not tried, it is no matter of baws"
  say "--vendor, with the script on the standard input of sh: not tried, baws is no script"
  # baws installs nothing but an archive, so --vendor alone is an install without a version.
  run "$tool" crt install --vendor --project "$clone"
  expect 2 "version is needed" "--vendor, and no version in a clone, which pins none"
  run "$tool" crt install --vendor --project "$work" --version "$version" --from "$dir" --attestation skip
  expect 2 "is not a checkout of the repository" "--vendor, in a directory that is no clone"
else
  for kind_of in other both; do
    mkdir -p "$work/prefix-$kind_of/include" "$work/prefix-$kind_of/lib" "$work/prefix-$kind_of/licenses"
    echo keep >"$work/prefix-$kind_of/include/keep.h"
    if [ "$kind_of" = other ]; then
      echo "the manifest of something else" >"$work/prefix-$kind_of/MANIFEST.txt"
      text="is not the manifest of an archive of the CRT"
      what="scripts/build-crt.sh, into a directory with a MANIFEST.txt of something else"
    else
      cp "$tree/MANIFEST.txt" "$work/prefix-$kind_of/MANIFEST.txt"
      : >"$work/prefix-$kind_of/.built-aws-c-common"
      text="and a build of this machine"
      what="scripts/build-crt.sh, into a directory with the manifest of an archive and a build"
    fi
    run env CRT_PREFIX="$work/prefix-$kind_of" CRT_WORK_DIR="$work/crt-work" "$ROOT/scripts/build-crt.sh"
    expect 1 "$text" "$what"
    if [ ! -f "$work/prefix-$kind_of/include/keep.h" ] || [ ! -d "$work/prefix-$kind_of/lib" ] ||
      [ ! -d "$work/prefix-$kind_of/licenses" ] || [ ! -f "$work/prefix-$kind_of/MANIFEST.txt" ]; then
      fail "$what: it stopped, and yet something was deleted"
    fi
  done
  run sh -c 'cd "$1" && sh -s -- --prebuilt --vendor --version "$2" --from "$3" --attestation skip <scripts/install-crt.sh' sh "$clone" "$version" "$dir"
  expect 2 "cannot tell which checkout" "--vendor, with the script on the standard input of sh"
  run "$clone/scripts/install-crt.sh" --vendor
  expect 2 "usage:" "--vendor without --prebuilt"

fi
if [ "$on_windows" = yes ]; then
  # Nothing but --vendor: no install from the archive, none from a build, nothing to remove.
  # shellcheck disable=SC2086
  run env CRT_INSTALL_ROOT="$work/root-none" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
  expect 1 "$only_vendor" "--prebuilt without --vendor"
  if [ -z "$baws" ]; then
    run env CRT_INSTALL_ROOT="$work/root-none" "$install"
    expect 1 "$only_vendor" "an install from a build"
  fi
  # shellcheck disable=SC2086
  run env CRT_INSTALL_ROOT="$work/root-none" "$tool" $remove
  expect 1 "$only_vendor" "--remove"
  [ ! -e "$work/root-none" ] || fail "on Windows something was installed under $work/root-none"
  say "ok: the installer refuses what it must and unpacks what the archive holds into aws/crt/vendor of a checkout."
  say "No program was built on the archive: unpack it into this clone and build one"
  exit 0
fi

# What follows installs under /usr/local, or under a directory in its place.

# 13. A directory whose name begins like an option.
mkdir "$work/dash" "$work/dash/-r"
cp "$dir/$archive" "$dir/SHA256SUMS" "$work/dash/-r/"
next_root
run sh -c 'cd "$1" && CRT_INSTALL_ROOT="$2" "$3" $5 --version "$4" --from -r --attestation skip' sh "$work/dash" "$root" "$tool" "$version" "$prebuilt"
expect 0 "installed the headers" "--from -r, a directory of that name"

# 14. What a good install leaves is what the archive holds: the same bytes, file for file,
# and nothing else; and nothing of an install that was interrupted before.
next_root
mkdir -p "$root/usr/local/include/blood-aws-crt.new.123" "$root/usr/local/lib/blood-aws-crt.old.456" \
  "$root/usr/local/include/blood-aws-crt/aws" "$root/usr/local/lib/blood-aws-crt"
echo stale >"$root/usr/local/include/blood-aws-crt/aws/gone-in-this-version.h"
echo stale >"$root/usr/local/lib/blood-aws-crt.old.456/libold.a"
# And a link beside them, under a name of the kind the copy once went to: nothing goes there.
mkdir "$work/elsewhere"
ln -s "$work/elsewhere" "$root/usr/local/lib/blood-aws-crt.new.$$"
# shellcheck disable=SC2086
run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
expect 0 "build provenance: NOT CHECKED: --attestation skip was given" "the archive as it is, over an older install and what an interrupted one left"
last "--attestation skip"
[ -z "$(ls -A "$work/elsewhere")" ] || fail "the archive as it is: something was copied through a link left beside the place"
# Whose it is: the one who ran it, as no sudo came into it. And the directories it is in
# are that one's too, which is worth a warning unless that one is root.
if [ "$(id -u)" -eq 0 ]; then
  expect 0 "installed the headers into .*\. They are root's\.$" "the line that says whose the install is"
  if grep -q 'WARNING' "$work/out"; then fail "installed as root into directories of root: and yet a warning" "$(grep WARNING "$work/out")"; fi
else
  expect 0 "installed the headers into .*\. They are yours ($(id -un), uid $(id -u)), not root's" "the line that says whose the install is"
  expect 0 "WARNING: $root/usr/local/lib belongs to uid $(id -u)" "the warning for a directory that is not root's"
fi
mkdir "$work/expected"
cp -R "$tree/include" "$work/expected/include"
mkdir "$work/expected/lib"
cp "$tree"/lib/*."$ext" "$work/expected/lib/"
cp -R "$tree/licenses" "$work/expected/lib/licenses"
cp "$tree/MANIFEST.txt" "$work/expected/lib/MANIFEST.txt"
same() {
  if ! diff -r "$work/expected/include" "$1/usr/local/include/blood-aws-crt" >"$work/diff" 2>&1 ||
    ! diff -r "$work/expected/lib" "$1/usr/local/lib/blood-aws-crt" >>"$work/diff" 2>&1; then
    echo "check-prebuilt.sh: $2: what is installed is not what the archive holds:" >&2
    head -n 20 "$work/diff" >&2
    exit 1
  fi
  if [ "$(find "$1/usr/local/include" "$1/usr/local/lib" -mindepth 1 -maxdepth 1 -name 'blood-aws-crt*' | wc -l | tr -d ' ')" -ne 2 ]; then
    echo "check-prebuilt.sh: $2: something is left beside the two directories:" >&2
    find "$1/usr/local/include" "$1/usr/local/lib" -mindepth 1 -maxdepth 1 -name 'blood-aws-crt*' >&2
    exit 1
  fi
}
# modes ROOT WHAT: directories 0755, files 0644, nothing else.
modes() {
  find "$1/usr/local/include/blood-aws-crt" "$1/usr/local/lib/blood-aws-crt" \
    \( -type d ! -perm 755 \) -o \( -type f ! -perm 644 \) -o \( ! -type f ! -type d \) >"$work/modes"
  if [ -s "$work/modes" ]; then
    echo "check-prebuilt.sh: $2: not 0755 directories and 0644 files:" >&2
    # shellcheck disable=SC2012
    head -n 10 "$work/modes" | while IFS= read -r file; do ls -ld "$file" >&2; done
    exit 1
  fi
}
same "$root" "the archive as it is"
modes "$root" "the archive as it is"
say "$(find "$root/usr" -type f | wc -l | tr -d ' ') files installed, with the bytes the archive holds, as 0755 directories and 0644 files"

# The same under the loosest umask, from an archive whose entries are 6777, and from a
# build (the unpacked archive, taken as one) whose directories are 6777 too.
repacked loose
find "$work/loose.tree" -type f -exec chmod 6777 {} +
pack loose
if gzip -dc <"$work/loose/$archive" | tar -tvf - | grep -q '^-rws'; then
  next_root
  run sh -c 'umask 000 && CRT_INSTALL_ROOT="$1" "$2" $5 --version "$3" --from "$4" --attestation skip' sh "$root" "$tool" "$version" "$work/loose" "$prebuilt"
  expect 0 "installed the headers" "umask 000 and an archive whose files are 6777"
  same "$root" "umask 000 and an archive whose files are 6777"
  modes "$root" "umask 000 and an archive whose files are 6777"
else
  say "an archive whose files are 6777: not tried, this tar kept no such modes"
fi
if [ -n "$baws" ]; then
  say "an install from a build of this machine (CRT_PREFIX): not tried, that is the script's alone"
else
  find "$work/loose.tree" -exec chmod 6777 {} +
  next_root
  run sh -c 'umask 000 && CRT_INSTALL_ROOT="$1" CRT_PREFIX="$2" "$3"' sh "$root" "$work/loose.tree/$base" "$install"
  expect 0 "installed the headers" "umask 000 and a build whose files and directories are 6777"
  same "$root" "umask 000 and a build whose files and directories are 6777"
  modes "$root" "umask 000 and a build whose files and directories are 6777"
fi

# Directories that their group can write, as /usr/local is on Debian (root:staff, 2775).
next_root
mkdir -p "$root/usr/local/include" "$root/usr/local/lib"
chmod 2775 "$root/usr/local/include" "$root/usr/local/lib"
# shellcheck disable=SC2086
run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
expect 0 "WARNING: $root/usr/local/include .*can be written by its group" "the warning for a directory its group can write"
grep -q "WARNING: $root/usr/local/lib .*can be written by its group" "$work/out" ||
  fail "the warning for a directory its group can write: nothing about usr/local/lib"
last "the warning for a directory its group can write"
same "$root" "directories their group can write"

# A build named by a relative path that begins like an option.
if [ -z "$baws" ]; then
  mkdir "$work/dash-prefix"
  cp -R "$tree" "$work/dash-prefix/-r"
  next_root
  run sh -c 'cd "$1" && CRT_INSTALL_ROOT="$2" CRT_PREFIX=-r "$3"' sh "$work/dash-prefix" "$root" "$install"
  expect 0 "installed the headers" "CRT_PREFIX=-r, a build in a directory of that name"
  same "$root" "CRT_PREFIX=-r"
  run env CRT_INSTALL_ROOT="$work/root-none" CRT_PREFIX="$work/no-such-build" "$install"
  expect 1 "no built CRT at $work/no-such-build" "CRT_PREFIX that names no directory"
fi

# When sudo is asked for: replacing a place is a rename in the directory it is in, so that
# one decides, and the place itself for what is in it. sudo is played by a script that
# writes down that it was asked and refuses; root is never asked, so there is nothing to try.
if [ "$(id -u)" -ne 0 ]; then
  mkdir "$work/sudo"
  {
    echo '#!/bin/sh'
    echo "echo \"\$*\" >>'$work/sudo/asked'"
    echo 'exit 1'
  } >"$work/sudo/sudo"
  chmod +x "$work/sudo/sudo"
  # asked WHAT: the last run went to sudo, with the one command, and changed nothing.
  asked() {
    expect 1 "== sudo, for " "$1"
    grep -q '^/usr/bin/env -i /bin/sh -c ' "$work/sudo/asked" || fail "$1: sudo was not asked for /usr/bin/env -i /bin/sh -c"
    rm "$work/sudo/asked"
    chmod u+w "$root/usr/local/include" "$root/usr/local/lib" "$root/usr/local/lib/blood-aws-crt"
    same "$root" "$1"
  }
  next_root
  (
    PATH="$work/sudo:$PATH"
    # shellcheck disable=SC2086
    run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
    expect 0 "installed the headers" "places that are yours, and the directories they are in"
    [ ! -e "$work/sudo/asked" ] || fail "places that are yours, and the directories they are in: sudo was asked"
    # Yours, in directories that are not yours to write.
    chmod a-w "$root/usr/local/include" "$root/usr/local/lib"
    # shellcheck disable=SC2086
    run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
    asked "an install over places that are yours, in directories you cannot write"
    chmod a-w "$root/usr/local/include" "$root/usr/local/lib"
    # shellcheck disable=SC2086
    run env CRT_INSTALL_ROOT="$root" "$tool" $remove
    asked "--remove of places that are yours, in directories you cannot write"
    # Not yours to write, in directories that are.
    chmod a-w "$root/usr/local/lib/blood-aws-crt"
    # shellcheck disable=SC2086
    run env CRT_INSTALL_ROOT="$root" "$tool" $prebuilt --version "$version" --from "$dir" --attestation skip
    asked "an install over a place you cannot write, in a directory that is yours"
  )
fi

# A build with a link in it is not installed.
repacked linked
ln -s /etc/passwd "$work/linked.tree/$base/include/passwd.h" 2>/dev/null || :
if [ -z "$baws" ] && [ -L "$work/linked.tree/$base/include/passwd.h" ]; then
  next_root
  run env CRT_INSTALL_ROOT="$root" CRT_PREFIX="$work/linked.tree/$base" "$install"
  expect 1 "neither a file nor a directory" "a build (CRT_PREFIX) with a symbolic link in it"
  [ ! -e "$root" ] || fail "a build with a symbolic link in it: it was refused, and yet something was installed"
fi

# 15. The script on the standard input of sh, in a directory where a program is called sh:
# the old installer ran "$PWD/sh" again, through sudo where /usr/local is root's.
mkdir "$work/piped"
{
  echo '#!/bin/sh'
  echo "echo run >>'$work/piped/ran'"
} >"$work/piped/sh"
chmod +x "$work/piped/sh"
next_root
if [ -n "$baws" ]; then
  # The program, started in that directory: the sh it runs is /bin/sh.
  run sh -c 'cd "$1" && CRT_INSTALL_ROOT="$2" "$5" crt install --version "$3" --from "$4" --attestation skip' sh "$work/piped" "$root" "$version" "$dir" "$tool"
  expect 0 "installed the headers" "baws, started in a directory with a program called sh"
  same "$root" "baws, started in a directory with a program called sh"
  [ ! -e "$work/piped/ran" ] || fail "baws, started in a directory with a program called sh: that program was run"
else
  run sh -c 'cd "$1" && CRT_INSTALL_ROOT="$2" sh -s -- --prebuilt --version "$3" --from "$4" --attestation skip <"$5"' sh "$work/piped" "$root" "$version" "$dir" "$install"
  expect 0 "installed the headers" "the script on the standard input of sh"
  same "$root" "the script on the standard input of sh"
  [ ! -e "$work/piped/ran" ] || fail "the script on the standard input of sh: the program sh of the directory was run"
  run sh -c 'cd "$1" && CRT_INSTALL_ROOT="$2" sh -s <"$3"' sh "$work/piped" "$work/root-none" "$install"
  expect 2 "cannot tell which checkout" "the script on the standard input of sh, for a build of a checkout it is not in"
fi

# 16. --remove takes all of it away, with what an interrupted install left.
mkdir "$root/usr/local/lib/blood-aws-crt.new.789"
# shellcheck disable=SC2086
run env CRT_INSTALL_ROOT="$root" "$tool" $remove
expect 0 "removed" "--remove"
if [ -n "$(find "$root/usr/local/include" "$root/usr/local/lib" -mindepth 1 | head -n 1)" ]; then
  fail "--remove: something is left:" "$(find "$root/usr/local/include" "$root/usr/local/lib" -mindepth 1 | head -n 5)"
fi

if [ "$real" = no ]; then
  say "ok: the installer refuses what it must and installs what the archive holds."
  say "The archive was NOT installed under /usr/local and no program was built on it: --install does that"
  exit 0
fi

# 17. For real, in the place Blood reads. From here on that place changes, and is put back.
guarded=no
place=/usr/local
say "--install: $place/include/blood-aws-crt and $place/lib/blood-aws-crt are replaced by the archive for the time of this check"
# What is there now, in the shape of a build, to install again afterwards.
if [ -f "$place/lib/blood-aws-crt/$probe" ] && [ -d "$place/include/blood-aws-crt/aws" ]; then
  mkdir "$work/before" "$work/before/lib"
  cp -R "$place/include/blood-aws-crt" "$work/before/include"
  cp "$place/lib/blood-aws-crt"/*."$ext" "$work/before/lib/"
  if [ -d "$place/lib/blood-aws-crt/licenses" ]; then cp -R "$place/lib/blood-aws-crt/licenses" "$work/before/licenses"; fi
  if [ -f "$place/lib/blood-aws-crt/MANIFEST.txt" ]; then cp "$place/lib/blood-aws-crt/MANIFEST.txt" "$work/before/MANIFEST.txt"; fi
  say "--install: the CRT that is installed there now is kept, and put back at the end"
else
  say "--install: no CRT is installed there now, and the archive is removed again at the end"
fi
restore() {
  [ "$replaced" = yes ] || return 0
  replaced=no
  if [ -d "$work/before" ]; then
    if CRT_PREFIX="$work/before" "$install" >"$work/restore.out" 2>&1; then
      say "--install: the CRT that was installed before is back in $place"
    else
      cat "$work/restore.out" >&2
      echo "check-prebuilt.sh: THE CRT THAT WAS INSTALLED BEFORE COULD NOT BE PUT BACK: $place holds the archive under test, or nothing." \
        "Install yours again: scripts/install-crt.sh" >&2
    fi
  elif "$install" --remove >"$work/restore.out" 2>&1; then
    say "--install: the archive is removed from $place again"
  else
    cat "$work/restore.out" >&2
    echo "check-prebuilt.sh: the archive under test could not be removed from $place: scripts/install-crt.sh --remove" >&2
  fi
}
replaced=yes
# Read from the standard input of sh, beside the program called sh: where /usr/local is
# root's, this is the run in which the old installer handed that program to sudo.
if [ -n "$baws" ]; then
  (cd "$work/piped" && "$tool" crt install --version "$version" --from "$dir" --attestation skip)
else
  (cd "$work/piped" && sh -s -- --prebuilt --version "$version" --from "$dir" --attestation skip <"$install")
fi
[ ! -e "$work/piped/ran" ] || fail "--install: the program sh of the directory was run"
same "" "--install"
modes "" "--install"
# shellcheck disable=SC2012
owner=$(ls -ldn /usr/local/lib/blood-aws-crt /usr/local/include/blood-aws-crt /usr/local/lib/blood-aws-crt/$probe | awk '{ print $3 }' | sort -u)
if [ "$(id -u)" -eq 0 ] || [ ! -w /usr/local/lib ]; then
  [ "$owner" = 0 ] || fail "--install: what is installed does not belong to root (owner $owner)"
  say "--install: installed, the bytes of the archive, root's, 0755 and 0644"
fi

"$ROOT/scripts/check-consumer.sh" "$@"
restore
say "ok: the archive is refused when it should be, installs, and a program links against it"
