# scripts/verify.ps1
# Runs build_rbxlx.ps1, validates XML well-formedness & Rojo parity,
# checks ModuleScript return hygiene, detects duplicate config IDs,
# and verifies cross-references across Cars, Upgrades, Cosmetics, Tracks, Opponents, Story, and Remotes.

param(
    [string]$OutPath = ""
)

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$Src = Join-Path $Root "src"
$BuildScript = Join-Path $Root "build_rbxlx.ps1"
$RojoManifest = Join-Path $Root "default.project.json"
$TargetRbxlx = if ($OutPath -ne "") { $OutPath } else { Join-Path $Root "PixelDragRacer.rbxlx" }

$script:Errors = [System.Collections.Generic.List[string]]::new()
$script:Warnings = [System.Collections.Generic.List[string]]::new()

function Add-Err([string]$msg) {
    $script:Errors.Add($msg)
    Write-Host ("[FAIL] " + $msg) -ForegroundColor Red
}

function Add-Warn([string]$msg) {
    $script:Warnings.Add($msg)
    Write-Host ("[WARN] " + $msg) -ForegroundColor Yellow
}

function Add-Pass([string]$msg) {
    Write-Host ("[PASS] " + $msg) -ForegroundColor Green
}

Write-Host "=== Pixel Drag Racer Verification ===" -ForegroundColor Cyan

# 1. Run build_rbxlx.ps1
Write-Host "1) Running build_rbxlx.ps1..."
if ($OutPath -ne "") {
    & $BuildScript -OutPath $TargetRbxlx
}
else {
    & $BuildScript
}
if (-not (Test-Path $TargetRbxlx)) {
    Add-Err "Build output not found at $TargetRbxlx"
    exit 1
}

# 2. Parse & validate XML structure
Write-Host "2) Validating XML hierarchy & referents..."
[xml]$doc = Get-Content -Raw -Path $TargetRbxlx -Encoding UTF8
$allItems = $doc.SelectNodes("//Item")

$refSet = [System.Collections.Generic.HashSet[string]]::new()
$dupRefs = 0
foreach ($item in $allItems) {
    $ref = $item.GetAttribute("referent")
    if (-not $refSet.Add($ref)) {
        $dupRefs++
    }
}
if ($dupRefs -gt 0) {
    Add-Err "Found $dupRefs duplicate XML referent attributes."
}
else {
    Add-Pass "XML valid with $($allItems.Count) instances and unique referents."
}

# Check ModuleScripts have a return statement
$moduleNodes = $doc.SelectNodes("//Item[@class='ModuleScript']")
$badModules = 0
foreach ($m in $moduleNodes) {
    $mName = $m.SelectSingleNode("Properties/string[@name='Name']").InnerText
    $mSrc = $m.SelectSingleNode("Properties/ProtectedString[@name='Source']").InnerText
    if ($mSrc -notmatch '(?m)^\s*return\b') {
        Add-Err "ModuleScript '$mName' does not appear to contain a top-level return statement."
        $badModules++
    }
}
if ($badModules -eq 0) {
    Add-Pass "All $($moduleNodes.Count) ModuleScripts contain top-level return statements."
}

# Check entry-point scripts exist
$serverScripts = $doc.SelectNodes("//Item[@class='ServerScriptService']/Item[@class='Script']")
$clientScripts = $doc.SelectNodes("//Item[@class='StarterPlayerScripts']/Item[@class='LocalScript']")
if ($serverScripts.Count -lt 1) {
    Add-Err "No server Script found in ServerScriptService."
}
if ($clientScripts.Count -lt 1) {
    Add-Err "No LocalScript found in StarterPlayerScripts."
}
if ($serverScripts.Count -ge 1 -and $clientScripts.Count -ge 1) {
    Add-Pass "Entry-point scripts present ($($serverScripts.Count) Script, $($clientScripts.Count) LocalScript)."
}

# 3. Validate default.project.json and Remote parity
Write-Host "3) Validating default.project.json & Remotes parity..."
$builtRemotes = @{}
$remoteFolder = $doc.SelectSingleNode("//Item[@class='ReplicatedStorage']/Item[@class='Folder'][Properties/string[@name='Name']='Remotes']")
if ($null -eq $remoteFolder) {
    Add-Err "ReplicatedStorage/Remotes folder missing from built XML."
}
else {
    foreach ($rItem in $remoteFolder.SelectNodes("Item")) {
        $rName = $rItem.SelectSingleNode("Properties/string[@name='Name']").InnerText
        $rClass = $rItem.GetAttribute("class")
        $builtRemotes[$rName] = $rClass
    }
}

if (Test-Path $RojoManifest) {
    $rojo = Get-Content -Raw -Path $RojoManifest -Encoding UTF8 | ConvertFrom-Json
    $rojoRemotesNode = $rojo.tree.ReplicatedStorage.Remotes
    $rojoRemotes = @{}
    foreach ($prop in $rojoRemotesNode.PSObject.Properties) {
        if ($prop.Name -like '$*') { continue }
        $rojoRemotes[$prop.Name] = $prop.Value.'$className'
    }
    foreach ($k in $rojoRemotes.Keys) {
        if (-not $builtRemotes.ContainsKey($k)) {
            Add-Err "Remote '$k' defined in default.project.json is missing from build_rbxlx.ps1."
        }
        elseif ($builtRemotes[$k] -ne $rojoRemotes[$k]) {
            Add-Err "Remote '$k' class mismatch: Rojo=$($rojoRemotes[$k]), Build=$($builtRemotes[$k])."
        }
    }
    foreach ($k in $builtRemotes.Keys) {
        if (-not $rojoRemotes.ContainsKey($k)) {
            Add-Err "Remote '$k' defined in build_rbxlx.ps1 is missing from default.project.json."
        }
    }
    if ($script:Errors.Count -eq 0) {
        Add-Pass "default.project.json valid and matches all $($builtRemotes.Count) Remotes."
    }
}
else {
    Add-Err "default.project.json not found."
}

# Check all Remotes:WaitForChild("...") calls in src/ resolve to defined Remotes
$allLuauFiles = Get-ChildItem -Path $Src -Recurse -Filter "*.luau"
$missingRemoteRefs = 0
foreach ($lf in $allLuauFiles) {
    $txt = [System.IO.File]::ReadAllText($lf.FullName, [System.Text.Encoding]::UTF8)
    $matches = [regex]::Matches($txt, 'Remotes:(?:WaitForChild|FindFirstChild)\(\s*"([^"]+)"')
    foreach ($m in $matches) {
        $refName = $m.Groups[1].Value
        if (-not $builtRemotes.ContainsKey($refName)) {
            Add-Err "File '$($lf.Name)' references unknown Remote '$refName'."
            $missingRemoteRefs++
        }
    }
}
if ($missingRemoteRefs -eq 0) {
    Add-Pass "All Remote references in src/ resolve cleanly."
}

# 4. Config Data ID uniqueness & cross-reference integrity
Write-Host "4) Checking Data config IDs & cross-references..."
$dataDir = Join-Path $Src "ReplicatedStorage\Modules\Data"
$gameConfigFile = Join-Path $Src "ReplicatedStorage\Modules\GameConfig.luau"

function Get-TextOrEmpty([string]$path) {
    if (Test-Path $path) {
        return [System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8)
    }
    return ""
}

function Extract-Ids([string]$text, [string]$label) {
    $list = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new()
    $matches = [regex]::Matches($text, '\bId\s*=\s*"([^"]+)"')
    foreach ($m in $matches) {
        $id = $m.Groups[1].Value
        if (-not $seen.Add($id)) {
            Add-Err "Duplicate Id '$id' found in $label."
        }
        $list.Add($id)
    }
    return $seen
}

if (Test-Path $dataDir) {
    $carsText      = Get-TextOrEmpty (Join-Path $dataDir "CarsData.luau")
    $upgradesText  = Get-TextOrEmpty (Join-Path $dataDir "UpgradesData.luau")
    $cosmeticsText = Get-TextOrEmpty (Join-Path $dataDir "CosmeticsData.luau")
    $tracksText    = Get-TextOrEmpty (Join-Path $dataDir "TracksData.luau")
    $opponentsText = Get-TextOrEmpty (Join-Path $dataDir "OpponentsData.luau")
    $storyText     = Get-TextOrEmpty (Join-Path $dataDir "StoryData.luau")

    $carIds      = Extract-Ids $carsText "CarsData.luau"
    $upgradeIds  = Extract-Ids $upgradesText "UpgradesData.luau"
    $cosmeticIds = Extract-Ids $cosmeticsText "CosmeticsData.luau"
    $trackIds    = Extract-Ids $tracksText "TracksData.luau"
    $oppIds      = Extract-Ids $opponentsText "OpponentsData.luau"
    $storyIds    = Extract-Ids $storyText "StoryData.luau"

    # Cross-check: Opponents -> CarsData & CosmeticsData (Spoilers)
    foreach ($m in [regex]::Matches($opponentsText, '\bCarId\s*=\s*"([^"]+)"')) {
        $cid = $m.Groups[1].Value
        if (-not $carIds.Contains($cid)) {
            Add-Err "OpponentsData references unknown CarId '$cid'."
        }
    }
    foreach ($m in [regex]::Matches($opponentsText, '\bSpoiler\s*=\s*"([^"]+)"')) {
        $sid = $m.Groups[1].Value
        if ($cosmeticIds.Count -gt 0 -and -not $cosmeticIds.Contains($sid)) {
            Add-Err "OpponentsData references unknown Spoiler '$sid'."
        }
    }

    # Cross-check: StoryData -> TracksData, OpponentsData, CarsData
    foreach ($m in [regex]::Matches($storyText, '\bTrackId\s*=\s*"([^"]+)"')) {
        $tid = $m.Groups[1].Value
        if ($trackIds.Count -gt 0 -and -not $trackIds.Contains($tid)) {
            Add-Err "StoryData references unknown TrackId '$tid'."
        }
    }
    foreach ($m in [regex]::Matches($storyText, '\bOpponentId\s*=\s*"([^"]+)"')) {
        $oid = $m.Groups[1].Value
        if (-not $oppIds.Contains($oid)) {
            Add-Err "StoryData references unknown OpponentId '$oid'."
        }
    }
    foreach ($m in [regex]::Matches($storyText, '\bRewardCarId\s*=\s*"([^"]+)"')) {
        $rcid = $m.Groups[1].Value
        if (-not $carIds.Contains($rcid)) {
            Add-Err "StoryData references unknown RewardCarId '$rcid'."
        }
    }

    # Cross-check: MonetizationData & RetentionData car IDs + Crate Drop Odds sum == 100.0%
    $monText = Get-TextOrEmpty (Join-Path $dataDir "MonetizationData.luau")
    $retText = Get-TextOrEmpty (Join-Path $dataDir "RetentionData.luau")
    if ($monText -ne "") {
        foreach ($m in [regex]::Matches($monText, '\bCarId\s*=\s*"([^"]+)"')) {
            $mcid = $m.Groups[1].Value
            if (-not $carIds.Contains($mcid)) {
                Add-Err "MonetizationData references unknown CarId '$mcid'."
            }
        }
        $lootSection = [regex]::Match($monText, 'MonetizationData\.CRATE_LOOT_TABLE\s*=\s*\{(?s)(.*?)\n\}')
        if ($lootSection.Success) {
            $sumPct = 0.0
            foreach ($cm in [regex]::Matches($lootSection.Groups[1].Value, '\bChancePct\s*=\s*([0-9.]+)')) {
                $sumPct += [double]$cm.Groups[1].Value
            }
            if ([math]::Abs($sumPct - 100.0) -gt 0.01) {
                Add-Err ("MonetizationData.CRATE_LOOT_TABLE ChancePct sums to {0}% (expected 100.0%)." -f $sumPct)
            }
            else {
                Add-Pass "MonetizationData Crate Drop Odds verified (100.0% exact)."
            }
        }
    }
    if ($retText -ne "") {
        foreach ($m in [regex]::Matches($retText, '\bCarId\s*=\s*"([^"]+)"')) {
            $rtcid = $m.Groups[1].Value
            if (-not $carIds.Contains($rtcid)) {
                Add-Err "RetentionData references unknown CarId '$rtcid'."
            }
        }
    }

    Add-Pass ("Data modules verified: {0} cars, {1} upgrades, {2} tracks, {3} opponents, {4} story IDs." -f $carIds.Count, $upgradeIds.Count, $trackIds.Count, $oppIds.Count, $storyIds.Count)
}
else {
    # Pre-modularization fallback: inspect GameConfig.luau
    $gcText = Get-TextOrEmpty $gameConfigFile
    $allIds = Extract-Ids $gcText "GameConfig.luau"
    foreach ($m in [regex]::Matches($gcText, '\bCarId\s*=\s*"([^"]+)"')) {
        $cid = $m.Groups[1].Value
        if (-not $allIds.Contains($cid)) {
            Add-Err "GameConfig references unknown CarId '$cid'."
        }
    }
    Add-Pass "GameConfig.luau checked ($($allIds.Count) unique IDs)."
}

Write-Host ""
if ($script:Errors.Count -gt 0) {
    Write-Host ("VERIFICATION FAILED with {0} error(s)." -f $script:Errors.Count) -ForegroundColor Red
    exit 1
}
else {
    Write-Host ("VERIFICATION PASSED ({0} warning(s))." -f $script:Warnings.Count) -ForegroundColor Green
    exit 0
}
