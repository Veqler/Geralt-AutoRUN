param(
    [ValidateSet('Install','Uninstall')][string]$Action = 'Install',
    [string]$GameDir,
    [string]$InputSettings
)
$ErrorActionPreference = 'Stop'
$modName = 'modGeraltAutoRun'
$scriptRel = 'content/scripts/local/geralt_autorun.ws'
$binding = 'IK_Equals=(Action=GARToggle,State=Axis,Value=1)'
$contexts = @('Exploration','Horse','Boat','Swimming')
$legacyVehicleContexts = @('Exploration','Horse','Boat')

function Assert-NoLink([string]$Path) {
    if ((Test-Path -LiteralPath $Path) -and ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Linked path refused: $Path"
    }
}
function Hash([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash($stream))).Replace('-','').ToLowerInvariant() }
    finally { $stream.Dispose(); $algorithm.Dispose() }
}
function Atomic-Write([string]$Path, [byte[]]$Bytes) {
    $temporary = $Path + '.gar-' + [guid]::NewGuid().ToString('N') + '.tmp'
    try {
        [IO.File]::WriteAllBytes($temporary,$Bytes)
        [IO.File]::Replace($temporary,$Path,[NullString]::Value)
    } finally {
        if (Test-Path -LiteralPath $temporary) { Remove-Item -LiteralPath $temporary -Force }
    }
}
function Read-Input([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $offset = 0
    $encoding = [Text.UTF8Encoding]::new($false,$true)
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) { $offset = 3 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 255 -and $bytes[1] -eq 254) { $encoding = [Text.Encoding]::Unicode; $offset = 2 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 254 -and $bytes[1] -eq 255) { $encoding = [Text.Encoding]::BigEndianUnicode; $offset = 2 }
    $text = $encoding.GetString($bytes,$offset,$bytes.Length-$offset)
    $prefix = [byte[]]@()
    if ($offset) { $prefix = $bytes[0..($offset-1)] }
    return @{ Bytes=$bytes; Text=$text; Encoding=$encoding; Prefix=$prefix }
}
function Encode-Input($Document,[string]$Text) { [byte[]]($Document.Prefix + $Document.Encoding.GetBytes($Text)) }
function Input-Range([string]$Text,[string]$Context) {
    $headers = [regex]::new(('^[ \t]*\['+[regex]::Escape($Context)+'\][ \t]*(?:\r?\n|$)'),[Text.RegularExpressions.RegexOptions]::Multiline).Matches($Text)
    if ($headers.Count -ne 1) { throw "Exactly one [$Context] section is required; input.settings was preserved." }
    $start = $headers[0].Index + $headers[0].Length
    $next = [regex]::new('^[ \t]*\[', [Text.RegularExpressions.RegexOptions]::Multiline).Match($Text,$start)
    $end = $Text.Length
    if ($next.Success) { $end = $next.Index }
    return @{ Start=$start; End=$end; Header=$headers[0].Value; Body=$Text.Substring($start,$end-$start) }
}
function Check-Mod([string]$Path,[string]$Expected) {
    Assert-NoLink $Path
    foreach ($item in Get-ChildItem -LiteralPath $Path -Recurse -Force) { Assert-NoLink $item.FullName }
    $files = @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force)
    if ($files.Count -ne 2 -or !(Test-Path -LiteralPath (Join-Path $Path 'install-receipt.json')) -or !(Test-Path -LiteralPath (Join-Path $Path $scriptRel))) {
        throw 'Unexpected mod contents; preserved. Review manually.'
    }
    if ((Hash (Join-Path $Path $scriptRel)) -ne $Expected) { throw 'Mod script changed; preserved. Review manually.' }
}

function Find-NearbyGame([string]$Start) {
    $folder = [IO.DirectoryInfo]::new([IO.Path]::GetFullPath($Start))
    while ($null -ne $folder) {
        if ((Test-Path -LiteralPath (Join-Path $folder.FullName 'bin/x64_dx12/witcher3.exe') -PathType Leaf) -and
            (Test-Path -LiteralPath (Join-Path $folder.FullName 'content') -PathType Container)) {
            return $folder.FullName
        }
        $folder = $folder.Parent
    }
    return $null
}
function Select-GameFolder {
    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $dialog = [System.Windows.Forms.FolderBrowserDialog]::new()
    $dialog.Description = 'Select The Witcher 3 folder containing bin and content'
    $dialog.ShowNewFolderButton = $false
    try {
        if ($dialog.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
            throw 'Installation cancelled; no files changed.'
        }
        return $dialog.SelectedPath
    } finally { $dialog.Dispose() }
}

try {
    if (!$GameDir) { $GameDir = Find-NearbyGame $PSScriptRoot }
    if (!$GameDir) { $GameDir = Select-GameFolder }
    $GameDir = [IO.Path]::GetFullPath($GameDir).TrimEnd('\','/')
    $exe = Join-Path $GameDir 'bin/x64_dx12/witcher3.exe'
    if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'DX12 witcher3.exe was not found in the selected game.' }
    if (@(Get-Process witcher3,witcher3_dx12 -ErrorAction SilentlyContinue).Count) { throw 'Close The Witcher 3 before installation/removal.' }
    if ($Action -eq 'Install') {
        $v = [Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
        if ("$($v.FileMajorPart).$($v.FileMinorPart).$($v.FileBuildPart).$($v.FilePrivatePart)" -notin @('5.0.16.41566', '5.0.17.31492')) {
            throw 'Supported DX12 builds: 5.01 (5.0.16.41566) and 5.02 (5.0.17.31492).'
        }
    }
    if (!$InputSettings) { $InputSettings = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'The Witcher 3/input.settings' }
    $InputSettings = [IO.Path]::GetFullPath($InputSettings)
    if (!(Test-Path -LiteralPath $InputSettings -PathType Leaf)) { throw 'input.settings not found. Run/configure the game first or supply its actual path.' }
    Assert-NoLink $InputSettings
    $mods = Join-Path $GameDir 'Mods'
    Assert-NoLink $mods
    $target = Join-Path $mods $modName
    Assert-NoLink $target
    $backupRoot = Join-Path $GameDir 'GeraltAutoRun-Backups'
    Assert-NoLink $backupRoot
    $doc = Read-Input $InputSettings
    foreach ($context in $contexts) { $null = Input-Range $doc.Text $context }
    $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw -Encoding UTF8 | ConvertFrom-Json
    $wanted = $manifest.script_sha256
    $receiptFile = Join-Path $target 'install-receipt.json'
    $upgrade = $false

    if ($Action -eq 'Install') {
        $source = Join-Path (Join-Path $PSScriptRoot $modName) $scriptRel
        if ((Hash $source) -ne $wanted) { throw 'Mod file hash mismatch. Extract the full original ZIP again.' }
        if (Test-Path -LiteralPath $target) {
            $receipt = Get-Content -LiteralPath $receiptFile -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($receipt.game -ne $GameDir -or $receipt.input_settings -ne $InputSettings) {
                throw 'Existing installation differs; no files changed.'
            }
            $previous = @('e61d84919f3737504a38aa12dffa3f8914b32e58d5b0034eec28913e086bdf17',
                'c3daa8bffae814d9569b7330c937e0a526c6ae13ed8ba5db896107b57685479d')
            if (($receipt.script_sha256 -eq '5d08d5fc08ce70c21c2a886b256fbd17e9702b683928dfd2f879a3e3b2458f54') -or ($receipt.script_sha256 -eq '405ad0dc31e6b11e0ed20aecd3f33b5daf6336384d31bc5c1cd6bcf36784561c') -or ($receipt.script_sha256 -eq $wanted) -or ($receipt.script_sha256 -eq '44b6b513ed9727e1a0b9e89c1aafa9d7c9f5a9ffe7e7143dbcdf7a9bbe6123f2')) { $installedContexts = $contexts }
            elseif (@('b504fa53ee2645dbaf9b736ddc619612dada9392e4f3f960837fb0119ff44494','c84cbcf7b7c0ebf41f43907cdb05e7f3d37fefdbca5f404fa889130f75026028','88b17f8ec4d1f8833dea5dfa3f0be3ba19c37880b34f3598eae97097464a4638','c99dad66c652776ca6212833174cd60661dafd27521c7440326796d5a920f173','11a7c75eabfc42e15f53ca56f4e11d54b50124336fa72510f4938ccb733b8028','432a8eeaa0cc79f8d9f6decb6c5c3b28f0bfc1b12ad5db2038f7e1cd94806834','f34d578c292c3d59da16a0399e5c649eb3cf210a1953a1944966e64155d2e5d9') -contains $receipt.script_sha256) { $installedContexts = $legacyVehicleContexts }
            elseif ($previous -contains $receipt.script_sha256) { $installedContexts = @('Exploration') }
            else { throw 'Unknown previous mod version; preserved.' }
            Check-Mod $target $receipt.script_sha256
            foreach ($context in $installedContexts) {
                $range = Input-Range $doc.Text $context
                $pattern = '(?m)^'+[regex]::Escape($binding)+'[ \t]*(?:\r?\n|$)'
                if ([regex]::Matches($range.Body,$pattern).Count -ne 1) { throw "Existing [$context] binding changed; preserved." }
            }
            if ($receipt.script_sha256 -eq $wanted -and $receipt.version -eq $manifest.version) {
                Write-Host 'Same version already installed; no files changed.'
                exit 0
            }
            $upgrade = $true
        } else {
            $installedContexts = @()
            # A user may remove the runtime folder while keeping input.settings.
            # Adopt only exact, unique bindings in our four owned contexts.
            foreach ($context in $contexts) {
                $range = Input-Range $doc.Text $context
                if (!$range.Body.Contains('GARToggle')) { continue }
                $exact = '(?m)^[ \t]*'+[regex]::Escape($binding)+'[ \t]*(?:\r?\n|$)'
                if ([regex]::Matches($range.Body,$exact).Count -ne 1 -or
                    [regex]::Matches($range.Body,'GARToggle').Count -ne 1 -or
                    [regex]::Matches($range.Body,'(?m)^[ \t]*IK_Equals[ \t]*=').Count -ne 1) {
                    throw "Conflicting AutoRUN binding in [$context]; input.settings preserved."
                }
                $installedContexts += $context
            }
            if ([regex]::Matches($doc.Text,'GARToggle').Count -ne $installedContexts.Count) {
                throw 'Unexpected GARToggle entry outside the owned contexts; input.settings preserved.'
            }
            if ($installedContexts.Count) { Write-Host 'Reusing exact existing AutoRUN bindings; no duplicate keys will be added.' }
        }
        $newText = $doc.Text
        $newline = "`n"
        if ($doc.Text.Contains("`r`n")) { $newline = "`r`n" }
        foreach ($context in $contexts) {
            if ($installedContexts -contains $context) { continue }
            $range = Input-Range $newText $context
            if ([regex]::IsMatch($range.Body,'(?m)^[ \t]*IK_Equals[ \t]*=')) { throw "The = key is already bound in [$context]; preserved." }
            $insertion = $binding + $newline
            if (!$range.Header.EndsWith("`n")) { $insertion = $newline + $insertion }
            $newText = $newText.Insert($range.Start,$insertion)
        }
    } else {
        Check-Mod $target $wanted
        $receipt = Get-Content -LiteralPath $receiptFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($receipt.game -ne $GameDir -or $receipt.input_settings -ne $InputSettings) { throw 'Receipt does not match the selected game/input.settings.' }
        $newText = $doc.Text
        foreach ($context in $contexts) {
            $range = Input-Range $newText $context
            $pattern = [regex]::new('^[ \t]*'+[regex]::Escape($binding)+'[ \t]*(?:\r?\n|$)',[Text.RegularExpressions.RegexOptions]::Multiline)
            $bindingMatches = $pattern.Matches($range.Body)
            if ($bindingMatches.Count -ne 1) { throw "The original [$context] binding changed or is absent; preserved." }
            $newBody = $range.Body.Remove($bindingMatches[0].Index,$bindingMatches[0].Length)
            $newText = $newText.Substring(0,$range.Start) + $newBody + $newText.Substring($range.End)
        }
    }

    $backup = Join-Path $backupRoot ((Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $backup 'input.settings.before'),$doc.Bytes)
    $moved = $false
    try {
        if ($Action -eq 'Install') {
            if ($upgrade) {
                Move-Item -LiteralPath $target -Destination (Join-Path $backup $modName)
                $moved = $true
            }
            New-Item -ItemType Directory -Path (Split-Path (Join-Path $target $scriptRel)) -Force | Out-Null
            Copy-Item -LiteralPath $source -Destination (Join-Path $target $scriptRel)
            @{ version=$manifest.version; game=$GameDir; input_settings=$InputSettings; backup=$backup; script_sha256=$wanted; contexts=$contexts } |
                ConvertTo-Json | Set-Content -LiteralPath $receiptFile -Encoding UTF8
        } else {
            # Same-volume quarantine outside Mods, retained for recovery.
            Move-Item -LiteralPath $target -Destination (Join-Path $backup $modName)
            $moved = $true
        }
        if ([Convert]::ToBase64String([IO.File]::ReadAllBytes($InputSettings)) -ne [Convert]::ToBase64String($doc.Bytes)) {
            throw 'input.settings changed during this operation; the newer file was preserved.'
        }
        if ($newText -ne $doc.Text) { Atomic-Write $InputSettings (Encode-Input $doc $newText) }
    } catch {
        if ($Action -eq 'Install' -and (Test-Path -LiteralPath $target)) {
            $resolved = [IO.Path]::GetFullPath($target)
            if ($resolved -ne [IO.Path]::GetFullPath((Join-Path $mods $modName))) { throw 'Unexpected cleanup path; backup retained.' }
            Assert-NoLink $target
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
        if ($moved) {
            Move-Item -LiteralPath (Join-Path $backup $modName) -Destination $target
        }
        throw
    }
    Write-Host "$Action completed. Backup: $backup"
} catch {
    Write-Error $_ -ErrorAction Continue
    exit 1
}
