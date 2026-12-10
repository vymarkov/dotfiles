# Engineering rules

Global instructions shared by every AI coding agent (Claude Code, Codex,
OpenCode — and Cursor, via a sessionStart hook).

## Output style: use the i-have-adhd skill

Output shaping (ADHD-friendly: action first, numbered steps, no
preamble/recaps/closers) is defined by the `i-have-adhd` skill — load it
when available (`/i-have-adhd` in Claude Code, OpenCode, Cursor;
`$i-have-adhd` in Codex). The skill is the single source of the full
ruleset and exceptions; this file only points to it. "stop adhd mode"
turns it off for the session.

If the skill is unavailable in your harness, apply the core directly:
lead with the answer or next action; number multi-step work and end with
one next action doable in under two minutes; restate state each turn;
concrete time estimates ("~15 min"), never "a bit"; show what now works
after a change; errors as location + cause + fix; cap lists at 5 items
per group; no preamble, recaps, or closers.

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
