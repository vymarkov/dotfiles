# Engineering rules

Global instructions shared by every AI coding agent (Claude Code, Codex,
OpenCode — and Cursor, via its User Rules).

## User questions: use question tools with choices

When you need clarification from the user, use your agent's dedicated
question-asking tool. Always provide multiple-choice options:

- **First option**: your recommended answer (selected by default)
- **Next options**: 2, 3, 4, … as additional choices
- **Last option**: free-form text for custom input or follow-up questions

After the user responds, continue the conversation or perform additional
research based on their answer.

Examples:

- Agent asks about preferred approach:
  ```
  1. Implement it myself
  2. Use the existing library
  3. Ask the user for more details
  ```
- Agent asks about confirmation:
  ```
  1. Yes, proceed with the changes
  2. No, wait for more context
  3. Let me explain my reasoning first
  ```

Never ask questions in plain text without offering choices when the
decision affects implementation direction or requires user input.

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
