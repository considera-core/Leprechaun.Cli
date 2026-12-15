<#
.SYNOPSIS
    FnAppCleanCasing : scans Angular i18n-marked template text for
    improper Title Casing. Company policy is sentence case - only the first
    word of a phrase is capitalized (e.g. "Review order", not "Review Order").

    This is a heuristic scanner: it flags plain alphabetic capitalized words
    that are not in the exceptions list below. Proper nouns / product names /
    acronyms not yet in that list will show up as false positives - extend
    the list rather than trusting -Fix blindly on unfamiliar phrases.

.OUTPUTS
    Exit 0 - no violations found
    Exit 2 - violations found (written to -ReportPath)
    Exit 1 - error (bad path, etc.)
#>
param(
    [Parameter(Mandatory = $true)][string]$ClientPath,
    [Parameter(Mandatory = $true)][string]$ReportPath,
    [switch]$Fix
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $ClientPath)) {
    Write-Output "Client path not found: $ClientPath"
    exit 1
}

# Words allowed to stay capitalized mid-phrase: proper nouns, product names,
# and acronyms used in this codebase. Extend as false positives show up.
$ExceptionWords = @(
    'Angular', 'Vanguard', 'Vitals', 'Eagle', 'Tyler',
    'ID', 'URL', 'API', 'PDF', 'SSN', 'FAQ', 'FAQs'
)
$ExceptionSet = [System.Collections.Generic.HashSet[string]]::new([string[]]$ExceptionWords)

$SrcPath = Join-Path $ClientPath 'src'
if (-not (Test-Path -LiteralPath $SrcPath)) { $SrcPath = $ClientPath }

$htmlFiles = Get-ChildItem -LiteralPath $SrcPath -Recurse -Filter '*.html' -File |
    Where-Object { $_.FullName -notmatch '\\node_modules\\' -and $_.FullName -notmatch '\\dist\\' }

# Matches text content of any element carrying an i18n attribute/directive:
#   <span i18n>Review Order</span>
#   <button i18n-title title="Review Order">...
# Limitation: elements whose text contains nested markup (e.g. <span i18n><b>Order</b></span>)
# are not matched - there is no plain-text run for the [^<]+ group to capture.
$i18nElement = [regex]'<([a-zA-Z][\w-]*)\b([^>]*?)\bi18n\b(?!-)([^>]*?)>([^<]+)</\1>'
$i18nAttr = [regex]'\bi18n(?:-[\w-]+)?\s*=\s*"([^"]*)"'

# Walks the words in $text and decides, per word, whether it's a Title Case
# violation. A word is allowed to stay capitalized if it's the first word of
# the text OR the first word of a new sentence (previous word ended in
# . ! or ?, optionally followed by a closing quote/paren) OR it's in the
# exceptions list. Splitting with a capturing group keeps whitespace/newlines
# (common inside multi-line elements) as their own tokens so they don't get
# mistaken for the "first word".
function Get-CasingAnalysis([string]$text) {
    $parts = $text -split '(\s+)'
    $result = New-Object 'System.Collections.Generic.List[object]'
    $expectCapital = $true
    foreach ($token in $parts) {
        if ($token -eq '' -or $token -match '^\s+$') {
            $result.Add([pscustomobject]@{ Token = $token; IsWord = $false; Flagged = $false; Suggested = $token })
            continue
        }
        $bare = $token -replace '[^\p{L}]', ''
        $isTitleCaseWord = $bare.Length -gt 0 -and ($bare -cmatch '^[A-Z][a-z]+$') -and (-not $ExceptionSet.Contains($bare))
        $flag = (-not $expectCapital) -and $isTitleCaseWord
        $suggested = $token
        if ($flag) {
            $suggested = $token.Substring(0, 1).ToLower() + $token.Substring(1)
        }
        $result.Add([pscustomobject]@{ Token = $token; IsWord = $true; Flagged = $flag; Suggested = $suggested })
        $expectCapital = $token -match '[.!?]["'')\]]*$'
    }
    return $result
}

function Get-FlaggedWords([string]$text) {
    return @((Get-CasingAnalysis $text) | Where-Object { $_.Flagged } | ForEach-Object { $_.Token })
}

function ConvertTo-SentenceCase([string]$text) {
    return [string]::Join('', ((Get-CasingAnalysis $text) | ForEach-Object { $_.Suggested }))
}

$violations = New-Object 'System.Collections.Generic.List[object]'

foreach ($file in $htmlFiles) {
    $content = Get-Content -LiteralPath $file.FullName -Raw
    if ([string]::IsNullOrEmpty($content)) { continue }

    $fileViolations = New-Object 'System.Collections.Generic.List[object]'

    foreach ($m in $i18nElement.Matches($content)) {
        $g = $m.Groups[4]
        $flagged = Get-FlaggedWords $g.Value
        if ($flagged.Count -gt 0) {
            $lineNo = $content.Substring(0, $m.Index).Split("`n").Count
            $fileViolations.Add([pscustomobject]@{
                Start = $g.Index; Length = $g.Length; Line = $lineNo
                Text = $g.Value; Flagged = ($flagged -join ', ')
                Suggested = (ConvertTo-SentenceCase $g.Value)
            })
        }
    }

    foreach ($m in $i18nAttr.Matches($content)) {
        $g = $m.Groups[1]
        $flagged = Get-FlaggedWords $g.Value
        if ($flagged.Count -gt 0) {
            $lineNo = $content.Substring(0, $m.Index).Split("`n").Count
            $fileViolations.Add([pscustomobject]@{
                Start = $g.Index; Length = $g.Length; Line = $lineNo
                Text = $g.Value; Flagged = ($flagged -join ', ')
                Suggested = (ConvertTo-SentenceCase $g.Value)
            })
        }
    }

    if ($fileViolations.Count -eq 0) { continue }

    foreach ($v in $fileViolations) {
        $violations.Add([pscustomobject]@{
            File = $file.FullName; Line = $v.Line
            Text = $v.Text.Trim(); Flagged = $v.Flagged; Suggested = $v.Suggested.Trim()
        })
    }

    if ($Fix) {
        # Apply right-to-left (by Start, descending) so earlier offsets stay valid
        # as later-in-file replacements shift the string.
        $updated = $content
        foreach ($v in ($fileViolations | Sort-Object Start -Descending)) {
            $updated = $updated.Remove($v.Start, $v.Length).Insert($v.Start, $v.Suggested)
        }
        if ($updated -cne $content) {
            Set-Content -LiteralPath $file.FullName -Value $updated -NoNewline
        }
    }
}

if ($violations.Count -eq 0) {
    "No improper Title Casing found under $SrcPath" | Set-Content -LiteralPath $ReportPath
    exit 0
}

$reportLines = foreach ($v in $violations) {
    "$($v.File):$($v.Line)"
    "  found:     $($v.Text)"
    "  suggested: $($v.Suggested)"
    "  flagged:   $($v.Flagged)"
    ""
}
$reportLines | Set-Content -LiteralPath $ReportPath

$fileCount = ($violations.File | Select-Object -Unique).Count
Write-Output "Found $($violations.Count) possible casing violation(s) across $fileCount file(s). See $ReportPath"
if ($Fix) {
    Write-Output "Applied conservative in-place fixes where safe. Re-run without -Fix to confirm, and manually review any proper nouns caught by the exceptions list."
}
exit 2
