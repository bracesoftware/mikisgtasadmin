
import re
from pathlib import Path

SRC_DIR = Path(
    r"C:\Users\ele\Desktop\MikisGTASAdmin\mikisgtasadmin\lib\sampapi"
)

OUT_FILE = SRC_DIR.parent / "sampapi_bundle.lua"

VERSIONS = {"v037r1", "v037r3", "v037r5", "v03dl"}


# sampapi.require("module")
SAMP_REQ_RE = re.compile(
    r"""sampapi\.require\s*\(?\s*["']([^"']+)["']\s*\)?"""
)

# require("sampapi.module")
INIT_REQ_RE = re.compile(
    r"""(?<![\w.])require\s*\(?\s*["']sampapi\.([^"']+)["']\s*\)?"""
)

# Detect remaining static imports that could escape the bundle.
EXTERNAL_REQ_RE = re.compile(
    r"""(?<![\w.])require\s*\(?\s*["'](?:sampapi|v037r1|v037r3|v037r5|v03dl)(?:\.|/)"""
)


def mod_key(path: Path) -> str:
    rel = path.relative_to(SRC_DIR).with_suffix("")
    return ".".join(rel.parts)


def current_ver_from_key(key: str):
    first = key.split(".", 1)[0]
    return first if first in VERSIONS else None


def main():
    modules = {}

    if not SRC_DIR.is_dir():
        raise FileNotFoundError(SRC_DIR)

    print("[MGSA BUILD] Scanning SAMP-API modules...")

    for path in sorted(SRC_DIR.rglob("*.lua")):

        if path.resolve() == OUT_FILE.resolve():
            continue

        key = mod_key(path)

        if key in modules:
            raise RuntimeError(f"Duplicate module: {key}")

        code = path.read_text(encoding="utf-8-sig")
        ver = current_ver_from_key(key)

        # sampapi.require("module")
        def repl_samp_req(m):
            target = m.group(1)

            if "." in target or not ver:
                return f'__bundle_require("{target}")'

            return f'__bundle_require("{ver}.{target}")'

        code = SAMP_REQ_RE.sub(repl_samp_req, code)

        # require("sampapi.module")
        code = INIT_REQ_RE.sub(
            lambda m: f'__bundle_require("{m.group(1)}")',
            code
        )

        # Do not rewrite shared.require.
        # It is handled by the package.loading-compatible wrapper.

        external = EXTERNAL_REQ_RE.search(code)

        if external:
            raise RuntimeError(
                f"External SAMP require detected in {key}: "
                f"{external.group(0)}"
            )

        modules[key] = code

    if "init" not in modules:
        raise RuntimeError("Missing init.lua")

    print(f"[MGSA BUILD] Found {len(modules)} modules")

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
        "--Monolithic samp api for MikisGTASAdmin",
        "",
        "local REGISTRY_KEY = '__MGSA_SAMPAPI_STATE_V4'",
        "local state = rawget(_G, REGISTRY_KEY)",
        "",
        "if state then",
        "    if state.status == 'ready' then",
        "        print('[MGSA SAMPAPI] Existing V4 bundle reused')",
        "        return state.api",
        "    end",
        "    error('[MGSA SAMPAPI] Previous V4 initialization failed: ' .. tostring(state.error), 0)",
        "end",
        "",
        "state = { status = 'loading', cache = {}, loading = {} }",
        "rawset(_G, REGISTRY_KEY, state)",
        "",
        "local MODULES = {}",
        "local CACHE = state.cache",
        "",
        "local REAL_REQUIRE = require",
        "local REAL_DOFILE = dofile",
        "local REAL_LOADFILE = loadfile",
        "",
        "local __bundle_require",
        "local __MGSA_REQUIRE",
        "",
        "local VERSION_MAP = {",
        "    [0] = 'v037r1',",
        "    [1] = 'v037r3',",
        "    [2] = 'v037r5',",
        "    [3] = 'v03dl'",
        "}",
        "",
        "local function __is_samp_name(name)",
        "    if type(name) ~= 'string' then return false end",
        "    local n = name:lower()",
        "    return n == 'sampapi'",
        "        or n:match('^sampapi%.') ~= nil",
        "        or n:match('^v037r1[./]') ~= nil",
        "        or n:match('^v037r3[./]') ~= nil",
        "        or n:match('^v037r5[./]') ~= nil",
        "        or n:match('^v03dl[./]') ~= nil",
        "        or n:match('[/]sampapi[/]') ~= nil",
        "end",
        "",
        "local function __resolve_key(name)",
        "    if type(name) ~= 'string' then",
        "        error('[MGSA SAMPAPI] Module name must be a string', 3)",
        "    end",
        "",
        "    if name == 'sampapi' then",
        "        name = 'init'",
        "    elseif name:match('^sampapi%.') then",
        "        name = name:gsub('^sampapi%.', '')",
        "    end",
        "",
        "    name = name:gsub('/', '.')",
        "",
        "    if MODULES[name] then return name end",
        "",
        "    local api = state.api",
        "    if api and api.GetSAMPVersion then",
        "        local ver = VERSION_MAP[api.GetSAMPVersion()]",
        "        if ver then",
        "            local candidate = ver .. '.' .. name",
        "            if MODULES[candidate] then return candidate end",
        "        end",
        "    end",
        "",
        "    return name",
        "end",
        "",
        "__MGSA_REQUIRE = function(name, ...)",
        "    if __is_samp_name(name) then",
        "        local key = __resolve_key(name)",
        "        print('[MGSA SAMPAPI] INTERCEPTED REQUIRE: ' .. tostring(name) .. ' -> ' .. tostring(key))",
        "        return __bundle_require(key)",
        "    end",
        "",
        "    return REAL_REQUIRE(name, ...)",
        "end",
        "",
        "local function __MGSA_DOFILE(path)",
        "    if __is_samp_name(path) then",
        "        local msg = '[MGSA SAMPAPI] BLOCKED external dofile: ' .. tostring(path)",
        "        print(msg)",
        "        error(msg, 2)",
        "    end",
        "    return REAL_DOFILE(path)",
        "end",
        "",
        "local function __MGSA_LOADFILE(path, ...)",
        "    if __is_samp_name(path) then",
        "        local msg = '[MGSA SAMPAPI] BLOCKED external loadfile: ' .. tostring(path)",
        "        print(msg)",
        "        error(msg, 2)",
        "    end",
        "    return REAL_LOADFILE(path, ...)",
        "end",
        "",
        "local function __make_module_env()",
        "    return setmetatable({",
        "        require = __MGSA_REQUIRE,",
        "        dofile = __MGSA_DOFILE,",
        "        loadfile = __MGSA_LOADFILE",
        "    }, {",
        "        __index = _G,",
        "        __newindex = _G",
        "    })",
        "end",
        "",
        "__bundle_require = function(key)",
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
        "",
        "    if not loader then",
        "        local msg = '[MGSA SAMPAPI] MODULE NOT INCLUDED IN BUNDLE: ' .. tostring(key)",
        "        print(msg)",
        "        print(debug.traceback())",
        "        error(msg, 0)",
        "    end",
        "",
        "    state.loading[key] = true",
        "",
        "    if not setfenv then",
        "        state.loading[key] = nil",
        "        error('[MGSA SAMPAPI] setfenv unavailable', 0)",
        "    end",
        "",
        "    local env = __make_module_env()",
        "    setfenv(loader, env)",
        "",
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
        "",
        "    -- Preserve original shared.require behavior.",
        "    if key == 'shared' and type(result) == 'table' then",
        "        local package_loading = {}",
        "",
        "        result.require = function(name)",
        "            if type(name) ~= 'string' then",
        "                error('[MGSA SAMPAPI] Invalid shared.require name', 2)",
        "            end",
        "",
        "            local normalized = name:gsub('/', '.')",
        "            if normalized:match('^sampapi%.') then",
        "                normalized = normalized:gsub('^sampapi%.', '')",
        "            end",
        "",
        "            local loading_key = 'sampapi.' .. normalized",
        "",
        "            if package_loading[loading_key] then",
        "                print('[MGSA SAMPAPI] SHARED REQUIRE ALREADY LOADING: ' .. normalized)",
        "                return nil",
        "            end",
        "",
        "            local resolved = __resolve_key(normalized)",
        "",
        "            package_loading[loading_key] = true",
        "            print('[MGSA SAMPAPI] SHARED REQUIRE: ' .. normalized .. ' -> ' .. resolved)",
        "",
        "            local success, value = xpcall(function()",
        "                return __bundle_require(resolved)",
        "            end, debug.traceback)",
        "",
        "            package_loading[loading_key] = nil",
        "",
        "            if not success then",
        "                error(value, 2)",
        "            end",
        "",
        "            return value",
        "        end",
        "    end",
        "",
        "    CACHE[key] = result",
        "    return result",
        "end",
        "",
    ]

    # Generate module loaders.
    for key in ordered_keys:

        ver = current_ver_from_key(key)

        lines.append(f"MODULES[{key!r}] = function()")

        if ver:
            lines.append(f"    local __ver = {ver!r}")

        lines.append(f"    -- SOURCE MODULE: {key}")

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
        "state.api = api",
        "",
        "api.require = function(mod, addVersion)",
        "    if type(mod) ~= 'string' then",
        "        error('[MGSA SAMPAPI] Module name must be a string', 2)",
        "    end",
        "",
        "    local key = mod:gsub('/', '.')",
        "    local version = api.GetSAMPVersion()",
        "    local ver = VERSION_MAP[version]",
        "",
        "    if addVersion then",
        "        if not ver then",
        "            error('[MGSA SAMPAPI] Unknown SA-MP version', 2)",
        "        end",
        "        key = ver .. '.' .. key",
        "    elseif not MODULES[key] and ver and MODULES[ver .. '.' .. key] then",
        "        key = ver .. '.' .. key",
        "    end",
        "",
        "    if not MODULES[key] then",
        "        local msg = '[MGSA SAMPAPI] Refusing external fallback. Missing module: ' .. key",
        "        print(msg)",
        "        print(debug.traceback())",
        "        error(msg, 2)",
        "    end",
        "",
        "    -- Generic modules must pass through shared.require.",
        "    -- This preserves the original package.loading recursion guard.",
        "    if not key:match('^v037r1%.')",
        "        and not key:match('^v037r3%.')",
        "        and not key:match('^v037r5%.')",
        "        and not key:match('^v03dl%.') then",
        "        if api.shared and api.shared.require then",
        "            return api.shared.require(key)",
        "        end",
        "    end",
        "",
        "    return __bundle_require(key)",
        "end",
        "",
        "state.api = api",
        "state.status = 'ready'",
        "",
        "print('[MGSA SAMPAPI] Bundle initialized successfully')",
        "return api",
    ])

    tmp_file = OUT_FILE.with_suffix(".lua.tmp")
    tmp_file.write_text("\n".join(lines), encoding="utf-8")
    tmp_file.replace(OUT_FILE)

    print("========================================")
    print("MGSA SAMPAPI STRICT BUNDLE V4 GENERATED")
    print(f"Modules: {len(ordered_keys)}")
    print(f"Output: {OUT_FILE}")
    print("External SAMP require: BLOCKED")
    print("Module-local require isolation: ENABLED")
    print("shared.require loading guard: ENABLED")
    print("========================================")


if __name__ == "__main__":
    main()
