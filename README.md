# clauded

An interactive launcher menu for [Claude Code](https://claude.com/claude-code) on Windows, written in PowerShell.

Run `clauded` to pick what to start: resume or continue a session, or open a new one with a chosen model, effort level, permission mode, worktree, name or extra directories. It also covers headless runs, remote control and maintenance commands such as `doctor`, `update` and `mcp`.

> **Warning:** most sessions start with `--verbose --dangerously-skip-permissions`, so Claude Code runs commands and edits files without asking first. To change this, edit `$Defaults` near the top of `clauded.ps1`.

## Install

You need Windows and `claude` on your PATH.

Put `clauded.ps1` and `clauded.cmd` together in a folder on your PATH, for example `%USERPROFILE%\.local\bin`.

## Use

```
clauded              open the menu
clauded <args>       skip the menu and run claude with the defaults plus your args
```

Keys: Up/Down or `j`/`k` to move, Enter to select, a hotkey to pick directly, Esc to go back.

## Status line

`statusline.py` is a separate, optional status line for Claude Code. It needs Python 3 and nothing else.

```
user@host · ~ · Opus 5.6 · ctx 5% (56k) · 5h 16% (1h0m) · 7d 7% (6d2h) · 2m6s · v2.1.358
```

It shows the folder, model, context used, 5-hour and 7-day usage limits with time until reset, session time and version. The git branch, output style and lines changed appear when there is something to show. Context and limits turn yellow at 50% and red at 80%.

To use it, copy `statusline.py` to your `.claude` folder and add this to `.claude/settings.json`, with your own paths:

```json
"statusLine": {
  "type": "command",
  "command": "python C:/Users/you/.claude/statusline.py",
  "refreshInterval": 5
}
```

It also saves the latest usage limits to `~/.claude/usage.json`, so Claude or other scripts can read them.

This is an unofficial personal tool, not made by Anthropic.
