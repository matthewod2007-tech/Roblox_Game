# build_rbxlx.ps1
# Auto-discovers nested Folders and Luau scripts (*.server.luau, *.client.luau, *.luau)
# under src/, packages Remotes (RemoteFunction & RemoteEvent), Lighting, and Drag Strip
# Workspace preview into PixelDragRacer.rbxlx, and validates XML structure.

param(
    [string]$OutPath = ""
)

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$Src = Join-Path $Root "src"
$OutFile = if ($OutPath -ne "") { $OutPath } else { Join-Path $Root "PixelDragRacer.rbxlx" }

$script:RefCounter = 0
$script:DiscoveredScripts = 0
$script:DiscoveredFolders = 0

function Next-Ref {
    $script:RefCounter++
    return ("RBX{0:X6}" -f $script:RefCounter)
}

function Color3Uint8([int]$r, [int]$g, [int]$b) {
    [uint64]$val = ([uint64]255 -shl 24) -bor ([uint64]$r -shl 16) -bor ([uint64]$g -shl 8) -bor [uint64]$b
    return $val.ToString()
}

function Escape-Xml([string]$text) {
    return [System.Security.SecurityElement]::Escape($text)
}

function Wrap-CData([string]$text) {
    $safe = $text.Replace("]]>", "]]]]><![CDATA[>")
    return "<![CDATA[$safe]]>"
}

function New-PartXml {
    param(
        [string]$Name,
        [double[]]$Size,
        [double[]]$Pos,
        [int[]]$Rgb,
        [int]$Material = 272,
        [bool]$Anchored = $true,
        [bool]$CanCollide = $true,
        [double]$Transparency = 0.0
    )
    $ref = Next-Ref
    $col = Color3Uint8 $Rgb[0] $Rgb[1] $Rgb[2]
    $anchStr = $Anchored.ToString().ToLower()
    $collStr = $CanCollide.ToString().ToLower()
    return @"
      <Item class="Part" referent="$ref">
        <Properties>
          <string name="Name">$(Escape-Xml $Name)</string>
          <bool name="Anchored">$anchStr</bool>
          <bool name="CanCollide">$collStr</bool>
          <Color3uint8 name="Color3uint8">$col</Color3uint8>
          <token name="Material">$Material</token>
          <float name="Transparency">$Transparency</float>
          <token name="TopSurface">0</token>
          <token name="BottomSurface">0</token>
          <Vector3 name="size">
            <X>$($Size[0])</X>
            <Y>$($Size[1])</Y>
            <Z>$($Size[2])</Z>
          </Vector3>
          <CoordinateFrame name="CFrame">
            <X>$($Pos[0])</X>
            <Y>$($Pos[1])</Y>
            <Z>$($Pos[2])</Z>
            <R00>1</R00><R01>0</R01><R02>0</R02>
            <R10>0</R10><R11>1</R11><R12>0</R12>
            <R20>0</R20><R21>0</R21><R22>1</R22>
          </CoordinateFrame>
        </Properties>
      </Item>
"@
}

function Resolve-ScriptMeta([string]$FileName) {
    if ($FileName -match '^(.+)\.server\.luau$') {
        return @{ ClassName = "Script"; Name = $Matches[1] }
    }
    elseif ($FileName -match '^(.+)\.client\.luau$') {
        return @{ ClassName = "LocalScript"; Name = $Matches[1] }
    }
    elseif ($FileName -match '^(.+)\.luau$') {
        return @{ ClassName = "ModuleScript"; Name = $Matches[1] }
    }
    return $null
}

function New-ScriptXml {
    param(
        [string]$ClassName,
        [string]$Name,
        [string]$FilePath,
        [string]$Indent = "      ",
        [string]$ChildrenXml = ""
    )
    $script:DiscoveredScripts++
    $ref = Next-Ref
    $source = [System.IO.File]::ReadAllText($FilePath, [System.Text.Encoding]::UTF8)
    $cd = Wrap-CData $source
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("$Indent<Item class=`"$ClassName`" referent=`"$ref`">")
    $lines.Add("$Indent  <Properties>")
    $lines.Add("$Indent    <string name=`"Name`">$(Escape-Xml $Name)</string>")
    $lines.Add("$Indent    <ProtectedString name=`"Source`">$cd</ProtectedString>")
    $lines.Add("$Indent  </Properties>")
    if ($ChildrenXml -ne "") {
        $lines.Add($ChildrenXml)
    }
    $lines.Add("$Indent</Item>")
    return ($lines -join "`n")
}

function Convert-DirectoryToXml {
    param(
        [string]$DirPath,
        [string]$Indent = "      "
    )
    if (-not (Test-Path $DirPath)) {
        return ""
    }

    $chunks = [System.Collections.Generic.List[string]]::new()

    # Subdirectories (recursively emitted as Folders, or init.* script containers)
    $subDirs = Get-ChildItem -Path $DirPath -Directory | Sort-Object Name
    foreach ($sub in $subDirs) {
        $initServer = Join-Path $sub.FullName "init.server.luau"
        $initClient = Join-Path $sub.FullName "init.client.luau"
        $initModule = Join-Path $sub.FullName "init.luau"

        $innerXml = Convert-DirectoryToXml -DirPath $sub.FullName -Indent ($Indent + "  ")
        if (Test-Path $initServer) {
            $chunks.Add((New-ScriptXml -ClassName "Script" -Name $sub.Name -FilePath $initServer -Indent $Indent -ChildrenXml $innerXml))
        }
        elseif (Test-Path $initClient) {
            $chunks.Add((New-ScriptXml -ClassName "LocalScript" -Name $sub.Name -FilePath $initClient -Indent $Indent -ChildrenXml $innerXml))
        }
        elseif (Test-Path $initModule) {
            $chunks.Add((New-ScriptXml -ClassName "ModuleScript" -Name $sub.Name -FilePath $initModule -Indent $Indent -ChildrenXml $innerXml))
        }
        else {
            $script:DiscoveredFolders++
            $ref = Next-Ref
            $folderLines = [System.Collections.Generic.List[string]]::new()
            $folderLines.Add("$Indent<Item class=`"Folder`" referent=`"$ref`">")
            $folderLines.Add("$Indent  <Properties>")
            $folderLines.Add("$Indent    <string name=`"Name`">$(Escape-Xml $sub.Name)</string>")
            $folderLines.Add("$Indent  </Properties>")
            if ($innerXml -ne "") {
                $folderLines.Add($innerXml)
            }
            $folderLines.Add("$Indent</Item>")
            $chunks.Add(($folderLines -join "`n"))
        }
    }

    # Luau files in this directory (excluding init.*.luau handled on parent folder)
    $files = Get-ChildItem -Path $DirPath -File -Filter "*.luau" | Sort-Object Name
    foreach ($f in $files) {
        if ($f.Name -in @("init.luau", "init.server.luau", "init.client.luau")) {
            continue
        }
        $meta = Resolve-ScriptMeta $f.Name
        if ($null -ne $meta) {
            $chunks.Add((New-ScriptXml -ClassName $meta.ClassName -Name $meta.Name -FilePath $f.FullName -Indent $Indent))
        }
    }

    return ($chunks -join "`n")
}

function New-RemoteXml([string]$ClassName, [string]$Name, [string]$Indent = "      ") {
    $ref = Next-Ref
    return @"
$Indent<Item class="$ClassName" referent="$ref">
$Indent  <Properties>
$Indent    <string name="Name">$(Escape-Xml $Name)</string>
$Indent  </Properties>
$Indent</Item>
"@
}

# ---------------------------------------------------------------------
# STATIC STUDIO PREVIEW WORKSPACE (Alpine Frost Highway)
# ---------------------------------------------------------------------
$worldPartList = [System.Collections.Generic.List[string]]::new()

# 4-lane medium-charcoal winter highway asphalt
$worldPartList.Add((New-PartXml -Name "AsphaltTrack"       -Size @(1900, 1, 42)     -Pos @(770, -0.5, 0)      -Rgb @(74, 78, 86)    -Material 816))

# Subtle horizontal rubberized lane wear strips & shoulder shading bands
$worldPartList.Add((New-PartXml -Name "LaneWear1"          -Size @(1880, 0.04, 5.8) -Pos @(770, 0.02, -15.2)  -Rgb @(64, 68, 76)    -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "LaneWear2"          -Size @(1880, 0.04, 5.8) -Pos @(770, 0.02, -5.2)   -Rgb @(62, 66, 74)    -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "LaneWear3"          -Size @(1880, 0.04, 5.8) -Pos @(770, 0.02, 5.2)    -Rgb @(62, 66, 74)    -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "LaneWear4"          -Size @(1880, 0.04, 5.8) -Pos @(770, 0.02, 15.2)   -Rgb @(64, 68, 76)    -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "ShoulderBandNorth"  -Size @(1880, 0.04, 2.0) -Pos @(770, 0.02, -19.8)  -Rgb @(88, 93, 102)   -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "ShoulderBandSouth"  -Size @(1880, 0.04, 2.0) -Pos @(770, 0.02, 19.8)   -Rgb @(88, 93, 102)   -Material 272 -CanCollide $false))

# Crisp solid white outer highway border lines
$worldPartList.Add((New-PartXml -Name "LaneEdgeNorth"      -Size @(1800, 0.06, 0.7) -Pos @(800, 0.04, -20.2)  -Rgb @(244, 248, 255) -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "LaneEdgeSouth"      -Size @(1800, 0.06, 0.7) -Pos @(800, 0.04, 20.2)   -Rgb @(244, 248, 255) -Material 272 -CanCollide $false))

# 3 rows of crisp white dashed highway lane dividers (Z = -10.2, 0, +10.2)
$dashRows = @(-10.2, 0.0, 10.2)
for ($dx = -40; $dx -le 1640; $dx += 38) {
    foreach ($dz in $dashRows) {
        $worldPartList.Add((New-PartXml -Name ("LaneDash_{0}_{1}" -f $dx, [int]$dz) -Size @(13.5, 0.06, 0.55) -Pos @($dx, 0.045, $dz) -Rgb @(238, 243, 252) -Material 272 -CanCollide $false))
    }
}

# North (far / top) layered snowbank & steel highway guardrail
$worldPartList.Add((New-PartXml -Name "SnowShoulderNorth"    -Size @(1900, 0.45, 4.2)  -Pos @(770, 0.22, -23.1)  -Rgb @(234, 241, 250) -Material 272))
$worldPartList.Add((New-PartXml -Name "SnowCurbNorth"        -Size @(1900, 1.0, 1.8)   -Pos @(770, 0.5, -25.5)   -Rgb @(200, 213, 232) -Material 272))
$worldPartList.Add((New-PartXml -Name "BackGuardrailBase"    -Size @(1860, 1.5, 1.4)   -Pos @(790, 0.75, -26.8)  -Rgb @(168, 180, 196) -Material 816))
$worldPartList.Add((New-PartXml -Name "BackGuardrailBeam"    -Size @(1860, 0.95, 0.45) -Pos @(790, 1.95, -25.9)  -Rgb @(206, 216, 228) -Material 1088))
$worldPartList.Add((New-PartXml -Name "BackGuardrailSnowCap" -Size @(1860, 0.65, 1.9)  -Pos @(790, 2.65, -26.9)  -Rgb @(246, 250, 255) -Material 272))
$worldPartList.Add((New-PartXml -Name "SnowBankNorthMid"     -Size @(1950, 3.2, 11.0)  -Pos @(770, 1.6, -33.0)   -Rgb @(238, 244, 252) -Material 272))
$worldPartList.Add((New-PartXml -Name "SnowBankNorthShadow"  -Size @(1950, 4.2, 3.0)   -Pos @(770, 2.1, -39.5)   -Rgb @(196, 211, 232) -Material 272))
$worldPartList.Add((New-PartXml -Name "GroundNorthSnow"      -Size @(1950, 4.0, 220)   -Pos @(770, 0.5, -148)    -Rgb @(226, 236, 248) -Material 272))

# South (near / foreground) layered snowbank & low steel highway shoulder rail
$worldPartList.Add((New-PartXml -Name "SnowShoulderSouth"    -Size @(1900, 0.36, 4.4)  -Pos @(770, 0.18, 23.2)   -Rgb @(236, 243, 252) -Material 272))
$worldPartList.Add((New-PartXml -Name "FrontGuardrailBeam"   -Size @(1860, 0.72, 0.4)  -Pos @(790, 1.02, 24.9)   -Rgb @(196, 206, 220) -Material 1088 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "SnowBankSouthFront"   -Size @(1950, 1.45, 7.6)  -Pos @(770, 0.72, 28.8)   -Rgb @(246, 250, 255) -Material 272))
$worldPartList.Add((New-PartXml -Name "SnowBankSouthShadow"  -Size @(1950, 1.8, 3.2)   -Pos @(770, 0.9, 33.8)    -Rgb @(200, 214, 234) -Material 272))
$worldPartList.Add((New-PartXml -Name "GroundSouthSnow"      -Size @(1950, 2.0, 90)    -Pos @(770, -0.1, 78)     -Rgb @(226, 236, 248) -Material 272))

# Start Line Pad & Trackside Christmas Tree
$worldPartList.Add((New-PartXml -Name "StartLinePad"         -Size @(2.2, 0.08, 40.4)  -Pos @(0, 0.05, 0)        -Rgb @(248, 250, 255) -Material 272 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "TreePole"             -Size @(0.65, 11.5, 0.65) -Pos @(11, 5.75, -22.2)   -Rgb @(110, 118, 132) -Material 1088 -CanCollide $false))
$worldPartList.Add((New-PartXml -Name "TreeHead"             -Size @(1.2, 5.2, 1.8)    -Pos @(11, 9.6, -22.2)    -Rgb @(38, 42, 52)    -Material 1088 -CanCollide $false))

$worldParts = $worldPartList -join "`n"

# ---------------------------------------------------------------------
# REMOTES (Supports both RemoteFunction and RemoteEvent)
# ---------------------------------------------------------------------
$remoteDefinitions = @(
    @{ Name = "GetPlayerData";      Class = "RemoteFunction" },
    @{ Name = "BuyUpgrade";         Class = "RemoteFunction" },
    @{ Name = "EquipUpgrade";       Class = "RemoteFunction" },
    @{ Name = "BuyCar";             Class = "RemoteFunction" },
    @{ Name = "SelectCar";          Class = "RemoteFunction" },
    @{ Name = "SellCar";            Class = "RemoteFunction" },
    @{ Name = "UpdateCosmetics";    Class = "RemoteFunction" },
    @{ Name = "UpdateTuning";       Class = "RemoteFunction" },
    @{ Name = "SubmitRaceResult";   Class = "RemoteFunction" },
    @{ Name = "StartTournament";    Class = "RemoteFunction" },
    @{ Name = "GetTournamentState"; Class = "RemoteFunction" },
    @{ Name = "AbandonTournament";  Class = "RemoteFunction" },
    @{ Name = "StartStoryEvent";    Class = "RemoteFunction" },
    @{ Name = "GetStorySeriesState"; Class = "RemoteFunction" }
)
$remotesXml = ($remoteDefinitions | ForEach-Object { New-RemoteXml $_.Class $_.Name }) -join "`n"

# ---------------------------------------------------------------------
# AUTO-DISCOVER ALL SCRIPTS & NESTED FOLDERS UNDER src/
# ---------------------------------------------------------------------
$modulesDir  = Join-Path $Src "ReplicatedStorage\Modules"
$serverDir   = Join-Path $Src "ServerScriptService"
$clientDir   = Join-Path $Src "StarterPlayer\StarterPlayerScripts"
$charDir     = Join-Path $Src "StarterPlayer\StarterCharacterScripts"

$modulesXml = Convert-DirectoryToXml -DirPath $modulesDir -Indent "      "
$serverXml  = Convert-DirectoryToXml -DirPath $serverDir  -Indent "    "
$clientXml  = Convert-DirectoryToXml -DirPath $clientDir  -Indent "      "
$charXml    = Convert-DirectoryToXml -DirPath $charDir    -Indent "      "

$rbxlx = @"
<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <External>null</External>
  <External>nil</External>

  <Item class="Workspace" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">Workspace</string>
      <float name="Gravity">196.2</float>
    </Properties>
    <Item class="Camera" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">Camera</string>
        <float name="FieldOfView">32</float>
        <CoordinateFrame name="CFrame">
          <X>14</X><Y>24</Y><Z>56</Z>
          <R00>1</R00><R01>0</R01><R02>0</R02>
          <R10>0</R10><R11>0.915</R11><R12>0.404</R12>
          <R20>0</R20><R21>-0.404</R21><R22>0.915</R22>
        </CoordinateFrame>
      </Properties>
    </Item>
    <Item class="Folder" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">DragStripBase</string>
      </Properties>
$worldParts
    </Item>
  </Item>

  <Item class="Lighting" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">11.6</float>
      <float name="Brightness">2.65</float>
      <bool name="GlobalShadows">true</bool>
      <Color3 name="Ambient">
        <R>0.58</R><G>0.62</G><B>0.70</B>
      </Color3>
      <Color3 name="OutdoorAmbient">
        <R>0.72</R><G>0.78</G><B>0.88</B>
      </Color3>
      <Color3 name="ColorShift_Top">
        <R>0.95</R><G>0.97</G><B>1.00</B>
      </Color3>
    </Properties>
    <Item class="Atmosphere" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">Atmosphere</string>
        <float name="Density">0.20</float>
        <float name="Offset">0.30</float>
        <Color3 name="Color">
          <R>0.86</R><G>0.91</G><B>0.98</B>
        </Color3>
        <Color3 name="Decay">
          <R>0.76</R><G>0.84</G><B>0.94</B>
        </Color3>
      </Properties>
    </Item>
    <Item class="BloomEffect" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">NeonBloom</string>
        <bool name="Enabled">true</bool>
        <float name="Intensity">0.18</float>
        <float name="Size">16</float>
        <float name="Threshold">1.35</float>
      </Properties>
    </Item>
    <Item class="ColorCorrectionEffect" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">WinterPop</string>
        <bool name="Enabled">true</bool>
        <float name="Brightness">0.02</float>
        <float name="Contrast">0.10</float>
        <float name="Saturation">0.08</float>
      </Properties>
    </Item>
  </Item>

  <Item class="ReplicatedStorage" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">ReplicatedStorage</string>
    </Properties>
    <Item class="Folder" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">Modules</string>
      </Properties>
$modulesXml
    </Item>
    <Item class="Folder" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">Remotes</string>
      </Properties>
$remotesXml
    </Item>
  </Item>

  <Item class="ServerScriptService" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">ServerScriptService</string>
    </Properties>
$serverXml
  </Item>

  <Item class="StarterGui" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">StarterGui</string>
    </Properties>
  </Item>

  <Item class="StarterPlayer" referent="$(Next-Ref)">
    <Properties>
      <string name="Name">StarterPlayer</string>
      <float name="CharacterWalkSpeed">0</float>
      <float name="CharacterJumpPower">0</float>
    </Properties>
    <Item class="StarterPlayerScripts" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">StarterPlayerScripts</string>
      </Properties>
$clientXml
    </Item>
    <Item class="StarterCharacterScripts" referent="$(Next-Ref)">
      <Properties>
        <string name="Name">StarterCharacterScripts</string>
      </Properties>
$charXml
    </Item>
  </Item>
</roblox>
"@

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($OutFile, $rbxlx, $utf8NoBom)

# Validate XML well-formedness & inspect hierarchy
[xml]$doc = Get-Content -Raw -Path $OutFile -Encoding UTF8
$items = $doc.SelectNodes("//Item")
$fileInfo = Get-Item $OutFile
Write-Host ("Built {0} ({1:N0} bytes, {2} Roblox instances, {3} scripts, {4} subfolders) - XML valid!" -f $OutFile, $fileInfo.Length, $items.Count, $script:DiscoveredScripts, $script:DiscoveredFolders)
