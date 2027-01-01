#!/bin/sh
# Checks scripts/brew-formula.sh, which writes the Homebrew formula of `baws` for a release.
#
#   scripts/check-brew-formula.sh
#
# Nothing is fetched and nothing outside a temporary directory is touched: the SHA256SUMS
# of a release is a file this check makes, with eight lines as a release has them.
#
# What is checked:
#
#   - the formula names the three programs a release carries for Homebrew's systems, each
#     with the SHA-256 the sums give it and no other: not the one of baws for Windows, and
#     not that of an archive of the CRT;
#   - it is the class Baws, with the description, the home page, the licence and the version;
#   - a pre-release (v2.2.0-rc.1) is written too, and its test asks for the version the
#     program names, 2.2.0;
#   - what it has to refuse, and that it then prints nothing: sums without the line of one
#     of the three programs (each in turn), with two lines for one, with a line that is no
#     SHA-256; a version that is none; a file of sums that is not there; a repository
#     that is none, `a/..` among them;
#   - another repository (BAWS_REPOSITORY) is in every address;
#   - when `ruby` is installed: the formula is valid Ruby (`ruby -c`), and, run against a
#     stand-in for Homebrew's `Formula` that plays each system in turn, it gives each
#     system the address and the SHA-256 of its own program, installs the file of the
#     download as `bin/baws`, and on a Mac with an Intel processor ends with the line that
#     says there is no baws for it. Without `ruby` that part is left out, and the check says so.
#
# Homebrew itself is not run here. The release workflow runs it: `brew style` on the formula
# of a release and of a dry run, and after a release `brew install` and `brew test` from the
# tap (.github/workflows/release-crt.yml, the jobs `formula` and `tap`).
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
script=$ROOT/scripts/brew-formula.sh
work=$(mktemp -d "${TMPDIR:-/tmp}/brew-check.XXXXXX")
trap 'rm -rf "$work"' EXIT

fail() {
  printf 'check-brew-formula.sh: %s\n' "$@" >&2
  exit 1
}
say() { echo "== $*"; }

# sum_of TEXT: sixty-four digits that stand for the SHA-256 of a file.
sum_of() {
  printf '%s' "$1" | cksum | awk '{ printf "%064x\n", $1 }'
}
# sums VERSION FILE: SHA256SUMS as the release workflow writes it for VERSION.
sums() {
  : >"$2"
  for platform in linux-x86_64 linux-arm64 macos-arm64 windows-x86_64; do
    echo "$(sum_of "crt $platform")  blood-aws-crt-$1-$platform.tar.gz" >>"$2"
  done
  for platform in linux-x86_64 linux-arm64 macos-arm64; do
    echo "$(sum_of "baws $platform")  baws-$1-$platform" >>"$2"
  done
  echo "$(sum_of "baws windows-x86_64")  baws-$1-windows-x86_64.exe" >>"$2"
}
# refused WHAT TEXT ARGUMENTS...: the script ends with 1, says TEXT, and prints no formula.
refused() {
  what=$1
  text=$2
  shift 2
  status=0
  "$script" "$@" >"$work/out" 2>"$work/err" || status=$?
  [ "$status" -eq 1 ] || fail "$what: status $status, not 1:" "$(cat "$work/err")"
  [ ! -s "$work/out" ] || fail "$what: something was printed all the same:" "$(cat "$work/out")"
  grep -q -F -e "$text" "$work/err" || fail "$what: it does not say '$text':" "$(cat "$work/err")"
  grep -q -F 'no formula was written' "$work/err" || fail "$what: it does not say that no formula was written"
  say "$what: status 1, \"$text\""
}

# 1. A release, and its formula.
sums v2.2.0 "$work/SHA256SUMS"
"$script" v2.2.0 "$work/SHA256SUMS" >"$work/baws.rb" 2>"$work/err" || fail "a release with all of it: refused:" "$(cat "$work/err")"
[ ! -s "$work/err" ] || fail "a release with all of it: something was said:" "$(cat "$work/err")"
formula=$work/baws.rb
has() {
  grep -q -x -F -e "$1" "$formula" || fail "the formula has no line '$1':" "$(cat "$formula")"
}
has 'class Baws < Formula'
has '  homepage "https://guizmaii-opensource.github.io/blood-aws/"'
has '  version "2.2.0"'
has '  license "Apache-2.0"'
has '    bin.install program => "baws"'
has '    assert_match version.to_s, shell_output("#{bin}/baws version")'
has '        There is no baws for a Mac with an Intel processor:'
if grep -q -F -e 'blood build' "$formula"; then fail "the formula names a build from source, which no Mac with an Intel processor can do"; fi
grep -q '^  desc "[A-Z][^"]*[^".]"$' "$formula" || fail "the formula has no description as Homebrew takes one"
base=https://github.com/guizmaii-opensource/blood-aws/releases/download/v2.2.0
for platform in macos-arm64 linux-x86_64 linux-arm64; do
  # The address, and on the line after it the SHA-256 of that very program.
  after=$(grep -A 1 -F -e "url \"$base/baws-v2.2.0-$platform\"" "$formula" | sed -n 2p | tr -d ' ')
  [ "$after" = "sha256\"$(sum_of "baws $platform")\"" ] ||
    fail "the formula does not give baws-v2.2.0-$platform its SHA-256 after its address: '$after'"
done
# Four of each for three programs: the one for macOS stands twice, once for each processor
# (Homebrew's style takes no address in on_macos itself), and a Mac with an Intel processor
# is told at the install that no release carries a baws for it.
[ "$(grep -c 'url "' "$formula")" -eq 4 ] || fail "the formula has not four addresses"
[ "$(grep -c 'sha256 "' "$formula")" -eq 4 ] || fail "the formula has not four sums"
[ "$(grep -c "url \"$base/baws-v2.2.0-macos-arm64\"" "$formula")" -eq 2 ] ||
  fail "the formula does not give the program for macOS to both processors"
[ "$(grep 'url "' "$formula" | sort -u | wc -l | tr -d ' ')" -eq 3 ] || fail "the formula has not three programs"
if grep -B 1 'url "' "$formula" | grep -q -e 'on_macos do' -e 'on_linux do'; then
  fail "the formula gives an address in on_macos or on_linux itself, which Homebrew's style refuses"
fi
if grep -q -e "$(sum_of "baws windows-x86_64")" -e windows -e blood-aws-crt "$formula"; then
  fail "the formula names what is not for Homebrew: baws for Windows, or an archive of the CRT"
fi
say "a release: three programs, each with its SHA-256, and nothing of Windows or of the CRT"

# 2. A pre-release, and another repository.
sums v2.2.0-rc.1 "$work/rc"
BAWS_REPOSITORY=someone/somewhere "$script" v2.2.0-rc.1 "$work/rc" >"$work/rc.rb" 2>"$work/err" ||
  fail "a pre-release: refused:" "$(cat "$work/err")"
grep -q -x '  version "2.2.0-rc.1"' "$work/rc.rb" || fail "a pre-release: the version is not the tag's"
grep -q -x -F '    assert_match "2.2.0", shell_output("#{bin}/baws version")' "$work/rc.rb" ||
  fail "a pre-release: the test does not ask for the version the program names"
[ "$(grep -c -F 'url "https://github.com/someone/somewhere/releases/download/v2.2.0-rc.1/baws-v2.2.0-rc.1-' "$work/rc.rb")" -eq 4 ] ||
  fail "another repository is not in every address"
say "a pre-release of another repository: its tag in every address, and the test asks for 2.2.0"

# 3. What is refused.
for platform in macos-arm64 linux-x86_64 linux-arm64; do
  grep -v -e "baws-v2.2.0-$platform\$" "$work/SHA256SUMS" >"$work/without"
  refused "sums without baws-v2.2.0-$platform" "has no line for baws-v2.2.0-$platform" v2.2.0 "$work/without"
done
# A name that only contains the program's is not its line.
{
  grep -v -e 'baws-v2.2.0-linux-arm64$' "$work/SHA256SUMS"
  echo "$(sum_of x)  baws-v2.2.0-linux-arm64.sig"
  echo "$(sum_of x)  old-baws-v2.2.0-linux-arm64"
} >"$work/near"
refused "sums with names that only contain the program's" "has no line for baws-v2.2.0-linux-arm64" v2.2.0 "$work/near"
{
  cat "$work/SHA256SUMS"
  echo "$(sum_of other) *baws-v2.2.0-macos-arm64"
} >"$work/twice"
refused "sums with two lines for one program" "more than one line for baws-v2.2.0-macos-arm64" v2.2.0 "$work/twice"
sed 's/^[0-9a-f]*\(  baws-v2.2.0-linux-x86_64\)$/ABCDEF\1/' "$work/SHA256SUMS" >"$work/nosum"
refused "a line that is no SHA-256" "is no SHA-256" v2.2.0 "$work/nosum"
: >"$work/empty"
refused "sums that are empty" "has no line for baws-v2.2.0-macos-arm64" v2.2.0 "$work/empty"
# The sums of another release name none of this one's programs.
refused "the sums of another release" "has no line for baws-v1.9.0-macos-arm64" v1.9.0 "$work/SHA256SUMS"

for version in latest 2.2.0 v2.2 'v2.2.0"; system("id"); "' 'v2.2.0 x' v2.2.0+build ''; do
  status=0
  "$script" "$version" "$work/SHA256SUMS" >"$work/out" 2>"$work/err" || status=$?
  [ "$status" -eq 2 ] || fail "the version '$version': status $status, not 2"
  [ ! -s "$work/out" ] || fail "the version '$version': something was printed"
done
say "versions that are none: status 2"
status=0
"$script" v2.2.0 "$work/not-there" >"$work/out" 2>"$work/err" || status=$?
if [ "$status" -ne 2 ] || [ -s "$work/out" ]; then fail "a file of sums that is not there: status $status"; fi
for repository in 'a/b"c' 'a/..' 'a/.' 'nobody'; do
  status=0
  BAWS_REPOSITORY=$repository "$script" v2.2.0 "$work/SHA256SUMS" >"$work/out" 2>"$work/err" || status=$?
  if [ "$status" -ne 2 ] || [ -s "$work/out" ]; then fail "the repository '$repository', which is none: status $status"; fi
done
say "a file that is not there, a repository that is none: status 2"

# 4. As Ruby.
if ! command -v ruby >/dev/null 2>&1; then
  say "ruby is not installed: the formula was not read as Ruby, and not run against a stand-in for Homebrew"
  echo "check-brew-formula.sh: ok (without ruby)"
  exit 0
fi
ruby -c "$formula" >/dev/null || fail "the formula is not valid Ruby"
ruby -c "$work/rc.rb" >/dev/null || fail "the formula of a pre-release is not valid Ruby"

# A stand-in for what the formula uses of Homebrew. FAKE_OS and FAKE_CPU say which system
# is played; `install` runs in a directory that holds the download, as Homebrew stages it.
cat >"$work/stand-in.rb" <<'EOF'
require "fileutils"
require "tmpdir"

module OS
  def self.mac? = ENV.fetch("FAKE_OS") == "macos"
  def self.linux? = ENV.fetch("FAKE_OS") == "linux"
end

module Hardware
  module CPU
    def self.intel? = ENV.fetch("FAKE_CPU") == "intel"
    def self.arm? = ENV.fetch("FAKE_CPU") == "arm"
  end
end

class Died < StandardError; end

class Bin
  def initialize(dir) = @dir = dir
  def to_s = @dir
  def install(what)
    raise "bin.install was not given one file and its name" unless what.is_a?(Hash) && what.size == 1
    FileUtils.mkdir_p(@dir)
    what.each { |from, to| FileUtils.mv(from, File.join(@dir, to)) }
  end
end

class Formula
  include FileUtils

  class << self
    attr_reader :set
    def put(key, value)
      @set ||= {}
      raise "#{key} is given twice for one system" if @set.key?(key)
      @set[key] = value
    end
    %i[desc homepage version license url sha256].each { |key| define_method(key) { |value| put(key, value) } }
    def on_macos = (yield if OS.mac?)
    def on_linux = (yield if OS.linux?)
    def on_arm = (yield if Hardware::CPU.arm?)
    def on_intel = (yield if Hardware::CPU.intel?)
    def test(&block) = @test = block
    def test_block = @test
  end

  def initialize(prefix) = @prefix = prefix
  def bin = Bin.new(File.join(@prefix, "bin"))
  def version = self.class.set.fetch(:version)
  def odie(message) = raise(Died, message)
  def shell_output(command) = `#{command}`
  def assert_match(expected, actual)
    raise "the test does not find #{expected.inspect} in #{actual.inspect}" unless actual.match?(expected)
  end
  def run_test = instance_eval(&self.class.test_block)
end

load ARGV.fetch(0)
set = Baws.set
%i[desc homepage version license url sha256].each { |key| raise "no #{key} for this system" unless set[key] }
puts "url #{set[:url]}"
puts "sha256 #{set[:sha256]}"

Dir.mktmpdir do |dir|
  staged = File.join(dir, "staged")
  FileUtils.mkdir_p(staged)
  # The download: the bare file, under the name it has in the address, not executable.
  File.write(File.join(staged, File.basename(set[:url])), "#!/bin/sh\necho \"baws #{ARGV.fetch(1)}\"\n", perm: 0o644)
  formula = Baws.new(File.join(dir, "prefix"))
  begin
    Dir.chdir(staged) { formula.install }
  rescue Died => e
    puts "died #{e.message.lines.map(&:strip).join(" | ")}"
    exit 0
  end
  installed = File.join(dir, "prefix", "bin", "baws")
  raise "bin/baws is not there" unless File.file?(installed)
  raise "bin/baws is not executable" unless File.executable?(installed)
  raise "something is left of the download" unless Dir.children(staged).empty?
  formula.run_test
  puts "installed and tested"
end
EOF
# played OS CPU FORMULA SAYS: what the formula gives the system that is played.
played() {
  FAKE_OS=$1 FAKE_CPU=$2 ruby "$work/stand-in.rb" "$3" "$4" >"$work/played" 2>"$work/err" ||
    fail "the formula, on $1 with $2:" "$(cat "$work/err")"
}
for system in "macos arm macos-arm64" "linux intel linux-x86_64" "linux arm linux-arm64"; do
  # shellcheck disable=SC2086
  set -- $system
  played "$1" "$2" "$formula" 2.2.0
  [ "$(sed -n 1p "$work/played")" = "url $base/baws-v2.2.0-$3" ] || fail "on $1 with $2 the address is not that of $3:" "$(cat "$work/played")"
  [ "$(sed -n 2p "$work/played")" = "sha256 $(sum_of "baws $3")" ] || fail "on $1 with $2 the SHA-256 is not that of $3:" "$(cat "$work/played")"
  [ "$(sed -n 3p "$work/played")" = "installed and tested" ] || fail "on $1 with $2 it was not installed and tested:" "$(cat "$work/played")"
  say "on $1 with $2: baws-v2.2.0-$3 and its SHA-256, installed as bin/baws, and the test passes"
done
played macos intel "$formula" 2.2.0
case $(sed -n 3p "$work/played") in
  "died There is no baws for a Mac with an Intel processor: | Blood has no toolchain for that system.") ;;
  *) fail "on a Mac with an Intel processor the formula does not end with the line that says there is no baws for it:" "$(cat "$work/played")" ;;
esac
say "on macos with intel: it loads, and install ends with the line that says there is no baws for it"
# The test of the formula is a test: a program of another version does not pass it.
if FAKE_OS=linux FAKE_CPU=arm ruby "$work/stand-in.rb" "$formula" 1.0.9 >"$work/played" 2>"$work/err"; then
  fail "the test of the formula passes with a baws of another version"
fi
grep -q 'the test does not find' "$work/err" || fail "the formula failed for another reason:" "$(cat "$work/err")"
played linux intel "$work/rc.rb" 2.2.0
[ "$(sed -n 3p "$work/played")" = "installed and tested" ] || fail "the formula of a pre-release was not installed and tested"
say "a baws of another version does not pass the formula's test; the formula of a pre-release passes with 2.2.0"
echo "check-brew-formula.sh: ok"
