"""Reads the public declarations of Blood sources, one fact a line.

scripts/check-surface.sh (the hand-written packages) and scripts/check-models-update.sh (the
generated ones) both use it, so that the two compare the same things: modifiers, derived
traits, implementations, the types and defaults of fields, what variants hold, the values of
constants, and whole signatures with their `needs` and `fails`. check-surface.sh describes
the lines. It reads the sources and builds nothing.
"""
import glob, os, re

KINDS = ('const', 'fn', 'layer', 'struct', 'enum', 'trait', 'service', 'bundle', 'impl')
MODIFIERS = ('shareable', 'linear', 'extern')
HEAD = re.compile(r'(?:(pub|priv) )?((?:(?:shareable|linear|extern) )*)(const|fn|layer|struct|enum|trait|service|bundle|impl)\b')
NAME = r'((?:r#)?\w+(?:\.(?:r#)?\w+)*)'
CHAIN = re.compile(r'(?<![\w.#])(?:r#)?[A-Za-z_]\w*(?:\.(?:r#)?[A-Za-z_]\w*)*')
# The value of these is expected to move with every release, so only their type is kept.
VALUE_FREE = {'aws.VERSION'}
# Names every Blood program has without writing where they come from.
BUILTIN = {'Option', 'Vec', 'Map', 'Set', 'Box', 'Self', 'Result', 'Task', 'Fn', 'Copy', 'Eq', 'Default',
           'Shareable', 'Show', 'Ord', 'Hash', 'Clone', 'Some', 'None'}

class Unreadable(Exception):
    pass


TOKEN = re.compile(r'//|"|\'|(?<![A-Za-z0-9_])r#*"')
IN_STRING = re.compile(r'\\|\$|"')


def mask(src):
    """Two copies of `src` of the same length: one without comments, one without comments,
    strings and character literals (blanks in their place, newlines kept)."""
    n = len(src)
    code, bare = [], []
    done = 0

    def blanks(a, b):
        return re.sub(r'[^\n]', ' ', src[a:b])

    def string_end(i):
        # `i` is at the quote that opens a string: the index after the one that closes it.
        if src.startswith('"""', i):
            close, j = '"""', i + 3
        else:
            close, j = '"', i + 1
        while True:
            m = IN_STRING.search(src, j)
            if not m:
                return n
            j = m.start()
            c = src[j]
            if c == '\\':
                j += 2
            elif c == '$':
                if src.startswith('$$', j):
                    j += 2
                elif src.startswith('${', j):
                    j = expression_end(j + 2)
                else:
                    j += 1
            elif src.startswith(close, j):
                return j + len(close)
            else:
                j += 1

    def expression_end(j):
        # Inside `${`: the index after the `}` that closes it.
        depth = 1
        while j < n:
            c = src[j]
            if c == '"':
                j = string_end(j)
                continue
            if c == '{':
                depth += 1
            elif c == '}':
                depth -= 1
                if depth == 0:
                    return j + 1
            j += 1
        return n

    i = 0
    while True:
        m = TOKEN.search(src, i)
        if not m:
            break
        i = m.start()
        token = m.group(0)
        comment = token == '//'
        if comment:
            j = src.find('\n', i)
            j = n if j < 0 else j
        elif token[0] == 'r':
            hashes = len(token) - 2
            j = src.find('"' + '#' * hashes, m.end())
            j = n if j < 0 else j + 1 + hashes
        elif token == '"':
            j = string_end(i)
        elif src.startswith('\\', i + 1) and src[i + 3:i + 4] == "'":
            j = i + 4
        elif src[i + 2:i + 3] == "'":
            j = i + 3
        else:
            i += 1
            continue
        code.append(src[done:i])
        bare.append(src[done:i])
        code.append(blanks(i, j) if comment else src[i:j])
        bare.append(blanks(i, j))
        done = i = j
    code.append(src[done:])
    bare.append(src[done:])
    return ''.join(code), ''.join(bare)


def squeeze(text):
    text = re.sub(r'\s+', ' ', text).strip()
    text = text.replace('( ', '(').replace(', )', ')').replace(' )', ')')
    return text.replace('[ ', '[').replace(', ]', ']').replace(' ]', ']')


def close_of(bare, i):
    """The index of the bracket that closes the one at `i`."""
    depth = 0
    for j in range(i, len(bare)):
        c = bare[j]
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
            if depth == 0:
                return j
    raise Unreadable('a bracket is never closed')


def fn_head(bare, start, limit):
    """A function or a layer from `start`: (where its signature ends, whether it has a body,
    where it ends). The signature keeps its `needs` and `fails` clauses whole, on however many
    lines they are written."""
    depth = 0
    i = start
    while i < limit:
        c = bare[i]
        if c in '([':
            depth += 1
        elif c in ')]':
            depth -= 1
        elif c == '{':
            end = close_of(bare, i)
            if depth == 0:
                before = re.search(r'(\w+)\s*$', bare[start:i])
                if not (before and before.group(1) in ('needs', 'fails')):
                    return i, True, end + 1
            i = end
        elif c == '\n' and depth == 0:
            rest = bare[i + 1:limit].lstrip()
            if not rest.startswith(('needs', 'fails', '->', '{', '=', 'where')):
                return i, False, i
        i += 1
    return limit, False, limit


def pieces(bare, start, end):
    """The members between `start` and `end`, split where a line or a comma ends one. A comma
    inside brackets, `Map<str, T>` included, splits nothing."""
    out = []
    depth = angle = 0
    begin = start
    for i in range(start, end):
        c = bare[i]
        if c in '([{':
            depth += 1
        elif c in ')]}':
            depth -= 1
        elif c == '<' and (bare[i - 1].isalnum() or bare[i - 1] == '_'):
            angle += 1
        elif c == '>' and angle > 0 and bare[i - 1] not in '-=':
            angle -= 1
        elif c == '\n' and depth == 0:
            out.append((begin, i))
            begin = i + 1
            angle = 0
        elif c == ',' and depth == 0 and angle == 0:
            out.append((begin, i))
            begin = i + 1
    out.append((begin, end))
    return [(a, b) for a, b in out if bare[a:b].strip()]


def type_parameters(text):
    """The names a `<...>` list at the front of `text` introduces, and the list itself."""
    text = text.lstrip()
    if not text.startswith('<'):
        return set(), ''
    depth = 0
    for j, c in enumerate(text):
        if c == '<':
            depth += 1
        elif c == '>' and text[j - 1] != '-':
            depth -= 1
            if depth == 0:
                break
    inner = text[1:j]
    names, depth, begin = set(), 0, 0
    for k, c in enumerate(inner + ','):
        if c in '<([':
            depth += 1
        elif c in '>)]':
            depth -= 1
        elif c == ',' and depth == 0:
            m = re.match(r'\s*(\w+)', inner[begin:k])
            if m:
                names.add(m.group(1))
            begin = k + 1
    return names, text[:j + 1]


class File:
    def __init__(self, path, shown):
        self.shown = shown
        self.src = open(path, encoding='utf8').read()
        self.code, self.bare = mask(self.src)
        self.starts = [0]
        self.depth = [0]
        depth = 0
        for text in self.bare.split('\n'):
            self.starts.append(self.starts[-1] + len(text) + 1)
            depth += text.count('(') + text.count('[') + text.count('{') - text.count(')') - text.count(']') - text.count('}')
            self.depth.append(depth)
        self.depth.pop()
        self.final = depth

    def line(self, k):
        return self.src[self.starts[k]:self.starts[k + 1] - 1]

    def line_of(self, offset):
        lo, hi = 0, len(self.starts) - 1
        while lo + 1 < hi:
            mid = (lo + hi) // 2
            if self.starts[mid] <= offset:
                lo = mid
            else:
                hi = mid
        return lo

    def above(self, k, base):
        """The doc comment and the attributes written over line `k`, which is at depth `base`."""
        doc, attrs = [], []
        j = k - 1
        while j >= 0:
            text = self.line(j).strip()
            if text.startswith('///'):
                doc.insert(0, text[3:].strip())
                j -= 1
                continue
            if doc:
                break
            if text.startswith('@') and self.depth[j] == base:
                attrs.insert(0, squeeze(self.code[self.starts[j]:self.starts[j + 1] - 1]))
                j -= 1
                continue
            if text.startswith((')', ']')) and self.depth[j] == base + 1:
                # The last line of an attribute written on several lines.
                top = j
                while top >= 0 and self.depth[top] != base:
                    top -= 1
                if top < 0 or not self.line(top).strip().startswith('@'):
                    break
                attrs.insert(0, squeeze(self.code[self.starts[top]:self.starts[j + 1] - 1]))
                j = top - 1
                continue
            break
        return doc, attrs

    def items(self):
        """Yields ('namespace', name, doc) and
        ('item', namespace, visibility, modifiers, kind, doc, attrs, start, end)."""
        namespace = ''
        k = 0
        count = len(self.starts) - 1
        while k < count:
            text = self.line(k)
            if self.depth[k] != 0 or not text.strip() or text[0] in ' \t' or text.startswith(('//', '@')):
                k += 1
                continue
            last = k
            while last + 1 < count and (self.depth[last + 1] > 0 or (self.line(last + 1)[:1] in (' ', '\t') and self.bare[self.starts[last + 1]:self.starts[last + 2] - 1].strip())):
                last += 1
            start, end = self.starts[k], self.starts[last + 1] - 1
            doc, attrs = self.above(k, 0)
            if text.startswith('namespace '):
                namespace = text[len('namespace '):].strip()
                yield ('namespace', namespace, doc)
            else:
                m = HEAD.match(self.bare, start, end)
                if not m:
                    raise Unreadable(f'{self.shown}:{k + 1}: not a declaration this script knows: {text}')
                yield ('item', namespace, m.group(1) or 'pub', m.group(2).split(), m.group(3), doc, attrs, m.end(), end)
            k = last + 1
        if self.final != 0:
            raise Unreadable(f'{self.shown}: its brackets do not balance')


def derived(attrs):
    out = []
    for attr in attrs:
        m = re.match(r'@derive\((.*)\)$', attr)
        if m:
            out += [squeeze(t) for t in re.split(r',(?![^(]*\))', m.group(1)) if t.strip()]
    return out


def surface(root, patterns, promise=True):
    """(the lines of the surface, the promised signatures that name a type that is not promised).

    With `promise`, `Support.` markers and `aws.internal` take declarations out, and the
    signatures that stay are checked for the types they name. The marker is the first word
    of a doc comment: of a namespace, of a declaration, or of one member (a field, a variant,
    a function of a trait or service), which then leaves alone. A type of a checked-in
    generated package (`aws.s3.X`, known by its `aws/s3/service.blood`) is neither listed nor
    a finding: the promise for generated code covers it, and check-models-update.sh compares
    it. Without `promise` every `pub` declaration is listed, as for a generated package."""
    files = sorted(f for pattern in patterns for f in glob.glob(os.path.join(root, pattern))
                   if not f.endswith('_tests.blood') and not f.endswith('/package.blood'))
    generated = {'aws.' + os.path.basename(os.path.dirname(f))
                 for f in glob.glob(os.path.join(root, 'aws/*/service.blood'))}
    decls = []
    for path in files:
        f = File(path, os.path.relpath(path, root))
        for entry in f.items():
            decls.append((f, entry))

    def is_support(doc):
        return promise and bool(doc) and doc[0].startswith('Support.')

    support_namespaces = {'aws.internal'} if promise else set()
    types = {}        # full name -> 'promised' | 'support' | 'private'
    consts = set()
    type_params = {}
    for f, e in decls:
        if e[0] == 'namespace' and is_support(e[2]):
            support_namespaces.add(e[1])
    for f, e in decls:
        if e[0] != 'item':
            continue
        _, namespace, visibility, modifiers, kind, doc, attrs, at, end = e
        m = re.match(r'\s*' + NAME, f.bare[at:end])
        if kind in ('struct', 'enum', 'trait', 'service') and m:
            full = f'{namespace}.{m.group(1).replace("r#", "")}'
            types[full] = ('private' if visibility == 'priv' else
                           'support' if namespace in support_namespaces or is_support(doc) else 'promised')
            type_params[full] = type_parameters(f.bare[at + m.end():end])[0]
        elif kind == 'const' and m:
            consts.add(f'{namespace}.{m.group(1)}')

    out = []
    findings = []

    def named(namespace, text, parameters):
        """The types `text` names that a program is not promised: (name, why)."""
        bad = []
        for m in CHAIN.finditer(text):
            parts = m.group(0).replace('r#', '').split('.')
            upper = next((i for i, p in enumerate(parts) if p[:1].isupper()), None)
            if upper is None:
                continue
            chain = parts[:upper + 1]
            if len(chain) == 1:
                name = chain[0]
                if name in parameters:
                    continue
                full = f'{namespace}.{name}'
                if full in consts:
                    continue
                if full not in types:
                    if name not in BUILTIN:
                        bad.append((name, 'is declared nowhere this script reads'))
                    continue
            else:
                full = '.'.join(chain)
                if chain[0] == 'std' or full in consts:
                    continue
                if '.'.join(chain[:-1]) in generated:
                    continue
                if full not in types:
                    bad.append((full, 'is declared nowhere this script reads'))
                    continue
            if types[full] != 'promised':
                bad.append((full, 'is Support' if types[full] == 'support' else 'is private'))
        return bad

    def check(line, namespace, text, parameters):
        if not promise:
            return
        seen = set()
        for name, why in named(namespace, text, parameters):
            if name not in seen:
                seen.add(name)
                key = re.match(r'(?:(?:shareable|linear|extern) )*\w+ [\w.]+', line).group(0)
                findings.append((f'{key} -> {name}', f'{line}   <-- {name} {why}'))

    for f, e in decls:
        if e[0] != 'item':
            continue
        _, namespace, visibility, modifiers, kind, doc, attrs, at, end = e
        code, bare = f.code, f.bare
        if kind == 'impl':
            # impl<T: Bound> Trait for Type { ... }
            brace = bare.find('{', at, end)
            head = squeeze(code[at:brace if brace >= 0 else end])
            parameters, generics = type_parameters(head)
            m = re.match(r'(.+?) for (.+)$', head[len(generics):].strip())
            if not m:
                continue    # methods of a type: each is a declaration of its own
            trait, target = m.group(1), m.group(2)

            def full_of(name):
                base = re.match(r'[\w.#]+', name).group(0).replace('r#', '')
                if '.' not in base:
                    return f'{namespace}.{base}' if f'{namespace}.{base}' in types else base
                return base
            trait_full, target_full = full_of(trait), full_of(target)

            def promised(full):
                return types.get(full) == 'promised'

            def outside(full):
                return full.startswith('std.') or '.' not in full
            if (promised(trait_full) or outside(trait_full)) and (promised(target_full) or (outside(target_full) and promised(trait_full))):
                shown_trait = trait_full + trait[len(re.match(r'[\w.#]+', trait).group(0)):]
                shown_target = target_full + target[len(re.match(r'[\w.#]+', target).group(0)):]
                out.append(squeeze(f'impl{generics} {shown_trait} for {shown_target}'))
            continue
        if visibility == 'priv' or namespace in support_namespaces or is_support(doc):
            continue
        m = re.match(r'\s*' + NAME, bare[at:end])
        if not m:
            raise Unreadable(f'{f.shown}:{f.line_of(at) + 1}: a {kind} without a name')
        name = m.group(1).replace('r#', '')
        full = f'{namespace}.{name}'
        after = at + m.end()
        lead = ' '.join(modifiers + [kind])
        if kind == 'const':
            m = re.match(r'\s*:\s*(.*?)\s=\s(.*)$', squeeze(code[after:end]))
            if not m:
                raise Unreadable(f'{f.shown}:{f.line_of(at) + 1}: a constant this script cannot read')
            line = f'const {full}: {m.group(1)}'
            check(line, namespace, squeeze(bare[after:end]).split(' = ')[0], set())
            if promise and namespace == 'aws.error':
                mark = 'stable' if doc and doc[0].startswith('Stable.') else 'diagnostic'
                line += f' = {m.group(2)} {mark}'
            elif not (promise and full in VALUE_FREE):
                line += f' = {m.group(2)}'
            out.append(line)
        elif kind == 'bundle':
            out.append(f'{lead} {full}{squeeze(code[after:end])}'.replace(f'{full}=', f'{full} ='))
        elif kind in ('fn', 'layer'):
            if '.' in name and types.get(f'{namespace}.{name.split(".")[0]}') == 'support':
                continue
            stop, _, _ = fn_head(bare, after, end)
            line = f'{lead} {full}{squeeze(code[after:stop])}'
            parameters, _ = type_parameters(bare[after:stop])
            owner = f'{namespace}.{name.rsplit(".", 1)[0]}' if '.' in name else ''
            check(line, namespace, bare[after:stop], parameters | type_params.get(owner, set()))
            out.append(line)
        else:
            brace = bare.find('{', after, end)
            head_end = brace if brace >= 0 else end
            generics = squeeze(code[after:head_end])
            parameters, _ = type_parameters(bare[after:head_end])
            line = f'{lead} {full}{generics}'
            check(line, namespace, bare[after:head_end], parameters)
            out.append(line)
            for trait in derived(attrs):
                out.append(f'derive {full}: {trait}')
            if brace < 0:
                continue
            close = close_of(bare, brace)
            if kind == 'struct':
                hidden = support = 0
                for a, b in pieces(bare, brace + 1, close):
                    if bare[a:b].lstrip().startswith('@'):
                        continue
                    text = squeeze(code[a:b])
                    m = re.match(r'(?:(pub|priv) )?(?:r#)?(\w+): (.*?)(?: = (.*))?$', text)
                    if not m:
                        raise Unreadable(f'{f.shown}:{f.line_of(a) + 1}: a field this script cannot read: {text}')
                    member_doc, _ = f.above(f.line_of(a + len(bare[a:b]) - len(bare[a:b].lstrip())), 1)
                    if m.group(1) == 'priv':
                        hidden += m.group(4) is None
                    elif is_support(member_doc):
                        support += m.group(4) is None
                    else:
                        line = f'field {full}.{m.group(2)}: {m.group(3)}' + (f' = {m.group(4)}' if m.group(4) is not None else '')
                        check(line, namespace, squeeze(bare[a:b]).split(' = ')[0].split(': ', 1)[1], parameters)
                        out.append(line)
                if hidden:
                    out.append(f'private {full}: has private fields without a default, so no program writes a literal of it')
                if support:
                    out.append(f'support {full}: {support} Support field(s) without a default')
            elif kind == 'enum':
                for a, b in pieces(bare, brace + 1, close):
                    if bare[a:b].lstrip().startswith('@'):
                        continue
                    text = squeeze(code[a:b])
                    m = re.match(r'(\w+)(.*)$', text)
                    member_doc, _ = f.above(f.line_of(a + len(bare[a:b]) - len(bare[a:b].lstrip())), 1)
                    if is_support(member_doc):
                        # Out of the promise: a `match` ends with `_` anyway, so it asks nothing.
                        continue
                    line = f'variant {full}.{m.group(1)}{m.group(2)}'
                    check(line, namespace, squeeze(bare[a:b])[len(m.group(1)):], parameters)
                    out.append(line)
            else:
                support = 0
                i = brace + 1
                while i < close:
                    m = re.compile(r'(?:(pub|priv) )?fn\s+(?:r#)?(\w+)').search(bare, i, close)
                    gap_end = m.start() if m else close
                    for a, b in pieces(bare, i, gap_end):
                        if not bare[a:b].lstrip().startswith('@'):
                            out.append(f'member {full}: {squeeze(code[a:b])}')
                    if not m:
                        break
                    stop, has_body, i = fn_head(bare, m.end(), close)
                    if m.group(1) == 'priv':
                        continue
                    member_doc, _ = f.above(f.line_of(m.start()), 1)
                    if is_support(member_doc):
                        support += not has_body
                        continue
                    line = f'op {full}.{m.group(2)}{squeeze(code[m.end():stop])}'
                    own, _ = type_parameters(bare[m.end():stop])
                    check(line, namespace, bare[m.end():stop], parameters | own)
                    out.append(line + (' { .. }' if has_body else ''))
                if support:
                    out.append(f'support {full}: {support} Support operation(s) without a body')

    lines = sorted(set(out))
    if len(lines) != len(out):
        seen = set()
        for line in out:
            if line in seen:
                raise Unreadable(f'two declarations give the same line: {line}')
            seen.add(line)
    return lines, sorted(set(findings))


def parts_of(line):
    """(kind, name, key) of a line of a surface. Two lines with one key are one declaration,
    before and after a change."""
    words = line.split(' ')
    while words[0] in MODIFIERS:
        words = words[1:]
    kind = words[0]
    if kind == 'impl':
        return kind, '', line
    name = re.match(r'[\w.]+', words[1]).group(0)
    if kind in ('derive', 'member'):
        return kind, name, line
    return kind, name, f'{kind} {name}'


def clause(line, word):
    """The names in the `needs` or the `fails` clause of a line."""
    m = re.search(r' ' + word + r' \{([^}]*)\}', line)
    return {t.strip() for t in m.group(1).split(',') if t.strip()} if m else set()
