# PreToolUse hook for the KakaoTalk memo tool: checks the recycling message before it is sent.
# Keep this file ASCII only: PowerShell 5.1 garbles non-ASCII in a .ps1 without BOM. Korean/emoji use \uXXXX escapes.
# Exit 0 = allow, exit 2 = block (stderr goes back to Claude).
$ErrorActionPreference = 'Stop'

try {
    $reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), (New-Object System.Text.UTF8Encoding $false))
    $raw = $reader.ReadToEnd()
    $msg = [string](($raw | ConvertFrom-Json).tool_input.message)
} catch {
    exit 0  # cannot read input: do not block
}

$msg = $msg -replace "`r`n", "`n"

# Only check the recycling message. Other memos pass.
$startPattern = '^\u267B\uFE0F? \uC624\uB298 \uC800\uB141 \uBC30\uCD9C'
if ($msg -notmatch $startPattern) { exit 0 }

$errors = @()

# 1) length: count characters (emoji pair = 1)
$len = $msg.Length - [regex]::Matches($msg, '[\uD800-\uDBFF]').Count
if ($len -gt 200) { $errors += "Message is $len chars. Limit is 200." }

# 2) format: header, time+region, verdict (must start with one of 3 words), time, blank line, source footer
#    verdict words: \uAC00\uB2A5 (ok) | \uBD88\uAC00 (no) | \uD655\uC778\uBD88\uAC00 (unknown)
$format = '^\u267B\uFE0F? \uC624\uB298 \uC800\uB141 \uBC30\uCD9C \(\d{1,2}/\d{1,2} [\uAC00-\uD7A3]\)\n' +
          '\u23F0\uFE0F? \d{2}:\d{2} \uD655\uC778 \u00B7 [^\n]+\n\n' +
          '\u25AA \uD310\uC815\n(\uAC00\uB2A5|\uBD88\uAC00|\uD655\uC778\uBD88\uAC00)( [^\n]+)?\n' +
          '\u25AA \uBC30\uCD9C \uC2DC\uAC04\n[^\n]+\n\n' +
          '\u203B [^\n]+ \uC548\uB0B4 \uAE30\uC900$'
if ($msg -notmatch $format) { $errors += 'Message does not match the required template (blank lines, item lines, source footer).' }

if ($errors.Count -gt 0) {
    [Console]::Error.WriteLine('Blocked by recycle-plugin: ' + ($errors -join ' '))
    exit 2
}
exit 0
