"""Build the reproducible Geralt AutoRun distribution ZIP."""
import hashlib
import json
from pathlib import Path
from zipfile import ZIP_STORED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent


def sha256(data):
    return hashlib.sha256(data).hexdigest()


def main():
    manifest = json.loads((ROOT / "manifest.json").read_bytes())
    script = "modGeraltAutoRun/content/scripts/local/geralt_autorun.ws"
    assert manifest["script"] == script
    names = (
        script, "Manage.ps1", "INSTALL.cmd", "UNINSTALL.cmd",
        "input.settings.fragment", "manifest.json", "README_EN.md",
        "README_RU.md", "CREDITS.md",
    )
    files = {name: (ROOT / name).read_bytes() for name in names}
    if sha256(files[script]) != manifest["script_sha256"]:
        raise ValueError("WitcherScript does not match manifest.json")
    hashes = {name: sha256(data) for name, data in sorted(files.items())}
    files["FILES_SHA256.json"] = (json.dumps(hashes, indent=2) + "\n").encode()
    output = Path(f"GeraltAutoRun-{manifest['version']}.zip")
    with ZipFile(output, "x", compression=ZIP_STORED) as archive:
        for name, data in sorted(files.items()):
            entry = ZipInfo(f"GeraltAutoRun/{name}", (2000, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data)
    print(f"{sha256(output.read_bytes())}  {output.name}")


if __name__ == "__main__":
    main()
