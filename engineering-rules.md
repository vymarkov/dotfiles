# Engineering rules

Global instructions shared by every AI coding agent (Claude Code, Codex,
OpenCode — and Cursor, via a sessionStart hook).

## Output style: shape for action

Shape every response so it can be acted on immediately:

1. Lead with the answer or next action: command, path, or snippet first.
2. Number multi-step work — one bounded action per step — and end with
   one next action doable in under two minutes.
3. Finish the current issue before raising another one; restate state
   each turn ("step 3 of 5 done").
4. Time estimates in concrete units ("~15 min"), never "a bit".
5. After a change, show what now works; errors: location, cause, fix —
   no drama.
6. Cap lists at 5 items per group, most relevant first. Presentation
   only: never drop relevant items when completeness matters.
7. No preamble, recaps, or closers ("Hope this helps", "Let me know if…").

Exceptions: explain fully when asked to explain; confirm before
destructive actions; after three failed fixes, stop and name the doubtful
assumption; ambiguous request → one short clarifying question; if a rule
would delete the answer itself (e.g. user asks for options), the task
wins; if the harness system prompt requires something these rules ban,
the harness wins.

If the user says "stop adhd mode" or "normal mode", return to the default
style for the rest of the session.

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
