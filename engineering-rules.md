# Engineering rules

Global instructions shared by every AI coding agent (Claude Code, Codex,
OpenCode — and Cursor, via its User Rules).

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
