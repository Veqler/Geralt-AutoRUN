# Geralt AutoRun 1.0.4

Geralt AutoRun is a keyboard toggle for moving forward on foot, on horseback, in a boat, and while swimming on the surface. Press the physical equals key (=) to start or stop. Steering and speed limits follow the game.

This tag contains the exact WitcherScript and installer source from the Nexus bundle **GeraltAutoRun-1.0.4.zip**. Its original SHA-256 is `b2757419433ea9f51f4b1f544d3097fea4170cd89f3a4e4c73b74e24dbdd5293`. The payload manifest, `FILES_SHA256.json`, records the SHA-256 of every original package file.

## Requirements

- The Witcher 3 Remastered on Windows, DX12 5.01 (executable 5.0.16.41566) or Steam DX12 5.02 (5.0.17.31492).
- Windows PowerShell for the installer and the ZIP packaging commands below. The game loads the WitcherScript during normal startup. There is no separate compilation step and no REDkit, TW3SE, Python, or other runtime dependency.

## Recreate the install ZIP

Check out tag `v1.0.4`, or extract its GitHub source archive. Open Windows PowerShell at the source root, where `Manage.ps1` is located, then run:

```powershell
$ErrorActionPreference = 'Stop'
$manifest = Get-Content -LiteralPath 'FILES_SHA256.json' -Raw | ConvertFrom-Json
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$payload = Join-Path $stage 'GeraltAutoRun'
New-Item -ItemType Directory -Path $payload | Out-Null
foreach ($file in $manifest.PSObject.Properties) {
    $source = Join-Path $PWD.Path $file.Name
    if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash -ne $file.Value) {
        throw "Payload hash mismatch for $($file.Name)"
    }
    $target = Join-Path $payload $file.Name
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
    Copy-Item -LiteralPath $source -Destination $target
}
Copy-Item -LiteralPath 'FILES_SHA256.json' -Destination $payload
Compress-Archive -LiteralPath $payload -DestinationPath 'GeraltAutoRun-1.0.4.zip'
```

The packaged files match the Nexus payload byte for byte. The ZIP container hash may differ because the packaging tool writes its own timestamps and compression metadata.

## Install, update, and remove

Close the game. Extract the install ZIP and run `INSTALL.cmd` from its `GeraltAutoRun` folder. Choose the game folder containing `bin` and `content` if prompted. For updates, run the new installer. It backs up the old installation and preserves unrelated key bindings. To remove the mod, close the game and run `UNINSTALL.cmd` from the extracted kit.

## Credits and rights

This is an unofficial fan mod for The Witcher 3. CD PROJEKT RED owns the game and the original game method implementations adapted in the mod's WitcherScript. Those portions remain subject to the applicable CD PROJEKT RED terms. No project license is granted by this repository. See `CREDITS.md` and the [CD PROJEKT RED Fan Content Guidelines](https://www.cdprojektred.com/en/fan-content).
