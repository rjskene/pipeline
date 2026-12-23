"""Guards match a Bash command's ARGUMENT STRUCTURE, not its raw text.
Heredoc bodies and quoted-string interiors are masked before any regex sees
them, so a token that appears only in prose, a quoted operand or a
grep/awk/sed pattern is never a command. Segments headed by a shell word
(`bash -c`, `eval`, ...) keep their operands visible - they execute. An
unterminated quote leaves the text unmasked (fail closed).

Public API: mask_command(text), segments(text), substitutions(text),
head_index(words).
Shared by hooks/enforce-comment-trust.py, hooks/enforce-base-branch.py and
hooks/_deny_log.py (issue #1321). Import-clean with `re` only (win32-safe).
"""
import re

MASK_CHAR = " "
SHELL_WORDS = {"bash", "sh", "zsh", "dash", "ksh", "eval", "source", "."}
INTERP_RE = re.compile(
    r"^(?:bash|sh|zsh|dash|ksh|eval|source|python[0-9.]*|node|perl|ruby)$"
)
WRAPPER_WORDS = {
    "sudo", "doas", "env", "nohup", "nice", "time", "timeout", "command",
    "exec", "builtin", "xargs", "stdbuf",
}
RESERVED = {"{", "!", "if", "then", "else", "elif", "do", "while", "until"}

_ASSIGN_RE = re.compile(r"^[A-Za-z_]\w*=")
_NUM_RE = re.compile(r"^\d+(?:\.\d+)?[smhd]?$")
_TRIGGER_RE = re.compile(r"^-[a-zA-Z]*c$")
_HEREDOC_OP_RE = re.compile(r"(?<!<)<<(?!<)(-?)\s*([\"']?)([A-Za-z_][\w.-]*)\2")
_SEG_SPLIT_RE = re.compile(r"\|\||&&|[;&|(){]")
_CASE_RE = re.compile(r"(?:^|[;&|({\n]|\b(?:then|do|else)\s)\s*case\s+\S+\s+in\s")
_ESAC_RE = re.compile(r"\besac\b")
_PROBE_CHAR = "x"  # word-shaped filler so the heredoc delimiter group still matches


def _basename(word: str) -> str:
    return word.strip("\"'").rsplit("/", 1)[-1]


def head_index(words: list) -> int:
    """Index of the command word after skipping `NAME=` assignments, RESERVED
    words and WRAPPER_WORDS (by basename); once one of those has been
    skipped, also skip a `-flag` word or a bare positional value
    (`timeout 5`, `nice -n 5`). -1 when the segment has no command word."""
    skipped_any = False
    for i, w in enumerate(words):
        if _ASSIGN_RE.match(w):
            skipped_any = True
            continue
        base = _basename(w)
        if base in RESERVED or base in WRAPPER_WORDS:
            skipped_any = True
            continue
        if skipped_any and (w.startswith("-") or _NUM_RE.match(w)):
            continue
        return i
    return -1


def _probe_mask_quotes(line: str):
    """Length-preserving quote mask with a LETTER filler (_PROBE_CHAR), used
    only to locate heredoc operators without a quoted `<<` being mistaken for
    one. None on an unterminated quote."""
    out = []
    quote = ""
    i, n = 0, len(line)
    while i < n:
        ch = line[i]
        if not quote:
            if ch == "\\":
                out.append(ch)
                out.append(line[i + 1]) if i + 1 < n else None
                i += 2 if i + 1 < n else 1
                continue
            if ch == "$" and line[i + 1:i + 2] == "'":
                out.append(ch)
                out.append(line[i + 1])
                quote = "$'"
                i += 2
                continue
            if ch in "\"'":
                quote = ch
            out.append(ch)
            i += 1
            continue
        if ch == "\\" and quote in ("$'", '"'):
            out.append(_PROBE_CHAR)
            if i + 1 < n:
                out.append("\n" if line[i + 1] == "\n" else _PROBE_CHAR)
                i += 2
            else:
                i += 1
            continue
        if ch == quote or (quote == "$'" and ch == "'"):
            quote = ""
            out.append(ch)
            i += 1
            continue
        out.append("\n" if ch == "\n" else _PROBE_CHAR)
        i += 1
    return None if quote else "".join(out)


def _segment_head_word(prefix: str) -> str:
    segs = _SEG_SPLIT_RE.split(prefix)
    words = (segs[-1] if segs else prefix).split()
    idx = head_index(words)
    return _basename(words[idx]) if idx != -1 else ""


def _heredoc_end(delimiter: str, dash: bool, inside: str):
    """What bash takes for the last line of a heredoc, from the start of that
    line on. Within `$(...)`, inside is "$(", any line will do that begins with
    the delimiter and has a `)` later on; within backticks, inside is "`", the
    last one may follow at once. What follows that `)` or backtick is shell
    text again; a command right after the delimiter is not seen (`EOF gh ...)`)."""
    more = {"$(": r"|[^\n]*\)", "`": "|`"}.get(inside, "")
    return re.compile(rf"^{dash and chr(9) + '*' or ''}{re.escape(delimiter)}(?=$" + more + ")", re.M)


class _Nesting:
    """The quotes and substitutions that are open after the text fed so far."""

    def __init__(self):
        self.open: list = []
        self.last = ""
        self.escaped = False

    def feed(self, text: str) -> None:
        for ch in text:
            top = self.open[-1] if self.open else ""
            last, self.last = self.last, ch
            if self.escaped:
                self.escaped, self.last = False, "x"
            elif top == "#":
                if ch == "\n":
                    self.open.pop()
            elif top == "'":
                if ch == "'":
                    self.open.pop()
            elif ch == "\\":
                self.escaped = True
            elif top == "$'":
                if ch == "'":
                    self.open.pop()
            elif ch == "`":
                if "`" in self.open:
                    while self.open.pop() != "`":
                        pass
                else:
                    self.open.append(ch)
            elif ch == '"':
                self.open.pop() if top == '"' else self.open.append(ch)
            elif ch == "(" and (last == "$" or top != '"' and last in ("<", ">")):
                self.open.append("$(")
            elif top == '"':
                pass
            elif ch == "'":
                self.open.append("$'" if last == "$" else ch)
            elif ch == "(":
                self.open.append(ch)
            elif ch == ")" and top in ("(", "$("):
                self.open.pop()
            elif ch == "#" and (not last or last in " \t\n;&|()`"):
                self.open.append(ch)

    def inside(self) -> str:
        """The innermost substitution, "" when a quote is open within it."""
        top = next((x for x in reversed(self.open) if x != "("), "")
        return top if top in ("$(", "`") else ""


def mask_heredoc_bodies(command: str, keep_interpreted: bool = True) -> str:
    """Length-preserving: heredoc BODY lines -> MASK_CHAR fill; operator and
    terminator lines verbatim. A body owned by an INTERP_RE head word stays
    scanned (fail closed) - the rest of that command is left unmasked from
    that operator onward. keep_interpreted=False masks those bodies too. A
    `<<word` that no line closes is not a heredoc: it stands in a quoted text
    or in arithmetic."""
    if "<<" not in command:
        return command
    out_lines = []
    queue: list = []
    nesting = _Nesting()
    lines = command.split("\n")
    for number, line in enumerate(lines, 1):
        start = 0  # of the shell text in the line
        if queue:
            end = queue[0].match(line)
            if not end:
                out_lines.append(MASK_CHAR * len(line))
                continue
            queue.pop(0)
            start = end.end()
            if start < len(line):  # it ends the substitution, and all heredocs in it
                queue = []
        out_lines.append(line)
        text = line[start:]
        probe = _probe_mask_quotes(text)
        if probe is None:
            probe = text
        fed = 0
        for m in _HEREDOC_OP_RE.finditer(probe):
            delimiter = text[m.start(3):m.end(3)]
            if keep_interpreted and INTERP_RE.match(_segment_head_word(text[:m.start()])):
                queue = []
                break
            nesting.feed(text[fed:m.start()])
            fed = m.start()
            end = _heredoc_end(delimiter, m.group(1) == "-", nesting.inside())
            if any(end.match(later) for later in lines[number:]):
                queue.append(end)
        nesting.feed(text[fed:] + "\n")
    return "\n".join(out_lines)


def _shell_input(words: list):
    """The text that a shell-headed segment runs: the operand of `-c`, or all
    the words of `eval`. "" when the shell reads it from its standard input,
    None when it runs a script file or the segment has another head."""
    idx = head_index(words)
    base = _basename(words[idx]) if idx != -1 else ""
    if base == "eval":
        return " ".join(words[idx + 1:]) or None
    if base not in SHELL_WORDS - {"source", "."}:
        return None
    for j in range(idx + 1, len(words)):
        if _TRIGGER_RE.match(words[j]):
            return words[j + 1] if j + 1 < len(words) else None
        if re.match(r"-[a-zA-Z]*s$", words[j]):
            return ""
        if words[j][:1] not in ("-", "+") and not re.match(r"[-+]\w*[oO]$", words[j - 1]):
            return None
    return ""


def _scan(text: str, unescape: bool = False):
    """One pass: dequoted (start_offset, [words]) per segment (new segment on
    unquoted `;`, `&`, `|`, `(`, `)`, `\\n`) plus (segment_no, lo, hi, qchar)
    per quoted interior. None on an unterminated quote. Empty segments
    dropped (quoted spans in a dropped segment drop with it). Words keep their
    backslashes; unescape drops those that the shell drops."""
    segments_raw: list = []
    cur_words: list = []
    chars: list = []
    quote = ""
    interior_start = 0
    seg_start = 0
    quoted_raw: list = []
    i, n = 0, len(text)

    def flush_word():
        if chars:
            cur_words.append("".join(chars))
            chars.clear()

    def flush_segment(next_start):
        nonlocal seg_start
        flush_word()
        segments_raw.append((seg_start, cur_words[:]))
        cur_words.clear()
        seg_start = next_start

    while i < n:
        ch = text[i]
        if not quote:
            if ch == "\\":
                # Bare `\`+newline (and `\`+CRLF) is a line continuation: the
                # shell elides it and joins the two physical lines into one
                # logical command, so it must never surface as a word (#1342).
                if text[i + 1:i + 2] == "\n":
                    i += 2
                    continue
                if text[i + 1:i + 3] == "\r\n":
                    i += 3
                    continue
                if not unescape:
                    chars.append(ch)
                if i + 1 < n:
                    chars.append(text[i + 1])
                    i += 2
                else:
                    i += 1
                continue
            if ch == "$" and text[i + 1:i + 2] == "'":
                quote = "$'"
                interior_start = i + 2
                i += 2
                continue
            if ch in "\"'":
                quote = ch
                interior_start = i + 1
                i += 1
                continue
            if ch in " \t":
                flush_word()
                i += 1
                continue
            if ch == "\n" or ch in ";&|()":
                flush_segment(i + 1)
                i += 1
                continue
            chars.append(ch)
            i += 1
            continue
        # inside a quoted region
        if ch == "\\" and quote in ("$'", '"'):
            if not (unescape and text[i + 1:i + 2] in ("\\", quote[-1], "$", "`")):
                chars.append(ch)
            if i + 1 < n:
                chars.append(text[i + 1])
                i += 2
            else:
                i += 1
            continue
        if ch == quote or (quote == "$'" and ch == "'"):
            quoted_raw.append((len(segments_raw), interior_start, i, quote))
            quote = ""
            i += 1
            continue
        chars.append(ch)
        i += 1

    if quote:
        return None
    flush_segment(n)

    remap = {}
    filtered = []
    for idx, seg in enumerate(segments_raw):
        if seg[1]:
            remap[idx] = len(filtered)
            filtered.append(seg)
    quoted = [
        (remap[s], lo, hi, qc) for (s, lo, hi, qc) in quoted_raw if s in remap
    ]
    return filtered, quoted


def segments(command: str):
    """List of (start_offset, [dequoted words]) per shell segment; a segment
    headed by a SHELL_WORDS word recurses ONE level into its `-c`/`-lc`/...
    operand (or, for `eval`, the rest of its words) and appends those
    segments at the parent's offset. None on an unterminated quote."""
    scanned = _scan(mask_heredoc_bodies(command))
    if scanned is None:
        return None
    segs, _ = scanned
    result = list(segs)
    for start, words in segs:
        idx = head_index(words)
        if idx == -1:
            continue
        base = _basename(words[idx])
        if base not in SHELL_WORDS:
            continue
        if base == "eval":
            inner_text = " ".join(words[idx + 1:])
        else:
            trigger = next(
                (j for j in range(idx + 1, len(words)) if _TRIGGER_RE.match(words[j])),
                None,
            )
            inner_text = words[trigger + 1] if trigger is not None and trigger + 1 < len(words) else ""
        if not inner_text:
            continue
        inner = _scan(inner_text)
        if inner is None:
            return None
        inner_segs, _ = inner
        result.extend((start, iwords) for _, iwords in inner_segs if iwords)
    return result


def _in_case(before: str, after: str) -> bool:
    """Is a `case` still open, so that the `)` between the two texts closes a
    pattern? Only when an `esac` follows: the word alone opens nothing."""
    return (len(_CASE_RE.findall(before)) > len(_ESAC_RE.findall(before))
            and bool(_ESAC_RE.search(after)))


def substitutions(command: str) -> list:
    """The command texts bash runs inside `$(...)` and backticks, nested ones
    included, also within double quotes, where segments() does not look, and
    within the text given to `bash -c` or `eval` (one level, as segments()).
    Text in single quotes or escaped is not one. In a heredoc body it is one
    when the delimiter is not quoted; the body itself is one when a shell reads
    it. One that never closes runs to the end of the text. Each is for
    segments() to read; heredoc bodies in it are blanked."""
    found, blanked = _substitutions(command)
    for text in [blanked, *found]:
        scanned = _scan(text, unescape=True)
        for _, words in scanned[0] if scanned else []:
            found.extend(_substitutions(_shell_input(words) or "")[0])
    return found


def _substitutions(text: str, body: bool = False):
    """substitutions() without the texts given to a shell word, and the text
    with its heredoc bodies blanked. body: the text is itself a heredoc body,
    where quotes mean nothing."""
    n = len(text)
    found: list = []
    blanked = text
    pending: list = []  # heredocs whose body starts after the next newline

    # Open contexts, innermost last: [start of its text or None, quote, depth
    # of plain parentheses]. Quoting starts afresh inside a substitution.
    stack = [[None, "<<" if body else "", 0]]
    i = 0
    while i < n:
        ch = text[i]
        top = stack[-1]
        quote = top[1]
        if quote == "'":
            if ch == "'":
                top[1] = ""
        elif ch == "\\":
            i += 1
        elif quote == "$'":
            if ch == "'":
                top[1] = ""
        elif ch == "`":
            # Up to the next unescaped backtick, whatever quotes stand between.
            end = i + 1
            while end < n and text[end] != "`":
                end += 2 if text[end] == "\\" else 1
            inner = re.sub(r"\\([\\`$])", r"\1", text[i + 1:end])
            deeper, inner = _substitutions(inner)
            found += [inner, *deeper]
            i = end
        elif text.startswith("$(", i) or not quote and text.startswith(("<(", ">("), i):
            i += 1
            stack.append([i + 1, "", 0])
        elif ch == '"' and quote != "<<":
            top[1] = "" if quote else '"'
        elif quote:
            pass
        elif heredoc := _HEREDOC_OP_RE.match(text, i):
            pending.append((heredoc, "$(" if len(stack) > 1 else ""))
            i = heredoc.end() - 1
        elif ch == "\n" and pending:
            for heredoc, inside in pending:
                dash, quoted, delimiter = heredoc.groups()
                close = _heredoc_end(delimiter, dash == "-", inside).search(text, i + 1)
                if not close:
                    continue
                doc = text[i + 1:close.start()]
                blanked = blanked[:i + 1] + re.sub(r"[^\n]", MASK_CHAR, doc) + blanked[close.start():]
                if not quoted:
                    found.extend(_substitutions(doc, body=True)[0])
                    doc = re.sub(r"\\([\\`$])", r"\1", doc)
                line = text[text.rfind("\n", 0, heredoc.start()) + 1:heredoc.start()]
                if _shell_input(_SEG_SPLIT_RE.split(line)[-1].split()) == "":
                    deeper, doc = _substitutions(doc)
                    found += [doc, *deeper]
                i = close.end()
            pending = []
            continue
        elif text.startswith("$'", i):
            top[1] = "$'"
            i += 1
        elif ch == "'":
            top[1] = "'"
        elif ch == "(":
            top[2] += 1
        elif ch == ")" and top[2]:
            top[2] -= 1
        elif ch == ")" and len(stack) > 1 and not _in_case(blanked[top[0]:i], text[i:]):
            found.append(blanked[top[0]:i])
            stack.pop()
        i += 1
    found.extend(blanked[start:] for start, _, _ in stack[1:])
    return found, blanked


def mask_command(command: str) -> str:
    """Heredoc-masked text with every quoted interior blanked, EXCEPT an
    operand of a SHELL_WORDS-headed segment (it executes) and EXCEPT a
    DOUBLE-quoted interior containing `$(` or a backtick (bash expands it).
    Length-preserving; returns the heredoc-masked text unchanged when the
    scan hits an unterminated quote."""
    text = mask_heredoc_bodies(command)
    scanned = _scan(text)
    if scanned is None:
        return text
    segs, quoted = scanned
    out = list(text)
    for seg_idx, lo, hi, qchar in quoted:
        _, words = segs[seg_idx]
        idx = head_index(words)
        base = _basename(words[idx]) if idx != -1 else ""
        if base in SHELL_WORDS:
            continue
        if qchar == '"':
            interior = text[lo:hi]
            if "$(" in interior or "`" in interior:
                continue
        for k in range(lo, hi):
            if out[k] != "\n":
                out[k] = MASK_CHAR
    return "".join(out)
