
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

# Detect ordinary require calls that could escape the bundle.
EXTERNAL_REQ_RE = re.compile(
    r"""(?<![\w.])require\s*\(?\s*["'](sampapi|v037r1|v037r3|v037r5|v03dl)(?:\.|/)"""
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

        # shared.require(...)
        code = SHARED_REQ_RE.sub(
            lambda m: f'__bundle_require("{m.group(1)}")',
            code
        )

        # sampapi.require(...)
        def repl_samp_req(m: re.Match) -> str:
            target = m.group(1)

            if "." in target or not ver:
                return f'__bundle_require("{target}")'

            return f'__bundle_require("{ver}.{target}")'

        code = SAMP_REQ_RE.sub(repl_samp_req, code)

        # require("sampapi.X")
        code = INIT_REQ_RE.sub(
            lambda m: f'__bundle_require("{m.group(1)}")',
            code
        )

        # Do not silently allow original SAMP API imports.
        external = EXTERNAL_REQ_RE.search(code)
        if external:
            raise RuntimeError(
                f"External SAMP require detected in {key}: "
                f"{external.group(0)}"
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

    ordered_keys = (
        [k for k in order if k in modules]
        + sorted(k for k in modules if k not in order)
    )

    lines = [
        "-- SAMP API FOR MIKIS GTA SADMIN",
        "-- STRICT MONOLITHIC BUILD - NO EXTERNAL SAMP FALLBACK",
        "",
        "local REGISTRY_KEY = '__MGSA_SAMPAPI_STATE_V2'",
        "local state = rawget(_G, REGISTRY_KEY)",
        "",
        "if state then",
        "    if state.status == 'ready' then",
        "        print('[MGSA SAMPAPI] Existing bundle instance reused')",
        "        return state.api",
        "    end",
        "    error('[MGSA SAMPAPI] Previous initialization state: ' .. tostring(state.status) .. ' / ' .. tostring(state.error), 0)",
        "end",
        "",
        "state = { status = 'loading', cache = {}, loading = {} }",
        "rawset(_G, REGISTRY_KEY, state)",
        "",
        "local MODULES = {}",
        "local CACHE = state.cache",
        "",
        "local function __bundle_require(key)",
        "    print('[MGSA SAMPAPI] REQUIRE: ' .. tostring(key))",
        "",
        "    if CACHE[key] ~= nil then",
        "        print('[MGSA SAMPAPI] CACHE HIT: ' .. tostring(key))",
        "        return CACHE[key]",
        "    end",
        "",
        "    if state.loading[key] then",
        "        error('[MGSA SAMPAPI] Circular dependency: ' .. tostring(key), 0)",
        "    end",
        "",
        "    local loader = MODULES[key]",
        "    if not loader then",
        "        local msg = '[MGSA SAMPAPI] MODULE NOT INCLUDED IN BUNDLE: ' .. tostring(key)",
        "        print(msg)",
        "        print(debug.traceback())",
        "        error(msg, 0)",
        "    end",
        "",
        "    state.loading[key] = true",
        "    local ok, result = xpcall(loader, debug.traceback)",
        "    state.loading[key] = nil",
        "",
        "    if not ok then",
        "        state.status = 'failed'",
        "        state.error = 'Module ' .. tostring(key) .. ': ' .. tostring(result)",
        "        print('[MGSA SAMPAPI ERROR] ' .. state.error)",
        "        error(state.error, 0)",
        "    end",
        "",
        "    if result == nil then result = true end",
        "    CACHE[key] = result",
        "    return result",
        "end",
        "",
    ]

    for key in ordered_keys:
        ver = current_ver_from_key(key)

        lines.append(f"MODULES[{key!r}] = function()")

        if ver:
            lines.append(f"    local __ver = {ver!r}")

        for raw_line in modules[key].splitlines():
            lines.append("    " + raw_line)

        lines.append("end")
        lines.append("")

    lines.extend([
        "print('[MGSA SAMPAPI] Starting strict bundle initialization')",
        "",
        "local ok, api = xpcall(function()",
        "    return __bundle_require('init')",
        "end, debug.traceback)",
        "",
        "if not ok then",
        "    state.status = 'failed'",
        "    state.error = api",
        "    print('[MGSA SAMPAPI INIT ERROR] ' .. tostring(api))",
        "    error(api, 0)",
        "end",
        "",
        "local VERSION_MAP = {",
        "    [0] = 'v037r1',",
        "    [1] = 'v037r3',",
        "    [2] = 'v037r5',",
        "    [3] = 'v03dl'",
        "}",
        "",
        "api.require = function(mod, addVersion)",
        "    if type(mod) ~= 'string' then",
        "        error('[MGSA SAMPAPI] Module name must be a string', 2)",
        "    end",
        "",
        "    local version = api.GetSAMPVersion()",
        "    local ver = VERSION_MAP[version]",
        "",
        "    local key = mod",
        "",
        "    if addVersion then",
        "        if not ver then",
        "            error('[MGSA SAMPAPI] Unknown SA-MP version', 2)",
        "        end",
        "        key = ver .. '.' .. mod",
        "    elseif not MODULES[key] and ver then",
        "        key = ver .. '.' .. mod",
        "    end",
        "",
        "    if not MODULES[key] then",
        "        local msg = '[MGSA SAMPAPI] Refusing external fallback. Missing module: ' .. key",
        "        print(msg)",
        "        print(debug.traceback())",
        "        error(msg, 2)",
        "    end",
        "",
        "    return __bundle_require(key)",
        "end",
        "",
        "state.api = api",
        "state.status = 'ready'",
        "print('[MGSA SAMPAPI] Bundle initialized successfully')",
        "return api",
    ])

    tmp_file = OUT_FILE.with_suffix(".lua.tmp")
    tmp_file.write_text("\n".join(lines), encoding="utf-8")
    tmp_file.replace(OUT_FILE)

    print("========================================")
    print("MGSA SAMPAPI STRICT BUNDLE GENERATED")
    print(f"Modules: {len(ordered_keys)}")
    print(f"Output: {OUT_FILE}")
    print("External SAMP fallback: DISABLED")
    print("========================================")


if __name__ == "__main__":
    main()
