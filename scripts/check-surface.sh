#!/bin/sh
# Checks that the public surface the compatibility promise covers is the one written down
# in api/surface.txt.
#
#   scripts/check-surface.sh            # compares; fails with the difference when there is one
#   scripts/check-surface.sh --update   # writes api/surface.txt from the sources
#   scripts/check-surface.sh --print    # prints the surface, and changes nothing
#
# The surface is every `pub` declaration of the hand-written packages (`aws`, `aws.crt`,
# `aws.s3transfer`: the files aws/*.blood, aws/crt/*.blood and aws/s3transfer/*.blood that
# are not tests), one line each, sorted, except what is "support":
#
#   - a declaration whose doc comment starts with `Support.`;
#   - a function `Type.name` of a type whose doc comment starts with `Support.`;
#   - everything in a namespace whose `namespace` line has a doc comment that starts with
#     `Support.` in front of it (aws.cbor, aws.checksum, aws.eventstream, aws.jmespath,
#     aws.query, aws.rules, aws.sigv4, aws.xml);
#   - everything in `aws.internal`.
#
# Support is documented and usable, and may change in a minor version. The generated
# packages are not in the file: what a models update does to them is what
# scripts/check-models-update.sh says.
#
# A line is the declaration as a caller meets it:
#
#   const NAME: type                      and, in aws.error, the value and `stable` or
#                                         `diagnostic`: the value of a code is what a program
#                                         compares with
#   fn / layer                            the signature, with what it needs and how it fails
#   struct, then `field` for each `pub`   the type of the field, and `= ..` when it has a
#   member                                default (so a literal may leave it out)
#   enum, then `variant` for each one     with what the variant holds
#   service / trait, then `op` for each   the signature, and `{ .. }` when it has a default
#   function                              body (so a layer may leave it out)
#
# When this fails, a declaration that programs may use was added, changed or removed. Adding
# is always allowed. Changing or removing one is a breaking change, which the compatibility
# policy keeps for a major version. If the difference is meant, run it with --update and commit
# api/surface.txt with the change, so that the review sees both. If the declaration is not
# meant for programs, start its doc comment with `Support.` instead.
#
# Needs python3 and nothing else: it reads the sources and does not build them.
set -eu

cd "$(dirname "$0")/.."

mode=check
case "${1:-}" in
  '') ;;
  --update) mode=update ;;
  --print) mode=print ;;
  *) echo "usage: scripts/check-surface.sh [--update | --print]" >&2; exit 2 ;;
esac

command -v python3 >/dev/null 2>&1 || { echo "scripts/check-surface.sh needs python3" >&2; exit 2; }

listed=$(mktemp)
trap 'rm -f "$listed"' EXIT

python3 - >"$listed" <<'PY'
import glob, re, sys

FILES = sorted(f for pattern in ('aws/*.blood', 'aws/crt/*.blood', 'aws/s3transfer/*.blood')
               for f in glob.glob(pattern)
               if not f.endswith('_tests.blood') and not f.endswith('/package.blood'))
ITEM = re.compile(r'pub ((?:shareable |linear |extern )*)(const|fn|layer|struct|enum|trait|service) (?:r#)?([\w.]+)')


def balanced(text):
    return text.count('(') == text.count(')') and text.count('[') == text.count(']')


def squeeze(text):
    text = re.sub(r'\s+', ' ', text).strip()
    return text.replace('( ', '(').replace(', )', ')').replace(' )', ')')


def doc_before(lines, i):
    """The doc comment of the declaration at line `i`, attributes skipped."""
    j = i
    while j > 0 and lines[j - 1].startswith('@'):
        j -= 1
    # An attribute may span lines: go up to the line that opens it.
    while j > 0 and not lines[j - 1].startswith('///') and lines[j - 1].startswith((' ', ')')) and lines[j - 1].strip():
        j -= 1
        while j > 0 and lines[j - 1].startswith('@'):
            j -= 1
    k = j
    while k > 0 and lines[k - 1].startswith('///'):
        k -= 1
    return [line[3:].strip() for line in lines[k:j]]


def is_support(doc):
    return bool(doc) and doc[0].startswith('Support.')


def scan(path):
    """Yields (namespace, namespace_is_support, kind, modifiers, name, doc, start, end)."""
    lines = open(path, encoding='utf8').read().split('\n')
    namespace = ''
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith('namespace '):
            namespace = line[len('namespace '):].strip()
            yield ('namespace', namespace, is_support(doc_before(lines, i)))
            i += 1
            continue
        m = ITEM.match(line)
        if not m:
            i += 1
            continue
        end = i
        if m.group(2) == 'const':
            pass
        elif not line.rstrip().endswith('}'):
            # The declaration runs to the line that is `}` alone.
            while end + 1 < len(lines) and lines[end] != '}':
                end += 1
        yield ('item', namespace, m.group(2), m.group(1).split(), m.group(3), doc_before(lines, i), lines[i:end + 1])
        i = end + 1


def signature(body):
    """The lines of a function or layer up to the `{` that opens its body."""
    text = ''
    for line in body:
        text += ' ' + line.strip()
        if balanced(text) and text.rstrip().endswith('{'):
            return squeeze(text.rstrip()[:-1])
        if balanced(text) and text.rstrip().endswith('}'):
            # A body on the line of the signature.
            return squeeze(text[:text.index(' {')] if ' {' in text else text)
    return squeeze(text)


def members(body):
    """The member lines of a struct, enum, trait or service, each joined to one line."""
    out = []
    i = 1
    while i < len(body) - 1:
        line = body[i]
        if not line.startswith('    ') or line.startswith('     ') or line.strip().startswith(('//', '@')):
            i += 1
            continue
        text = line.strip()
        while not balanced(text) and i + 1 < len(body) - 1:
            i += 1
            text += ' ' + body[i].strip()
        # What is left of a function's line without its clauses is its default body, if any.
        bare = re.sub(r' (?:needs|fails) \{[^{}]*\}', '', text)
        has_body = '{' in bare
        if text.endswith('{') and has_body:
            # The body runs to the line that closes it.
            while i + 1 < len(body) - 1 and body[i] != '    }':
                i += 1
        if has_body:
            cut = re.match(r'(.*?(?: (?:needs|fails) \{[^{}]*\})*) \{', text)
            text = cut.group(1) if cut else text
        out.append((squeeze(text), has_body))
        i += 1
    return out


scanned = [entry for path in FILES for entry in scan(path)]
support_namespaces = {'aws.internal'} | {e[1] for e in scanned if e[0] == 'namespace' and e[2]}
support_types = {f'{e[1]}.{e[4]}' for e in scanned
                 if e[0] == 'item' and e[2] in ('struct', 'enum', 'trait', 'service') and is_support(e[5])}

out = []
for e in scanned:
    if e[0] != 'item':
        continue
    _, namespace, kind, modifiers, name, doc, body = e
    if namespace in support_namespaces or is_support(doc):
        continue
    full = f'{namespace}.{name}'
    words = ' '.join(m for m in modifiers if m != 'shareable')
    lead = f'{words} {kind}'.strip()
    if kind == 'const':
        m = re.match(r'pub const [\w.]+: (.*?) = (.*)$', body[0])
        if namespace == 'aws.error':
            mark = 'stable' if doc and doc[0].startswith('Stable.') else 'diagnostic'
            out.append(f'const {full}: {m.group(1)} = {m.group(2)} {mark}')
        else:
            out.append(f'const {full}: {m.group(1)}')
    elif kind in ('fn', 'layer'):
        if '.' in name and f'{namespace}.{name.split(".")[0]}' in support_types:
            continue
        text = signature(body)
        text = re.sub(r'^pub (?:fn|layer) (?:r#)?[\w.]+', '', text)
        out.append(f'{kind} {full}{text}')
    else:
        head = re.sub(r'\s*\{.*$', '', body[0])
        generics = re.sub(r'^pub (?:\w+ )*' + kind + r' (?:r#)?[\w.]+', '', head)
        out.append(f'{lead} {full}{squeeze(generics)}'.rstrip())
        if len(body) == 1:
            continue
        for text, has_body in members(body):
            if kind == 'struct':
                m = re.match(r'pub (?:r#)?(\w+): (.*?)( = .*)?$', text)
                if m:
                    out.append(f'field {full}.{m.group(1)}: {m.group(2)}' + (' = ..' if m.group(3) else ''))
            elif kind == 'enum':
                m = re.match(r'(\w+)(.*)$', text)
                if m:
                    out.append(f'variant {full}.{m.group(1)}{m.group(2).rstrip(",")}')
            else:
                m = re.match(r'(priv )?fn (?:r#)?(\w+)(.*)$', text)
                if m and not m.group(1):
                    out.append(f'op {full}.{m.group(2)}{m.group(3)}' + (' { .. }' if has_body else ''))

lines = sorted(set(out))
if len(lines) != len(out):
    seen = set()
    for line in out:
        if line in seen:
            sys.exit(f'scripts/check-surface.sh: two declarations give the same line: {line}')
        seen.add(line)
print('\n'.join(lines))
PY

header='# The public surface the compatibility promise covers: see scripts/check-surface.sh, which
# writes this file (--update) and which CI runs to compare it with the sources.'

case "$mode" in
  print) cat "$listed" ;;
  update)
    { printf '%s\n' "$header"; cat "$listed"; } >api/surface.txt
    echo "ok: api/surface.txt has $(wc -l <"$listed" | tr -d ' ') declarations"
    ;;
  check)
    [ -f api/surface.txt ] || { echo "api/surface.txt is missing: scripts/check-surface.sh --update writes it" >&2; exit 1; }
    if { printf '%s\n' "$header"; cat "$listed"; } | diff -u api/surface.txt - >"$listed.diff"; then
      rm -f "$listed.diff"
      echo "ok: the public surface is api/surface.txt ($(wc -l <"$listed" | tr -d ' ') declarations)"
    else
      echo "The public surface differs from api/surface.txt (- what the file says, + what the sources say):" >&2
      grep '^[-+][^-+]' "$listed.diff" >&2 || true
      rm -f "$listed.diff"
      echo >&2
      echo "A line that is only added: run scripts/check-surface.sh --update and commit api/surface.txt." >&2
      echo "A line that changed or went: that breaks programs. If it is meant, it needs a major version" >&2
      echo "(or the declaration was never meant for programs: start its doc comment with 'Support.')." >&2
      exit 1
    fi
    ;;
esac
