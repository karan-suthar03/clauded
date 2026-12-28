#!/usr/bin/env python3
"""Claude Code status line. Reads session JSON on stdin, prints one rich line.

Segments (only shown when data is present):
  user@host : dir : git-branch* : model : style : ctx% : $cost : +/-lines : Ns : vX
"""
import json
import os
import platform
import subprocess
import sys
import time

# ---- ANSI helpers -------------------------------------------------------
def c(code, s):
    return f"\033[{code}m{s}\033[0m"

GREEN = "01;32"
BLUE = "01;34"
MAGENTA = "00;35"
CYAN = "00;36"
YELLOW = "00;33"
RED = "00;31"
DIM = "02;37"
SEP = c(DIM, " · ")


def read_input():
    try:
        return json.load(sys.stdin)
    except Exception:
        return {}


def shorten_path(p):
    home = os.path.expanduser("~")
    if p == home:
        return "~"
    if p.startswith(home + os.sep):
        return "~" + p[len(home):]
    return p


def git_segment(cwd):
    try:
        branch = subprocess.run(
            ["git", "--no-optional-locks", "-C", cwd, "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True, text=True, timeout=1,
        )
        if branch.returncode != 0:
            return None
        name = branch.stdout.strip() or "detached"
        # dirty check
        status = subprocess.run(
            ["git", "--no-optional-locks", "-C", cwd, "status", "--porcelain"],
            capture_output=True, text=True, timeout=1,
        )
        dirty = "*" if status.stdout.strip() else ""
        # ahead/behind
        ab = subprocess.run(
            ["git", "--no-optional-locks", "-C", cwd, "rev-list", "--left-right", "--count", "@{u}...HEAD"],
            capture_output=True, text=True, timeout=1,
        )
        arrows = ""
        if ab.returncode == 0 and ab.stdout.strip():
            parts = ab.stdout.split()
            if len(parts) == 2:
                behind, ahead = parts
                if ahead != "0":
                    arrows += f"↑{ahead}"
                if behind != "0":
                    arrows += f"↓{behind}"
        return c(MAGENTA, f"⎇ {name}{dirty}{arrows}")
    except Exception:
        return None


def context_limit(model):
    """Context-window size in tokens for the active model.

    Claude Code appends a ``[1m]`` suffix to the model id/alias when the 1M
    context variant is active (e.g. ``claude-opus-4-8[1m]``). Detect that and
    fall back to the 200k baseline otherwise.
    """
    model = model or {}
    ident = f"{model.get('id', '')} {model.get('display_name', '')}".lower()
    if "[1m]" in ident or "1m context" in ident:
        return 1_000_000
    return 200_000


def _render_ctx(used, limit):
    pct = min(100, int(used * 100 / limit)) if limit else 0
    color = RED if pct >= 80 else (YELLOW if pct >= 50 else CYAN)
    k = used / 1000
    return c(color, f"ctx {pct}% ({k:.0f}k)")


def context_segment(data):
    """Context-window usage.

    Prefer the ``context_window`` object Claude Code passes in the payload
    (authoritative size + token counts, incl. the real 1M size for [1m]
    models). Fall back to estimating from the transcript on older versions
    that don't send it.
    """
    cw = data.get("context_window") or {}
    limit = cw.get("context_window_size")
    used = cw.get("total_input_tokens")
    if limit and used is not None:
        return _render_ctx(used, limit)
    return context_from_transcript(data.get("transcript_path"), data.get("model"))


def context_from_transcript(transcript_path, model=None):
    """Estimate context-window usage from the last usage entry in the transcript."""
    if not transcript_path or not os.path.exists(transcript_path):
        return None
    try:
        last_usage = None
        with open(transcript_path, "r") as f:
            for line in f:
                line = line.strip()
                if not line or '"usage"' not in line:
                    continue
                try:
                    obj = json.loads(line)
                except Exception:
                    continue
                msg = obj.get("message", obj)
                usage = msg.get("usage") if isinstance(msg, dict) else None
                if usage:
                    last_usage = usage
        if not last_usage:
            return None
        used = (
            last_usage.get("input_tokens", 0)
            + last_usage.get("cache_read_input_tokens", 0)
            + last_usage.get("cache_creation_input_tokens", 0)
        )
        return _render_ctx(used, context_limit(model))
    except Exception:
        return None


def _fmt_eta(resets_at):
    """Compact 'time until reset' from a unix timestamp (e.g. '2h13m', '3d4h')."""
    if not resets_at:
        return ""
    try:
        secs = int(resets_at - time.time())
    except Exception:
        return ""
    if secs <= 0:
        return ""
    if secs >= 86400:
        return f"{secs // 86400}d{(secs % 86400) // 3600}h"
    if secs >= 3600:
        return f"{secs // 3600}h{(secs % 3600) // 60}m"
    return f"{max(1, secs // 60)}m"


def rate_limit_segments(data):
    """Usage-limit gauges: 5-hour and 7-day (weekly) windows."""
    rl = data.get("rate_limits") or {}
    out = []
    for key, label in (("five_hour", "5h"), ("seven_day", "7d")):
        info = rl.get(key) or {}
        pct = info.get("used_percentage")
        if pct is None:
            continue
        pct_i = int(round(pct))
        color = RED if pct_i >= 80 else (YELLOW if pct_i >= 50 else GREEN)
        eta = _fmt_eta(info.get("resets_at"))
        text = f"{label} {pct_i}%" + (f" ({eta})" if eta else "")
        out.append(c(color, text))
    return out


def main():
    # Windows consoles default to cp1252, which can't encode the glyphs below.
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

    data = read_input()

    cwd = (
        data.get("workspace", {}).get("current_dir")
        or data.get("cwd")
        or os.getcwd()
    )

    segments = []

    # user@host
    user = os.environ.get("USER") or os.environ.get("USERNAME") or "user"
    host = platform.node().split(".")[0]
    segments.append(c(GREEN, f"{user}@{host}"))

    # dir
    segments.append(c(BLUE, shorten_path(cwd)))

    # git
    g = git_segment(cwd)
    if g:
        segments.append(g)

    # model
    model = data.get("model", {}).get("display_name")
    if model:
        segments.append(c(CYAN, model))

    # output style
    style = data.get("output_style", {}).get("name")
    if style and style not in ("default", "null", None):
        segments.append(c(YELLOW, style))

    # context usage
    ctx = context_segment(data)
    if ctx:
        segments.append(ctx)
    elif data.get("exceeds_200k_tokens"):
        segments.append(c(RED, "ctx >200k"))

    # usage limits (5h / 7d)
    segments.extend(rate_limit_segments(data))
    # mirror usage to a file so Claude can read it (status line itself is UI-only)
    try:
        import json as _j, os as _o
        with open(_o.path.expanduser("~/.claude/usage.json"), "w") as _f:
            _j.dump(data.get("rate_limits") or {}, _f)
    except Exception:
        pass

    cost = data.get("cost", {})

    # lines changed
    added = cost.get("total_lines_added", 0)
    removed = cost.get("total_lines_removed", 0)
    if added or removed:
        segments.append(c(GREEN, f"+{added}") + c(DIM, "/") + c(RED, f"-{removed}"))

    # session duration
    dur = cost.get("total_duration_ms")
    if dur:
        secs = int(dur / 1000)
        if secs >= 3600:
            t = f"{secs // 3600}h{(secs % 3600) // 60}m"
        elif secs >= 60:
            t = f"{secs // 60}m{secs % 60}s"
        else:
            t = f"{secs}s"
        segments.append(c(DIM, t))

    # version
    ver = data.get("version")
    if ver:
        segments.append(c(DIM, f"v{ver}"))

    sys.stdout.write(SEP.join(segments))


if __name__ == "__main__":
    main()
