import re
from pathlib import Path

SRC_DIR = Path(r"C:\Users\ele\Desktop\MikisGTASAdmin\mikisgtasadmin\lib\sampapi")
OUT_FILE = SRC_DIR.parent / "sampapi_bundle.lua"

VERSIONS = {"v037r1", "v037r3", "v037r5", "v03dl"}
SHARED_REQ_RE = re.compile(r"""shared\.require\s*\(?["']([^"']+)["']\)?""")
SAMP_REQ_RE = re.compile(r"""sampapi\.require\s*\(?["']([^"']+)["']\)?""")
INIT_REQ_RE = re.compile(r"""require\s*\(?["']sampapi\.([^"']+)["']\)?""")


def mod_key(path: Path) -> str:
    rel = path.relative_to(SRC_DIR).with_suffix("")
    return ".".join(rel.parts)


def current_ver_from_key(key: str) -> str | None:
    first = key.split(".", 1)[0]
    return first if first in VERSIONS else None


def main() -> None:
    modules: dict[str, str] = {}

    for path in sorted(SRC_DIR.rglob("*.lua")):
        if path.name == OUT_FILE.name:
            continue
        key = mod_key(path)
        code = path.read_text(encoding="utf-8", errors="replace")

        ver = current_ver_from_key(key)

        # shared.require('v037r1.X') -> __bundle_require('v037r1.X')
        code = SHARED_REQ_RE.sub(lambda m: f'__bundle_require("{m.group(1)}")', code)

        # sampapi.require('CNetGame') -> __bundle_require((__ver or "") .. ".CNetGame")
        def repl_samp_req(m: re.Match) -> str:
            target = m.group(1)
            if "." in target or not ver:
                return f'__bundle_require("{target}")'
            return f'__bundle_require("{ver}.{target}")'

        code = SAMP_REQ_RE.sub(repl_samp_req, code)

        # require('sampapi.metatype') u init.lua -> __bundle_require('metatype')
        code = INIT_REQ_RE.sub(lambda m: f'__bundle_require("{m.group(1)}")', code)

        modules[key] = code

    order = [
        "metatype",
        "shared",
        "CPoint",
        "CVector",
        "CRect",
        "CMatrix",
        "init",
    ]
    ordered_keys = [k for k in order if k in modules] + sorted(
        k for k in modules if k not in order
    )

    lines: list[str] = [
        "--SAMP API FOR MIKIS GTA SADMIN",
        "local MGSA_SAMPAPI_MODULES = {}",
        "local CACHE = {}",
        "local ACTIVE_VER = nil",
        "",
        "local function __bundle_require(key)",
        "    if CACHE[key] ~= nil then return CACHE[key] end",
        "    local loader = MGSA_SAMPAPI_MODULES[key]",
        "    assert(loader, 'Missing module in bundle: ' .. tostring(key))",
        "    local sentinel = {}",
        "    CACHE[key] = sentinel",
        "    local ok, res = pcall(loader)",
        "    if not ok then",
        "        CACHE[key] = nil",
        "        error(res, 0)",
        "    end",
        "    CACHE[key] = (res ~= nil) and res or sentinel",
        "    return CACHE[key]",
        "end",
        "",
    ]

    for key in ordered_keys:
        ver = current_ver_from_key(key)
        lines.append(f'MGSA_SAMPAPI_MODULES[{key!r}] = function()')
        if ver:
            lines.append(f'    local __ver = {ver!r}')
        for raw_line in modules[key].splitlines():
            lines.append("    " + raw_line)
        lines.append("end")
        lines.append("")

    lines.append("local api = __bundle_require('init')")
    lines.append("local orig_require = api.require")
    lines.append("function api.require(mod)")
    lines.append("    local v = api.GetSAMPVersion()")
    lines.append("    local map = { [0]='v037r1', [1]='v037r3', [2]='v037r5', [3]='v03dl' }")
    lines.append("    local ver = map[v]")
    lines.append("    if ver and MGSA_SAMPAPI_MODULES[ver .. '.' .. mod] then")
    lines.append("        return __bundle_require(ver .. '.' .. mod)")
    lines.append("    end")
    lines.append("    return orig_require(mod)")
    lines.append("end")
    lines.append("return api")

    OUT_FILE.write_text("\n".join(lines), encoding="utf-8")
    print(f"Gotovo: {len(ordered_keys)} modula -> {OUT_FILE}")


if __name__ == "__main__":
    main()
