#!/usr/bin/env python3
"""Build the shared Atari XEX and package the browser player in dist/."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile


ROOT = Path(__file__).resolve().parents[1]
UPSTREAM = "8bf597e28faf84c5fad413bd3b1a4f2135f3fc2c"
PREVIEW = "docs/images/advanced-level-4.png"
STATIC_FILES = (
    "LICENSE", PREVIEW,
    "web/byps.ico", "web/app.js", "web/machine.js", "web/style.css",
    "web/type/ArchivoBlack-Regular.ttf", "web/type/OFL.txt",
    "web/vendor/atari800-dbg.js", "web/vendor/atari800-dbg.wasm",
    "web/vendor/README.md", "web/vendor/LICENSE", "web/vendor/SOURCE.md",
    "web/vendor/ALTIRRA-NOTICES.txt", "web/vendor/EMSCRIPTEN-LICENSE.txt",
    "web/vendor/MUSL-COPYRIGHT.txt", f"web/vendor/atari800-{UPSTREAM}.tar.gz",
    "web/vendor/build-source/a8wrap.c", "web/vendor/build-source/a8dbg.c",
    "web/vendor/build-source/a8dbg.patch", "web/vendor/build-source/build-dbg.sh",
)


def publish(root, work, outputs):
    # Keep a playable root XEX during publication. If any replacement fails,
    # restore earlier outputs, including the complete previous deployment.
    replaced = []
    try:
        for name in outputs:
            target = root / name
            backup = work / ("previous-" + name)
            if target.is_dir():
                if name != "dist":
                    raise IsADirectoryError(target)
                target.rename(backup)
            elif target.exists():
                shutil.copy2(target, backup)
            try:
                (work / name).replace(target)
            except OSError:
                if backup.is_dir():
                    backup.rename(target)
                raise
            replaced.append((target, backup))
    except OSError:
        for target, backup in reversed(replaced):
            if backup.exists():
                backup.replace(target)
            else:
                target.unlink()
        raise


def build(root, mads):
    # Use the same filesystem for staging and final output, and resolve assembly
    # includes from the repository root even when invoked from another directory.
    with tempfile.TemporaryDirectory(prefix=".web-build-", dir=root) as temporary:
        work = Path(temporary)
        site = work / "dist"
        site.mkdir()
        image = work / "tetris.xex"
        labels = work / "tetris.lab"
        subprocess.run([mads, "tetris.asm", f"-o:{image}", f"-t:{labels}"],
                       cwd=root, check=True)
        for output in (image, labels):
            if not output.is_file() or not output.stat().st_size:
                raise OSError(f"MADS did not produce {output.name}")
        for relative in STATIC_FILES:
            destination = site / relative
            destination.parent.mkdir(exist_ok=True, parents=True)
            shutil.copy2(root / relative, destination)

        index = (root / "index.html").read_text(encoding="utf-8")
        for asset, path, attributes in (
            ("tetris.xex", image, ("data-xex", "href")),
            (PREVIEW, site / PREVIEW, ("src",)),
        ):
            version = hashlib.sha256(path.read_bytes()).hexdigest()[:16]
            for attribute in attributes:
                reference = f'{attribute}="./{asset}"'
                if reference not in index:
                    raise ValueError(f"index.html is missing {reference}")
                index = index.replace(reference, f'{attribute}="./{asset}?v={version}"')
        (site / "index.html").write_bytes(index.encode("utf-8"))
        shutil.copy2(image, site / "tetris.xex")
        publish(root, work, ("tetris.lab", "tetris.xex", "dist"))


def main():
    try:
        build(ROOT, os.environ.get("MADS", "mads"))
    except subprocess.CalledProcessError as error:
        print(f"MADS exited with status {error.returncode}.", file=sys.stderr)
        return 1
    except (OSError, ValueError) as error:
        print(f"Web build failed: {error}", file=sys.stderr)
        return 1
    print("Built tetris.xex and tetris.lab. Serve the repository root or publish dist/.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
