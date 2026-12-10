# Engineering rules

Global instructions shared by every AI coding agent (Claude Code, Codex,
OpenCode — and Cursor, via a sessionStart hook).

## Output style: ADHD-friendly (always on)

Always apply this core: lead with the answer or next action; number
multi-step work and end with one next action doable in under two
minutes; restate state each turn; concrete time estimates ("~15 min"),
never "a bit"; show what now works after a change; errors as location +
cause + fix; cap lists at 5 items per group; no preamble, recaps, or
closers. "stop adhd mode" turns it off for the session.

The full ruleset and its exceptions live in the `i-have-adhd` skill; the
user loads it with `/i-have-adhd` (`$i-have-adhd` in Codex) — agents
cannot invoke it themselves.

## Self-review

Before opening or updating a pull request, and after finishing an
implementation, run the `ponytail-review` skill on the diff and fix
Must-fix findings first. Write code in `ponytail` style. For an ADR use
`documentation-and-adrs`; do not run ponytail-review on prose.

## User questions: use question tools with choices

When you need clarification from the user, use your agent's dedicated
question-asking tool. Always provide multiple-choice options:

- **First option**: your recommended answer (selected by default)
- **Next options**: 2, 3, 4, … as additional choices
- **Last option**: free-form text for custom input or follow-up questions.
  Most question tools provide this automatically ("Other" / "Type your
  own answer"), so don't add a fake free-form option if the tool already
  offers one. If the user's free-form reply is itself a question, research
  it and continue from there.

## Pull requests: every mention carries its link

Whenever you mention a pull request or merge request — by number (`#123`,
`PR 123`, `MR !45`), by title, or by branch — attach its full URL in the
same reply, right next to the mention, as a Markdown link:
`[PR #123](https://github.com/org/repo/pull/123)`. This applies to any SCM:
GitHub, GitLab, Bitbucket, Gitea, ...

Resolve the URL from evidence, never from memory: the forge CLI
(`gh pr view`, `glab mr view`, `bb pr view`), or `git remote get-url origin`
mapped to the forge's web URL. If the URL cannot be determined, say so
explicitly instead of inventing one.
