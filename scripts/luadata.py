import re


class Unresolved:
    __slots__ = ("expr",)

    def __init__(self, expr):
        self.expr = expr

    def __repr__(self):
        return "<?%s>" % self.expr

    def __eq__(self, other):
        return isinstance(other, Unresolved) and other.expr == self.expr

    def __hash__(self):
        return hash(("Unresolved", self.expr))


class KeyEnum(dict):
    def get(self, key, default=None):
        return key

    def __getitem__(self, key):
        return key


TOKEN_RE = re.compile(
    r"""
 (?P<ws>\s+)
|(?P<lcomment>--\[(?P<lceq>=*)\[)
|(?P<comment>--[^\n]*)
|(?P<lstring>\[(?P<lseq>=*)\[)
|(?P<number>0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?)
|(?P<name>[A-Za-z_][A-Za-z0-9_]*)
|(?P<string>"(?:[^"\\\n]|\\.)*"|'(?:[^'\\\n]|\\.)*')
|(?P<op>\.\.\.|\.\.|==|~=|<=|>=|[{}\[\]()=,;.:+\-*/%#<>^])
""",
    re.X | re.S,
)

ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "a": "\a", "b": "\b", "f": "\f", "v": "\v", "\n": "\n", "0": "\0"}


def unescape(body):
    if "\\" not in body:
        return body
    out = []
    i = 0
    n = len(body)
    while i < n:
        c = body[i]
        if c != "\\":
            out.append(c)
            i += 1
            continue
        i += 1
        c = body[i]
        if c.isdigit():
            j = i
            while j < n and j < i + 3 and body[j].isdigit():
                j += 1
            out.append(chr(int(body[i:j])))
            i = j
            continue
        out.append(ESCAPES.get(c, c))
        i += 1
    text = "".join(out)
    try:
        return text.encode("latin-1").decode("utf-8")
    except (UnicodeEncodeError, UnicodeDecodeError):
        return text


def tokenize(text, start=0, end=None):
    tokens = []
    pos = start
    end = len(text) if end is None else end
    match = TOKEN_RE.match
    while pos < end:
        m = match(text, pos, end)
        if not m:
            raise SyntaxError("Unexpected character %r at %d: %r" % (text[pos], pos, text[pos:pos + 60]))
        kind = m.lastgroup
        if kind == "ws" or kind == "comment":
            pos = m.end()
            continue
        if kind == "lcomment":
            close = "]" + m.group("lceq") + "]"
            idx = text.find(close, m.end())
            if idx < 0:
                raise SyntaxError("Unterminated long comment at %d" % pos)
            pos = idx + len(close)
            continue
        if kind == "lstring":
            close = "]" + m.group("lseq") + "]"
            idx = text.find(close, m.end())
            if idx < 0:
                raise SyntaxError("Unterminated long string at %d" % pos)
            body = text[m.end():idx]
            if body.startswith("\n"):
                body = body[1:]
            tokens.append(("string", body, pos))
            pos = idx + len(close)
            continue
        if kind == "number":
            raw = m.group("number")
            if raw[:2] in ("0x", "0X"):
                value = int(raw, 16)
            elif "." in raw or "e" in raw or "E" in raw:
                value = float(raw)
                if value == int(value) and "e" not in raw and "E" not in raw and raw.endswith(".0"):
                    value = float(value)
            else:
                value = int(raw)
            tokens.append(("number", value, pos))
        elif kind == "name":
            tokens.append(("name", m.group("name"), pos))
        elif kind == "string":
            raw = m.group("string")
            tokens.append(("string", unescape(raw[1:-1]), pos))
        else:
            tokens.append(("op", m.group("op"), pos))
        pos = m.end()
    tokens.append(("eof", None, end))
    return tokens


KEYWORDS = {"nil", "true", "false", "function", "end", "not", "and", "or", "local", "return", "if", "then", "else", "elseif", "for", "while", "do", "in", "repeat", "until", "break"}


class Parser:
    def __init__(self, tokens, env=None, callhandler=None, index=0):
        self.t = tokens
        self.i = index
        self.env = env or {}
        self.callhandler = callhandler
        self.unresolved = {}

    def peek(self):
        return self.t[self.i]

    def next(self):
        tok = self.t[self.i]
        self.i += 1
        return tok

    def accept(self, kind, value=None):
        tok = self.t[self.i]
        if tok[0] == kind and (value is None or tok[1] == value):
            self.i += 1
            return tok
        return None

    def expect(self, kind, value=None):
        tok = self.t[self.i]
        if tok[0] == kind and (value is None or tok[1] == value):
            self.i += 1
            return tok
        raise SyntaxError("Expected %s %r, got %r at %d" % (kind, value, tok[:2], tok[2]))

    def note(self, expr):
        self.unresolved[expr] = self.unresolved.get(expr, 0) + 1
        return Unresolved(expr)

    def expr(self):
        return self.or_expr()

    def or_expr(self):
        left = self.and_expr()
        while self.accept("name", "or"):
            right = self.and_expr()
            if isinstance(left, Unresolved):
                left = self.note("(%r or ...)" % left)
            elif left is None or left is False:
                left = right
        return left

    def and_expr(self):
        left = self.cmp_expr()
        while self.accept("name", "and"):
            right = self.cmp_expr()
            if isinstance(left, Unresolved):
                left = self.note("(%r and ...)" % left)
            elif not (left is None or left is False):
                left = right
        return left

    def cmp_expr(self):
        left = self.concat_expr()
        while True:
            tok = self.peek()
            if tok[0] == "op" and tok[1] in ("==", "~=", "<", ">", "<=", ">="):
                self.i += 1
                right = self.concat_expr()
                if isinstance(left, Unresolved) or isinstance(right, Unresolved):
                    left = self.note("(cmp %r %s %r)" % (left, tok[1], right))
                elif tok[1] == "==":
                    left = left == right
                elif tok[1] == "~=":
                    left = left != right
                elif tok[1] == "<":
                    left = left < right
                elif tok[1] == ">":
                    left = left > right
                elif tok[1] == "<=":
                    left = left <= right
                else:
                    left = left >= right
            else:
                return left

    def concat_expr(self):
        left = self.add_expr()
        if self.accept("op", ".."):
            right = self.concat_expr()
            if isinstance(left, Unresolved) or isinstance(right, Unresolved):
                return self.note("(%r .. %r)" % (left, right))
            return lua_tostring(left) + lua_tostring(right)
        return left

    def add_expr(self):
        left = self.mul_expr()
        while True:
            tok = self.peek()
            if tok[0] == "op" and tok[1] in ("+", "-"):
                self.i += 1
                right = self.mul_expr()
                if isinstance(left, Unresolved) or isinstance(right, Unresolved) or left is None or right is None:
                    left = self.note("(%r %s %r)" % (left, tok[1], right))
                else:
                    left = left + right if tok[1] == "+" else left - right
            else:
                return left

    def mul_expr(self):
        left = self.unary_expr()
        while True:
            tok = self.peek()
            if tok[0] == "op" and tok[1] in ("*", "/", "%"):
                self.i += 1
                right = self.unary_expr()
                if isinstance(left, Unresolved) or isinstance(right, Unresolved) or left is None or right is None:
                    left = self.note("(%r %s %r)" % (left, tok[1], right))
                elif tok[1] == "*":
                    left = left * right
                elif tok[1] == "/":
                    left = left / right
                else:
                    left = left % right
            else:
                return left

    def unary_expr(self):
        tok = self.peek()
        if tok[0] == "op" and tok[1] == "-":
            self.i += 1
            value = self.unary_expr()
            if isinstance(value, Unresolved) or value is None:
                return self.note("(-%r)" % value)
            return -value
        if tok[0] == "name" and tok[1] == "not":
            self.i += 1
            value = self.unary_expr()
            if isinstance(value, Unresolved):
                return self.note("(not %r)" % value)
            return value is None or value is False
        if tok[0] == "op" and tok[1] == "#":
            self.i += 1
            value = self.unary_expr()
            if isinstance(value, dict):
                n = 0
                while (n + 1) in value:
                    n += 1
                return n
            if isinstance(value, str):
                return len(value)
            return self.note("(#%r)" % value)
        return self.pow_expr()

    def pow_expr(self):
        base = self.suffixed()
        if self.accept("op", "^"):
            exp = self.unary_expr()
            if isinstance(base, Unresolved) or isinstance(exp, Unresolved):
                return self.note("(%r ^ %r)" % (base, exp))
            return base ** exp
        return base

    def suffixed(self):
        tok = self.next()
        kind, value = tok[0], tok[1]
        desc = None
        if kind == "number" or kind == "string":
            result = value
            if kind == "string":
                desc = "str"
        elif kind == "op" and value == "{":
            result = self.table()
        elif kind == "op" and value == "(":
            result = self.expr()
            self.expect("op", ")")
            desc = "(...)"
        elif kind == "name":
            if value == "nil":
                return None
            if value == "true":
                return True
            if value == "false":
                return False
            if value == "function":
                self.skip_function_body()
                return self.note("function")
            if value in KEYWORDS:
                raise SyntaxError("Unexpected keyword %r at %d" % (value, tok[2]))
            desc = value
            if value in self.env:
                result = self.env[value]
            else:
                result = self.note(value)
        else:
            raise SyntaxError("Unexpected token %r at %d" % (tok[:2], tok[2]))

        while True:
            tok = self.peek()
            if tok[0] != "op":
                if tok[0] == "string" and desc is not None and not isinstance(result, (int, float, str)):
                    self.i += 1
                    result = self.call(result, desc, [tok[1]])
                    continue
                break
            op = tok[1]
            if op == ".":
                self.i += 1
                name = self.expect("name")[1]
                desc = "%s.%s" % (desc, name)
                if isinstance(result, dict):
                    got = result.get(name, Unresolved)
                    result = self.note(desc) if got is Unresolved else got
                elif isinstance(result, Unresolved):
                    result = Unresolved(desc)
                    self.unresolved[desc] = self.unresolved.get(desc, 0) + 1
                else:
                    result = self.note(desc)
            elif op == "[":
                self.i += 1
                key = self.expr()
                self.expect("op", "]")
                desc = "%s[%r]" % (desc, key)
                if isinstance(result, dict) and not isinstance(key, Unresolved):
                    if isinstance(key, float) and key == int(key):
                        key = int(key)
                    result = result.get(key)
                else:
                    result = self.note(desc)
            elif op == "(":
                self.i += 1
                args = []
                if not self.accept("op", ")"):
                    while True:
                        args.append(self.expr())
                        if self.accept("op", ","):
                            continue
                        self.expect("op", ")")
                        break
                result = self.call(result, desc, args)
                desc = "%s()" % desc
            elif op == ":":
                self.i += 1
                name = self.expect("name")[1]
                self.expect("op", "(")
                args = []
                if not self.accept("op", ")"):
                    while True:
                        args.append(self.expr())
                        if self.accept("op", ","):
                            continue
                        self.expect("op", ")")
                        break
                desc = "%s:%s" % (desc, name)
                result = self.call(result, desc, args)
                desc = "%s()" % desc
            elif op == "{" and desc is not None and not isinstance(result, (int, float, str)) and False:
                break
            else:
                break
        return result

    def call(self, target, desc, args):
        if callable(target):
            return target(*args)
        if self.callhandler:
            handled = self.callhandler(desc, args)
            if handled is not NotImplemented:
                return handled
        return self.note("%s(...)" % desc)

    def skip_function_body(self):
        depth = 1
        while depth:
            tok = self.next()
            if tok[0] == "eof":
                raise SyntaxError("Unterminated function")
            if tok[0] == "name":
                if tok[1] in ("function", "if", "do"):
                    depth += 1
                elif tok[1] == "repeat":
                    depth += 1
                elif tok[1] in ("end", "until"):
                    depth -= 1

    def table(self):
        result = {}
        index = 1
        while True:
            tok = self.peek()
            if tok[0] == "op" and tok[1] == "}":
                self.i += 1
                return result
            if tok[0] == "op" and tok[1] == "[":
                self.i += 1
                key = self.expr()
                self.expect("op", "]")
                self.expect("op", "=")
                value = self.expr()
                if isinstance(key, float) and key == int(key):
                    key = int(key)
                if isinstance(key, Unresolved):
                    key = "?" + key.expr
                if value is not None:
                    result[key] = value
            elif tok[0] == "name" and self.t[self.i + 1][0] == "op" and self.t[self.i + 1][1] == "=" and tok[1] not in KEYWORDS:
                self.i += 2
                value = self.expr()
                if value is not None:
                    result[tok[1]] = value
            else:
                value = self.expr()
                if value is not None:
                    result[index] = value
                index += 1
            tok = self.peek()
            if tok[0] == "op" and tok[1] in (",", ";"):
                self.i += 1
                continue
            self.expect("op", "}")
            return result


def lua_tostring(value):
    if isinstance(value, float) and value == int(value):
        return str(int(value))
    return str(value)


def arr(table):
    if table is None:
        return []
    out = []
    n = 1
    while n in table:
        out.append(table[n])
        n += 1
    return out


def find_token(tokens, start, kind, value):
    i = start
    while tokens[i][0] != "eof":
        if tokens[i][0] == kind and tokens[i][1] == value:
            return i
        i += 1
    return -1


def parse_expression_at(tokens, index, env, callhandler=None):
    parser = Parser(tokens, env, callhandler, index)
    value = parser.expr()
    return value, parser.i, parser.unresolved
