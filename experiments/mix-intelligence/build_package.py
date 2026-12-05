"""Generate a standalone REAPER installer from the reviewed Lua and JSFX sources."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).parent
VERSION = re.search(r'version="([^"]+)"', (ROOT / "controller.lua").read_text()).group(1)


def literal(text):
    equals = "="
    while f"]{equals}]" in text:
        equals += "="
    return f"[{equals}[{text}]{equals}]"


def table(names):
    return "{\n" + "".join(
        f'  ["{name}"] = {literal((ROOT / name).read_text(encoding="utf-8"))},\n'
        for name in names
    ) + "}\n"


def launcher():
    entry = (ROOT / "Mix Intelligence.lua").read_text(encoding="utf-8")
    return (
        f"-- Mix Intelligence package {VERSION}\n"
        "local modules = " + table(("core.lua", "receiver.lua", "controller.lua", "verify.lua"))
        + 'local function dofile(path)\n'
        + '  local name=path:match("([^/\\\\]+)$")\n'
        + '  return assert(load(assert(modules[name]),"@"..path,"t"))()\nend\n'
        + entry
    )


def main(output):
    package = (
        f"-- Mix Intelligence installer {VERSION}\n"
        f'local VERSION = "{VERSION}"\n'
        f"local LAUNCHER = {literal(launcher())}\n"
        "local EFFECTS = " + table(("MI Meter.jsfx", "MI Cut.jsfx"))
        + (ROOT / "installer.lua").read_text(encoding="utf-8")
    )
    output.write_bytes(package.encode("utf-8"))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
