#!/bin/sh
# Says what an update of AWS's Smithy models does to programs written against the generated
# clients, and so which kind of release may carry it.
#
#   scripts/generate.sh --all --no-check OLD_MODELS OLD_OUT     # with the models as they were
#   scripts/generate.sh --all --no-check NEW_MODELS NEW_OUT     # with the models as they are
#   scripts/check-models-update.sh OLD_OUT NEW_OUT
#   scripts/check-models-update.sh --adds OLD_OUT NEW_OUT       # names what was added, too
#   scripts/check-models-update.sh --self-test
#
# OLD_OUT and NEW_OUT are directories with generated packages under aws/: what
# `scripts/generate.sh --all` writes, or two checkouts of this repository (the packages with a
# service.blood are compared, so `aws.crt` and `aws.s3transfer` are left out). Both have to be
# written by the same generator: a generator that names things differently is a change of the
# generator, not of the models, and every renamed declaration would be reported here.
#
# It compares the public declarations: structures and their members, enums and their
# variants, constants, the operations of the service, and functions. The exit status is the
# answer:
#
#   0  nothing changed, or the update only adds: a patch release may carry it.
#        Adding is: a package, a type, a constant, a function, an operation of a service
#        (every operation has a default body, so a layer that does not write it still
#        builds), a member with a default (a literal that leaves it out still builds), a
#        variant of an enum (the rule is to match with a `_` arm).
#   1  the update changes or removes something a program may name: it needs a minor release,
#      and its notes list every line this prints under "Changes or removes".
#        That is: a package, type, member, variant, constant, operation or function that
#        went; a member whose type changed (required to optional included); a member that
#        lost its default or came without one; an operation or function whose signature
#        changed.
#   2  it could not compare: a directory is missing or holds no generated package.
#
# It reads the sources and builds nothing. It needs python3. CI does not run it: it is run by
# hand when the pinned models move (codegen/index.blood), before the release is cut.
set -eu

usage() {
    echo "usage: scripts/check-models-update.sh [--adds] OLD_OUT NEW_OUT | --self-test" >&2
    exit 2
}

command -v python3 >/dev/null 2>&1 || { echo "scripts/check-models-update.sh needs python3" >&2; exit 2; }

self=$0
adds=no
if [ "${1:-}" = --self-test ]; then
    [ "$#" -eq 1 ] || usage
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    # Three trees of one tiny package: as it was, with additions only, and with changes.
    for tree in old adds changes; do mkdir -p "$dir/$tree/aws/demo"; done
    mkdir -p "$dir/adds/aws/extra" "$dir/changes/aws/demo"
    cat >"$dir/old/aws/demo/types.blood" <<'BLOOD'
namespace aws.demo

pub struct PutInput {
    pub name: str
    pub tag: Option<str> = .None
}

pub struct PutOutput {
    pub id: Option<str> = .None
}

pub enum Shape {
    Circle(u32)
    Square(u32)
    Unknown(aws.UnknownMember)
}

pub struct Mode {
    pub value: str
}

pub const Mode.FAST: Mode = Mode { value: "FAST" }

pub fn Shape.area(s: Shape) -> u32 {
    0
}
BLOOD
    cat >"$dir/old/aws/demo/service.blood" <<'BLOOD'
namespace aws.demo

pub service Demo {
    fn put(input: PutInput) -> PutOutput fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.put") }
    fn drop(input: PutInput) fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.drop") }
}
BLOOD
    cat >"$dir/adds/aws/demo/types.blood" <<'BLOOD'
namespace aws.demo

pub struct PutInput {
    pub name: str
    pub tag: Option<str> = .None
    pub colour: Option<str> = .None
}

pub struct PutOutput {
    pub id: Option<str> = .None
}

pub struct Extra {
    pub n: u32
}

pub enum Shape {
    Circle(u32)
    Square(u32)
    Triangle(u32)
    Unknown(aws.UnknownMember)
}

pub struct Mode {
    pub value: str
}

pub const Mode.FAST: Mode = Mode { value: "FAST" }
pub const Mode.SLOW: Mode = Mode { value: "SLOW" }

pub fn Shape.area(s: Shape) -> u32 {
    0
}

pub fn Shape.sides(s: Shape) -> u32 {
    0
}
BLOOD
    cat >"$dir/adds/aws/demo/service.blood" <<'BLOOD'
namespace aws.demo

pub service Demo {
    fn put(input: PutInput) -> PutOutput fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.put") }
    fn drop(input: PutInput) fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.drop") }
    fn list(input: PutInput) -> PutOutput fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.list") }
}
BLOOD
    cat >"$dir/adds/aws/extra/service.blood" <<'BLOOD'
namespace aws.extra

pub service Extra {
    fn ping() fails { aws.Error } { fail aws.internal.not_provided("aws.extra.Extra.ping") }
}
BLOOD
    cat >"$dir/changes/aws/demo/types.blood" <<'BLOOD'
namespace aws.demo

pub struct PutInput {
    pub name: Option<str> = .None
    pub size: u64
}

pub struct PutResult {
    pub id: Option<str> = .None
}

pub enum Shape {
    Circle(u32)
    Unknown(aws.UnknownMember)
}

pub struct Mode {
    pub value: str
}

pub fn Shape.area(s: Shape, scale: u32) -> u32 {
    0
}
BLOOD
    cat >"$dir/changes/aws/demo/service.blood" <<'BLOOD'
namespace aws.demo

pub service Demo {
    fn put(input: PutInput) -> PutResult fails { aws.Error } { fail aws.internal.not_provided("aws.demo.Demo.put") }
}
BLOOD
    failed=0
    expect() {
        # expect STATUS OLD NEW TEXT...: the status, and every TEXT is a line of the output.
        want=$1 old=$2 new=$3
        shift 3
        status=0
        "$self" --adds "$dir/$old" "$dir/$new" >"$dir/out" 2>&1 || status=$?
        if [ "$status" -ne "$want" ]; then
            echo "self-test: $old -> $new ended with $status, not $want" >&2
            failed=1
        fi
        for text in "$@"; do
            if ! grep -qxF -- "$text" "$dir/out"; then
                echo "self-test: $old -> $new does not say: $text" >&2
                failed=1
            fi
        done
    }
    expect 0 old old 'ok: nothing changed in 1 package'
    expect 0 old adds \
        '  new package: aws.extra' \
        '  new type: aws.demo.Extra' \
        '  new member with a default: aws.demo.PutInput.colour' \
        '  new variant: aws.demo.Shape.Triangle' \
        '  new constant: aws.demo.Mode.SLOW' \
        '  new operation: aws.demo.Demo.list' \
        '  new function: aws.demo.Shape.sides' \
        'ok: the update only adds (7 additions): a patch release may carry it'
    expect 1 old changes \
        '  type removed: aws.demo.PutOutput' \
        '  member removed: aws.demo.PutInput.tag' \
        '  required member became optional: aws.demo.PutInput.name: str' \
        '  new member without a default: aws.demo.PutInput.size: u64' \
        '  variant removed: aws.demo.Shape.Square' \
        '  constant removed: aws.demo.Mode.FAST' \
        '  operation removed: aws.demo.Demo.drop' \
        '  operation changed: aws.demo.Demo.put: (input: PutInput) -> PutOutput  =>  (input: PutInput) -> PutResult' \
        '  function changed: aws.demo.Shape.area: (s: Shape) -> u32  =>  (s: Shape, scale: u32) -> u32' \
        'The update changes or removes 9 declarations: it needs a minor release, and its notes list them.'
    expect 1 adds old '  package removed: aws.extra'
    expect 2 old missing
    [ "$failed" -eq 0 ] || exit 1
    echo "ok: check-models-update.sh tells additions from changes (5 comparisons)"
    exit 0
fi
if [ "${1:-}" = --adds ]; then
    adds=yes
    shift
fi
[ "$#" -eq 2 ] || usage
for dir in "$1" "$2"; do
    [ -d "$dir/aws" ] || { echo "check-models-update.sh: no generated packages at $dir (no aws/ in it)" >&2; exit 2; }
done

ADDS=$adds python3 - "$1" "$2" <<'PY'
import collections, os, re, sys


def packages(root):
    base = os.path.join(root, 'aws')
    return {d: os.path.join(base, d) for d in sorted(os.listdir(base))
            if os.path.isfile(os.path.join(base, d, 'service.blood'))}


class Surface:
    def __init__(self):
        self.structs = {}    # type -> {member: (type, has a default)}
        self.enums = {}      # type -> {variant}
        self.consts = set()
        self.ops = {}        # Service.operation -> (parameters, result)
        self.fns = {}        # function -> (parameters, result)


def surface(directory):
    s = Surface()
    for name in sorted(os.listdir(directory)):
        if not name.endswith('.blood') or name.endswith('_tests.blood') or name == 'package.blood':
            continue
        current = None
        kind = None
        namespace = ''
        for line in open(os.path.join(directory, name), encoding='utf8'):
            line = line.rstrip('\n')
            m = re.match(r'namespace (\S+)', line)
            if m:
                namespace = m.group(1)
                continue
            m = re.match(r'pub (?:linear )?struct (\w+)', line)
            if m:
                current, kind = f'{namespace}.{m.group(1)}', 'struct'
                s.structs[current] = {}
                if line.endswith('}'):
                    current = kind = None
                continue
            m = re.match(r'pub enum (\w+)', line)
            if m:
                current, kind = f'{namespace}.{m.group(1)}', 'enum'
                s.enums[current] = set()
                continue
            m = re.match(r'pub (?:shareable )?service (\w+)', line)
            if m:
                current, kind = f'{namespace}.{m.group(1)}', 'service'
                continue
            if line == '}':
                current = kind = None
                continue
            if kind == 'struct':
                m = re.match(r'    pub (?:r#)?(\w+): (.*?)( = .*)?$', line)
                if m:
                    s.structs[current][m.group(1)] = (m.group(2), m.group(3) is not None)
            elif kind == 'enum':
                m = re.match(r'    (\w+)', line)
                if m:
                    s.enums[current].add(m.group(1))
            elif kind == 'service':
                m = re.match(r'    fn (?:r#)?(\w+)\((.*?)\)(?: -> (.*?))?(?: needs \{.*?\})? fails', line)
                if m:
                    s.ops[f'{current}.{m.group(1)}'] = (m.group(2), m.group(3) or '()')
            m = re.match(r'pub const ([\w.]+):', line)
            if m:
                s.consts.add(f'{namespace}.{m.group(1)}')
            m = re.match(r'pub fn (?:r#)?([\w.]+)((?:<[^(]*>)?\(.*\))(?: -> (.*?))?(?: needs| fails| \{)', line)
            if m:
                s.fns[f'{namespace}.{m.group(1)}'] = (m.group(2)[1:-1] if m.group(2).startswith('(') else m.group(2), m.group(3) or '()')
    return s


def compare(old, new, adds, breaks):
    for t, members in old.structs.items():
        if t not in new.structs:
            breaks['type removed'].append(t)
            continue
        now = new.structs[t]
        for member, (ty, default) in members.items():
            if member not in now:
                breaks['member removed'].append(f'{t}.{member}')
                continue
            new_ty, new_default = now[member]
            if new_ty != ty:
                if new_ty == f'Option<{ty}>':
                    breaks['required member became optional'].append(f'{t}.{member}: {ty}')
                elif ty == f'Option<{new_ty}>':
                    breaks['optional member became required'].append(f'{t}.{member}: {new_ty}')
                else:
                    breaks['member changed type'].append(f'{t}.{member}: {ty}  =>  {new_ty}')
            elif default and not new_default:
                breaks['member lost its default'].append(f'{t}.{member}')
        for member, (ty, default) in now.items():
            if member not in members:
                if default:
                    adds['new member with a default'].append(f'{t}.{member}')
                else:
                    breaks['new member without a default'].append(f'{t}.{member}: {ty}')
    for t in new.structs:
        if t not in old.structs:
            adds['new type'].append(t)
    for e, variants in old.enums.items():
        if e not in new.enums:
            breaks['type removed'].append(e)
            continue
        for v in sorted(variants - new.enums[e]):
            breaks['variant removed'].append(f'{e}.{v}')
        for v in sorted(new.enums[e] - variants):
            adds['new variant'].append(f'{e}.{v}')
    for e in new.enums:
        if e not in old.enums:
            adds['new type'].append(e)
    for c in sorted(old.consts - new.consts):
        # The constants of a type that went are said with the type.
        owner = c.rsplit('.', 1)[0]
        if owner in old.structs and owner not in new.structs:
            continue
        breaks['constant removed'].append(c)
    for c in sorted(new.consts - old.consts):
        adds['new constant'].append(c)
    for table, what in ((lambda x: x.ops, 'operation'), (lambda x: x.fns, 'function')):
        before, after = table(old), table(new)
        for name, sig in before.items():
            if name not in after:
                breaks[f'{what} removed'].append(name)
            elif after[name] != sig:
                breaks[f'{what} changed'].append(f'{name}: ({sig[0]}) -> {sig[1]}  =>  ({after[name][0]}) -> {after[name][1]}')
        for name in after:
            if name not in before:
                adds[f'new {what}'].append(name)


old_root, new_root = sys.argv[1], sys.argv[2]
old_packages, new_packages = packages(old_root), packages(new_root)
if not old_packages or not new_packages:
    empty = old_root if not old_packages else new_root
    sys.stderr.write(f'check-models-update.sh: no generated package (a directory with a service.blood) under {empty}/aws\n')
    sys.exit(2)

adds = collections.defaultdict(list)
breaks = collections.defaultdict(list)
for name in old_packages:
    if name not in new_packages:
        breaks['package removed'].append(f'aws.{name}')
for name in new_packages:
    if name not in old_packages:
        adds['new package'].append(f'aws.{name}')
for name in old_packages:
    if name in new_packages:
        compare(surface(old_packages[name]), surface(new_packages[name]), adds, breaks)

added = sum(len(v) for v in adds.values())
broken = sum(len(v) for v in breaks.values())
plural = lambda n, word: f'{n} {word}' + ('' if n == 1 else 's')
if added == 0 and broken == 0:
    print(f'ok: nothing changed in {plural(len(old_packages), "package")}')
    sys.exit(0)
if added:
    print(f'Adds ({added}):')
    for kind in sorted(adds):
        if os.environ.get('ADDS') == 'yes':
            for item in sorted(adds[kind]):
                print(f'  {kind}: {item}')
        else:
            print(f'  {kind}: {len(adds[kind])}')
if broken:
    print(f'Changes or removes ({broken}):')
    for kind in sorted(breaks):
        for item in sorted(breaks[kind]):
            print(f'  {kind}: {item}')
    print(f'The update changes or removes {plural(broken, "declaration")}: it needs a minor release, and its notes list them.')
    sys.exit(1)
print(f'ok: the update only adds ({plural(added, "addition")}): a patch release may carry it')
PY
