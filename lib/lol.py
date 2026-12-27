import re
from pathlib import Path

SRC_DIR = Path(
    r"C:\Users\ele\Desktop\MikisGTASAdmin\mikisgtasadmin\lib\sampapi"
)
OUT_FILE = SRC_DIR.parent / "sampapi_bundle.lua"

VERSIONS = {"v037r1", "v037r3", "v037r5", "v03dl"}

SHARED_REQ_RE = re.compile(
    r"""shared\.require\s*\(?\s*["']([^"']+)["']\s*\)?"""
)

SAMP_REQ_RE = re.compile(
    r"""sampapi\.require\s*\(?\s*["']([^"']+)["']\s*\)?"""
)

INIT_REQ_RE = re.compile(
    r"""(?<![\w.])require\s*\(?\s*["']sampapi\.([^"']+)["']\s*\)?"""
)


def mod_key(path: Path) -> str:
    rel = path.relative_to(SRC_DIR).with_suffix("")
    return ".".join(rel.parts)


def current_ver_from_key(key: str) -> str | None:
    first = key.split(".", 1)[0]
    return first if first in VERSIONS else None


def main() -> None:
    modules: dict[str, str] = {}

    if not SRC_DIR.is_dir():
        raise FileNotFoundError(SRC_DIR)

    for path in sorted(SRC_DIR.rglob("*.lua")):
        if path.resolve() == OUT_FILE.resolve():
            continue

        key = mod_key(path)

        if key in modules:
            raise RuntimeError(f"Duplicate module: {key}")

        code = path.read_text(encoding="utf-8-sig")
        ver = current_ver_from_key(key)

        # shared.require -> __bundle_require
        code = SHARED_REQ_RE.sub(
            lambda m: f'__bundle_require("{m.group(1)}")',
            code
        )

        # sampapi.require -> __bundle_require
        def repl_samp_req(m: re.Match) -> str:
            target = m.group(1)

            if "." in target or not ver:
                return f'__bundle_require("{target}")'

            return f'__bundle_require("{ver}.{target}")'

        code = SAMP_REQ_RE.sub(repl_samp_req, code)

        # require("sampapi.X") -> __bundle_require
        code = INIT_REQ_RE.sub(
            lambda m: f'__bundle_require("{m.group(1)}")',
            code
        )

        modules[key] = code

    if "init" not in modules:
        raise RuntimeError("Missing init.lua")

    order = [
        "metatype",
        "shared",
        "CPoint",
        "CVector",
        "CRect",
        "CMatrix",
        "init",
    ]

    ordered_keys = [
        k for k in order if k in modules
    ] + sorted(
        k for k in modules if k not in order
    )

    lines: list[str] = [
        "-- SAMP API FOR MIKIS GTA SADMIN",
        "",
        "-- Persistent bundle state",
        "local REGISTRY_KEY = '__MGSA_SAMPAPI_STATE_V1'",
        "local state = rawget(_G, REGISTRY_KEY)",
        "",
        "if state then",
        "    if state.status == 'ready' then",
        "        return state.api",
        "    end",
        "    if state.status == 'failed' then",
        "        error('[MGSA] Previous initialization failed: ' .. tostring(state.error), 0)",
        "    end",
        "    error('[MGSA] Recursive bundle initialization', 0)",
        "end",
        "",
        "state = {",
        "    status = 'loading',",
        "    cache = {},",
        "    loading = {}",
        "}",
        "",
        "rawset(_G, REGISTRY_KEY, state)",
        "",
        "local MGSA_SAMPAPI_MODULES = {}",
        "local CACHE = state.cache",
        "",
        "local function __bundle_require(key)",
        "    if CACHE[key] ~= nil then",
        "        return CACHE[key]",
        "    end",
        "",
        "    if state.loading[key] then",
        "        error('[MGSA] Circular dependency: ' .. tostring(key), 0)",
        "    end",
        "",
        "    local loader = MGSA_SAMPAPI_MODULES[key]",
        "    assert(loader, 'Missing module in bundle: ' .. tostring(key))",
        "",
        "    state.loading[key] = true",
        "",
        "    local ok, res = xpcall(loader, debug.traceback)",
        "",
        "    state.loading[key] = nil",
        "",
        "    if not ok then",
        "        state.status = 'failed'",
        "        state.error = 'Module ' .. tostring(key) .. ': ' .. tostring(res)",
        "        error(state.error, 0)",
        "    end",
        "",
        "    if res == nil then",
        "        res = true",
        "    end",
        "",
        "    CACHE[key] = res",
        "    return res",
        "end",
        "",
    ]

    for key in ordered_keys:
        ver = current_ver_from_key(key)

        lines.append(
            f"MGSA_SAMPAPI_MODULES[{key!r}] = function()"
        )

        if ver:
            lines.append(f"    local __ver = {ver!r}")

        for raw_line in modules[key].splitlines():
            lines.append("    " + raw_line)

        lines.append("end")
        lines.append("")

    lines.extend([
        "-- Initialize API once",
        "local ok, api = xpcall(function()",
        "    return __bundle_require('init')",
        "end, debug.traceback)",
        "",
        "if not ok then",
        "    state.status = 'failed'",
        "    state.error = api",
        "    error(api, 0)",
        "end",
        "",
        "local orig_require = api.require",
        "",
        "function api.require(mod, addVersion)",
        "    local v = api.GetSAMPVersion()",
        "    local map = {",
        "        [0] = 'v037r1',",
        "        [1] = 'v037r3',",
        "        [2] = 'v037r5',",
        "        [3] = 'v03dl'",
        "    }",
        "",
        "    local ver = map[v]",
        "",
        "    if ver and MGSA_SAMPAPI_MODULES[ver .. '.' .. mod] then",
        "        return __bundle_require(ver .. '.' .. mod)",
        "    end",
        "",
        "    return orig_require(mod, addVersion)",
        "end",
        "",
        "state.api = api",
        "state.status = 'ready'",
        "",
        "return api",
    ])

    # Write to temporary file first
    tmp_file = OUT_FILE.with_suffix(".lua.tmp")
    tmp_file.write_text("\n".join(lines), encoding="utf-8")
    tmp_file.replace(OUT_FILE)

    print(f"Gotovo: {len(ordered_keys)} modula -> {OUT_FILE}")


if __name__ == "__main__":
    main()