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

This is an unofficial personal tool, not made by Anthropic.
