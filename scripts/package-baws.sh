#!/bin/sh
# Names a built `baws` as a release carries it, and gives its SHA-256.
#
#   scripts/package-baws.sh VERSION PROGRAM OUT
#
# PROGRAM, which `blood build baws.main --release` wrote on this machine, is copied to
# OUT/baws-VERSION-PLATFORM, where PLATFORM is the system of this machine as
# scripts/install-baws.sh and scripts/install-baws.ps1 name it: linux-x86_64, linux-arm64,
# macos-arm64, or windows-x86_64 with `.exe` after it. The one line it prints is the line
# of SHA256SUMS for that file: the SHA-256, two blanks, the name.
#
# VERSION is the tag of the release, in the form the two installers take (v2.2.0,
# v2.2.0-rc.1): a program under another name is one nobody could install. OUT is made when
# it is not there, and a file of that name in it is not written over.
#
# The file is the program, byte for byte: nothing is packed, stripped or signed here. The
# release workflow calls this in the job that built the program
# (.github/workflows/crt-archives.yml, job "Build baws"), and CI does on every push.
#
# Status: 0 done; 1 it could not be done, or no release carries a baws for this system;
# 2 usage.
set -eu

if [ "$#" -ne 3 ]; then
  echo "usage: package-baws.sh VERSION PROGRAM OUT" >&2
  exit 2
fi
version=$1
program=$2
out=$3

if [ "$(printf '%s\n' "$version" | wc -l)" -ne 1 ] ||
  ! printf '%s\n' "$version" | grep -E -q -x 'v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?'; then
  echo "package-baws.sh: VERSION takes the tag of a release as scripts/install-baws.sh takes it, v2.2.0 or v2.2.0-rc.1: what it was given is none" >&2
  exit 2
fi
[ -f "$program" ] || { echo "package-baws.sh: no such program: $program" >&2; exit 2; }

system=$(uname -s)
processor=$(uname -m)
suffix=''
case $system/$processor in
  Linux/x86_64 | Linux/amd64) platform=linux-x86_64 ;;
  Linux/aarch64 | Linux/arm64) platform=linux-arm64 ;;
  Darwin/arm64 | Darwin/aarch64) platform=macos-arm64 ;;
  # Git Bash, which is what runs this on Windows.
  MINGW*/x86_64 | MSYS*/x86_64 | CYGWIN*/x86_64)
    platform=windows-x86_64
    suffix=.exe
    ;;
  *)
    echo "package-baws.sh: no release carries a baws for $system on $processor" >&2
    exit 1
    ;;
esac
name=baws-$version-$platform$suffix

mkdir -p "$out"
if [ -e "$out/$name" ]; then
  echo "package-baws.sh: $out/$name is there already" >&2
  exit 1
fi
cp "$program" "$out/$name"
chmod 755 "$out/$name"

# By its name alone, from its directory: GNU sha256sum puts a backslash before the sum of a
# file whose path has one in it, as a runner's directories have on Windows.
if command -v sha256sum >/dev/null 2>&1; then
  sum=$(cd "$out" && sha256sum "$name" | cut -d' ' -f1)
else
  sum=$(cd "$out" && shasum -a 256 "$name" | cut -d' ' -f1)
fi
[ "${#sum}" -eq 64 ] || { echo "package-baws.sh: no SHA-256 of $out/$name" >&2; exit 1; }
printf '%s  %s\n' "$sum" "$name"
