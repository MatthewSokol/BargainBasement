# Builds the CurseForge upload: dist\BargainBasement-<version>.zip with one top-level BargainBasement\ folder
# (the addon files plus LICENSE). The version comes from the release tag vX.Y.Z on HEAD (only v* tags:
# a local candidate/vX.Y.Z tag can sit on the same commit); -Version 1.2.3-test builds a test zip from any
# commit. The .toc's @project-version@ is filled in, as the BigWigs packager does. Zip entries use forward
# slashes, which Compress-Archive on Windows PowerShell 5.1 doesn't, and are dated 00:00 UTC of today,
# like the commits, so the zip doesn't show when you worked.
param([string]$Version)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$src = Join-Path $root "BargainBasement"
if (-not $Version) {
    $ErrorActionPreference = "Continue" # git writes to stderr on an untagged commit
    $tag = git -C $root describe --tags --exact-match --match "v[0-9]*" 2>$null
    $ErrorActionPreference = "Stop"
    if (-not $tag) { throw "HEAD has no vX.Y.Z release tag. Tag it, or pass -Version for a test build." }
    $Version = $tag.Trim().Substring(1)
}

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$zipPath = Join-Path $dist "BargainBasement-$Version.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }

# DemoShots.lua (the demo's screenshot mode) is dev-only: left out, and its #@do-not-package@ block in the .toc
# is cut, as the BigWigs packager does.
$files = @(Get-ChildItem $src -Recurse -File | Where-Object { $_.Name -ne "DemoShots.lua" } | ForEach-Object {
    @{ Path = $_.FullName; Entry = "BargainBasement/" + $_.FullName.Substring($src.Length + 1).Replace('\', '/') }
})
$files += @{ Path = (Join-Path $root "LICENSE"); Entry = "BargainBasement/LICENSE" }

$stamp = [DateTimeOffset]::new([DateTime]::UtcNow.Date, [TimeSpan]::Zero)
$zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($f in $files) {
        $entry = $zip.CreateEntry($f.Entry, [System.IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = $stamp
        $out = $entry.Open()
        try {
            if ($f.Entry -like "*.toc") {
                $text = [IO.File]::ReadAllText($f.Path).Replace("@project-version@", "v$Version")
                $text = [regex]::Replace($text, "(?ms)^#@do-not-package@.*?^#@end-do-not-package@\r?\n", "")
                $bytes = (New-Object System.Text.UTF8Encoding $false).GetBytes($text)
                $out.Write($bytes, 0, $bytes.Length)
            } else {
                $in = [System.IO.File]::OpenRead($f.Path)
                try { $in.CopyTo($out) } finally { $in.Dispose() }
            }
        } finally { $out.Dispose() }
    }
} finally { $zip.Dispose() }
Write-Host "Built $zipPath ($($files.Count) files)"
