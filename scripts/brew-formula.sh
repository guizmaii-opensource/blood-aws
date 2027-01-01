#!/bin/sh
# Writes the Homebrew formula of `baws` for a release, on its standard output.
#
#   scripts/brew-formula.sh VERSION [SHA256SUMS-file]
#
#   scripts/brew-formula.sh v2.2.0 > Formula/baws.rb      # in a clone of the tap
#
# VERSION is the tag of a release that carries baws (1.1.0 and later), as v2.2.0. The
# formula is for the tap guizmaii-opensource/homebrew-tap, where it is Formula/baws.rb, so
# that `brew install guizmaii-opensource/tap/baws` installs the program the release carries
# for the system: baws-VERSION-macos-arm64, -linux-x86_64 or -linux-arm64. Nothing is built
# by Homebrew and nothing else is installed.
#
# The three SHA-256 sums are those of the release's SHA256SUMS: the file given, or without
# one the release's own, fetched over HTTPS alone from
# https://github.com/$BAWS_REPOSITORY/releases/download/VERSION/SHA256SUMS. A formula is
# written only when the sums name each of the three programs once, with a SHA-256: with one
# missing nothing is printed, and the status is 1. So it runs after the release workflow has
# attached its files: that workflow runs it then, and pushes the formula to the tap
# (.github/workflows/release-crt.yml, the jobs `formula` and `tap`). By hand it is for a
# release whose run could not push (docs/project/contributing.md, "Releasing").
#
# There is no baws for a Mac with an Intel processor: Blood has no toolchain for that
# system, so no release carries one and none can be built there. The formula gives every
# Mac the address of the one for arm64, so that it loads there as well, and its `install`
# ends on an Intel Mac with a line that says so. (A formula without an address for a system
# does not load there at all, and what Homebrew then says does not name the reason.)
#
# The file of a release is the bare program, not an archive: Homebrew leaves it in the
# build directory under the name it has in the address, and `install` puts it into `bin`
# as `baws`, executable.
#
# Environment:
#
#   BAWS_REPOSITORY   OWNER/NAME of the repository whose release it is. Default:
#                     guizmaii-opensource/blood-aws.
#
# scripts/check-brew-formula.sh checks this script.
#
# Status: 0 the formula was written; 1 refused, or the sums could not be fetched (nothing
# was written); 2 usage.
set -eu

me=brew-formula.sh
usage() {
  echo "usage: $me VERSION [SHA256SUMS-file]      (VERSION as v2.2.0)" >&2
  exit 2
}
refuse() {
  printf 'brew-formula.sh: %s\n' "$@" >&2
  echo "$me: no formula was written." >&2
  exit 1
}

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then usage; fi
tag=$1
sums_file=${2:-}
repository=${BAWS_REPOSITORY:-guizmaii-opensource/blood-aws}

# As scripts/install-baws.sh reads a version: it becomes part of an address and of Ruby text.
if [ "$(printf '%s\n' "$tag" | wc -l)" -ne 1 ] ||
  ! printf '%s\n' "$tag" | grep -E -q -x 'v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?'; then
  echo "$me: VERSION takes the tag of a release, as v2.2.0: what it was given is none" >&2
  exit 2
fi
if [ "$(printf '%s\n' "$repository" | wc -l)" -ne 1 ] ||
  ! printf '%s\n' "$repository" | grep -E -q -x '[A-Za-z0-9][A-Za-z0-9_.-]*/[A-Za-z0-9_.-]+'; then
  echo "$me: BAWS_REPOSITORY takes OWNER/NAME, as guizmaii-opensource/blood-aws: what it holds is none" >&2
  exit 2
fi
# And no NAME that is `.` or `..`, as scripts/install-baws.sh has it.
case ${repository#*/} in
  . | ..)
    echo "$me: BAWS_REPOSITORY takes OWNER/NAME, as guizmaii-opensource/blood-aws: what it holds is none" >&2
    exit 2
    ;;
esac
version=${tag#v}
# What `baws version` prints: the tag without the name of a pre-release.
release=${version%%-*}

work=''
finish() {
  if [ -n "$work" ]; then rm -rf "$work"; fi
}
trap finish EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

base=https://github.com/$repository/releases/download/$tag
if [ -n "$sums_file" ]; then
  [ -f "$sums_file" ] || { echo "$me: no such file: $sums_file" >&2; exit 2; }
  sums=$sums_file
  where=$sums_file
else
  command -v curl >/dev/null 2>&1 || refuse "curl is not installed: it is what fetches $base/SHA256SUMS"
  work=$(mktemp -d "${TMPDIR:-/tmp}/brew-formula.XXXXXX") || refuse "no temporary directory could be made"
  sums=$work/SHA256SUMS
  where="SHA256SUMS of the release $tag of $repository"
  # As scripts/install-baws.sh fetches it: HTTPS only, through the redirect as well.
  code=$(curl -q --proto '=https' --proto-redir '=https' --tlsv1.2 --silent --show-error \
    --globoff --location --max-redirs 5 --retry 3 --connect-timeout 30 --max-time 120 \
    --max-filesize 1048576 -o "$sums" -w '%{http_code}' -- "$base/SHA256SUMS") ||
    refuse "could not fetch $base/SHA256SUMS (see curl's message above)"
  case $code in
    200) ;;
    404) refuse "the release $tag of $repository has no SHA256SUMS ($base/SHA256SUMS answers 404)" \
      "    Has the release workflow attached its files yet?" ;;
    *) refuse "$base/SHA256SUMS answers HTTP $code" ;;
  esac
fi

# sum_of PLATFORM: the SHA-256 the sums give baws-TAG-PLATFORM, which has to be there once.
sum_of() {
  asset=baws-$tag-$1
  found=$(awk -v name="$asset" '
    { file = $2; sub(/^\*/, "", file) }
    NF == 2 && file == name { print $1 }' "$sums")
  case $(printf '%s\n' "$found" | grep -c .) in
    0) refuse "$where has no line for $asset: the release does not carry it, and a formula has to name all three programs" ;;
    1) ;;
    *) refuse "$where has more than one line for $asset" ;;
  esac
  printf '%s\n' "$found" | grep -E -q -x '[0-9a-f]{64}' ||
    refuse "what $where has for $asset is no SHA-256"
  printf '%s\n' "$found"
}

# Each in a variable first, and all three before a line is printed: a refusal inside
# $(...) ends that subshell alone.
macos_arm64=$(sum_of macos-arm64) || exit 1
linux_x86_64=$(sum_of linux-x86_64) || exit 1
linux_arm64=$(sum_of linux-arm64) || exit 1

if [ "$release" = "$version" ]; then
  said='version.to_s'
else
  # A pre-release: the program names the version it is to become.
  said="\"$release\""
fi

cat <<EOF
# Written by scripts/brew-formula.sh $tag of https://github.com/$repository
# from the SHA256SUMS of that release. Do not edit it: run the script again.
class Baws < Formula
  desc "Command-line tool of blood-aws, an AWS SDK for the Blood language"
  homepage "https://guizmaii-opensource.github.io/blood-aws/"
  version "$version"
  license "Apache-2.0"

  # The files of a release are the programs themselves, one for each system.
  on_macos do
    on_arm do
      url "$base/baws-$tag-macos-arm64"
      sha256 "$macos_arm64"
    end
    # The same file for a Mac with an Intel processor, so that the formula loads there:
    # \`install\` says on that Mac that there is no baws for it.
    on_intel do
      url "$base/baws-$tag-macos-arm64"
      sha256 "$macos_arm64"
    end
  end

  on_linux do
    on_intel do
      url "$base/baws-$tag-linux-x86_64"
      sha256 "$linux_x86_64"
    end
    on_arm do
      url "$base/baws-$tag-linux-arm64"
      sha256 "$linux_arm64"
    end
  end

  def install
    if OS.mac? && Hardware::CPU.intel?
      odie <<~EOS
        There is no baws for a Mac with an Intel processor:
        Blood has no toolchain for that system.
      EOS
    end
    # The download is the bare program, under the name it has in the release.
    program = Dir["baws-*"].first
    odie "the download holds no baws-* file" if program.nil?
    chmod 0755, program
    bin.install program => "baws"
  end

  test do
    assert_match $said, shell_output("#{bin}/baws version")
  end
end
EOF
