#!/bin/sh
# Installs `baws`, the command-line program of blood-aws, from the program a release carries
# for this system: no Blood toolchain, no clone and no build.
#
#   curl --proto '=https' --tlsv1.2 -fsSL \
#     https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.sh |
#     sh -s -- --version v2.2.0
#
#   scripts/install-baws.sh --version v2.2.0          # the same, from a clone
#
# --version vX.Y.Z is required, and is the tag of a release: there is no "latest". What is
# installed is what you named, today and in a year, and `baws version` prints this very line
# with its own version in it.
#
# What it does, in this order, and it stops at the first that fails:
#
#   1. says which program this system takes: baws-<version>-linux-x86_64, -linux-arm64 or
#      -macos-arm64 (uname). On any other system it ends with status 3 and the line that
#      builds baws from source, but for a Mac with an Intel processor, where it says that
#      there is no baws: Blood has no toolchain for that system;
#   2. fetches SHA256SUMS and that program from
#      https://github.com/$BAWS_REPOSITORY/releases/download/<version>/, over HTTPS alone
#      (curl --proto '=https' --tlsv1.2, through the redirects too);
#   3. refuses the program when SHA256SUMS has no line for it, more than one, or another
#      SHA-256 than the file it fetched has;
#   4. puts it in place in one step: the file that was checked is written beside its place,
#      under a name nobody could tell, made 0755, and renamed. A `baws` that was there is
#      replaced whole or not at all, and a run that is interrupted leaves nothing behind.
#      A run that is refused before that makes nothing where baws goes, not even the
#      directory: that one is made once the program is the one SHA256SUMS lists;
#   5. prints where it is, its SHA-256, and the command that asks GitHub who built it.
#
# The SHA-256 says that the file is the one the release holds; it does not say who put it
# there. That is what the last line is for: `gh attestation verify` checks a signature that
# says this very file was built by the release workflow of the repository, from the tag you
# named, on a runner of GitHub's. This script does not run it: it needs `gh`, logged in.
#
# Environment:
#
#   BAWS_INSTALL_DIR   where baws goes. Default: $HOME/.local/bin. It is made if it is not
#                      there. When it is not on your PATH, the last line says so.
#   BAWS_REPOSITORY    OWNER/NAME of the repository whose release is taken. Default:
#                      guizmaii-opensource/blood-aws.
#   BAWS_RELEASE_BASE  FOR THE TESTS OF THIS SCRIPT ONLY (scripts/check-install-baws.sh): a
#                      directory of this machine, as file:///DIR, that stands in for
#                      https://github.com/OWNER/NAME/releases/download. It takes no other
#                      address: no variable sends an install to another host than GitHub.
#                      The run says so in its first line.
#
# Status: 0 installed; 1 refused, or a step failed (nothing was installed); 2 usage;
# 3 no release carries a baws for this system.
#
# The whole script is one function that the last line calls: a download that breaks off
# runs nothing.
set -eu

install_baws() {
  umask 077
  me=install-baws.sh
  repository=${BAWS_REPOSITORY:-guizmaii-opensource/blood-aws}
  build_line='blood build baws.main --release -o baws'
  work=''
  new=''

  usage() {
    echo "usage: $me --version vX.Y.Z" >&2
    echo "       BAWS_INSTALL_DIR=DIR (default: \$HOME/.local/bin), BAWS_REPOSITORY=OWNER/NAME" >&2
    exit 2
  }
  finish() {
    if [ -n "$new" ]; then rm -f "$new"; fi
    if [ -n "$work" ]; then rm -rf "$work"; fi
  }
  trap finish EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM HUP

  # refuse TEXT...: something is not what it has to be.
  refuse() {
    printf 'install-baws.sh: %s\n' "$@" >&2
    echo "$me: nothing was installed." >&2
    exit 1
  }
  # quoted WORD: WORD as a shell takes it for one word.
  quoted() {
    case $1 in
      *[!A-Za-z0-9_./:@%+=,-]* | '') printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")" ;;
      *) printf '%s' "$1" ;;
    esac
  }

  version=''
  while [ "$#" -gt 0 ]; do
    case $1 in
      --version)
        [ "$#" -ge 2 ] || usage
        version=$2
        shift
        ;;
      --version=*) version=${1#--version=} ;;
      -h | --help)
        echo "usage: $me --version vX.Y.Z"
        echo "       BAWS_INSTALL_DIR=DIR (default: \$HOME/.local/bin), BAWS_REPOSITORY=OWNER/NAME"
        exit 0
        ;;
      *) usage ;;
    esac
    shift
  done
  if [ -z "$version" ]; then
    echo "$me: --version is required: the tag of the release to install, as v2.2.0. There is no \"latest\"." >&2
    usage
  fi
  # The tag of a release and nothing else: it becomes part of an address and of a file name.
  # -x holds the whole of it to the pattern, and wc holds it to one line.
  if [ "$(printf '%s\n' "$version" | wc -l)" -ne 1 ] ||
    ! printf '%s\n' "$version" | grep -E -q -x 'v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?'; then
    echo "$me: --version takes the tag of a release, as v2.2.0: what it was given is none" >&2
    exit 2
  fi
  if [ "$(printf '%s\n' "$repository" | wc -l)" -ne 1 ] ||
    ! printf '%s\n' "$repository" | grep -E -q -x '[A-Za-z0-9][A-Za-z0-9_.-]*/[A-Za-z0-9_.-]+'; then
    echo "$me: BAWS_REPOSITORY takes OWNER/NAME, as guizmaii-opensource/blood-aws: what it holds is none" >&2
    exit 2
  fi
  # And no NAME that is `.` or `..`: it becomes part of an address.
  case ${repository#*/} in
    . | ..)
      echo "$me: BAWS_REPOSITORY takes OWNER/NAME, as guizmaii-opensource/blood-aws: what it holds is none" >&2
      exit 2
      ;;
  esac

  system=$(uname -s)
  processor=$(uname -m)
  case $system/$processor in
    Linux/x86_64 | Linux/amd64) platform=linux-x86_64 ;;
    Linux/aarch64 | Linux/arm64) platform=linux-arm64 ;;
    Darwin/arm64 | Darwin/aarch64) platform=macos-arm64 ;;
    Darwin/x86_64 | Darwin/i386)
      echo "$me: there is no baws for a Mac with an Intel processor: Blood has no toolchain for that system." >&2
      echo "$me: nothing was installed." >&2
      exit 3
      ;;
    *)
      echo "$me: no release carries a baws for $system on $processor." >&2
      echo "$me: nothing was installed. Build it from source instead, in a clone of $version (it needs Blood):" >&2
      echo "    $build_line" >&2
      exit 3
      ;;
  esac
  asset=baws-$version-$platform

  base=https://github.com/$repository/releases/download
  if [ -n "${BAWS_RELEASE_BASE:-}" ]; then
    # A directory, and no address: the environment alone sends no install to another host.
    case $BAWS_RELEASE_BASE in
      file:///?*) base=${BAWS_RELEASE_BASE%/} ;;
      *)
        echo "$me: BAWS_RELEASE_BASE, which is for the tests of this script, takes a directory of this machine as file:///DIR, and no other address" >&2
        exit 2
        ;;
    esac
    echo "$me: BAWS_RELEASE_BASE IS SET: the release is read from $base, NOT from GitHub. That is for the tests of this script." >&2
  fi

  if command -v sha256sum >/dev/null 2>&1; then
    sum=sha256sum
  elif command -v shasum >/dev/null 2>&1; then
    sum='shasum -a 256'
  else
    refuse "neither sha256sum nor shasum is installed: nothing can be checked"
  fi

  dir=${BAWS_INSTALL_DIR:-}
  if [ -z "$dir" ]; then
    [ -n "${HOME:-}" ] || refuse "neither BAWS_INSTALL_DIR nor HOME is set: there is no place to install to"
    dir=$HOME/.local/bin
  fi
  case $dir in
    /*) ;;
    *) refuse "BAWS_INSTALL_DIR takes a directory by its full path: $dir is none" ;;
  esac
  dir=${dir%/}
  [ -n "$dir" ] || dir=/
  target=$dir/baws
  if [ -d "$target" ]; then refuse "$target is a directory: baws cannot be put there"; fi

  work=$(mktemp -d "${TMPDIR:-/tmp}/baws-install.XXXXXX") || refuse "no temporary directory could be made"

  # get NAME TO LIMIT: the file NAME of the release into TO, at most LIMIT bytes of it.
  get() {
    case $base in
      file://*)
        from=${base#file://}/$version/$1
        [ -f "$from" ] || refuse "the release $version has no file $1 (looked for $from)"
        cp "$from" "$2" || refuse "could not copy $from"
        ;;
      *)
        url=$base/$version/$1
        command -v curl >/dev/null 2>&1 || refuse "curl is not installed: it is what fetches $url"
        # -q first: no ~/.curlrc adds an option. HTTPS only, through the redirect to where
        # GitHub keeps the files of a release too, and the address is taken as it is written.
        code=$(curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 --silent --show-error \
          --globoff --location --max-redirs 5 --retry 3 --connect-timeout 30 --max-time 600 \
          --max-filesize "$3" -o "$2" -w '%{http_code}' -- "$url") ||
          refuse "could not fetch $url (see curl's message above)"
        case $code in
          200) ;;
          404) refuse "the release $version of $repository has no file $1 ($url answers 404)" \
            "    Releases before 1.1.0 carry no baws, and none is made for a system that is not listed in this script." ;;
          *) refuse "$url answers HTTP $code" ;;
        esac
        ;;
    esac
    if [ "$(wc -c <"$2")" -gt "$3" ]; then
      refuse "$1 is larger than $3 bytes: not what a release holds"
    fi
  }

  get SHA256SUMS "$work/SHA256SUMS" 1048576
  # The lines of this file and no other: a sum, two blanks (or a blank and a star), the name.
  expected=$(awk -v name="$asset" '
    { file = $2; sub(/^\*/, "", file) }
    NF == 2 && file == name { print $1 }' "$work/SHA256SUMS")
  case $(printf '%s\n' "$expected" | grep -c .) in
    0) refuse "SHA256SUMS of $version has no line for $asset: there is nothing to hold the program against" \
      "    Releases before 1.1.0 carry no baws, and none is made for a system that is not listed in this script." ;;
    1) ;;
    *) refuse "SHA256SUMS of $version has more than one line for $asset" ;;
  esac
  printf '%s\n' "$expected" | grep -E -q -x '[0-9a-f]{64}' ||
    refuse "what SHA256SUMS of $version has for $asset is no SHA-256"

  # Into the temporary directory first: a run that is refused makes nothing where baws goes.
  get "$asset" "$work/$asset" 268435456
  actual=$($sum "$work/$asset" | awk '{ print $1 }')
  if [ "$actual" != "$expected" ]; then
    refuse "$asset is not the file that was expected." \
      "    its SHA-256:  $actual" \
      "    SHA256SUMS:   $expected"
  fi

  # A directory for programs is one others may look into, as $HOME/.local/bin is anywhere.
  (umask 022 && mkdir -p "$dir") || refuse "could not make $dir"
  # Beside its place, so that the rename is one step on one file system, and under a name
  # that mktemp has just made, which fails rather than write through what is there.
  new=$(mktemp "$dir/.baws.new.XXXXXXXX") || refuse "no file could be made in $dir: is it yours to write?"
  cp "$work/$asset" "$new" || refuse "could not write $new"
  # What is put in place is what was checked: the copy is summed again.
  [ "$($sum "$new" | awk '{ print $1 }')" = "$expected" ] || refuse "the copy of $asset in $dir is not the file that was checked"
  chmod 755 "$new"
  mv -f "$new" "$target" || refuse "could not put $target in place"
  new=''

  echo "installed: $target"
  echo "SHA-256:   $actual  (as SHA256SUMS of $version lists it for $asset)"
  echo "To ask GitHub who built it (needs gh, logged in):"
  echo "    gh attestation verify $(quoted "$target") --repo $repository --signer-workflow $repository/.github/workflows/release-crt.yml --source-ref refs/tags/$version --deny-self-hosted-runners"
  case :${PATH:-}: in
    *":$dir:"*) ;;
    *)
      echo "$dir is not on your PATH. For this shell:"
      echo "    export PATH=$(quoted "$dir"):\"\$PATH\""
      ;;
  esac
}

install_baws "$@"
