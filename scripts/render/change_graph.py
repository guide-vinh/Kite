"""Which declarations a change touches, and what references them (scripts/render/suites-for-changes.py).

A *symbol* is how other code reaches a declaration: a top-level type or global by its bare name; a member (static
member, enum case, nested type, member of a plain extension) by its name plus its owner type. A *unit* is a symbol
with the span it is declared in. A changed code line maps to units:
  - inside an extension without a conformance: the member it is in (all its members when between them);
  - inside a type: its static member, enum case or nested type, else the whole type (an instance member changes
    the type's behaviour, and users name the type);
  - inside a protocol or a conformance extension (`extension X: P`): the whole type;
  - outside every declaration (imports, top-level code): every unit of the file;
  - generic member names (`init`, `body`, …) mean the whole type; in a file with @Tests every line means its type.
Affected units are closed over references: an occurrence of an affected symbol's name (outside that unit's own span)
maps to the units around it. A member's name only counts as a reference to it when it is qualified the way Swift
reaches it (see `Symbol.referenced_by`). `coarse` mode is the brief's type-level graph: every line of a file maps to
all type names it declares, and every occurrence of a name counts.
"""

from collections import deque

# Member names too common to follow by name: a change to one of them is a change to its whole type.
GENERIC_MEMBER_NAMES = frozenset({"init", "deinit", "subscript", "operator", "body", "makeBody", "description",
                                  "debugDescription", "id", "hash", "callAsFunction", "rawValue", "allCases",
                                  "encode", "default", "makeNSView", "updateNSView", "makeCoordinator",
                                  "sizeThatFits", "reduce", "defaultValue", "value"})
# A token that ends an expression: `x.name` after it is an instance member access, not an implicit member (`.name`).
EXPRESSION_ENDS = frozenset({")", "]", "?", "!", ">", "self", "Self", "super"})
# A name right after these is being declared, not used.
DECLARING_WORDS = frozenset({"func", "var", "let", "case", "struct", "class", "enum", "protocol", "actor",
                             "extension", "typealias", "associatedtype"})


class Symbol:
    """`owner` is None for top-level names. `kind`: type, static, case, nested or instance."""

    def __init__(self, name, owner=None, kind="type", implicit=False, owner_known=False):
        self.name, self.owner, self.kind = name, owner, kind
        self.implicit = implicit          # reachable as `.name` with the owner as contextual type
        self.owner_known = owner_known    # the owner is a type or protocol declared in the graph
        self.key = (name, owner, kind)

    def __str__(self):
        return self.name if self.owner is None else f"{self.owner}.{self.name}"

    def referenced_by(self, source, position):
        """Whether the occurrence at source.tokens[position] reaches this symbol."""
        if self.owner is None:
            return True
        line = source.tokens[position][2]
        if any(self.owner in d.names and d.contains(line) for d in source.decls):
            return True  # inside the owner (or an extension of it): unqualified use
        previous = source.tokens[position - 1] if position > 0 else ("p", "", 0)
        before = source.tokens[position - 2] if position > 1 else ("p", "", 0)
        if previous[1] in DECLARING_WORDS:
            return False
        if self.kind == "instance":  # `x.name`, or unqualified in a conformer of a protocol extension
            return not self.owner_known or source.mentions(self.owner)
        if previous[1] != ".":
            return False
        if before[0] == "id" and before[1] == self.owner:
            return True  # Owner.name
        implicit = not (before[0] == "id" or before[1] in EXPRESSION_ENDS)
        return implicit and self.implicit


class Unit:
    def __init__(self, symbol, path, start, end):
        self.symbol, self.path, self.start, self.end = symbol, path, start, end


class Units:
    """Maps lines to units. `known_types` holds the names of the types and protocols declared in the graph."""

    def __init__(self, known_types, coarse):
        self.known_types, self.coarse = known_types, coarse

    def at(self, source, line):
        if self.coarse:
            return self.of_file(source)
        decl = next((d for d in source.decls if d.contains(line)), None)
        if decl is None:
            return self.of_file(source)
        if decl.kind == "global" or source.test_lines:
            return [_whole(source, decl)]
        member = next((m for m in decl.members if m.contains(line)), None)
        if decl.kind == "extension" and not decl.conformance:
            members = [member] if member is not None else decl.members
            return [self._member(source, decl, m) for m in members] or [_whole(source, decl)]
        granular = decl.kind != "protocol" and member is not None and (
            member.static or member.kind == "case" or member.body_depth is not None)
        return [self._member(source, decl, member)] if granular else [_whole(source, decl)]

    def of_file(self, source):
        units = []
        for decl in source.decls:
            if self.coarse:
                units.extend(Unit(Symbol(name), source.path, 1, source.line_count) for name in decl.names)
            elif decl.kind == "extension" and not decl.conformance and decl.members and not source.test_lines:
                units.extend(self._member(source, decl, member) for member in decl.members)
            else:
                units.append(_whole(source, decl))
        return units

    def _member(self, source, decl, member):
        if member.name in GENERIC_MEMBER_NAMES:
            return _whole(source, decl)
        if member.body_depth is not None:
            kind = "nested"
        elif member.kind == "case":
            kind = "case"
        elif member.static:
            kind = "static"
        else:
            kind = "instance"
        implicit = kind == "case" or decl.constrained or bool(member.header & {decl.name, "Self"})
        symbol = Symbol(member.name, decl.name, kind, implicit, decl.name in self.known_types)
        return Unit(symbol, source.path, member.start, member.end)


def _whole(source, decl):
    return Unit(Symbol(decl.name), source.path, decl.start, decl.end)


class Propagation:
    """Closes changed units over references. `files` maps path → SwiftFile; `index` maps name → [(path, position)]."""

    def __init__(self, files, index, units):
        self.files, self.index, self.units = files, index, units
        self.reasons = {}          # symbol key → (symbol, symbol it references or None, changed file)
        self.own_spans = {}        # symbol key → [(path, start, end)] not searched for references to it
        self.file_hits = {}        # path → symbol key that made the file affected
        self._queue = deque()

    def add(self, unit, via, origin):
        key = unit.symbol.key
        self.own_spans.setdefault(key, []).append((unit.path, unit.start, unit.end))
        if key not in self.reasons:
            self.reasons[key] = (unit.symbol, via, origin)
            self._queue.append(key)

    def run(self):
        while self._queue:
            key = self._queue.popleft()
            symbol, _, origin = self.reasons[key]
            for path, position in self._occurrences(symbol.name):
                source = self.files[path]
                line = source.tokens[position][2]
                if self._own(key, path, line) or not (self.units.coarse or symbol.referenced_by(source, position)):
                    continue
                self.file_hits.setdefault(path, key)
                for unit in self.units.at(source, line):
                    self.add(unit, key, origin)

    def _occurrences(self, name):
        """From the index; a name no head file declares (a deleted type) is searched for once."""
        if name not in self.index:
            self.index[name] = [(path, position) for path, source in self.files.items()
                                for position, (kind, value, _) in enumerate(source.tokens)
                                if kind != "p" and value == name]
        return self.index[name]

    def _own(self, key, path, line):
        return any(p == path and start <= line <= end for p, start, end in self.own_spans.get(key, ()))

    def chain(self, key):
        """`symbol → … → changed symbol` (names), and the changed file it starts from."""
        names, seen = [], set()
        while key is not None and key not in seen:
            seen.add(key)
            symbol, via, origin = self.reasons[key]
            names.append(str(symbol))
            key = via
        return names, origin


def build_index(files):
    """name → [(path, token position)] for every name some file declares."""
    declared = set()
    for source in files.values():
        for decl in source.decls:
            declared.update(decl.names)
            for member in decl.members:
                declared.update(member.names)
    index = {}
    for path, source in files.items():
        for position, (kind, value, _) in enumerate(source.tokens):
            if kind != "p" and value in declared:
                index.setdefault(value, []).append((path, position))
    return index


def known_types(files):
    return {d.name for source in files.values() for d in source.decls if d.kind in ("type", "protocol")}
