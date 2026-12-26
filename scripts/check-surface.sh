#!/bin/sh
# Checks that the public surface the compatibility promise covers is the one written down
# in api/surface.txt, and that it names no type a program is not promised.
#
#   scripts/check-surface.sh              # compares; fails with the difference, each line of it
#                                         # classified by what it breaks
#   scripts/check-surface.sh --update     # writes api/surface.txt from the sources
#   scripts/check-surface.sh --print      # prints the surface, and changes nothing
#   scripts/check-surface.sh --self-test  # reads a small tree with every form of declaration,
#                                         # then changes it one way after another
#
# The surface is every `pub` declaration of the hand-written packages (`aws`, `aws.crt`,
# `aws.s3transfer`: the files aws/*.blood, aws/crt/*.blood and aws/s3transfer/*.blood that
# are not tests), one fact a line, sorted by code point, except what is "support":
#
#   - a declaration whose doc comment starts with `Support.`;
#   - a field of a structure, a variant of an enum, or a function of a trait or service,
#     whose own doc comment starts with `Support.`: that member alone is out of the promise
#     (a trait whose functions are all Support is promised as a bound only);
#   - a function `Type.name` of a type whose doc comment starts with `Support.`;
#   - everything in a namespace whose `namespace` line has a doc comment that starts with
#     `Support.` in front of it (aws.cbor, aws.checksum, aws.eventstream, aws.jmespath,
#     aws.query, aws.rules, aws.sigv4, aws.xml);
#   - everything in `aws.internal`.
#
# Support is documented and usable. A minor version may change or remove it, with one
# exception: what generated code calls (`aws.internal` and the derive attributes) only grows
# within a major version, because clients written by an earlier generator stay in users'
# projects. That rule is at the top of api/generator-compat.txt, and
# scripts/check-generator-compat.sh checks it. The generated packages are not in the file:
# scripts/check-models-update.sh compares them.
#
# A line is the declaration as a caller meets it:
#
#   const NAME: type = value              the value too: a program compares with it. In
#                                         aws.error also `stable` or `diagnostic`. Not the
#                                         value of aws.VERSION, which moves with every release
#   fn / layer                            the whole signature: type parameters and their
#                                         bounds, parameters and their defaults, the result,
#                                         and the `needs` and `fails` clauses whole, on however
#                                         many lines the source writes them
#   [linear] struct, [shareable] [extern] the modifiers, the type parameters and the bounds
#   service, enum, trait
#   derive TYPE: Trait                    one line for each trait of an `@derive(...)`
#   impl Trait for TYPE                   which promised traits a type implements, and which
#                                         traits (std's included) a promised type implements
#   field TYPE.name: type = default       for each public field; the default as written
#   private TYPE: ...                     the structure has private fields without a default:
#                                         no program can write a literal of it. One line
#                                         whatever their number, and no name
#   variant TYPE.Name(...)                with what the variant holds
#   op TYPE.name(...) ... { .. }          for each function of a service or trait: the
#                                         signature, and `{ .. }` when it has a default body
#                                         (so a layer may leave it out)
#   support TYPE: N ...                   how many Support fields without a default (a literal
#                                         has to give them) or Support operations without a
#                                         body (a layer has to write them) the type has
#   bundle NAME = { ... }                 the layers it groups
#
# One-line declarations (`pub struct P { pub a: u64, pub b: str }`) give the same lines as
# the long form.
#
# It fails in two cases.
#
# 1. The sources differ from api/surface.txt. Each difference is put in one of three classes
#    (the rules are those of docs/project/compatibility.md, tried in Blood with a library and
#    a program of another package):
#      breaking, a major version: a line that went or changed (a signature, a `needs` or a
#        `fails` in either direction, a modifier, a derived trait or an implementation that
#        went, the value of a constant); a field added without a default; an operation added
#        without a body; a first private field without a default;
#      breaks only a program outside the rules, a minor version: an added variant (the rule
#        is a `match` that ends with `_`); a default that changed (allowed when it follows
#        the AWS SDKs); a diagnostic error code that was renamed or went;
#      additive, a minor version: everything else that is only added.
#    If the difference is meant, run it with --update and commit api/surface.txt with the
#    change, so that the review sees both.
#
# 2. A promised signature (the type of a field, a parameter, a result, a bound, a `needs`, a
#    `fails`, what a variant holds) names a type that is neither promised nor from std: a
#    Support or private type, or one declared nowhere. A program that uses the declaration
#    would depend on something a minor version may change. Promise the type, or mark the
#    member `Support.`. There is no list of exceptions: every finding fails. A type of a
#    checked-in generated package (`aws.s3.ChecksumAlgorithm` in aws.s3transfer) is no
#    finding: the promise for generated code covers it.
#
# The exit status: 0, 1 when it fails, 2 when a source cannot be read by this script.
# Needs python3 and nothing else: it reads the sources (with scripts/blood_decls.py, which
# scripts/check-models-update.sh uses too) and does not build them. Its output does not
# depend on the locale.
set -eu

cd "$(dirname "$0")/.."

mode=check
case "${1:-}" in
  '') ;;
  --update) mode=update ;;
  --print) mode=print ;;
  --self-test) mode=self-test ;;
  *) echo "usage: scripts/check-surface.sh [--update | --print | --self-test]" >&2; exit 2 ;;
esac
[ "$#" -le 1 ] || { echo "usage: scripts/check-surface.sh [--update | --print | --self-test]" >&2; exit 2; }

command -v python3 >/dev/null 2>&1 || { echo "scripts/check-surface.sh needs python3" >&2; exit 2; }

LC_ALL=C
PYTHONUTF8=1
PYTHONDONTWRITEBYTECODE=1
PYTHONPATH=$PWD/scripts
export LC_ALL PYTHONUTF8 PYTHONDONTWRITEBYTECODE PYTHONPATH

exec python3 - "$mode" . <<'PY'
import os, re, sys

from blood_decls import MODIFIERS, Unreadable, clause, parts_of, surface

MODE = sys.argv[1]
ROOT = sys.argv[2]
PATTERNS = ('aws/*.blood', 'aws/crt/*.blood', 'aws/s3transfer/*.blood')
HEADER = '''# The public surface the compatibility promise covers: see scripts/check-surface.sh, which
# writes this file (--update) and which CI runs to compare it with the sources.'''


# ---- what a difference means -------------------------------------------------------------

MAJOR, RULES, ADDS = 'major', 'rules', 'adds'
TITLES = {
    MAJOR: 'Breaking: only a major version may carry it',
    RULES: 'Breaks only a program that does not follow "What your code has to do" (docs/project/compatibility.md): a minor version may carry it',
    ADDS: 'Additive: a minor version may carry it',
}


def changed(kind, old, new):
    """(class, what happened) for a declaration whose line changed."""
    if kind == 'const' and old.startswith('const aws.error.') and old.endswith(' diagnostic') and new.endswith(' diagnostic'):
        return RULES, 'a diagnostic error code was renamed'
    if kind == 'field':
        o, n = old.partition(' = '), new.partition(' = ')
        if o[0] == n[0]:
            if o[1] and not n[1]:
                return MAJOR, 'a field lost its default: a literal that left it out stops compiling'
            if not o[1] and n[1]:
                return ADDS, 'a field gained a default'
            return RULES, 'a default changed: allowed in a minor only when it follows the AWS SDKs, with a line in the notes'
        return MAJOR, 'the type of a field changed'
    if kind in ('fn', 'op', 'layer'):
        gained = clause(new, 'needs') - clause(old, 'needs')
        if gained:
            return MAJOR, f'gained a need ({", ".join(sorted(gained))}): every caller has to provide it'
        if clause(new, 'needs') != clause(old, 'needs'):
            return MAJOR, 'its needs changed (they are frozen in both directions)'
        if clause(new, 'fails') != clause(old, 'fails'):
            return MAJOR, 'its fails changed (they are frozen in both directions)'
        if kind == 'op' and old.endswith(' { .. }') and not new.endswith(' { .. }'):
            return MAJOR, 'an operation lost its body: every layer has to write it'
        if kind == 'op' and new == old + ' { .. }':
            return ADDS, 'an operation gained a body'
        return MAJOR, 'the signature changed'
    if kind == 'support':
        return MAJOR, 'the number of Support members a literal or a layer has to give changed'
    if kind in ('struct', 'enum', 'trait', 'service'):
        return MAJOR, 'a modifier (shareable, linear, extern), a bound or a type parameter changed'
    return MAJOR, 'changed'


def compare(old, new):
    """The differences between two surfaces: [(class, what, [lines to show])]."""
    old_keys = {parts_of(line)[2]: line for line in old}
    new_keys = {parts_of(line)[2]: line for line in new}
    fresh = {parts_of(line)[1] for key, line in new_keys.items()
             if key not in old_keys and parts_of(line)[0] in ('struct', 'enum', 'trait', 'service')}
    out = []
    for key in sorted(set(old_keys) | set(new_keys)):
        before, after = old_keys.get(key), new_keys.get(key)
        if before == after:
            continue
        kind, name, _ = parts_of(before or after)
        if before and after:
            klass, what = changed(kind, before, after)
            out.append((klass, what, ['- ' + before, '+ ' + after]))
        elif before:
            if kind == 'private':
                out.append((ADDS, 'a structure lost its private fields without a default: a literal of it can now be written', ['- ' + before]))
            elif kind == 'const' and before.endswith(' diagnostic'):
                out.append((RULES, 'a diagnostic error code went', ['- ' + before]))
            elif kind == 'derive':
                out.append((MAJOR, 'a type lost a derived trait', ['- ' + before]))
            elif kind == 'impl':
                out.append((MAJOR, 'an implementation of a trait went', ['- ' + before]))
            else:
                out.append((MAJOR, 'removed', ['- ' + before]))
        else:
            owner = name.rsplit('.', 1)[0] if kind in ('field', 'variant', 'op') else name
            if owner in fresh and kind != 'struct':
                out.append((ADDS, 'part of a new type', ['+ ' + after]))
            elif kind == 'field' and ' = ' not in after:
                out.append((MAJOR, 'added field without a default: every literal of the structure stops compiling', ['+ ' + after]))
            elif kind == 'op' and not after.endswith(' { .. }'):
                out.append((MAJOR, 'added operation without a body: every layer of it stops compiling', ['+ ' + after]))
            elif kind == 'variant':
                out.append((RULES, 'added variant: a `match` that names every variant stops compiling (the rule is to end with `_`)', ['+ ' + after]))
            elif kind == 'private':
                out.append((MAJOR, 'added private field without a default to a structure that had none: every literal of it stops compiling', ['+ ' + after]))
            elif kind == 'support':
                out.append((MAJOR, 'added Support member that a literal or a layer has to give', ['+ ' + after]))
            elif kind == 'member':
                out.append((MAJOR, 'added member of a trait or service that is not a function', ['+ ' + after]))
            else:
                out.append((ADDS, 'added', ['+ ' + after]))
    return out


def report(differences, write):
    for klass in (MAJOR, RULES, ADDS):
        mine = [d for d in differences if d[0] == klass]
        if not mine:
            continue
        write(f'{TITLES[klass]} ({len(mine)}):')
        for _, what, lines in mine:
            write(f'  {what}')
            for line in lines:
                write(f'      {line}')
        write('')
    if any(d[0] == MAJOR for d in differences):
        write('This needs a MAJOR version. If a declaration was never meant for programs, start its doc comment')
        write("with 'Support.' instead. If the difference is meant, run scripts/check-surface.sh --update and")
        write('commit api/surface.txt with the change, so that the review sees both.')
    else:
        write('This needs a MINOR version (a patch adds nothing to the covered declarations). Run')
        write('scripts/check-surface.sh --update and commit api/surface.txt with the change.')


def unpromised(findings, write):
    """Says the promised signatures that name a type no program is promised. True when there
    is one: nothing is tolerated."""
    if findings:
        write(f'{len(findings)} promised signature(s) name a type that is neither promised nor from std:')
        for _, line in findings:
            write(f'  {line}')
        write('A program that uses such a declaration depends on a type that may change in a minor version.')
        write("Promise the type (drop 'Support.' from its doc comment), or take the member out of the promise")
        write("(start the doc comment of the field, the variant, the operation or the function with 'Support.').")
    return bool(findings)


def recorded(root):
    path = os.path.join(root, 'api/surface.txt')
    if not os.path.isfile(path):
        return None
    return [line for line in open(path, encoding='utf8').read().split('\n') if line and not line.startswith('#')]


def run(mode, root, out, err):
    """What the script does, but for --self-test: the exit status."""
    try:
        lines, findings = surface(root, PATTERNS)
    except Unreadable as e:
        err(f'scripts/check-surface.sh: {e}')
        return 2
    if mode == 'print':
        out('\n'.join(lines))
        unpromised(findings, err)
        return 0
    if mode == 'update':
        with open(os.path.join(root, 'api/surface.txt'), 'w', encoding='utf8') as f:
            f.write(HEADER + '\n' + '\n'.join(lines) + '\n')
        out(f'ok: api/surface.txt has {len(lines)} lines')
        return 1 if unpromised(findings, err) else 0
    before = recorded(root)
    if before is None:
        err('api/surface.txt is missing: scripts/check-surface.sh --update writes it')
        return 1
    failed = unpromised(findings, err)
    differences = compare(before, lines)
    if differences:
        err('The public surface differs from api/surface.txt (- what the file says, + what the sources say).')
        err('')
        report(differences, err)
        failed = True
    if failed:
        return 1
    out(f'ok: the public surface is api/surface.txt ({len(lines)} lines)')
    return 0


# ---- --self-test -------------------------------------------------------------------------

FIXTURE = {
    'aws/runtime.blood': r'''/// The runtime of the fixture: every form of declaration the script has to read.
namespace aws

pub const VERSION: str = "1.2.3"
pub const LIMIT: u64 = 10_000

/// A structure written on one line.
pub struct Point { pub x: u64, pub y: str }

pub enum Colour { Red, Green(u64) }

pub struct Header { pub name: str, pub value: str }

/// How often to try.
@derive(Copy, Eq)
pub struct Policy {
    /// Tries.
    pub attempts: u32 = 3
    pub name: str
    pub r#type: Option<str> = .None
    @json(name: "Opts")
    pub options: Vec<Header> = [Header { name: "a,b", value: "}" }] // a comment, with a {
}

pub struct Sealed {
    pub id: u64 = 0
    priv handle: u64
    priv spare: u64 = 0
}

pub linear struct Owner {
    priv handle: u64
}

pub struct Plain {
    pub id: u64 = 0
    priv spare: u64 = 0
}

/// Support. Not for programs.
pub struct Inner {
    pub n: u64
}

priv struct Secret {
    n: u64
}

pub struct Request {
    pub method: str
    /// Support. Which API it is for.
    pub api: Inner
    /// Support. With a default.
    pub more: Option<Inner> = .None
}

@derive(Eq)
pub enum Kind {
    /// One.
    Plain
    Holding(u64, str)
    Named { code: str }
    /// Support. What the generated code alone makes.
    Wrapped(Inner)
}

pub trait Shape {
    fn area(s: Self) -> u64
    fn name(s: Self) -> str { "shape" }
}

/// Support. A trait of the generated code.
pub trait Hidden {
    fn hide(s: Self)
}

impl Shape for Point {
    fn area(s: Point) -> u64 { s.x }
}

impl Hidden for Point {
    fn hide(s: Point) {}
}

impl std.Json for Header {
    fn to_json(h: Header) -> str { "{\"name\": \"${h.name}\"}" }
}

impl<T: Shape> Shape for Vec<T> {
    fn area(s: Vec<T>) -> u64 { 0 }
}

impl Shape for Inner {
    fn area(s: Inner) -> u64 { 0 }
}

pub shareable service Call {
    fn send(req: Request) -> Header fails { Error }
    fn close() { }
    fn sign(
        req: Request,
        key: str,
    ) -> Header
        needs { std.sys.Clock }
        fails { Error }
    /// Support. For the generated code.
    fn frame(inner: Inner) -> Inner
    /// Support. With a body.
    fn unframe(inner: Inner) -> Inner { inner }
    priv fn own()
}

pub layer Call.Live(policy: Policy): Call needs { std.sys.Clock } {
    fn send(req: Request) -> Header fails { Error } {
        Header { name: "{", value: "${req.method}" }
    }
    ..
}

pub fn one() -> u64 needs { Call } fails { Error } { 1 }

pub fn split(
    a: u64,
    options: Policy = Policy { name: "x" },
) -> u64 needs { Call }
    fails { Error } {
    let s = "} ${ f("{") } { "
    let c = '{'
    let q = '"'
    let r = r#"a " quote and a { "#
    a
}

pub fn Point.sum<T: Shape>(p: Point, other: T) -> u64 {
    p.x
}

pub fn Inner.get(i: Inner) -> u64 { i.n }

pub struct Error {
    pub code: str
}

pub bundle Quiet = { Call.Live, std.sys.Clock.Fixed }

priv fn helper() {}

/// Support. For the generated code.
pub fn support_function(i: Inner) -> Inner { i }
''',
    'aws/error.blood': r'''/// The codes.
namespace aws.error

/// Stable. The time ran out.
pub const TIMEOUT: str = "Timeout"
/// Something else.
pub const BAD: str = "Bad"
''',
    'aws/query.blood': r'''/// Support. The form encoding.
namespace aws.query

pub struct Form {
    pub n: u64
}

pub fn encode(f: Form) -> str { "" }
''',
    'aws/internal.blood': r'''namespace aws.internal

pub fn call_json(req: aws.Request) -> u64 { 0 }
''',
    'aws/runtime_tests.blood': r'''namespace aws

pub fn only_in_a_test() {}
''',
    'aws/crt/crt.blood': r'''namespace aws.crt

pub shareable extern service Native {
    fn start(
        loops: u64,
        name: std.ffi.Ptr<u8>,
    ) -> u64 = "fixture_start"
}

pub layer Live(options: Options): aws.Call needs { Native } fails { aws.Error } {
    ..
}

pub struct Options {
    pub timeout_ms: u64 = 30_000
    pub queue: aws.demo.Queue = aws.demo.Queue {}
}
''',
    'aws/demo/service.blood': r'''namespace aws.demo

pub struct Queue {}
''',
}

EXPECTED = r'''
bundle aws.Quiet = { Call.Live, std.sys.Clock.Fixed }
const aws.LIMIT: u64 = 10_000
const aws.VERSION: str
const aws.error.BAD: str = "Bad" diagnostic
const aws.error.TIMEOUT: str = "Timeout" stable
derive aws.Kind: Eq
derive aws.Policy: Copy
derive aws.Policy: Eq
enum aws.Colour
enum aws.Kind
field aws.Error.code: str
field aws.Header.name: str
field aws.Header.value: str
field aws.Plain.id: u64 = 0
field aws.Point.x: u64
field aws.Point.y: str
field aws.Policy.attempts: u32 = 3
field aws.Policy.name: str
field aws.Policy.options: Vec<Header> = [Header { name: "a,b", value: "}" }]
field aws.Policy.type: Option<str> = .None
field aws.Request.method: str
field aws.Sealed.id: u64 = 0
field aws.crt.Options.queue: aws.demo.Queue = aws.demo.Queue {}
field aws.crt.Options.timeout_ms: u64 = 30_000
fn aws.Point.sum<T: Shape>(p: Point, other: T) -> u64
fn aws.one() -> u64 needs { Call } fails { Error }
fn aws.split(a: u64, options: Policy = Policy { name: "x" }) -> u64 needs { Call } fails { Error }
impl aws.Shape for aws.Point
impl std.Json for aws.Header
impl<T: Shape> aws.Shape for Vec<T>
layer aws.Call.Live(policy: Policy): Call needs { std.sys.Clock }
layer aws.crt.Live(options: Options): aws.Call needs { Native } fails { aws.Error }
linear struct aws.Owner
op aws.Call.close() { .. }
op aws.Call.send(req: Request) -> Header fails { Error }
op aws.Call.sign(req: Request, key: str) -> Header needs { std.sys.Clock } fails { Error }
op aws.Shape.area(s: Self) -> u64
op aws.Shape.name(s: Self) -> str { .. }
op aws.crt.Native.start(loops: u64, name: std.ffi.Ptr<u8>) -> u64 = "fixture_start"
private aws.Owner: has private fields without a default, so no program writes a literal of it
private aws.Sealed: has private fields without a default, so no program writes a literal of it
shareable extern service aws.crt.Native
shareable service aws.Call
struct aws.Error
struct aws.Header
struct aws.Plain
struct aws.Point
struct aws.Policy
struct aws.Request
struct aws.Sealed
struct aws.crt.Options
support aws.Call: 1 Support operation(s) without a body
support aws.Request: 1 Support field(s) without a default
trait aws.Shape
variant aws.Colour.Green(u64)
variant aws.Colour.Red
variant aws.Kind.Holding(u64, str)
variant aws.Kind.Named { code: str }
variant aws.Kind.Plain
'''.strip('\n').split('\n')

# (what is tried, file, text, its replacement, the class it has to be given or None for
#  "no difference", words the report has to hold)
MUTATIONS = [
    ('a service is no longer shareable', 'aws/runtime.blood', 'pub shareable service Call', 'pub service Call', MAJOR, 'a modifier'),
    ('a structure becomes linear', 'aws/runtime.blood', 'pub struct Header {', 'pub linear struct Header {', MAJOR, 'a modifier'),
    ('a derived trait goes', 'aws/runtime.blood', '@derive(Copy, Eq)', '@derive(Copy)', MAJOR, 'lost a derived trait'),
    ('a derived trait comes', 'aws/runtime.blood', '@derive(Copy, Eq)', '@derive(Copy, Eq, Default)', ADDS, 'added'),
    ('an implementation goes', 'aws/runtime.blood', 'impl Shape for Point', 'impl Hidden2 for Point', MAJOR, 'an implementation of a trait went'),
    ('an implementation comes', 'aws/runtime.blood', 'impl Hidden for Point', 'impl std.Json for Point', ADDS, 'added'),
    ('a first private field without a default', 'aws/runtime.blood', '    pub name: str\n', '    pub name: str\n    priv extra: u64\n', MAJOR, 'added private field without a default'),
    ('a private field with a default', 'aws/runtime.blood', '    pub name: str\n', '    pub name: str\n    priv extra: u64 = 0\n', None, ''),
    ('one more private field where there is one', 'aws/runtime.blood', '    priv handle: u64\n    priv spare', '    priv handle: u64\n    priv other: str\n    priv spare', None, ''),
    ('a default changes', 'aws/runtime.blood', 'pub attempts: u32 = 3', 'pub attempts: u32 = 5', RULES, 'a default changed'),
    ('a default goes', 'aws/runtime.blood', 'pub attempts: u32 = 3', 'pub attempts: u32', MAJOR, 'lost its default'),
    ('the type of a field changes', 'aws/runtime.blood', 'pub attempts: u32 = 3', 'pub attempts: u64 = 3', MAJOR, 'the type of a field changed'),
    ('a field without a default', 'aws/runtime.blood', '    pub name: str\n', '    pub name: str\n    pub size: u64\n', MAJOR, 'added field without a default'),
    ('a field with a default', 'aws/runtime.blood', '    pub name: str\n', '    pub name: str\n    pub size: u64 = 0\n', ADDS, 'added'),
    ('a field goes', 'aws/runtime.blood', '    pub name: str\n', '', MAJOR, 'removed'),
    ('a field of a one-line structure', 'aws/runtime.blood', 'pub x: u64, pub y: str }', 'pub x: u64, pub y: str, pub z: u64 }', MAJOR, 'added field without a default'),
    ('a variant of a one-line enum', 'aws/runtime.blood', '{ Red, Green(u64) }', '{ Red, Green(u64), Blue }', RULES, 'added variant'),
    ('a variant', 'aws/runtime.blood', '    Holding(u64, str)\n', '    Holding(u64, str)\n    Other(u64)\n', RULES, 'added variant'),
    ('what a variant holds', 'aws/runtime.blood', 'Holding(u64, str)', 'Holding(u64)', MAJOR, 'changed'),
    ('a variant goes', 'aws/runtime.blood', '    Holding(u64, str)\n', '', MAJOR, 'removed'),
    ('an operation without a body', 'aws/runtime.blood', '    fn close() { }\n', '    fn close() { }\n    fn open(name: str) -> u64 fails { Error }\n', MAJOR, 'added operation without a body'),
    ('an operation with a body', 'aws/runtime.blood', '    fn close() { }\n', '    fn close() { }\n    fn open(name: str) -> u64 fails { Error } { 0 }\n', ADDS, 'added'),
    ('an operation loses its body', 'aws/runtime.blood', '    fn close() { }\n', '    fn close()\n', MAJOR, 'lost its body'),
    ('a method of a trait without a body', 'aws/runtime.blood', '    fn area(s: Self) -> u64\n', '    fn area(s: Self) -> u64\n    fn edge(s: Self) -> u64\n', MAJOR, 'added operation without a body'),
    ('a Support operation without a body', 'aws/runtime.blood', '    fn frame(inner: Inner) -> Inner\n', '    fn frame(inner: Inner) -> Inner\n    /// Support. One more.\n    fn reframe(inner: Inner) -> Inner\n', MAJOR, 'Support members'),
    ('a need on a one-line function', 'aws/runtime.blood', 'pub fn one() -> u64 needs { Call }', 'pub fn one() -> u64 needs { Call, std.sys.Clock }', MAJOR, 'gained a need (std.sys.Clock)'),
    ('a first need', 'aws/runtime.blood', 'pub fn Point.sum<T: Shape>(p: Point, other: T) -> u64 {', 'pub fn Point.sum<T: Shape>(p: Point, other: T) -> u64 needs { Call } {', MAJOR, 'gained a need (Call)'),
    ('a need goes', 'aws/runtime.blood', 'pub fn one() -> u64 needs { Call } fails', 'pub fn one() -> u64 fails', MAJOR, 'its needs changed'),
    ('a fails on a line of its own', 'aws/runtime.blood', '    fails { Error } {\n    let s', '    fails { Error, std.os.Errno } {\n    let s', MAJOR, 'its fails changed'),
    ('a need of an operation on a line of its own', 'aws/runtime.blood', '        needs { std.sys.Clock }\n', '        needs { std.sys.Clock, std.sys.Random }\n', MAJOR, 'gained a need (std.sys.Random)'),
    ('a parameter', 'aws/runtime.blood', '    a: u64,\n', '    a: u64,\n    b: u64,\n', MAJOR, 'the signature changed'),
    ('a bound', 'aws/runtime.blood', 'Point.sum<T: Shape>', 'Point.sum<T: Shape + std.Json>', MAJOR, 'the signature changed'),
    ('what a layer needs', 'aws/runtime.blood', '): Call needs { std.sys.Clock } {', '): Call needs { std.sys.Clock, std.sys.Random } {', MAJOR, 'gained a need (std.sys.Random)'),
    ('a function goes', 'aws/runtime.blood', 'pub fn one()', 'priv fn one()', MAJOR, 'removed'),
    ('a function comes', 'aws/runtime.blood', 'priv fn helper() {}', 'pub fn helper() {}', ADDS, 'added'),
    ('a new type with a field without a default', 'aws/runtime.blood', 'priv fn helper() {}', 'pub struct New {\n    pub n: u64\n}', ADDS, 'part of a new type'),
    ('the value of a constant', 'aws/runtime.blood', 'pub const LIMIT: u64 = 10_000', 'pub const LIMIT: u64 = 20_000', MAJOR, 'changed'),
    ('the type of a constant', 'aws/runtime.blood', 'pub const LIMIT: u64 = 10_000', 'pub const LIMIT: u32 = 10_000', MAJOR, 'changed'),
    ('the version', 'aws/runtime.blood', '"1.2.3"', '"1.3.0"', None, ''),
    ('a bundle changes', 'aws/runtime.blood', '{ Call.Live, std.sys.Clock.Fixed }', '{ Call.Live }', MAJOR, 'changed'),
    ('a bundle goes', 'aws/runtime.blood', 'pub bundle Quiet', 'priv bundle Quiet', MAJOR, 'removed'),
    ('a stable code changes', 'aws/error.blood', '"Timeout"', '"TimedOut"', MAJOR, 'changed'),
    ('a code is no longer stable', 'aws/error.blood', '/// Stable. The time', '/// The time', MAJOR, 'changed'),
    ('a diagnostic code changes', 'aws/error.blood', '"Bad"', '"Worse"', RULES, 'a diagnostic error code was renamed'),
    ('the symbol of an extern operation', 'aws/crt/crt.blood', '"fixture_start"', '"fixture_begin"', MAJOR, 'the signature changed'),
    ('a default in another package', 'aws/crt/crt.blood', '30_000', '60_000', RULES, 'a default changed'),
    ('a Support field changes', 'aws/runtime.blood', '    pub more: Option<Inner> = .None', '    pub more: Vec<Inner> = []', None, ''),
    ('a Support field with a default comes', 'aws/runtime.blood', '    pub more: Option<Inner> = .None', '    pub more: Option<Inner> = .None\n    /// Support. One more.\n    pub most: Option<Inner> = .None', None, ''),
    ('a Support field without a default comes', 'aws/runtime.blood', '    pub more: Option<Inner> = .None', '    pub more: Option<Inner> = .None\n    /// Support. One more.\n    pub most: Inner', MAJOR, 'the number of Support members'),
    ('a field stops being Support', 'aws/runtime.blood', '    /// Support. With a default.\n    pub more: Option<Inner> = .None', '    /// With a default.\n    pub more: Option<Header> = .None', ADDS, 'added'),
    ('a field becomes Support', 'aws/runtime.blood', '    pub method: str\n', '    /// Support. Plumbing.\n    pub method: str\n', MAJOR, 'removed'),
    ('a Support variant changes', 'aws/runtime.blood', '    Wrapped(Inner)', '    Wrapped(Inner, u64)', None, ''),
    ('a Support variant comes', 'aws/runtime.blood', '    Wrapped(Inner)', '    Wrapped(Inner)\n    /// Support. One more.\n    Other(Inner)', None, ''),
    ('a variant becomes Support', 'aws/runtime.blood', '    Holding(u64, str)\n', '    /// Support. Plumbing.\n    Holding(u64, str)\n', MAJOR, 'removed'),
    ('a Support operation changes', 'aws/runtime.blood', '    fn unframe(inner: Inner) -> Inner { inner }', '    fn unframe(inner: Inner, n: u64) -> Inner { inner }', None, ''),
    ('a Support operation with a body comes', 'aws/runtime.blood', '    fn unframe(inner: Inner) -> Inner { inner }', '    fn unframe(inner: Inner) -> Inner { inner }\n    /// Support. One more.\n    fn reframe(inner: Inner) -> Inner { inner }', None, ''),
    ('an operation becomes Support', 'aws/runtime.blood', '    fn close() { }\n', '    /// Support. Plumbing.\n    fn close() { }\n', MAJOR, 'removed'),
    ('a method of a trait becomes Support', 'aws/runtime.blood', '    fn name(s: Self) -> str { "shape" }', '    /// Support. Plumbing.\n    fn name(s: Self) -> str { "shape" }', MAJOR, 'removed'),
    ('"Support." further down a doc comment marks nothing', 'aws/runtime.blood', '    /// Tries.\n', '    /// Tries.\n    /// Support. is not the first word here.\n', None, ''),
    ('Support changes', 'aws/query.blood', 'pub n: u64', 'pub n: u32', None, ''),
    ('aws.internal changes', 'aws/internal.blood', '-> u64', '-> u32', None, ''),
    ('a Support declaration changes', 'aws/runtime.blood', 'pub fn support_function(i: Inner) -> Inner', 'pub fn support_function() -> u64', None, ''),
    ('a body changes', 'aws/runtime.blood', '    p.x\n', '    p.x + 1\n', None, ''),
]

# (what is tried, text, its replacement, the finding that has to be named)
UNPROMISED = [
    ('a field of a Support type', '    /// Support. Which API it is for.\n', '', 'field aws.Request.api -> aws.Inner'),
    ('an optional field of a Support type', '    /// Support. With a default.\n', '', 'field aws.Request.more -> aws.Inner'),
    ('an operation with a Support type', '    /// Support. For the generated code.\n    fn frame', '    fn frame', 'op aws.Call.frame -> aws.Inner'),
    ('a function with a Support type', '/// Support. For the generated code.\npub fn support_function', 'pub fn support_function', 'fn aws.support_function -> aws.Inner'),
    ('a bound that is a Support trait', 'Point.sum<T: Shape>', 'Point.sum<T: Hidden>', 'fn aws.Point.sum -> aws.Hidden'),
    ('a need of a private type', 'pub fn one() -> u64 needs { Call }', 'pub fn one() -> u64 needs { Call, Secret }', 'fn aws.one -> aws.Secret'),
    ('a fails of a Support namespace', 'pub fn one() -> u64 needs { Call } fails { Error }', 'pub fn one() -> u64 needs { Call } fails { aws.query.Form }', 'fn aws.one -> aws.query.Form'),
    ('a variant that holds a Support type', 'Holding(u64, str)', 'Holding(u64, Inner)', 'variant aws.Kind.Holding -> aws.Inner'),
    ('a Support variant that loses its mark', '    /// Support. What the generated code alone makes.\n', '', 'variant aws.Kind.Wrapped -> aws.Inner'),
    ('a type of a generated package that is not checked in', 'pub x: u64, pub y: str }', 'pub x: u64, pub y: aws.gone.Queue }', 'field aws.Point.y -> aws.gone.Queue'),
    ('a type nobody declares', 'pub x: u64, pub y: str }', 'pub x: u64, pub y: Missing }', 'field aws.Point.y -> Missing'),
]


def self_test():
    import shutil, tempfile
    failed = []
    count = 0

    def tree(changes=()):
        root = tempfile.mkdtemp(prefix='check-surface.')
        for name, text in FIXTURE.items():
            for file, old, new in changes:
                if file == name:
                    if old not in text:
                        failed.append(f'the fixture {name} does not hold: {old!r}')
                    text = text.replace(old, new, 1)
            path = os.path.join(root, name)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, 'w', encoding='utf8') as f:
                f.write(text)
        os.makedirs(os.path.join(root, 'api'))
        return root

    def said(mode, root):
        lines = []
        status = run(mode, root, lines.append, lines.append)
        return status, '\n'.join(lines)

    base = tree()
    try:
        lines, findings = surface(base, PATTERNS)
        count += 1
        if lines != EXPECTED:
            failed.append('the surface of the fixture is not the expected one:')
            failed += ['    - ' + x for x in EXPECTED if x not in lines] + ['    + ' + x for x in lines if x not in EXPECTED]
        if findings:
            failed.append(f'the fixture has unpromised types: {findings}')
        status, text = said('check', base)
        count += 1
        if status != 1 or 'api/surface.txt is missing' not in text:
            failed.append(f'without api/surface.txt the check ended with {status}: {text}')
        status, text = said('update', base)
        status2, text2 = said('check', base)
        count += 1
        if status != 0 or status2 != 0 or not text2.startswith('ok: '):
            failed.append(f'--update then the check ended with {status} and {status2}: {text} {text2}')
        written = open(os.path.join(base, 'api/surface.txt'), encoding='utf8').read()
        for what, file, old, new, klass, words in MUTATIONS:
            root = tree([(file, old, new)])
            try:
                with open(os.path.join(root, 'api/surface.txt'), 'w', encoding='utf8') as f:
                    f.write(written)
                status, text = said('check', root)
                count += 1
                if klass is None:
                    if status != 0:
                        failed.append(f'{what}: the check ended with {status}, not 0:\n{text}')
                    continue
                differences = compare(EXPECTED, surface(root, PATTERNS)[0])
                if status != 1:
                    failed.append(f'{what}: the check ended with {status}, not 1')
                if not any(d[0] == klass and words in d[1] for d in differences):
                    failed.append(f'{what}: not reported as {klass} with "{words}":\n{text}')
                verdict = 'MAJOR' if klass == MAJOR else 'MINOR'
                if f'This needs a {verdict} version' not in text:
                    failed.append(f'{what}: the report does not ask for a {verdict} version:\n{text}')
            finally:
                shutil.rmtree(root)
        for what, old, new, finding in UNPROMISED:
            root = tree([('aws/runtime.blood', old, new)])
            try:
                said('update', root)
                status, text = said('check', root)
                count += 1
                if status != 1 or finding not in [f[0] for f in surface(root, PATTERNS)[1]] or 'neither promised nor from std' not in text:
                    failed.append(f'{what}: the check ended with {status} and does not name {finding}:\n{text}')
                with open(os.path.join(root, 'api/surface-unpromised.txt'), 'w', encoding='utf8') as f:
                    f.write('# known\n' + finding + '\n')
                status, text = said('check', root)
                count += 1
                if status != 1 or 'neither promised nor from std' not in text:
                    failed.append(f'{what}: a list of exceptions was written and the check ended with {status}: nothing may be tolerated\n{text}')
            finally:
                shutil.rmtree(root)
        root = tree([('aws/runtime.blood', 'pub fn one()', 'pub fn one(')])
        try:
            status, text = said('check', root)
            count += 1
            if status != 2:
                failed.append(f'a file that does not parse: the check ended with {status}, not 2:\n{text}')
        finally:
            shutil.rmtree(root)
    finally:
        shutil.rmtree(base)
    if failed:
        sys.stderr.write('\n'.join('self-test: ' + line for line in failed) + '\n')
        return 1
    print(f'ok: check-surface.sh reads every form of declaration and tells what a difference breaks ({count} cases)')
    return 0


if MODE == 'self-test':
    sys.exit(self_test())
sys.exit(run(MODE, ROOT, print, lambda line: sys.stderr.write(line + '\n')))
PY
