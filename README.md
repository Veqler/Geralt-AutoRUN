# Geralt AutoRun 1.0.5

Geralt AutoRun is a keyboard toggle for moving forward on foot, on horseback, in a boat, and while swimming on the surface. Press the physical equals key (=) to start or stop. Steering and speed limits follow the game.

Version 1.0.5 is a packaging and documentation update. The gameplay and installer code are identical to 1.0.4. See [CHANGELOG.txt](CHANGELOG.txt).

## Requirements

- The Witcher 3 Remastered on Windows, DX12 5.01 (executable 5.0.16.41566) or Steam DX12 5.02 (5.0.17.31492).
- Windows PowerShell for installation. The game loads the WitcherScript at startup. No separate compilation, REDkit, TW3SE, or external runtime is required.
- Python 3.12 with its standard library is needed only to recreate the release ZIP.

## Recreate the install ZIP

Check out tag `v1.0.5` and run the following command at the repository root:

```powershell
python package_release.py
```

This produces `GeraltAutoRun-1.0.5.zip`. The builder uses fixed timestamps, file order, permissions, and uncompressed ZIP entries so the full archive can be reproduced byte for byte. It generates `FILES_SHA256.json` inside the ZIP.

## Install, update, and remove

Close the game. Extract the install ZIP and run `INSTALL.cmd` from its `GeraltAutoRun` folder. Choose the game folder containing `bin` and `content` if prompted. For updates, run the new installer. It backs up the old installation and preserves unrelated key bindings. To remove the mod, close the game and run `UNINSTALL.cmd` from the extracted kit.

## Credits and rights

This is an unofficial fan mod for The Witcher 3. CD PROJEKT RED owns the game and the original game method implementations adapted in the mod's WitcherScript. Those portions remain subject to the applicable CD PROJEKT RED terms. No project license is granted by this repository. See `CREDITS.md` and the [CD PROJEKT RED Fan Content Guidelines](https://www.cdprojektred.com/en/fan-content).
