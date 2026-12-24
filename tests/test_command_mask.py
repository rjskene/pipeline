"""Unit tests for hooks/command_mask.py (issue #1321) — the shared
heredoc-body + quoted-operand masking helper consumed by
hooks/enforce-comment-trust.py, hooks/enforce-base-branch.py and
hooks/_deny_log.py.

Exercises the helper API in-process (not via a hook subprocess):

  mask_command(text)  — length-preserving regex-friendly view: heredoc body
                        lines and quoted-string interiors become spaces,
                        EXCEPT operands of a shell-headed segment
                        (`bash -c '…'`, `eval …`) which execute and so stay
                        visible. An unterminated quote returns the text
                        unmasked (fail closed for the consumers).
  segments(text)      — structural view: list of (start_offset, [dequoted
                        words]) per shell segment; `-c`/`eval` bodies recurse
                        one level. `None` on an unterminated quote.
  head_index(words)   — index of the command word after skipping `NAME=`
                        assignments, reserved words and wrapper words
                        (sudo/env/timeout N/xargs …); -1 when none.

RED at the [split-role-red] commit with
`ModuleNotFoundError: No module named 'command_mask'` (the helper does not
exist yet); fully green at plan Task 2. Discoverable via
tests/test-block-deletions-hook.sh.
"""
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "hooks"))

from command_mask import (  # noqa: E402
    mask_command, mask_heredoc_bodies, segments, substitutions, head_index)


class TestMaskCommand(unittest.TestCase):
    # (a) a quoted grep PATTERN operand: interior -> spaces, the quote
    #     delimiters and the overall length are preserved.
    def test_a_quoted_pattern_operand_masked_length_preserving(self):
        src = "grep -rnE 'rm -rf |x' docs/"
        out = mask_command(src)
        self.assertEqual(out, "grep -rnE '         ' docs/")
        self.assertEqual(len(out), len(src))

    # (b) a heredoc BODY line is masked to all spaces; the operator line keeps
    #     its delimiters (the quoted `'EOF'` interior IS masked because the
    #     `cat`-headed segment is not a shell word); the terminator line is
    #     emitted verbatim.
    def test_b_heredoc_body_masked_terminator_verbatim(self):
        src = "cat > t.sh <<'EOF'\ntrap 'rm -rf \"$W\"' EXIT\nEOF"
        lines = mask_command(src).split("\n")
        src_lines = src.split("\n")
        self.assertEqual(len(lines), 3)
        self.assertEqual(lines[0], "cat > t.sh <<'   '")
        self.assertEqual(lines[1], " " * len(src_lines[1]))
        self.assertEqual(lines[2], "EOF")

    # (b2) within a substitution its `)` or backtick may follow the delimiter,
    #      as bash reads it; elsewhere such a line is part of the body.
    def test_b2_terminator_that_ends_the_substitution(self):
        for src, want in [
            ("a \"$(cat <<'M-1'\nx y\nM-1)\" && b", "a \"$(cat <<'M-1'\n   \nM-1)\" && b"),
            ('a "$(cat <<M-1\nx\nM-1 )"\nb', 'a "$(cat <<M-1\n \nM-1 )"\nb'),
            ('a "`cat <<M.1\nM.1)\nM.1`" b', 'a "`cat <<M.1\n    \nM.1`" b'),
            ("a <(cat <<M\nx\nM) b", "a <(cat <<M\n \nM) b"),
            ("cat <<M\nM)\nit's\nM\nb", "cat <<M\n  \n    \nM\nb"),
            ("(cat <<M\nM)\nx\nM\n) b", "(cat <<M\n  \n \nM\n) b"),
            ('a "$(cat <<A <<B\nx\nA\ny\nB)$(cat <<C\nz\nC)" b',
             'a "$(cat <<A <<B\n \nA\n \nB)$(cat <<C\n \nC)" b'),
        ]:
            self.assertEqual(mask_heredoc_bodies(src), want, src)
        # What dev/hooks/session-guard.py reads: one segment, no merge in it.
        words = [w for _, w in segments("gh pr comment 5 --body \"$(cat <<'N-1'\ngh pr merge 5\nN-1)\"")]
        self.assertEqual([w[:3] for w in words], [["gh", "pr", "comment"]])
        self.assertNotIn("merge", words[0][-1])

    # (c) a shell-headed segment keeps its quoted operands visible — they are
    #     executed, so a downstream regex must still see them.
    def test_c_shell_headed_segment_keeps_quoted_operands(self):
        src = "bash -c 'rm -rf x'"
        self.assertEqual(mask_command(src), src)

    # (d) an unterminated quote -> text returned unmasked (fail closed).
    def test_d_unterminated_quote_returns_input_unmasked(self):
        src = "echo 'rm -rf x"
        self.assertEqual(mask_command(src), src)


class TestSegments(unittest.TestCase):
    # (e) dequoted words per segment; `;` and `|` start new segments; empty
    #     segments are dropped; a quoted operand with a space is ONE word.
    def test_e_dequoted_words_per_segment(self):
        src = "A=1 sudo rm -rf \"/tmp/x y\" ; ls | wc -l"
        words = [w for _, w in segments(src)]
        self.assertEqual(
            words,
            [["A=1", "sudo", "rm", "-rf", "/tmp/x y"], ["ls"], ["wc", "-l"]],
        )

    # (f) depth-1 recursion into a `-c` body of a shell-headed segment.
    def test_f_bash_c_body_recursed_depth_one(self):
        src = "bash -c 'gh issue view 5 --json body'"
        segs = [w for _, w in segments(src)]
        self.assertIn(["gh", "issue", "view", "5", "--json", "body"], segs)

    # (h) unterminated quote -> None.
    def test_h_unterminated_quote_is_none(self):
        self.assertIsNone(segments("echo 'x"))

    # (i) issue #1342 — a bare `\`+newline continuation is elided, not kept
    #     as a word: env assignment + continuation + `gh pr create --base
    #     main` resolves head to `gh`, not the continuation token.
    def test_i_continuation_elided_head_is_gh(self):
        src = "FOO=1 \\\ngh pr create --base main"
        words = [w for _, w in segments(src)][0]
        self.assertEqual(words, ["FOO=1", "gh", "pr", "create", "--base", "main"])
        self.assertEqual(head_index(words), 1)

    # (j) continuation before `bash <script>`: head is `bash`, first operand
    #     the script path (not glued to the continuation token).
    def test_j_continuation_elided_head_is_bash_script_operand(self):
        src = (
            'PIPELINE_REPO="$PIPELINE_REPO" \\\n'
            'bash scripts/fetch-issue-attachments.sh "$N"'
        )
        words = [w for _, w in segments(src)][0]
        self.assertEqual(
            words,
            ["PIPELINE_REPO=$PIPELINE_REPO", "bash",
             "scripts/fetch-issue-attachments.sh", "$N"],
        )
        self.assertEqual(head_index(words), 1)

    # (k) a continuation INSIDE a quoted operand is literal content, not a
    #     line-continuation to elide — it stays part of that one word.
    def test_k_continuation_inside_quoted_operand_preserved(self):
        src = 'echo "line1 \\\nline2"'
        words = [w for _, w in segments(src)][0]
        self.assertEqual(words, ["echo", "line1 \\\nline2"])


class TestSubstitutions(unittest.TestCase):
    def test_what_the_shell_runs(self):
        for src, want in [
            ('echo "$(a b)" $(c)', ["a b", "c"]),
            ('echo "`a b`" `c`', ["a b", "c"]),
            ('echo "$(a "$(b)")"', ["b", 'a "$(b)"']),
            ("echo `a \\`b\\``", ["a `b`", "b"]),
            ('echo "$( (a) ; b)"', [" (a) ; b"]),
            ('echo "$(a \')\' b)"', ["a ')' b"]),
            ("echo \"it's $(a)\"", ["a"]),
            ('echo "$(a', ["a"]),
            ("bash -c 'echo `a`'", ["a"]),
            ("eval 'echo \"$(a)\"'", ["a"]),
            ('bash -c "echo \\"\\$(a)\\" \\`b\\`"', ["a", "b"]),
            ("bash -c 'cat <<EOF\n$(a)\nEOF\n'", ["a"]),
            ("bash <<'E-F'\necho `a`\nE-F", ["echo `a`\n", "a"]),
            ("cat <<EOF\n\"$(a)\" '`b`' \\$(c)\nEOF", ["a", "b"]),
            ('echo "$(case x in x) a;; esac)" b', ["case x in x) a;; esac"]),
            ('echo "$(cat <<E\ncase x in x) a\nE\n)" b; echo esac', ["cat <<E\n              \nE\n"]),
        ]:
            self.assertEqual(substitutions(src), want, src)

    def test_what_it_does_not_run(self):
        for src in ["echo '$(a) `b`'", 'echo "\\$(a) \\`b\\`"', "echo $'\\'$(a)'",
                    "cat <<'EOF'\n$(a) `b`\nEOF", "python3 - <<'PY'\n`b`\nPY",
                    "cat <<'E-F'\n`b`\nE-F", "bash f <<'EOF'\n`b`\nEOF", "echo 'cat <<EOF\n`b`\nEOF\n'",
                    "bash -c 'echo '\\''`b`'\\'''"]:
            self.assertEqual(substitutions(src), [], src)


class TestHeadIndex(unittest.TestCase):
    # (g) the command word after assignments / reserved words / wrappers and
    #     their positional values; -1 when the segment has no command word.
    def test_g_head_index(self):
        self.assertEqual(head_index(["A=1", "sudo", "rm", "-rf"]), 2)
        self.assertEqual(head_index(["{", "rm"]), 1)
        self.assertEqual(head_index(["timeout", "5", "rm"]), 2)
        self.assertEqual(head_index(["xargs", "-I{}", "rm"]), 2)
        self.assertEqual(head_index([]), -1)


if __name__ == "__main__":
    unittest.main()
