<!--
The body of a pipeline-next issue. scripts/next-validate-issue-body.sh checks it, before
the issue is written and again when a run takes it in.

- Keep the five level-2 headings. Replace every <...>. Write "None." where a section has
  nothing to say. Other level-2 sections may be added, but no "Files to change", and right
  after Affected areas none whose heading says not to change something.
- Number the cases A1, A2, A3 without a gap. Each has its own level-3 heading, at the
  start of the line and in Acceptance, as below: the run finds no other.
  Put none in a comment: the run counts it. Each states Given,
  When and Expected; a field may run over several lines or hold a code block.
- Mark a case (review), as A2 is below, only when nothing can be executed to test it:
  documentation, configuration, a pure refactor. Otherwise leave the mark out.
- Affected areas: one file per line, with its full path from the project's root, below a
  folder too, bare or in code marks. The run reads every file name there, one in a note or a
  comment included, to keep issues that touch the same file apart, so name no file that will
  not change. A note may follow after a space, without the words "do not change" or the like.
  No headings, links, line numbers, quotes, bold paths or sentences there. Put ./ before a
  name that starts with a mark, as in ./_config.yml, and before a top-folder name that
  follows another path in its item. Use no name with a space. The run passes over folders,
  names with * or ?, names with [ ] that git does not track (app/[id]/page.tsx is read once
  git tracks it), and a file in the top folder or not there yet whose extension it does not
  know, such as Makefile or src/new.rs.
- Notes: a line "Blocked by #<number>" makes the run build that issue first.
- Leave this comment out of the issue.
-->
## Context

<What is wrong or missing, and why it matters>

## Scope

- <One thing this issue covers>

## Acceptance

### A1: <What this case shows>

- **Given:** <the starting state>
- **When:** <the action>
- **Expected:** <the result an outsider can observe>

### A2 (review): <What a reviewer confirms>

- **Given:** <what the reviewer opens>
- **When:** <what the reviewer looks for>
- **Expected:** <the evidence that settles it>

## Affected areas

- <path of a file that changes>

## Notes

- <Constraints, decisions and blockers from the discussion>
