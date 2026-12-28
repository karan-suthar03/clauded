# clauded - interactive launcher for Claude Code (Windows / PowerShell port of ~/clauded.sh).
# Keyboard: Up/Down (or j/k) to move, Enter to pick, a hotkey to pick directly, Esc to go back.
# Defaults applied to every "new session" launch:
$Defaults = @('--verbose', '--dangerously-skip-permissions')

$ErrorActionPreference = 'Stop'
$E = [char]27
$Coral = "$E[38;2;204;120;92m"      # #CC785C
$CoralBg = "$E[48;2;204;120;92m$E[38;2;20;20;20m"
$Dim = "$E[2m"
$Bold = "$E[1m"
$R = "$E[0m"

try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

if (-not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Write-Host "clauded: 'claude' not on PATH." -ForegroundColor Red
    exit 1
}

# ---- launching -----------------------------------------------------------
function Start-Claude { param([string[]]$ArgList)
    Clear-Host
    & claude @ArgList
    exit $LASTEXITCODE
}
function Run-Claude { Start-Claude ($Defaults + $args) }   # new sessions: inject defaults
function Run-Raw    { Start-Claude $args }                 # subcommands: no defaults

# Split a typed string into args, honouring "double quotes".
function Split-Args([string]$s) {
    [regex]::Matches($s, '"([^"]*)"|(\S+)') | ForEach-Object {
        if ($_.Groups[1].Success) { $_.Groups[1].Value } else { $_.Groups[2].Value }
    }
}

# ---- UI helpers ----------------------------------------------------------
# $items: array of @(hotkey, label). Returns the chosen hotkey, or $null on Esc.
function Show-Menu([string]$Title, [string]$Prompt, [object[]]$Items) {
    $sel = 0
    $width = [Math]::Max(60, (($Items | ForEach-Object { $_[1].Length }) | Measure-Object -Maximum).Maximum + 10)
    $line = [string]::new([char]0x2500, $width)
    try { [Console]::CursorVisible = $false } catch {}
    try {
        while ($true) {
            $sb = [Text.StringBuilder]::new()
            [void]$sb.AppendLine("")
            [void]$sb.AppendLine("  $Coral$Bold$Title$R")
            [void]$sb.AppendLine("  $Dim$Prompt$R")
            [void]$sb.AppendLine("  $Coral$line$R")
            for ($i = 0; $i -lt $Items.Count; $i++) {
                $k = $Items[$i][0]; $label = $Items[$i][1]
                if ($i -eq $sel) {
                    $text = (" {0}  {1}" -f $k, $label).PadRight($width)
                    [void]$sb.AppendLine("  $CoralBg$text$R")
                } else {
                    [void]$sb.AppendLine("   $Coral$k$R  $label")
                }
            }
            [void]$sb.AppendLine("  $Coral$line$R")
            [void]$sb.AppendLine("  ${Dim}Up/Down move - Enter select - hotkey jumps - Esc back$R")
            Clear-Host
            [Console]::Write($sb.ToString())

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow'   { $sel = ($sel - 1 + $Items.Count) % $Items.Count; continue }
                'DownArrow' { $sel = ($sel + 1) % $Items.Count; continue }
                'Home'      { $sel = 0; continue }
                'End'       { $sel = $Items.Count - 1; continue }
                'Enter'     { return $Items[$sel][0] }
                'Escape'    { return $null }
            }
            $ch = [string]$key.KeyChar
            if ($ch -eq 'k') { $sel = ($sel - 1 + $Items.Count) % $Items.Count; continue }
            if ($ch -eq 'j') { $sel = ($sel + 1) % $Items.Count; continue }
            $hit = $Items | Where-Object { $_[0] -ieq $ch } | Select-Object -First 1
            if ($hit) { return $hit[0] }
        }
    } finally {
        try { [Console]::CursorVisible = $true } catch {}
    }
}

function Ask([string]$Title, [string]$Prompt) {
    Clear-Host
    Write-Host ""
    Write-Host "  $Coral$Bold$Title$R"
    Write-Host "  $Dim(leave blank to go back)$R"
    Write-Host ""
    return (Read-Host "  $Prompt").Trim()
}

# ---- submenus ------------------------------------------------------------
function Submenu-Model {
    $p = Show-Menu 'Model' 'Pick a model for the new session.' @(
        @('1', 'opus     (latest Opus alias)'),
        @('2', 'sonnet   (latest Sonnet alias)'),
        @('3', 'haiku    (latest Haiku alias)'),
        @('4', 'claude-opus-5-5     (explicit)'),
        @('5', 'claude-sonnet-5-5   (explicit)'),
        @('6', 'claude-haiku-5-5    (explicit)'),
        @('B', 'Back'))
    switch ($p) {
        '1' { Run-Claude --model opus }
        '2' { Run-Claude --model sonnet }
        '3' { Run-Claude --model haiku }
        '4' { Run-Claude --model claude-opus-5-5 }
        '5' { Run-Claude --model claude-sonnet-5-5 }
        '6' { Run-Claude --model claude-haiku-5-5 }
    }
}

function Submenu-Effort {
    $p = Show-Menu 'Effort' 'Pick an effort level for the new session.' @(
        @('1', 'low'), @('2', 'medium'), @('3', 'high'), @('4', 'xhigh'), @('5', 'max'), @('B', 'Back'))
    $map = @{ '1' = 'low'; '2' = 'medium'; '3' = 'high'; '4' = 'xhigh'; '5' = 'max' }
    if ($p -and $map.ContainsKey($p)) { Run-Claude --effort $map[$p] }
}

function Submenu-PermissionMode {
    $p = Show-Menu 'Permission mode' 'Pick a permission mode for the new session.' @(
        @('1', 'plan          (read-only planning)'),
        @('2', 'acceptEdits   (auto-accept edits)'),
        @('3', 'auto          (auto mode)'),
        @('4', 'dontAsk       (no prompts)'),
        @('5', 'default       (normal)'),
        @('B', 'Back'))
    $map = @{ '1' = 'plan'; '2' = 'acceptEdits'; '3' = 'auto'; '4' = 'dontAsk'; '5' = 'default' }
    # A permission mode contradicts --dangerously-skip-permissions, so keep only --verbose.
    if ($p -and $map.ContainsKey($p)) { Start-Claude @('--verbose', '--permission-mode', $map[$p]) }
}

function Submenu-Worktree {
    # (tmux variants from the Linux version omitted - no tmux on Windows)
    $p = Show-Menu 'Worktree' 'Create a git worktree for the new session.' @(
        @('1', 'Worktree, auto-named'),
        @('2', 'Worktree, custom name'),
        @('B', 'Back'))
    switch ($p) {
        '1' { Run-Claude -w }
        '2' { $n = Ask 'Worktree name' 'Name for the worktree'; if ($n) { Run-Claude -w $n } }
    }
}

function Submenu-ResumeFromPR {
    $v = Ask 'Resume from PR' 'PR number/URL (blank = picker; Esc not supported here)'
    if ($v) { Run-Claude --from-pr $v } else { Run-Claude --from-pr }
}

function Submenu-Headless {
    $p = Ask 'Headless (-p)' 'Prompt to run headlessly'
    if ($p) { Run-Claude -p $p }
}

function Submenu-SessionName {
    $n = Ask 'New named session' 'Display name for the session'
    if ($n) { Run-Claude -n $n }
}

function Submenu-AddDir {
    $d = Ask 'Add directories' 'Extra dirs (space-separated; quote paths with spaces)'
    if ($d) { Start-Claude ($Defaults + @('--add-dir') + @(Split-Args $d)) }
}

function Submenu-AppendSysPrompt {
    $p = Ask 'Append system prompt' 'Text to append to the system prompt'
    if ($p) { Run-Claude --append-system-prompt $p }
}

function Submenu-Management {
    while ($true) {
        $p = Show-Menu 'Management' 'Claude Code maintenance & config.' @(
            @('1', 'doctor    (health check / auto-updater)'),
            @('2', 'update    (check & install updates)'),
            @('3', 'auth      (manage authentication)'),
            @('4', 'mcp       (configure MCP servers)'),
            @('5', 'plugins   (manage plugins)'),
            @('6', 'agents    (manage background agents)'),
            @('7', 'auto-mode (inspect auto mode classifier)'),
            @('8', 'setup-token (long-lived auth token)'),
            @('9', 'install   (install native build)'),
            @('0', 'project   (manage project state)'),
            @('V', 'version'),
            @('B', 'Back'))
        switch ($p) {
            '1' { Run-Raw doctor }
            '2' { Run-Raw update }
            '3' { Run-Raw auth }
            '4' { Run-Raw mcp }
            '5' { Run-Raw plugins }
            '6' { Run-Raw agents }
            '7' { Run-Raw auto-mode }
            '8' { Run-Raw setup-token }
            '9' { Run-Raw install }
            '0' { Run-Raw project }
            'V' { Clear-Host; & claude --version; [void](Read-Host 'press enter') }
            default { return }
        }
    }
}

function Submenu-Toggles {
    $p = Show-Menu 'Toggles & integrations' 'Single-flag new sessions.' @(
        @('1', 'ide          (auto-connect to IDE)'),
        @('2', 'chrome       (Chrome integration on)'),
        @('3', 'no-chrome    (Chrome integration off)'),
        @('4', 'brief        (enable SendUserMessage)'),
        @('5', 'bare         (minimal mode, no plugins/hooks/memory)'),
        @('6', 'fork-session (resume but new session ID)'),
        @('B', 'Back'))
    switch ($p) {
        '1' { Run-Claude --ide }
        '2' { Run-Claude --chrome }
        '3' { Run-Claude --no-chrome }
        '4' { Run-Claude --brief }
        '5' { Start-Claude @('--verbose', '--bare') }   # --bare: drop skip-perms default
        '6' { Run-Claude --resume --fork-session }
    }
}

function Submenu-Remote {
    $p = Show-Menu 'Remote control' 'Remote-controlled sessions.' @(
        @('1', 'remote-control (auto-named)'),
        @('2', 'remote-control with custom name'),
        @('B', 'Back'))
    switch ($p) {
        '1' { Run-Claude --remote-control }
        '2' { $n = Ask 'Remote control name' 'Session name'; if ($n) { Run-Claude --remote-control $n } }
    }
}

function Submenu-Advanced {
    Clear-Host
    Write-Host "Advanced launch - type flags & prompt. They will be appended to:"
    Write-Host "  claude $($Defaults -join ' ')"
    Write-Host "Leave blank to cancel. Use `"double quotes`" for values with spaces."
    Write-Host ""
    $extra = Read-Host "claude $($Defaults -join ' ')"
    if ($extra.Trim()) { Start-Claude ($Defaults + @(Split-Args $extra)) }
}

# ---- main ----------------------------------------------------------------
# Pass-through: `clauded <args>` skips the menu and launches with defaults.
if ($args.Count -gt 0) { Start-Claude ($Defaults + $args) }

while ($true) {
    $p = Show-Menu 'clauded - Claude Code launcher' "Defaults for new sessions: $($Defaults -join ' ')" @(
        @('1', "Resume last     (--resume picker)"),
        @('2', 'New session     (clean start)'),
        @('3', 'Continue        (-c, most recent in this dir)'),
        @('4', 'Headless        (-p, run a prompt then exit)'),
        @('5', 'Resume from PR  (--from-pr)'),
        @('6', 'New session -> pick model'),
        @('7', 'New session -> pick effort'),
        @('8', 'New session -> permission mode (plan / acceptEdits / ...)'),
        @('9', 'New session -> worktree'),
        @('N', 'New session -> named (-n)'),
        @('A', 'New session -> add dirs (--add-dir)'),
        @('S', 'New session -> append system prompt'),
        @('T', 'Toggles & integrations (--ide / --chrome / --bare / ...)'),
        @('R', 'Remote control'),
        @('M', 'Management (doctor / update / auth / mcp / plugins / agents)'),
        @('X', 'Advanced - type custom flags'),
        @('Q', 'Quit'))
    switch ($p) {
        '1' { Run-Claude --resume }
        '2' { Run-Claude }
        '3' { Run-Claude -c }
        '4' { Submenu-Headless }
        '5' { Submenu-ResumeFromPR }
        '6' { Submenu-Model }
        '7' { Submenu-Effort }
        '8' { Submenu-PermissionMode }
        '9' { Submenu-Worktree }
        'N' { Submenu-SessionName }
        'A' { Submenu-AddDir }
        'S' { Submenu-AppendSysPrompt }
        'T' { Submenu-Toggles }
        'R' { Submenu-Remote }
        'M' { Submenu-Management }
        'X' { Submenu-Advanced }
        default { Clear-Host; exit 0 }
    }
}
