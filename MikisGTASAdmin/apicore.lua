--Monolithic samp api for MikisGTASAdmin

local REGISTRY_KEY = '__MGSA_SAMPAPI_STATE_V4'
local state = rawget(_G, REGISTRY_KEY)

if state then
    if state.status == 'ready' then
        print('[MGSA SAMPAPI] Existing V4 bundle reused')
        return state.api
    end
    error('[MGSA SAMPAPI] Previous V4 initialization failed: ' .. tostring(state.error), 0)
end

state = { status = 'loading', cache = {}, loading = {} }
rawset(_G, REGISTRY_KEY, state)

local MODULES = {}
local CACHE = state.cache

local REAL_REQUIRE = require
local REAL_DOFILE = dofile
local REAL_LOADFILE = loadfile

local __bundle_require
local __MGSA_REQUIRE

local VERSION_MAP = {
    [0] = 'v037r1',
    [1] = 'v037r3',
    [2] = 'v037r5',
    [3] = 'v03dl'
}

local function __is_samp_name(name)
    if type(name) ~= 'string' then return false end
    local n = name:lower()
    return n == 'sampapi'
        or n:match('^sampapi%.') ~= nil
        or n:match('^v037r1[./]') ~= nil
        or n:match('^v037r3[./]') ~= nil
        or n:match('^v037r5[./]') ~= nil
        or n:match('^v03dl[./]') ~= nil
        or n:match('[/]sampapi[/]') ~= nil
end

local function __resolve_key(name)
    if type(name) ~= 'string' then
        error('[MGSA SAMPAPI] Module name must be a string', 3)
    end

    if name == 'sampapi' then
        name = 'init'
    elseif name:match('^sampapi%.') then
        name = name:gsub('^sampapi%.', '')
    end

    name = name:gsub('/', '.')

    if MODULES[name] then return name end

    local api = state.api
    if api and api.GetSAMPVersion then
        local ver = VERSION_MAP[api.GetSAMPVersion()]
        if ver then
            local candidate = ver .. '.' .. name
            if MODULES[candidate] then return candidate end
        end
    end

    return name
end

__MGSA_REQUIRE = function(name, ...)
    if __is_samp_name(name) then
        local key = __resolve_key(name)
        print('[MGSA SAMPAPI] INTERCEPTED REQUIRE: ' .. tostring(name) .. ' -> ' .. tostring(key))
        return __bundle_require(key)
    end

    return REAL_REQUIRE(name, ...)
end

local function __MGSA_DOFILE(path)
    if __is_samp_name(path) then
        local msg = '[MGSA SAMPAPI] BLOCKED external dofile: ' .. tostring(path)
        print(msg)
        error(msg, 2)
    end
    return REAL_DOFILE(path)
end

local function __MGSA_LOADFILE(path, ...)
    if __is_samp_name(path) then
        local msg = '[MGSA SAMPAPI] BLOCKED external loadfile: ' .. tostring(path)
        print(msg)
        error(msg, 2)
    end
    return REAL_LOADFILE(path, ...)
end

local function __make_module_env()
    return setmetatable({
        require = __MGSA_REQUIRE,
        dofile = __MGSA_DOFILE,
        loadfile = __MGSA_LOADFILE
    }, {
        __index = _G,
        __newindex = _G
    })
end

__bundle_require = function(key)
    print('[MGSA SAMPAPI] REQUIRE: ' .. tostring(key))

    if CACHE[key] ~= nil then
        print('[MGSA SAMPAPI] CACHE HIT: ' .. tostring(key))
        return CACHE[key]
    end

    if state.loading[key] then
        error('[MGSA SAMPAPI] Circular dependency: ' .. tostring(key), 0)
    end

    local loader = MODULES[key]

    if not loader then
        local msg = '[MGSA SAMPAPI] MODULE NOT INCLUDED IN BUNDLE: ' .. tostring(key)
        print(msg)
        print(debug.traceback())
        error(msg, 0)
    end

    state.loading[key] = true

    if not setfenv then
        state.loading[key] = nil
        error('[MGSA SAMPAPI] setfenv unavailable', 0)
    end

    local env = __make_module_env()
    setfenv(loader, env)

    local ok, result = xpcall(loader, debug.traceback)
    state.loading[key] = nil

    if not ok then
        state.status = 'failed'
        state.error = 'Module ' .. tostring(key) .. ': ' .. tostring(result)
        print('[MGSA SAMPAPI ERROR] ' .. state.error)
        error(state.error, 0)
    end

    if result == nil then result = true end

    -- Preserve original shared.require behavior.
    if key == 'shared' and type(result) == 'table' then
        local package_loading = {}

        result.require = function(name)
            if type(name) ~= 'string' then
                error('[MGSA SAMPAPI] Invalid shared.require name', 2)
            end

            local normalized = name:gsub('/', '.')
            if normalized:match('^sampapi%.') then
                normalized = normalized:gsub('^sampapi%.', '')
            end

            local loading_key = 'sampapi.' .. normalized

            if package_loading[loading_key] then
                print('[MGSA SAMPAPI] SHARED REQUIRE ALREADY LOADING: ' .. normalized)
                return nil
            end

            local resolved = __resolve_key(normalized)

            package_loading[loading_key] = true
            print('[MGSA SAMPAPI] SHARED REQUIRE: ' .. normalized .. ' -> ' .. resolved)

            local success, value = xpcall(function()
                return __bundle_require(resolved)
            end, debug.traceback)

            package_loading[loading_key] = nil

            if not success then
                error(value, 2)
            end

            return value
        end
    end

    CACHE[key] = result
    return result
end

MODULES['metatype'] = function()
    -- SOURCE MODULE: metatype
    --[[
    	Project: SA Memory (Available from https://blast.hk/)
    	Developers: LUCHARE, FYP
    
    	Special thanks:
    		plugin-sdk (https://github.com/DK22Pac/plugin-sdk) for the structures and addresses.
    
    	Copyright (c) 2018 BlastHack.
    ]]
    
    local ffi = require 'ffi'
    
    local metatype = ffi.metatype
    local metatable = {}
    
    function ffi.metatype(ct, mt)
    	metatable[ct] = mt
    	return metatype(ct, mt)
    end
    
    local module = {}
    
    function module.has_metatable(ct)
    	return metatable[ct] ~= nil
    end
    
    function module.clear_metatable(ct)
    	if module.has_metatable(ct) then
    		metatable[ct] = {}
    	end
    end
    
    function module.has_handler(ct, event)
    	if not module.has_metatable(ct) then
    		return false
    	end
    	return metatable[ct][event] ~= nil
    end
    
    function module.get_handler(ct, event)
    	if not module.has_metatable(ct) then
    		return
    	end
    	return metatable[ct][event]
    end
    
    function module.set_handler(ct, event, func)
    	if not module.has_metatable(ct) then
    		ffi.metatype(ct, {})
    	end
    	metatable[ct][event] = func
    end
    
    function module.provide_access(ct, t, index, newindex)
    	if not module.has_metatable(ct) then
    		ffi.metatype(ct, {})
    	end
    	if index then
    		module.set_handler(
    			ct,
    			'__index',
    			function(s, k)
    				return t[k] or error(('%s has no member named "%s"'):format(ct, k))
    			end
    		)
    	end
    	if newindex then
    		module.set_handler(
    			ct,
    			'__newindex',
    			function(s, k, v)
    				t[k] = v
    			end
    		)
    	end
    end
    
    function module.hook_handler(ct, event, func)
    	if not module.has_metatable(ct) then
    		ffi.metatype(ct, {})
    	end
    
    	if module.has_handler(ct, event) then
    		local prev = module.get_handler(ct, event)
    		module.set_handler(ct, event,
    		function(...)
    			local ok, result = func(...)
    			if ok then
    				if result == nil then
    					return
    				end
    				return unpack(result)
    			end
    			return prev(...)
    		end)
    	else
    		module.set_handler(ct, event, func)
    	end
    end
    
    return module
end

MODULES['shared'] = function()
    -- SOURCE MODULE: shared
    --[[
    	Project: SA Memory (Available from https://blast.hk/)
    	Developers: LUCHARE, FYP
    
    	Special thanks:
    		plugin-sdk (https://github.com/DK22Pac/plugin-sdk) for the structures and addresses.
    
    	Copyright (c) 2018 BlastHack.
    ]]
    
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local cdef = ffi.cdef
    
    local module = {
    	ffi = ffi
    }
    
    function module.ffi.cdef(def)
    	local defn, c = def:gsub('struct%s*([_%a%d]+)%s*:%s*(%a*%s*[_%a%d]+)[\n%s]*{', 'struct %1 { %2 __parent;')
    
    	cdef(defn)
    
    	if c == 0 then return end
    
    	for child in def:gmatch('(struct%s*[%a%d%p]+)%s*:') do
    		mt.set_handler(
    			child,
    			'__index',
    			function(s, k)
    				return s.__parent[k] or error(('%s has no member named "%s"'):format(child, k or '?'))
    			end
    		)
    		mt.set_handler(
    			child,
    			'__newindex',
    			function(s, k, v)
    				s.__parent[k] = v
    			end
    		)
    	end
    end
    
    function module.require(mod)
    	if not package.loading then package.loading = {} end
    	mod = 'sampapi.' .. mod
    	if package.loading[mod] == nil then
    		package.loading[mod] = true
    		local v = {require(mod)}
    		package.loading[mod] = nil
    		return unpack(v)
    	end
    end
    
    function module.validate_size(struct, size)
    	local sizeof = ffi.sizeof(struct) or 0
    	assert(sizeof == size, ("validate_size('%s', %d) assertion failed! Expected size 0x%X, got 0x%X."):format(struct, size, size, sizeof))
    end
    
    function module.get_pointer(cdata)
        return tonumber(ffi.cast("uintptr_t", ffi.cast("void *", cdata)))
    end
    
    return module
end

MODULES['CPoint'] = function()
    -- SOURCE MODULE: CPoint
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    struct SCPoint {
        long x, y;
    };
    typedef struct SCPoint SCPoint;
    ]]
end

MODULES['CVector'] = function()
    -- SOURCE MODULE: CVector
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    struct SCVector {
        float x, y, z;
    };
    typedef struct SCVector SCVector;
    ]]
end

MODULES['CRect'] = function()
    -- SOURCE MODULE: CRect
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    struct SCRect {
        long left, top;
        long right, bottom;
    };
    typedef struct SCRect SCRect;
    ]]
end

MODULES['CMatrix'] = function()
    -- SOURCE MODULE: CMatrix
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    struct SCMatrix {
        SCVector right;
        unsigned long flags;
        SCVector up;
        float pad_u;
        SCVector at;
        float pad_a;
        SCVector pos;
        float pad_p;
    };
    typedef struct SCMatrix SCMatrix;
    ]]
end

MODULES['init'] = function()
    -- SOURCE MODULE: init
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local shared = __bundle_require("shared")local ffi = shared.ffi
    
    ffi.cdef[[
    typedef struct ID3DXFont ID3DXFont;
    typedef struct ID3DXSprite ID3DXSprite;
    typedef struct ID3DXRenderToSurface ID3DXRenderToSurface;
    typedef struct ID3DXLine ID3DXLine;
    
    typedef struct IDirect3DSurface9 IDirect3DSurface9;
    typedef struct IDirect3DTexture9 IDirect3DTexture9;
    typedef struct IDirect3DDevice9 IDirect3DDevice9;
    typedef struct IDirect3DStateBlock9 IDirect3DStateBlock9;
    
    typedef struct CDXUTDialog CDXUTDialog;
    typedef struct CDXUTControl CDXUTControl;
    typedef struct CDXUTListBox CDXUTListBox;
    typedef struct CDXUTEditBox CDXUTEditBox;
    typedef struct CDXUTScrollBar CDXUTScrollBar;
    typedef struct CDXUTIMEEditBox CDXUTIMEEditBox;
    
    typedef unsigned long D3DCOLOR;
    typedef unsigned long TICK;
    typedef int           BOOL;
    
    typedef int            GTAREF; // gta pool reference (scm handle)
    typedef unsigned short ID;     // player, vehicle, object, etc
    typedef unsigned char  NUMBER;
    typedef void(__cdecl* CMDPROC)(const char*);
    
    struct CPed;
    struct CPad;
    struct CEntity;
    struct CSprite2d;
    struct CVehicle;
    struct CWeapon;
    struct CWeaponInfo;
    struct CObject;
    
    struct RwObject;
    struct RwTexture;
    
    typedef struct RakClientInterface RakClientInterface;
    typedef struct Packet Packet;
    
    enum {
        SAMP_VERSION_UNKNOWN = -1,
        SAMP_VERSION_037R1,
        SAMP_VERSION_037R3_1,
        SAMP_VERSION_037R5_1,
        SAMP_VERSION_03DL
    };
    
    typedef struct _string {
        union {
            char str[16];
            char* pstr;
        };
        size_t length;
        size_t allocated;
    } string;
    ]]
    
    local module = {
        shared = shared,
    }
    
    local sampModule = getModuleHandle('samp.dll')
    function module.GetBase() return sampModule end
    function module.GetAddress(offset) return module.GetBase() + offset end
    
    local SAMPAPI_VERSION = 2
    function module.GetAPIVersion() return SAMPAPI_VERSION end
    
    local init = false
    local sampVersion = ffi.C.SAMP_VERSION_UNKNOWN
    local versions = {
        [0x31DF13] = ffi.C.SAMP_VERSION_037R1,
        [0xCC4D0] = ffi.C.SAMP_VERSION_037R3_1,
        [0xCBC90] = ffi.C.SAMP_VERSION_037R5_1,
        [0xFDB60] = ffi.C.SAMP_VERSION_03DL
    }
    function module.GetSAMPVersion()
        if not init then
            local base = module.GetBase()
            if base ~= 0 then
                -- ntheader = reinterpret_cast<IMAGE_NT_HEADERS *>(base + reinterpret_cast<IMAGE_DOS_HEADER *>(base)->e_lfanew)
                -- ep = ntheader->OptionalHeader.AddressOfEntryPoint
                local ntheader = module.GetBase() + ffi.cast('long*', module.GetBase() + 0x3C)[0]
                local ep = ffi.cast('unsigned long*', ntheader + 0x28)[0]
                sampVersion = versions[ep] or sampVersion
            end
            init = true
        end
        return sampVersion
    end
    
    local versionPaths = {
        [ffi.C.SAMP_VERSION_037R1] = 'v037r1',
        [ffi.C.SAMP_VERSION_037R3_1] = 'v037r3',
        [ffi.C.SAMP_VERSION_037R5_1] = 'v037r5',
        [ffi.C.SAMP_VERSION_03DL] = 'v03dl'
    }
    local versionNames = {
        [ffi.C.SAMP_VERSION_037R1] = '0.3.7-R1',
        [ffi.C.SAMP_VERSION_037R3_1] = '0.3.7-R3',
        [ffi.C.SAMP_VERSION_037R5_1] = '0.3.7-R5',
        [ffi.C.SAMP_VERSION_03DL] = '0.3-DL',
    }
    function module.require(mod, addVersion)
        if addVersion then
            local version = module.GetSAMPVersion()
            assert(version ~= ffi.C.SAMP_VERSION_UNKNOWN, 'Unknown version of SA-MP.')
            mod = versionPaths[version] .. '.' .. mod
        end
        return shared.require(mod)
    end
    
    module.GetSAMPVersion()
    function module.GetSAMPVersionName()
        local ver = module.GetSAMPVersion()
        assert(ver ~= ffi.C.SAMP_VERSION_UNKNOWN, "Unknown version of SA-MP.")
        return versionNames[ver]
    end
    return module
end

MODULES['v037r1.AimStuff'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.AimStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SAim SAim;
    struct SAim {
        SCVector front;
        SCVector source;
        SCVector sourceBeforeLookBehind;
        SCVector up;
    };
    ]]
    
    shared.validate_size('struct SAim', 0x30)
    
    local function RefLocalPlayerCameraExtZoom() return ffi.cast('float*', sampapi.GetAddress(0x12FBA0))[0] end
    local function RefLocalPlayerAspectRatio() return ffi.cast('float*', sampapi.GetAddress(0x132758))[0] end
    local function RefInternalCameraExtZoom() return ffi.cast('float**', sampapi.GetAddress(0xF159C))[0] end
    local function RefInternalAspectRatio() return ffi.cast('float**', sampapi.GetAddress(0xF1598))[0] end
    local function ArrayCameraExtZoom() return ffi.cast('float* ', sampapi.GetAddress(0x12FC80)) end
    local function ArrayAspectRatio() return ffi.cast('float* ', sampapi.GetAddress(0x132788)) end
    local function ArrayCameraMode() return ffi.cast('char* ', sampapi.GetAddress(0x12FBA8)) end
    local function RefInternalCameraMode() return ffi.cast('char**', sampapi.GetAddress(0x10153C))[0] end
    local function RefLocalPlayerAim() return ffi.cast('SAim*', sampapi.GetAddress(0x12FFC8))[0] end
    local function ArrayPlayerAim() return ffi.cast('SAim* ', sampapi.GetAddress(0x12FFF8)) end
    local function RefInternalAim() return ffi.cast('SAim**', sampapi.GetAddress(0xF1590))[0] end
    local UpdateCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x98160))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)(NUMBER)', sampapi.GetAddress(0x981F0))
    local SetCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)(NUMBER, float, float)', sampapi.GetAddress(0x981A0))
    local GetAspectRatio = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x981C0))
    local GetCameraExtZoom = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x981D0))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)(NUMBER)', sampapi.GetAddress(0x981F0))
    local SetCameraMode = ffi.cast('void(__stdcall*)(char, NUMBER)', sampapi.GetAddress(0x98230))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x98250))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x98250))
    local Initialize = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x98270))
    local UpdateAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x982E0))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x98300))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x98320))
    local SetAim = ffi.cast('void(__stdcall*)(int, const SAim*)', sampapi.GetAddress(0x98330))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x98300))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x98320))
    
    return {
        RefLocalPlayerCameraExtZoom = RefLocalPlayerCameraExtZoom,
        RefLocalPlayerAspectRatio = RefLocalPlayerAspectRatio,
        RefInternalCameraExtZoom = RefInternalCameraExtZoom,
        RefInternalAspectRatio = RefInternalAspectRatio,
        ArrayCameraExtZoom = ArrayCameraExtZoom,
        ArrayAspectRatio = ArrayAspectRatio,
        ArrayCameraMode = ArrayCameraMode,
        RefInternalCameraMode = RefInternalCameraMode,
        RefLocalPlayerAim = RefLocalPlayerAim,
        ArrayPlayerAim = ArrayPlayerAim,
        RefInternalAim = RefInternalAim,
        UpdateCameraExtZoomAndAspectRatio = UpdateCameraExtZoomAndAspectRatio,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraExtZoomAndAspectRatio = SetCameraExtZoomAndAspectRatio,
        GetAspectRatio = GetAspectRatio,
        GetCameraExtZoom = GetCameraExtZoom,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraMode = SetCameraMode,
        GetCameraMode = GetCameraMode,
        GetCameraMode = GetCameraMode,
        Initialize = Initialize,
        UpdateAim = UpdateAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
        SetAim = SetAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
    }
end

MODULES['v037r1.Animation'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Animation
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SAnimation SAnimation;
    #pragma pack(push, 1)
    struct SAnimation {
        union {
            struct {
                short unsigned int m_nId : 16;
                unsigned char m_nFramedelta : 8;
                unsigned char m_nLoopA : 1;
                unsigned char m_nLockX : 1;
                unsigned char m_nLockY : 1;
                unsigned char m_nLockF : 1;
                unsigned char m_nTime : 2;
            };
            int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAnimation', 0x4)
    
end

MODULES['v037r1.CActor'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CActor
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCActor SCActor;
    #pragma pack(push, 1)
    struct SCActor : SCEntity {
        struct CPed* m_pGamePed;
        GTAREF m_marker;
        GTAREF m_arrow;
        bool m_bNeedsToCreateMarker;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCActor', 0x56)
    
    local CActor_constructor = ffi.cast('void(__thiscall*)(SCActor*, int, SCVector, float)', 0x97C60)
    local function CActor_new(...)
        local obj = ffi.new('struct SCActor[1]')
        CActor_constructor(obj, ...)
        return obj
    end
    
    local SCActor_mt = {
        Destroy = ffi.cast('void(__thiscall*)(SCActor*)', sampapi.GetAddress(0x97DA0)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCActor*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0x97E00)),
        SetRotation = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x97F10)),
        SetHealth = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x97F70)),
        GetHealth = ffi.cast('float(__thiscall*)(SCActor*)', sampapi.GetAddress(0x97F50)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCActor*, bool)', sampapi.GetAddress(0x980A0)),
        SetArmour = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x97FD0)),
        GetArmour = ffi.cast('float(__thiscall*)(SCActor*)', sampapi.GetAddress(0x97FB0)),
        SetState = ffi.cast('void(__thiscall*)(SCActor*, int)', sampapi.GetAddress(0x98000)),
        GetState = ffi.cast('int(__thiscall*)(SCActor*)', sampapi.GetAddress(0x97FF0)),
        IsDead = ffi.cast('BOOL(__thiscall*)(SCActor*)', sampapi.GetAddress(0x98020)),
        SetStatus = ffi.cast('void(__thiscall*)(SCActor*, int)', sampapi.GetAddress(0x98060)),
        GetStatus = ffi.cast('int(__thiscall*)(SCActor*)', sampapi.GetAddress(0x98050)),
    }
    mt.set_handler('struct SCActor', '__index', SCActor_mt)
    
    return {
        new = CActor_new,
    }
end

MODULES['v037r1.CActorPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CActorPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CActor'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SActorInfo SActorInfo;
    #pragma pack(push, 1)
    struct SActorInfo {
        ID m_nId;
        int m_nModel;
        SCVector m_position;
        float m_fRotation;
        float m_fHealth;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    
    enum {
        MAX_ACTORS = 1000,
    };
    
    typedef struct SCActorPool SCActorPool;
    #pragma pack(push, 1)
    struct SCActorPool {
        int m_nLargestId;
        SCActor* m_pObject[1000];
        BOOL m_bNotEmpty[1000];
        struct CPed* m_pGameObject[1000];
        int pad_2ee4[1000];
        int pad_3e84[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SActorInfo', 0x1b)
    shared.validate_size('struct SCActorPool', 0x4e24)
    
    local CActorPool_constructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x16B0)
    local CActorPool_destructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x18D0)
    local function CActorPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCActorPool[1]'), CActorPool_destructor)
        CActorPool_constructor(obj, ...)
        return obj
    end
    
    local SCActorPool_mt = {
        Get = ffi.cast('SCActor * (__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1600)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1630)),
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCActorPool*)', sampapi.GetAddress(0x1650)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x16E0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCActorPool*, const SActorInfo*)', sampapi.GetAddress(0x18F0)),
        Find = ffi.cast('ID(__thiscall*)(SCActorPool*, struct CPed*)', sampapi.GetAddress(0x18A0)),
    }
    mt.set_handler('struct SCActorPool', '__index', SCActorPool_mt)
    
    return {
        new = CActorPool_new,
    }
end

MODULES['v037r1.CAudio'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CAudio
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        SOUND_OFF = 0,
    };
    
    typedef struct SCAudio SCAudio;
    #pragma pack(push, 1)
    struct SCAudio {
        BOOL m_bSoundLoaded;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudio', 0x4)
    
    local SCAudio_mt = {
        Play = ffi.cast('void(__thiscall*)(SCAudio*, int, SCVector)', sampapi.GetAddress(0x9D730)),
        StartRadio = ffi.cast('void(__thiscall*)(SCAudio*, unsigned char)', sampapi.GetAddress(0x9D860)),
        GetRadioVolume = ffi.cast('float(__thiscall*)(SCAudio*)', sampapi.GetAddress(0x9D8A0)),
    }
    mt.set_handler('struct SCAudio', '__index', SCAudio_mt)
end

MODULES['v037r1.CAudioStream'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CAudioStream
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        AUDIOSTREAM_MAX_STRING = 256,
    };
    
    typedef struct SCAudioStream SCAudioStream;
    #pragma pack(push, 1)
    struct SCAudioStream {
        bool m_bInitialized;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudioStream', 0x1)
    
    local function RefStream() return ffi.cast('int*', sampapi.GetAddress(0x11A60C))[0] end
    local function RefIsPlaying() return ffi.cast('bool*', sampapi.GetAddress(0x11A610))[0] end
    local function RefPosition() return ffi.cast('SCVector*', sampapi.GetAddress(0x11A614))[0] end
    local function RefIs3d() return ffi.cast('bool*', sampapi.GetAddress(0x11A620))[0] end
    local function ArrayIcyUrl() return ffi.cast('char* ', sampapi.GetAddress(0x11A508)) end
    local function ArrayInfo() return ffi.cast('char* ', sampapi.GetAddress(0x11A400)) end
    local function ArrayUrl() return ffi.cast('char* ', sampapi.GetAddress(0x11A2F8)) end
    local function RefNeedsToDestroy() return ffi.cast('bool*', sampapi.GetAddress(0xF03AA))[0] end
    local function RefRadius() return ffi.cast('float*', sampapi.GetAddress(0xF03AC))[0] end
    local function ArrayIcyName() return ffi.cast('char* ', sampapi.GetAddress(0x11A1F0)) end
    local ConstructInfo = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x62A00))
    local SyncProc = ffi.cast('void(__stdcall*)(int, int, int, void*)', sampapi.GetAddress(0x62B30))
    local Process = ffi.cast('void(__cdecl*)(void*)', sampapi.GetAddress(0x62B40))
    
    local SCAudioStream_mt = {
        Reset = ffi.cast('BOOL(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x628C0)),
        Stop = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, bool)', sampapi.GetAddress(0x629A0)),
        Play = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, const char*, SCVector, float, bool)', sampapi.GetAddress(0x62DA0)),
        ControlGameRadio = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x62EC0)),
        DrawInfo = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x62EF0)),
    }
    mt.set_handler('struct SCAudioStream', '__index', SCAudioStream_mt)
    
    local function RefAudioStream() return ffi.cast('SCAudioStream**', sampapi.GetAddress(0x21A0F0))[0] end
    
    return {
        RefStream = RefStream,
        RefIsPlaying = RefIsPlaying,
        RefPosition = RefPosition,
        RefIs3d = RefIs3d,
        ArrayIcyUrl = ArrayIcyUrl,
        ArrayInfo = ArrayInfo,
        ArrayUrl = ArrayUrl,
        RefNeedsToDestroy = RefNeedsToDestroy,
        RefRadius = RefRadius,
        ArrayIcyName = ArrayIcyName,
        ConstructInfo = ConstructInfo,
        SyncProc = SyncProc,
        Process = Process,
        RefAudioStream = RefAudioStream,
    }
end

MODULES['v037r1.CCamera'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CCamera
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCCamera SCCamera;
    #pragma pack(push, 1)
    struct SCCamera {
        SCEntity* m_pAttachedTo;
        SCMatrix* m_pMatrix;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCCamera', 0x8)
    
    local CCamera_constructor = ffi.cast('void(__thiscall*)(SCCamera*)', 0x9B5A0)
    local function CCamera_new(...)
        local obj = ffi.new('struct SCCamera[1]')
        CCamera_constructor(obj, ...)
        return obj
    end
    
    local SCCamera_mt = {
        Fade = ffi.cast('void(__thiscall*)(SCCamera*, bool)', sampapi.GetAddress(0x98DE0)),
        GetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix*)', sampapi.GetAddress(0x98E00)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix)', sampapi.GetAddress(0x98E80)),
        TakeControl = ffi.cast('void(__thiscall*)(SCCamera*, struct CEntity*, short, short)', sampapi.GetAddress(0x98F10)),
        SetMoveVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, unsigned int, bool)', sampapi.GetAddress(0x98F30)),
        SetTrackVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, unsigned int, bool)', sampapi.GetAddress(0x98FA0)),
        Attach = ffi.cast('void(__thiscall*)(SCCamera*, SCEntity*)', sampapi.GetAddress(0x99000)),
        SetToOwner = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x99050)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCCamera*, SCVector*)', sampapi.GetAddress(0x990A0)),
        Restore = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x991D0)),
        Set = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, SCVector)', sampapi.GetAddress(0x99120)),
        PointAt = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, int)', sampapi.GetAddress(0x99180)),
        Detach = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x990E0)),
    }
    mt.set_handler('struct SCCamera', '__index', SCCamera_mt)
    
    return {
        new = CCamera_new,
    }
end

MODULES['v037r1.CChat'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CChat
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r1.CFonts'
    
    shared.ffi.cdef[[
    enum SEntryType {
        ENTRY_TYPE_NONE = 0,
        ENTRY_TYPE_CHAT = 2,
        ENTRY_TYPE_INFO = 4,
        ENTRY_TYPE_DEBUG = 8,
    };
    typedef enum SEntryType SEntryType;
    
    enum SDisplayMode {
        DISPLAY_MODE_OFF = 0,
        DISPLAY_MODE_NOSHADOW = 1,
        DISPLAY_MODE_NORMAL = 2,
    };
    typedef enum SDisplayMode SDisplayMode;
    
    enum {
        MAX_MESSAGES = 100,
    };
    
    typedef struct SChatEntry SChatEntry;
    #pragma pack(push, 1)
    struct SChatEntry {
        int m_timestamp;
        char m_szPrefix[28];
        char m_szText[144];
        char unused[64];
        int m_nType;
        D3DCOLOR m_textColor;
        D3DCOLOR m_prefixColor;
    };
    #pragma pack(pop)
    
    typedef struct SCChat SCChat;
    #pragma pack(push, 1)
    struct SCChat {
        unsigned int m_nPageSize;
        char* m_szLastMessage;
        int m_nMode;
        bool m_bTimestamps;
        BOOL m_bDoesLogExist;
        char m_szLogPath[261];
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        struct CDXUTScrollBar* m_pScrollbar;
        D3DCOLOR m_textColor;
        D3DCOLOR m_infoColor;
        D3DCOLOR m_debugColor;
        long int m_nWindowBottom;
        SChatEntry m_entry[100];
        SCFonts* m_pFontRenderer;
        struct ID3DXSprite* m_pTextSprite;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bRenderToSurface;
        struct ID3DXRenderToSurface* m_pRenderToSurface;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        int pad_[2];
        BOOL m_bRedraw;
        long int m_nScrollbarPos;
        long int m_nCharHeight;
        long int m_nTimestampWidth;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SChatEntry', 0xfc)
    shared.validate_size('struct SCChat', 0x63ea)
    
    local function RefChat() return ffi.cast('SCChat**', sampapi.GetAddress(0x21A0E4))[0] end
    local CChat_constructor = ffi.cast('void(__thiscall*)(SCChat*, IDirect3DDevice9*, SCFonts*, const char*)', 0x647B0)
    local CChat_destructor = ffi.cast('void(__thiscall*)(SCChat*)', 0x63840)
    local function CChat_new(...)
        local obj = ffi.gc(ffi.new('struct SCChat[1]'), CChat_destructor)
        CChat_constructor(obj, ...)
        return obj
    end
    
    local SCChat_mt = {
        GetMode = ffi.cast('int(__thiscall*)(SCChat*)', sampapi.GetAddress(0x5D7A0)),
        SwitchMode = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x5D7B0)),
        RecalcFontSize = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x63550)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x635D0)),
        UpdateScrollbar = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x63630)),
        SetPageSize = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x636D0)),
        PageUp = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x63700)),
        PageDown = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x63760)),
        ScrollToBottom = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x637C0)),
        Scroll = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x637F0)),
        FilterOutInvalidChars = ffi.cast('void(__thiscall*)(SCChat*, char*)', sampapi.GetAddress(0x63850)),
        -- PushBack = ...
        RenderEntry = ffi.cast('void(__thiscall*)(SCChat*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x638A0)),
        Log = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*)', sampapi.GetAddress(0x63C00)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCChat*, CDXUTDialog*)', sampapi.GetAddress(0x63CD0)),
        Render = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x63D70)),
        AddEntry = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*, D3DCOLOR, D3DCOLOR)', sampapi.GetAddress(0x64010)),
        Draw = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x64230)),
        RenderToSurface = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x64300)),
        AddChatMessage = ffi.cast('void(__thiscall*)(SCChat*, const char*, D3DCOLOR, const char*)', sampapi.GetAddress(0x64450)),
        AddMessage = ffi.cast('void(__thiscall*)(SCChat*, D3DCOLOR, const char*)', sampapi.GetAddress(0x645A0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x64600)),
        -- Print = ...
    }
    mt.set_handler('struct SCChat', '__index', SCChat_mt)
    
    return {
        RefChat = RefChat,
        new = CChat_new,
    }
end

MODULES['v037r1.CChatBubble'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CChatBubble
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SPlayer SPlayer;
    #pragma pack(push, 1)
    struct SPlayer {
        BOOL m_bExists;
        char m_szText[256];
        int m_creationTick;
        int m_lifeSpan;
        D3DCOLOR m_color;
        float m_fDrawDistance;
        int m_nMaxLineLength;
    };
    #pragma pack(pop)
    
    typedef struct SCChatBubble SCChatBubble;
    #pragma pack(push, 1)
    struct SCChatBubble {
        SPlayer m_player[1004];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPlayer', 0x118)
    shared.validate_size('struct SCChatBubble', 0x44a20)
    
    local CChatBubble_constructor = ffi.cast('void(__thiscall*)(SCChatBubble*)', 0x63220)
    local function CChatBubble_new(...)
        local obj = ffi.new('struct SCChatBubble[1]')
        CChatBubble_constructor(obj, ...)
        return obj
    end
    
    local SCChatBubble_mt = {
        Add = ffi.cast('void(__thiscall*)(SCChatBubble*, ID, const char*, D3DCOLOR, float, int)', sampapi.GetAddress(0x63250)),
        Draw = ffi.cast('void(__thiscall*)(SCChatBubble*)', sampapi.GetAddress(0x63310)),
    }
    mt.set_handler('struct SCChatBubble', '__index', SCChatBubble_mt)
    
    local function RefChatBubble() return ffi.cast('SCChatBubble**', sampapi.GetAddress(0x21A0DC))[0] end
    
    return {
        new = CChatBubble_new,
        RefChatBubble = RefChatBubble,
    }
end

MODULES['v037r1.CConfig'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CConfig
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ENTRIES = 512,
        MAX_ENTRY_NAME = 40,
    };
    
    enum SValueType {
        VALUE_TYPE_NONE = 0,
        VALUE_TYPE_INT = 1,
        VALUE_TYPE_STRING = 2,
        VALUE_TYPE_FLOAT = 3,
    };
    typedef enum SValueType SValueType;
    
    typedef struct SConfigEntry SConfigEntry;
    #pragma pack(push, 1)
    struct SConfigEntry {
        char m_szName[41];
        BOOL m_bReadOnly;
        int m_nType;
        int m_nValue;
        float m_fValue;
        char* m_szValue;
    };
    #pragma pack(pop)
    
    typedef struct SCConfig SCConfig;
    #pragma pack(push, 1)
    struct SCConfig {
        SConfigEntry m_entry[512];
        BOOL m_bNotEmpty[512];
        char m_szFilename[261];
        int m_nFirstFree;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SConfigEntry', 0x3d)
    shared.validate_size('struct SCConfig', 0x8309)
    
    local CConfig_constructor = ffi.cast('void(__thiscall*)(SCConfig*, const char*)', 0x62820)
    local CConfig_destructor = ffi.cast('void(__thiscall*)(SCConfig*)', 0x62056)
    local function CConfig_new(...)
        local obj = ffi.gc(ffi.new('struct SCConfig[1]'), CConfig_destructor)
        CConfig_constructor(obj, ...)
        return obj
    end
    
    local SCConfig_mt = {
        FindFirstFree = ffi.cast('void(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x62080)),
        GetIndex = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x620D0)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x62170)),
        CreateEntry = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x62190)),
        GetIntValue = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x62250)),
        GetStringValue = ffi.cast('const char*(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x62280)),
        GetFloatValue = ffi.cast('float(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x622B0)),
        Free = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x622E0)),
        GetValueType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x62340)),
        GetEntry = ffi.cast('SConfigEntry * (__thiscall*)(SCConfig*, int)', sampapi.GetAddress(0x62370)),
        GetType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x623A0)),
        Save = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x62410)),
        WriteIntValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, int, BOOL)', sampapi.GetAddress(0x624C0)),
        WriteStringValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, const char*, BOOL)', sampapi.GetAddress(0x62520)),
        WriteFloatValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, float, BOOL)', sampapi.GetAddress(0x625C0)),
        Write = ffi.cast('void(__thiscall*)(SCConfig*, const char*, const char*)', sampapi.GetAddress(0x62620)),
        Load = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x626B0)),
    }
    mt.set_handler('struct SCConfig', '__index', SCConfig_mt)
    
    local function RefConfig() return ffi.cast('SCConfig**', sampapi.GetAddress(0x21A0E0))[0] end
    
    return {
        new = CConfig_new,
        RefConfig = RefConfig,
    }
end

MODULES['v037r1.CDeathWindow'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CDeathWindow
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum {
        MAX_DEATHMESSAGES = 5,
    };
    
    typedef struct SCDeathWindow SCDeathWindow;
    #pragma pack(push, 1)
    struct SCDeathWindow {
        BOOL m_bEnabled;
        struct {
            char m_szKiller[25];
            char m_szVictim[25];
            D3DCOLOR m_killerColor;
            D3DCOLOR m_victimColor;
            char m_nWeapon;
        } m_entry[5];
        int m_nLongestNickWidth;
        int m_position[2];
        struct ID3DXFont* m_pFont;
        struct ID3DXFont* m_pWeaponFont1;
        struct ID3DXFont* m_pWeaponFont2;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bAuxFontInited;
        struct ID3DXFont* m_pAuxFont1;
        struct ID3DXFont* m_pAuxFont2;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDeathWindow', 0x157)
    
    local CDeathWindow_constructor = ffi.cast('void(__thiscall*)(SCDeathWindow*, IDirect3DDevice9 * pDevice)', 0x669B0)
    local CDeathWindow_destructor = ffi.cast('void(__thiscall*)(SCDeathWindow*)', 0x65EA0)
    local function CDeathWindow_new(...)
        local obj = ffi.gc(ffi.new('struct SCDeathWindow[1]'), CDeathWindow_destructor)
        CDeathWindow_constructor(obj, ...)
        return obj
    end
    
    local SCDeathWindow_mt = {
        InitializeAuxFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x65F10)),
        PushBack = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x65F80)),
        DrawText = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR, int)', sampapi.GetAddress(0x65FA0)),
        DrawWeaponSprite = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x660A0)),
        GetWeaponSpriteRectSize = ffi.cast('void(__thiscall*)(SCDeathWindow*, void*)', sampapi.GetAddress(0x66130)),
        GetWeaponSpriteId = ffi.cast('const char*(__thiscall*)(SCDeathWindow*, char)', sampapi.GetAddress(0x661B0)),
        ResetFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x664B0)),
        Draw = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x66640)),
        AddEntry = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x66930)),
        AddMessage = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x66A10)),
    }
    mt.set_handler('struct SCDeathWindow', '__index', SCDeathWindow_mt)
    
    local function RefDeathWindow() return ffi.cast('SCDeathWindow**', sampapi.GetAddress(0x21A0EC))[0] end
    
    return {
        new = CDeathWindow_new,
        RefDeathWindow = RefDeathWindow,
    }
end

MODULES['v037r1.CDialog'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum SDialogType {
        DIALOG_MESSAGEBOX = 0,
        DIALOG_INPUT = 1,
        DIALOG_LIST = 2,
        DIALOG_PASSWORD = 3,
        DIALOG_TABLIST = 4,
        DIALOG_HEADERSLIST = 5,
    };
    typedef enum SDialogType SDialogType;
    
    typedef struct SCDialog SCDialog;
    #pragma pack(push, 1)
    struct SCDialog {
        struct IDirect3DDevice9* m_pDevice;
        long unsigned int m_position[2];
        long unsigned int m_size[2];
        long unsigned int m_buttonOffset[2];
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        struct CDXUTIMEEditBox* m_pEditbox;
        BOOL m_bIsActive;
        int m_nType;
        int m_nId;
        char* m_szText;
        int m_textSize[2];
        char m_szCaption[65];
        BOOL m_bServerside;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDialog', 0x85)
    
    local CDialog_constructor = ffi.cast('void(__thiscall*)(SCDialog*, IDirect3DDevice9*)', 0x6AE30)
    local function CDialog_new(...)
        local obj = ffi.new('struct SCDialog[1]')
        CDialog_constructor(obj, ...)
        return obj
    end
    
    local SCDialog_mt = {
        GetScreenRect = ffi.cast('void(__thiscall*)(SCDialog*, SCRect*)', sampapi.GetAddress(0x6B060)),
        GetTextScreenLength = ffi.cast('int(__thiscall*)(SCDialog*, const char*)', sampapi.GetAddress(0x6B0D0)),
        Hide = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6B210)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCDialog*, CDXUTDialog*)', sampapi.GetAddress(0x6B3D0)),
        Show = ffi.cast('void(__thiscall*)(SCDialog*, int, int, const char*, const char*, const char*, const char*, BOOL)', sampapi.GetAddress(0x6B9C0)),
        Close = ffi.cast('void(__thiscall*)(SCDialog*, char)', sampapi.GetAddress(0x6C040)),
        Draw = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6B240)),
        UpdateRects = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6AEB0)),
    }
    mt.set_handler('struct SCDialog', '__index', SCDialog_mt)
    
    local function RefDialog() return ffi.cast('SCDialog**', sampapi.GetAddress(0x21A0B8))[0] end
    
    return {
        new = CDialog_new,
        RefDialog = RefDialog,
    }
end

MODULES['v037r1.CEntity'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CEntity
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCEntity SCEntity;
    #pragma pack(push, 1)
    struct SCEntity {
        void **m_lpVtbl;
        char pad_4[60];
        struct CEntity* m_pGameEntity;
        GTAREF m_handle;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCEntity', 0x48)
    
    local CEntity_constructor = ffi.cast('void(__thiscall*)(SCEntity*)', 0x97C10)
    local function CEntity_new(...)
        local obj = ffi.new('struct SCEntity[1]')
        CEntity_constructor(obj, ...)
        return obj
    end
    
    local SCEntity_mt = {
        -- Add = ...
        -- Remove = ...
        GetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix*)', sampapi.GetAddress(0x9A150)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix)', sampapi.GetAddress(0x9A200)),
        GetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9A320)),
        SetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9A350)),
        GetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9A470)),
        SetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9A4A0)),
        ApplyTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A4D0)),
        GetDistanceFromCentreOfMassToBaseOfModel = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A4F0)),
        GetBoundCentre = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9A530)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCEntity*, int)', sampapi.GetAddress(0x9A590)),
        GetModelIndex = ffi.cast('int(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A670)),
        Teleport = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9A680)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A700)),
        GetDistanceToCamera = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A7D0)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9A8F0)),
        DoesExist = ffi.cast('int(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9AA10)),
        EnforceWorldBoundries = ffi.cast('int(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9AA60)),
        HasExceededWorldBoundries = ffi.cast('int(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9AC00)),
        GetEulerInverted = ffi.cast('void(__thiscall*)(SCEntity*, float*, float*, float*)', sampapi.GetAddress(0x9AF30)),
        IsIgnored = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9B320)),
        IsStationary = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9B420)),
        GetCollisionFlag = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9ACA0)),
        SetCollisionFlag = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9AC70)),
        GetRwObject = ffi.cast('struct RwObject * (__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9B0A0)),
        DeleteRwObject = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9B1F0)),
        UpdateRwFrame = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A2C0)),
        GetDistanceToLocalPlayerNoHeight = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9A830)),
        SetCollisionProcessed = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9ACC0)),
        ApplyTurnForce = ffi.cast('void(__thiscall*)(SCEntity*, SCVector, SCVector)', sampapi.GetAddress(0x9B010)),
        SetFromEuler = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9AE30)),
        SetClumpAlpha = ffi.cast('void(__thiscall*)(SCEntity*, int)', sampapi.GetAddress(0x9ADD0)),
    }
    mt.set_handler('struct SCEntity', '__index', SCEntity_mt)
    
    return {
        new = CEntity_new,
    }
end

MODULES['v037r1.CFonts'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CFonts
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    typedef struct SCFont SCFont;
    struct SCFont;
    
    typedef struct SCFonts SCFonts;
    #pragma pack(push, 1)
    struct SCFonts {
        SCFont* m_pFont;
        SCFont* m_pLittleFont;
        SCFont* m_pShadow;
        SCFont* m_pLittleShadow;
        SCFont* m_pLicensePlateFont;
        struct ID3DXSprite* m_pDefaultSprite;
        struct IDirect3DDevice9* m_pDevice;
        char* m_szTempBuffer;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFonts', 0x20)
    
    local CFonts_constructor = ffi.cast('void(__thiscall*)(SCFonts*, IDirect3DDevice9*)', 0x67410)
    local CFonts_destructor = ffi.cast('void(__thiscall*)(SCFonts*)', 0x66A20)
    local function CFonts_new(...)
        local obj = ffi.gc(ffi.new('struct SCFonts[1]'), CFonts_destructor)
        CFonts_constructor(obj, ...)
        return obj
    end
    
    local SCFonts_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x66AA0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x66AE0)),
        GetTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, unsigned long)', sampapi.GetAddress(0x66B20)),
        GetLittleTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, unsigned long)', sampapi.GetAddress(0x66BD0)),
        DrawText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, D3DCOLOR, BOOL)', sampapi.GetAddress(0x66C80)),
        DrawLittleText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, int, D3DCOLOR, BOOL)', sampapi.GetAddress(0x66E00)),
        DrawLicensePlateText = ffi.cast('void(__thiscall*)(SCFonts*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x66F70)),
        Reset = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x67200)),
    }
    mt.set_handler('struct SCFonts', '__index', SCFonts_mt)
    
    local function RefFontRenderer() return ffi.cast('SCFonts**', sampapi.GetAddress(0x21A0FC))[0] end
    
    return {
        new = CFonts_new,
        RefFontRenderer = RefFontRenderer,
    }
end

MODULES['v037r1.CGame'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CPed'
    shared.require 'v037r1.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CCamera'
    shared.require 'v037r1.CAudio'
    shared.require 'v037r1.AimStuff'
    
    shared.ffi.cdef[[
    enum SCursorMode {
        CURSOR_NONE = 0,
        CURSOR_LOCKKEYS_NOCURSOR = 1,
        CURSOR_LOCKCAMANDCONTROL = 2,
        CURSOR_LOCKCAM = 3,
        CURSOR_LOCKCAM_NOCURSOR = 4,
    };
    typedef enum SCursorMode SCursorMode;
    
    typedef struct SCGame SCGame;
    #pragma pack(push, 1)
    struct SCGame {
        SCAudio* m_pAudio;
        SCCamera* m_pCamera;
        SCPed* m_pPlayerPed;
        struct {
            SCVector m_position;
            SCVector m_size;
            BOOL m_bEnabled;
            GTAREF m_handle;
        } m_checkpoint;
        struct {
            SCVector m_currentPosition;
            SCVector m_nextPosition;
            float m_fSize;
            char m_nType;
            BOOL m_bEnabled;
            GTAREF m_marker;
            GTAREF m_handle;
        } m_racingCheckpoint;
        int m_nCursorMode;
        unsigned int m_nInputEnableWaitFrames;
        BOOL m_bClockEnabled;
        int field_61;
        BOOL m_bHeadMove;
        int m_nFrameLimiter;
        char field_6d;
        bool m_aKeepLoadedVehicleModels[212];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCGame', 0x142)
    
    local AimStuff = {}
    
    local function RefGame() return ffi.cast('SCGame**', sampapi.GetAddress(0x21A10C))[0] end
    local CGame_constructor = ffi.cast('void(__thiscall*)(SCGame*)', 0x9B5C0)
    local function CGame_new(...)
        local obj = ffi.new('struct SCGame[1]')
        CGame_constructor(obj, ...)
        return obj
    end
    
    local function RefGameTextMessage() return ffi.cast('char**', sampapi.GetAddress(0x13BEFC))[0] end
    local function ArrayUsedPlayerSlots() return ffi.cast('BOOL* ', sampapi.GetAddress(0x13BF08)) end
    
    local SCGame_mt = {
        GetPlayerPed = ffi.cast('SCPed * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x1010)),
        FindGroundZ = ffi.cast('float(__thiscall*)(SCGame*, SCVector)', sampapi.GetAddress(0x9BA40)),
        SetCursorMode = ffi.cast('void(__thiscall*)(SCGame*, int, BOOL)', sampapi.GetAddress(0x9BD30)),
        InitGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BED0)),
        StartGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BF20)),
        IsMenuVisible = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BF60)),
        IsStarted = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BF70)),
        RequestModel = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0x9BF80)),
        LoadRequestedModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BFA0)),
        IsModelAvailable = ffi.cast('int(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0x9BFB0)),
        ReleaseModel = ffi.cast('void(__thiscall*)(SCGame*, int, bool)', sampapi.GetAddress(0x9BFD0)),
        SetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char, char)', sampapi.GetAddress(0x9C0A0)),
        GetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char*, char*)', sampapi.GetAddress(0x9C0D0)),
        LetTimeGo = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0x9C0F0)),
        SetWorldWeather = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0x9C130)),
        SetFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0x9C190)),
        SetMaxStats = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C1C0)),
        DisableTrainTraffic = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C1F0)),
        RefreshRenderer = ffi.cast('void(__thiscall*)(SCGame*, float, float)', sampapi.GetAddress(0x9C200)),
        RequestAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9C230)),
        IsAnimationLoaded = ffi.cast('int(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9C250)),
        ReleaseAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9C270)),
        DisplayGameText = ffi.cast('void(__thiscall*)(SCGame*, const char*, int, int)', sampapi.GetAddress(0x9C2C0)),
        DeleteRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C310)),
        CreateMarker = ffi.cast('unsigned long(__thiscall*)(SCGame*, int, SCVector, D3DCOLOR, int)', sampapi.GetAddress(0x9C340)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCGame*, GTAREF)', sampapi.GetAddress(0x9C470)),
        GetCurrentInterior = ffi.cast('char(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C490)),
        UpdateFarClippingPlane = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C4B0)),
        IncreasePlayerMoney = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0x9C520)),
        GetPlayerMoney = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C540)),
        GetWeaponName = ffi.cast('const char*(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0x9C550)),
        CreatePickup = ffi.cast('void(__thiscall*)(SCGame*, int, int, SCVector, GTAREF*)', sampapi.GetAddress(0x9C7A0)),
        CreateWeaponPickup = ffi.cast('unsigned long(__thiscall*)(SCGame*, int, int, SCVector)', sampapi.GetAddress(0x9C870)),
        GetDevice = ffi.cast('IDirect3DDevice9 * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C910)),
        Restart = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9C950)),
        GetWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0x9C980)),
        SetWorldGravity = ffi.cast('void(__thiscall*)(SCGame*, float)', sampapi.GetAddress(0x9C9A0)),
        SetWantedLevel = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0x9C9C0)),
        SetNumberOfIntroTextLinesThisFrame = ffi.cast('void(__thiscall*)(SCGame*, unsigned short)', sampapi.GetAddress(0x9C9D0)),
        DrawGangZone = ffi.cast('void(__thiscall*)(SCGame*, float*, D3DCOLOR)', sampapi.GetAddress(0x9C9E0)),
        EnableZoneDisplaying = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0x9CAC0)),
        EnableStuntBonus = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0x9CAE0)),
        LoadScene = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9CB50)),
        GetUsedMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9CB70)),
        GetStreamingMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9CB80)),
        SetRequiredVehicleModels = ffi.cast('void(__thiscall*)(SCGame*, unsigned char*)', sampapi.GetAddress(0x9CBB0)),
        GetTimer = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9CCD0)),
        LoadAnimationsAndModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9CE00)),
        LoadCollisionFile = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9D0E0)),
        LoadCullZone = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0x9D100)),
        UsingGamepad = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D120)),
        DisableAutoAiming = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D130)),
        EnableHUD = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0x9D310)),
        SetCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, SCVector*, SCVector*)', sampapi.GetAddress(0x9D340)),
        CreateRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D400)),
        ProcessCheckpoints = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D480)),
        ResetMoney = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D620)),
        SetRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, int, SCVector*, SCVector*, float)', sampapi.GetAddress(0x9D660)),
        EnableRadar = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0x9C2A0)),
        GetWindowHandle = ffi.cast('void*(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D00)),
        GetAudio = ffi.cast('SCAudio * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D10)),
        GetCamera = ffi.cast('SCCamera * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D20)),
        DoesHeadMoves = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D30)),
        EnableClock = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0x9CA00)),
        Sleep = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0x9B6D0)),
        CreatePed = ffi.cast('SCPed * (__thiscall*)(SCGame*, int, SCVector, float, int, int)', sampapi.GetAddress(0x9B750)),
        RemovePed = ffi.cast('BOOL(__thiscall*)(SCGame*, SCPed*)', sampapi.GetAddress(0x9B850)),
        CreateVehicle = ffi.cast('SCVehicle * (__thiscall*)(SCGame*, int, SCVector, float, int)', sampapi.GetAddress(0x9B890)),
        CreateObject = ffi.cast('SCObject * (__thiscall*)(SCGame*, int, SCVector, SCVector, float)', sampapi.GetAddress(0x9B970)),
        ProcessInputEnabling = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9BC10)),
        ProcessFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9D170)),
    }
    mt.set_handler('struct SCGame', '__index', SCGame_mt)
    
    return {
        AimStuff = AimStuff,
        RefGame = RefGame,
        new = CGame_new,
        RefGameTextMessage = RefGameTextMessage,
        ArrayUsedPlayerSlots = ArrayUsedPlayerSlots,
    }
end

MODULES['v037r1.CGangZonePool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CGangZonePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SGangZone SGangZone;
    #pragma pack(push, 1)
    struct SGangZone {
        struct {
            float left;
            float bottom;
            float right;
            float top;
        } m_rect;
        D3DCOLOR m_color;
        D3DCOLOR m_altColor;
    };
    #pragma pack(pop)
    
    enum {
        MAX_GANGZONES = 1024,
    };
    
    typedef struct SCGangZonePool SCGangZonePool;
    #pragma pack(push, 1)
    struct SCGangZonePool {
        SGangZone* m_pObject[1024];
        BOOL m_bNotEmpty[1024];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SGangZone', 0x18)
    shared.validate_size('struct SCGangZonePool', 0x2000)
    
    local CGangZonePool_constructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2110)
    local CGangZonePool_destructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2140)
    local function CGangZonePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCGangZonePool[1]'), CGangZonePool_destructor)
        CGangZonePool_constructor(obj, ...)
        return obj
    end
    
    local SCGangZonePool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, float, float, float, float, D3DCOLOR)', sampapi.GetAddress(0x2170)),
        StartFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, D3DCOLOR)', sampapi.GetAddress(0x21F0)),
        StopFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2210)),
        Delete = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2230)),
        Draw = ffi.cast('void(__thiscall*)(SCGangZonePool*)', sampapi.GetAddress(0x2260)),
    }
    mt.set_handler('struct SCGangZonePool', '__index', SCGangZonePool_mt)
    
    return {
        new = CGangZonePool_new,
    }
end

MODULES['v037r1.CHelpDialog'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CHelpDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCHelpDialog SCHelpDialog;
    #pragma pack(push, 1)
    struct SCHelpDialog {
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCHelpDialog', 0x4)
    
    local CHelpDialog_constructor = ffi.cast('void(__thiscall*)(SCHelpDialog*, IDirect3DDevice9*)', 0x67440)
    local function CHelpDialog_new(...)
        local obj = ffi.new('struct SCHelpDialog[1]')
        CHelpDialog_constructor(obj, ...)
        return obj
    end
    
    local SCHelpDialog_mt = {
        Show = ffi.cast('void(__thiscall*)(SCHelpDialog*)', sampapi.GetAddress(0x67450)),
    }
    mt.set_handler('struct SCHelpDialog', '__index', SCHelpDialog_mt)
    
    local function RefHelpDialog() return ffi.cast('SCHelpDialog**', sampapi.GetAddress(0x21A0D8))[0] end
    
    return {
        new = CHelpDialog_new,
        RefHelpDialog = RefHelpDialog,
    }
end

MODULES['v037r1.CHttpClient'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CHttpClient
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        RECEIVE_BUFFER_SIZE = 4096,
    };
    
    enum SRequestType {
        GET = 1,
        POST = 2,
        HEAD = 3,
    };
    typedef enum SRequestType SRequestType;
    
    typedef struct SRequest SRequest;
    #pragma pack(push, 1)
    struct SRequest {
        short unsigned int m_nPort;
        int m_nType;
        char* m_szHost;
        char* m_szFile;
        char* m_szData;
        char* m_szReferer;
    };
    #pragma pack(pop)
    
    enum SContentType {
        CONTENT_UNKNOWN = 0,
        CONTENT_TEXT = 1,
        CONTENT_HTML = 2,
    };
    typedef enum SContentType SContentType;
    
    typedef struct SResponse SResponse;
    #pragma pack(push, 1)
    struct SResponse {
        char* m_szHeader;
        char* m_szResponse;
        unsigned int m_nHeaderLen;
        unsigned int m_nResponseLen;
        unsigned int m_nResponseCode;
        unsigned int m_nContentType;
    };
    #pragma pack(pop)
    
    enum SErrorCode {
        ERROR_SUCCESS = 0,
        ERROR_BAD_HOST = 1,
        ERROR_NO_SOCKET = 2,
        ERROR_CANNOT_CONNECT = 3,
        ERROR_CANNOT_WRITE = 4,
        ERROR_TOO_BIG_CONTENT = 5,
        ERROR_INCORRECT_RESPONSE = 6,
    };
    typedef enum SErrorCode SErrorCode;
    
    typedef struct SCHttpClient SCHttpClient;
    #pragma pack(push, 1)
    struct SCHttpClient {
        int m_nSocket;
        SRequest m_request;
        SResponse m_response;
        SErrorCode m_error;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SRequest', 0x16)
    shared.validate_size('struct SResponse', 0x18)
    shared.validate_size('struct SCHttpClient', 0x36)
    
    local CHttpClient_constructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x22D0)
    local CHttpClient_destructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x2330)
    local function CHttpClient_new(...)
        local obj = ffi.gc(ffi.new('struct SCHttpClient[1]'), CHttpClient_destructor)
        CHttpClient_constructor(obj, ...)
        return obj
    end
    
    local SCHttpClient_mt = {
        GetHeaderValue = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, char*, int)', sampapi.GetAddress(0x23A0)),
        InitializeRequest = ffi.cast('void(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x24A0)),
        HandleEntity = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2670)),
        Connect = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, int)', sampapi.GetAddress(0x2990)),
        Process = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2A50)),
        Disconnect = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2430)),
        ProcessUrl = ffi.cast('SErrorCode(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x2C30)),
        Send = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*)', sampapi.GetAddress(0x2440)),
        Receive = ffi.cast('int(__thiscall*)(SCHttpClient*, char*, int)', sampapi.GetAddress(0x2480)),
    }
    mt.set_handler('struct SCHttpClient', '__index', SCHttpClient_mt)
    
    return {
        new = CHttpClient_new,
    }
end

MODULES['v037r1.CInput'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CInput
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r1.Commands'
    
    shared.ffi.cdef[[
    enum {
        MAX_CLIENT_CMDS = 144,
        MAX_CMD_LENGTH = 32,
    };
    
    typedef struct SCInput SCInput;
    #pragma pack(push, 1)
    struct SCInput {
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        CMDPROC m_commandProc[144];
        char m_szCommandName[144][33];
        int m_nCommandCount;
        BOOL m_bEnabled;
        char m_szInput[129];
        char m_szRecallBufffer[10][129];
        char m_szCurrentBuffer[129];
        int m_nCurrentRecall;
        int m_nTotalRecall;
        CMDPROC m_pDefaultCommand;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCInput', 0x1afc)
    
    local Commands = {}
    
    Commands.Debug = {}
    
    local function RefInputBox() return ffi.cast('SCInput**', sampapi.GetAddress(0x21A0E8))[0] end
    local CInput_constructor = ffi.cast('void(__thiscall*)(SCInput*, IDirect3DDevice9*)', 0x65730)
    local function CInput_new(...)
        local obj = ffi.new('struct SCInput[1]')
        CInput_constructor(obj, ...)
        return obj
    end
    
    local SCInput_mt = {
        GetRect = ffi.cast('void(__thiscall*)(SCInput*, SCRect*)', sampapi.GetAddress(0x657A0)),
        Open = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x657E0)),
        Close = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x658E0)),
        AddRecall = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x65930)),
        RecallUp = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x65990)),
        RecallDown = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x65A00)),
        EnableCursor = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x65A50)),
        GetCommandHandler = ffi.cast('CMDPROC(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x65A70)),
        SetDefaultCommand = ffi.cast('void(__thiscall*)(SCInput*, CMDPROC)', sampapi.GetAddress(0x65AC0)),
        AddCommand = ffi.cast('void(__thiscall*)(SCInput*, const char*, CMDPROC)', sampapi.GetAddress(0x65AD0)),
        MsgProc = ffi.cast('int(__thiscall*)(SCInput*, int, int, int)', sampapi.GetAddress(0x65B30)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCInput*, CDXUTDialog*)', sampapi.GetAddress(0x65BA0)),
        Send = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x65C60)),
        ProcessInput = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x65D30)),
    }
    mt.set_handler('struct SCInput', '__index', SCInput_mt)
    
    return {
        Commands = Commands,
        RefInputBox = RefInputBox,
        new = CInput_new,
    }
end

MODULES['v037r1.CLabel'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CLabel
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCLabel SCLabel;
    #pragma pack(push, 1)
    struct SCLabel {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLabel', 0x8)
    
    local CLabel_constructor = ffi.cast('void(__thiscall*)(SCLabel*, IDirect3DDevice9*)', 0x674D0)
    local CLabel_destructor = ffi.cast('void(__thiscall*)(SCLabel*)', 0x674F0)
    local function CLabel_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabel[1]'), CLabel_destructor)
        CLabel_constructor(obj, ...)
        return obj
    end
    
    local SCLabel_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x67510)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x67520)),
        HasNoObstacles = ffi.cast('BOOL(__thiscall*)(SCLabel*, SCVector)', sampapi.GetAddress(0x67530)),
        Begin = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x67590)),
        End = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x675A0)),
        Draw = ffi.cast('void(__thiscall*)(SCLabel*, SCVector*, const char*, D3DCOLOR, bool, bool)', sampapi.GetAddress(0x675B0)),
    }
    mt.set_handler('struct SCLabel', '__index', SCLabel_mt)
    
    local function RefLabel() return ffi.cast('SCLabel**', sampapi.GetAddress(0x21A0C0))[0] end
    
    return {
        new = CLabel_new,
        RefLabel = RefLabel,
    }
end

MODULES['v037r1.CLabelPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CLabelPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STextLabel STextLabel;
    #pragma pack(push, 1)
    struct STextLabel {
        char* m_pText;
        D3DCOLOR m_color;
        SCVector m_position;
        float m_fDrawDistance;
        bool m_bBehindWalls;
        ID m_nAttachedToPlayer;
        ID m_nAttachedToVehicle;
    };
    #pragma pack(pop)
    
    enum {
        MAX_TEXT_LABELS = 2048,
    };
    
    typedef struct SCLabelPool SCLabelPool;
    #pragma pack(push, 1)
    struct SCLabelPool {
        STextLabel m_object[2048];
        BOOL m_bNotEmpty[2048];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STextLabel', 0x1d)
    shared.validate_size('struct SCLabelPool', 0x10800)
    
    local CLabelPool_constructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x1180)
    local CLabelPool_destructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x15D0)
    local function CLabelPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabelPool[1]'), CLabelPool_destructor)
        CLabelPool_constructor(obj, ...)
        return obj
    end
    
    local SCLabelPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCLabelPool*, ID, const char*, D3DCOLOR, SCVector, float, bool, ID, ID)', sampapi.GetAddress(0x11C0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCLabelPool*, ID)', sampapi.GetAddress(0x12D0)),
        Draw = ffi.cast('void(__thiscall*)(SCLabelPool*)', sampapi.GetAddress(0x1340)),
    }
    mt.set_handler('struct SCLabelPool', '__index', SCLabelPool_mt)
    
    return {
        new = CLabelPool_new,
    }
end

MODULES['v037r1.CLicensePlate'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CLicensePlate
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        DEFAULT_PLATE_TEXT_COLOR = -297515920,
        DEFAULT_PLATE_BG_COLOR = -4278616,
    };
    
    typedef struct SCLicensePlate SCLicensePlate;
    #pragma pack(push, 1)
    struct SCLicensePlate {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXRenderToSurface* m_pRenderer;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        struct IDirect3DTexture9* m_pDefaultPlate;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLicensePlate', 0x24)
    
    local CLicensePlate_constructor = ffi.cast('void(__thiscall*)(SCLicensePlate*, IDirect3DDevice9*)', 0x692D0)
    local CLicensePlate_destructor = ffi.cast('void(__thiscall*)(SCLicensePlate*)', 0x69300)
    local function CLicensePlate_new(...)
        local obj = ffi.gc(ffi.new('struct SCLicensePlate[1]'), CLicensePlate_destructor)
        CLicensePlate_constructor(obj, ...)
        return obj
    end
    
    local SCLicensePlate_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x690D0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x69120)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCLicensePlate*, const char*)', sampapi.GetAddress(0x691A0)),
    }
    mt.set_handler('struct SCLicensePlate', '__index', SCLicensePlate_mt)
    
    local function RefLicensePlateManager() return ffi.cast('SCLicensePlate**', sampapi.GetAddress(0x21A100))[0] end
    
    return {
        new = CLicensePlate_new,
        RefLicensePlateManager = RefLicensePlateManager,
    }
end

MODULES['v037r1.CLocalPlayer'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CLocalPlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    enum SSpectatingMode {
        SPECTATING_MODE_VEHICLE = 3,
        SPECTATING_MODE_PLAYER = 4,
        SPECTATING_MODE_FIXED = 15,
        SPECTATING_MODE_SIDE = 14,
    };
    typedef enum SSpectatingMode SSpectatingMode;
    
    enum SSpectatingType {
        SPEC_TYPE_NONE = 0,
        SPEC_TYPE_PLAYER = 1,
        SPEC_TYPE_VEHICLE = 2,
    };
    typedef enum SSpectatingType SSpectatingType;
    
    enum SSurfingMode {
        SURF_MODE_NONE = 0,
        SURF_MODE_UNFIXED = 1,
        SURF_MODE_FIXED = 2,
    };
    typedef enum SSurfingMode SSurfingMode;
    
    typedef struct SSpawnInfo SSpawnInfo;
    #pragma pack(push, 1)
    struct SSpawnInfo {
        NUMBER m_nTeam;
        int m_nSkin;
        char field_c;
        SCVector m_position;
        float m_fRotation;
        int m_aWeapon[3];
        int m_aAmmo[3];
    };
    #pragma pack(pop)
    
    typedef struct SCameraTarget SCameraTarget;
    #pragma pack(push, 1)
    struct SCameraTarget {
        ID m_nObject;
        ID m_nVehicle;
        ID m_nPlayer;
        ID m_nActor;
    };
    #pragma pack(pop)
    
    typedef struct SCLocalPlayer SCLocalPlayer;
    #pragma pack(push, 1)
    struct SCLocalPlayer {
        SCPed* m_pPed;
        SAnimation m_animation;
        int field_8;
        BOOL m_bIsActive;
        BOOL m_bIsWasted;
        ID m_nCurrentVehicle;
        ID m_nLastVehicle;
        SOnfootData m_onfootData;
        SPassengerData m_passengerData;
        STrailerData m_trailerData;
        SIncarData m_incarData;
        SAimData m_aimData;
        SSpawnInfo m_spawnInfo;
        BOOL m_bHasSpawnInfo;
        BOOL m_bClearedToSpawn;
        TICK m_lastSelectionTick;
        TICK m_initialSelectionTick;
        BOOL m_bDoesSpectating;
        NUMBER m_nTeam;
        short int field_14b;
        TICK m_lastUpdate;
        TICK m_lastSpecUpdate;
        TICK m_lastAimUpdate;
        TICK m_lastStatsUpdate;
        TICK m_lastWeaponsUpdate;
        struct {
            ID m_nAimedPlayer;
            ID m_nAimedActor;
            NUMBER m_nCurrentWeapon;
            NUMBER m_aLastWeapon[13];
            int m_aLastWeaponAmmo[13];
        } m_weaponsData;
        BOOL m_bPassengerDriveBy;
        char m_nCurrentInterior;
        BOOL m_bInRCMode;
        SCameraTarget m_cameraTarget;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        TICK m_lastHeadUpdate;
        TICK m_lastAnyUpdate;
        char m_szName[256];
        struct {
            BOOL m_bIsActive;
            SCVector m_position;
            int field_10;
            ID m_nEntityId;
            TICK m_lastUpdate;
            union {
                SCVehicle* m_pVehicle;
                SCObject* m_pObject;
            };
            BOOL m_bStuck;
            int m_nMode;
        } m_surfing;
        struct {
            BOOL m_bEnableAfterDeath;
            int m_nSelected;
            BOOL m_bWaitingForSpawnRequestReply;
            BOOL m_bIsActive;
        } m_classSelection;
        TICK m_zoneDisplayingEnd;
        struct {
            char m_nMode;
            char m_nType;
            int m_nObject;
            BOOL m_bProcessed;
        } m_spectating;
        struct {
            ID m_nVehicleUpdating;
            int m_nBumper;
            int m_nDoor;
            char m_bLight;
            char m_bWheel;
        } m_damage;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SSpawnInfo', 0x2e)
    shared.validate_size('struct SCameraTarget', 0x8)
    shared.validate_size('struct SCLocalPlayer', 0x324)
    
    local AimStuff = {}
    
    local CLocalPlayer_constructor = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', 0x4A50)
    local function CLocalPlayer_new(...)
        local obj = ffi.new('struct SCLocalPlayer[1]')
        CLocalPlayer_constructor(obj, ...)
        return obj
    end
    
    local function RefTimeElapsedFromFPressed() return ffi.cast('unsigned long*', sampapi.GetAddress(0xEC0A4))[0] end
    local function RefIncarSendrate() return ffi.cast('int*', sampapi.GetAddress(0xEC0AC))[0] end
    local function RefOnfootSendrate() return ffi.cast('int*', sampapi.GetAddress(0xEC0A8))[0] end
    local function RefFiringSendrate() return ffi.cast('int*', sampapi.GetAddress(0xEC0B0))[0] end
    local function RefSendMultiplier() return ffi.cast('int*', sampapi.GetAddress(0xEC0B4))[0] end
    local function RefDrawCameraTargetLabel() return ffi.cast('bool*', sampapi.GetAddress(0x104908))[0] end
    local SendSpawnRequest = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x3A20))
    
    local SCLocalPlayer_mt = {
        GetPed = ffi.cast('SCPed * (__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2D60)),
        ResetData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2E80)),
        ProcessHead = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2F80)),
        SetSpecialAction = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x30C0)),
        GetSpecialAction = ffi.cast('char(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3340)),
        UpdateSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3460)),
        SetSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*, SCVehicle*, BOOL)', sampapi.GetAddress(0x35E0)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3600)),
        EndSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0xB630)),
        NeedsToUpdate = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, const void*, const void*, unsigned int)', sampapi.GetAddress(0x3920)),
        GetIncarSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3970)),
        GetOnfootSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x39B0)),
        GetUnoccupiedSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x39F0)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const SSpawnInfo*)', sampapi.GetAddress(0x3AA0)),
        Spawn = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3AD0)),
        SetColor = ffi.cast('void(__thiscall*)(SCLocalPlayer*, D3DCOLOR)', sampapi.GetAddress(0x3D40)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3D70)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3D90)),
        ProcessOnfootWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3DC0)),
        ProcessIncarWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3E20)),
        RequestSpawn = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3EC0)),
        PrepareForClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3EE0)),
        PrepareForClassSelection_Outcome = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x3F30)),
        EnableSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x4000)),
        SpectateForVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x4060)),
        SpectateForPlayer = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x40B0)),
        NeedsToSendOnfootData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4120)),
        NeedsToSendIncarData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4150)),
        DefineCameraTarget = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, SCameraTarget*)', sampapi.GetAddress(0x4260)),
        -- UpdateCameraTarget = ...
        DrawCameraTargetLabel = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4670)),
        SendUnoccupiedData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID, int)', sampapi.GetAddress(0x4B30)),
        SendOnfootData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4D10)),
        SendAimData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4FF0)),
        SendTrailerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x51B0)),
        SendPassengerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5380)),
        WastedNotification = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x55E0)),
        RequestClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x56A0)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x5740)),
        Chat = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const char*)', sampapi.GetAddress(0x57F0)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, BOOL)', sampapi.GetAddress(0x58C0)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x59E0)),
        SendStats = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5AF0)),
        UpdateVehicleDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x5BD0)),
        NextClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5DE0)),
        PrevClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5E70)),
        ProcessClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5EF0)),
        UpdateWeapons = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6080)),
        ProcessSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6310)),
        SendTakeDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x6660)),
        SendGiveDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x6770)),
        ProcessUnoccupiedSync = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, ID, SCVehicle*)', sampapi.GetAddress(0x6BC0)),
        EnterVehicleAsPassenger = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6D90)),
        SendIncarData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6E30)),
        Process = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x7280)),
    }
    mt.set_handler('struct SCLocalPlayer', '__index', SCLocalPlayer_mt)
    
    local Synchronization = {}
    
    return {
        AimStuff = AimStuff,
        new = CLocalPlayer_new,
        RefTimeElapsedFromFPressed = RefTimeElapsedFromFPressed,
        RefIncarSendrate = RefIncarSendrate,
        RefOnfootSendrate = RefOnfootSendrate,
        RefFiringSendrate = RefFiringSendrate,
        RefSendMultiplier = RefSendMultiplier,
        RefDrawCameraTargetLabel = RefDrawCameraTargetLabel,
        SendSpawnRequest = SendSpawnRequest,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.CMenu'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CMenu
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENU_ITEMS = 12,
        MAX_COLUMNS = 2,
        MAX_MENU_LINE = 32,
    };
    
    typedef struct SInteraction SInteraction;
    #pragma pack(push, 1)
    struct SInteraction {
        BOOL m_bMenu;
        BOOL m_bRow[12];
        BOOL m_bPadding[3];
    };
    #pragma pack(pop)
    
    typedef struct SCMenu SCMenu;
    #pragma pack(push, 1)
    struct SCMenu {
        unsigned char m_nId;
        char m_szTitle[32];
        char m_szItems[12][2][32];
        char m_szHeader[2][32];
        float m_fPosX;
        float m_fPosY;
        float m_fFirstColumnWidth;
        float m_fSecondColumnWidth;
        unsigned char m_nColumns;
        SInteraction m_interaction;
        unsigned char m_nColumnCount[2];
        GTAREF m_panel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SInteraction', 0x40)
    shared.validate_size('struct SCMenu', 0x3b8)
    
    local CMenu_constructor = ffi.cast('void(__thiscall*)(SCMenu*, const char*, float, float, float, float, const SInteraction*)', 0xA23C0)
    local function CMenu_new(...)
        local obj = ffi.new('struct SCMenu[1]')
        CMenu_constructor(obj, ...)
        return obj
    end
    
    local SCMenu_mt = {
        AddItem = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, NUMBER, const char*)', sampapi.GetAddress(0xA2460)),
        SetColumnTitle = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, const char*)', sampapi.GetAddress(0xA2490)),
        Hide = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA24C0)),
        GetItem = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA24E0)),
        GetTitle = ffi.cast('char*(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA2500)),
        MS = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA2530)),
        GetActiveRow = ffi.cast('char(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA2560)),
        Show = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA2590)),
    }
    mt.set_handler('struct SCMenu', '__index', SCMenu_mt)
    
    return {
        new = CMenu_new,
    }
end

MODULES['v037r1.CMenuPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CMenuPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CMenu'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENUS = 128,
    };
    
    typedef struct SCMenuPool SCMenuPool;
    #pragma pack(push, 1)
    struct SCMenuPool {
        SCMenu* m_pObject[128];
        BOOL m_bNotEmpty[128];
        unsigned char m_nCurrent;
        bool m_bCanceled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCMenuPool', 0x402)
    
    local CMenuPool_constructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x7AB0)
    local CMenuPool_destructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x7E20)
    local function CMenuPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCMenuPool[1]'), CMenuPool_destructor)
        CMenuPool_constructor(obj, ...)
        return obj
    end
    
    local SCMenuPool_mt = {
        Create = ffi.cast('SCMenu * (__thiscall*)(SCMenuPool*, NUMBER, const char*, float, float, char, float, float, const SInteraction*)', sampapi.GetAddress(0x7B00)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7BD0)),
        Show = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7C20)),
        Hide = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7C80)),
        GetTextPointer = ffi.cast('char*(__thiscall*)(SCMenuPool*, const char*)', sampapi.GetAddress(0x7CC0)),
        Process = ffi.cast('void(__thiscall*)(SCMenuPool*)', sampapi.GetAddress(0x7E60)),
    }
    mt.set_handler('struct SCMenuPool', '__index', SCMenuPool_mt)
    
    return {
        new = CMenuPool_new,
    }
end

MODULES['v037r1.CNetGame'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CNetGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CPed'
    shared.require 'v037r1.CPlayerPool'
    shared.require 'v037r1.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CLabelPool'
    shared.require 'v037r1.CActorPool'
    shared.require 'v037r1.CActor'
    shared.require 'v037r1.CObjectPool'
    shared.require 'v037r1.CMenuPool'
    shared.require 'v037r1.CMenu'
    shared.require 'v037r1.CTextDrawPool'
    shared.require 'v037r1.CTextDraw'
    shared.require 'v037r1.CGangZonePool'
    shared.require 'v037r1.CPickupPool'
    shared.require 'v037r1.CVehiclePool'
    shared.require 'v037r1.CLocalPlayer'
    shared.require 'v037r1.CPlayerInfo'
    shared.require 'v037r1.CRemotePlayer'
    shared.require 'v037r1.SpecialAction'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    enum SMarkersMode {
        MARKERS_MODE_OFF = 0,
        MARKERS_MODE_GLOBAL = 1,
        MARKERS_MODE_STREAMED = 2,
    };
    typedef enum SMarkersMode SMarkersMode;
    
    enum SGameMode {
        GAME_MODE_WAITCONNECT = 9,
        GAME_MODE_CONNECTING = 13,
        GAME_MODE_CONNECTED = 14,
        GAME_MODE_WAITJOIN = 15,
        GAME_MODE_RESTARTING = 18,
    };
    typedef enum SGameMode SGameMode;
    
    enum {
        NETMODE_STATS_UPDATE_DELAY = 1000,
        NETMODE_INCAR_SENDRATE = 30,
        NETMODE_ONFOOT_SENDRATE = 30,
        NETMODE_FIRING_SENDRATE = 30,
        LANMODE_INCAR_SENDRATE = 15,
        LANMODE_ONFOOT_SENDRATE = 15,
        NETMODE_SEND_MULTIPLIER = 2,
        NETMODE_AIM_UPDATE_DELAY = 500,
        NETMODE_HEAD_UPDATE_DELAY = 1000,
        NETMODE_TARGET_UPDATE_DELAY = 100,
        NETMODE_PLAYERS_UPDATE_DELAY = 3000,
    };
    
    typedef struct SPools SPools;
    #pragma pack(push, 1)
    struct SPools {
        SCActorPool* m_pActor;
        SCObjectPool* m_pObject;
        SCGangZonePool* m_pGangZone;
        SCLabelPool* m_pLabel;
        SCTextDrawPool* m_pTextDraw;
        SCMenuPool* m_pMenu;
        SCPlayerPool* m_pPlayer;
        SCVehiclePool* m_pVehicle;
        SCPickupPool* m_pPickup;
    };
    #pragma pack(pop)
    
    typedef struct SNetSettings SNetSettings;
    #pragma pack(push, 1)
    struct SNetSettings {
        bool m_bUseCJWalk;
        unsigned int m_nDeadDropsMoney;
        float m_fWorldBoundaries[4];
        bool m_bAllowWeapons;
        float m_fGravity;
        bool m_bEnterExit;
        BOOL m_bVehicleFriendlyFire;
        bool m_bHoldTime;
        bool m_bInstagib;
        bool m_bZoneNames;
        bool m_bFriendlyFire;
        BOOL m_bClassesAvailable;
        float m_fNameTagsDrawDist;
        bool m_bManualVehicleEngineAndLight;
        unsigned char m_nWorldTimeHour;
        unsigned char m_nWorldTimeMinute;
        unsigned char m_nWeather;
        bool m_bNoNametagsBehindWalls;
        int m_nPlayerMarkersMode;
        float m_fChatRadius;
        bool m_bNameTags;
        bool m_bLtdChatRadius;
    };
    #pragma pack(pop)
    
    typedef struct SCNetGame SCNetGame;
    #pragma pack(push, 1)
    struct SCNetGame {
        char pad_0[32];
        char m_szHostAddress[257];
        char m_szHostname[257];
        bool m_bDisableCollision;
        bool m_bUpdateCameraTarget;
        bool m_bNametagStatus;
        int m_nPort;
        BOOL m_bLanMode;
        GTAREF m_aMapIcons[100];
        int m_nGameState;
        TICK m_lastConnectAttempt;
        SNetSettings* m_pSettings;
        struct RakClientInterface* m_pRakClient;
        SPools* m_pPools;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPools', 0x24)
    shared.validate_size('struct SNetSettings', 0x3a)
    shared.validate_size('struct SCNetGame', 0x3d1)
    
    local function RefNetGame() return ffi.cast('SCNetGame**', sampapi.GetAddress(0x21A0F8))[0] end
    local function RefVehiclePoolProcessFlag() return ffi.cast('int*', sampapi.GetAddress(0x10496C))[0] end
    local function RefPickupPoolProcessFlag() return ffi.cast('int*', sampapi.GetAddress(0x104970))[0] end
    local function RefLastPlayersUpdateRequest() return ffi.cast('TICK*', sampapi.GetAddress(0x104978))[0] end
    
    local SCNetGame_mt = {
        GetPickupPool = ffi.cast('SCPickupPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8130)),
        GetMenuPool = ffi.cast('SCMenuPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8140)),
        SetState = ffi.cast('void(__thiscall*)(SCNetGame*, int)', sampapi.GetAddress(0x8150)),
        InitializePools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8160)),
        InitialNotification = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8380)),
        InitializeGameLogic = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8510)),
        -- Connect = ...
        -- SpawnScreen = ...
        Packet_RSAPublicKeyMismatch = ffi.cast('void(__thiscall*)(SCNetGame*, Packet * pPacket)', sampapi.GetAddress(0x8850)),
        Packet_ConnectionBanned = ffi.cast('void(__thiscall*)(SCNetGame*, Packet * pPacket)', sampapi.GetAddress(0x8870)),
        Packet_ConnectionRequestAcepted = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8890)),
        Packet_NoFreeIncomingConnections = ffi.cast('void(__thiscall*)(SCNetGame*, Packet * pPacket)', sampapi.GetAddress(0x88B0)),
        Packet_DisconnectionNotification = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x88E0)),
        Packet_InvalidPassword = ffi.cast('void(__thiscall*)(SCNetGame*, Packet * pPacket)', sampapi.GetAddress(0x8920)),
        Packet_ConnectionAttemptFailed = ffi.cast('void(__thiscall*)(SCNetGame*, Packet * pPacket)', sampapi.GetAddress(0x8960)),
        UpdatePlayers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8A10)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER)', sampapi.GetAddress(0x8AB0)),
        ResetPlayerPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8AE0)),
        ResetVehiclePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8B80)),
        ResetTextDrawPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8C20)),
        ResetObjectPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8CC0)),
        ResetGangZonePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8D60)),
        ResetPickupPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8E00)),
        ResetMenuPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8E60)),
        ResetLabelPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8F00)),
        ResetActorPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8FA0)),
        Packet_UnoccupiedSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9550)),
        Packet_BulletSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9650)),
        Packet_AimSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9750)),
        Packet_PassengerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9840)),
        Packet_TrailerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9930)),
        Packet_MarkersSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9A20)),
        Packet_AuthKey = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9C10)),
        ResetMarkers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9DE0)),
        CreateMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER, SCVector, char, int, int)', sampapi.GetAddress(0x9E20)),
        ResetPools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA010)),
        ShutdownForRestart = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA060)),
        Packet_PlayerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA250)),
        Packet_VehicleSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA520)),
        Packet_ConnectionLost = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA800)),
        Packet_ConnectionSucceeded = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA890)),
        UpdateNetwork = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xAD70)),
        -- Process = ...
        ProcessGameStuff = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8680)),
        GetPlayerPool = ffi.cast('SCPlayerPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1160)),
        GetObjectPool = ffi.cast('SCObjectPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E00)),
        GetActorPool = ffi.cast('SCActorPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E10)),
        GetState = ffi.cast('int(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E20)),
        LanMode = ffi.cast('BOOL(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E30)),
        GetVehiclePool = ffi.cast('SCVehiclePool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1170)),
        GetRakClient = ffi.cast('RakClientInterface * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1A40)),
        GetCounter = ffi.cast('__int64(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8500)),
    }
    mt.set_handler('struct SCNetGame', '__index', SCNetGame_mt)
    
    local AimStuff = {}
    
    local Synchronization = {}
    
    return {
        RefNetGame = RefNetGame,
        RefVehiclePoolProcessFlag = RefVehiclePoolProcessFlag,
        RefPickupPoolProcessFlag = RefPickupPoolProcessFlag,
        RefLastPlayersUpdateRequest = RefLastPlayersUpdateRequest,
        AimStuff = AimStuff,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.CNetStats'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCNetStats SCNetStats;
    #pragma pack(push, 1)
    struct SCNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCNetStats', 0x18)
    
    local CNetStats_constructor = ffi.cast('void(__thiscall*)(SCNetStats*, IDirect3DDevice9*)', 0x5D220)
    local function CNetStats_new(...)
        local obj = ffi.new('struct SCNetStats[1]')
        CNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCNetStats*)', sampapi.GetAddress(0x5D250)),
    }
    mt.set_handler('struct SCNetStats', '__index', SCNetStats_mt)
    
    local function RefNetStats() return ffi.cast('SCNetStats**', sampapi.GetAddress(0x21A0D0))[0] end
    
    return {
        new = CNetStats_new,
        RefNetStats = RefNetStats,
    }
end

MODULES['v037r1.CObject'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CObject
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_MATERIALS = 16,
    };
    
    enum SMaterialType {
        MATERIAL_TYPE_NONE = 0,
        MATERIAL_TYPE_TEXTURE = 1,
        MATERIAL_TYPE_TEXT = 2,
    };
    typedef enum SMaterialType SMaterialType;
    
    enum SMaterialSize {
        MATERIAL_SIZE_32X32 = 10,
        MATERIAL_SIZE_64X32 = 20,
        MATERIAL_SIZE_64X64 = 30,
        MATERIAL_SIZE_128X32 = 40,
        MATERIAL_SIZE_128X64 = 50,
        MATERIAL_SIZE_128X128 = 60,
        MATERIAL_SIZE_256X32 = 70,
        MATERIAL_SIZE_256X64 = 80,
        MATERIAL_SIZE_256X128 = 90,
        MATERIAL_SIZE_256X256 = 100,
        MATERIAL_SIZE_512X64 = 110,
        MATERIAL_SIZE_512X128 = 120,
        MATERIAL_SIZE_512X256 = 130,
        MATERIAL_SIZE_512X512 = 140,
    };
    typedef enum SMaterialSize SMaterialSize;
    
    typedef struct SMaterialText SMaterialText;
    #pragma pack(push, 1)
    struct SMaterialText {
        char m_nMaterialIndex;
        char pad_0[137];
        char m_nMaterialSize;
        char m_szFont[65];
        char m_nFontSize;
        bool m_bBold;
        D3DCOLOR m_fontColor;
        D3DCOLOR m_backgroundColor;
        char m_align;
    };
    #pragma pack(pop)
    
    typedef struct SObjectMaterial SObjectMaterial;
    #pragma pack(push, 1)
    struct SObjectMaterial {
        union {
            struct CSprite2d* m_pSprite[16];
            struct RwTexture* m_pTextBackground[16];
        };
        D3DCOLOR m_color[16];
        char pad_6[68];
        int m_nType[16];
        BOOL m_bTextureWasCreated[16];
        SMaterialText m_textInfo[16];
        char* m_szText[16];
        struct IDirect3DTexture9* m_pBackgroundTexture[16];
        struct IDirect3DTexture9* m_pTexture[16];
    };
    #pragma pack(pop)
    
    typedef struct SCObject SCObject;
    #pragma pack(push, 1)
    struct SCObject : SCEntity {
        char pad_0[6];
        int m_nModel;
        char pad_1;
        bool m_bDontCollideWithCamera;
        float m_fDrawDistance;
        float field_0;
        SCVector m_position;
        float m_fDistanceToCamera;
        bool m_bDrawLast;
        char pad_2[64];
        SCVector m_rotation;
        char pad_3[5];
        ID m_nAttachedToVehicle;
        ID m_nAttachedToObject;
        SCVector m_attachOffset;
        SCVector m_attachRotation;
        bool m_bSyncRotation;
        SCMatrix m_targetMatrix;
        char pad_4[148];
        char m_bMoving;
        float m_fSpeed;
        char pad_5[99];
        SObjectMaterial m_material;
        BOOL m_bHasCustomMaterial;
        char pad_9[10];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SMaterialText', 0xd7)
    shared.validate_size('struct SObjectMaterial', 0xf74)
    shared.validate_size('struct SCObject', 0x1199)
    
    local CObject_constructor = ffi.cast('void(__thiscall*)(SCObject*, int, SCVector, SCVector, float, int)', 0xA3AB0)
    local function CObject_new(...)
        local obj = ffi.new('struct SCObject[1]')
        CObject_constructor(obj, ...)
        return obj
    end
    
    local SCObject_mt = {
        -- Add = ...
        -- Remove = ...
        GetDistance = ffi.cast('float(__thiscall*)(SCObject*, const SCMatrix*)', sampapi.GetAddress(0xA2960)),
        Stop = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA29D0)),
        SetRotation = ffi.cast('void(__thiscall*)(SCObject*, const SCVector*)', sampapi.GetAddress(0xA2A40)),
        SetAttachedToVehicle = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*)', sampapi.GetAddress(0xA2AB0)),
        SetAttachedToObject = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*, char)', sampapi.GetAddress(0xA2B40)),
        AttachToVehicle = ffi.cast('void(__thiscall*)(SCObject*, SCVehicle * pVehicle)', sampapi.GetAddress(0xA2BE0)),
        AttachToObject = ffi.cast('void(__thiscall*)(SCObject*, SCObject*)', sampapi.GetAddress(0xA2C60)),
        Rotate = ffi.cast('void(__thiscall*)(SCObject*, SCVector)', sampapi.GetAddress(0xA2D60)),
        AttachedToMovingEntity = ffi.cast('BOOL(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA2E60)),
        SetMaterial = ffi.cast('void(__thiscall*)(SCObject*, int, int, const char*, const char*, D3DCOLOR)', sampapi.GetAddress(0xA2ED0)),
        SetMaterialText = ffi.cast('void(__thiscall*)(SCObject*, int, const char*, char, const char*, char, bool, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0xA3050)),
        GetMaterialSize = ffi.cast('bool(__thiscall*)(SCObject*, int, int*, int*)', sampapi.GetAddress(0xA3620)),
        Render = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA3900)),
        Process = ffi.cast('void(__thiscall*)(SCObject*, float)', sampapi.GetAddress(0xA3F70)),
        ConstructMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA47F0)),
        Draw = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA48A0)),
        ShutdownMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA3870)),
    }
    mt.set_handler('struct SCObject', '__index', SCObject_mt)
    
    return {
        new = CObject_new,
    }
end

MODULES['v037r1.CObjectEdit'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CObjectEdit
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CPoint'
    shared.require 'CRect'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SObjectEditType {
        OBJECT_EDIT_TYPE_NONE = 0,
        OBJECT_EDIT_TYPE_ATTACHEDOBJECT = 2,
        OBJECT_EDIT_TYPE_OBJECT = 1,
    };
    typedef enum SObjectEditType SObjectEditType;
    
    enum SObjectEditMode {
        OBJECT_EDIT_MODE_POSITION = 0,
        OBJECT_EDIT_MODE_ROTATION = 1,
        OBJECT_EDIT_MODE_SCALE = 2,
    };
    typedef enum SObjectEditMode SObjectEditMode;
    
    enum SObjectEditProcessType {
        OBJECT_EDIT_PROCESS_TYPE_XAXIS = 0,
        OBJECT_EDIT_PROCESS_TYPE_YAXIS = 1,
        OBJECT_EDIT_PROCESS_TYPE_ZAXIS = 2,
        OBJECT_EDIT_PROCESS_TYPE_SETPOSITION = 3,
        OBJECT_EDIT_PROCESS_TYPE_SETROTATION = 4,
        OBJECT_EDIT_PROCESS_TYPE_SETSCALE = 5,
        OBJECT_EDIT_PROCESS_TYPE_SAVE = 10,
    };
    typedef enum SObjectEditProcessType SObjectEditProcessType;
    
    typedef struct SCObjectEdit SCObjectEdit;
    #pragma pack(push, 1)
    struct SCObjectEdit {
        SCPoint m_CharMaxSize;
        SCRect m_xAxisButtonRect;
        SCRect m_yAxisButtonRect;
        SCRect m_zAxisButtonRect;
        SCRect m_PositionButtonRect;
        SCRect m_RotationButtonRect;
        SCRect m_ScaleButtonRect;
        SCRect m_SaveButtonRect;
        int m_nEditType;
        int m_nEditMode;
        BOOL m_bEnabled;
        BOOL m_bRenderedThisFrame;
        ID m_nEditObjectId;
        unsigned int m_nAttachedObjectIndex;
        BOOL m_bIsPlayerObject;
        SCVector m_vRotation;
        unsigned int m_nLastSentNotificationTick;
        bool m_bRenderScaleButton;
        bool m_bEditingRightNow;
        bool m_bTopXOfObjectIsOnLeftOfScreen;
        bool m_bTopYOfObjectIsOnLeftOfScreen;
        bool m_bTopZOfObjectIsOnLeftOfScreen;
        SCPoint m_EditStartPos;
        SCPoint m_CursorPosInGame;
        BOOL m_bObjectXSizeYCoordDiffMoreThanX;
        BOOL m_bObjectYSizeYCoordDiffMoreThanX;
        BOOL m_bObjectZSizeYCoordDiffMoreThanX;
        SCMatrix m_entityMatrix;
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXLine* m_pLine;
        struct ID3DXFont* m_pIconFontSmall;
        struct ID3DXFont* m_pIconFontBig;
        int m_nProcessType;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectEdit', 0x117)
    
    local CObjectEdit_constructor = ffi.cast('SCObjectEdit*(__thiscall*)(SCObjectEdit*, IDirect3DDevice9*)', 0x6D580)
    local function CObjectEdit_new(...)
        local obj = ffi.new('struct SCObjectEdit[1]')
        CObjectEdit_constructor(obj, ...)
        return obj
    end
    
    local GetMaxSizeChar = ffi.cast('const char*(__cdecl*)()', sampapi.GetAddress(0x6D9B0))
    
    local SCObjectEdit_mt = {
        WorldToScreen = ffi.cast('float(__thiscall*)(SCObjectEdit*, SCVector*, float*)', sampapi.GetAddress(0x6D640)),
        WorldToScreen = ffi.cast('float(__thiscall*)(SCObjectEdit*, SCVector*, float*)', sampapi.GetAddress(0x6D640)),
        RenderAxes = ffi.cast('int(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x6D740)),
        GetRenderChar = ffi.cast('const char*(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x6D9C0)),
        TryChangeProcessType = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x6DAC0)),
        SetEditMode = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditMode)', sampapi.GetAddress(0x6DC10)),
        ResetMousePos = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x6DDE0)),
        EnterEditObject = ffi.cast('void(__thiscall*)(SCObjectEdit*, ID, BOOL)', sampapi.GetAddress(0x6DE40)),
        SendEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x6E2D0)),
        SendAttachedEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x6E4E0)),
        Disable = ffi.cast('void(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x6E5E0)),
        RenderControlsForObject = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x6E650)),
        ApplyChanges = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditProcessType, float)', sampapi.GetAddress(0x6EE80)),
        ProcessMouseMove = ffi.cast('float(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x6EEA0)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, int, int, int)', sampapi.GetAddress(0x6EF70)),
        Render = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x6F1A0)),
    }
    mt.set_handler('struct SCObjectEdit', '__index', SCObjectEdit_mt)
    
    local function RefObjectEdit() return ffi.cast('SCObjectEdit**', sampapi.GetAddress(0x21A0C4))[0] end
    
    return {
        new = CObjectEdit_new,
        GetMaxSizeChar = GetMaxSizeChar,
        RefObjectEdit = RefObjectEdit,
    }
end

MODULES['v037r1.CObjectMaterialText'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CObjectMaterialText
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectMaterialText SCObjectMaterialText;
    #pragma pack(push, 1)
    struct SCObjectMaterialText {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
        struct ID3DXSprite* m_pSprite_0;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectMaterialText', 0xc)
    
    local CObjectMaterialText_constructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*, IDirect3DDevice9*)', 0x6C2A0)
    local CObjectMaterialText_destructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', 0x6C2C0)
    local function CObjectMaterialText_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectMaterialText[1]'), CObjectMaterialText_destructor)
        CObjectMaterialText_constructor(obj, ...)
        return obj
    end
    
    local SCObjectMaterialText_mt = {
        OnResetDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x6C280)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x6C250)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCObjectMaterialText*, const char*, const char*, char, int, int, D3DCOLOR, D3DCOLOR, bool, char)', sampapi.GetAddress(0x6C2D0)),
    }
    mt.set_handler('struct SCObjectMaterialText', '__index', SCObjectMaterialText_mt)
    
    local function RefObjectMaterialTextManager() return ffi.cast('SCObjectMaterialText**', sampapi.GetAddress(0x21A104))[0] end
    
    return {
        new = CObjectMaterialText_new,
        RefObjectMaterialTextManager = RefObjectMaterialTextManager,
    }
end

MODULES['v037r1.CObjectPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CObjectPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_OBJECTS = 1000,
    };
    
    typedef struct SCObjectPool SCObjectPool;
    #pragma pack(push, 1)
    struct SCObjectPool {
        int m_nLargestId;
        BOOL m_bNotEmpty[1000];
        SCObject* m_pObject[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectPool', 0x1f44)
    
    local CObjectPool_constructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0xF3A0)
    local CObjectPool_destructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0xFCB0)
    local function CObjectPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectPool[1]'), CObjectPool_destructor)
        CObjectPool_constructor(obj, ...)
        return obj
    end
    
    local function RefLastProcess() return ffi.cast('TICK*', sampapi.GetAddress(0x1049B0))[0] end
    
    local SCObjectPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF340)),
        GetCount = ffi.cast('int(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF3D0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0xF3F0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID, int, SCVector, SCVector, float)', sampapi.GetAddress(0xF470)),
        Find = ffi.cast('SCObject * (__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0xF520)),
        GetId = ffi.cast('int(__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0xF560)),
        Process = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF5A0)),
        ConstructMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF660)),
        ShutdownMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF6A0)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF6E0)),
        DrawLast = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0xF720)),
        Get = ffi.cast('SCObject*(__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0x2DD0)),
    }
    mt.set_handler('struct SCObjectPool', '__index', SCObjectPool_mt)
    
    return {
        new = CObjectPool_new,
        RefLastProcess = RefLastProcess,
    }
end

MODULES['v037r1.CObjectSelection'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CObjectSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectSelection SCObjectSelection;
    #pragma pack(push, 1)
    struct SCObjectSelection {
        BOOL m_bIsActive;
        ID m_nHoveredObject;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectSelection', 0x6)
    
    local CObjectSelection_constructor = ffi.cast('void(__thiscall*)(SCObjectSelection*)', 0x69320)
    local function CObjectSelection_new(...)
        local obj = ffi.new('struct SCObjectSelection[1]')
        CObjectSelection_constructor(obj, ...)
        return obj
    end
    
    local SCObjectSelection_mt = {
        DefineObject = ffi.cast('ID(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x69330)),
        DrawLabels = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x69380)),
        Enable = ffi.cast('void(__thiscall*)(SCObjectSelection*, BOOL)', sampapi.GetAddress(0x694A0)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x69520)),
        SendNotification = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x695F0)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectSelection*, int, int, int)', sampapi.GetAddress(0x69760)),
    }
    mt.set_handler('struct SCObjectSelection', '__index', SCObjectSelection_mt)
    
    local function RefObjectSelection() return ffi.cast('SCObjectSelection**', sampapi.GetAddress(0x21A0C8))[0] end
    
    return {
        new = CObjectSelection_new,
        RefObjectSelection = RefObjectSelection,
    }
end

MODULES['v037r1.CPed'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CPed
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.AimStuff'
    
    shared.ffi.cdef[[
    typedef struct SCObject SCObject;
    struct SCObject;
    
    enum {
        MAX_ACCESSORIES = 10,
    };
    
    typedef struct SAccessory SAccessory;
    #pragma pack(push, 1)
    struct SAccessory {
        int m_nModel;
        int m_nBone;
        SCVector m_offset;
        SCVector m_rotation;
        SCVector m_scale;
        D3DCOLOR m_firstMaterialColor;
        D3DCOLOR m_secondMaterialColor;
    };
    #pragma pack(pop)
    
    enum SStuffType {
        STUFF_TYPE_NONE = 0,
        STUFF_TYPE_BEER = 1,
        STUFF_TYPE_DYN_BEER = 2,
        STUFF_TYPE_PINT_GLASS = 3,
        STUFF_TYPE_CIGGI = 4,
    };
    typedef enum SStuffType SStuffType;
    
    typedef struct SCPed SCPed;
    #pragma pack(push, 1)
    struct SCPed : SCEntity {
        BOOL m_bUsingCellphone;
        struct {
            BOOL m_bNotEmpty[10];
            SAccessory m_info[10];
            SCObject* m_pObject[10];
        } m_accessories;
        struct CPed* m_pGamePed;
        int pad_2a8[2];
        NUMBER m_nPlayerNumber;
        int pad_2b1[2];
        GTAREF m_parachuteObject;
        GTAREF m_urinatingParticle;
        struct {
            int m_nType;
            GTAREF m_object;
            int m_nDrunkLevel;
        } m_stuff;
        GTAREF m_arrow;
        char field_2de;
        BOOL m_bIsDancing;
        int m_nDanceStyle;
        int m_nLastDanceMove;
        char pad_2de[20];
        BOOL m_bIsUrinating;
        char pad[55];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAccessory', 0x34)
    shared.validate_size('struct SCPed', 0x32d)
    
    local AimStuff = {}
    
    local CPed_constructor = ffi.cast('void(__thiscall*)(SCPed*)', 0xA6330)
    local function CPed_new(...)
        local obj = ffi.new('struct SCPed[1]')
        CPed_constructor(obj, ...)
        return obj
    end
    
    local SCPed_mt = {
        ResetPointers = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6470)),
        SetInitialState = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6490)),
        GetAim = ffi.cast('SAim * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA64E0)),
        SetAim = ffi.cast('void(__thiscall*)(SCPed*, const SAim*)', sampapi.GetAddress(0xA64F0)),
        GetCurrentWeapon = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6510)),
        GetVehicleRef = ffi.cast('GTAREF(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6550)),
        DeleteArrow = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6570)),
        IsOnScreen = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA65A0)),
        SetImmunities = ffi.cast('void(__thiscall*)(SCPed*, int, int, int, int, int)', sampapi.GetAddress(0xA65C0)),
        GetHealth = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6610)),
        SetHealth = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xA6630)),
        GetArmour = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6650)),
        SetArmour = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xA6670)),
        GetFlags = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6690)),
        SetFlags = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA66B0)),
        IsDead = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA66D0)),
        GetState = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6700)),
        SetState = ffi.cast('void(__thiscall*)(SCPed*, char)', sampapi.GetAddress(0xA6710)),
        GetRotation = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6750)),
        ForceRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xA6820)),
        SetRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xA67D0)),
        IsPassenger = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6880)),
        GetVehicle = ffi.cast('SCVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA68C0)),
        ClearWeapons = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA68D0)),
        SetArmedWeapon = ffi.cast('void(__thiscall*)(SCPed*, int, bool)', sampapi.GetAddress(0xA6920)),
        RemoveWeaponWhenEnteringVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA69D0)),
        GetCurrentWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6A00)),
        CurrentWeaponHasAmmo = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6A20)),
        GetDistanceToEntity = ffi.cast('float(__thiscall*)(SCPed*, const SCEntity*)', sampapi.GetAddress(0xA6A60)),
        GetVehicleSeatIndex = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6AC0)),
        PutIntoVehicle = ffi.cast('void(__thiscall*)(SCPed*, unsigned long, int)', sampapi.GetAddress(0xA6B50)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCPed*, unsigned long, bool)', sampapi.GetAddress(0xA6CD0)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6DA0)),
        WarpFromVehicle = ffi.cast('void(__thiscall*)(SCPed*, SCVector)', sampapi.GetAddress(0xA6E30)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCPed*, const SCVector*, float)', sampapi.GetAddress(0xA7010)),
        SetControllable = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xA7050)),
        GetDeathInfo = ffi.cast('unsigned char(__thiscall*)(SCPed*, ID*)', sampapi.GetAddress(0xA7110)),
        GetFloor = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA72D0)),
        GetCurrentWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7380)),
        HandsUp = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA73D0)),
        DoesHandsUp = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7420)),
        HoldObject = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA7480)),
        EnableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA75D0)),
        DisableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7620)),
        HasJetpack = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7680)),
        EnablePassengerDrivebyMode = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7850)),
        Extinguish = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA79B0)),
        GetCurrentWeaponAmmo = ffi.cast('unsigned short(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7A10)),
        GetWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA7A50)),
        SetWalkStyle = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xA7A90)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCPed*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0xA7AF0)),
        LinkToInterior = ffi.cast('void(__thiscall*)(SCPed*, char, BOOL)', sampapi.GetAddress(0xA7C00)),
        DestroyParachute = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7CA0)),
        OpenParachute = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA7D90)),
        ProcessParachuteEvent = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xA7EE0)),
        IsOnGround = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8120)),
        ResetDamageEntity = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8140)),
        RemoveWeaponModel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA817C)),
        GetAimZ = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA81B0)),
        SetAimZ = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xA81F0)),
        GetContactEntity = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8240)),
        GetContactVehicle = ffi.cast('struct CVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8250)),
        GetStat = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8260)),
        PerformingCustomAnimation = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA82A0)),
        StartDancing = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA8370)),
        StopDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA83C0)),
        DoesDancing = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8400)),
        GetAnimationForDance = ffi.cast('const char*(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA8410)),
        DropStuff = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA84A0)),
        GetStuff = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8530)),
        ApplyStuff = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8540)),
        ProcessDrunk = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8690)),
        GetDrunkLevel = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8840)),
        SetDrunkLevel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA8850)),
        ApplyCommandTask = ffi.cast('void(__thiscall*)(SCPed*, const char*, int, int, int, int, int, int, int, int, int)', sampapi.GetAddress(0xA8870)),
        DestroyCommandTask = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA88C0)),
        EnableCellphone = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xA8910)),
        UsingCellphone = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8940)),
        SetFightingStyle = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA8970)),
        StartUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA89A0)),
        StopUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8A80)),
        DoesUrinating = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8B00)),
        GetLoadedShoppingDataSubsection = ffi.cast('const char*(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA8B80)),
        LoadShoppingDataSubsection = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xA8BA0)),
        GetAimedPed = ffi.cast('struct CPed * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xA9800)),
        SetKeys = ffi.cast('void(__thiscall*)(SCPed*, short, short, short)', sampapi.GetAddress(0xA9BE0)),
        GetKeys = ffi.cast('short(__thiscall*)(SCPed*, short*, short*)', sampapi.GetAddress(0xA9E70)),
        CreateArrow = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAA000)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAA820)),
        Kill = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAA8A0)),
        SetWeaponAmmo = ffi.cast('void(__thiscall*)(SCPed*, unsigned char, unsigned short)', sampapi.GetAddress(0xAA950)),
        ProcessDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAA980)),
        GiveStuff = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAABA0)),
        Destroy = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB840)),
        -- SetCameraMode = ...
        SetCameraExtZoomAndAspectRatio = ffi.cast('void(__thiscall*)(SCPed*, float, float)', sampapi.GetAddress(0x10E60)),
        HasAccessory = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA96D0)),
        DeleteAccessory = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA96F0)),
        GetAccessoryState = ffi.cast('BOOL(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xA9750)),
        DeleteAllAccessories = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB380)),
        AddAccessory = ffi.cast('void(__thiscall*)(SCPed*, int, const SAccessory*)', sampapi.GetAddress(0xAB3E0)),
        GetAccessory = ffi.cast('SCObject * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0x101E0)),
        GetBonePosition = ffi.cast('void(__thiscall*)(SCPed*, int, SCVector*)', sampapi.GetAddress(0xA8D70)),
        GiveWeapon = ffi.cast('void(__thiscall*)(SCPed*, int, int)', sampapi.GetAddress(0xAA060)),
        IsInVehicle = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xA6730)),
    }
    mt.set_handler('struct SCPed', '__index', SCPed_mt)
    
    return {
        AimStuff = AimStuff,
        new = CPed_new,
    }
end

MODULES['v037r1.CPickupPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CPickupPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SPickup SPickup;
    #pragma pack(push, 1)
    struct SPickup {
        int m_nModel;
        int m_nType;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SWeaponPickup SWeaponPickup;
    #pragma pack(push, 1)
    struct SWeaponPickup {
        bool m_bExists;
        ID m_nExOwner;
    };
    #pragma pack(pop)
    
    enum {
        MAX_PICKUPS = 4096,
    };
    
    typedef struct SCPickupPool SCPickupPool;
    #pragma pack(push, 1)
    struct SCPickupPool {
        int m_nCount;
        GTAREF m_handle[4096];
        int m_nId[4096];
        long unsigned int m_nTimer[4096];
        SWeaponPickup m_weapon[4096];
        SPickup m_object[4096];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPickup', 0x14)
    shared.validate_size('struct SWeaponPickup', 0x3)
    shared.validate_size('struct SCPickupPool', 0x23004)
    
    local CPickupPool_constructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0x80F0)
    local CPickupPool_destructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0xFF60)
    local function CPickupPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPickupPool[1]'), CPickupPool_destructor)
        CPickupPool_constructor(obj, ...)
        return obj
    end
    
    local SCPickupPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCPickupPool*, SPickup*, int)', sampapi.GetAddress(0xFDC0)),
        CreateWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, int, SCVector, int, ID)', sampapi.GetAddress(0xFCD0)),
        Delete = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0xFE70)),
        DeleteWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, ID)', sampapi.GetAddress(0xFED0)),
        GetIndex = ffi.cast('int(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0xFF30)),
        SendNotification = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0xFF90)),
        Process = ffi.cast('void(__thiscall*)(SCPickupPool*)', sampapi.GetAddress(0x10070)),
    }
    mt.set_handler('struct SCPickupPool', '__index', SCPickupPool_mt)
    
    return {
        new = CPickupPool_new,
    }
end

MODULES['v037r1.CPlayerInfo'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CPlayerInfo
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CRemotePlayer'
    shared.require 'v037r1.SpecialAction'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerInfo SCPlayerInfo;
    #pragma pack(push, 1)
    struct SCPlayerInfo {
        SCRemotePlayer* m_pPlayer;
        BOOL m_bIsNPC;
        unsigned int __align;
        string m_szNick;
        int m_nScore;
        unsigned int m_nPing;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerInfo', 0x2c)
    
    local CPlayerInfo_constructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*, const char*, BOOL)', 0x10CB0)
    local CPlayerInfo_destructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*)', 0x10A50)
    local function CPlayerInfo_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerInfo[1]'), CPlayerInfo_destructor)
        CPlayerInfo_constructor(obj, ...)
        return obj
    end
    
    local AimStuff = {}
    
    local Synchronization = {}
    
    return {
        new = CPlayerInfo_new,
        AimStuff = AimStuff,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.CPlayerPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CPlayerPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CLocalPlayer'
    shared.require 'v037r1.CPlayerInfo'
    shared.require 'v037r1.CRemotePlayer'
    shared.require 'v037r1.SpecialAction'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    enum {
        MAX_PLAYERS = 1004,
    };
    
    typedef struct SCPlayerPool SCPlayerPool;
    #pragma pack(push, 1)
    struct SCPlayerPool {
        int m_nLargestId;
        struct {
            ID m_nId;
            int __align;
            string m_szName;
            SCLocalPlayer* m_pObject;
            int m_nPing;
            int m_nScore;
        } m_localInfo;
        SCPlayerInfo* m_pObject[1004];
        BOOL m_bNotEmpty[1004];
        BOOL m_bPrevCollisionFlag[1004];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerPool', 0x2f3e)
    
    local CPlayerPool_constructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x10AD0)
    local CPlayerPool_destructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x10C20)
    local function CPlayerPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerPool[1]'), CPlayerPool_destructor)
        CPlayerPool_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x102B0)),
        Process = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x10320)),
        Find = ffi.cast('ID(__thiscall*)(SCPlayerPool*, struct CPed*)', sampapi.GetAddress(0x10420)),
        Deactivate = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x10650)),
        ForceCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x107B0)),
        RestoreCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x10820)),
        Delete = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID, int)', sampapi.GetAddress(0x10B90)),
        Create = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID, const char*, BOOL)', sampapi.GetAddress(0x10D50)),
        GetPlayer = ffi.cast('SCRemotePlayer * (__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10F0)),
        GetLocalPlayerName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13CD0)),
        -- IsDisconnected = ...
        IsConnected = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10B0)),
        SetLocalPlayerName = ffi.cast('void(__thiscall*)(SCPlayerPool*, const char*)', sampapi.GetAddress(0xB3E0)),
        SetAt = ffi.cast('void(__thiscall*)(SCPlayerPool*, ID, SCPlayerInfo*)', sampapi.GetAddress(0x10290)),
        GetScore = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6A190)),
        GetPing = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6A1C0)),
        GetName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x13CE0)),
        GetLocalPlayerPing = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6A200)),
        GetLocalPlayerScore = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6A1F0)),
        GetCount = ffi.cast('int(__thiscall*)(SCPlayerPool*, BOOL)', sampapi.GetAddress(0x10520)),
        GetLocalPlayer = ffi.cast('SCLocalPlayer * (__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x1A30)),
        FindAccessory = ffi.cast('SCObject * (__thiscall*)(SCPlayerPool*, struct CObject*)', sampapi.GetAddress(0x106A0)),
        GetAt = ffi.cast('SCPlayerInfo * (__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10D0)),
        IsNPC = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0xB680)),
        SetPing = ffi.cast('void(__thiscall*)(SCPlayerPool*, ID, int)', sampapi.GetAddress(0xB705)),
        SetScore = ffi.cast('void(__thiscall*)(SCPlayerPool*, ID, int)', sampapi.GetAddress(0xB6C0)),
    }
    mt.set_handler('struct SCPlayerPool', '__index', SCPlayerPool_mt)
    
    local AimStuff = {}
    
    local Synchronization = {}
    
    return {
        new = CPlayerPool_new,
        AimStuff = AimStuff,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.CPlayerTags'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CPlayerTags
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerTags SCPlayerTags;
    #pragma pack(push, 1)
    struct SCPlayerTags {
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DStateBlock9* m_pStates;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerTags', 0xc)
    
    local CPlayerTags_constructor = ffi.cast('void(__thiscall*)(SCPlayerTags*, IDirect3DDevice9*)', 0x68610)
    local CPlayerTags_destructor = ffi.cast('void(__thiscall*)(SCPlayerTags*)', 0x68640)
    local function CPlayerTags_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerTags[1]'), CPlayerTags_destructor)
        CPlayerTags_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerTags_mt = {
        EndHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x68670)),
        BeginLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x686A0)),
        EndLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x686B0)),
        DrawLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, const char*, D3DCOLOR, float, bool, int)', sampapi.GetAddress(0x686C0)),
        DrawHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, float, float, float)', sampapi.GetAddress(0x689C0)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x68F70)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x68FA0)),
        BeginHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x68FD0)),
    }
    mt.set_handler('struct SCPlayerTags', '__index', SCPlayerTags_mt)
    
    local function RefPlayerTags() return ffi.cast('SCPlayerTags**', sampapi.GetAddress(0x21A0B0))[0] end
    
    return {
        new = CPlayerTags_new,
        RefPlayerTags = RefPlayerTags,
    }
end

MODULES['v037r1.CRemotePlayer'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CRemotePlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.SpecialAction'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    enum SPlayerState {
        PLAYER_STATE_NONE = 0,
        PLAYER_STATE_ONFOOT = 17,
        PLAYER_STATE_DRIVER = 19,
        PLAYER_STATE_PASSENGER = 18,
        PLAYER_STATE_WASTED = 32,
        PLAYER_STATE_SPAWNED = 33,
    };
    typedef enum SPlayerState SPlayerState;
    
    enum SUpdateType {
        UPDATE_TYPE_NONE = 0,
        UPDATE_TYPE_ONFOOT = 16,
        UPDATE_TYPE_DRIVER = 17,
        UPDATE_TYPE_PASSENGER = 18,
    };
    typedef enum SUpdateType SUpdateType;
    
    enum SPlayerStatus {
        PLAYER_STATUS_TIMEOUT = 2,
    };
    typedef enum SPlayerStatus SPlayerStatus;
    
    typedef struct SCRemotePlayer SCRemotePlayer;
    #pragma pack(push, 1)
    struct SCRemotePlayer {
        SCPed* m_pPed;
        SCVehicle* m_pVehicle;
        NUMBER m_nTeam;
        NUMBER m_nState;
        NUMBER m_nSeatId;
        int field_b;
        BOOL m_bPassengerDriveBy;
        char pad_13[64];
        SCVector m_positionDifference;
        struct {
            float real;
            SCVector imag;
        } m_incarTargetRotation;
        int pad_6f[3];
        SCVector m_onfootTargetPosition;
        SCVector m_onfootTargetSpeed;
        SCVector m_incarTargetPosition;
        SCVector m_incarTargetSpeed;
        ID m_nId;
        ID m_nVehicleId;
        int field_af;
        BOOL m_bDrawLabels;
        BOOL m_bHasJetPack;
        NUMBER m_nSpecialAction;
        int pad_bc[3];
        SOnfootData m_onfootData;
        SIncarData m_incarData;
        STrailerData m_trailerData;
        SPassengerData m_passengerData;
        SAimData m_aimData;
        float m_fReportedArmour;
        float m_fReportedHealth;
        SAnimation m_animation;
        NUMBER m_nUpdateType;
        TICK m_lastUpdate;
        TICK m_lastTimestamp;
        BOOL m_bPerformingCustomAnimation;
        int m_nStatus;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        BOOL m_bMarkerState;
        struct {
            int x;
            int y;
            int z;
        } m_markerPosition;
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCRemotePlayer', 0x1fd)
    
    local CRemotePlayer_constructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x12E20)
    local CRemotePlayer_destructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x12EA0)
    local function CRemotePlayer_new(...)
        local obj = ffi.gc(ffi.new('struct SCRemotePlayer[1]'), CRemotePlayer_destructor)
        CRemotePlayer_constructor(obj, ...)
        return obj
    end
    
    local SCRemotePlayer_mt = {
        Spawn = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*, int, int, SCVector*, float, D3DCOLOR, char)', sampapi.GetAddress(0x13890)),
        ProcessHead = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x10EA0)),
        SetMarkerState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, BOOL)', sampapi.GetAddress(0x10FF0)),
        SetMarkerPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, int, int, int)', sampapi.GetAddress(0x11030)),
        Surfing = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x110D0)),
        SurfingOnObject = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11100)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11130)),
        OnEnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x112D0)),
        OnExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x113A0)),
        ProcessSpecialAction = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x113F0)),
        UpdateOnfootSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11840)),
        UpdateOnfootRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11990)),
        SetOnfootTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCVector*, SCVector*)', sampapi.GetAddress(0x11A60)),
        UpdateIncarSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11AC0)),
        UpdateIncarRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x11DA0)),
        SetIncarTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, SCVector*)', sampapi.GetAddress(0x11F10)),
        UpdateTrain = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, float)', sampapi.GetAddress(0x11F80)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        ResetData = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x12830)),
        GetDistanceToPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*, SCRemotePlayer*)', sampapi.GetAddress(0x12930)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x129A0)),
        SetColor = ffi.cast('void(__thiscall*)(SCRemotePlayer*, D3DCOLOR)', sampapi.GetAddress(0x129D0)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x129F0)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x12A00)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*, ID, BOOL)', sampapi.GetAddress(0x12A20)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x12AB0)),
        ChangeState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, char, char)', sampapi.GetAddress(0x12AE0)),
        GetStatus = ffi.cast('int(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x12BA0)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Process = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x12EF0)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x12080)),
        Remove = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x13C60)),
        Kill = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x13CA0)),
        Chat = ffi.cast('void(__thiscall*)(SCRemotePlayer*, const char*)', sampapi.GetAddress(0x13D30)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x1080)),
    }
    mt.set_handler('struct SCRemotePlayer', '__index', SCRemotePlayer_mt)
    
    local AimStuff = {}
    
    local Synchronization = {}
    
    return {
        new = CRemotePlayer_new,
        AimStuff = AimStuff,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.CScoreboard'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CScoreboard
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    typedef struct SCScoreboard SCScoreboard;
    #pragma pack(push, 1)
    struct SCScoreboard {
        BOOL m_bIsEnabled;
        int m_nPlayerCount;
        float m_position[2];
        float m_fScalar;
        float m_size[2];
        float pad[5];
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListBox;
        int m_nCurrentOffset;
        BOOL m_bIsSorted;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCScoreboard', 0x44)
    
    local CScoreboard_constructor = ffi.cast('void(__thiscall*)(SCScoreboard*, IDirect3DDevice9*)', 0x6A370)
    local function CScoreboard_new(...)
        local obj = ffi.new('struct SCScoreboard[1]')
        CScoreboard_constructor(obj, ...)
        return obj
    end
    
    local SCScoreboard_mt = {
        Recalc = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6A270)),
        GetRect = ffi.cast('void(__thiscall*)(SCScoreboard*, SCRect*)', sampapi.GetAddress(0x6A2D0)),
        Close = ffi.cast('void(__thiscall*)(SCScoreboard*, bool)', sampapi.GetAddress(0x6A320)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCScoreboard*, CDXUTDialog*)', sampapi.GetAddress(0x6A3F0)),
        SendNotification = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6A550)),
        UpdateList = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6A680)),
        Draw = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6AA10)),
        Enable = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6AD30)),
    }
    mt.set_handler('struct SCScoreboard', '__index', SCScoreboard_mt)
    
    local function RefScoreboard() return ffi.cast('SCScoreboard**', sampapi.GetAddress(0x21A0B4))[0] end
    
    return {
        new = CScoreboard_new,
        RefScoreboard = RefScoreboard,
    }
end

MODULES['v037r1.CSpawnScreen'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CSpawnScreen
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r1.CFonts'
    
    shared.ffi.cdef[[
    typedef struct SCSpawnScreen SCSpawnScreen;
    #pragma pack(push, 1)
    struct SCSpawnScreen {
        BOOL m_bEnabled;
        char* m_szSpawnText;
        SCFonts* m_pFont;
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DStateBlock9* m_pStateBlockSaved;
        struct IDirect3DStateBlock9* m_pStateBlockDraw;
        void* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSpawnScreen', 0x20)
    
    local function RefSpawnScreen() return ffi.cast('SCSpawnScreen**', sampapi.GetAddress(0x21A0F4))[0] end
    local CSpawnScreen_constructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*, IDirect3DDevice9*)', 0x6C910)
    local CSpawnScreen_destructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', 0x6C950)
    local function CSpawnScreen_new(...)
        local obj = ffi.gc(ffi.new('struct SCSpawnScreen[1]'), CSpawnScreen_destructor)
        CSpawnScreen_constructor(obj, ...)
        return obj
    end
    
    local SCSpawnScreen_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCSpawnScreen*, const char*)', sampapi.GetAddress(0x6C5B0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x6C610)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x6C8C0)),
        Draw = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x6C9B0)),
    }
    mt.set_handler('struct SCSpawnScreen', '__index', SCSpawnScreen_mt)
    
    return {
        RefSpawnScreen = RefSpawnScreen,
        new = CSpawnScreen_new,
    }
end

MODULES['v037r1.CSrvNetStats'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CSrvNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCSrvNetStats SCSrvNetStats;
    #pragma pack(push, 1)
    struct SCSrvNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSrvNetStats', 0x18)
    
    local CSrvNetStats_constructor = ffi.cast('void(__thiscall*)(SCSrvNetStats*, IDirect3DDevice9*)', 0x6CC40)
    local function CSrvNetStats_new(...)
        local obj = ffi.new('struct SCSrvNetStats[1]')
        CSrvNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCSrvNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCSrvNetStats*)', sampapi.GetAddress(0x6CC80)),
    }
    mt.set_handler('struct SCSrvNetStats', '__index', SCSrvNetStats_mt)
    
    local function RefServerNetStatistics() return ffi.cast('SCSrvNetStats**', sampapi.GetAddress(0x21A0D4))[0] end
    
    return {
        new = CSrvNetStats_new,
        RefServerNetStatistics = RefServerNetStatistics,
    }
end

MODULES['v037r1.CTextDraw'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CTextDraw
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STransmit STransmit;
    #pragma pack(push, 1)
    struct STransmit {
        union {
            struct {
                unsigned char m_bBox : 1;
                unsigned char m_bLeft : 1;
                unsigned char m_bRight : 1;
                unsigned char m_bCenter : 1;
                unsigned char m_bProportional : 1;
            };
            unsigned char m_nFlags;
        };
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        float m_fBoxWidth;
        float m_fBoxHeight;
        D3DCOLOR m_boxColor;
        unsigned char m_nShadow;
        bool m_bOutline;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nStyle;
        unsigned char unknown;
        float m_fX;
        float m_fY;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
    };
    #pragma pack(pop)
    
    typedef struct SData SData;
    #pragma pack(push, 1)
    struct SData {
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        unsigned char unknown;
        unsigned char m_bCenter;
        unsigned char m_bBox;
        float m_fBoxSizeX;
        float m_fBoxSizeY;
        D3DCOLOR m_boxColor;
        unsigned char m_nProportional;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nShadow;
        unsigned char m_nOutline;
        unsigned char m_bLeft;
        unsigned char m_bRight;
        int m_nStyle;
        float m_fX;
        float m_fY;
        unsigned char pad_[8];
        long unsigned int field_99B;
        long unsigned int field_99F;
        long unsigned int m_nIndex;
        unsigned char field_9A7;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
        unsigned char field_9BE;
        unsigned char field_9BF;
        unsigned char field_9C0;
        long unsigned int field_9C1;
        long unsigned int field_9C5;
        long unsigned int field_9C9;
        long unsigned int field_9CD;
        unsigned char field_9D1;
        long unsigned int field_9D2;
    };
    #pragma pack(pop)
    
    typedef struct SCTextDraw SCTextDraw;
    #pragma pack(push, 1)
    struct SCTextDraw {
        char m_szText[801];
        char m_szString[1602];
        SData m_data;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STransmit', 0x3f)
    shared.validate_size('struct SData', 0x73)
    shared.validate_size('struct SCTextDraw', 0x9d6)
    
    local CTextDraw_constructor = ffi.cast('void(__thiscall*)(SCTextDraw*, STransmit*, const char*)', 0xACF10)
    local CTextDraw_destructor = ffi.cast('void(__thiscall*)(SCTextDraw*)', 0xAC860)
    local function CTextDraw_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDraw[1]'), CTextDraw_destructor)
        CTextDraw_constructor(obj, ...)
        return obj
    end
    
    local SCTextDraw_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCTextDraw*, const char*)', sampapi.GetAddress(0xAC870)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDraw*)', sampapi.GetAddress(0xACD90)),
    }
    mt.set_handler('struct SCTextDraw', '__index', SCTextDraw_mt)
    
    return {
        new = CTextDraw_new,
    }
end

MODULES['v037r1.CTextDrawPool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CTextDrawPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CTextDraw'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_TEXTDRAWS = 2048,
        MAX_LOCAL_TEXTDRAWS = 256,
    };
    
    typedef struct SCTextDrawPool SCTextDrawPool;
    #pragma pack(push, 1)
    struct SCTextDrawPool {
        BOOL m_bNotEmpty[2304];
        SCTextDraw* m_pObject[2304];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawPool', 0x4800)
    
    local CTextDrawPool_constructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1ACB0)
    local CTextDrawPool_destructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1ADE0)
    local function CTextDrawPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDrawPool[1]'), CTextDrawPool_destructor)
        CTextDrawPool_constructor(obj, ...)
        return obj
    end
    
    local SCTextDrawPool_mt = {
        Delete = ffi.cast('void(__thiscall*)(SCTextDrawPool*, ID)', sampapi.GetAddress(0x1AD00)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', sampapi.GetAddress(0x1AD40)),
        Create = ffi.cast('SCTextDraw * (__thiscall*)(SCTextDrawPool*, int, STransmit*, const char*)', sampapi.GetAddress(0x1AE20)),
    }
    mt.set_handler('struct SCTextDrawPool', '__index', SCTextDrawPool_mt)
    
    return {
        new = CTextDrawPool_new,
    }
end

MODULES['v037r1.CTextDrawSelection'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CTextDrawSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCTextDrawSelection SCTextDrawSelection;
    #pragma pack(push, 1)
    struct SCTextDrawSelection {
        BOOL m_bIsActive;
        D3DCOLOR m_hoveredColor;
        ID m_nHoveredId;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawSelection', 0xa)
    
    local SCTextDrawSelection_mt = {
        ResetTextDraws = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x6CCD0)),
        RawProcess = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x6CD30)),
        Process = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x6CE30)),
        Enable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*, D3DCOLOR)', sampapi.GetAddress(0x6CE60)),
        SendNotification = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x6CEA0)),
        Disable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x6CF40)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCTextDrawSelection*, int, int, int)', sampapi.GetAddress(0x6CF90)),
    }
    mt.set_handler('struct SCTextDrawSelection', '__index', SCTextDrawSelection_mt)
    
    local function RefTextDrawSelection() return ffi.cast('SCTextDrawSelection**', sampapi.GetAddress(0x21A0CC))[0] end
    
    return {
        RefTextDrawSelection = RefTextDrawSelection,
    }
end

MODULES['v037r1.CVehicle'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CVehicle
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_LICENSE_PLATE_TEXT = 32,
    };
    
    typedef struct SCVehicle SCVehicle;
    #pragma pack(push, 1)
    struct SCVehicle : SCEntity {
        SCVehicle* m_pTrailer;
        struct CVehicle* m_pGameVehicle;
        BOOL m_bEngineOn;
        BOOL m_bIsLightsOn;
        BOOL m_bIsInvulnerable;
        int pad_5c;
        BOOL m_bIsLocked;
        bool m_bIsObjective;
        BOOL m_bObjectiveBlipCreated;
        TICK m_timeSinceLastDriven;
        BOOL m_bHasBeenDriven;
        int pad_71;
        BOOL m_bEngineState;
        unsigned char m_nPrimaryColor;
        unsigned char m_nSecondaryColor;
        BOOL m_bNeedsToUpdateColor;
        BOOL m_bUnoccupiedSync;
        BOOL m_bRemoteUnocSync;
        BOOL m_bKeepModelLoaded;
        BOOL m_bHasSiren;
        struct IDirect3DTexture9* m_pLicensePlate;
        char m_szLicensePlateText[33];
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCVehicle', 0xb8)
    
    local CVehicle_constructor = ffi.cast('void(__thiscall*)(SCVehicle*, int, SCVector, float, BOOL, BOOL)', 0xB1E70)
    local function CVehicle_new(...)
        local obj = ffi.new('struct SCVehicle[1]')
        CVehicle_constructor(obj, ...)
        return obj
    end
    
    local SCVehicle_mt = {
        -- Add = ...
        -- Remove = ...
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB0B40)),
        ResetPointers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0B70)),
        HasDriver = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0B90)),
        IsOccupied = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0BE0)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB0C40)),
        SetLocked = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB0CE0)),
        GetHealth = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0D50)),
        SetHealth = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB0D70)),
        SetColor = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER, NUMBER)', sampapi.GetAddress(0xB0D90)),
        UpdateColor = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0DE0)),
        GetSubtype = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0E40)),
        IsSunk = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0E60)),
        IsWrecked = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0E80)),
        DriverIsPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0EA0)),
        HasPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0ED0)),
        IsTrainPart = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0F10)),
        HasTurret = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB0F50)),
        EnableSiren = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB0FF0)),
        SirenEnabled = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1010)),
        SetLandingGearState = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB1050)),
        GetLandingGearState = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB10E0)),
        SetHydraThrusters = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB1150)),
        GetHydraThrusters = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1170)),
        ProcessMarkers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1190)),
        Lock = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB12F0)),
        UpdateLastDrivenTime = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1320)),
        GetTrainSpeed = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1390)),
        SetTrainSpeed = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB13B0)),
        SetTires = ffi.cast('void(__thiscall*)(SCVehicle*, char)', sampapi.GetAddress(0xB13F0)),
        GetTires = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB14E0)),
        UpdateDamage = ffi.cast('void(__thiscall*)(SCVehicle*, int, int, char)', sampapi.GetAddress(0xB1570)),
        GetPanelsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1630)),
        GetDoorsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1660)),
        GetLightsDamage = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1690)),
        AttachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB16C0)),
        DetachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB16E0)),
        SetTrailer = ffi.cast('void(__thiscall*)(SCVehicle*, SCVehicle*)', sampapi.GetAddress(0xB1730)),
        GetTrailer = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1740)),
        GetTractor = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB17A0)),
        IsTrailer = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1820)),
        IsTowtruck = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1880)),
        IsRC = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB18B0)),
        EnableLights = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB1900)),
        RemovePassengers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1990)),
        AddComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB1A70)),
        RemoveComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB1B50)),
        SetPaintjob = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB1B90)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1BE0)),
        SetLicensePlateText = ffi.cast('void(__thiscall*)(SCVehicle*, const char*)', sampapi.GetAddress(0xB1BF0)),
        SetRotation = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB1C10)),
        ConstructLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1C40)),
        ShutdownLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1C90)),
        HasSiren = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1DD0)),
        GetMaxPassengers = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB1DE0)),
        SetWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB1E10)),
        ClearWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB1E40)),
        EnableEngine = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB2510)),
    }
    mt.set_handler('struct SCVehicle', '__index', SCVehicle_mt)
    
    return {
        new = CVehicle_new,
    }
end

MODULES['v037r1.CVehiclePool'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.CVehiclePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_VEHICLES = 2000,
        WAITING_LIST_SIZE = 100,
    };
    
    typedef struct SVehicleInfo SVehicleInfo;
    #pragma pack(push, 1)
    struct SVehicleInfo {
        ID m_nId;
        int m_nType;
        SCVector m_position;
        float m_fRotation;
        NUMBER m_nPrimaryColor;
        NUMBER m_nSecondaryColor;
        float m_fHealth;
        char m_nInterior;
        int m_nDoorDamageStatus;
        int m_nPanelDamageStatus;
        char m_nLightDamageStatus;
        bool m_bDoorsLocked;
        bool m_bHasSiren;
    };
    #pragma pack(pop)
    
    typedef struct SCVehiclePool SCVehiclePool;
    #pragma pack(push, 1)
    struct SCVehiclePool {
        int m_nCount;
        struct {
            SVehicleInfo m_entry[100];
            BOOL m_bNotEmpty[100];
        } m_waiting;
        SCVehicle* m_pObject[2000];
        BOOL m_bNotEmpty[2000];
        struct CVehicle* m_pGameObject[2000];
        int pad_6ef4[2000];
        ID m_nLastUndrivenId[2000];
        TICK m_lastUndrivenProcessTick[2000];
        BOOL m_bIsActive[2000];
        BOOL m_bIsDestroyed[2000];
        TICK m_tickWhenDestroyed[2000];
        SCVector m_spawnedAt[2000];
        BOOL m_bNeedsToInitializeLicensePlates;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SVehicleInfo', 0x28)
    shared.validate_size('struct SCVehiclePool', 0x17898)
    
    local CVehiclePool_constructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1AF20)
    local CVehiclePool_destructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1B570)
    local function CVehiclePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCVehiclePool[1]'), CVehiclePool_destructor)
        CVehiclePool_constructor(obj, ...)
        return obj
    end
    
    local SCVehiclePool_mt = {
        UpdateCount = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1AEC0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1AF90)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, char)', sampapi.GetAddress(0x1B010)),
        SetParams = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, bool, bool)', sampapi.GetAddress(0x1B040)),
        Find = ffi.cast('ID(__thiscall*)(SCVehiclePool*, struct CVehicle*)', sampapi.GetAddress(0x1B0A0)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1B0D0)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1B0D0)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B110)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B110)),
        AddToWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*, const SVehicleInfo*)', sampapi.GetAddress(0x1B220)),
        ConstructLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B280)),
        ShutdownLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B2F0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, SVehicleInfo*)', sampapi.GetAddress(0x1B590)),
        SendDestroyNotification = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1B740)),
        ProcessWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B810)),
        Process = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1B8D0)),
        Get = ffi.cast('SCVehicle * (__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1110)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1140)),
    }
    mt.set_handler('struct SCVehiclePool', '__index', SCVehiclePool_mt)
    
    return {
        new = CVehiclePool_new,
    }
end

MODULES['v037r1.Commands'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Commands
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local Default = ffi.cast('CMDPROC', sampapi.GetAddress(0x64910))
    local TestDeathWindow = ffi.cast('CMDPROC', sampapi.GetAddress(0x64930))
    local ToggleCameraTargetLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x64A10))
    local SetChatPageSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x64A20))
    local SetChatFontSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x64AA0))
    local DrawNameTagStatus = ffi.cast('CMDPROC', sampapi.GetAddress(0x65B50))
    local DrawChatTimestamps = ffi.cast('CMDPROC', sampapi.GetAddress(0x64B60))
    local ToggleAudioStreamMessages = ffi.cast('CMDPROC', sampapi.GetAddress(0x64BC0))
    local PrintMemory = ffi.cast('CMDPROC', sampapi.GetAddress(0x64C40))
    local SetFrameLimiter = ffi.cast('CMDPROC', sampapi.GetAddress(0x64C60))
    local ToggleHeadMoves = ffi.cast('CMDPROC', sampapi.GetAddress(0x64CF0))
    local Quit = ffi.cast('CMDPROC', sampapi.GetAddress(0x64D70))
    local CmpStat = ffi.cast('CMDPROC', sampapi.GetAddress(0x64D80))
    local SavePosition = ffi.cast('CMDPROC', sampapi.GetAddress(0x64D90))
    local SavePositionOnly = ffi.cast('CMDPROC', sampapi.GetAddress(0x64F10))
    local PrintCurrentInterior = ffi.cast('CMDPROC', sampapi.GetAddress(0x65360))
    local ToggleObjectsLight = ffi.cast('CMDPROC', sampapi.GetAddress(0x65390))
    local ToggleDebugLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x653B0))
    local SendRconCommand = ffi.cast('CMDPROC', sampapi.GetAddress(0x653C0))
    local Debug = {}
    
    Debug.SetPlayerSkin = ffi.cast('CMDPROC', sampapi.GetAddress(0x65090))
    Debug.CreateVehicle = ffi.cast('CMDPROC', sampapi.GetAddress(0x65100))
    Debug.EnableVehicleSelection = ffi.cast('CMDPROC', sampapi.GetAddress(0x65240))
    Debug.SetWorldWeather = ffi.cast('CMDPROC', sampapi.GetAddress(0x65260))
    Debug.SetWorldTime = ffi.cast('CMDPROC', sampapi.GetAddress(0x652B0))
    local Setup = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x654A0))
    
    return {
        Default = Default,
        TestDeathWindow = TestDeathWindow,
        ToggleCameraTargetLabels = ToggleCameraTargetLabels,
        SetChatPageSize = SetChatPageSize,
        SetChatFontSize = SetChatFontSize,
        DrawNameTagStatus = DrawNameTagStatus,
        DrawChatTimestamps = DrawChatTimestamps,
        ToggleAudioStreamMessages = ToggleAudioStreamMessages,
        PrintMemory = PrintMemory,
        SetFrameLimiter = SetFrameLimiter,
        ToggleHeadMoves = ToggleHeadMoves,
        Quit = Quit,
        CmpStat = CmpStat,
        SavePosition = SavePosition,
        SavePositionOnly = SavePositionOnly,
        PrintCurrentInterior = PrintCurrentInterior,
        ToggleObjectsLight = ToggleObjectsLight,
        ToggleDebugLabels = ToggleDebugLabels,
        SendRconCommand = SendRconCommand,
        Debug = Debug,
        Setup = Setup,
    }
end

MODULES['v037r1.ControllerState'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.ControllerState
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SControllerState SControllerState;
    #pragma pack(push, 1)
    struct SControllerState {
        short int m_sLeftStickX;
        short int m_sLeftStickY;
        union {
            struct {
                unsigned char m_bLeftShoulder1 : 1;
                unsigned char m_bShockButtonL : 1;
                unsigned char m_bButtonCircle : 1;
                unsigned char m_bButtonCross : 1;
                unsigned char m_bButtonTriangle : 1;
                unsigned char m_bButtonSquare : 1;
                unsigned char m_bRightShoulder2 : 1;
                unsigned char m_bRightShoulder1 : 1;
                unsigned char m_bLeftShoulder2 : 1;
                unsigned char m_bShockButtonR : 1;
                unsigned char m_bPedWalk : 1;
                unsigned char m_bRightStickDown : 1;
                unsigned char m_bRightStickUp : 1;
                unsigned char m_bRightStickRight : 1;
                unsigned char m_bRightStickLeft : 1;
            };
            short int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SControllerState', 0x6)
    
end

MODULES['v037r1.Debug'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Debug
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        DEBUG_MODE_VEHICLE_SELECTION = 10,
    };
    ]]
    
    local function RefMode() return ffi.cast('int*', sampapi.GetAddress(0x13BB18))[0] end
    local function RefFirstEntity() return ffi.cast('void**', sampapi.GetAddress(0x13BB1C))[0] end
    local function RefSecondEntity() return ffi.cast('void**', sampapi.GetAddress(0x13BB20))[0] end
    local SetProperties = ffi.cast('void(__cdecl*)(void*, void*, int)', sampapi.GetAddress(0x996E0))
    local Disable = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x99700))
    
    return {
        RefMode = RefMode,
        RefFirstEntity = RefFirstEntity,
        RefSecondEntity = RefSecondEntity,
        SetProperties = SetProperties,
        Disable = Disable,
    }
end

MODULES['v037r1.DebugScript'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.DebugScript
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CObject'
    shared.require 'v037r1.CObjectPool'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        LINE_BUFFER_LENGTH = 256,
    };
    ]]
    
    local function RefPrivateObjectPool() return ffi.cast('SCObjectPool**', sampapi.GetAddress(0x13BB74))[0] end
    local function RefObjectCount() return ffi.cast('unsigned short*', sampapi.GetAddress(0x13BB78))[0] end
    local function RefNewCameraPos() return ffi.cast('SCVector*', sampapi.GetAddress(0x13BB68))[0] end
    local Initialize = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x99FF0))
    local ProcessLine = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x99EE0))
    local GetCommandParams = ffi.cast('char*(__cdecl*)(char*)', sampapi.GetAddress(0x99AF0))
    local CreateVehicle = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x99C50))
    
    return {
        RefPrivateObjectPool = RefPrivateObjectPool,
        RefObjectCount = RefObjectCount,
        RefNewCameraPos = RefNewCameraPos,
        Initialize = Initialize,
        ProcessLine = ProcessLine,
        GetCommandParams = GetCommandParams,
        CreateVehicle = CreateVehicle,
    }
end

MODULES['v037r1.Exception'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Exception
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_EXCEPTIONS = 9,
    };
    ]]
    
    local function RefCount() return ffi.cast('int*', sampapi.GetAddress(0x1118B0))[0] end
    local function RefContextRecord() return ffi.cast('void**', sampapi.GetAddress(0x10D8A8))[0] end
    local function ArrayCrashDialogText() return ffi.cast('char* ', sampapi.GetAddress(0x10D8B0)) end
    local Print = ffi.cast('BOOL(__stdcall*)(int, void*, const char*)', sampapi.GetAddress(0x5CED0))
    local SendCrashReport = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x5CCC0))
    local CrashDialogProc = ffi.cast('BOOL(__stdcall*)(void*, unsigned int, unsigned int, long)', sampapi.GetAddress(0x5CD90))
    local ConstructCrashDialogText = ffi.cast('void(__cdecl*)(BOOL)', sampapi.GetAddress(0x5CAD0))
    local Handler = ffi.cast('long(__stdcall*)(void*)', sampapi.GetAddress(0x5CE90))
    
    return {
        RefCount = RefCount,
        RefContextRecord = RefContextRecord,
        ArrayCrashDialogText = ArrayCrashDialogText,
        Print = Print,
        SendCrashReport = SendCrashReport,
        CrashDialogProc = CrashDialogProc,
        ConstructCrashDialogText = ConstructCrashDialogText,
        Handler = Handler,
    }
end

MODULES['v037r1.GUI'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.GUI
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefResourceMgr() return ffi.cast('CDXUTDialogResourceManager**', sampapi.GetAddress(0x21A180))[0] end
    local function RefGameUi() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x21A184))[0] end
    local function RefScoreboard() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x21A188))[0] end
    local function RefDialog() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x21A190))[0] end
    local function RefClassSelection() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x21A18C))[0] end
    local function RefCursor() return ffi.cast('IDirect3DSurface9**', sampapi.GetAddress(0x21A198))[0] end
    local function RefDevice() return ffi.cast('IDirect3DDevice9**', sampapi.GetAddress(0x21A0A8))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB3FC0))
    local OnLostDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB2980))
    local OnResetDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB2BE0))
    local GameUIEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xB3EE0))
    local ScoreboardEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xB3F20))
    local DialogEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xB3E50))
    local ClassSelectorEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xB3F50))
    
    return {
        RefResourceMgr = RefResourceMgr,
        RefGameUi = RefGameUi,
        RefScoreboard = RefScoreboard,
        RefDialog = RefDialog,
        RefClassSelection = RefClassSelection,
        RefCursor = RefCursor,
        RefDevice = RefDevice,
        Initialize = Initialize,
        OnLostDevice = OnLostDevice,
        OnResetDevice = OnResetDevice,
        GameUIEventHandler = GameUIEventHandler,
        ScoreboardEventHandler = ScoreboardEventHandler,
        DialogEventHandler = DialogEventHandler,
        ClassSelectorEventHandler = ClassSelectorEventHandler,
    }
end

MODULES['v037r1.InputHandler'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.InputHandler
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ANTICHEAT_DETECT_COUNT = 10,
    };
    ]]
    
    local SwitchWindowedMode = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x5D800))
    local function RefPrevWindowProc() return ffi.cast('void**', sampapi.GetAddress(0x119CB8))[0] end
    local function RefAntiCheatDetectCount() return ffi.cast('unsigned int*', sampapi.GetAddress(0x21A130))[0] end
    local WindowProc = ffi.cast('int(__stdcall*)(unsigned int, unsigned int, long)', sampapi.GetAddress(0x5DB40))
    local KeyPressHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x5D850))
    local CharInputHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x5DA80))
    local Initialize = ffi.cast('BOOL(__cdecl*)()', sampapi.GetAddress(0x5E3B0))
    
    return {
        SwitchWindowedMode = SwitchWindowedMode,
        RefPrevWindowProc = RefPrevWindowProc,
        RefAntiCheatDetectCount = RefAntiCheatDetectCount,
        WindowProc = WindowProc,
        KeyPressHandler = KeyPressHandler,
        CharInputHandler = CharInputHandler,
        Initialize = Initialize,
    }
end

MODULES['v037r1.KeyStuff'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.KeyStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefLocalPlayerKeys() return ffi.cast('struct CPad*', sampapi.GetAddress(0x13D2C0))[0] end
    local function ArrayPlayerKeys() return ffi.cast('struct CPad* ', sampapi.GetAddress(0x13D3F8)) end
    local function RefInternalKeys() return ffi.cast('struct CPad**', sampapi.GetAddress(0x1016E8))[0] end
    local function RefDriveByLeft() return ffi.cast('bool**', sampapi.GetAddress(0x1016EC))[0] end
    local function RefDriveByRight() return ffi.cast('bool**', sampapi.GetAddress(0x1016F0))[0] end
    local function RefSavedDriveByLeft() return ffi.cast('bool*', sampapi.GetAddress(0x14D0A0))[0] end
    local function RefSavedDriveByRight() return ffi.cast('bool*', sampapi.GetAddress(0x14D0A1))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA2240))
    local UpdateKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA22A0))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA2260))
    local SetKeys = ffi.cast('void(__cdecl*)(int, const struct CPad*)', sampapi.GetAddress(0xA22E0))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA2260))
    local GetInternalKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA2350))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)(int)', sampapi.GetAddress(0xA2370))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)(int)', sampapi.GetAddress(0xA2370))
    local ResetKeys = ffi.cast('void(__cdecl*)(int)', sampapi.GetAddress(0xA2380))
    local ResetInternalKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA23A0))
    
    return {
        RefLocalPlayerKeys = RefLocalPlayerKeys,
        ArrayPlayerKeys = ArrayPlayerKeys,
        RefInternalKeys = RefInternalKeys,
        RefDriveByLeft = RefDriveByLeft,
        RefDriveByRight = RefDriveByRight,
        RefSavedDriveByLeft = RefSavedDriveByLeft,
        RefSavedDriveByRight = RefSavedDriveByRight,
        Initialize = Initialize,
        UpdateKeys = UpdateKeys,
        ApplyKeys = ApplyKeys,
        SetKeys = SetKeys,
        ApplyKeys = ApplyKeys,
        GetInternalKeys = GetInternalKeys,
        GetKeys = GetKeys,
        GetKeys = GetKeys,
        ResetKeys = ResetKeys,
        ResetInternalKeys = ResetInternalKeys,
    }
end

MODULES['v037r1.RPC'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.RPC
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.CPed'
    shared.require 'v037r1.CPlayerPool'
    shared.require 'v037r1.CObject'
    shared.require 'v037r1.CNetGame'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CLabelPool'
    shared.require 'v037r1.CActorPool'
    shared.require 'v037r1.CActor'
    shared.require 'v037r1.CObjectPool'
    shared.require 'v037r1.CMenuPool'
    shared.require 'v037r1.CMenu'
    shared.require 'v037r1.CTextDrawPool'
    shared.require 'v037r1.CTextDraw'
    shared.require 'v037r1.CGangZonePool'
    shared.require 'v037r1.CPickupPool'
    shared.require 'v037r1.CVehiclePool'
    shared.require 'v037r1.CLocalPlayer'
    shared.require 'v037r1.CPlayerInfo'
    shared.require 'v037r1.CRemotePlayer'
    shared.require 'v037r1.SpecialAction'
    shared.require 'v037r1.ControllerState'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.AimStuff'
    shared.require 'v037r1.Synchronization'
    
    shared.ffi.cdef[[
    typedef struct SDeathNotification SDeathNotification;
    #pragma pack(push, 1)
    struct SDeathNotification {
        unsigned char m_nReason;
        short unsigned int m_nKiller;
    };
    #pragma pack(pop)
    
    typedef struct SSpawn SSpawn;
    #pragma pack(push, 1)
    struct SSpawn {
    };
    #pragma pack(pop)
    
    typedef struct SUpdateVehicleDamage SUpdateVehicleDamage;
    #pragma pack(push, 1)
    struct SUpdateVehicleDamage {
        short unsigned int m_nVehicle;
        unsigned int m_nPanels;
        unsigned int m_nDoors;
        unsigned char m_nLights;
        unsigned char m_nTyres;
    };
    #pragma pack(pop)
    
    typedef struct SClassRequest SClassRequest;
    #pragma pack(push, 1)
    struct SClassRequest {
        int m_nClass;
    };
    #pragma pack(pop)
    
    typedef struct SSpawnRequest SSpawnRequest;
    #pragma pack(push, 1)
    struct SSpawnRequest {
    };
    #pragma pack(pop)
    
    typedef struct SInteriorChangeNotification SInteriorChangeNotification;
    #pragma pack(push, 1)
    struct SInteriorChangeNotification {
        unsigned char m_nId;
    };
    #pragma pack(pop)
    
    typedef struct SEnterVehicleNotification SEnterVehicleNotification;
    #pragma pack(push, 1)
    struct SEnterVehicleNotification {
        short unsigned int m_nVehicle;
        bool m_bPassenger;
    };
    #pragma pack(pop)
    
    typedef struct SExitVehicleNotification SExitVehicleNotification;
    #pragma pack(push, 1)
    struct SExitVehicleNotification {
        short unsigned int m_nVehicle;
    };
    #pragma pack(pop)
    
    typedef struct SUpdatePlayersInfo SUpdatePlayersInfo;
    #pragma pack(push, 1)
    struct SUpdatePlayersInfo {
    };
    #pragma pack(pop)
    
    typedef struct SClickPlayer SClickPlayer;
    #pragma pack(push, 1)
    struct SClickPlayer {
        short unsigned int m_nPlayer;
        char m_nSource;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SDeathNotification', 0x3)
    shared.validate_size('struct SSpawn', 0x1)
    shared.validate_size('struct SUpdateVehicleDamage', 0xc)
    shared.validate_size('struct SClassRequest', 0x4)
    shared.validate_size('struct SSpawnRequest', 0x1)
    shared.validate_size('struct SInteriorChangeNotification', 0x1)
    shared.validate_size('struct SEnterVehicleNotification', 0x3)
    shared.validate_size('struct SExitVehicleNotification', 0x2)
    shared.validate_size('struct SUpdatePlayersInfo', 0x1)
    shared.validate_size('struct SClickPlayer', 0x3)
    
    local Incoming = {}
    
    local Outcoming = {}
    
    local AimStuff = {}
    
    local Synchronization = {}
    
    return {
        Incoming = Incoming,
        Outcoming = Outcoming,
        AimStuff = AimStuff,
        Synchronization = Synchronization,
    }
end

MODULES['v037r1.Scripting'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Scripting
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SOpcodeInfo SOpcodeInfo;
    #pragma pack(push, 2)
    struct SOpcodeInfo {
        short unsigned int m_wOpCode;
        char m_szParams[16];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOpcodeInfo', 0x12)
    
    local function RefThread() return ffi.cast('SCRunningScript**', sampapi.GetAddress(0x216048))[0] end
    local function ArrayBuffer() return ffi.cast('unsigned char* ', sampapi.GetAddress(0x215F48)) end
    local function RefLastUsedOpcode() return ffi.cast('unsigned long*', sampapi.GetAddress(0x21604C))[0] end
    local function ArrayThreadLocals() return ffi.cast('unsigned long** ', sampapi.GetAddress(0x215F00)) end
    local function RefLocalDebug() return ffi.cast('BOOL*', sampapi.GetAddress(0x216050))[0] end
    local function RefProcessOneCommand() return ffi.cast('SProcessOneCommandFn*', sampapi.GetAddress(0x1023C4))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xABF10))
    local ExecBuffer = ffi.cast('int(__cdecl*)()', sampapi.GetAddress(0xABC90))
    -- FunctionProcessCommand = ...
    
    return {
        RefThread = RefThread,
        ArrayBuffer = ArrayBuffer,
        RefLastUsedOpcode = RefLastUsedOpcode,
        ArrayThreadLocals = ArrayThreadLocals,
        RefLocalDebug = RefLocalDebug,
        RefProcessOneCommand = RefProcessOneCommand,
        Initialize = Initialize,
        ExecBuffer = ExecBuffer,
    }
end

MODULES['v037r1.Settings'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Settings
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        SETTINGS_STRING_LEN = 256,
    };
    
    typedef struct SSettings SSettings;
    #pragma pack(push, 1)
    struct SSettings {
        BOOL m_bDebugMode;
        BOOL m_bOnlineGame;
        BOOL m_bWindowedMode;
        char m_szPass[257];
        char m_szHost[257];
        char m_szPort[257];
        char m_szNick[257];
        char m_szDebugScript[257];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SSettings', 0x511)
    
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB2FF0))
    local GetFromCommandLine = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xB28F0))
    local GetFromQuotes = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xB2940))
    
    local function RefSettings() return ffi.cast('SSettings*', sampapi.GetAddress(0x219760))[0] end
    
    return {
        Initialize = Initialize,
        GetFromCommandLine = GetFromCommandLine,
        GetFromQuotes = GetFromQuotes,
        RefSettings = RefSettings,
    }
end

MODULES['v037r1.SpecialAction'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.SpecialAction
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum SSpecialAction {
        SPECIAL_ACTION_NONE = 0,
        SPECIAL_ACTION_DUCK = 1,
        SPECIAL_ACTION_USEJETPACK = 2,
        SPECIAL_ACTION_ENTER_VEHICLE = 3,
        SPECIAL_ACTION_EXIT_VEHICLE = 4,
        SPECIAL_ACTION_DANCE1 = 5,
        SPECIAL_ACTION_DANCE2 = 6,
        SPECIAL_ACTION_DANCE3 = 7,
        SPECIAL_ACTION_DANCE4 = 8,
        SPECIAL_ACTION_HANDSUP = 9,
        SPECIAL_ACTION_USECELLPHONE = 10,
        SPECIAL_ACTION_SITTING = 11,
        SPECIAL_ACTION_STOPUSECELLPHONE = 12,
        SPECIAL_ACTION_DRINK_BEER = 20,
        SPECIAL_ACTION_SMOKE_CIGGY = 21,
        SPECIAL_ACTION_DRINK_WINE = 22,
        SPECIAL_ACTION_DRINK_SPRUNK = 23,
        SPECIAL_ACTION_CUFFED = 24,
        SPECIAL_ACTION_CARRY = 25,
        SPECIAL_ACTION_URINATING = 68,
    };
    typedef enum SSpecialAction SSpecialAction;
    ]]
    
end

MODULES['v037r1.Synchronization'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.Synchronization
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v037r1.Animation'
    shared.require 'v037r1.ControllerState'
    
    shared.ffi.cdef[[
    typedef struct SOnfootData SOnfootData;
    #pragma pack(push, 1)
    struct SOnfootData {
        SControllerState m_controllerState;
        SCVector m_position;
        float m_fQuaternion[4];
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nSpecialAction;
        SCVector m_speed;
        SCVector m_surfingOffset;
        ID m_nSurfingVehicleId;
        SAnimation m_animation;
    };
    #pragma pack(pop)
    
    typedef struct SIncarData SIncarData;
    #pragma pack(push, 1)
    struct SIncarData {
        ID m_nVehicle;
        SControllerState m_controllerState;
        float m_fQuaternion[4];
        SCVector m_position;
        SCVector m_speed;
        float m_fHealth;
        unsigned char m_nDriverHealth;
        unsigned char m_nDriverArmor;
        unsigned char m_nCurrentWeapon;
        bool m_bSirenEnabled;
        bool m_bLandingGear;
        ID m_nTrailerId;
        union {
            short unsigned int m_aHydraThrustAngle[2];
            float m_fTrainSpeed;
        };
    };
    #pragma pack(pop)
    
    enum SWeaponState {
        WS_NO_BULLETS = 0,
        WS_LAST_BULLET = 1,
        WS_MORE_BULLETS = 2,
        WS_RELOADING = 3,
    };
    typedef enum SWeaponState SWeaponState;
    
    typedef struct SAimData SAimData;
    #pragma pack(push, 1)
    struct SAimData {
        unsigned char m_nCameraMode;
        SCVector m_aimf1;
        SCVector m_aimPos;
        float m_fAimZ;
        unsigned char m_nCameraExtZoom : 6;
        unsigned char m_nWeaponState : 2;
        char m_nAspectRatio;
    };
    #pragma pack(pop)
    
    typedef struct STrailerData STrailerData;
    #pragma pack(push, 1)
    struct STrailerData {
        ID m_nId;
        SCVector m_position;
        float m_fQuaternion[4];
        SCVector m_speed;
        SCVector m_turnSpeed;
    };
    #pragma pack(pop)
    
    typedef struct SPassengerData SPassengerData;
    #pragma pack(push, 1)
    struct SPassengerData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SUnoccupiedData SUnoccupiedData;
    #pragma pack(push, 1)
    struct SUnoccupiedData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        SCVector m_roll;
        SCVector m_direction;
        SCVector m_position;
        SCVector m_speed;
        SCVector m_turnSpeed;
        float m_fHealth;
    };
    #pragma pack(pop)
    
    typedef struct SBulletData SBulletData;
    #pragma pack(push, 1)
    struct SBulletData {
        unsigned char m_nTargetType;
        ID m_nTargetId;
        SCVector m_origin;
        SCVector m_target;
        SCVector m_center;
        unsigned char m_nWeapon;
    };
    #pragma pack(pop)
    
    typedef struct SSpectatorData SSpectatorData;
    #pragma pack(push, 1)
    struct SSpectatorData {
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SStatsData SStatsData;
    #pragma pack(push, 1)
    struct SStatsData {
        int m_nMoney;
        int m_nDrunkLevel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOnfootData', 0x44)
    shared.validate_size('struct SIncarData', 0x3f)
    shared.validate_size('struct SAimData', 0x1f)
    shared.validate_size('struct STrailerData', 0x36)
    shared.validate_size('struct SPassengerData', 0x18)
    shared.validate_size('struct SUnoccupiedData', 0x43)
    shared.validate_size('struct SBulletData', 0x28)
    shared.validate_size('struct SSpectatorData', 0x12)
    shared.validate_size('struct SStatsData', 0x8)
    
    -- CompressAspectRatio = ...
    -- DecompressAspectRatio = ...
    -- CompressCameraExtZoom = ...
    -- DecompressCameraExtZoom = ...
end

MODULES['v037r1.VehicleSelection'] = function()
    local __ver = 'v037r1'
    -- SOURCE MODULE: v037r1.VehicleSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r1.CEntity'
    shared.require 'v037r1.CVehicle'
    shared.require 'v037r1.KeyStuff'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r1.CCamera'
    
    local function RefCamera() return ffi.cast('SCCamera**', sampapi.GetAddress(0x13BA7C))[0] end
    local function RefVehicle() return ffi.cast('SCVehicle**', sampapi.GetAddress(0x13BB64))[0] end
    local function RefControls() return ffi.cast('struct CPad**', sampapi.GetAddress(0x13BA78))[0] end
    local function RefInitialized() return ffi.cast('BOOL*', sampapi.GetAddress(0x13BB60))[0] end
    local function RefSelectedModel() return ffi.cast('int*', sampapi.GetAddress(0x1014B4))[0] end
    local ResetVehicle = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x99710))
    local Process = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x99AD0))
    local KeyStuff = {}
    
    return {
        RefCamera = RefCamera,
        RefVehicle = RefVehicle,
        RefControls = RefControls,
        RefInitialized = RefInitialized,
        RefSelectedModel = RefSelectedModel,
        ResetVehicle = ResetVehicle,
        Process = Process,
        KeyStuff = KeyStuff,
    }
end

MODULES['v037r3.AimStuff'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.AimStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SAim SAim;
    #pragma pack(push, 1)
    struct SAim {
        SCVector front;
        SCVector source;
        SCVector sourceBeforeLookBehind;
        SCVector up;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAim', 0x30)
    
    local function RefLocalPlayerCameraExtZoom() return ffi.cast('float*', sampapi.GetAddress(0x143D20))[0] end
    local function RefLocalPlayerAspectRatio() return ffi.cast('float*', sampapi.GetAddress(0x1468D8))[0] end
    local function RefInternalCameraExtZoom() return ffi.cast('float**', sampapi.GetAddress(0x1039BC))[0] end
    local function RefInternalAspectRatio() return ffi.cast('float**', sampapi.GetAddress(0x1039B8))[0] end
    local function ArrayCameraExtZoom() return ffi.cast('float* ', sampapi.GetAddress(0x143E00)) end
    local function ArrayAspectRatio() return ffi.cast('float* ', sampapi.GetAddress(0x146908)) end
    local function ArrayCameraMode() return ffi.cast('char* ', sampapi.GetAddress(0x143D28)) end
    local function RefInternalCameraMode() return ffi.cast('char**', sampapi.GetAddress(0x11395C))[0] end
    local function RefLocalPlayerAim() return ffi.cast('SAim*', sampapi.GetAddress(0x144148))[0] end
    local function ArrayPlayerAim() return ffi.cast('SAim* ', sampapi.GetAddress(0x144178)) end
    local function RefInternalAim() return ffi.cast('SAim**', sampapi.GetAddress(0x1039B0))[0] end
    local UpdateCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C0B0))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C0D0))
    local SetCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)(NUMBER, float, float)', sampapi.GetAddress(0x9C0F0))
    local GetAspectRatio = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C110))
    local GetCameraExtZoom = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C120))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C0D0))
    local SetCameraMode = ffi.cast('void(__stdcall*)(char, NUMBER)', sampapi.GetAddress(0x9C180))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C1A0))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C1A0))
    local Initialize = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C1C0))
    local UpdateAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C230))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C250))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x9C270))
    local SetAim = ffi.cast('void(__stdcall*)(int, const SAim*)', sampapi.GetAddress(0x9C280))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C250))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x9C270))
    
    return {
        RefLocalPlayerCameraExtZoom = RefLocalPlayerCameraExtZoom,
        RefLocalPlayerAspectRatio = RefLocalPlayerAspectRatio,
        RefInternalCameraExtZoom = RefInternalCameraExtZoom,
        RefInternalAspectRatio = RefInternalAspectRatio,
        ArrayCameraExtZoom = ArrayCameraExtZoom,
        ArrayAspectRatio = ArrayAspectRatio,
        ArrayCameraMode = ArrayCameraMode,
        RefInternalCameraMode = RefInternalCameraMode,
        RefLocalPlayerAim = RefLocalPlayerAim,
        ArrayPlayerAim = ArrayPlayerAim,
        RefInternalAim = RefInternalAim,
        UpdateCameraExtZoomAndAspectRatio = UpdateCameraExtZoomAndAspectRatio,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraExtZoomAndAspectRatio = SetCameraExtZoomAndAspectRatio,
        GetAspectRatio = GetAspectRatio,
        GetCameraExtZoom = GetCameraExtZoom,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraMode = SetCameraMode,
        GetCameraMode = GetCameraMode,
        GetCameraMode = GetCameraMode,
        Initialize = Initialize,
        UpdateAim = UpdateAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
        SetAim = SetAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
    }
end

MODULES['v037r3.Animation'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Animation
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SAnimation SAnimation;
    #pragma pack(push, 1)
    struct SAnimation {
        union {
            struct {
                short unsigned int m_nId : 16;
                unsigned char m_nFramedelta : 8;
                unsigned char m_nLoopA : 1;
                unsigned char m_nLockX : 1;
                unsigned char m_nLockY : 1;
                unsigned char m_nLockF : 1;
                unsigned char m_nTime : 2;
            };
            int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAnimation', 0x4)
    
end

MODULES['v037r3.CActor'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CActor
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCActor SCActor;
    #pragma pack(push, 1)
    struct SCActor : SCEntity {
        struct CPed* m_pGamePed;
        GTAREF m_marker;
        GTAREF m_arrow;
        bool m_bNeedsToCreateMarker;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCActor', 0x56)
    
    local CActor_constructor = ffi.cast('void(__thiscall*)(SCActor*, int, SCVector, float)', 0x9BBA0)
    local function CActor_new(...)
        local obj = ffi.new('struct SCActor[1]')
        CActor_constructor(obj, ...)
        return obj
    end
    
    local SCActor_mt = {
        Destroy = ffi.cast('void(__thiscall*)(SCActor*)', sampapi.GetAddress(0x9BCF0)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCActor*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0x9BD50)),
        SetRotation = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x9BE60)),
        GetHealth = ffi.cast('float(__thiscall*)(SCActor*)', sampapi.GetAddress(0x9BEA0)),
        SetHealth = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x9BEC0)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCActor*, bool)', sampapi.GetAddress(0x9BFF0)),
    }
    mt.set_handler('struct SCActor', '__index', SCActor_mt)
    
    return {
        new = CActor_new,
    }
end

MODULES['v037r3.CActorPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CActorPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CActor'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SActorInfo SActorInfo;
    #pragma pack(push, 1)
    struct SActorInfo {
        ID m_nId;
        int m_nModel;
        SCVector m_position;
        float m_fRotation;
        float m_fHealth;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    
    enum {
        MAX_ACTORS = 1000,
    };
    
    typedef struct SCActorPool SCActorPool;
    #pragma pack(push, 1)
    struct SCActorPool {
        int m_nLargestId;
        SCActor* m_pObject[1000];
        BOOL m_bNotEmpty[1000];
        struct CPed* m_pGameObject[1000];
        int pad_2ee4[1000];
        int pad_3e84[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SActorInfo', 0x1b)
    shared.validate_size('struct SCActorPool', 0x4e24)
    
    local CActorPool_constructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x16B0)
    local CActorPool_destructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x18D0)
    local function CActorPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCActorPool[1]'), CActorPool_destructor)
        CActorPool_constructor(obj, ...)
        return obj
    end
    
    local SCActorPool_mt = {
        Get = ffi.cast('SCActor * (__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1600)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1630)),
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCActorPool*)', sampapi.GetAddress(0x1650)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x16E0)),
        Find = ffi.cast('ID(__thiscall*)(SCActorPool*, struct CPed*)', sampapi.GetAddress(0x18A0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCActorPool*, SActorInfo*)', sampapi.GetAddress(0x18F0)),
    }
    mt.set_handler('struct SCActorPool', '__index', SCActorPool_mt)
    
    return {
        new = CActorPool_new,
    }
end

MODULES['v037r3.CAudio'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CAudio
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SSoundId {
        SOUND_OFF = 0,
        SOUND_DISABLE_OUTDOOR_AMBIENCE_TRACK = 1,
    };
    typedef enum SSoundId SSoundId;
    
    typedef struct SCAudio SCAudio;
    #pragma pack(push, 1)
    struct SCAudio {
        BOOL m_bSoundLoaded;
        bool m_bOutdoorAmbienceTrackDisabled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudio', 0x5)
    
    local SCAudio_mt = {
        GetRadioStation = ffi.cast('int(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA1AE0)),
        StartRadio = ffi.cast('void(__thiscall*)(SCAudio*, int)', sampapi.GetAddress(0xA1B10)),
        StopRadio = ffi.cast('void(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA1B30)),
        GetRadioVolume = ffi.cast('float(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA1B50)),
        StopOutdoorAmbienceTrack = ffi.cast('void(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA1B60)),
        SetOutdoorAmbienceTrack = ffi.cast('void(__thiscall*)(SCAudio*, int)', sampapi.GetAddress(0xA1B70)),
        Play = ffi.cast('void(__thiscall*)(SCAudio*, int, SCVector)', sampapi.GetAddress(0xA1B90)),
        IsOutdoorAmbienceTrackDisabled = ffi.cast('bool(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA1C70)),
    }
    mt.set_handler('struct SCAudio', '__index', SCAudio_mt)
end

MODULES['v037r3.CAudioStream'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CAudioStream
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        AUDIOSTREAM_MAX_STRING = 256,
    };
    
    typedef struct SCAudioStream SCAudioStream;
    #pragma pack(push, 1)
    struct SCAudioStream {
        bool m_bInitialized;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudioStream', 0x1)
    
    local function RefStream() return ffi.cast('int*', sampapi.GetAddress(0x12E68C))[0] end
    local function RefIsPlaying() return ffi.cast('bool*', sampapi.GetAddress(0x12E690))[0] end
    local function RefPosition() return ffi.cast('SCVector*', sampapi.GetAddress(0x12E694))[0] end
    local function RefIs3d() return ffi.cast('bool*', sampapi.GetAddress(0x12E6A0))[0] end
    local function ArrayIcyUrl() return ffi.cast('char* ', sampapi.GetAddress(0x12E588)) end
    local function ArrayInfo() return ffi.cast('char* ', sampapi.GetAddress(0x12E480)) end
    local function ArrayUrl() return ffi.cast('char* ', sampapi.GetAddress(0x12E378)) end
    local function RefNeedsToDestroy() return ffi.cast('bool*', sampapi.GetAddress(0x1027BA))[0] end
    local function RefRadius() return ffi.cast('float*', sampapi.GetAddress(0x1027BC))[0] end
    local function ArrayIcyName() return ffi.cast('char* ', sampapi.GetAddress(0x12E270)) end
    local ConstructInfo = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x65E50))
    local SyncProc = ffi.cast('void(__stdcall*)(int, int, int, void*)', sampapi.GetAddress(0x65F80))
    local Process = ffi.cast('void(__cdecl*)(void*)', sampapi.GetAddress(0x65F90))
    
    local SCAudioStream_mt = {
        Reset = ffi.cast('BOOL(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x65D10)),
        Stop = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, bool)', sampapi.GetAddress(0x65DF0)),
        Play = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, const char*, SCVector, float, bool)', sampapi.GetAddress(0x661F0)),
        ControlGameRadio = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x66310)),
        DrawInfo = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x66340)),
    }
    mt.set_handler('struct SCAudioStream', '__index', SCAudioStream_mt)
    
    local function RefAudioStream() return ffi.cast('SCAudioStream**', sampapi.GetAddress(0x26E8D4))[0] end
    
    return {
        RefStream = RefStream,
        RefIsPlaying = RefIsPlaying,
        RefPosition = RefPosition,
        RefIs3d = RefIs3d,
        ArrayIcyUrl = ArrayIcyUrl,
        ArrayInfo = ArrayInfo,
        ArrayUrl = ArrayUrl,
        RefNeedsToDestroy = RefNeedsToDestroy,
        RefRadius = RefRadius,
        ArrayIcyName = ArrayIcyName,
        ConstructInfo = ConstructInfo,
        SyncProc = SyncProc,
        Process = Process,
        RefAudioStream = RefAudioStream,
    }
end

MODULES['v037r3.CCamera'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CCamera
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCCamera SCCamera;
    #pragma pack(push, 1)
    struct SCCamera {
        SCEntity* m_pAttachedTo;
        SCMatrix* m_pMatrix;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCCamera', 0x8)
    
    local CCamera_constructor = ffi.cast('void(__thiscall*)(SCCamera*)', 0x9F850)
    local CCamera_destructor = ffi.cast('void(__thiscall*)(SCCamera*)', 0x9F860)
    local function CCamera_new(...)
        local obj = ffi.gc(ffi.new('struct SCCamera[1]'), CCamera_destructor)
        CCamera_constructor(obj, ...)
        return obj
    end
    
    local SCCamera_mt = {
        Fade = ffi.cast('void(__thiscall*)(SCCamera*, BOOL)', sampapi.GetAddress(0x9CD30)),
        GetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix*)', sampapi.GetAddress(0x9CD50)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix)', sampapi.GetAddress(0x9CDD0)),
        TakeControl = ffi.cast('void(__thiscall*)(SCCamera*, struct CEntity*, short, short)', sampapi.GetAddress(0x9CE60)),
        SetMoveVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)', sampapi.GetAddress(0x9CE80)),
        SetTrackVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)', sampapi.GetAddress(0x9CEF0)),
        Attach = ffi.cast('void(__thiscall*)(SCCamera*, SCEntity*)', sampapi.GetAddress(0x9CF50)),
        SetToOwner = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9CFA0)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCCamera*, SCVector*)', sampapi.GetAddress(0x9CFF0)),
        Restore = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9D030)),
        Set = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, SCVector)', sampapi.GetAddress(0x9D070)),
        PointAt = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, int)', sampapi.GetAddress(0x9D0D0)),
        Detach = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9D120)),
    }
    mt.set_handler('struct SCCamera', '__index', SCCamera_mt)
    
    return {
        new = CCamera_new,
    }
end

MODULES['v037r3.CChat'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CChat
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r3.CFont'
    shared.require 'v037r3.CFonts'
    
    shared.ffi.cdef[[
    enum SEntryType {
        ENTRY_TYPE_NONE = 0,
        ENTRY_TYPE_CHAT = 2,
        ENTRY_TYPE_INFO = 4,
        ENTRY_TYPE_DEBUG = 8,
    };
    typedef enum SEntryType SEntryType;
    
    enum SDisplayMode {
        DISPLAY_MODE_OFF = 0,
        DISPLAY_MODE_NOSHADOW = 1,
        DISPLAY_MODE_NORMAL = 2,
    };
    typedef enum SDisplayMode SDisplayMode;
    
    enum {
        MAX_MESSAGES = 100,
    };
    
    typedef struct SChatEntry SChatEntry;
    #pragma pack(push, 1)
    struct SChatEntry {
        int m_timestamp;
        char m_szPrefix[28];
        char m_szText[144];
        char unused[64];
        int m_nType;
        D3DCOLOR m_textColor;
        D3DCOLOR m_prefixColor;
    };
    #pragma pack(pop)
    
    typedef struct SCChat SCChat;
    #pragma pack(push, 1)
    struct SCChat {
        unsigned int m_nPageSize;
        char* m_szLastMessage;
        int m_nMode;
        bool m_bTimestamps;
        BOOL m_bDoesLogExist;
        char m_szLogPath[261];
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        struct CDXUTScrollBar* m_pScrollbar;
        D3DCOLOR m_textColor;
        D3DCOLOR m_infoColor;
        D3DCOLOR m_debugColor;
        long int m_nWindowBottom;
        SChatEntry m_entry[100];
        SCFonts* m_pFontRenderer;
        struct ID3DXSprite* m_pTextSprite;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bRenderToSurface;
        struct ID3DXRenderToSurface* m_pRenderToSurface;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        int pad_[2];
        BOOL m_bRedraw;
        long int m_nScrollbarPos;
        long int m_nCharHeight;
        long int m_nTimestampWidth;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SChatEntry', 0xfc)
    shared.validate_size('struct SCChat', 0x63ea)
    
    local function RefChat() return ffi.cast('SCChat**', sampapi.GetAddress(0x26E8C8))[0] end
    local CChat_constructor = ffi.cast('void(__thiscall*)(SCChat*, IDirect3DDevice9*, SCFonts*, const char*)', 0x67C00)
    local function CChat_new(...)
        local obj = ffi.new('struct SCChat[1]')
        CChat_constructor(obj, ...)
        return obj
    end
    
    local SCChat_mt = {
        GetMode = ffi.cast('int(__thiscall*)(SCChat*)', sampapi.GetAddress(0x60B40)),
        SwitchMode = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x60B50)),
        RecalcFontSize = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x669A0)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66A20)),
        UpdateScrollbar = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66A80)),
        SetPageSize = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x66B20)),
        PageUp = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66B50)),
        PageDown = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66BB0)),
        ScrollToBottom = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66C10)),
        Scroll = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x66C40)),
        FilterOutInvalidChars = ffi.cast('void(__thiscall*)(SCChat*, char*)', sampapi.GetAddress(0x66CA0)),
        PushBack = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x66CD0)),
        RenderEntry = ffi.cast('void(__thiscall*)(SCChat*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x66CF0)),
        Log = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*)', sampapi.GetAddress(0x67050)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCChat*, CDXUTDialog*)', sampapi.GetAddress(0x67120)),
        Render = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x671C0)),
        AddEntry = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*, D3DCOLOR, D3DCOLOR)', sampapi.GetAddress(0x67460)),
        Draw = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67680)),
        RenderToSurface = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67750)),
        AddChatMessage = ffi.cast('void(__thiscall*)(SCChat*, const char*, D3DCOLOR, const char*)', sampapi.GetAddress(0x678A0)),
        AddMessage = ffi.cast('void(__thiscall*)(SCChat*, D3DCOLOR, const char*)', sampapi.GetAddress(0x679F0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67A50)),
    }
    mt.set_handler('struct SCChat', '__index', SCChat_mt)
    
    return {
        RefChat = RefChat,
        new = CChat_new,
    }
end

MODULES['v037r3.CChatBubble'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CChatBubble
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SPlayer SPlayer;
    #pragma pack(push, 1)
    struct SPlayer {
        BOOL m_bExists;
        char m_szText[256];
        int m_creationTick;
        int m_lifeSpan;
        D3DCOLOR m_color;
        float m_fDrawDistance;
        int m_nMaxLineLength;
    };
    #pragma pack(pop)
    
    typedef struct SCChatBubble SCChatBubble;
    #pragma pack(push, 1)
    struct SCChatBubble {
        SPlayer m_player[1004];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPlayer', 0x118)
    shared.validate_size('struct SCChatBubble', 0x44a20)
    
    local CChatBubble_constructor = ffi.cast('void(__thiscall*)(SCChatBubble*)', 0x66670)
    local function CChatBubble_new(...)
        local obj = ffi.new('struct SCChatBubble[1]')
        CChatBubble_constructor(obj, ...)
        return obj
    end
    
    local SCChatBubble_mt = {
        Add = ffi.cast('void(__thiscall*)(SCChatBubble*, ID, const char*, D3DCOLOR, float, int)', sampapi.GetAddress(0x666A0)),
        Draw = ffi.cast('void(__thiscall*)(SCChatBubble*)', sampapi.GetAddress(0x66760)),
    }
    mt.set_handler('struct SCChatBubble', '__index', SCChatBubble_mt)
    
    local function RefChatBubble() return ffi.cast('SCChatBubble**', sampapi.GetAddress(0x26E8C0))[0] end
    
    return {
        new = CChatBubble_new,
        RefChatBubble = RefChatBubble,
    }
end

MODULES['v037r3.CConfig'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CConfig
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ENTRIES = 512,
        MAX_ENTRY_NAME = 40,
    };
    
    enum SValueType {
        VALUE_TYPE_NONE = 0,
        VALUE_TYPE_INT = 1,
        VALUE_TYPE_STRING = 2,
        VALUE_TYPE_FLOAT = 3,
    };
    typedef enum SValueType SValueType;
    
    typedef struct SConfigEntry SConfigEntry;
    #pragma pack(push, 1)
    struct SConfigEntry {
        char m_szName[41];
        BOOL m_bReadOnly;
        int m_nType;
        int m_nValue;
        float m_fValue;
        char* m_szValue;
    };
    #pragma pack(pop)
    
    typedef struct SCConfig SCConfig;
    #pragma pack(push, 1)
    struct SCConfig {
        SConfigEntry m_entry[512];
        BOOL m_bNotEmpty[512];
        char m_szFilename[261];
        int m_nFirstFree;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SConfigEntry', 0x3d)
    shared.validate_size('struct SCConfig', 0x8309)
    
    local CConfig_constructor = ffi.cast('void(__thiscall*)(SCConfig*, const char*)', 0x65C70)
    local CConfig_destructor = ffi.cast('void(__thiscall*)(SCConfig*)', 0x65490)
    local function CConfig_new(...)
        local obj = ffi.gc(ffi.new('struct SCConfig[1]'), CConfig_destructor)
        CConfig_constructor(obj, ...)
        return obj
    end
    
    local SCConfig_mt = {
        FindFirstFree = ffi.cast('void(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x654D0)),
        GetIndex = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65520)),
        DoesExist = ffi.cast('bool(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x655C0)),
        CreateEntry = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x655E0)),
        GetIntValue = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x656A0)),
        GetStringValue = ffi.cast('const char*(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x656D0)),
        GetFloatValue = ffi.cast('float(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65700)),
        Free = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65730)),
        GetValueType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65790)),
        GetEntry = ffi.cast('SConfigEntry * (__thiscall*)(SCConfig*, int)', sampapi.GetAddress(0x657C0)),
        GetType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x657F0)),
        Save = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x65860)),
        WriteIntValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, int, BOOL)', sampapi.GetAddress(0x65910)),
        WriteStringValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, const char*, BOOL)', sampapi.GetAddress(0x65970)),
        WriteFloatValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, float, BOOL)', sampapi.GetAddress(0x65A10)),
        Write = ffi.cast('void(__thiscall*)(SCConfig*, const char*, char*)', sampapi.GetAddress(0x65A70)),
        Load = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x65B00)),
    }
    mt.set_handler('struct SCConfig', '__index', SCConfig_mt)
    
    local function RefConfig() return ffi.cast('SCConfig**', sampapi.GetAddress(0x26E8C4))[0] end
    
    return {
        new = CConfig_new,
        RefConfig = RefConfig,
    }
end

MODULES['v037r3.CDeathWindow'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CDeathWindow
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum {
        MAX_DEATHMESSAGES = 5,
    };
    
    typedef struct SCDeathWindow SCDeathWindow;
    #pragma pack(push, 1)
    struct SCDeathWindow {
        BOOL m_bEnabled;
        struct {
            char m_szKiller[25];
            char m_szVictim[25];
            D3DCOLOR m_killerColor;
            D3DCOLOR m_victimColor;
            char m_nWeapon;
        } m_entry[5];
        int m_nLongestNickWidth;
        int m_position[2];
        struct ID3DXFont* m_pFont;
        struct ID3DXFont* m_pWeaponFont1;
        struct ID3DXFont* m_pWeaponFont2;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bAuxFontInitialized;
        struct ID3DXFont* m_pAuxFont1;
        struct ID3DXFont* m_pAuxFont2;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDeathWindow', 0x157)
    
    local CDeathWindow_constructor = ffi.cast('void(__thiscall*)(SCDeathWindow*, IDirect3DDevice9*)', 0x69EE0)
    local CDeathWindow_destructor = ffi.cast('void(__thiscall*)(SCDeathWindow*)', 0x693D0)
    local function CDeathWindow_new(...)
        local obj = ffi.gc(ffi.new('struct SCDeathWindow[1]'), CDeathWindow_destructor)
        CDeathWindow_constructor(obj, ...)
        return obj
    end
    
    local SCDeathWindow_mt = {
        InitializeAuxFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x69440)),
        PushBack = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x694B0)),
        DrawText = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR, int)', sampapi.GetAddress(0x694D0)),
        DrawWeaponSprite = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x695D0)),
        GetWeaponSpriteRectSize = ffi.cast('void(__thiscall*)(SCDeathWindow*, void*)', sampapi.GetAddress(0x69660)),
        GetWeaponSpriteId = ffi.cast('const char*(__thiscall*)(SCDeathWindow*, char)', sampapi.GetAddress(0x696E0)),
        ResetFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x699E0)),
        Draw = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x69B70)),
        AddEntry = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x69E60)),
        AddMessage = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x69F40)),
    }
    mt.set_handler('struct SCDeathWindow', '__index', SCDeathWindow_mt)
    
    local function RefDeathWindow() return ffi.cast('SCDeathWindow**', sampapi.GetAddress(0x26E8D0))[0] end
    
    return {
        new = CDeathWindow_new,
        RefDeathWindow = RefDeathWindow,
    }
end

MODULES['v037r3.CDialog'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum SDialogType {
        DIALOG_MESSAGEBOX = 0,
        DIALOG_INPUT = 1,
        DIALOG_LIST = 2,
        DIALOG_PASSWORD = 3,
        DIALOG_TABLIST = 4,
        DIALOG_HEADERSLIST = 5,
    };
    typedef enum SDialogType SDialogType;
    
    typedef struct SCDialog SCDialog;
    #pragma pack(push, 1)
    struct SCDialog {
        struct IDirect3DDevice9* m_pDevice;
        long unsigned int m_position[2];
        long unsigned int m_size[2];
        long unsigned int m_buttonOffset[2];
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        struct CDXUTIMEEditBox* m_pEditbox;
        BOOL m_bIsActive;
        int m_nType;
        unsigned int m_nId;
        char* m_szText;
        long unsigned int m_textSize[2];
        char m_szCaption[65];
        BOOL m_bServerside;
        char pad[536];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDialog', 0x29d)
    
    local CDialog_constructor = ffi.cast('void(__thiscall*)(SCDialog*, IDirect3DDevice9*)', 0x6ED30)
    local function CDialog_new(...)
        local obj = ffi.new('struct SCDialog[1]')
        CDialog_constructor(obj, ...)
        return obj
    end
    
    local SCDialog_mt = {
        GetScreenRect = ffi.cast('void(__thiscall*)(SCDialog*, SCRect*)', sampapi.GetAddress(0x6EF60)),
        GetTextScreenLength = ffi.cast('int(__thiscall*)(SCDialog*, const char*)', sampapi.GetAddress(0x6EF90)),
        Hide = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6F110)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCDialog*, CDXUTDialog*)', sampapi.GetAddress(0x6F2D0)),
        Show = ffi.cast('void(__thiscall*)(SCDialog*, int, int, const char*, const char*, const char*, const char*, BOOL)', sampapi.GetAddress(0x6F8C0)),
        Close = ffi.cast('void(__thiscall*)(SCDialog*, char)', sampapi.GetAddress(0x6FF40)),
        Draw = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6F140)),
    }
    mt.set_handler('struct SCDialog', '__index', SCDialog_mt)
    
    local function RefDialog() return ffi.cast('SCDialog**', sampapi.GetAddress(0x26E898))[0] end
    
    return {
        new = CDialog_new,
        RefDialog = RefDialog,
    }
end

MODULES['v037r3.CEntity'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CEntity
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCEntity SCEntity;
    #pragma pack(push, 1)
    struct SCEntity {
        void **m_lpVtbl;
        char pad_4[60];
        struct CEntity* m_pGameEntity;
        GTAREF m_handle;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCEntity', 0x48)
    
    local CEntity_constructor = ffi.cast('void(__thiscall*)(SCEntity*)', 0x9BB50)
    local function CEntity_new(...)
        local obj = ffi.new('struct SCEntity[1]')
        CEntity_constructor(obj, ...)
        return obj
    end
    
    local SCEntity_mt = {
        -- Add = ...
        -- Remove = ...
        GetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix*)', sampapi.GetAddress(0x9E400)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix)', sampapi.GetAddress(0x9E4B0)),
        GetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9E5D0)),
        SetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9E600)),
        GetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9E720)),
        SetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9E750)),
        ApplyTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9E780)),
        GetDistanceFromCentreOfMassToBaseOfModel = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9E7A0)),
        GetBoundCentre = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9E7E0)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCEntity*, int)', sampapi.GetAddress(0x9E840)),
        GetModelIndex = ffi.cast('int(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9E920)),
        Teleport = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9E930)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9E9B0)),
        GetDistanceToCamera = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EA80)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9EBA0)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9ECC0)),
        EnforceWorldBoundries = ffi.cast('BOOL(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9ED10)),
        HasExceededWorldBoundries = ffi.cast('BOOL(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9EEB0)),
        GetEulerInverted = ffi.cast('void(__thiscall*)(SCEntity*, float*, float*, float*)', sampapi.GetAddress(0x9F1E0)),
        IsIgnored = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F5D0)),
        IsStationary = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F6D0)),
        GetCollisionFlag = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EF50)),
        SetCollisionFlag = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9EF20)),
        GetRwObject = ffi.cast('struct RwObject * (__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F350)),
        DeleteRwObject = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F4A0)),
        UpdateRwFrame = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9E570)),
        GetDistanceToLocalPlayerNoHeight = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EAE0)),
        SetCollisionProcessed = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9EF70)),
    }
    mt.set_handler('struct SCEntity', '__index', SCEntity_mt)
    
    return {
        new = CEntity_new,
    }
end

MODULES['v037r3.CFont'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CFont
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCFont SCFont;
    #pragma pack(push, 1)
    struct SCFont {
        void** m_lpVtbl;
        struct ID3DXFont* m_pFont;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFont', 0x8)
    
    local CFont_constructor = ffi.cast('void(__thiscall*)(SCFont*)', 0x6B160)
    local function CFont_new(...)
        local obj = ffi.new('struct SCFont[1]')
        CFont_constructor(obj, ...)
        return obj
    end
    
    return {
        new = CFont_new,
    }
end

MODULES['v037r3.CFonts'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CFonts
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r3.CFont'
    
    shared.ffi.cdef[[
    typedef struct SCFonts SCFonts;
    #pragma pack(push, 1)
    struct SCFonts {
        SCFont* m_pFont;
        SCFont* m_pLittleFont;
        SCFont* m_pShadow;
        SCFont* m_pLittleShadow;
        SCFont* m_pLicensePlateFont;
        struct ID3DXSprite* m_pDefaultSprite;
        struct IDirect3DDevice9* m_pDevice;
        char* m_szTempBuffer;
        int m_nCharHeight;
        int m_nLittleCharHeight;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFonts', 0x28)
    
    local function RefFontRenderer() return ffi.cast('SCFonts**', sampapi.GetAddress(0x26E8E4))[0] end
    local CFonts_constructor = ffi.cast('void(__thiscall*)(SCFonts*, IDirect3DDevice9*)', 0x6B380)
    local CFonts_destructor = ffi.cast('void(__thiscall*)(SCFonts*)', 0x6A990)
    local function CFonts_new(...)
        local obj = ffi.gc(ffi.new('struct SCFonts[1]'), CFonts_destructor)
        CFonts_constructor(obj, ...)
        return obj
    end
    
    local SCFonts_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x6AA10)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x6AA50)),
        GetTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, int)', sampapi.GetAddress(0x6AA90)),
        GetLittleTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, int)', sampapi.GetAddress(0x6AB40)),
        DrawText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, D3DCOLOR, BOOL)', sampapi.GetAddress(0x6ABF0)),
        DrawLittleText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, int, D3DCOLOR, BOOL)', sampapi.GetAddress(0x6AD70)),
        DrawLicensePlateText = ffi.cast('void(__thiscall*)(SCFonts*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x6AEE0)),
        Reset = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x6B170)),
    }
    mt.set_handler('struct SCFonts', '__index', SCFonts_mt)
    
    return {
        RefFontRenderer = RefFontRenderer,
        new = CFonts_new,
    }
end

MODULES['v037r3.CGame'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'v037r3.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.CAudio'
    shared.require 'v037r3.CCamera'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    enum SCursorMode {
        CURSOR_NONE = 0,
        CURSOR_LOCKKEYS_NOCURSOR = 1,
        CURSOR_LOCKCAMANDCONTROL = 2,
        CURSOR_LOCKCAM = 3,
        CURSOR_LOCKCAM_NOCURSOR = 4,
    };
    typedef enum SCursorMode SCursorMode;
    
    typedef struct SCGame SCGame;
    #pragma pack(push, 1)
    struct SCGame {
        SCAudio* m_pAudio;
        SCCamera* m_pCamera;
        SCPed* m_pPlayerPed;
        struct {
            SCVector m_currentPosition;
            SCVector m_nextPosition;
            float m_fSize;
            char m_nType;
            BOOL m_bEnabled;
            GTAREF m_marker;
            GTAREF m_handle;
        } m_racingCheckpoint;
        struct {
            SCVector m_position;
            SCVector m_size;
            BOOL m_bEnabled;
            GTAREF m_handle;
        } m_checkpoint;
        int field_61;
        BOOL m_bHeadMove;
        int m_nFrameLimiter;
        int m_nCursorMode;
        unsigned int m_nInputEnableWaitFrames;
        BOOL m_bClockEnabled;
        char field_6d;
        bool m_aKeepLoadedVehicleModels[212];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCGame', 0x142)
    
    local function RefGame() return ffi.cast('SCGame**', sampapi.GetAddress(0x26E8F4))[0] end
    local CGame_constructor = ffi.cast('void(__thiscall*)(SCGame*)', 0x9F870)
    local function CGame_new(...)
        local obj = ffi.new('struct SCGame[1]')
        CGame_constructor(obj, ...)
        return obj
    end
    
    local function RefGameTextMessage() return ffi.cast('char**', sampapi.GetAddress(0x150084))[0] end
    local function ArrayUsedPlayerSlots() return ffi.cast('BOOL* ', sampapi.GetAddress(0x150090)) end
    
    local SCGame_mt = {
        GetPlayerPed = ffi.cast('SCPed * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x1010)),
        FindGroundZ = ffi.cast('float(__thiscall*)(SCGame*, SCVector)', sampapi.GetAddress(0x9FCF0)),
        SetCursorMode = ffi.cast('void(__thiscall*)(SCGame*, int, BOOL)', sampapi.GetAddress(0x9FFE0)),
        InitGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0180)),
        StartGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA01D0)),
        IsMenuVisible = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0210)),
        IsStarted = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0220)),
        RequestModel = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0xA0230)),
        LoadRequestedModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0250)),
        IsModelAvailable = ffi.cast('BOOL(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0260)),
        ReleaseModel = ffi.cast('void(__thiscall*)(SCGame*, int, bool)', sampapi.GetAddress(0xA0290)),
        SetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char, char)', sampapi.GetAddress(0xA03A0)),
        GetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char*, char*)', sampapi.GetAddress(0xA03D0)),
        LetTimeGo = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA03F0)),
        SetWorldWeather = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0xA0430)),
        SetFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA04A0)),
        SetMaxStats = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA04D0)),
        DisableTrainTraffic = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0500)),
        RefreshRenderer = ffi.cast('void(__thiscall*)(SCGame*, float, float)', sampapi.GetAddress(0xA0510)),
        RequestAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0540)),
        IsAnimationLoaded = ffi.cast('BOOL(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0560)),
        ReleaseAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0580)),
        DisplayGameText = ffi.cast('void(__thiscall*)(SCGame*, const char*, int, int)', sampapi.GetAddress(0xA05D0)),
        DeleteRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0630)),
        CreateMarker = ffi.cast('GTAREF(__thiscall*)(SCGame*, int, SCVector, int, int)', sampapi.GetAddress(0xA0660)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCGame*, GTAREF)', sampapi.GetAddress(0xA0790)),
        GetCurrentInterior = ffi.cast('char(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA07B0)),
        UpdateFarClippingPlane = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA07D0)),
        IncreasePlayerMoney = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0840)),
        GetPlayerMoney = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0860)),
        GetWeaponName = ffi.cast('const char*(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0870)),
        CreatePickup = ffi.cast('void(__thiscall*)(SCGame*, int, int, SCVector, GTAREF*)', sampapi.GetAddress(0xA0AC0)),
        CreateWeaponPickup = ffi.cast('GTAREF(__thiscall*)(SCGame*, int, int, SCVector)', sampapi.GetAddress(0xA0BA0)),
        GetDevice = ffi.cast('IDirect3DDevice9 * (__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0C40)),
        Restart = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0C80)),
        GetWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0xA0CB0)),
        SetWorldGravity = ffi.cast('void(__thiscall*)(SCGame*, float)', sampapi.GetAddress(0xA0CD0)),
        SetWantedLevel = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0xA0CF0)),
        SetNumberOfIntroTextLinesThisFrame = ffi.cast('void(__thiscall*)(SCGame*, unsigned short)', sampapi.GetAddress(0xA0D00)),
        DrawGangZone = ffi.cast('void(__thiscall*)(SCGame*, float*, char)', sampapi.GetAddress(0xA0D10)),
        EnableZoneDisplaying = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA0DF0)),
        EnableStuntBonus = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA0E10)),
        LoadScene = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0E80)),
        GetUsedMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0EA0)),
        GetStreamingMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0EB0)),
        SetRequiredVehicleModels = ffi.cast('void(__thiscall*)(SCGame*, unsigned char*)', sampapi.GetAddress(0xA0EE0)),
        GetTimer = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1040)),
        LoadAnimationsAndModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1170)),
        LoadCollisionFile = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA1450)),
        LoadCullZone = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA1470)),
        UsingGamepad = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1490)),
        DisableAutoAiming = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA14A0)),
        EnableHUD = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0xA1680)),
        SetCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, SCVector*, SCVector*)', sampapi.GetAddress(0xA16B0)),
        CreateRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1770)),
        ProcessCheckpoints = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA17F0)),
        ResetMoney = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1990)),
        SetRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, int, SCVector*, SCVector*, float)', sampapi.GetAddress(0xA19D0)),
        EnableRadar = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0xA05B0)),
        GetWindowHandle = ffi.cast('void*(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2CF0)),
        GetAudio = ffi.cast('SCAudio * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D00)),
        GetCamera = ffi.cast('SCCamera * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D10)),
        DoesHeadMoves = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D20)),
        EnableClock = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA0D30)),
        Sleep = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0x9F980)),
        CreatePed = ffi.cast('SCPed * (__thiscall*)(SCGame*, int, SCVector, float, int, int)', sampapi.GetAddress(0x9FA00)),
        RemovePed = ffi.cast('BOOL(__thiscall*)(SCGame*, SCPed*)', sampapi.GetAddress(0x9FB00)),
        CreateVehicle = ffi.cast('SCVehicle * (__thiscall*)(SCGame*, int, SCVector, float, BOOL)', sampapi.GetAddress(0x9FB40)),
        CreateObject = ffi.cast('SCObject * (__thiscall*)(SCGame*, int, SCVector, SCVector, float, char, char)', sampapi.GetAddress(0x9FC20)),
        ProcessInputEnabling = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0x9FEC0)),
        ProcessFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA14E0)),
    }
    mt.set_handler('struct SCGame', '__index', SCGame_mt)
    
    local AimStuff = {}
    
    return {
        RefGame = RefGame,
        new = CGame_new,
        RefGameTextMessage = RefGameTextMessage,
        ArrayUsedPlayerSlots = ArrayUsedPlayerSlots,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CGangZonePool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CGangZonePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SGangZone SGangZone;
    #pragma pack(push, 1)
    struct SGangZone {
        struct {
            float left;
            float bottom;
            float right;
            float top;
        } m_rect;
        D3DCOLOR m_color;
        D3DCOLOR m_altColor;
    };
    #pragma pack(pop)
    
    enum {
        MAX_GANGZONES = 1024,
    };
    
    typedef struct SCGangZonePool SCGangZonePool;
    #pragma pack(push, 1)
    struct SCGangZonePool {
        SGangZone* m_pObject[1024];
        BOOL m_bNotEmpty[1024];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SGangZone', 0x18)
    shared.validate_size('struct SCGangZonePool', 0x2000)
    
    local CGangZonePool_constructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2100)
    local CGangZonePool_destructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2130)
    local function CGangZonePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCGangZonePool[1]'), CGangZonePool_destructor)
        CGangZonePool_constructor(obj, ...)
        return obj
    end
    
    local SCGangZonePool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, float, float, float, float, D3DCOLOR)', sampapi.GetAddress(0x2160)),
        StartFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, D3DCOLOR)', sampapi.GetAddress(0x21E0)),
        StopFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2200)),
        Delete = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2220)),
        Draw = ffi.cast('void(__thiscall*)(SCGangZonePool*)', sampapi.GetAddress(0x2250)),
    }
    mt.set_handler('struct SCGangZonePool', '__index', SCGangZonePool_mt)
    
    return {
        new = CGangZonePool_new,
    }
end

MODULES['v037r3.CHelpDialog'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CHelpDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCHelpDialog SCHelpDialog;
    #pragma pack(push, 1)
    struct SCHelpDialog {
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCHelpDialog', 0x4)
    
    local CHelpDialog_constructor = ffi.cast('void(__thiscall*)(SCHelpDialog*, IDirect3DDevice9*)', 0x6B3B0)
    local function CHelpDialog_new(...)
        local obj = ffi.new('struct SCHelpDialog[1]')
        CHelpDialog_constructor(obj, ...)
        return obj
    end
    
    local SCHelpDialog_mt = {
        Show = ffi.cast('void(__thiscall*)(SCHelpDialog*)', sampapi.GetAddress(0x6B3C0)),
    }
    mt.set_handler('struct SCHelpDialog', '__index', SCHelpDialog_mt)
    
    local function RefHelpDialog() return ffi.cast('SCHelpDialog**', sampapi.GetAddress(0x26E8BC))[0] end
    
    return {
        new = CHelpDialog_new,
        RefHelpDialog = RefHelpDialog,
    }
end

MODULES['v037r3.CHttpClient'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CHttpClient
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        RECEIVE_BUFFER_SIZE = 4096,
    };
    
    enum SRequestType {
        GET = 1,
        POST = 2,
        HEAD = 3,
    };
    typedef enum SRequestType SRequestType;
    
    typedef struct SRequest SRequest;
    #pragma pack(push, 1)
    struct SRequest {
        short unsigned int m_nPort;
        int m_nType;
        char* m_szHost;
        char* m_szFile;
        char* m_szData;
        char* m_szReferer;
    };
    #pragma pack(pop)
    
    enum SContentType {
        CONTENT_UNKNOWN = 0,
        CONTENT_TEXT = 1,
        CONTENT_HTML = 2,
    };
    typedef enum SContentType SContentType;
    
    typedef struct SResponse SResponse;
    #pragma pack(push, 1)
    struct SResponse {
        char* m_szHeader;
        char* m_szResponse;
        unsigned int m_nHeaderLen;
        unsigned int m_nResponseLen;
        unsigned int m_nResponseCode;
        unsigned int m_nContentType;
    };
    #pragma pack(pop)
    
    enum SErrorCode {
        ERROR_SUCCESS = 0,
        ERROR_BAD_HOST = 1,
        ERROR_NO_SOCKET = 2,
        ERROR_CANNOT_CONNECT = 3,
        ERROR_CANNOT_WRITE = 4,
        ERROR_TOO_BIG_CONTENT = 5,
        ERROR_INCORRECT_RESPONSE = 6,
    };
    typedef enum SErrorCode SErrorCode;
    
    typedef struct SCHttpClient SCHttpClient;
    #pragma pack(push, 1)
    struct SCHttpClient {
        int m_nSocket;
        SRequest m_request;
        SResponse m_response;
        SErrorCode m_error;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SRequest', 0x16)
    shared.validate_size('struct SResponse', 0x18)
    shared.validate_size('struct SCHttpClient', 0x36)
    
    local CHttpClient_constructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x22C0)
    local CHttpClient_destructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x2320)
    local function CHttpClient_new(...)
        local obj = ffi.gc(ffi.new('struct SCHttpClient[1]'), CHttpClient_destructor)
        CHttpClient_constructor(obj, ...)
        return obj
    end
    
    local SCHttpClient_mt = {
        GetHeaderValue = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, char*, int)', sampapi.GetAddress(0x2390)),
        InitializeRequest = ffi.cast('void(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x2490)),
        HandleEntity = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2660)),
        Connect = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, int)', sampapi.GetAddress(0x2980)),
        Process = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2A40)),
        Disconnect = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2420)),
        ProcessUrl = ffi.cast('SErrorCode(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x2C20)),
        Send = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*)', sampapi.GetAddress(0x2430)),
        Receive = ffi.cast('int(__thiscall*)(SCHttpClient*, char*, int)', sampapi.GetAddress(0x2470)),
    }
    mt.set_handler('struct SCHttpClient', '__index', SCHttpClient_mt)
    
    return {
        new = CHttpClient_new,
    }
end

MODULES['v037r3.CInput'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CInput
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r3.Commands'
    
    shared.ffi.cdef[[
    enum {
        MAX_CLIENT_CMDS = 144,
        MAX_CMD_LENGTH = 32,
    };
    
    typedef struct SCInput SCInput;
    #pragma pack(push, 1)
    struct SCInput {
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pGameUI;
        struct CDXUTEditBox* m_pEditbox;
        CMDPROC m_commandProc[144];
        char m_szCommandName[144][33];
        int m_nCommandCount;
        BOOL m_bEnabled;
        char m_szInput[129];
        char m_szRecallBufffer[10][129];
        char m_szCurrentBuffer[129];
        int m_nCurrentRecall;
        int m_nTotalRecall;
        CMDPROC m_pDefaultCommand;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCInput', 0x1afc)
    
    local Commands = {}
    
    Commands.Debug = {}
    
    local function RefInputBox() return ffi.cast('SCInput**', sampapi.GetAddress(0x26E8CC))[0] end
    local CInput_constructor = ffi.cast('void(__thiscall*)(SCInput*, IDirect3DDevice9*)', 0x68C60)
    local function CInput_new(...)
        local obj = ffi.new('struct SCInput[1]')
        CInput_constructor(obj, ...)
        return obj
    end
    
    local SCInput_mt = {
        GetRect = ffi.cast('void(__thiscall*)(SCInput*, SCRect*)', sampapi.GetAddress(0x68CD0)),
        Open = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x68D10)),
        Close = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x68E10)),
        AddRecall = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x68E60)),
        RecallUp = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x68EC0)),
        RecallDown = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x68F30)),
        EnableCursor = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x68F80)),
        GetCommandHandler = ffi.cast('CMDPROC(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x68FA0)),
        SetDefaultCommand = ffi.cast('void(__thiscall*)(SCInput*, CMDPROC)', sampapi.GetAddress(0x68FF0)),
        AddCommand = ffi.cast('void(__thiscall*)(SCInput*, const char*, CMDPROC)', sampapi.GetAddress(0x69000)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCInput*, int, int, int)', sampapi.GetAddress(0x69060)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCInput*, CDXUTDialog*)', sampapi.GetAddress(0x690D0)),
        Send = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x69190)),
        ProcessInput = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x69260)),
    }
    mt.set_handler('struct SCInput', '__index', SCInput_mt)
    
    return {
        Commands = Commands,
        RefInputBox = RefInputBox,
        new = CInput_new,
    }
end

MODULES['v037r3.CLabel'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CLabel
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCLabel SCLabel;
    #pragma pack(push, 1)
    struct SCLabel {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLabel', 0x8)
    
    local CLabel_constructor = ffi.cast('void(__thiscall*)(SCLabel*, IDirect3DDevice9*)', 0x6B440)
    local CLabel_destructor = ffi.cast('void(__thiscall*)(SCLabel*)', 0x6B460)
    local function CLabel_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabel[1]'), CLabel_destructor)
        CLabel_constructor(obj, ...)
        return obj
    end
    
    local SCLabel_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6B480)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6B490)),
        HasNoObstacles = ffi.cast('BOOL(__thiscall*)(SCLabel*, SCVector)', sampapi.GetAddress(0x6B4A0)),
        Begin = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6B500)),
        End = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6B510)),
        Draw = ffi.cast('void(__thiscall*)(SCLabel*, SCVector*, const char*, D3DCOLOR, BOOL, bool)', sampapi.GetAddress(0x6B520)),
    }
    mt.set_handler('struct SCLabel', '__index', SCLabel_mt)
    
    local function RefLabel() return ffi.cast('SCLabel**', sampapi.GetAddress(0x26E8A4))[0] end
    
    return {
        new = CLabel_new,
        RefLabel = RefLabel,
    }
end

MODULES['v037r3.CLabelPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CLabelPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STextLabel STextLabel;
    #pragma pack(push, 1)
    struct STextLabel {
        char* m_pText;
        D3DCOLOR m_color;
        SCVector m_position;
        float m_fDrawDistance;
        bool m_bBehindWalls;
        ID m_nAttachedToPlayer;
        ID m_nAttachedToVehicle;
    };
    #pragma pack(pop)
    
    enum {
        MAX_TEXT_LABELS = 2048,
    };
    
    typedef struct SCLabelPool SCLabelPool;
    #pragma pack(push, 1)
    struct SCLabelPool {
        STextLabel m_object[2048];
        BOOL m_bNotEmpty[2048];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STextLabel', 0x1d)
    shared.validate_size('struct SCLabelPool', 0x10800)
    
    local CLabelPool_constructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x1180)
    local CLabelPool_destructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x15D0)
    local function CLabelPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabelPool[1]'), CLabelPool_destructor)
        CLabelPool_constructor(obj, ...)
        return obj
    end
    
    local SCLabelPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCLabelPool*, ID, const char*, D3DCOLOR, SCVector, float, bool, ID, ID)', sampapi.GetAddress(0x11C0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCLabelPool*, ID)', sampapi.GetAddress(0x12D0)),
        Draw = ffi.cast('void(__thiscall*)(SCLabelPool*)', sampapi.GetAddress(0x1340)),
    }
    mt.set_handler('struct SCLabelPool', '__index', SCLabelPool_mt)
    
    return {
        new = CLabelPool_new,
    }
end

MODULES['v037r3.CLicensePlate'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CLicensePlate
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        DEFAULT_PLATE_TEXT_COLOR = -297515920,
        DEFAULT_PLATE_BG_COLOR = -4278616,
    };
    
    typedef struct SCLicensePlate SCLicensePlate;
    #pragma pack(push, 1)
    struct SCLicensePlate {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXRenderToSurface* m_pRenderer;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        struct IDirect3DTexture9* m_pDefaultPlate;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLicensePlate', 0x24)
    
    local CLicensePlate_constructor = ffi.cast('void(__thiscall*)(SCLicensePlate*, IDirect3DDevice9*)', 0x6D240)
    local CLicensePlate_destructor = ffi.cast('void(__thiscall*)(SCLicensePlate*)', 0x6D270)
    local function CLicensePlate_new(...)
        local obj = ffi.gc(ffi.new('struct SCLicensePlate[1]'), CLicensePlate_destructor)
        CLicensePlate_constructor(obj, ...)
        return obj
    end
    
    local SCLicensePlate_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x6D040)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x6D090)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCLicensePlate*, const char*)', sampapi.GetAddress(0x6D110)),
    }
    mt.set_handler('struct SCLicensePlate', '__index', SCLicensePlate_mt)
    
    local function RefLicensePlateManager() return ffi.cast('SCLicensePlate**', sampapi.GetAddress(0x26E8E8))[0] end
    
    return {
        new = CLicensePlate_new,
        RefLicensePlateManager = RefLicensePlateManager,
    }
end

MODULES['v037r3.CLocalPlayer'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CLocalPlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.Synchronization'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    enum SSpectatingMode {
        SPECTATING_MODE_VEHICLE = 3,
        SPECTATING_MODE_PLAYER = 4,
        SPECTATING_MODE_FIXED = 15,
        SPECTATING_MODE_SIDE = 14,
    };
    typedef enum SSpectatingMode SSpectatingMode;
    
    enum SSpectatingType {
        SPEC_TYPE_NONE = 0,
        SPEC_TYPE_PLAYER = 1,
        SPEC_TYPE_VEHICLE = 2,
    };
    typedef enum SSpectatingType SSpectatingType;
    
    enum SSurfingMode {
        SURFING_MODE_NONE = 0,
        SURFING_MODE_UNFIXED = 1,
        SURFING_MODE_FIXED = 2,
    };
    typedef enum SSurfingMode SSurfingMode;
    
    typedef struct SCameraTarget SCameraTarget;
    #pragma pack(push, 1)
    struct SCameraTarget {
        ID m_nObject;
        ID m_nVehicle;
        ID m_nPlayer;
        ID m_nActor;
    };
    #pragma pack(pop)
    
    typedef struct SSpawnInfo SSpawnInfo;
    #pragma pack(push, 1)
    struct SSpawnInfo {
        NUMBER m_nTeam;
        int m_nSkin;
        char field_c;
        SCVector m_position;
        float m_fRotation;
        int m_aWeapon[3];
        int m_aAmmo[3];
    };
    #pragma pack(pop)
    
    typedef struct SCLocalPlayer SCLocalPlayer;
    #pragma pack(push, 1)
    struct SCLocalPlayer {
        SCPed* m_pPed;
        SIncarData m_incarData;
        SAimData m_aimData;
        STrailerData m_trailerData;
        SOnfootData m_onfootData;
        SPassengerData m_passengerData;
        BOOL m_bIsActive;
        BOOL m_bIsWasted;
        ID m_nCurrentVehicle;
        ID m_nLastVehicle;
        SAnimation m_animation;
        int field_1;
        BOOL m_bDoesSpectating;
        NUMBER m_nTeam;
        short int field_10d;
        TICK m_lastUpdate;
        TICK m_lastSpecUpdate;
        TICK m_lastAimUpdate;
        TICK m_lastStatsUpdate;
        SCameraTarget m_cameraTarget;
        TICK m_lastCameraTargetUpdate;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        TICK m_lastAnyUpdate;
        BOOL m_bClearedToSpawn;
        TICK m_lastSelectionTick;
        TICK m_initialSelectionTick;
        SSpawnInfo m_spawnInfo;
        BOOL m_bHasSpawnInfo;
        TICK m_lastWeaponsUpdate;
        struct {
            ID m_nAimedPlayer;
            ID m_nAimedActor;
            NUMBER m_nCurrentWeapon;
            NUMBER m_aLastWeapon[13];
            int m_aLastWeaponAmmo[13];
        } m_weaponsData;
        BOOL m_bPassengerDriveBy;
        char m_nCurrentInterior;
        BOOL m_bInRCMode;
        char m_szName[256];
        struct {
            ID m_nEntityId;
            TICK m_lastUpdate;
            union {
                SCVehicle* m_pVehicle;
                SCObject* m_pObject;
            };
            BOOL m_bStuck;
            BOOL m_bIsActive;
            SCVector m_position;
            int field_;
            int m_nMode;
        } m_surfing;
        struct {
            BOOL m_bEnableAfterDeath;
            int m_nSelected;
            BOOL m_bWaitingForSpawnRequestReply;
            BOOL m_bIsActive;
        } m_classSelection;
        TICK m_zoneDisplayingEnd;
        struct {
            char m_nMode;
            char m_nType;
            int m_nObject;
            BOOL m_bProcessed;
        } m_spectating;
        struct {
            ID m_nVehicleUpdating;
            int m_nBumper;
            int m_nDoor;
            bool m_bLight;
            bool m_bWheel;
        } m_damage;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCameraTarget', 0x8)
    shared.validate_size('struct SSpawnInfo', 0x2e)
    shared.validate_size('struct SCLocalPlayer', 0x324)
    
    local CLocalPlayer_constructor = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', 0x4A80)
    local function CLocalPlayer_new(...)
        local obj = ffi.new('struct SCLocalPlayer[1]')
        CLocalPlayer_constructor(obj, ...)
        return obj
    end
    
    local function RefIncarSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0AC))[0] end
    local function RefOnfootSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0A8))[0] end
    local function RefFiringSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0B0))[0] end
    local function RefSendMultiplier() return ffi.cast('int*', sampapi.GetAddress(0xFE0B4))[0] end
    
    local SCLocalPlayer_mt = {
        GetPed = ffi.cast('SCPed * (__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2D50)),
        ResetData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2E70)),
        ProcessHead = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2F80)),
        SetSpecialAction = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x30C0)),
        GetSpecialAction = ffi.cast('char(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3340)),
        UpdateSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3460)),
        SetSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*, SCVehicle*, BOOL)', sampapi.GetAddress(0x35E0)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3600)),
        NeedsToUpdate = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, const void*, const void*, unsigned int)', sampapi.GetAddress(0x3920)),
        GetIncarSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3970)),
        GetOnfootSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x39B0)),
        GetUnoccupiedSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x39F0)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const SSpawnInfo*)', sampapi.GetAddress(0x3AA0)),
        Spawn = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3AD0)),
        SetColor = ffi.cast('void(__thiscall*)(SCLocalPlayer*, D3DCOLOR)', sampapi.GetAddress(0x3D50)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3D80)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3DA0)),
        ProcessOnfootWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3DD0)),
        ProcessIncarWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3E30)),
        RequestSpawn = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3ED0)),
        PrepareForClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3EF0)),
        PrepareForClassSelection_Outcome = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x3F40)),
        EnableSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x4010)),
        SpectateForVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x4080)),
        SpectateForPlayer = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x40D0)),
        NeedsToSendOnfootData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4150)),
        NeedsToSendIncarData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4190)),
        DefineCameraTarget = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, SCameraTarget*)', sampapi.GetAddress(0x4290)),
        UpdateCameraTarget = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4550)),
        DrawCameraTargetLabel = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x46A0)),
        SendUnoccupiedData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID, char)', sampapi.GetAddress(0x4B60)),
        SendOnfootData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4D40)),
        SendAimData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5040)),
        SendTrailerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x51F0)),
        SendPassengerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x53B0)),
        WastedNotification = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5620)),
        RequestClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x56E0)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x5780)),
        Chat = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const char*)', sampapi.GetAddress(0x5820)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, BOOL)', sampapi.GetAddress(0x58E0)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x5A00)),
        SendStats = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5B10)),
        UpdateVehicleDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x5BE0)),
        NextClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5DF0)),
        PrevClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5E80)),
        ProcessClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5F00)),
        UpdateWeapons = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6090)),
        ProcessSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6320)),
        SendTakeDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x6670)),
        SendGiveDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x6780)),
        ProcessUnoccupiedSync = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, ID, SCVehicle*)', sampapi.GetAddress(0x6BD0)),
        EnterVehicleAsPassenger = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6DA0)),
        SendIncarData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6E40)),
        Process = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x7270)),
    }
    mt.set_handler('struct SCLocalPlayer', '__index', SCLocalPlayer_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CLocalPlayer_new,
        RefIncarSendrate = RefIncarSendrate,
        RefOnfootSendrate = RefOnfootSendrate,
        RefFiringSendrate = RefFiringSendrate,
        RefSendMultiplier = RefSendMultiplier,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CMenu'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CMenu
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENU_ITEMS = 12,
        MAX_COLUMNS = 2,
        MAX_MENU_LINE = 32,
    };
    
    typedef struct SInteraction SInteraction;
    #pragma pack(push, 1)
    struct SInteraction {
        BOOL m_bMenu;
        BOOL m_bRow[12];
        BOOL m_bPadding[3];
    };
    #pragma pack(pop)
    
    typedef struct SCMenu SCMenu;
    #pragma pack(push, 1)
    struct SCMenu {
        unsigned char m_nId;
        char m_szTitle[32];
        char m_szItems[12][2][32];
        char m_szHeader[2][32];
        float m_fPosX;
        float m_fPosY;
        float m_fFirstColumnWidth;
        float m_fSecondColumnWidth;
        unsigned char m_nColumns;
        SInteraction m_interaction;
        unsigned char m_nColumnCount[2];
        GTAREF m_panel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SInteraction', 0x40)
    shared.validate_size('struct SCMenu', 0x3b8)
    
    local CMenu_constructor = ffi.cast('void(__thiscall*)(SCMenu*, const char*, float, float, char, float, float, const SInteraction*)', 0xA6CE0)
    local function CMenu_new(...)
        local obj = ffi.new('struct SCMenu[1]')
        CMenu_constructor(obj, ...)
        return obj
    end
    
    local SCMenu_mt = {
        AddItem = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, NUMBER, const char*)', sampapi.GetAddress(0xA6D80)),
        SetColumnTitle = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, const char*)', sampapi.GetAddress(0xA6DB0)),
        Hide = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA6DE0)),
        GetItem = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA6E00)),
        GetTitle = ffi.cast('char*(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA6E20)),
        MS = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA6E50)),
        GetActiveRow = ffi.cast('char(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA6E80)),
        Show = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA6EB0)),
    }
    mt.set_handler('struct SCMenu', '__index', SCMenu_mt)
    
    return {
        new = CMenu_new,
    }
end

MODULES['v037r3.CMenuPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CMenuPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CMenu'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENUS = 128,
    };
    
    typedef struct SCMenuPool SCMenuPool;
    #pragma pack(push, 1)
    struct SCMenuPool {
        SCMenu* m_pObject[128];
        BOOL m_bNotEmpty[128];
        NUMBER m_nCurrent;
        bool m_bCanceled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCMenuPool', 0x402)
    
    local CMenuPool_constructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x7AE0)
    local CMenuPool_destructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x7E50)
    local function CMenuPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCMenuPool[1]'), CMenuPool_destructor)
        CMenuPool_constructor(obj, ...)
        return obj
    end
    
    local SCMenuPool_mt = {
        Create = ffi.cast('SCMenu * (__thiscall*)(SCMenuPool*, NUMBER, const char*, float, float, char, float, float, const SInteraction*)', sampapi.GetAddress(0x7B30)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7C00)),
        Show = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7C50)),
        Hide = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7CB0)),
        GetTextPointer = ffi.cast('char*(__thiscall*)(SCMenuPool*, const char*)', sampapi.GetAddress(0x7CF0)),
        Process = ffi.cast('void(__thiscall*)(SCMenuPool*)', sampapi.GetAddress(0x7E90)),
    }
    mt.set_handler('struct SCMenuPool', '__index', SCMenuPool_mt)
    
    return {
        new = CMenuPool_new,
    }
end

MODULES['v037r3.CNetGame'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CNetGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'v037r3.CPlayerPool'
    shared.require 'v037r3.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.CObjectPool'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.CActorPool'
    shared.require 'v037r3.CActor'
    shared.require 'v037r3.CTextDrawPool'
    shared.require 'v037r3.CTextDraw'
    shared.require 'v037r3.CMenuPool'
    shared.require 'v037r3.CMenu'
    shared.require 'v037r3.CLabelPool'
    shared.require 'v037r3.CPickupPool'
    shared.require 'v037r3.CGangZonePool'
    shared.require 'v037r3.CVehiclePool'
    shared.require 'v037r3.CLocalPlayer'
    shared.require 'v037r3.CPlayerInfo'
    shared.require 'v037r3.CRemotePlayer'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.Synchronization'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    enum SMarkersMode {
        MARKERS_MODE_OFF = 0,
        MARKERS_MODE_GLOBAL = 1,
        MARKERS_MODE_STREAMED = 2,
    };
    typedef enum SMarkersMode SMarkersMode;
    
    enum SGameMode {
        GAME_MODE_WAITCONNECT = 1,
        GAME_MODE_CONNECTING = 2,
        GAME_MODE_CONNECTED = 5,
        GAME_MODE_WAITJOIN = 6,
        GAME_MODE_RESTARTING = 11,
    };
    typedef enum SGameMode SGameMode;
    
    enum {
        NETMODE_STATS_UPDATE_DELAY = 1000,
        NETMODE_INCAR_SENDRATE = 30,
        NETMODE_ONFOOT_SENDRATE = 30,
        NETMODE_FIRING_SENDRATE = 30,
        LANMODE_INCAR_SENDRATE = 15,
        LANMODE_ONFOOT_SENDRATE = 15,
        NETMODE_SEND_MULTIPLIER = 2,
        NETMODE_AIM_UPDATE_DELAY = 500,
        NETMODE_HEAD_UPDATE_DELAY = 1000,
        NETMODE_TARGET_UPDATE_DELAY = 100,
        NETMODE_PLAYERS_UPDATE_DELAY = 3000,
    };
    
    typedef struct SPools SPools;
    #pragma pack(push, 1)
    struct SPools {
        SCMenuPool* m_pMenu;
        SCActorPool* m_pActor;
        SCPlayerPool* m_pPlayer;
        SCVehiclePool* m_pVehicle;
        SCPickupPool* m_pPickup;
        SCObjectPool* m_pObject;
        SCGangZonePool* m_pGangZone;
        SCLabelPool* m_pLabel;
        SCTextDrawPool* m_pTextDraw;
    };
    #pragma pack(pop)
    
    typedef struct SNetSettings SNetSettings;
    #pragma pack(push, 1)
    struct SNetSettings {
        bool m_bUseCJWalk;
        unsigned int m_nDeadDropsMoney;
        float m_fWorldBoundaries[4];
        bool m_bAllowWeapons;
        float m_fGravity;
        bool m_bEnterExit;
        BOOL m_bVehicleFriendlyFire;
        bool m_bHoldTime;
        bool m_bInstagib;
        bool m_bZoneNames;
        bool m_bFriendlyFire;
        BOOL m_bClassesAvailable;
        float m_fNameTagsDrawDist;
        bool m_bManualVehicleEngineAndLight;
        unsigned char m_nWorldTimeHour;
        unsigned char m_nWorldTimeMinute;
        unsigned char m_nWeather;
        bool m_bNoNametagsBehindWalls;
        int m_nPlayerMarkersMode;
        float m_fChatRadius;
        bool m_bNameTags;
        bool m_bLtdChatRadius;
    };
    #pragma pack(pop)
    
    typedef struct SCNetGame SCNetGame;
    #pragma pack(push, 1)
    struct SCNetGame {
        char pad_0[44];
        struct RakClientInterface* m_pRakClient;
        char m_szHostAddress[257];
        char m_szHostname[257];
        bool m_bDisableCollision;
        bool m_bUpdateCameraTarget;
        bool m_bNametagStatus;
        int m_nPort;
        BOOL m_bLanMode;
        GTAREF m_aMapIcons[100];
        int m_nGameState;
        TICK m_lastConnectAttempt;
        SNetSettings* m_pSettings;
        char pad_2[5];
        SPools* m_pPools;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPools', 0x24)
    shared.validate_size('struct SNetSettings', 0x3a)
    shared.validate_size('struct SCNetGame', 0x3e2)
    
    local function RefNetGame() return ffi.cast('SCNetGame**', sampapi.GetAddress(0x26E8DC))[0] end
    local CNetGame_constructor = ffi.cast('void(__thiscall*)(SCNetGame*, const char*, int, const char*, const char*)', 0xB5F0)
    local CNetGame_destructor = ffi.cast('void(__thiscall*)(SCNetGame*)', 0x9510)
    local function CNetGame_new(...)
        local obj = ffi.gc(ffi.new('struct SCNetGame[1]'), CNetGame_destructor)
        CNetGame_constructor(obj, ...)
        return obj
    end
    
    local function RefLastPlayersUpdateRequest() return ffi.cast('TICK*', sampapi.GetAddress(0x1189F0))[0] end
    
    local SCNetGame_mt = {
        GetPickupPool = ffi.cast('SCPickupPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8170)),
        GetMenuPool = ffi.cast('SCMenuPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8180)),
        SetState = ffi.cast('void(__thiscall*)(SCNetGame*, int)', sampapi.GetAddress(0x8190)),
        InitializePools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x81D0)),
        InitialNotification = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x83F0)),
        InitializeGameLogic = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8580)),
        Connect = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x85D0)),
        SpawnScreen = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8640)),
        Packet_RSAPublicKeyMismatch = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x89E0)),
        Packet_ConnectionBanned = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8A00)),
        Packet_ConnectionRequestAcepted = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8A20)),
        Packet_NoFreeIncomingConnections = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8A40)),
        Packet_DisconnectionNotification = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8A70)),
        Packet_InvalidPassword = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8AB0)),
        Packet_ConnectionAttemptFailed = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8AF0)),
        UpdatePlayers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8BA0)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER)', sampapi.GetAddress(0x8C40)),
        ResetPlayerPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8C70)),
        ResetVehiclePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8D10)),
        ResetTextDrawPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8DB0)),
        ResetObjectPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8E50)),
        ResetGangZonePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8EF0)),
        ResetPickupPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8F90)),
        ResetMenuPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8FF0)),
        ResetLabelPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9080)),
        ResetActorPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9120)),
        Packet_UnoccupiedSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x96D0)),
        Packet_BulletSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x97D0)),
        Packet_AimSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x98D0)),
        Packet_PassengerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x99C0)),
        Packet_TrailerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9AB0)),
        Packet_MarkersSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9BA0)),
        Packet_AuthKey = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9D90)),
        ResetMarkers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9F50)),
        CreateMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER, SCVector, char, int, int)', sampapi.GetAddress(0x9F90)),
        ResetPools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA190)),
        ShutdownForRestart = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA1E0)),
        Packet_PlayerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA3E0)),
        Packet_VehicleSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA6B0)),
        Packet_ConnectionLost = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA990)),
        Packet_ConnectionSucceeded = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xAA20)),
        UpdateNetwork = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xAF20)),
        Process = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xB270)),
        ProcessGameStuff = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x87B0)),
        GetPlayerPool = ffi.cast('SCPlayerPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1160)),
        GetObjectPool = ffi.cast('SCObjectPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2DF0)),
        GetActorPool = ffi.cast('SCActorPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E00)),
        GetState = ffi.cast('int(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E10)),
        LanMode = ffi.cast('BOOL(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E20)),
        GetVehiclePool = ffi.cast('SCVehiclePool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1170)),
        GetRakClient = ffi.cast('RakClientInterface * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1A40)),
        GetCounter = ffi.cast('__int64(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8570)),
    }
    mt.set_handler('struct SCNetGame', '__index', SCNetGame_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        RefNetGame = RefNetGame,
        new = CNetGame_new,
        RefLastPlayersUpdateRequest = RefLastPlayersUpdateRequest,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CNetStats'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCNetStats SCNetStats;
    #pragma pack(push, 1)
    struct SCNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCNetStats', 0x18)
    
    local CNetStats_constructor = ffi.cast('void(__thiscall*)(SCNetStats*, IDirect3DDevice9*)', 0x605C0)
    local function CNetStats_new(...)
        local obj = ffi.new('struct SCNetStats[1]')
        CNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCNetStats*)', sampapi.GetAddress(0x605F0)),
    }
    mt.set_handler('struct SCNetStats', '__index', SCNetStats_mt)
    
    local function RefNetStats() return ffi.cast('SCNetStats**', sampapi.GetAddress(0x26E8B4))[0] end
    
    return {
        new = CNetStats_new,
        RefNetStats = RefNetStats,
    }
end

MODULES['v037r3.CObject'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CObject
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCVehicle SCVehicle;
    struct SCVehicle;
    
    enum {
        MAX_MATERIALS = 16,
    };
    
    enum SMaterialType {
        MATERIAL_TYPE_NONE = 0,
        MATERIAL_TYPE_TEXTURE = 1,
        MATERIAL_TYPE_TEXT = 2,
    };
    typedef enum SMaterialType SMaterialType;
    
    enum SMaterialSize {
        MATERIAL_SIZE_32X32 = 10,
        MATERIAL_SIZE_64X32 = 20,
        MATERIAL_SIZE_64X64 = 30,
        MATERIAL_SIZE_128X32 = 40,
        MATERIAL_SIZE_128X64 = 50,
        MATERIAL_SIZE_128X128 = 60,
        MATERIAL_SIZE_256X32 = 70,
        MATERIAL_SIZE_256X64 = 80,
        MATERIAL_SIZE_256X128 = 90,
        MATERIAL_SIZE_256X256 = 100,
        MATERIAL_SIZE_512X64 = 110,
        MATERIAL_SIZE_512X128 = 120,
        MATERIAL_SIZE_512X256 = 130,
        MATERIAL_SIZE_512X512 = 140,
    };
    typedef enum SMaterialSize SMaterialSize;
    
    typedef struct SMaterialText SMaterialText;
    #pragma pack(push, 1)
    struct SMaterialText {
        char m_nMaterialIndex;
        char pad_0[137];
        char m_nMaterialSize;
        char m_szFont[65];
        char m_nFontSize;
        bool m_bBold;
        D3DCOLOR m_fontColor;
        D3DCOLOR m_backgroundColor;
        char m_align;
    };
    #pragma pack(pop)
    
    typedef struct SObjectMaterial SObjectMaterial;
    #pragma pack(push, 1)
    struct SObjectMaterial {
        union {
            struct CSprite2d* m_pSprite[16];
            struct RwTexture* m_pTextBackground[16];
        };
        D3DCOLOR m_color[16];
        char pad_6[68];
        int m_nType[16];
        BOOL m_bTextureWasCreated[16];
        SMaterialText m_textInfo[16];
        char* m_szText[16];
        struct IDirect3DTexture9* m_pBackgroundTexture[16];
        struct IDirect3DTexture9* m_pTexture[16];
    };
    #pragma pack(pop)
    
    typedef struct SCObject SCObject;
    #pragma pack(push, 1)
    struct SCObject : SCEntity {
        char pad_0[6];
        int m_nModel;
        char pad_1;
        bool m_bDontCollideWithCamera;
        float m_fDrawDistance;
        float field_0;
        SCVector m_position;
        float m_fDistanceToCamera;
        bool m_bDrawLast;
        char pad_2[64];
        SCVector m_rotation;
        char pad_3[5];
        ID m_nAttachedToVehicle;
        ID m_nAttachedToObject;
        SCVector m_attachOffset;
        SCVector m_attachRotation;
        bool m_bSyncRotation;
        SCMatrix m_targetMatrix;
        char pad_4[148];
        char m_bMoving;
        float m_fSpeed;
        char pad_5[99];
        SObjectMaterial m_material;
        BOOL m_bHasCustomMaterial;
        char pad_9[13];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SMaterialText', 0xd7)
    shared.validate_size('struct SObjectMaterial', 0xf74)
    shared.validate_size('struct SCObject', 0x119c)
    
    local CObject_constructor = ffi.cast('void(__thiscall*)(SCObject*, int, SCVector, SCVector, float, int, char, char)', 0xA8880)
    local function CObject_new(...)
        local obj = ffi.new('struct SCObject[1]')
        CObject_constructor(obj, ...)
        return obj
    end
    
    local SCObject_mt = {
        -- Add = ...
        -- Remove = ...
        GetDistance = ffi.cast('float(__thiscall*)(SCObject*, const SCMatrix*)', sampapi.GetAddress(0xA7730)),
        Stop = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA77A0)),
        SetRotation = ffi.cast('void(__thiscall*)(SCObject*, const SCVector*)', sampapi.GetAddress(0xA7810)),
        SetAttachedToVehicle = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*)', sampapi.GetAddress(0xA7880)),
        SetAttachedToObject = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*, char)', sampapi.GetAddress(0xA7910)),
        AttachToVehicle = ffi.cast('void(__thiscall*)(SCObject*, SCVehicle*)', sampapi.GetAddress(0xA79B0)),
        AttachToObject = ffi.cast('void(__thiscall*)(SCObject*, SCObject*)', sampapi.GetAddress(0xA7A30)),
        Rotate = ffi.cast('void(__thiscall*)(SCObject*, SCVector)', sampapi.GetAddress(0xA7B30)),
        AttachedToMovingEntity = ffi.cast('BOOL(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA7C30)),
        SetMaterial = ffi.cast('void(__thiscall*)(SCObject*, int, int, const char*, const char*, D3DCOLOR)', sampapi.GetAddress(0xA7CA0)),
        SetMaterialText = ffi.cast('void(__thiscall*)(SCObject*, int, const char*, char, const char*, char, bool, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0xA7E20)),
        GetMaterialSize = ffi.cast('bool(__thiscall*)(SCObject*, int, int*, int*)', sampapi.GetAddress(0xA83F0)),
        Render = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA86D0)),
        Process = ffi.cast('void(__thiscall*)(SCObject*, float)', sampapi.GetAddress(0xA8DC0)),
        ConstructMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA9650)),
        Draw = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA9700)),
        ShutdownMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA8640)),
    }
    mt.set_handler('struct SCObject', '__index', SCObject_mt)
    
    return {
        new = CObject_new,
    }
end

MODULES['v037r3.CObjectEdit'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CObjectEdit
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CPoint'
    shared.require 'CRect'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SObjectEditType {
        OBJECT_EDIT_TYPE_NONE = 0,
        OBJECT_EDIT_TYPE_ATTACHEDOBJECT = 2,
        OBJECT_EDIT_TYPE_OBJECT = 1,
    };
    typedef enum SObjectEditType SObjectEditType;
    
    enum SObjectEditMode {
        OBJECT_EDIT_MODE_POSITION = 0,
        OBJECT_EDIT_MODE_ROTATION = 1,
        OBJECT_EDIT_MODE_SCALE = 2,
    };
    typedef enum SObjectEditMode SObjectEditMode;
    
    enum SObjectEditProcessType {
        OBJECT_EDIT_PROCESS_TYPE_XAXIS = 0,
        OBJECT_EDIT_PROCESS_TYPE_YAXIS = 1,
        OBJECT_EDIT_PROCESS_TYPE_ZAXIS = 2,
        OBJECT_EDIT_PROCESS_TYPE_SETPOSITION = 3,
        OBJECT_EDIT_PROCESS_TYPE_SETROTATION = 4,
        OBJECT_EDIT_PROCESS_TYPE_SETSCALE = 5,
        OBJECT_EDIT_PROCESS_TYPE_SAVE = 10,
    };
    typedef enum SObjectEditProcessType SObjectEditProcessType;
    
    typedef struct SCObjectEdit SCObjectEdit;
    #pragma pack(push, 1)
    struct SCObjectEdit {
        SCPoint m_CharMaxSize;
        SCRect m_xAxisButtonRect;
        SCRect m_yAxisButtonRect;
        SCRect m_zAxisButtonRect;
        SCRect m_PositionButtonRect;
        SCRect m_RotationButtonRect;
        SCRect m_ScaleButtonRect;
        SCRect m_SaveButtonRect;
        int m_nEditType;
        int m_nEditMode;
        BOOL m_bEnabled;
        BOOL m_bRenderedThisFrame;
        ID m_nEditObjectId;
        unsigned int m_nAttachedObjectIndex;
        BOOL m_bIsPlayerObject;
        SCVector m_vRotation;
        unsigned int m_nLastSentNotificationTick;
        bool m_bRenderScaleButton;
        bool m_bEditingRightNow;
        bool m_bTopXOfObjectIsOnLeftOfScreen;
        bool m_bTopYOfObjectIsOnLeftOfScreen;
        bool m_bTopZOfObjectIsOnLeftOfScreen;
        SCPoint m_EditStartPos;
        SCPoint m_CursorPosInGame;
        BOOL m_bObjectXSizeYCoordDiffMoreThanX;
        BOOL m_bObjectYSizeYCoordDiffMoreThanX;
        BOOL m_bObjectZSizeYCoordDiffMoreThanX;
        SCMatrix m_entityMatrix;
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXLine* m_pLine;
        struct ID3DXFont* m_pIconFontSmall;
        struct ID3DXFont* m_pIconFontBig;
        int m_nProcessType;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectEdit', 0x117)
    
    local CObjectEdit_constructor = ffi.cast('SCObjectEdit*(__thiscall*)(SCObjectEdit*, IDirect3DDevice9*)', 0x71470)
    local function CObjectEdit_new(...)
        local obj = ffi.new('struct SCObjectEdit[1]')
        CObjectEdit_constructor(obj, ...)
        return obj
    end
    
    local GetMaxSizeChar = ffi.cast('const char*(__cdecl*)()', sampapi.GetAddress(0x718A0))
    
    local SCObjectEdit_mt = {
        WorldToScreen = ffi.cast('float(__thiscall*)(SCObjectEdit*, SCVector*, float*)', sampapi.GetAddress(0x71530)),
        RenderAxes = ffi.cast('int(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x71630)),
        GetRenderChar = ffi.cast('const char*(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x718B0)),
        TryChangeProcessType = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x719B0)),
        SetEditMode = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditMode)', sampapi.GetAddress(0x71B00)),
        ResetMousePos = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x71CD0)),
        EnterEditObject = ffi.cast('void(__thiscall*)(SCObjectEdit*, ID, BOOL)', sampapi.GetAddress(0x71D30)),
        SendEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x721C0)),
        SendAttachedEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x723D0)),
        Disable = ffi.cast('void(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x724D0)),
        RenderControlsForObject = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x72540)),
        ApplyChanges = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditProcessType, float)', sampapi.GetAddress(0x72D70)),
        ProcessMouseMove = ffi.cast('float(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x72D90)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, int, int, int)', sampapi.GetAddress(0x72E60)),
        Render = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x73090)),
    }
    mt.set_handler('struct SCObjectEdit', '__index', SCObjectEdit_mt)
    
    local function RefObjectEdit() return ffi.cast('SCObjectEdit**', sampapi.GetAddress(0x26E8A8))[0] end
    
    return {
        new = CObjectEdit_new,
        GetMaxSizeChar = GetMaxSizeChar,
        RefObjectEdit = RefObjectEdit,
    }
end

MODULES['v037r3.CObjectMaterialText'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CObjectMaterialText
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectMaterialText SCObjectMaterialText;
    #pragma pack(push, 1)
    struct SCObjectMaterialText {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
        struct ID3DXSprite* m_pSprite_0;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectMaterialText', 0xc)
    
    local CObjectMaterialText_constructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*, IDirect3DDevice9*)', 0x70190)
    local CObjectMaterialText_destructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', 0x701B0)
    local function CObjectMaterialText_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectMaterialText[1]'), CObjectMaterialText_destructor)
        CObjectMaterialText_constructor(obj, ...)
        return obj
    end
    
    local SCObjectMaterialText_mt = {
        OnResetDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x70170)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x70140)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCObjectMaterialText*, const char*, const char*, char, int, int, D3DCOLOR, D3DCOLOR, bool, char)', sampapi.GetAddress(0x701C0)),
    }
    mt.set_handler('struct SCObjectMaterialText', '__index', SCObjectMaterialText_mt)
    
    local function RefObjectMaterialTextManager() return ffi.cast('SCObjectMaterialText**', sampapi.GetAddress(0x26E8EC))[0] end
    
    return {
        new = CObjectMaterialText_new,
        RefObjectMaterialTextManager = RefObjectMaterialTextManager,
    }
end

MODULES['v037r3.CObjectPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CObjectPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_OBJECTS = 1000,
    };
    
    typedef struct SCObjectPool SCObjectPool;
    #pragma pack(push, 1)
    struct SCObjectPool {
        int m_nLargestId;
        BOOL m_bNotEmpty[1000];
        SCObject* m_pObject[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectPool', 0x1f44)
    
    local CObjectPool_constructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0x124B0)
    local CObjectPool_destructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0x12E10)
    local function CObjectPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectPool[1]'), CObjectPool_destructor)
        CObjectPool_constructor(obj, ...)
        return obj
    end
    
    local SCObjectPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12450)),
        GetCount = ffi.cast('int(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x124E0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0x12500)),
        Create = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID, int, SCVector, SCVector, float)', sampapi.GetAddress(0x12580)),
        Find = ffi.cast('SCObject * (__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0x12680)),
        GetId = ffi.cast('int(__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0x126C0)),
        Process = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12700)),
        ConstructMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x127C0)),
        ShutdownMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12800)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12840)),
        DrawLast = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12880)),
        Get = ffi.cast('SCObject * (__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0x2DC0)),
    }
    mt.set_handler('struct SCObjectPool', '__index', SCObjectPool_mt)
    
    return {
        new = CObjectPool_new,
    }
end

MODULES['v037r3.CObjectSelection'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CObjectSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectSelection SCObjectSelection;
    #pragma pack(push, 1)
    struct SCObjectSelection {
        BOOL m_bIsActive;
        ID m_nHoveredObject;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectSelection', 0x6)
    
    local CObjectSelection_constructor = ffi.cast('void(__thiscall*)(SCObjectSelection*)', 0x6D290)
    local function CObjectSelection_new(...)
        local obj = ffi.new('struct SCObjectSelection[1]')
        CObjectSelection_constructor(obj, ...)
        return obj
    end
    
    local SCObjectSelection_mt = {
        DefineObject = ffi.cast('ID(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6D2A0)),
        DrawLabels = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6D2F0)),
        Enable = ffi.cast('void(__thiscall*)(SCObjectSelection*, BOOL)', sampapi.GetAddress(0x6D410)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6D490)),
        SendNotification = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6D560)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectSelection*, int, int, int)', sampapi.GetAddress(0x6D6D0)),
    }
    mt.set_handler('struct SCObjectSelection', '__index', SCObjectSelection_mt)
    
    local function RefObjectSelection() return ffi.cast('SCObjectSelection**', sampapi.GetAddress(0x26E8AC))[0] end
    
    return {
        new = CObjectSelection_new,
        RefObjectSelection = RefObjectSelection,
    }
end

MODULES['v037r3.CPed'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CPed
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    typedef struct SCObject SCObject;
    struct SCObject;
    
    enum {
        MAX_ACCESSORIES = 10,
    };
    
    enum SStuffType {
        STUFF_TYPE_NONE = 0,
        STUFF_TYPE_BEER = 1,
        STUFF_TYPE_DYN_BEER = 2,
        STUFF_TYPE_PINT_GLASS = 3,
        STUFF_TYPE_CIGGI = 4,
    };
    typedef enum SStuffType SStuffType;
    
    typedef struct SAccessory SAccessory;
    #pragma pack(push, 1)
    struct SAccessory {
        int m_nModel;
        int m_nBone;
        SCVector m_offset;
        SCVector m_rotation;
        SCVector m_scale;
        D3DCOLOR m_firstMaterialColor;
        D3DCOLOR m_secondMaterialColor;
    };
    #pragma pack(pop)
    
    typedef struct SCPed SCPed;
    #pragma pack(push, 1)
    struct SCPed : SCEntity {
        BOOL m_bUsingCellphone;
        struct {
            BOOL m_bNotEmpty[10];
            SAccessory m_info[10];
            SCObject* m_pObject[10];
        } m_accessories;
        struct CPed* m_pGamePed;
        unsigned int pad_2a8[2];
        unsigned char m_nPlayerNumber;
        unsigned int pad_2b1[2];
        GTAREF m_parachuteObject;
        GTAREF m_urinatingParticle;
        struct {
            int m_nType;
            GTAREF m_object;
            unsigned int m_nDrunkLevel;
        } m_stuff;
        GTAREF m_arrow;
        unsigned char field_2de;
        BOOL m_bDoesDancing;
        unsigned int m_nDanceStyle;
        unsigned int m_nLastDanceMove;
        unsigned char pad_2de[20];
        BOOL m_bDoesUrinating;
        unsigned char pad[55];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAccessory', 0x34)
    shared.validate_size('struct SCPed', 0x32d)
    
    local CPed_constructor = ffi.cast('void(__thiscall*)(SCPed*)', 0xAB1E0)
    local function CPed_new(...)
        local obj = ffi.new('struct SCPed[1]')
        CPed_constructor(obj, ...)
        return obj
    end
    
    local SCPed_mt = {
        ResetPointers = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB320)),
        SetInitialState = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB340)),
        GetAim = ffi.cast('SAim * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB390)),
        SetAim = ffi.cast('void(__thiscall*)(SCPed*, const SAim*)', sampapi.GetAddress(0xAB3A0)),
        GetCurrentWeapon = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB3C0)),
        GetVehicleRef = ffi.cast('GTAREF(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB400)),
        DeleteArrow = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB420)),
        IsOnScreen = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB450)),
        SetImmunities = ffi.cast('void(__thiscall*)(SCPed*, BOOL, BOOL, BOOL, BOOL, BOOL)', sampapi.GetAddress(0xAB470)),
        GetHealth = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB4C0)),
        SetHealth = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAB4E0)),
        GetArmour = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB500)),
        SetArmour = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAB520)),
        GetFlags = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB540)),
        SetFlags = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAB560)),
        IsDead = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB580)),
        GetState = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB5B0)),
        SetState = ffi.cast('void(__thiscall*)(SCPed*, char)', sampapi.GetAddress(0xAB5C0)),
        GetRotation = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB600)),
        ForceRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAB680)),
        SetRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAB6D0)),
        IsPassenger = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB730)),
        GetVehicle = ffi.cast('struct CVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB770)),
        ClearWeapons = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB780)),
        SetArmedWeapon = ffi.cast('void(__thiscall*)(SCPed*, int, bool)', sampapi.GetAddress(0xAB7D0)),
        RemoveWeaponWhenEnteringVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB880)),
        GetCurrentWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB8B0)),
        CurrentWeaponHasAmmo = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB8D0)),
        GetDistanceToEntity = ffi.cast('float(__thiscall*)(SCPed*, const SCEntity*)', sampapi.GetAddress(0xAB910)),
        GetVehicleSeatIndex = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAB970)),
        PutIntoVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, int)', sampapi.GetAddress(0xABA00)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, BOOL)', sampapi.GetAddress(0xABB80)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABC50)),
        WarpFromVehicle = ffi.cast('void(__thiscall*)(SCPed*, SCVector)', sampapi.GetAddress(0xABCE0)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCPed*, const SCVector*, float)', sampapi.GetAddress(0xABEC0)),
        SetControllable = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xABF00)),
        GetDeathInfo = ffi.cast('char(__thiscall*)(SCPed*, ID*)', sampapi.GetAddress(0xABFC0)),
        GetFloor = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC180)),
        GetCurrentWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC230)),
        HandsUp = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC280)),
        DoesHandsUp = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC2D0)),
        HoldObject = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAC330)),
        EnableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC480)),
        DisableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC4D0)),
        HasJetpack = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC530)),
        EnablePassengerDrivebyMode = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC700)),
        Extinguish = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC860)),
        GetCurrentWeaponAmmo = ffi.cast('unsigned short(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC8C0)),
        GetWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAC900)),
        SetWalkStyle = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xAC940)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCPed*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0xAC9A0)),
        LinkToInterior = ffi.cast('void(__thiscall*)(SCPed*, char, BOOL)', sampapi.GetAddress(0xACAB0)),
        DestroyParachute = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACB50)),
        OpenParachute = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACC40)),
        ProcessParachuteEvent = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xACD90)),
        IsOnGround = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACFD0)),
        ResetDamageEntity = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACFF0)),
        RemoveWeaponModel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD020)),
        GetAimZ = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD060)),
        SetAimZ = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAD0A0)),
        GetContactEntity = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD110)),
        GetContactVehicle = ffi.cast('struct CVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD120)),
        GetStat = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD150)),
        PerformingCustomAnimation = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD170)),
        StartDancing = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD240)),
        StopDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD290)),
        DoesDancing = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD2D0)),
        GetAnimationForDance = ffi.cast('const char*(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD2E0)),
        DropStuff = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD370)),
        GetStuff = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD400)),
        ApplyStuff = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD410)),
        ProcessDrunk = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD560)),
        GetDrunkLevel = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD710)),
        SetDrunkLevel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD720)),
        ApplyCommandTask = ffi.cast('void(__thiscall*)(SCPed*, const char*, int, int, int, int, int, int, int, int, int)', sampapi.GetAddress(0xAD740)),
        DestroyCommandTask = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD790)),
        EnableCellphone = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xAD7E0)),
        UsingCellphone = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD810)),
        SetFightingStyle = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD840)),
        StartUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD870)),
        StopUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD950)),
        DoesUrinating = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD9D0)),
        GetLoadedShoppingDataSubsection = ffi.cast('const char*(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADA50)),
        LoadShoppingDataSubsection = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xADA70)),
        GetAimedPed = ffi.cast('struct CPed * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE6D0)),
        SetKeys = ffi.cast('void(__thiscall*)(SCPed*, short, short, short)', sampapi.GetAddress(0xAEAB0)),
        GetKeys = ffi.cast('short(__thiscall*)(SCPed*, short*, short*)', sampapi.GetAddress(0xAED40)),
        CreateArrow = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAEEA0)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAF6C0)),
        Kill = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAF740)),
        SetWeaponAmmo = ffi.cast('void(__thiscall*)(SCPed*, unsigned char, unsigned short)', sampapi.GetAddress(0xAF7F0)),
        ProcessDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAF820)),
        GiveStuff = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAFA40)),
        Destroy = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xB0710)),
        SetCameraMode = ffi.cast('void(__thiscall*)(SCPed*, char)', sampapi.GetAddress(0x13F70)),
        SetCameraExtZoomAndAspectRatio = ffi.cast('void(__thiscall*)(SCPed*, float, float)', sampapi.GetAddress(0x13F90)),
        HasAccessory = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE5A0)),
        DeleteAccessory = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAE5C0)),
        GetAccessoryState = ffi.cast('BOOL(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAE620)),
        DeleteAllAccessories = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xB0220)),
        AddAccessory = ffi.cast('void(__thiscall*)(SCPed*, int, const SAccessory*)', sampapi.GetAddress(0xB0280)),
        GetAccessory = ffi.cast('SCObject * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0x13330)),
        GetCameraMode = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0x2CB0)),
        GetBonePosition = ffi.cast('void(__thiscall*)(SCPed*, unsigned int, SCVector*)', sampapi.GetAddress(0xADBF0)),
    }
    mt.set_handler('struct SCPed', '__index', SCPed_mt)
    
    local AimStuff = {}
    
    return {
        new = CPed_new,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CPickupPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CPickupPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SPickup SPickup;
    #pragma pack(push, 1)
    struct SPickup {
        int m_nModel;
        int m_nType;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SWeaponPickup SWeaponPickup;
    #pragma pack(push, 1)
    struct SWeaponPickup {
        bool m_bExists;
        ID m_nExOwner;
    };
    #pragma pack(pop)
    
    enum {
        MAX_PICKUPS = 4096,
    };
    
    typedef struct SCPickupPool SCPickupPool;
    #pragma pack(push, 1)
    struct SCPickupPool {
        int m_nCount;
        GTAREF m_handle[4096];
        int m_nId[4096];
        long unsigned int m_nTimer[4096];
        SWeaponPickup m_weapon[4096];
        SPickup m_object[4096];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPickup', 0x14)
    shared.validate_size('struct SWeaponPickup', 0x3)
    shared.validate_size('struct SCPickupPool', 0x23004)
    
    local CPickupPool_constructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0x8130)
    local CPickupPool_destructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0x130C0)
    local function CPickupPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPickupPool[1]'), CPickupPool_destructor)
        CPickupPool_constructor(obj, ...)
        return obj
    end
    
    local SCPickupPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCPickupPool*, SPickup*, int)', sampapi.GetAddress(0x12F20)),
        CreateWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, int, SCVector, int, ID)', sampapi.GetAddress(0x12E30)),
        Delete = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x12FD0)),
        DeleteWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, ID)', sampapi.GetAddress(0x13030)),
        GetIndex = ffi.cast('int(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x13090)),
        SendNotification = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x130F0)),
        Process = ffi.cast('void(__thiscall*)(SCPickupPool*)', sampapi.GetAddress(0x131D0)),
    }
    mt.set_handler('struct SCPickupPool', '__index', SCPickupPool_mt)
    
    return {
        new = CPickupPool_new,
    }
end

MODULES['v037r3.CPlayerInfo'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CPlayerInfo
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.CRemotePlayer'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.Synchronization'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerInfo SCPlayerInfo;
    #pragma pack(push, 1)
    struct SCPlayerInfo {
        SCRemotePlayer* m_pPlayer;
        int m_nPing;
        int __aling;
        string m_szNick;
        int m_nScore;
        BOOL m_bIsNPC;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerInfo', 0x2c)
    
    local CPlayerInfo_constructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*, const char*, BOOL)', 0x13DE0)
    local CPlayerInfo_destructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*)', 0x13B60)
    local function CPlayerInfo_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerInfo[1]'), CPlayerInfo_destructor)
        CPlayerInfo_constructor(obj, ...)
        return obj
    end
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CPlayerInfo_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CPlayerPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CPlayerPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.CLocalPlayer'
    shared.require 'v037r3.CPlayerInfo'
    shared.require 'v037r3.CRemotePlayer'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.Synchronization'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    enum {
        MAX_PLAYERS = 1004,
    };
    
    typedef struct SCPlayerPool SCPlayerPool;
    #pragma pack(push, 1)
    struct SCPlayerPool {
        int m_nLargestId;
        SCPlayerInfo* m_pObject[1004];
        BOOL m_bNotEmpty[1004];
        BOOL m_bPrevCollisionFlag[1004];
        struct {
            int m_nPing;
            int m_nScore;
            ID m_nId;
            int __align;
            string m_szName;
            SCLocalPlayer* m_pObject;
        } m_localInfo;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerPool', 0x2f3e)
    
    local CPlayerPool_constructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x13BE0)
    local CPlayerPool_destructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x13D40)
    local function CPlayerPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerPool[1]'), CPlayerPool_destructor)
        CPlayerPool_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13400)),
        Process = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13470)),
        Find = ffi.cast('ID(__thiscall*)(SCPlayerPool*, struct CPed*)', sampapi.GetAddress(0x13570)),
        Deactivate = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13790)),
        ForceCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x138C0)),
        RestoreCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13930)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID, int)', sampapi.GetAddress(0x13CB0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID, const char*, BOOL)', sampapi.GetAddress(0x13E80)),
        GetPlayer = ffi.cast('SCRemotePlayer * (__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10F0)),
        GetLocalPlayerName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0xA170)),
        IsDisconnected = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10D0)),
        IsConnected = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10B0)),
        SetLocalPlayerName = ffi.cast('void(__thiscall*)(SCPlayerPool*, const char*)', sampapi.GetAddress(0xB5C0)),
        SetAt = ffi.cast('void(__thiscall*)(SCPlayerPool*, ID, SCPlayerInfo*)', sampapi.GetAddress(0x133E0)),
        GetScore = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6E0E0)),
        GetPing = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6E110)),
        GetName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x16F00)),
        GetLocalPlayerPing = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6E150)),
        GetLocalPlayerScore = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6E140)),
        GetCount = ffi.cast('int(__thiscall*)(SCPlayerPool*, BOOL)', sampapi.GetAddress(0x13670)),
        GetLocalPlayer = ffi.cast('SCLocalPlayer * (__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x1A30)),
        FindAccessory = ffi.cast('SCObject * (__thiscall*)(SCPlayerPool*, struct CObject*)', sampapi.GetAddress(0x137F0)),
    }
    mt.set_handler('struct SCPlayerPool', '__index', SCPlayerPool_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CPlayerPool_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CPlayerTags'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CPlayerTags
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerTags SCPlayerTags;
    #pragma pack(push, 1)
    struct SCPlayerTags {
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DStateBlock9* m_pStates;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerTags', 0xc)
    
    local CPlayerTags_constructor = ffi.cast('void(__thiscall*)(SCPlayerTags*, IDirect3DDevice9*)', 0x6C580)
    local CPlayerTags_destructor = ffi.cast('void(__thiscall*)(SCPlayerTags*)', 0x6C5B0)
    local function CPlayerTags_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerTags[1]'), CPlayerTags_destructor)
        CPlayerTags_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerTags_mt = {
        EndHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6C5E0)),
        BeginLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6C610)),
        EndLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6C620)),
        DrawLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, const char*, D3DCOLOR, float, bool, int)', sampapi.GetAddress(0x6C630)),
        DrawHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, float, float, float)', sampapi.GetAddress(0x6C930)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CEE0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CF10)),
        BeginHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CF40)),
    }
    mt.set_handler('struct SCPlayerTags', '__index', SCPlayerTags_mt)
    
    local function RefPlayerTags() return ffi.cast('SCPlayerTags**', sampapi.GetAddress(0x26E890))[0] end
    
    return {
        new = CPlayerTags_new,
        RefPlayerTags = RefPlayerTags,
    }
end

MODULES['v037r3.CRemotePlayer'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CRemotePlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r3.CVehicle'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.ControllerState'
    shared.require 'v037r3.Synchronization'
    shared.require 'v037r3.AimStuff'
    
    shared.ffi.cdef[[
    enum SPlayerState {
        PLAYER_STATE_NONE = 0,
        PLAYER_STATE_ONFOOT = 17,
        PLAYER_STATE_DRIVER = 19,
        PLAYER_STATE_PASSENGER = 18,
        PLAYER_STATE_WASTED = 32,
        PLAYER_STATE_SPAWNED = 33,
    };
    typedef enum SPlayerState SPlayerState;
    
    enum SUpdateType {
        UPDATE_TYPE_NONE = 0,
        UPDATE_TYPE_ONFOOT = 16,
        UPDATE_TYPE_INCAR = 17,
        UPDATE_TYPE_PASSENGER = 18,
    };
    typedef enum SUpdateType SUpdateType;
    
    enum SPlayerStatus {
        PLAYER_STATUS_TIMEOUT = 2,
    };
    typedef enum SPlayerStatus SPlayerStatus;
    
    typedef struct SCRemotePlayer SCRemotePlayer;
    #pragma pack(push, 1)
    struct SCRemotePlayer {
        SCPed* m_pPed;
        SCVehicle* m_pVehicle;
        ID m_nId;
        ID m_nVehicleId;
        int field_1;
        BOOL m_bDrawLabels;
        BOOL m_bHasJetpack;
        unsigned char m_nSpecialAction;
        SIncarData m_incarData;
        STrailerData m_trailerData;
        SAimData m_aimData;
        SPassengerData m_passengerData;
        SOnfootData m_onfootData;
        unsigned char m_nTeam;
        unsigned char m_nState;
        unsigned char m_nSeatId;
        int field_3;
        BOOL m_bPassengerDriveBy;
        SCVector m_onfootTargetPosition;
        SCVector m_onfootTargetSpeed;
        SCVector m_incarTargetPosition;
        SCVector m_incarTargetSpeed;
        char pad_1[76];
        SCVector m_positionDifference;
        struct {
            float real;
            SCVector imag;
        } m_incarTargetRotation;
        float m_fReportedArmour;
        float m_fReportedHealth;
        char pad_2[12];
        SAnimation m_animation;
        unsigned char m_nUpdateType;
        TICK m_lastUpdate;
        TICK m_lastTimestamp;
        BOOL m_bPerformingCustomAnimation;
        int m_nStatus;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        BOOL m_bMarkerState;
        struct {
            int x;
            int y;
            int z;
        } m_markerPosition;
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCRemotePlayer', 0x1fd)
    
    local CRemotePlayer_constructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x16040)
    local CRemotePlayer_destructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x160C0)
    local function CRemotePlayer_new(...)
        local obj = ffi.gc(ffi.new('struct SCRemotePlayer[1]'), CRemotePlayer_destructor)
        CRemotePlayer_constructor(obj, ...)
        return obj
    end
    
    local SCRemotePlayer_mt = {
        ProcessHead = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x13FD0)),
        SetMarkerState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, BOOL)', sampapi.GetAddress(0x14120)),
        SetMarkerPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, int, int, int)', sampapi.GetAddress(0x14160)),
        SurfingOnVehicle = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14200)),
        SurfingOnObject = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14230)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14260)),
        OnEnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14410)),
        OnExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x144E0)),
        ProcessSpecialAction = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14530)),
        UpdateOnfootSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14780)),
        UpdateOnfootRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14B10)),
        SetOnfootTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCVector*, SCVector*)', sampapi.GetAddress(0x14BE0)),
        UpdateIncarSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14C50)),
        UpdateIncarRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14F50)),
        SetIncarTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, SCVector*)', sampapi.GetAddress(0x150C0)),
        UpdateTrain = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, float)', sampapi.GetAddress(0x15130)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        ResetData = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15A50)),
        GetDistanceToPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*, SCRemotePlayer*)', sampapi.GetAddress(0x15B40)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15BB0)),
        SetColor = ffi.cast('void(__thiscall*)(SCRemotePlayer*, D3DCOLOR)', sampapi.GetAddress(0x15BE0)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15C00)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15C10)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*, ID, BOOL)', sampapi.GetAddress(0x15C30)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15CC0)),
        ChangeState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, char, char)', sampapi.GetAddress(0x15CF0)),
        GetStatus = ffi.cast('int(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15DB0)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Process = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16110)),
        Spawn = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*, int, int, int, SCVector*, float, D3DCOLOR, char)', sampapi.GetAddress(0x16A90)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15230)),
        Remove = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16E70)),
        Kill = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16EB0)),
        Chat = ffi.cast('void(__thiscall*)(SCRemotePlayer*, const char*)', sampapi.GetAddress(0x16F60)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x1080)),
    }
    mt.set_handler('struct SCRemotePlayer', '__index', SCRemotePlayer_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CRemotePlayer_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r3.CScoreboard'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CScoreboard
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    typedef struct SCScoreboard SCScoreboard;
    #pragma pack(push, 1)
    struct SCScoreboard {
        BOOL m_bIsEnabled;
        int m_nPlayerCount;
        float m_position[2];
        float m_fScalar;
        float m_size[2];
        float pad_[5];
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        int m_nCurrentOffset;
        BOOL m_bIsSorted;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCScoreboard', 0x44)
    
    local CScoreboard_constructor = ffi.cast('void(__thiscall*)(SCScoreboard*, IDirect3DDevice9*)', 0x6E2C0)
    local function CScoreboard_new(...)
        local obj = ffi.new('struct SCScoreboard[1]')
        CScoreboard_constructor(obj, ...)
        return obj
    end
    
    local SCScoreboard_mt = {
        Recalc = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6E1C0)),
        GetRect = ffi.cast('void(__thiscall*)(SCScoreboard*, SCRect*)', sampapi.GetAddress(0x6E220)),
        Close = ffi.cast('void(__thiscall*)(SCScoreboard*, bool)', sampapi.GetAddress(0x6E270)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCScoreboard*, CDXUTDialog*)', sampapi.GetAddress(0x6E340)),
        SendNotification = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6E4A0)),
        UpdateList = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6E5C0)),
        Draw = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6E960)),
        Enable = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6EC80)),
    }
    mt.set_handler('struct SCScoreboard', '__index', SCScoreboard_mt)
    
    local function RefScoreboard() return ffi.cast('SCScoreboard**', sampapi.GetAddress(0x26E894))[0] end
    
    return {
        new = CScoreboard_new,
        RefScoreboard = RefScoreboard,
    }
end

MODULES['v037r3.CSpawnScreen'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CSpawnScreen
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r3.CFont'
    shared.require 'v037r3.CFonts'
    
    shared.ffi.cdef[[
    typedef struct SCSpawnScreen SCSpawnScreen;
    #pragma pack(push, 1)
    struct SCSpawnScreen {
        BOOL m_bEnabled;
        char* m_szSpawnText;
        SCFonts* m_pFont;
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DStateBlock9* m_pStateBlockSaved;
        struct IDirect3DStateBlock9* m_pStateBlockDraw;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSpawnScreen', 0x20)
    
    local function RefSpawnScreen() return ffi.cast('SCSpawnScreen**', sampapi.GetAddress(0x26E8D8))[0] end
    local CSpawnScreen_constructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*, IDirect3DDevice9*)', 0x70800)
    local CSpawnScreen_destructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', 0x70840)
    local function CSpawnScreen_new(...)
        local obj = ffi.gc(ffi.new('struct SCSpawnScreen[1]'), CSpawnScreen_destructor)
        CSpawnScreen_constructor(obj, ...)
        return obj
    end
    
    local SCSpawnScreen_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCSpawnScreen*, const char*)', sampapi.GetAddress(0x704A0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x70500)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x707B0)),
        Draw = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x708A0)),
    }
    mt.set_handler('struct SCSpawnScreen', '__index', SCSpawnScreen_mt)
    
    return {
        RefSpawnScreen = RefSpawnScreen,
        new = CSpawnScreen_new,
    }
end

MODULES['v037r3.CSrvNetStats'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CSrvNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCSrvNetStats SCSrvNetStats;
    #pragma pack(push, 1)
    struct SCSrvNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSrvNetStats', 0x18)
    
    local CSrvNetStats_constructor = ffi.cast('void(__thiscall*)(SCSrvNetStats*, IDirect3DDevice9*)', 0x70B30)
    local function CSrvNetStats_new(...)
        local obj = ffi.new('struct SCSrvNetStats[1]')
        CSrvNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCSrvNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCSrvNetStats*)', sampapi.GetAddress(0x70B70)),
    }
    mt.set_handler('struct SCSrvNetStats', '__index', SCSrvNetStats_mt)
    
    local function RefServerNetStatistics() return ffi.cast('SCSrvNetStats**', sampapi.GetAddress(0x26E8B8))[0] end
    
    return {
        new = CSrvNetStats_new,
        RefServerNetStatistics = RefServerNetStatistics,
    }
end

MODULES['v037r3.CTextDraw'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CTextDraw
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STransmit STransmit;
    #pragma pack(push, 1)
    struct STransmit {
        union {
            struct {
                unsigned char m_bBox : 1;
                unsigned char m_bLeft : 1;
                unsigned char m_bRight : 1;
                unsigned char m_bCenter : 1;
                unsigned char m_bProportional : 1;
            };
            unsigned char m_nFlags;
        };
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        float m_fBoxWidth;
        float m_fBoxHeight;
        D3DCOLOR m_boxColor;
        unsigned char m_nShadow;
        bool m_bOutline;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nStyle;
        unsigned char unknown;
        float m_fX;
        float m_fY;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
    };
    #pragma pack(pop)
    
    typedef struct SData SData;
    #pragma pack(push, 1)
    struct SData {
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        unsigned char unknown;
        unsigned char m_bCenter;
        unsigned char m_bBox;
        float m_fBoxSizeX;
        float m_fBoxSizeY;
        D3DCOLOR m_boxColor;
        unsigned char m_nProportional;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nShadow;
        unsigned char m_nOutline;
        unsigned char m_bLeft;
        unsigned char m_bRight;
        int m_nStyle;
        float m_fX;
        float m_fY;
        unsigned char pad_[8];
        long unsigned int field_99B;
        long unsigned int field_99F;
        long unsigned int m_nIndex;
        unsigned char field_9A7;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
        unsigned char field_9BE;
        unsigned char field_9BF;
        unsigned char field_9C0;
        long unsigned int field_9C1;
        long unsigned int field_9C5;
        long unsigned int field_9C9;
        long unsigned int field_9CD;
        unsigned char field_9D1;
        long unsigned int field_9D2;
    };
    #pragma pack(pop)
    
    typedef struct SCTextDraw SCTextDraw;
    #pragma pack(push, 1)
    struct SCTextDraw {
        char m_szText[801];
        char m_szString[1602];
        SData m_data;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STransmit', 0x3f)
    shared.validate_size('struct SData', 0x73)
    shared.validate_size('struct SCTextDraw', 0x9d6)
    
    local CTextDraw_constructor = ffi.cast('void(__thiscall*)(SCTextDraw*, STransmit*, const char*)', 0xB2E50)
    local CTextDraw_destructor = ffi.cast('void(__thiscall*)(SCTextDraw*)', 0xB26C0)
    local function CTextDraw_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDraw[1]'), CTextDraw_destructor)
        CTextDraw_constructor(obj, ...)
        return obj
    end
    
    local SCTextDraw_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCTextDraw*, const char*)', sampapi.GetAddress(0xB26D0)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDraw*)', sampapi.GetAddress(0xB2BF0)),
    }
    mt.set_handler('struct SCTextDraw', '__index', SCTextDraw_mt)
    
    return {
        new = CTextDraw_new,
    }
end

MODULES['v037r3.CTextDrawPool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CTextDrawPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CTextDraw'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_TEXTDRAWS = 2048,
        MAX_LOCAL_TEXTDRAWS = 256,
    };
    
    typedef struct SCTextDrawPool SCTextDrawPool;
    #pragma pack(push, 1)
    struct SCTextDrawPool {
        BOOL m_bNotEmpty[2304];
        SCTextDraw* m_pObject[2304];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawPool', 0x4800)
    
    local CTextDrawPool_constructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1E050)
    local CTextDrawPool_destructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1E180)
    local function CTextDrawPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDrawPool[1]'), CTextDrawPool_destructor)
        CTextDrawPool_constructor(obj, ...)
        return obj
    end
    
    local SCTextDrawPool_mt = {
        Delete = ffi.cast('void(__thiscall*)(SCTextDrawPool*, ID)', sampapi.GetAddress(0x1E0A0)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', sampapi.GetAddress(0x1E0E0)),
        Create = ffi.cast('SCTextDraw * (__thiscall*)(SCTextDrawPool*, int, STransmit*, const char*)', sampapi.GetAddress(0x1E1C0)),
    }
    mt.set_handler('struct SCTextDrawPool', '__index', SCTextDrawPool_mt)
    
    return {
        new = CTextDrawPool_new,
    }
end

MODULES['v037r3.CTextDrawSelection'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CTextDrawSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCTextDrawSelection SCTextDrawSelection;
    #pragma pack(push, 1)
    struct SCTextDrawSelection {
        BOOL m_bIsActive;
        D3DCOLOR m_hoveredColor;
        ID m_nHoveredId;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawSelection', 0xa)
    
    local SCTextDrawSelection_mt = {
        ResetTextDraws = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x70BC0)),
        RawProcess = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x70C20)),
        Process = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x70D20)),
        Enable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*, D3DCOLOR)', sampapi.GetAddress(0x70D50)),
        SendNotification = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x70D90)),
        Disable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x70E30)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCTextDrawSelection*, int, int, int)', sampapi.GetAddress(0x70E80)),
    }
    mt.set_handler('struct SCTextDrawSelection', '__index', SCTextDrawSelection_mt)
    
    local function RefTextDrawSelection() return ffi.cast('SCTextDrawSelection**', sampapi.GetAddress(0x26E8B0))[0] end
    
    return {
        RefTextDrawSelection = RefTextDrawSelection,
    }
end

MODULES['v037r3.CVehicle'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CVehicle
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_LICENSE_PLATE_TEXT = 32,
    };
    
    typedef struct SCVehicle SCVehicle;
    #pragma pack(push, 1)
    struct SCVehicle : SCEntity {
        SCVehicle* m_pTrailer;
        struct CVehicle* m_pGameVehicle;
        BOOL m_bEngineOn;
        BOOL m_bIsLightsOn;
        BOOL m_bIsInvulnerable;
        int pad_5c;
        BOOL m_bIsLocked;
        bool m_bIsObjective;
        BOOL m_bObjectiveBlipCreated;
        TICK m_timeSinceLastDriven;
        BOOL m_bHasBeenDriven;
        int pad_71;
        BOOL m_bEngineState;
        unsigned char m_nPrimaryColor;
        unsigned char m_nSecondaryColor;
        BOOL m_bNeedsToUpdateColor;
        BOOL m_bUnoccupiedSync;
        BOOL m_bRemoteUnocSync;
        BOOL m_bKeepModelLoaded;
        BOOL m_bHasSiren;
        struct IDirect3DTexture9* m_pLicensePlate;
        char m_szLicensePlateText[33];
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCVehicle', 0xb8)
    
    local CVehicle_constructor = ffi.cast('void(__thiscall*)(SCVehicle*, int, SCVector, float, BOOL, BOOL)', 0xB7B30)
    local function CVehicle_new(...)
        local obj = ffi.new('struct SCVehicle[1]')
        CVehicle_constructor(obj, ...)
        return obj
    end
    
    local SCVehicle_mt = {
        -- Add = ...
        -- Remove = ...
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB6800)),
        ResetPointers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6830)),
        HasDriver = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6850)),
        IsOccupied = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB68A0)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB6900)),
        SetLocked = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB69A0)),
        GetHealth = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6A10)),
        SetHealth = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB6A30)),
        SetColor = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER, NUMBER)', sampapi.GetAddress(0xB6A50)),
        UpdateColor = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6AA0)),
        GetSubtype = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6B00)),
        IsSunk = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6B20)),
        IsWrecked = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6B40)),
        DriverIsPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6B60)),
        HasPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6B90)),
        IsTrainPart = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6BD0)),
        HasTurret = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6C10)),
        EnableSiren = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB6CB0)),
        SirenEnabled = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6CD0)),
        SetLandingGearState = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB6D10)),
        GetLandingGearState = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6DA0)),
        SetHydraThrusters = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB6E10)),
        GetHydraThrusters = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6E30)),
        ProcessMarkers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6E50)),
        Lock = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB6FB0)),
        UpdateLastDrivenTime = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB6FE0)),
        GetTrainSpeed = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7050)),
        SetTrainSpeed = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB7070)),
        SetTires = ffi.cast('void(__thiscall*)(SCVehicle*, char)', sampapi.GetAddress(0xB70B0)),
        GetTires = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB71A0)),
        UpdateDamage = ffi.cast('void(__thiscall*)(SCVehicle*, int, int, char)', sampapi.GetAddress(0xB7230)),
        GetPanelsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB72F0)),
        GetDoorsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7320)),
        GetLightsDamage = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7350)),
        AttachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7380)),
        DetachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB73A0)),
        SetTrailer = ffi.cast('void(__thiscall*)(SCVehicle*, SCVehicle*)', sampapi.GetAddress(0xB73F0)),
        GetTrailer = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7400)),
        GetTractor = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7460)),
        IsTrailer = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB74E0)),
        IsTowtruck = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7540)),
        IsRC = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7570)),
        EnableLights = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB75C0)),
        RemovePassengers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7650)),
        AddComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB7730)),
        RemoveComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB7810)),
        SetPaintjob = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB7850)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB78A0)),
        SetLicensePlateText = ffi.cast('void(__thiscall*)(SCVehicle*, const char*)', sampapi.GetAddress(0xB78B0)),
        SetRotation = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB78D0)),
        ConstructLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7900)),
        ShutdownLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7950)),
        HasSiren = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7A90)),
        GetMaxPassengers = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7AA0)),
        SetWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB7AD0)),
        ClearWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB7B00)),
        EnableEngine = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB81D0)),
    }
    mt.set_handler('struct SCVehicle', '__index', SCVehicle_mt)
    
    return {
        new = CVehicle_new,
    }
end

MODULES['v037r3.CVehiclePool'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.CVehiclePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r3.CEntity'
    shared.require 'v037r3.CVehicle'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_VEHICLES = 2000,
        WAITING_LIST_SIZE = 100,
    };
    
    typedef struct SVehicleInfo SVehicleInfo;
    #pragma pack(push, 1)
    struct SVehicleInfo {
        ID m_nId;
        int m_nType;
        SCVector m_position;
        float m_fRotation;
        NUMBER m_nPrimaryColor;
        NUMBER m_nSecondaryColor;
        float m_fHealth;
        char m_nInterior;
        int m_nDoorDamageStatus;
        int m_nPanelDamageStatus;
        char m_nLightDamageStatus;
        bool m_bDoorsLocked;
        bool m_bHasSiren;
    };
    #pragma pack(pop)
    
    typedef struct SCVehiclePool SCVehiclePool;
    #pragma pack(push, 1)
    struct SCVehiclePool {
        int m_nCount;
        struct {
            SVehicleInfo m_entry[100];
            BOOL m_bNotEmpty[100];
        } m_waitingList;
        SCVehicle* m_pObject[2000];
        BOOL m_bNotEmpty[2000];
        struct CVehicle* m_pGameObject[2000];
        unsigned int pad_6ef4[2000];
        ID m_nLastUndrivenId[2000];
        TICK m_lastUndrivenProcessTick[2000];
        BOOL m_bIsActive[2000];
        BOOL m_bIsDestroyed[2000];
        TICK m_tickWhenDestroyed[2000];
        SCVector m_spawnedAt[2000];
        BOOL m_bNeedsToInitializeLicensePlates;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SVehicleInfo', 0x28)
    shared.validate_size('struct SCVehiclePool', 0x17898)
    
    local CVehiclePool_constructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1E2C0)
    local CVehiclePool_destructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1E910)
    local function CVehiclePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCVehiclePool[1]'), CVehiclePool_destructor)
        CVehiclePool_constructor(obj, ...)
        return obj
    end
    
    local SCVehiclePool_mt = {
        UpdateCount = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E260)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1E330)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, int)', sampapi.GetAddress(0x1E3B0)),
        SetParams = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, bool, bool)', sampapi.GetAddress(0x1E3E0)),
        Find = ffi.cast('ID(__thiscall*)(SCVehiclePool*, struct CVehicle*)', sampapi.GetAddress(0x1E440)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1E470)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1E470)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E4B0)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E4B0)),
        AddToWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*, const SVehicleInfo*)', sampapi.GetAddress(0x1E5C0)),
        ConstructLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E620)),
        ShutdownLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E690)),
        Create = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, SVehicleInfo*)', sampapi.GetAddress(0x1E930)),
        SendDestroyNotification = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1EAE0)),
        ProcessWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EBC0)),
        Process = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EC80)),
        Get = ffi.cast('SCVehicle * (__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1110)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1140)),
    }
    mt.set_handler('struct SCVehiclePool', '__index', SCVehiclePool_mt)
    
    return {
        new = CVehiclePool_new,
    }
end

MODULES['v037r3.Commands'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Commands
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local Default = ffi.cast('CMDPROC', sampapi.GetAddress(0x67D60))
    local TestDeathWindow = ffi.cast('CMDPROC', sampapi.GetAddress(0x67D90))
    local ToggleCameraTargetLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x67E70))
    local SetChatPageSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x67E80))
    local SetChatFontSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x67F00))
    local DrawNameTagStatus = ffi.cast('CMDPROC', sampapi.GetAddress(0x67FB0))
    local DrawChatTimestamps = ffi.cast('CMDPROC', sampapi.GetAddress(0x67FC0))
    local ToggleAudioStreamMessages = ffi.cast('CMDPROC', sampapi.GetAddress(0x68020))
    local ToggleURLMessages = ffi.cast('CMDPROC', sampapi.GetAddress(0x68090))
    local ToggleHUDScaleFix = ffi.cast('CMDPROC', sampapi.GetAddress(0x68100))
    local PrintMemory = ffi.cast('CMDPROC', sampapi.GetAddress(0x68140))
    local SetFrameLimiter = ffi.cast('CMDPROC', sampapi.GetAddress(0x68160))
    local ToggleHeadMoves = ffi.cast('CMDPROC', sampapi.GetAddress(0x681F0))
    local Quit = ffi.cast('CMDPROC', sampapi.GetAddress(0x68270))
    local CmpStat = ffi.cast('CMDPROC', sampapi.GetAddress(0x68280))
    local SavePosition = ffi.cast('CMDPROC', sampapi.GetAddress(0x68290))
    local SavePositionOnly = ffi.cast('CMDPROC', sampapi.GetAddress(0x68410))
    local PrintCurrentInterior = ffi.cast('CMDPROC', sampapi.GetAddress(0x68860))
    local ToggleObjectsLight = ffi.cast('CMDPROC', sampapi.GetAddress(0x68890))
    local ToggleDebugLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x688B0))
    local SendRconCommand = ffi.cast('CMDPROC', sampapi.GetAddress(0x688C0))
    local Debug = {}
    
    Debug.SetPlayerSkin = ffi.cast('CMDPROC', sampapi.GetAddress(0x68590))
    Debug.CreateVehicle = ffi.cast('CMDPROC', sampapi.GetAddress(0x68600))
    Debug.EnableVehicleSelection = ffi.cast('CMDPROC', sampapi.GetAddress(0x68740))
    Debug.SetWorldWeather = ffi.cast('CMDPROC', sampapi.GetAddress(0x68760))
    Debug.SetWorldTime = ffi.cast('CMDPROC', sampapi.GetAddress(0x687B0))
    local Setup = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x689A0))
    
    return {
        Default = Default,
        TestDeathWindow = TestDeathWindow,
        ToggleCameraTargetLabels = ToggleCameraTargetLabels,
        SetChatPageSize = SetChatPageSize,
        SetChatFontSize = SetChatFontSize,
        DrawNameTagStatus = DrawNameTagStatus,
        DrawChatTimestamps = DrawChatTimestamps,
        ToggleAudioStreamMessages = ToggleAudioStreamMessages,
        ToggleURLMessages = ToggleURLMessages,
        ToggleHUDScaleFix = ToggleHUDScaleFix,
        PrintMemory = PrintMemory,
        SetFrameLimiter = SetFrameLimiter,
        ToggleHeadMoves = ToggleHeadMoves,
        Quit = Quit,
        CmpStat = CmpStat,
        SavePosition = SavePosition,
        SavePositionOnly = SavePositionOnly,
        PrintCurrentInterior = PrintCurrentInterior,
        ToggleObjectsLight = ToggleObjectsLight,
        ToggleDebugLabels = ToggleDebugLabels,
        SendRconCommand = SendRconCommand,
        Debug = Debug,
        Setup = Setup,
    }
end

MODULES['v037r3.ControllerState'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.ControllerState
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SControllerState SControllerState;
    #pragma pack(push, 1)
    struct SControllerState {
        short int m_sLeftStickX;
        short int m_sLeftStickY;
        union {
            struct {
                unsigned char m_bLeftShoulder1 : 1;
                unsigned char m_bShockButtonL : 1;
                unsigned char m_bButtonCircle : 1;
                unsigned char m_bButtonCross : 1;
                unsigned char m_bButtonTriangle : 1;
                unsigned char m_bButtonSquare : 1;
                unsigned char m_bRightShoulder2 : 1;
                unsigned char m_bRightShoulder1 : 1;
                unsigned char m_bLeftShoulder2 : 1;
                unsigned char m_bShockButtonR : 1;
                unsigned char m_bPedWalk : 1;
                unsigned char m_bRightStickDown : 1;
                unsigned char m_bRightStickUp : 1;
                unsigned char m_bRightStickRight : 1;
                unsigned char m_bRightStickLeft : 1;
            };
            short int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SControllerState', 0x6)
    
end

MODULES['v037r3.DebugScript'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.DebugScript
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCObjectPool SCObjectPool;
    struct SCObjectPool;
    
    enum {
        LINE_BUFFER_LENGTH = 256,
    };
    ]]
    
    local function RefPrivateObjectPool() return ffi.cast('SCObjectPool**', sampapi.GetAddress(0x14FCFC))[0] end
    local function RefObjectCount() return ffi.cast('unsigned short*', sampapi.GetAddress(0x14FD00))[0] end
    local function RefNewCameraPos() return ffi.cast('SCVector*', sampapi.GetAddress(0x14FCF0))[0] end
    local Initialize = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E2A0))
    local ProcessLine = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E190))
    local GetCommandParams = ffi.cast('char*(__cdecl*)(char*)', sampapi.GetAddress(0x9DDA0))
    local CreateVehicle = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9DF00))
    local CreateObject = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9DDF0))
    
    return {
        RefPrivateObjectPool = RefPrivateObjectPool,
        RefObjectCount = RefObjectCount,
        RefNewCameraPos = RefNewCameraPos,
        Initialize = Initialize,
        ProcessLine = ProcessLine,
        GetCommandParams = GetCommandParams,
        CreateVehicle = CreateVehicle,
        CreateObject = CreateObject,
    }
end

MODULES['v037r3.Exception'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Exception
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_EXCEPTIONS = 9,
    };
    ]]
    
    local function RefCount() return ffi.cast('int*', sampapi.GetAddress(0x125930))[0] end
    local function RefContextRecord() return ffi.cast('void**', sampapi.GetAddress(0x121928))[0] end
    local function ArrayCrashDialogText() return ffi.cast('char* ', sampapi.GetAddress(0x121930)) end
    local Print = ffi.cast('BOOL(__stdcall*)(int, void*, const char*)', sampapi.GetAddress(0x60270))
    local SendCrashReport = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x60060))
    local CrashDialogProc = ffi.cast('BOOL(__stdcall*)(void*, unsigned int, unsigned int, long)', sampapi.GetAddress(0x60130))
    local ConstructCrashDialogText = ffi.cast('void(__cdecl*)(BOOL)', sampapi.GetAddress(0x5FE70))
    local Handler = ffi.cast('long(__stdcall*)(void*)', sampapi.GetAddress(0x60230))
    
    return {
        RefCount = RefCount,
        RefContextRecord = RefContextRecord,
        ArrayCrashDialogText = ArrayCrashDialogText,
        Print = Print,
        SendCrashReport = SendCrashReport,
        CrashDialogProc = CrashDialogProc,
        ConstructCrashDialogText = ConstructCrashDialogText,
        Handler = Handler,
    }
end

MODULES['v037r3.GUI'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.GUI
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefResourceMgr() return ffi.cast('CDXUTDialogResourceManager**', sampapi.GetAddress(0x26E968))[0] end
    local function RefGameUi() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26E96C))[0] end
    local function RefScoreboard() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26E970))[0] end
    local function RefDialog() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26E978))[0] end
    local function RefClassSelection() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26E974))[0] end
    local function RefCursor() return ffi.cast('IDirect3DSurface9**', sampapi.GetAddress(0x26E984))[0] end
    local function RefDevice() return ffi.cast('IDirect3DDevice9**', sampapi.GetAddress(0x26E888))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC5EB0))
    local OnLostDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC47D0))
    local OnResetDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC4A30))
    local GameUIEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5DC0))
    local ScoreboardEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5E00))
    local DialogEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5D30))
    local ClassSelectionEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5E30))
    
    return {
        RefResourceMgr = RefResourceMgr,
        RefGameUi = RefGameUi,
        RefScoreboard = RefScoreboard,
        RefDialog = RefDialog,
        RefClassSelection = RefClassSelection,
        RefCursor = RefCursor,
        RefDevice = RefDevice,
        Initialize = Initialize,
        OnLostDevice = OnLostDevice,
        OnResetDevice = OnResetDevice,
        GameUIEventHandler = GameUIEventHandler,
        ScoreboardEventHandler = ScoreboardEventHandler,
        DialogEventHandler = DialogEventHandler,
        ClassSelectionEventHandler = ClassSelectionEventHandler,
    }
end

MODULES['v037r3.InputHandler'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.InputHandler
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ANTICHEAT_DETECT_COUNT = 10,
    };
    ]]
    
    local SwitchWindowedMode = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x60BA0))
    local function RefPrevWindowProc() return ffi.cast('void**', sampapi.GetAddress(0x12DD38))[0] end
    local function RefAntiCheatDetectCount() return ffi.cast('unsigned int*', sampapi.GetAddress(0x26E918))[0] end
    local WindowProc = ffi.cast('int(__stdcall*)(unsigned int, unsigned int, long)', sampapi.GetAddress(0x60EE0))
    local KeyPressHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x60BF0))
    local CharInputHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x60E20))
    local Initialize = ffi.cast('BOOL(__cdecl*)()', sampapi.GetAddress(0x61750))
    
    return {
        SwitchWindowedMode = SwitchWindowedMode,
        RefPrevWindowProc = RefPrevWindowProc,
        RefAntiCheatDetectCount = RefAntiCheatDetectCount,
        WindowProc = WindowProc,
        KeyPressHandler = KeyPressHandler,
        CharInputHandler = CharInputHandler,
        Initialize = Initialize,
    }
end

MODULES['v037r3.KeyStuff'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.KeyStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefLocalPlayerKeys() return ffi.cast('struct CPad*', sampapi.GetAddress(0x152518))[0] end
    local function ArrayPlayerKeys() return ffi.cast('struct CPad* ', sampapi.GetAddress(0x152650)) end
    local function RefInternalKeys() return ffi.cast('struct CPad**', sampapi.GetAddress(0x114AD0))[0] end
    local function RefDriveByLeft() return ffi.cast('bool**', sampapi.GetAddress(0x114AD4))[0] end
    local function RefDriveByRight() return ffi.cast('bool**', sampapi.GetAddress(0x114AD8))[0] end
    local function RefSavedDriveByLeft() return ffi.cast('bool*', sampapi.GetAddress(0x1622F8))[0] end
    local function RefSavedDriveByRight() return ffi.cast('bool*', sampapi.GetAddress(0x1622F9))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA6B60))
    local UpdateKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA6B80))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA6BC0))
    local SetKeys = ffi.cast('void(__cdecl*)(int, const struct CPad*)', sampapi.GetAddress(0xA6C00))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA6BC0))
    local GetInternalKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA6C70))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA6C80))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA6C80))
    local ResetKeys = ffi.cast('void(__cdecl*)(int)', sampapi.GetAddress(0xA6CA0))
    local ResetInternalKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA6CC0))
    
    return {
        RefLocalPlayerKeys = RefLocalPlayerKeys,
        ArrayPlayerKeys = ArrayPlayerKeys,
        RefInternalKeys = RefInternalKeys,
        RefDriveByLeft = RefDriveByLeft,
        RefDriveByRight = RefDriveByRight,
        RefSavedDriveByLeft = RefSavedDriveByLeft,
        RefSavedDriveByRight = RefSavedDriveByRight,
        Initialize = Initialize,
        UpdateKeys = UpdateKeys,
        ApplyKeys = ApplyKeys,
        SetKeys = SetKeys,
        ApplyKeys = ApplyKeys,
        GetInternalKeys = GetInternalKeys,
        GetKeys = GetKeys,
        GetKeys = GetKeys,
        ResetKeys = ResetKeys,
        ResetInternalKeys = ResetInternalKeys,
    }
end

MODULES['v037r3.RPCHandlers'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.RPCHandlers
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local ScrSetPlayerSkillLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF2A0))
    local ScrCreate3DTextLabel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF3D0))
    local ScrDestroy3DTextLabel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF580))
    local ScrChatBubble = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF640))
    local ScrShowDialog = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF7B0))
    local ScrSetCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFE20))
    local ScrDisableCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE260))
    local ScrSetRaceCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFF30))
    local ScrDisableRaceCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE270))
    local UpdateScoresPingsIps = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10090))
    local SrvNetStats = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE280))
    local ScrGamemodeRestart = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE310))
    local ConnectionRejected = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10200))
    local ScrClientMessage = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEC50))
    local ScrSetWorldTime = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEBB0))
    local ScrCreatePickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xED40))
    local ScrDestroyPickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEE00))
    local ScrDestroyWeaponPickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEEA0))
    local ScmEvent = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEF40))
    local ScrSetWeather = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF030))
    local ScrSetPlayerTime = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF0E0))
    local ScrToggleClock = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF1C0))
    local ScrSetIngameTimer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFBE0))
    local ScrWorldPlayerAdd = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x107D0))
    local ScrWorldPlayerDeath = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10A00))
    local ScrWorldPlayerRemove = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10AC0))
    local ScrWorldVehicleAdd = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE330))
    local ScrWorldVehicleRemove = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10B90))
    local DamageVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10E70))
    local ScrSetVehicleParamsEx = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10FA0))
    local EnterVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11280))
    local ExitVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x113A0))
    local ScrServerJoin = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF9A0))
    local ScrServerQuit = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFB20))
    local ScrInitGame = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10320))
    local Chat = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11FA0))
    local RequestClass = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFC80))
    local RequestSpawn = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFD50))
    local EditAttachedObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11490))
    local EditObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11550))
    local EnterEditObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE570))
    local ScrCancelEdit = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE630))
    local ScrUpdateCameraTarget = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE6E0))
    local ClientCheck = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11710))
    local ScrCreateActor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE770))
    local ScrDestroyActor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11AB0))
    local ScrDisableVehicleCollisions = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17700))
    local ScrSetPlayerMapIcon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A0A0))
    local ScrRemovePlayerMapIcon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A1C0))
    local ScrSetPlayerAmmo = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A520))
    local ScrSetGravity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A5E0))
    local ScrSetVehicleHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A680))
    local ScrAttachTrailerToVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A760))
    local ScrDetachTrailerFromVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A8A0))
    local ScrCreateObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AC50))
    local ScrSetObjectPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B320))
    local ScrSetObjectRotation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B430))
    local ScrDestroyObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B530))
    local ScrCreateExplosion = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B620))
    local ScrShowPlayerNametagForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B730))
    local ScrMoveObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B810))
    local ScrStopObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B9C0))
    local ScrSetNumberPlate = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BB40))
    local ScrTogglePlayerSpectating = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BC60))
    local ScrPlayerSpectatePlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BD10))
    local ScrPlayerSpectateVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BDF0))
    local ScrMoveVehicleComponent = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BED0))
    local ScrForceClassSelection = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17A00))
    local ScrAttachObjectToPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BFB0))
    local ScrInitMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C170))
    local ScrShowMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C430))
    local ScrHideMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C4E0))
    local ScrSetPlayerWantedLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C590))
    local ScrShowTextDraw = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C630))
    local ScrHideTextDrawForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C760))
    local ScrTextDrawSetString = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C810))
    local ScrGangZoneCreate = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C920))
    local ScrGangZoneDestroy = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CA40))
    local ScrGangZoneFlash = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CAF0))
    local ScrGangZoneStopFlash = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CBB0))
    local ScrApplyAnimation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A260))
    local ScrClearAnimations = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17EB0))
    local ScrSetPlayerSpecialAction = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17FC0))
    local ScrEnableStuntBonusForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17670))
    local ScrSetPlayerFightingStyle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18070))
    local ScrSetPlayerVelocity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18170))
    local ScrSetVehicleVelocity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18270))
    local ScrPlayCrimeReport = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18960))
    local ScrSetSpawnInfo = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17870))
    local ScrSetPlayerTeam = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19020))
    local ScrSetPlayerSkin = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18AA0))
    local ScrSetPlayerName = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D880))
    local ScrSetPlayerPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18C30))
    local ScrSetPlayerPositionFindZ = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18D50))
    local ScrSetPlayerHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18E60))
    local ScrPutPlayerInVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18F10))
    local ScrRemovePlayerFromVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17920))
    local ScrSetPlayerColor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19110))
    local ScrDisplayGametext = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19200))
    local ScrSetPlayerInterior = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19310))
    local ScrSetPlayerCameraPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x193B0))
    local ScrSetPlayerCameraLookAt = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19480))
    local ScrSetVehiclePosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19580))
    local ScrSetVehicleZAngle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19690))
    local ScrSetVehicleParamsForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19770))
    local ScrSetCameraBehindPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x179B0))
    local ScrTogglePlayerControllable = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19BA0))
    local ScrPlaySound = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19C40))
    local ScrSetPlayerWorldBounds = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19D20))
    local ScrGivePlayerMoney = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19E10))
    local ScrSetPlayerFacingAngle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19EB0))
    local ScrResetPlayerMoney = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x179C0))
    local ScrResetPlayerWeapons = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x179D0))
    local ScrGivePlayerWeapon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19F50))
    local ScrLinkVehicleToInterior = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19840))
    local ScrSetPlayerArmor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A470))
    local ScrDeathMessage = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D610))
    local ScrSetPlayerShopName = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17770))
    local ScrSetPlayerDrunkLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x186D0))
    local ScrSetPlayerArmedWeapon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18770))
    local ScrSetPlayerAttachedObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18820))
    local ScrPlayAudioStream = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CC60))
    local ScrStopAudioStream = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17A20))
    local ScrRemoveBuildingForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CDD0))
    local ScrAttachCameraToObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19900))
    local ScrInterpolateCamera = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19A00))
    local ClickTextDraw = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CEF0))
    local ScrSetObjectMaterial = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AFB0))
    local ScrStopObjectCameraCollision = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BA80))
    local ScrSetActorAnimation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CFF0))
    local ScrSetActorRotation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D290))
    local ScrSetActorPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D370))
    local ScrSetActorHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D480))
    
    return {
        ScrSetPlayerSkillLevel = ScrSetPlayerSkillLevel,
        ScrCreate3DTextLabel = ScrCreate3DTextLabel,
        ScrDestroy3DTextLabel = ScrDestroy3DTextLabel,
        ScrChatBubble = ScrChatBubble,
        ScrShowDialog = ScrShowDialog,
        ScrSetCheckpoint = ScrSetCheckpoint,
        ScrDisableCheckpoint = ScrDisableCheckpoint,
        ScrSetRaceCheckpoint = ScrSetRaceCheckpoint,
        ScrDisableRaceCheckpoint = ScrDisableRaceCheckpoint,
        UpdateScoresPingsIps = UpdateScoresPingsIps,
        SrvNetStats = SrvNetStats,
        ScrGamemodeRestart = ScrGamemodeRestart,
        ConnectionRejected = ConnectionRejected,
        ScrClientMessage = ScrClientMessage,
        ScrSetWorldTime = ScrSetWorldTime,
        ScrCreatePickup = ScrCreatePickup,
        ScrDestroyPickup = ScrDestroyPickup,
        ScrDestroyWeaponPickup = ScrDestroyWeaponPickup,
        ScmEvent = ScmEvent,
        ScrSetWeather = ScrSetWeather,
        ScrSetPlayerTime = ScrSetPlayerTime,
        ScrToggleClock = ScrToggleClock,
        ScrSetIngameTimer = ScrSetIngameTimer,
        ScrWorldPlayerAdd = ScrWorldPlayerAdd,
        ScrWorldPlayerDeath = ScrWorldPlayerDeath,
        ScrWorldPlayerRemove = ScrWorldPlayerRemove,
        ScrWorldVehicleAdd = ScrWorldVehicleAdd,
        ScrWorldVehicleRemove = ScrWorldVehicleRemove,
        DamageVehicle = DamageVehicle,
        ScrSetVehicleParamsEx = ScrSetVehicleParamsEx,
        EnterVehicle = EnterVehicle,
        ExitVehicle = ExitVehicle,
        ScrServerJoin = ScrServerJoin,
        ScrServerQuit = ScrServerQuit,
        ScrInitGame = ScrInitGame,
        Chat = Chat,
        RequestClass = RequestClass,
        RequestSpawn = RequestSpawn,
        EditAttachedObject = EditAttachedObject,
        EditObject = EditObject,
        EnterEditObject = EnterEditObject,
        ScrCancelEdit = ScrCancelEdit,
        ScrUpdateCameraTarget = ScrUpdateCameraTarget,
        ClientCheck = ClientCheck,
        ScrCreateActor = ScrCreateActor,
        ScrDestroyActor = ScrDestroyActor,
        ScrDisableVehicleCollisions = ScrDisableVehicleCollisions,
        ScrSetPlayerMapIcon = ScrSetPlayerMapIcon,
        ScrRemovePlayerMapIcon = ScrRemovePlayerMapIcon,
        ScrSetPlayerAmmo = ScrSetPlayerAmmo,
        ScrSetGravity = ScrSetGravity,
        ScrSetVehicleHealth = ScrSetVehicleHealth,
        ScrAttachTrailerToVehicle = ScrAttachTrailerToVehicle,
        ScrDetachTrailerFromVehicle = ScrDetachTrailerFromVehicle,
        ScrCreateObject = ScrCreateObject,
        ScrSetObjectPosition = ScrSetObjectPosition,
        ScrSetObjectRotation = ScrSetObjectRotation,
        ScrDestroyObject = ScrDestroyObject,
        ScrCreateExplosion = ScrCreateExplosion,
        ScrShowPlayerNametagForPlayer = ScrShowPlayerNametagForPlayer,
        ScrMoveObject = ScrMoveObject,
        ScrStopObject = ScrStopObject,
        ScrSetNumberPlate = ScrSetNumberPlate,
        ScrTogglePlayerSpectating = ScrTogglePlayerSpectating,
        ScrPlayerSpectatePlayer = ScrPlayerSpectatePlayer,
        ScrPlayerSpectateVehicle = ScrPlayerSpectateVehicle,
        ScrMoveVehicleComponent = ScrMoveVehicleComponent,
        ScrForceClassSelection = ScrForceClassSelection,
        ScrAttachObjectToPlayer = ScrAttachObjectToPlayer,
        ScrInitMenu = ScrInitMenu,
        ScrShowMenu = ScrShowMenu,
        ScrHideMenu = ScrHideMenu,
        ScrSetPlayerWantedLevel = ScrSetPlayerWantedLevel,
        ScrShowTextDraw = ScrShowTextDraw,
        ScrHideTextDrawForPlayer = ScrHideTextDrawForPlayer,
        ScrTextDrawSetString = ScrTextDrawSetString,
        ScrGangZoneCreate = ScrGangZoneCreate,
        ScrGangZoneDestroy = ScrGangZoneDestroy,
        ScrGangZoneFlash = ScrGangZoneFlash,
        ScrGangZoneStopFlash = ScrGangZoneStopFlash,
        ScrApplyAnimation = ScrApplyAnimation,
        ScrClearAnimations = ScrClearAnimations,
        ScrSetPlayerSpecialAction = ScrSetPlayerSpecialAction,
        ScrEnableStuntBonusForPlayer = ScrEnableStuntBonusForPlayer,
        ScrSetPlayerFightingStyle = ScrSetPlayerFightingStyle,
        ScrSetPlayerVelocity = ScrSetPlayerVelocity,
        ScrSetVehicleVelocity = ScrSetVehicleVelocity,
        ScrPlayCrimeReport = ScrPlayCrimeReport,
        ScrSetSpawnInfo = ScrSetSpawnInfo,
        ScrSetPlayerTeam = ScrSetPlayerTeam,
        ScrSetPlayerSkin = ScrSetPlayerSkin,
        ScrSetPlayerName = ScrSetPlayerName,
        ScrSetPlayerPosition = ScrSetPlayerPosition,
        ScrSetPlayerPositionFindZ = ScrSetPlayerPositionFindZ,
        ScrSetPlayerHealth = ScrSetPlayerHealth,
        ScrPutPlayerInVehicle = ScrPutPlayerInVehicle,
        ScrRemovePlayerFromVehicle = ScrRemovePlayerFromVehicle,
        ScrSetPlayerColor = ScrSetPlayerColor,
        ScrDisplayGametext = ScrDisplayGametext,
        ScrSetPlayerInterior = ScrSetPlayerInterior,
        ScrSetPlayerCameraPosition = ScrSetPlayerCameraPosition,
        ScrSetPlayerCameraLookAt = ScrSetPlayerCameraLookAt,
        ScrSetVehiclePosition = ScrSetVehiclePosition,
        ScrSetVehicleZAngle = ScrSetVehicleZAngle,
        ScrSetVehicleParamsForPlayer = ScrSetVehicleParamsForPlayer,
        ScrSetCameraBehindPlayer = ScrSetCameraBehindPlayer,
        ScrTogglePlayerControllable = ScrTogglePlayerControllable,
        ScrPlaySound = ScrPlaySound,
        ScrSetPlayerWorldBounds = ScrSetPlayerWorldBounds,
        ScrGivePlayerMoney = ScrGivePlayerMoney,
        ScrSetPlayerFacingAngle = ScrSetPlayerFacingAngle,
        ScrResetPlayerMoney = ScrResetPlayerMoney,
        ScrResetPlayerWeapons = ScrResetPlayerWeapons,
        ScrGivePlayerWeapon = ScrGivePlayerWeapon,
        ScrLinkVehicleToInterior = ScrLinkVehicleToInterior,
        ScrSetPlayerArmor = ScrSetPlayerArmor,
        ScrDeathMessage = ScrDeathMessage,
        ScrSetPlayerShopName = ScrSetPlayerShopName,
        ScrSetPlayerDrunkLevel = ScrSetPlayerDrunkLevel,
        ScrSetPlayerArmedWeapon = ScrSetPlayerArmedWeapon,
        ScrSetPlayerAttachedObject = ScrSetPlayerAttachedObject,
        ScrPlayAudioStream = ScrPlayAudioStream,
        ScrStopAudioStream = ScrStopAudioStream,
        ScrRemoveBuildingForPlayer = ScrRemoveBuildingForPlayer,
        ScrAttachCameraToObject = ScrAttachCameraToObject,
        ScrInterpolateCamera = ScrInterpolateCamera,
        ClickTextDraw = ClickTextDraw,
        ScrSetObjectMaterial = ScrSetObjectMaterial,
        ScrStopObjectCameraCollision = ScrStopObjectCameraCollision,
        ScrSetActorAnimation = ScrSetActorAnimation,
        ScrSetActorRotation = ScrSetActorRotation,
        ScrSetActorPosition = ScrSetActorPosition,
        ScrSetActorHealth = ScrSetActorHealth,
    }
end

MODULES['v037r3.Scripting'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Scripting
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SOpcodeInfo SOpcodeInfo;
    #pragma pack(push, 2)
    struct SOpcodeInfo {
        short unsigned int m_wOpCode;
        char m_szParams[16];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOpcodeInfo', 0x12)
    
    local function RefThread() return ffi.cast('SCRunningScript**', sampapi.GetAddress(0x26B2A8))[0] end
    local function ArrayBuffer() return ffi.cast('unsigned char* ', sampapi.GetAddress(0x26B1A8)) end
    local function RefLastUsedOpcode() return ffi.cast('unsigned long*', sampapi.GetAddress(0x26B2AC))[0] end
    local function ArrayThreadLocals() return ffi.cast('unsigned long** ', sampapi.GetAddress(0x26B160)) end
    local function RefLocalDebug() return ffi.cast('BOOL*', sampapi.GetAddress(0x26B2B0))[0] end
    local function RefProcessOneCommand() return ffi.cast('SProcessOneCommandFn*', sampapi.GetAddress(0x1173A0))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB1CC0))
    local ExecBuffer = ffi.cast('int(__cdecl*)()', sampapi.GetAddress(0xB1A40))
    -- FunctionProcessCommand = ...
    
    return {
        RefThread = RefThread,
        ArrayBuffer = ArrayBuffer,
        RefLastUsedOpcode = RefLastUsedOpcode,
        ArrayThreadLocals = ArrayThreadLocals,
        RefLocalDebug = RefLocalDebug,
        RefProcessOneCommand = RefProcessOneCommand,
        Initialize = Initialize,
        ExecBuffer = ExecBuffer,
    }
end

MODULES['v037r3.Settings'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Settings
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        SETTINGS_STRING_LEN = 256,
    };
    
    typedef struct SSettings SSettings;
    #pragma pack(push, 1)
    struct SSettings {
        BOOL m_bDebugMode;
        BOOL m_bOnlineGame;
        BOOL m_bWindowedMode;
        char m_szPass[257];
        char m_szHost[257];
        char m_szPort[257];
        char m_szNick[257];
        char m_szDebugScript[257];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SSettings', 0x511)
    
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC4E40))
    local GetFromCommandLine = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xC4740))
    local GetFromQuotes = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xC4790))
    
    local function RefSettings() return ffi.cast('SSettings*', sampapi.GetAddress(0x26DD30))[0] end
    
    return {
        Initialize = Initialize,
        GetFromCommandLine = GetFromCommandLine,
        GetFromQuotes = GetFromQuotes,
        RefSettings = RefSettings,
    }
end

MODULES['v037r3.SpecialAction'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.SpecialAction
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum SSpecialAction {
        SPECIAL_ACTION_NONE = 0,
        SPECIAL_ACTION_DUCK = 1,
        SPECIAL_ACTION_USEJETPACK = 2,
        SPECIAL_ACTION_ENTER_VEHICLE = 3,
        SPECIAL_ACTION_EXIT_VEHICLE = 4,
        SPECIAL_ACTION_DANCE1 = 5,
        SPECIAL_ACTION_DANCE2 = 6,
        SPECIAL_ACTION_DANCE3 = 7,
        SPECIAL_ACTION_DANCE4 = 8,
        SPECIAL_ACTION_HANDSUP = 9,
        SPECIAL_ACTION_USECELLPHONE = 10,
        SPECIAL_ACTION_SITTING = 11,
        SPECIAL_ACTION_STOPUSECELLPHONE = 12,
        SPECIAL_ACTION_DRINK_BEER = 20,
        SPECIAL_ACTION_SMOKE_CIGGY = 21,
        SPECIAL_ACTION_DRINK_WINE = 22,
        SPECIAL_ACTION_DRINK_SPRUNK = 23,
        SPECIAL_ACTION_CUFFED = 24,
        SPECIAL_ACTION_CARRY = 25,
        SPECIAL_ACTION_URINATING = 68,
    };
    typedef enum SSpecialAction SSpecialAction;
    ]]
    
end

MODULES['v037r3.Synchronization'] = function()
    local __ver = 'v037r3'
    -- SOURCE MODULE: v037r3.Synchronization
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v037r3.Animation'
    shared.require 'v037r3.ControllerState'
    
    shared.ffi.cdef[[
    typedef struct SOnfootData SOnfootData;
    #pragma pack(push, 1)
    struct SOnfootData {
        SControllerState m_controllerState;
        SCVector m_position;
        float m_fQuaternion[4];
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nSpecialAction;
        SCVector m_speed;
        SCVector m_surfingOffset;
        ID m_nSurfingVehicleId;
        SAnimation m_animation;
    };
    #pragma pack(pop)
    
    typedef struct SIncarData SIncarData;
    #pragma pack(push, 1)
    struct SIncarData {
        ID m_nVehicle;
        SControllerState m_controllerState;
        float m_fQuaternion[4];
        SCVector m_position;
        SCVector m_speed;
        float m_fHealth;
        unsigned char m_nDriverHealth;
        unsigned char m_nDriverArmor;
        unsigned char m_nCurrentWeapon;
        bool m_bSirenEnabled;
        bool m_bLandingGear;
        ID m_nTrailerId;
        union {
            short unsigned int m_aHydraThrustAngle[2];
            float m_fTrainSpeed;
        };
    };
    #pragma pack(pop)
    
    enum SWeaponState {
        WS_NO_BULLETS = 0,
        WS_LAST_BULLET = 1,
        WS_MORE_BULLETS = 2,
        WS_RELOADING = 3,
    };
    typedef enum SWeaponState SWeaponState;
    
    typedef struct SAimData SAimData;
    #pragma pack(push, 1)
    struct SAimData {
        unsigned char m_nCameraMode;
        SCVector m_aimf1;
        SCVector m_aimPos;
        float m_fAimZ;
        unsigned char m_nCameraExtZoom : 6;
        unsigned char m_nWeaponState : 2;
        char m_nAspectRatio;
    };
    #pragma pack(pop)
    
    typedef struct STrailerData STrailerData;
    #pragma pack(push, 1)
    struct STrailerData {
        ID m_nId;
        SCVector m_position;
        float m_fQuaternion[4];
        SCVector m_speed;
        SCVector m_turnSpeed;
    };
    #pragma pack(pop)
    
    typedef struct SPassengerData SPassengerData;
    #pragma pack(push, 1)
    struct SPassengerData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SUnoccupiedData SUnoccupiedData;
    #pragma pack(push, 1)
    struct SUnoccupiedData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        SCVector m_roll;
        SCVector m_direction;
        SCVector m_position;
        SCVector m_speed;
        SCVector m_turnSpeed;
        float m_fHealth;
    };
    #pragma pack(pop)
    
    typedef struct SBulletData SBulletData;
    #pragma pack(push, 1)
    struct SBulletData {
        unsigned char m_nTargetType;
        ID m_nTargetId;
        SCVector m_origin;
        SCVector m_target;
        SCVector m_center;
        unsigned char m_nWeapon;
    };
    #pragma pack(pop)
    
    typedef struct SSpectatorData SSpectatorData;
    #pragma pack(push, 1)
    struct SSpectatorData {
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SStatsData SStatsData;
    #pragma pack(push, 1)
    struct SStatsData {
        int m_nMoney;
        int m_nDrunkLevel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOnfootData', 0x44)
    shared.validate_size('struct SIncarData', 0x3f)
    shared.validate_size('struct SAimData', 0x1f)
    shared.validate_size('struct STrailerData', 0x36)
    shared.validate_size('struct SPassengerData', 0x18)
    shared.validate_size('struct SUnoccupiedData', 0x43)
    shared.validate_size('struct SBulletData', 0x28)
    shared.validate_size('struct SSpectatorData', 0x12)
    shared.validate_size('struct SStatsData', 0x8)
    
    -- CompressAspectRatio = ...
    -- DecompressAspectRatio = ...
    -- CompressCameraExtZoom = ...
    -- DecompressCameraExtZoom = ...
end

MODULES['v037r5.AimStuff'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.AimStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SAim SAim;
    #pragma pack(push, 1)
    struct SAim {
        SCVector front;
        SCVector source;
        SCVector sourceBeforeLookBehind;
        SCVector up;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAim', 0x30)
    
    local function RefLocalPlayerCameraExtZoom() return ffi.cast('float*', sampapi.GetAddress(0x143FD0))[0] end
    local function RefLocalPlayerAspectRatio() return ffi.cast('float*', sampapi.GetAddress(0x146B88))[0] end
    local function RefInternalCameraExtZoom() return ffi.cast('float**', sampapi.GetAddress(0x1039D4))[0] end
    local function RefInternalAspectRatio() return ffi.cast('float**', sampapi.GetAddress(0x1039D0))[0] end
    local function ArrayCameraExtZoom() return ffi.cast('float* ', sampapi.GetAddress(0x1440B0)) end
    local function ArrayAspectRatio() return ffi.cast('float* ', sampapi.GetAddress(0x146BB8)) end
    local function ArrayCameraMode() return ffi.cast('char* ', sampapi.GetAddress(0x143FD8)) end
    local function RefInternalCameraMode() return ffi.cast('char**', sampapi.GetAddress(0x113974))[0] end
    local function RefLocalPlayerAim() return ffi.cast('SAim*', sampapi.GetAddress(0x1443F8))[0] end
    local function ArrayPlayerAim() return ffi.cast('SAim* ', sampapi.GetAddress(0x144428)) end
    local function RefInternalAim() return ffi.cast('SAim**', sampapi.GetAddress(0x1039C8))[0] end
    local UpdateCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C7C0))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C7E0))
    local SetCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)(NUMBER, float, float)', sampapi.GetAddress(0x9C800))
    local GetAspectRatio = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C820))
    local GetCameraExtZoom = ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C830))
    local ApplyCameraExtZoomAndAspectRatio = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C7E0))
    local SetCameraMode = ffi.cast('void(__stdcall*)(char, NUMBER)', sampapi.GetAddress(0x9C890))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C8B0))
    local GetCameraMode = ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C8B0))
    local Initialize = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C8D0))
    local UpdateAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C940))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C960))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x9C980))
    local SetAim = ffi.cast('void(__stdcall*)(int, const SAim*)', sampapi.GetAddress(0x9C990))
    local ApplyAim = ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C960))
    local GetAim = ffi.cast('SAim * (__stdcall*)()', sampapi.GetAddress(0x9C980))
    
    return {
        RefLocalPlayerCameraExtZoom = RefLocalPlayerCameraExtZoom,
        RefLocalPlayerAspectRatio = RefLocalPlayerAspectRatio,
        RefInternalCameraExtZoom = RefInternalCameraExtZoom,
        RefInternalAspectRatio = RefInternalAspectRatio,
        ArrayCameraExtZoom = ArrayCameraExtZoom,
        ArrayAspectRatio = ArrayAspectRatio,
        ArrayCameraMode = ArrayCameraMode,
        RefInternalCameraMode = RefInternalCameraMode,
        RefLocalPlayerAim = RefLocalPlayerAim,
        ArrayPlayerAim = ArrayPlayerAim,
        RefInternalAim = RefInternalAim,
        UpdateCameraExtZoomAndAspectRatio = UpdateCameraExtZoomAndAspectRatio,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraExtZoomAndAspectRatio = SetCameraExtZoomAndAspectRatio,
        GetAspectRatio = GetAspectRatio,
        GetCameraExtZoom = GetCameraExtZoom,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraMode = SetCameraMode,
        GetCameraMode = GetCameraMode,
        GetCameraMode = GetCameraMode,
        Initialize = Initialize,
        UpdateAim = UpdateAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
        SetAim = SetAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
    }
end

MODULES['v037r5.Animation'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Animation
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SAnimation SAnimation;
    #pragma pack(push, 1)
    struct SAnimation {
        union {
            struct {
                short unsigned int m_nId : 16;
                unsigned char m_nFramedelta : 8;
                unsigned char m_nLoopA : 1;
                unsigned char m_nLockX : 1;
                unsigned char m_nLockY : 1;
                unsigned char m_nLockF : 1;
                unsigned char m_nTime : 2;
            };
            int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAnimation', 0x4)
    
end

MODULES['v037r5.CActor'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CActor
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCActor SCActor;
    #pragma pack(push, 1)
    struct SCActor : SCEntity {
        struct CPed* m_pGamePed;
        GTAREF m_marker;
        GTAREF m_arrow;
        bool m_bNeedsToCreateMarker;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCActor', 0x56)
    
    local CActor_constructor = ffi.cast('void(__thiscall*)(SCActor*, int, SCVector, float)', 0x9C2B0)
    local function CActor_new(...)
        local obj = ffi.new('struct SCActor[1]')
        CActor_constructor(obj, ...)
        return obj
    end
    
    local SCActor_mt = {
        Destroy = ffi.cast('void(__thiscall*)(SCActor*)', sampapi.GetAddress(0x9C400)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCActor*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0x9C460)),
        SetRotation = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x9C570)),
        GetHealth = ffi.cast('float(__thiscall*)(SCActor*)', sampapi.GetAddress(0x9C5B0)),
        SetHealth = ffi.cast('void(__thiscall*)(SCActor*, float)', sampapi.GetAddress(0x9C5D0)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCActor*, bool)', sampapi.GetAddress(0x9C700)),
    }
    mt.set_handler('struct SCActor', '__index', SCActor_mt)
    
    return {
        new = CActor_new,
    }
end

MODULES['v037r5.CActorPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CActorPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CActor'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SActorInfo SActorInfo;
    #pragma pack(push, 1)
    struct SActorInfo {
        ID m_nId;
        int m_nModel;
        SCVector m_position;
        float m_fRotation;
        float m_fHealth;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    
    enum {
        MAX_ACTORS = 1000,
    };
    
    typedef struct SCActorPool SCActorPool;
    #pragma pack(push, 1)
    struct SCActorPool {
        int m_nLargestId;
        SCActor* m_pObject[1000];
        BOOL m_bNotEmpty[1000];
        struct CPed* m_pGameObject[1000];
        int pad_2ee4[1000];
        int pad_3e84[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SActorInfo', 0x1b)
    shared.validate_size('struct SCActorPool', 0x4e24)
    
    local CActorPool_constructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x16C0)
    local CActorPool_destructor = ffi.cast('void(__thiscall*)(SCActorPool*)', 0x18E0)
    local function CActorPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCActorPool[1]'), CActorPool_destructor)
        CActorPool_constructor(obj, ...)
        return obj
    end
    
    local SCActorPool_mt = {
        Get = ffi.cast('SCActor * (__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1610)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x1640)),
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCActorPool*)', sampapi.GetAddress(0x1660)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCActorPool*, ID)', sampapi.GetAddress(0x16F0)),
        Find = ffi.cast('ID(__thiscall*)(SCActorPool*, struct CPed*)', sampapi.GetAddress(0x18B0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCActorPool*, SActorInfo*)', sampapi.GetAddress(0x1900)),
    }
    mt.set_handler('struct SCActorPool', '__index', SCActorPool_mt)
    
    return {
        new = CActorPool_new,
    }
end

MODULES['v037r5.CAudio'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CAudio
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SSoundId {
        SOUND_OFF = 0,
        SOUND_DISABLE_OUTDOOR_AMBIENCE_TRACK = 1,
    };
    typedef enum SSoundId SSoundId;
    
    typedef struct SCAudio SCAudio;
    #pragma pack(push, 1)
    struct SCAudio {
        BOOL m_bSoundLoaded;
        bool m_bOutdoorAmbienceTrackDisabled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudio', 0x5)
    
    local SCAudio_mt = {
        GetRadioStation = ffi.cast('int(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA2210)),
        StartRadio = ffi.cast('void(__thiscall*)(SCAudio*, int)', sampapi.GetAddress(0xA2240)),
        StopRadio = ffi.cast('void(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA2260)),
        GetRadioVolume = ffi.cast('float(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA2280)),
        StopOutdoorAmbienceTrack = ffi.cast('void(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA2290)),
        SetOutdoorAmbienceTrack = ffi.cast('void(__thiscall*)(SCAudio*, int)', sampapi.GetAddress(0xA22A0)),
        Play = ffi.cast('void(__thiscall*)(SCAudio*, int, SCVector)', sampapi.GetAddress(0xA22C0)),
        IsOutdoorAmbienceTrackDisabled = ffi.cast('bool(__thiscall*)(SCAudio*)', sampapi.GetAddress(0xA23A0)),
    }
    mt.set_handler('struct SCAudio', '__index', SCAudio_mt)
end

MODULES['v037r5.CAudioStream'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CAudioStream
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        AUDIOSTREAM_MAX_STRING = 256,
    };
    
    typedef struct SCAudioStream SCAudioStream;
    #pragma pack(push, 1)
    struct SCAudioStream {
        bool m_bInitialized;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudioStream', 0x1)
    
    local function RefStream() return ffi.cast('int*', sampapi.GetAddress(0x12E7B4))[0] end
    local function RefIsPlaying() return ffi.cast('bool*', sampapi.GetAddress(0x12E7B8))[0] end
    local function RefPosition() return ffi.cast('SCVector*', sampapi.GetAddress(0x12E7BC))[0] end
    local function RefIs3d() return ffi.cast('bool*', sampapi.GetAddress(0x12E7C8))[0] end
    local function ArrayIcyUrl() return ffi.cast('char* ', sampapi.GetAddress(0x12E6B0)) end
    local function ArrayInfo() return ffi.cast('char* ', sampapi.GetAddress(0x12E5A8)) end
    local function ArrayUrl() return ffi.cast('char* ', sampapi.GetAddress(0x12E4A0)) end
    local function RefNeedsToDestroy() return ffi.cast('bool*', sampapi.GetAddress(0x1027D2))[0] end
    local function RefRadius() return ffi.cast('float*', sampapi.GetAddress(0x1027D4))[0] end
    local function ArrayIcyName() return ffi.cast('char* ', sampapi.GetAddress(0x12E398)) end
    local ConstructInfo = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x665C0))
    local SyncProc = ffi.cast('void(__stdcall*)(int, int, int, void*)', sampapi.GetAddress(0x666F0))
    local Process = ffi.cast('void(__cdecl*)(void*)', sampapi.GetAddress(0x66700))
    
    local SCAudioStream_mt = {
        Reset = ffi.cast('BOOL(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x66480)),
        Stop = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, bool)', sampapi.GetAddress(0x66560)),
        Play = ffi.cast('BOOL(__thiscall*)(SCAudioStream*, const char*, SCVector, float, bool)', sampapi.GetAddress(0x66960)),
        ControlGameRadio = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x66A80)),
        DrawInfo = ffi.cast('void(__thiscall*)(SCAudioStream*)', sampapi.GetAddress(0x66AB0)),
    }
    mt.set_handler('struct SCAudioStream', '__index', SCAudioStream_mt)
    
    local function RefAudioStream() return ffi.cast('SCAudioStream**', sampapi.GetAddress(0x26EB8C))[0] end
    
    return {
        RefStream = RefStream,
        RefIsPlaying = RefIsPlaying,
        RefPosition = RefPosition,
        RefIs3d = RefIs3d,
        ArrayIcyUrl = ArrayIcyUrl,
        ArrayInfo = ArrayInfo,
        ArrayUrl = ArrayUrl,
        RefNeedsToDestroy = RefNeedsToDestroy,
        RefRadius = RefRadius,
        ArrayIcyName = ArrayIcyName,
        ConstructInfo = ConstructInfo,
        SyncProc = SyncProc,
        Process = Process,
        RefAudioStream = RefAudioStream,
    }
end

MODULES['v037r5.CCamera'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CCamera
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCCamera SCCamera;
    #pragma pack(push, 1)
    struct SCCamera {
        SCEntity* m_pAttachedTo;
        SCMatrix* m_pMatrix;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCCamera', 0x8)
    
    local CCamera_constructor = ffi.cast('void(__thiscall*)(SCCamera*)', 0x9FF60)
    local CCamera_destructor = ffi.cast('void(__thiscall*)(SCCamera*)', 0x9FF70)
    local function CCamera_new(...)
        local obj = ffi.gc(ffi.new('struct SCCamera[1]'), CCamera_destructor)
        CCamera_constructor(obj, ...)
        return obj
    end
    
    local SCCamera_mt = {
        Fade = ffi.cast('void(__thiscall*)(SCCamera*, BOOL)', sampapi.GetAddress(0x9D440)),
        GetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix*)', sampapi.GetAddress(0x9D460)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCCamera*, SCMatrix)', sampapi.GetAddress(0x9D4E0)),
        TakeControl = ffi.cast('void(__thiscall*)(SCCamera*, struct CEntity*, short, short)', sampapi.GetAddress(0x9D570)),
        SetMoveVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)', sampapi.GetAddress(0x9D590)),
        SetTrackVector = ffi.cast('void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)', sampapi.GetAddress(0x9D600)),
        Attach = ffi.cast('void(__thiscall*)(SCCamera*, SCEntity*)', sampapi.GetAddress(0x9D660)),
        SetToOwner = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9D6B0)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCCamera*, SCVector*)', sampapi.GetAddress(0x9D700)),
        Restore = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9D740)),
        Set = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, SCVector)', sampapi.GetAddress(0x9D780)),
        PointAt = ffi.cast('void(__thiscall*)(SCCamera*, SCVector, int)', sampapi.GetAddress(0x9D7E0)),
        Detach = ffi.cast('void(__thiscall*)(SCCamera*)', sampapi.GetAddress(0x9D830)),
    }
    mt.set_handler('struct SCCamera', '__index', SCCamera_mt)
    
    return {
        new = CCamera_new,
    }
end

MODULES['v037r5.CChat'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CChat
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r5.CFont'
    shared.require 'v037r5.CFonts'
    
    shared.ffi.cdef[[
    enum SEntryType {
        ENTRY_TYPE_NONE = 0,
        ENTRY_TYPE_CHAT = 2,
        ENTRY_TYPE_INFO = 4,
        ENTRY_TYPE_DEBUG = 8,
    };
    typedef enum SEntryType SEntryType;
    
    enum SDisplayMode {
        DISPLAY_MODE_OFF = 0,
        DISPLAY_MODE_NOSHADOW = 1,
        DISPLAY_MODE_NORMAL = 2,
    };
    typedef enum SDisplayMode SDisplayMode;
    
    enum {
        MAX_MESSAGES = 100,
    };
    
    typedef struct SChatEntry SChatEntry;
    #pragma pack(push, 1)
    struct SChatEntry {
        int m_timestamp;
        char m_szPrefix[28];
        char m_szText[144];
        char unused[64];
        int m_nType;
        D3DCOLOR m_textColor;
        D3DCOLOR m_prefixColor;
    };
    #pragma pack(pop)
    
    typedef struct SCChat SCChat;
    #pragma pack(push, 1)
    struct SCChat {
        unsigned int m_nPageSize;
        char* m_szLastMessage;
        int m_nMode;
        bool m_bTimestamps;
        BOOL m_bDoesLogExist;
        char m_szLogPath[261];
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        struct CDXUTScrollBar* m_pScrollbar;
        D3DCOLOR m_textColor;
        D3DCOLOR m_infoColor;
        D3DCOLOR m_debugColor;
        long int m_nWindowBottom;
        SChatEntry m_entry[100];
        SCFonts* m_pFontRenderer;
        struct ID3DXSprite* m_pTextSprite;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bRenderToSurface;
        struct ID3DXRenderToSurface* m_pRenderToSurface;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        int pad_[2];
        BOOL m_bRedraw;
        long int m_nScrollbarPos;
        long int m_nCharHeight;
        long int m_nTimestampWidth;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SChatEntry', 0xfc)
    shared.validate_size('struct SCChat', 0x63ea)
    
    local function RefChat() return ffi.cast('SCChat**', sampapi.GetAddress(0x26EB80))[0] end
    local CChat_constructor = ffi.cast('void(__thiscall*)(SCChat*, IDirect3DDevice9*, SCFonts*, const char*)', 0x68380)
    local function CChat_new(...)
        local obj = ffi.new('struct SCChat[1]')
        CChat_constructor(obj, ...)
        return obj
    end
    
    local SCChat_mt = {
        GetMode = ffi.cast('int(__thiscall*)(SCChat*)', sampapi.GetAddress(0x612B0)),
        SwitchMode = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x612C0)),
        RecalcFontSize = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67120)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x671A0)),
        UpdateScrollbar = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67200)),
        SetPageSize = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x672A0)),
        PageUp = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x672D0)),
        PageDown = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67330)),
        ScrollToBottom = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67390)),
        Scroll = ffi.cast('void(__thiscall*)(SCChat*, int)', sampapi.GetAddress(0x673C0)),
        FilterOutInvalidChars = ffi.cast('void(__thiscall*)(SCChat*, char*)', sampapi.GetAddress(0x67420)),
        PushBack = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67450)),
        RenderEntry = ffi.cast('void(__thiscall*)(SCChat*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x67470)),
        Log = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*)', sampapi.GetAddress(0x677D0)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCChat*, CDXUTDialog*)', sampapi.GetAddress(0x678A0)),
        Render = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67940)),
        AddEntry = ffi.cast('void(__thiscall*)(SCChat*, int, const char*, const char*, D3DCOLOR, D3DCOLOR)', sampapi.GetAddress(0x67BE0)),
        Draw = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67E00)),
        RenderToSurface = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x67ED0)),
        AddChatMessage = ffi.cast('void(__thiscall*)(SCChat*, const char*, D3DCOLOR, const char*)', sampapi.GetAddress(0x68020)),
        AddMessage = ffi.cast('void(__thiscall*)(SCChat*, D3DCOLOR, const char*)', sampapi.GetAddress(0x68170)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCChat*)', sampapi.GetAddress(0x681D0)),
    }
    mt.set_handler('struct SCChat', '__index', SCChat_mt)
    
    return {
        RefChat = RefChat,
        new = CChat_new,
    }
end

MODULES['v037r5.CChatBubble'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CChatBubble
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SPlayer SPlayer;
    #pragma pack(push, 1)
    struct SPlayer {
        BOOL m_bExists;
        char m_szText[256];
        int m_creationTick;
        int m_lifeSpan;
        D3DCOLOR m_color;
        float m_fDrawDistance;
        int m_nMaxLineLength;
    };
    #pragma pack(pop)
    
    typedef struct SCChatBubble SCChatBubble;
    #pragma pack(push, 1)
    struct SCChatBubble {
        SPlayer m_player[1004];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPlayer', 0x118)
    shared.validate_size('struct SCChatBubble', 0x44a20)
    
    local CChatBubble_constructor = ffi.cast('void(__thiscall*)(SCChatBubble*)', 0x66DE0)
    local function CChatBubble_new(...)
        local obj = ffi.new('struct SCChatBubble[1]')
        CChatBubble_constructor(obj, ...)
        return obj
    end
    
    local SCChatBubble_mt = {
        Add = ffi.cast('void(__thiscall*)(SCChatBubble*, ID, const char*, D3DCOLOR, float, int)', sampapi.GetAddress(0x66E10)),
        Draw = ffi.cast('void(__thiscall*)(SCChatBubble*)', sampapi.GetAddress(0x66ED0)),
    }
    mt.set_handler('struct SCChatBubble', '__index', SCChatBubble_mt)
    
    local function RefChatBubble() return ffi.cast('SCChatBubble**', sampapi.GetAddress(0x26EB78))[0] end
    
    return {
        new = CChatBubble_new,
        RefChatBubble = RefChatBubble,
    }
end

MODULES['v037r5.CConfig'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CConfig
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ENTRIES = 512,
        MAX_ENTRY_NAME = 40,
    };
    
    enum SValueType {
        VALUE_TYPE_NONE = 0,
        VALUE_TYPE_INT = 1,
        VALUE_TYPE_STRING = 2,
        VALUE_TYPE_FLOAT = 3,
    };
    typedef enum SValueType SValueType;
    
    typedef struct SConfigEntry SConfigEntry;
    #pragma pack(push, 1)
    struct SConfigEntry {
        char m_szName[41];
        BOOL m_bReadOnly;
        int m_nType;
        int m_nValue;
        float m_fValue;
        char* m_szValue;
    };
    #pragma pack(pop)
    
    typedef struct SCConfig SCConfig;
    #pragma pack(push, 1)
    struct SCConfig {
        SConfigEntry m_entry[512];
        BOOL m_bNotEmpty[512];
        char m_szFilename[261];
        int m_nFirstFree;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SConfigEntry', 0x3d)
    shared.validate_size('struct SCConfig', 0x8309)
    
    local CConfig_constructor = ffi.cast('void(__thiscall*)(SCConfig*, const char*)', 0x663E0)
    local CConfig_destructor = ffi.cast('void(__thiscall*)(SCConfig*)', 0x65C00)
    local function CConfig_new(...)
        local obj = ffi.gc(ffi.new('struct SCConfig[1]'), CConfig_destructor)
        CConfig_constructor(obj, ...)
        return obj
    end
    
    local SCConfig_mt = {
        FindFirstFree = ffi.cast('void(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x65C40)),
        GetIndex = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65C90)),
        DoesExist = ffi.cast('bool(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65D30)),
        CreateEntry = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65D50)),
        GetIntValue = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65E10)),
        GetStringValue = ffi.cast('const char*(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65E40)),
        GetFloatValue = ffi.cast('float(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65E70)),
        Free = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65EA0)),
        GetValueType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65F00)),
        GetEntry = ffi.cast('SConfigEntry * (__thiscall*)(SCConfig*, int)', sampapi.GetAddress(0x65F30)),
        GetType = ffi.cast('int(__thiscall*)(SCConfig*, const char*)', sampapi.GetAddress(0x65F60)),
        Save = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x65FD0)),
        WriteIntValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, int, BOOL)', sampapi.GetAddress(0x66080)),
        WriteStringValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, const char*, BOOL)', sampapi.GetAddress(0x660E0)),
        WriteFloatValue = ffi.cast('BOOL(__thiscall*)(SCConfig*, const char*, float, BOOL)', sampapi.GetAddress(0x66180)),
        Write = ffi.cast('void(__thiscall*)(SCConfig*, const char*, char*)', sampapi.GetAddress(0x661E0)),
        Load = ffi.cast('BOOL(__thiscall*)(SCConfig*)', sampapi.GetAddress(0x66270)),
    }
    mt.set_handler('struct SCConfig', '__index', SCConfig_mt)
    
    local function RefConfig() return ffi.cast('SCConfig**', sampapi.GetAddress(0x26EB7C))[0] end
    
    return {
        new = CConfig_new,
        RefConfig = RefConfig,
    }
end

MODULES['v037r5.CDeathWindow'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CDeathWindow
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum {
        MAX_DEATHMESSAGES = 5,
    };
    
    typedef struct SCDeathWindow SCDeathWindow;
    #pragma pack(push, 1)
    struct SCDeathWindow {
        BOOL m_bEnabled;
        struct {
            char m_szKiller[25];
            char m_szVictim[25];
            D3DCOLOR m_killerColor;
            D3DCOLOR m_victimColor;
            char m_nWeapon;
        } m_entry[5];
        int m_nLongestNickWidth;
        int m_position[2];
        struct ID3DXFont* m_pFont;
        struct ID3DXFont* m_pWeaponFont1;
        struct ID3DXFont* m_pWeaponFont2;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bAuxFontInitialized;
        struct ID3DXFont* m_pAuxFont1;
        struct ID3DXFont* m_pAuxFont2;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDeathWindow', 0x157)
    
    local CDeathWindow_constructor = ffi.cast('void(__thiscall*)(SCDeathWindow*, IDirect3DDevice9*)', 0x6A650)
    local CDeathWindow_destructor = ffi.cast('void(__thiscall*)(SCDeathWindow*)', 0x69B40)
    local function CDeathWindow_new(...)
        local obj = ffi.gc(ffi.new('struct SCDeathWindow[1]'), CDeathWindow_destructor)
        CDeathWindow_constructor(obj, ...)
        return obj
    end
    
    local SCDeathWindow_mt = {
        InitializeAuxFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x69BB0)),
        PushBack = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x69C20)),
        DrawText = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR, int)', sampapi.GetAddress(0x69C40)),
        DrawWeaponSprite = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x69D40)),
        GetWeaponSpriteRectSize = ffi.cast('void(__thiscall*)(SCDeathWindow*, void*)', sampapi.GetAddress(0x69DD0)),
        GetWeaponSpriteId = ffi.cast('const char*(__thiscall*)(SCDeathWindow*, char)', sampapi.GetAddress(0x69E50)),
        ResetFonts = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x6A150)),
        Draw = ffi.cast('void(__thiscall*)(SCDeathWindow*)', sampapi.GetAddress(0x6A2E0)),
        AddEntry = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x6A5D0)),
        AddMessage = ffi.cast('void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0x6A6B0)),
    }
    mt.set_handler('struct SCDeathWindow', '__index', SCDeathWindow_mt)
    
    local function RefDeathWindow() return ffi.cast('SCDeathWindow**', sampapi.GetAddress(0x26EB88))[0] end
    
    return {
        new = CDeathWindow_new,
        RefDeathWindow = RefDeathWindow,
    }
end

MODULES['v037r5.CDialog'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum SDialogType {
        DIALOG_MESSAGEBOX = 0,
        DIALOG_INPUT = 1,
        DIALOG_LIST = 2,
        DIALOG_PASSWORD = 3,
        DIALOG_TABLIST = 4,
        DIALOG_HEADERSLIST = 5,
    };
    typedef enum SDialogType SDialogType;
    
    typedef struct SCDialog SCDialog;
    #pragma pack(push, 1)
    struct SCDialog {
        struct IDirect3DDevice9* m_pDevice;
        long unsigned int m_position[2];
        long unsigned int m_size[2];
        long unsigned int m_buttonOffset[2];
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        struct CDXUTIMEEditBox* m_pEditbox;
        BOOL m_bIsActive;
        int m_nType;
        unsigned int m_nId;
        char* m_szText;
        long unsigned int m_textSize[2];
        char m_szCaption[65];
        BOOL m_bServerside;
        char pad[536];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDialog', 0x29d)
    
    local CDialog_constructor = ffi.cast('void(__thiscall*)(SCDialog*, IDirect3DDevice9*)', 0x6F480)
    local function CDialog_new(...)
        local obj = ffi.new('struct SCDialog[1]')
        CDialog_constructor(obj, ...)
        return obj
    end
    
    local SCDialog_mt = {
        GetScreenRect = ffi.cast('void(__thiscall*)(SCDialog*, SCRect*)', sampapi.GetAddress(0x6F6B0)),
        GetTextScreenLength = ffi.cast('int(__thiscall*)(SCDialog*, const char*)', sampapi.GetAddress(0x6F6E0)),
        Hide = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6F860)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCDialog*, CDXUTDialog*)', sampapi.GetAddress(0x6FA20)),
        Show = ffi.cast('void(__thiscall*)(SCDialog*, int, int, const char*, const char*, const char*, const char*, BOOL)', sampapi.GetAddress(0x6FFB0)),
        Close = ffi.cast('void(__thiscall*)(SCDialog*, char)', sampapi.GetAddress(0x70630)),
        Draw = ffi.cast('void(__thiscall*)(SCDialog*)', sampapi.GetAddress(0x6F890)),
    }
    mt.set_handler('struct SCDialog', '__index', SCDialog_mt)
    
    local function RefDialog() return ffi.cast('SCDialog**', sampapi.GetAddress(0x26EB50))[0] end
    
    return {
        new = CDialog_new,
        RefDialog = RefDialog,
    }
end

MODULES['v037r5.CEntity'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CEntity
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCEntity SCEntity;
    #pragma pack(push, 1)
    struct SCEntity {
        void **m_lpVtbl;
        char pad_4[60];
        struct CEntity* m_pGameEntity;
        GTAREF m_handle;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCEntity', 0x48)
    
    local CEntity_constructor = ffi.cast('void(__thiscall*)(SCEntity*)', 0x9C260)
    local function CEntity_new(...)
        local obj = ffi.new('struct SCEntity[1]')
        CEntity_constructor(obj, ...)
        return obj
    end
    
    local SCEntity_mt = {
        -- Add = ...
        -- Remove = ...
        GetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix*)', sampapi.GetAddress(0x9EB10)),
        SetMatrix = ffi.cast('void(__thiscall*)(SCEntity*, SCMatrix)', sampapi.GetAddress(0x9EBC0)),
        GetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9ECE0)),
        SetSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9ED10)),
        GetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9EE30)),
        SetTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9EE60)),
        ApplyTurnSpeed = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EE90)),
        GetDistanceFromCentreOfMassToBaseOfModel = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EEB0)),
        GetBoundCentre = ffi.cast('void(__thiscall*)(SCEntity*, SCVector*)', sampapi.GetAddress(0x9EEF0)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCEntity*, int)', sampapi.GetAddress(0x9EF50)),
        GetModelIndex = ffi.cast('int(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F030)),
        Teleport = ffi.cast('void(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9F040)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F0C0)),
        GetDistanceToCamera = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F190)),
        GetDistanceToPoint = ffi.cast('float(__thiscall*)(SCEntity*, SCVector)', sampapi.GetAddress(0x9F2B0)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F3D0)),
        EnforceWorldBoundries = ffi.cast('BOOL(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9F420)),
        HasExceededWorldBoundries = ffi.cast('BOOL(__thiscall*)(SCEntity*, float, float, float, float)', sampapi.GetAddress(0x9F5C0)),
        GetEulerInverted = ffi.cast('void(__thiscall*)(SCEntity*, float*, float*, float*)', sampapi.GetAddress(0x9F8F0)),
        IsIgnored = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9FCE0)),
        IsStationary = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9FDE0)),
        GetCollisionFlag = ffi.cast('BOOL(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F660)),
        SetCollisionFlag = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9F630)),
        GetRwObject = ffi.cast('struct RwObject * (__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9FA60)),
        DeleteRwObject = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9FBB0)),
        UpdateRwFrame = ffi.cast('void(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9EC80)),
        GetDistanceToLocalPlayerNoHeight = ffi.cast('float(__thiscall*)(SCEntity*)', sampapi.GetAddress(0x9F1F0)),
        SetCollisionProcessed = ffi.cast('void(__thiscall*)(SCEntity*, BOOL)', sampapi.GetAddress(0x9F680)),
    }
    mt.set_handler('struct SCEntity', '__index', SCEntity_mt)
    
    return {
        new = CEntity_new,
    }
end

MODULES['v037r5.CFont'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CFont
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCFont SCFont;
    #pragma pack(push, 1)
    struct SCFont {
        void** m_lpVtbl;
        struct ID3DXFont* m_pFont;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFont', 0x8)
    
    local CFont_constructor = ffi.cast('void(__thiscall*)(SCFont*)', 0x6B8D0)
    local function CFont_new(...)
        local obj = ffi.new('struct SCFont[1]')
        CFont_constructor(obj, ...)
        return obj
    end
    
    return {
        new = CFont_new,
    }
end

MODULES['v037r5.CFonts'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CFonts
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r5.CFont'
    
    shared.ffi.cdef[[
    typedef struct SCFonts SCFonts;
    #pragma pack(push, 1)
    struct SCFonts {
        SCFont* m_pFont;
        SCFont* m_pLittleFont;
        SCFont* m_pShadow;
        SCFont* m_pLittleShadow;
        SCFont* m_pLicensePlateFont;
        struct ID3DXSprite* m_pDefaultSprite;
        struct IDirect3DDevice9* m_pDevice;
        char* m_szTempBuffer;
        int m_nCharHeight;
        int m_nLittleCharHeight;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFonts', 0x28)
    
    local function RefFontRenderer() return ffi.cast('SCFonts**', sampapi.GetAddress(0x26EB9C))[0] end
    local CFonts_constructor = ffi.cast('void(__thiscall*)(SCFonts*, IDirect3DDevice9*)', 0x6BAF0)
    local CFonts_destructor = ffi.cast('void(__thiscall*)(SCFonts*)', 0x6B100)
    local function CFonts_new(...)
        local obj = ffi.gc(ffi.new('struct SCFonts[1]'), CFonts_destructor)
        CFonts_constructor(obj, ...)
        return obj
    end
    
    local SCFonts_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x70EA0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x6B1C0)),
        GetTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, int)', sampapi.GetAddress(0x6B200)),
        GetLittleTextScreenSize = ffi.cast('void(__thiscall*)(SCFonts*, void*, const char*, int)', sampapi.GetAddress(0x6B2B0)),
        DrawText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, D3DCOLOR, BOOL)', sampapi.GetAddress(0x6B360)),
        DrawLittleText = ffi.cast('void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, int, D3DCOLOR, BOOL)', sampapi.GetAddress(0x6B4E0)),
        DrawLicensePlateText = ffi.cast('void(__thiscall*)(SCFonts*, const char*, SCRect, D3DCOLOR)', sampapi.GetAddress(0x6B650)),
        Reset = ffi.cast('void(__thiscall*)(SCFonts*)', sampapi.GetAddress(0x6B8E0)),
    }
    mt.set_handler('struct SCFonts', '__index', SCFonts_mt)
    
    return {
        RefFontRenderer = RefFontRenderer,
        new = CFonts_new,
    }
end

MODULES['v037r5.CGame'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'v037r5.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.CAudio'
    shared.require 'v037r5.CCamera'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    enum SCursorMode {
        CURSOR_NONE = 0,
        CURSOR_LOCKKEYS_NOCURSOR = 1,
        CURSOR_LOCKCAMANDCONTROL = 2,
        CURSOR_LOCKCAM = 3,
        CURSOR_LOCKCAM_NOCURSOR = 4,
    };
    typedef enum SCursorMode SCursorMode;
    
    typedef struct SCGame SCGame;
    #pragma pack(push, 1)
    struct SCGame {
        SCAudio* m_pAudio;
        SCCamera* m_pCamera;
        SCPed* m_pPlayerPed;
        struct {
            SCVector m_currentPosition;
            SCVector m_nextPosition;
            float m_fSize;
            char m_nType;
            BOOL m_bEnabled;
            GTAREF m_marker;
            GTAREF m_handle;
        } m_racingCheckpoint;
        struct {
            SCVector m_position;
            SCVector m_size;
            BOOL m_bEnabled;
            GTAREF m_handle;
        } m_checkpoint;
        int field_61;
        BOOL m_bHeadMove;
        int m_nFrameLimiter;
        int m_nCursorMode;
        unsigned int m_nInputEnableWaitFrames;
        BOOL m_bClockEnabled;
        char field_6d;
        bool m_aKeepLoadedVehicleModels[212];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCGame', 0x142)
    
    local function RefGame() return ffi.cast('SCGame**', sampapi.GetAddress(0x26EBAC))[0] end
    local CGame_constructor = ffi.cast('void(__thiscall*)(SCGame*)', 0x9FF80)
    local function CGame_new(...)
        local obj = ffi.new('struct SCGame[1]')
        CGame_constructor(obj, ...)
        return obj
    end
    
    local function RefGameTextMessage() return ffi.cast('char**', sampapi.GetAddress(0x150334))[0] end
    local function ArrayUsedPlayerSlots() return ffi.cast('BOOL* ', sampapi.GetAddress(0x150340)) end
    
    local SCGame_mt = {
        GetPlayerPed = ffi.cast('SCPed * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x1010)),
        FindGroundZ = ffi.cast('float(__thiscall*)(SCGame*, SCVector)', sampapi.GetAddress(0xA0400)),
        SetCursorMode = ffi.cast('void(__thiscall*)(SCGame*, int, BOOL)', sampapi.GetAddress(0xA06F0)),
        InitGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0890)),
        StartGame = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA08E0)),
        IsMenuVisible = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0920)),
        IsStarted = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0930)),
        RequestModel = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0xA0940)),
        LoadRequestedModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0960)),
        IsModelAvailable = ffi.cast('BOOL(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0970)),
        ReleaseModel = ffi.cast('void(__thiscall*)(SCGame*, int, bool)', sampapi.GetAddress(0xA09A0)),
        SetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char, char)', sampapi.GetAddress(0xA0AB0)),
        GetWorldTime = ffi.cast('void(__thiscall*)(SCGame*, char*, char*)', sampapi.GetAddress(0xA0AE0)),
        LetTimeGo = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA0B00)),
        SetWorldWeather = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0xA0B40)),
        SetFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0BB0)),
        SetMaxStats = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0BE0)),
        DisableTrainTraffic = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0C10)),
        RefreshRenderer = ffi.cast('void(__thiscall*)(SCGame*, float, float)', sampapi.GetAddress(0xA0C20)),
        RequestAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0C50)),
        IsAnimationLoaded = ffi.cast('BOOL(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0C70)),
        ReleaseAnimation = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA0C90)),
        DisplayGameText = ffi.cast('void(__thiscall*)(SCGame*, const char*, int, int)', sampapi.GetAddress(0xA0CE0)),
        DeleteRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0D60)),
        CreateMarker = ffi.cast('GTAREF(__thiscall*)(SCGame*, int, SCVector, int, int)', sampapi.GetAddress(0xA0D90)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCGame*, GTAREF)', sampapi.GetAddress(0xA0EC0)),
        GetCurrentInterior = ffi.cast('char(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0EE0)),
        UpdateFarClippingPlane = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0F00)),
        IncreasePlayerMoney = ffi.cast('void(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0F70)),
        GetPlayerMoney = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA0F90)),
        GetWeaponName = ffi.cast('const char*(__thiscall*)(SCGame*, int)', sampapi.GetAddress(0xA0FA0)),
        CreatePickup = ffi.cast('void(__thiscall*)(SCGame*, int, int, SCVector, GTAREF*)', sampapi.GetAddress(0xA11F0)),
        CreateWeaponPickup = ffi.cast('GTAREF(__thiscall*)(SCGame*, int, int, SCVector)', sampapi.GetAddress(0xA12D0)),
        GetDevice = ffi.cast('IDirect3DDevice9 * (__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1370)),
        Restart = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA13B0)),
        GetWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0xA13E0)),
        SetWorldGravity = ffi.cast('void(__thiscall*)(SCGame*, float)', sampapi.GetAddress(0xA1400)),
        SetWantedLevel = ffi.cast('void(__thiscall*)(SCGame*, char)', sampapi.GetAddress(0xA1420)),
        SetNumberOfIntroTextLinesThisFrame = ffi.cast('void(__thiscall*)(SCGame*, unsigned short)', sampapi.GetAddress(0xA1430)),
        DrawGangZone = ffi.cast('void(__thiscall*)(SCGame*, float*, char)', sampapi.GetAddress(0xA1440)),
        EnableZoneDisplaying = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA1520)),
        EnableStuntBonus = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA1540)),
        LoadScene = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA15B0)),
        GetUsedMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA15D0)),
        GetStreamingMemory = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA15E0)),
        SetRequiredVehicleModels = ffi.cast('void(__thiscall*)(SCGame*, unsigned char*)', sampapi.GetAddress(0xA1610)),
        GetTimer = ffi.cast('int(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1770)),
        LoadAnimationsAndModels = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA18A0)),
        LoadCollisionFile = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA1B80)),
        LoadCullZone = ffi.cast('void(__thiscall*)(SCGame*, const char*)', sampapi.GetAddress(0xA1BA0)),
        UsingGamepad = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1BC0)),
        DisableAutoAiming = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1BD0)),
        EnableHUD = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0xA1DB0)),
        SetCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, SCVector*, SCVector*)', sampapi.GetAddress(0xA1DE0)),
        CreateRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1EA0)),
        ProcessCheckpoints = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1F20)),
        ResetMoney = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA20C0)),
        SetRacingCheckpoint = ffi.cast('void(__thiscall*)(SCGame*, int, SCVector*, SCVector*, float)', sampapi.GetAddress(0xA2100)),
        EnableRadar = ffi.cast('void(__thiscall*)(SCGame*, BOOL)', sampapi.GetAddress(0xA0CC0)),
        GetWindowHandle = ffi.cast('void*(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D10)),
        GetAudio = ffi.cast('SCAudio * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D20)),
        GetCamera = ffi.cast('SCCamera * (__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D30)),
        DoesHeadMoves = ffi.cast('BOOL(__thiscall*)(SCGame*)', sampapi.GetAddress(0x2D40)),
        EnableClock = ffi.cast('void(__thiscall*)(SCGame*, bool)', sampapi.GetAddress(0xA1460)),
        Sleep = ffi.cast('void(__thiscall*)(SCGame*, int, int)', sampapi.GetAddress(0xA0090)),
        CreatePed = ffi.cast('SCPed * (__thiscall*)(SCGame*, int, SCVector, float, int, int)', sampapi.GetAddress(0xA0110)),
        RemovePed = ffi.cast('BOOL(__thiscall*)(SCGame*, SCPed*)', sampapi.GetAddress(0xA0210)),
        CreateVehicle = ffi.cast('SCVehicle * (__thiscall*)(SCGame*, int, SCVector, float, BOOL)', sampapi.GetAddress(0xA0250)),
        CreateObject = ffi.cast('SCObject * (__thiscall*)(SCGame*, int, SCVector, SCVector, float, char, char)', sampapi.GetAddress(0xA0330)),
        ProcessInputEnabling = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA05D0)),
        ProcessFrameLimiter = ffi.cast('void(__thiscall*)(SCGame*)', sampapi.GetAddress(0xA1C10)),
    }
    mt.set_handler('struct SCGame', '__index', SCGame_mt)
    
    local AimStuff = {}
    
    return {
        RefGame = RefGame,
        new = CGame_new,
        RefGameTextMessage = RefGameTextMessage,
        ArrayUsedPlayerSlots = ArrayUsedPlayerSlots,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CGangZonePool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CGangZonePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SGangZone SGangZone;
    #pragma pack(push, 1)
    struct SGangZone {
        struct {
            float left;
            float bottom;
            float right;
            float top;
        } m_rect;
        D3DCOLOR m_color;
        D3DCOLOR m_altColor;
    };
    #pragma pack(pop)
    
    enum {
        MAX_GANGZONES = 1024,
    };
    
    typedef struct SCGangZonePool SCGangZonePool;
    #pragma pack(push, 1)
    struct SCGangZonePool {
        SGangZone* m_pObject[1024];
        BOOL m_bNotEmpty[1024];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SGangZone', 0x18)
    shared.validate_size('struct SCGangZonePool', 0x2000)
    
    local CGangZonePool_constructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2120)
    local CGangZonePool_destructor = ffi.cast('void(__thiscall*)(SCGangZonePool*)', 0x2150)
    local function CGangZonePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCGangZonePool[1]'), CGangZonePool_destructor)
        CGangZonePool_constructor(obj, ...)
        return obj
    end
    
    local SCGangZonePool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, float, float, float, float, D3DCOLOR)', sampapi.GetAddress(0x2180)),
        StartFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID, D3DCOLOR)', sampapi.GetAddress(0x2200)),
        StopFlashing = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2220)),
        Delete = ffi.cast('void(__thiscall*)(SCGangZonePool*, ID)', sampapi.GetAddress(0x2240)),
        Draw = ffi.cast('void(__thiscall*)(SCGangZonePool*)', sampapi.GetAddress(0x2270)),
    }
    mt.set_handler('struct SCGangZonePool', '__index', SCGangZonePool_mt)
    
    return {
        new = CGangZonePool_new,
    }
end

MODULES['v037r5.CHelpDialog'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CHelpDialog
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCHelpDialog SCHelpDialog;
    #pragma pack(push, 1)
    struct SCHelpDialog {
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCHelpDialog', 0x4)
    
    local CHelpDialog_constructor = ffi.cast('void(__thiscall*)(SCHelpDialog*, IDirect3DDevice9*)', 0x83D0)
    local function CHelpDialog_new(...)
        local obj = ffi.new('struct SCHelpDialog[1]')
        CHelpDialog_constructor(obj, ...)
        return obj
    end
    
    local SCHelpDialog_mt = {
        Show = ffi.cast('void(__thiscall*)(SCHelpDialog*)', sampapi.GetAddress(0x6BB30)),
    }
    mt.set_handler('struct SCHelpDialog', '__index', SCHelpDialog_mt)
    
    local function RefHelpDialog() return ffi.cast('SCHelpDialog**', sampapi.GetAddress(0x26EB74))[0] end
    
    return {
        new = CHelpDialog_new,
        RefHelpDialog = RefHelpDialog,
    }
end

MODULES['v037r5.CHttpClient'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CHttpClient
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        RECEIVE_BUFFER_SIZE = 4096,
    };
    
    enum SRequestType {
        GET = 1,
        POST = 2,
        HEAD = 3,
    };
    typedef enum SRequestType SRequestType;
    
    typedef struct SRequest SRequest;
    #pragma pack(push, 1)
    struct SRequest {
        short unsigned int m_nPort;
        int m_nType;
        char* m_szHost;
        char* m_szFile;
        char* m_szData;
        char* m_szReferer;
    };
    #pragma pack(pop)
    
    enum SContentType {
        CONTENT_UNKNOWN = 0,
        CONTENT_TEXT = 1,
        CONTENT_HTML = 2,
    };
    typedef enum SContentType SContentType;
    
    typedef struct SResponse SResponse;
    #pragma pack(push, 1)
    struct SResponse {
        char* m_szHeader;
        char* m_szResponse;
        unsigned int m_nHeaderLen;
        unsigned int m_nResponseLen;
        unsigned int m_nResponseCode;
        unsigned int m_nContentType;
    };
    #pragma pack(pop)
    
    enum SErrorCode {
        ERROR_SUCCESS = 0,
        ERROR_BAD_HOST = 1,
        ERROR_NO_SOCKET = 2,
        ERROR_CANNOT_CONNECT = 3,
        ERROR_CANNOT_WRITE = 4,
        ERROR_TOO_BIG_CONTENT = 5,
        ERROR_INCORRECT_RESPONSE = 6,
    };
    typedef enum SErrorCode SErrorCode;
    
    typedef struct SCHttpClient SCHttpClient;
    #pragma pack(push, 1)
    struct SCHttpClient {
        int m_nSocket;
        SRequest m_request;
        SResponse m_response;
        SErrorCode m_error;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SRequest', 0x16)
    shared.validate_size('struct SResponse', 0x18)
    shared.validate_size('struct SCHttpClient', 0x36)
    
    local CHttpClient_constructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x22E0)
    local CHttpClient_destructor = ffi.cast('void(__thiscall*)(SCHttpClient*)', 0x2340)
    local function CHttpClient_new(...)
        local obj = ffi.gc(ffi.new('struct SCHttpClient[1]'), CHttpClient_destructor)
        CHttpClient_constructor(obj, ...)
        return obj
    end
    
    local SCHttpClient_mt = {
        GetHeaderValue = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, char*, int)', sampapi.GetAddress(0x23B0)),
        InitializeRequest = ffi.cast('void(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x24b0)),
        HandleEntity = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2680)),
        Connect = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*, int)', sampapi.GetAddress(0x29A0)),
        Process = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2A60)),
        Disconnect = ffi.cast('void(__thiscall*)(SCHttpClient*)', sampapi.GetAddress(0x2440)),
        ProcessUrl = ffi.cast('SErrorCode(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)', sampapi.GetAddress(0x2C40)),
        Send = ffi.cast('bool(__thiscall*)(SCHttpClient*, const char*)', sampapi.GetAddress(0x2450)),
        Receive = ffi.cast('int(__thiscall*)(SCHttpClient*, char*, int)', sampapi.GetAddress(0x2490)),
    }
    mt.set_handler('struct SCHttpClient', '__index', SCHttpClient_mt)
    
    return {
        new = CHttpClient_new,
    }
end

MODULES['v037r5.CInput'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CInput
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r5.Commands'
    
    shared.ffi.cdef[[
    enum {
        MAX_CLIENT_CMDS = 144,
        MAX_CMD_LENGTH = 32,
    };
    
    typedef struct SCInput SCInput;
    #pragma pack(push, 1)
    struct SCInput {
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pGameUI;
        struct CDXUTEditBox* m_pEditbox;
        CMDPROC m_commandProc[144];
        char m_szCommandName[144][33];
        int m_nCommandCount;
        BOOL m_bEnabled;
        char m_szInput[129];
        char m_szRecallBufffer[10][129];
        char m_szCurrentBuffer[129];
        int m_nCurrentRecall;
        int m_nTotalRecall;
        CMDPROC m_pDefaultCommand;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCInput', 0x1afc)
    
    local Commands = {}
    
    Commands.Debug = {}
    
    local function RefInputBox() return ffi.cast('SCInput**', sampapi.GetAddress(0x26EB84))[0] end
    local CInput_constructor = ffi.cast('void(__thiscall*)(SCInput*, IDirect3DDevice9*)', 0x693D0)
    local function CInput_new(...)
        local obj = ffi.new('struct SCInput[1]')
        CInput_constructor(obj, ...)
        return obj
    end
    
    local SCInput_mt = {
        GetRect = ffi.cast('void(__thiscall*)(SCInput*, SCRect*)', sampapi.GetAddress(0x69440)),
        Open = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x69480)),
        Close = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x69580)),
        AddRecall = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x695D0)),
        RecallUp = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x69630)),
        RecallDown = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x696A0)),
        EnableCursor = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x696F0)),
        GetCommandHandler = ffi.cast('CMDPROC(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x69710)),
        SetDefaultCommand = ffi.cast('void(__thiscall*)(SCInput*, CMDPROC)', sampapi.GetAddress(0x69760)),
        AddCommand = ffi.cast('void(__thiscall*)(SCInput*, const char*, CMDPROC)', sampapi.GetAddress(0x69770)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCInput*, int, int, int)', sampapi.GetAddress(0x697D0)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCInput*, CDXUTDialog*)', sampapi.GetAddress(0x69840)),
        Send = ffi.cast('void(__thiscall*)(SCInput*, const char*)', sampapi.GetAddress(0x69900)),
        ProcessInput = ffi.cast('void(__thiscall*)(SCInput*)', sampapi.GetAddress(0x699D0)),
    }
    mt.set_handler('struct SCInput', '__index', SCInput_mt)
    
    return {
        Commands = Commands,
        RefInputBox = RefInputBox,
        new = CInput_new,
    }
end

MODULES['v037r5.CLabel'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CLabel
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCLabel SCLabel;
    #pragma pack(push, 1)
    struct SCLabel {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLabel', 0x8)
    
    local CLabel_constructor = ffi.cast('void(__thiscall*)(SCLabel*, IDirect3DDevice9*)', 0x6BBB0)
    local CLabel_destructor = ffi.cast('void(__thiscall*)(SCLabel*)', 0x6BBD0)
    local function CLabel_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabel[1]'), CLabel_destructor)
        CLabel_constructor(obj, ...)
        return obj
    end
    
    local SCLabel_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6BBF0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6BC00)),
        HasNoObstacles = ffi.cast('BOOL(__thiscall*)(SCLabel*, SCVector)', sampapi.GetAddress(0x6BC10)),
        Begin = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6BC70)),
        End = ffi.cast('void(__thiscall*)(SCLabel*)', sampapi.GetAddress(0x6BC80)),
        Draw = ffi.cast('void(__thiscall*)(SCLabel*, SCVector*, const char*, D3DCOLOR, BOOL, bool)', sampapi.GetAddress(0x6BC90)),
    }
    mt.set_handler('struct SCLabel', '__index', SCLabel_mt)
    
    local function RefLabel() return ffi.cast('SCLabel**', sampapi.GetAddress(0x26EB5C))[0] end
    
    return {
        new = CLabel_new,
        RefLabel = RefLabel,
    }
end

MODULES['v037r5.CLabelPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CLabelPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STextLabel STextLabel;
    #pragma pack(push, 1)
    struct STextLabel {
        char* m_pText;
        D3DCOLOR m_color;
        SCVector m_position;
        float m_fDrawDistance;
        bool m_bBehindWalls;
        ID m_nAttachedToPlayer;
        ID m_nAttachedToVehicle;
    };
    #pragma pack(pop)
    
    enum {
        MAX_TEXT_LABELS = 2048,
    };
    
    typedef struct SCLabelPool SCLabelPool;
    #pragma pack(push, 1)
    struct SCLabelPool {
        STextLabel m_object[2048];
        BOOL m_bNotEmpty[2048];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STextLabel', 0x1d)
    shared.validate_size('struct SCLabelPool', 0x10800)
    
    local CLabelPool_constructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x1190)
    local CLabelPool_destructor = ffi.cast('void(__thiscall*)(SCLabelPool*)', 0x15E0)
    local function CLabelPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCLabelPool[1]'), CLabelPool_destructor)
        CLabelPool_constructor(obj, ...)
        return obj
    end
    
    local SCLabelPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCLabelPool*, ID, const char*, D3DCOLOR, SCVector, float, bool, ID, ID)', sampapi.GetAddress(0x11D0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCLabelPool*, ID)', sampapi.GetAddress(0x12E0)),
        Draw = ffi.cast('void(__thiscall*)(SCLabelPool*)', sampapi.GetAddress(0x1350)),
    }
    mt.set_handler('struct SCLabelPool', '__index', SCLabelPool_mt)
    
    return {
        new = CLabelPool_new,
    }
end

MODULES['v037r5.CLicensePlate'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CLicensePlate
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        DEFAULT_PLATE_TEXT_COLOR = -297515920,
        DEFAULT_PLATE_BG_COLOR = -4278616,
    };
    
    typedef struct SCLicensePlate SCLicensePlate;
    #pragma pack(push, 1)
    struct SCLicensePlate {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXRenderToSurface* m_pRenderer;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        struct IDirect3DTexture9* m_pDefaultPlate;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLicensePlate', 0x24)
    
    local CLicensePlate_constructor = ffi.cast('void(__thiscall*)(SCLicensePlate*, IDirect3DDevice9*)', 0x6D9B0)
    local CLicensePlate_destructor = ffi.cast('void(__thiscall*)(SCLicensePlate*)', 0x6D9E0)
    local function CLicensePlate_new(...)
        local obj = ffi.gc(ffi.new('struct SCLicensePlate[1]'), CLicensePlate_destructor)
        CLicensePlate_constructor(obj, ...)
        return obj
    end
    
    local SCLicensePlate_mt = {
        OnLostDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x6D7B0)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCLicensePlate*)', sampapi.GetAddress(0x6D800)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCLicensePlate*, const char*)', sampapi.GetAddress(0x6D880)),
    }
    mt.set_handler('struct SCLicensePlate', '__index', SCLicensePlate_mt)
    
    local function RefLicensePlateManager() return ffi.cast('SCLicensePlate**', sampapi.GetAddress(0x26EBA0))[0] end
    
    return {
        new = CLicensePlate_new,
        RefLicensePlateManager = RefLicensePlateManager,
    }
end

MODULES['v037r5.CLocalPlayer'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CLocalPlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.Synchronization'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    enum SSpectatingMode {
        SPECTATING_MODE_VEHICLE = 3,
        SPECTATING_MODE_PLAYER = 4,
        SPECTATING_MODE_FIXED = 15,
        SPECTATING_MODE_SIDE = 14,
    };
    typedef enum SSpectatingMode SSpectatingMode;
    
    enum SSpectatingType {
        SPEC_TYPE_NONE = 0,
        SPEC_TYPE_PLAYER = 1,
        SPEC_TYPE_VEHICLE = 2,
    };
    typedef enum SSpectatingType SSpectatingType;
    
    enum SSurfingMode {
        SURFING_MODE_NONE = 0,
        SURFING_MODE_UNFIXED = 1,
        SURFING_MODE_FIXED = 2,
    };
    typedef enum SSurfingMode SSurfingMode;
    
    typedef struct SCameraTarget SCameraTarget;
    #pragma pack(push, 1)
    struct SCameraTarget {
        ID m_nObject;
        ID m_nVehicle;
        ID m_nPlayer;
        ID m_nActor;
    };
    #pragma pack(pop)
    
    typedef struct SSpawnInfo SSpawnInfo;
    #pragma pack(push, 1)
    struct SSpawnInfo {
        NUMBER m_nTeam;
        int m_nSkin;
        char field_c;
        SCVector m_position;
        float m_fRotation;
        int m_aWeapon[3];
        int m_aAmmo[3];
    };
    #pragma pack(pop)
    
    typedef struct SCLocalPlayer SCLocalPlayer;
    #pragma pack(push, 1)
    struct SCLocalPlayer {
        SIncarData m_incarData;
        SAimData m_aimData;
        STrailerData m_trailerData;
        SOnfootData m_onfootData;
        SPassengerData m_passengerData;
        BOOL m_bIsActive;
        BOOL m_bIsWasted;
        ID m_nCurrentVehicle;
        ID m_nLastVehicle;
        SAnimation m_animation;
        int field_100;
        SCPed* m_pPed;
        BOOL m_bDoesSpectating;
        NUMBER m_nTeam;
        short int field_10d;
        TICK m_lastUpdate;
        TICK m_lastSpecUpdate;
        TICK m_lastAimUpdate;
        TICK m_lastStatsUpdate;
        SCameraTarget m_cameraTarget;
        TICK m_lastCameraTargetUpdate;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        TICK m_lastAnyUpdate;
        BOOL m_bClearedToSpawn;
        TICK m_lastSelectionTick;
        TICK m_initialSelectionTick;
        SSpawnInfo m_spawnInfo;
        BOOL m_bHasSpawnInfo;
        TICK m_lastWeaponsUpdate;
        struct {
            ID m_nAimedPlayer;
            ID m_nAimedActor;
            NUMBER m_nCurrentWeapon;
            NUMBER m_aLastWeapon[13];
            int m_aLastWeaponAmmo[13];
        } m_weaponsData;
        BOOL m_bPassengerDriveBy;
        char m_nCurrentInterior;
        BOOL m_bInRCMode;
        char m_szName[256];
        struct {
            ID m_nEntityId;
            TICK m_lastUpdate;
            union {
                SCVehicle* m_pVehicle;
                SCObject* m_pObject;
            };
            BOOL m_bStuck;
            BOOL m_bIsActive;
            SCVector m_position;
            int field_;
            int m_nMode;
        } m_surfing;
        struct {
            BOOL m_bEnableAfterDeath;
            int m_nSelected;
            BOOL m_bWaitingForSpawnRequestReply;
            BOOL m_bIsActive;
        } m_classSelection;
        TICK m_zoneDisplayingEnd;
        struct {
            char m_nMode;
            char m_nType;
            int m_nObject;
            BOOL m_bProcessed;
        } m_spectating;
        struct {
            ID m_nVehicleUpdating;
            int m_nBumper;
            int m_nDoor;
            bool m_bLight;
            bool m_bWheel;
        } m_damage;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCameraTarget', 0x8)
    shared.validate_size('struct SSpawnInfo', 0x2e)
    shared.validate_size('struct SCLocalPlayer', 0x324)
    
    local CLocalPlayer_constructor = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', 0x4C50)
    local function CLocalPlayer_new(...)
        local obj = ffi.new('struct SCLocalPlayer[1]')
        CLocalPlayer_constructor(obj, ...)
        return obj
    end
    
    local function RefIncarSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0AC))[0] end
    local function RefOnfootSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0A8))[0] end
    local function RefFiringSendrate() return ffi.cast('int*', sampapi.GetAddress(0xFE0B0))[0] end
    local function RefSendMultiplier() return ffi.cast('int*', sampapi.GetAddress(0xFE0B4))[0] end
    
    local SCLocalPlayer_mt = {
        GetPed = ffi.cast('SCPed * (__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2D70)),
        ResetData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2E90)),
        ProcessHead = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x2FA0)),
        SetSpecialAction = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x30F0)),
        GetSpecialAction = ffi.cast('char(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3410)),
        UpdateSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3570)),
        SetSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*, SCVehicle*, BOOL)', sampapi.GetAddress(0x3710)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3730)),
        NeedsToUpdate = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, const void*, const void*, unsigned int)', sampapi.GetAddress(0x3A60)),
        GetIncarSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3AB0)),
        GetOnfootSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3AF0)),
        GetUnoccupiedSendRate = ffi.cast('int(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3B30)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const SSpawnInfo*)', sampapi.GetAddress(0x3BE0)),
        Spawn = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3C20)),
        SetColor = ffi.cast('void(__thiscall*)(SCLocalPlayer*, D3DCOLOR)', sampapi.GetAddress(0x3ED0)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3F00)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3F20)),
        ProcessOnfootWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3F50)),
        ProcessIncarWorldBounds = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x3FC0)),
        RequestSpawn = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4060)),
        PrepareForClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4080)),
        PrepareForClassSelection_Outcome = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x40E0)),
        EnableSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*, BOOL)', sampapi.GetAddress(0x41C0)),
        SpectateForVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x4230)),
        SpectateForPlayer = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x4280)),
        NeedsToSendOnfootData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4300)),
        NeedsToSendIncarData = ffi.cast('BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)', sampapi.GetAddress(0x4340)),
        DefineCameraTarget = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, SCameraTarget*)', sampapi.GetAddress(0x4440)),
        UpdateCameraTarget = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4700)),
        DrawCameraTargetLabel = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4850)),
        SendUnoccupiedData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID, char)', sampapi.GetAddress(0x4D30)),
        SendOnfootData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x4F00)),
        SendAimData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5210)),
        SendTrailerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x53D0)),
        SendPassengerData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5590)),
        WastedNotification = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5810)),
        RequestClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x58D0)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCLocalPlayer*, char)', sampapi.GetAddress(0x5970)),
        Chat = ffi.cast('void(__thiscall*)(SCLocalPlayer*, const char*)', sampapi.GetAddress(0x5A10)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, BOOL)', sampapi.GetAddress(0x5AD0)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int)', sampapi.GetAddress(0x5BF0)),
        SendStats = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5D00)),
        UpdateVehicleDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, ID)', sampapi.GetAddress(0x5DE0)),
        NextClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x5FF0)),
        PrevClass = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6080)),
        ProcessClassSelection = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6100)),
        UpdateWeapons = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6290)),
        ProcessSpectating = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6540)),
        SendTakeDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x68A0)),
        SendGiveDamage = ffi.cast('void(__thiscall*)(SCLocalPlayer*, int, float, int, int)', sampapi.GetAddress(0x69B0)),
        ProcessUnoccupiedSync = ffi.cast('bool(__thiscall*)(SCLocalPlayer*, ID, SCVehicle*)', sampapi.GetAddress(0x6E00)),
        EnterVehicleAsPassenger = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x6FE0)),
        SendIncarData = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x7080)),
        Process = ffi.cast('void(__thiscall*)(SCLocalPlayer*)', sampapi.GetAddress(0x74C0)),
    }
    mt.set_handler('struct SCLocalPlayer', '__index', SCLocalPlayer_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CLocalPlayer_new,
        RefIncarSendrate = RefIncarSendrate,
        RefOnfootSendrate = RefOnfootSendrate,
        RefFiringSendrate = RefFiringSendrate,
        RefSendMultiplier = RefSendMultiplier,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CMenu'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CMenu
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENU_ITEMS = 12,
        MAX_COLUMNS = 2,
        MAX_MENU_LINE = 33,
    };
    
    typedef struct SInteraction SInteraction;
    #pragma pack(push, 1)
    struct SInteraction {
        BOOL m_bMenu;
        BOOL m_bRow[12];
        BOOL m_bPadding[3];
    };
    #pragma pack(pop)
    
    typedef struct SCMenu SCMenu;
    #pragma pack(push, 1)
    struct SCMenu {
        unsigned char m_nId;
        char m_szTitle[33];
        char m_szItems[12][2][33];
        char m_szHeader[2][33];
        float m_fPosX;
        float m_fPosY;
        float m_fFirstColumnWidth;
        float m_fSecondColumnWidth;
        unsigned char m_nColumns;
        SInteraction m_interaction;
        unsigned char m_nColumnCount[2];
        GTAREF m_panel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SInteraction', 0x40)
    shared.validate_size('struct SCMenu', 0x3d3)
    
    local CMenu_constructor = ffi.cast('void(__thiscall*)(SCMenu*, float, float, char, float, float, const SInteraction*)', 0xA7420)
    local function CMenu_new(...)
        local obj = ffi.new('struct SCMenu[1]')
        CMenu_constructor(obj, ...)
        return obj
    end
    
    local SCMenu_mt = {
        SetTitle = ffi.cast('void(__thiscall*)(SCMenu*, const char*)', sampapi.GetAddress(0xA7530)),
        AddItem = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, NUMBER, const char*)', sampapi.GetAddress(0xA7580)),
        SetColumnTitle = ffi.cast('void(__thiscall*)(SCMenu*, NUMBER, const char*)', sampapi.GetAddress(0xA7600)),
        Hide = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA7670)),
        GetItem = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA7690)),
        GetTitle = ffi.cast('char*(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA76B0)),
        MS = ffi.cast('char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)', sampapi.GetAddress(0xA76E0)),
        GetActiveRow = ffi.cast('char(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA7710)),
        Show = ffi.cast('void(__thiscall*)(SCMenu*)', sampapi.GetAddress(0xA7740)),
    }
    mt.set_handler('struct SCMenu', '__index', SCMenu_mt)
    
    return {
        new = CMenu_new,
    }
end

MODULES['v037r5.CMenuPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CMenuPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CMenu'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENUS = 128,
    };
    
    typedef struct SCMenuPool SCMenuPool;
    #pragma pack(push, 1)
    struct SCMenuPool {
        SCMenu* m_pObject[128];
        BOOL m_bNotEmpty[128];
        NUMBER m_nCurrent;
        bool m_bCanceled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCMenuPool', 0x402)
    
    local CMenuPool_constructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x7E60)
    local CMenuPool_destructor = ffi.cast('void(__thiscall*)(SCMenuPool*)', 0x81C0)
    local function CMenuPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCMenuPool[1]'), CMenuPool_destructor)
        CMenuPool_constructor(obj, ...)
        return obj
    end
    
    local SCMenuPool_mt = {
        Create = ffi.cast('SCMenu * (__thiscall*)(SCMenuPool*, NUMBER, float, float, char, float, float, const SInteraction*)', sampapi.GetAddress(0x7EB0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7F70)),
        Show = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x7FC0)),
        Hide = ffi.cast('void(__thiscall*)(SCMenuPool*, NUMBER)', sampapi.GetAddress(0x8020)),
        GetTextPointer = ffi.cast('char*(__thiscall*)(SCMenuPool*, const char*)', sampapi.GetAddress(0x8060)),
        Process = ffi.cast('void(__thiscall*)(SCMenuPool*)', sampapi.GetAddress(0x8200)),
    }
    mt.set_handler('struct SCMenuPool', '__index', SCMenuPool_mt)
    
    return {
        new = CMenuPool_new,
    }
end

MODULES['v037r5.CNetGame'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CNetGame
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'v037r5.CPlayerPool'
    shared.require 'v037r5.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.CObjectPool'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.CActorPool'
    shared.require 'v037r5.CActor'
    shared.require 'v037r5.CTextDrawPool'
    shared.require 'v037r5.CTextDraw'
    shared.require 'v037r5.CMenuPool'
    shared.require 'v037r5.CMenu'
    shared.require 'v037r5.CLabelPool'
    shared.require 'v037r5.CPickupPool'
    shared.require 'v037r5.CGangZonePool'
    shared.require 'v037r5.CVehiclePool'
    shared.require 'v037r5.CLocalPlayer'
    shared.require 'v037r5.CPlayerInfo'
    shared.require 'v037r5.CRemotePlayer'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.Synchronization'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    enum SMarkersMode {
        MARKERS_MODE_OFF = 0,
        MARKERS_MODE_GLOBAL = 1,
        MARKERS_MODE_STREAMED = 2,
    };
    typedef enum SMarkersMode SMarkersMode;
    
    enum SGameMode {
        GAME_MODE_WAITCONNECT = 1,
        GAME_MODE_CONNECTING = 2,
        GAME_MODE_CONNECTED = 5,
        GAME_MODE_WAITJOIN = 6,
        GAME_MODE_RESTARTING = 11,
    };
    typedef enum SGameMode SGameMode;
    
    enum {
        NETMODE_STATS_UPDATE_DELAY = 1000,
        NETMODE_INCAR_SENDRATE = 30,
        NETMODE_ONFOOT_SENDRATE = 30,
        NETMODE_FIRING_SENDRATE = 30,
        LANMODE_INCAR_SENDRATE = 15,
        LANMODE_ONFOOT_SENDRATE = 15,
        NETMODE_SEND_MULTIPLIER = 2,
        NETMODE_AIM_UPDATE_DELAY = 500,
        NETMODE_HEAD_UPDATE_DELAY = 1000,
        NETMODE_TARGET_UPDATE_DELAY = 100,
        NETMODE_PLAYERS_UPDATE_DELAY = 3000,
    };
    
    typedef struct SPools SPools;
    #pragma pack(push, 1)
    struct SPools {
        SCVehiclePool* m_pVehicle;
        SCPlayerPool* m_pPlayer;
        SCPickupPool* m_pPickup;
        SCObjectPool* m_pObject;
        SCActorPool* m_pActor;
        SCGangZonePool* m_pGangZone;
        SCLabelPool* m_pLabel;
        SCTextDrawPool* m_pTextDraw;
        SCMenuPool* m_pMenu;
    };
    #pragma pack(pop)
    
    typedef struct SNetSettings SNetSettings;
    #pragma pack(push, 1)
    struct SNetSettings {
        bool m_bUseCJWalk;
        unsigned int m_nDeadDropsMoney;
        float m_fWorldBoundaries[4];
        bool m_bAllowWeapons;
        float m_fGravity;
        bool m_bEnterExit;
        BOOL m_bVehicleFriendlyFire;
        bool m_bHoldTime;
        bool m_bInstagib;
        bool m_bZoneNames;
        bool m_bFriendlyFire;
        BOOL m_bClassesAvailable;
        float m_fNameTagsDrawDist;
        bool m_bManualVehicleEngineAndLight;
        unsigned char m_nWorldTimeHour;
        unsigned char m_nWorldTimeMinute;
        unsigned char m_nWeather;
        bool m_bNoNametagsBehindWalls;
        int m_nPlayerMarkersMode;
        float m_fChatRadius;
        bool m_bNameTags;
        bool m_bLtdChatRadius;
    };
    #pragma pack(pop)
    
    typedef struct SCNetGame SCNetGame;
    #pragma pack(push, 1)
    struct SCNetGame {
        struct RakClientInterface* m_pRakClient;
        char pad_0[44];
        char m_szHostAddress[257];
        char m_szHostname[257];
        bool m_bDisableCollision;
        bool m_bUpdateCameraTarget;
        bool m_bNametagStatus;
        int m_nPort;
        BOOL m_bLanMode;
        GTAREF m_aMapIcons[100];
        int m_nGameState;
        TICK m_lastConnectAttempt;
        SNetSettings* m_pSettings;
        char pad_2[5];
        SPools* m_pPools;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPools', 0x24)
    shared.validate_size('struct SNetSettings', 0x3a)
    shared.validate_size('struct SCNetGame', 0x3e2)
    
    local function RefNetGame() return ffi.cast('SCNetGame**', sampapi.GetAddress(0x26EB94))[0] end
    local CNetGame_constructor = ffi.cast('void(__thiscall*)(SCNetGame*, const char*, int, const char*, const char*)', 0xB930)
    local CNetGame_destructor = ffi.cast('void(__thiscall*)(SCNetGame*)', 0x9880)
    local function CNetGame_new(...)
        local obj = ffi.gc(ffi.new('struct SCNetGame[1]'), CNetGame_destructor)
        CNetGame_constructor(obj, ...)
        return obj
    end
    
    local function RefLastPlayersUpdateRequest() return ffi.cast('TICK*', sampapi.GetAddress(0x118A10))[0] end
    
    local SCNetGame_mt = {
        GetPickupPool = ffi.cast('SCPickupPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x84E0)),
        GetMenuPool = ffi.cast('SCMenuPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x84F0)),
        SetState = ffi.cast('void(__thiscall*)(SCNetGame*, int)', sampapi.GetAddress(0x8500)),
        InitializePools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8540)),
        InitialNotification = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8760)),
        InitializeGameLogic = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x88F0)),
        Connect = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8940)),
        SpawnScreen = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x89B0)),
        Packet_RSAPublicKeyMismatch = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8D50)),
        Packet_ConnectionBanned = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8D70)),
        Packet_ConnectionRequestAcepted = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8D90)),
        Packet_NoFreeIncomingConnections = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8DB0)),
        Packet_DisconnectionNotification = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8DE0)),
        Packet_InvalidPassword = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8E20)),
        Packet_ConnectionAttemptFailed = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x8E60)),
        UpdatePlayers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8F10)),
        DeleteMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER)', sampapi.GetAddress(0x8FB0)),
        ResetPlayerPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8FE0)),
        ResetVehiclePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9080)),
        ResetTextDrawPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9110)),
        ResetObjectPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x91B0)),
        ResetGangZonePool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9250)),
        ResetPickupPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x92F0)),
        ResetMenuPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9350)),
        ResetLabelPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x9490)),
        ResetActorPool = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x93F0)),
        Packet_UnoccupiedSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9A40)),
        Packet_BulletSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9B40)),
        Packet_AimSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9C40)),
        Packet_PassengerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9D30)),
        Packet_TrailerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9E20)),
        Packet_MarkersSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0x9F10)),
        Packet_AuthKey = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA100)),
        ResetMarkers = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA2C0)),
        CreateMarker = ffi.cast('void(__thiscall*)(SCNetGame*, NUMBER, SCVector, char, int, int)', sampapi.GetAddress(0xA300)),
        ResetPools = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA4F0)),
        ShutdownForRestart = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xA540)),
        Packet_PlayerSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xA740)),
        Packet_VehicleSync = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xAA10)),
        Packet_ConnectionLost = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xACF0)),
        Packet_ConnectionSucceeded = ffi.cast('void(__thiscall*)(SCNetGame*, Packet*)', sampapi.GetAddress(0xAD80)),
        UpdateNetwork = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xB260)),
        Process = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xB5B0)),
        ProcessGameStuff = ffi.cast('void(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x8B20)),
        GetPlayerPool = ffi.cast('SCPlayerPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1170)),
        GetObjectPool = ffi.cast('SCObjectPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E10)),
        GetActorPool = ffi.cast('SCActorPool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E20)),
        GetState = ffi.cast('int(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E30)),
        LanMode = ffi.cast('BOOL(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x2E40)),
        GetVehiclePool = ffi.cast('SCVehiclePool * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x1180)),
        GetRakClient = ffi.cast('RakClientInterface * (__thiscall*)(SCNetGame*)', sampapi.GetAddress(0xBBC0)),
        GetCounter = ffi.cast('__int64(__thiscall*)(SCNetGame*)', sampapi.GetAddress(0x88E0)),
    }
    mt.set_handler('struct SCNetGame', '__index', SCNetGame_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        RefNetGame = RefNetGame,
        new = CNetGame_new,
        RefLastPlayersUpdateRequest = RefLastPlayersUpdateRequest,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CNetStats'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCNetStats SCNetStats;
    #pragma pack(push, 1)
    struct SCNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCNetStats', 0x18)
    
    local CNetStats_constructor = ffi.cast('void(__thiscall*)(SCNetStats*, IDirect3DDevice9*)', 0x60D40)
    local function CNetStats_new(...)
        local obj = ffi.new('struct SCNetStats[1]')
        CNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCNetStats*)', sampapi.GetAddress(0x60D70)),
    }
    mt.set_handler('struct SCNetStats', '__index', SCNetStats_mt)
    
    local function RefNetStats() return ffi.cast('SCNetStats**', sampapi.GetAddress(0x26EB6C))[0] end
    
    return {
        new = CNetStats_new,
        RefNetStats = RefNetStats,
    }
end

MODULES['v037r5.CObject'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CObject
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCVehicle SCVehicle;
    struct SCVehicle;
    
    enum {
        MAX_MATERIALS = 16,
    };
    
    enum SMaterialType {
        MATERIAL_TYPE_NONE = 0,
        MATERIAL_TYPE_TEXTURE = 1,
        MATERIAL_TYPE_TEXT = 2,
    };
    typedef enum SMaterialType SMaterialType;
    
    enum SMaterialSize {
        MATERIAL_SIZE_32X32 = 10,
        MATERIAL_SIZE_64X32 = 20,
        MATERIAL_SIZE_64X64 = 30,
        MATERIAL_SIZE_128X32 = 40,
        MATERIAL_SIZE_128X64 = 50,
        MATERIAL_SIZE_128X128 = 60,
        MATERIAL_SIZE_256X32 = 70,
        MATERIAL_SIZE_256X64 = 80,
        MATERIAL_SIZE_256X128 = 90,
        MATERIAL_SIZE_256X256 = 100,
        MATERIAL_SIZE_512X64 = 110,
        MATERIAL_SIZE_512X128 = 120,
        MATERIAL_SIZE_512X256 = 130,
        MATERIAL_SIZE_512X512 = 140,
    };
    typedef enum SMaterialSize SMaterialSize;
    
    typedef struct SMaterialText SMaterialText;
    #pragma pack(push, 1)
    struct SMaterialText {
        char m_nMaterialIndex;
        char pad_0[137];
        char m_nMaterialSize;
        char m_szFont[65];
        char m_nFontSize;
        bool m_bBold;
        D3DCOLOR m_fontColor;
        D3DCOLOR m_backgroundColor;
        char m_align;
    };
    #pragma pack(pop)
    
    typedef struct SObjectMaterial SObjectMaterial;
    #pragma pack(push, 1)
    struct SObjectMaterial {
        union {
            struct CSprite2d* m_pSprite[16];
            struct RwTexture* m_pTextBackground[16];
        };
        D3DCOLOR m_color[16];
        char pad_6[68];
        int m_nType[16];
        BOOL m_bTextureWasCreated[16];
        SMaterialText m_textInfo[16];
        char* m_szText[16];
        struct IDirect3DTexture9* m_pBackgroundTexture[16];
        struct IDirect3DTexture9* m_pTexture[16];
    };
    #pragma pack(pop)
    
    typedef struct SCObject SCObject;
    #pragma pack(push, 1)
    struct SCObject : SCEntity {
        char pad_0[6];
        int m_nModel;
        char pad_1;
        bool m_bDontCollideWithCamera;
        float m_fDrawDistance;
        float field_0;
        SCVector m_position;
        float m_fDistanceToCamera;
        bool m_bDrawLast;
        char pad_2[64];
        SCVector m_rotation;
        char pad_3[5];
        ID m_nAttachedToVehicle;
        ID m_nAttachedToObject;
        SCVector m_attachOffset;
        SCVector m_attachRotation;
        bool m_bSyncRotation;
        SCMatrix m_targetMatrix;
        char pad_4[148];
        char m_bMoving;
        float m_fSpeed;
        char pad_5[99];
        SObjectMaterial m_material;
        BOOL m_bHasCustomMaterial;
        char pad_9[13];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SMaterialText', 0xd7)
    shared.validate_size('struct SObjectMaterial', 0xf74)
    shared.validate_size('struct SCObject', 0x119c)
    
    local CObject_constructor = ffi.cast('void(__thiscall*)(SCObject*, int, SCVector, SCVector, float, int, char, char)', 0xA9110)
    local function CObject_new(...)
        local obj = ffi.new('struct SCObject[1]')
        CObject_constructor(obj, ...)
        return obj
    end
    
    local SCObject_mt = {
        -- Add = ...
        -- Remove = ...
        GetDistance = ffi.cast('float(__thiscall*)(SCObject*, const SCMatrix*)', sampapi.GetAddress(0xA7FC0)),
        Stop = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA8030)),
        SetRotation = ffi.cast('void(__thiscall*)(SCObject*, const SCVector*)', sampapi.GetAddress(0xA80A0)),
        SetAttachedToVehicle = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*)', sampapi.GetAddress(0xA8110)),
        SetAttachedToObject = ffi.cast('void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*, char)', sampapi.GetAddress(0xA81A0)),
        AttachToVehicle = ffi.cast('void(__thiscall*)(SCObject*, SCVehicle*)', sampapi.GetAddress(0xA8240)),
        AttachToObject = ffi.cast('void(__thiscall*)(SCObject*, SCObject*)', sampapi.GetAddress(0xA82C0)),
        Rotate = ffi.cast('void(__thiscall*)(SCObject*, SCVector)', sampapi.GetAddress(0xA83C0)),
        AttachedToMovingEntity = ffi.cast('BOOL(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA84C0)),
        SetMaterial = ffi.cast('void(__thiscall*)(SCObject*, int, int, const char*, const char*, D3DCOLOR)', sampapi.GetAddress(0xA8530)),
        SetMaterialText = ffi.cast('void(__thiscall*)(SCObject*, int, const char*, char, const char*, char, bool, D3DCOLOR, D3DCOLOR, char)', sampapi.GetAddress(0xA86B0)),
        GetMaterialSize = ffi.cast('bool(__thiscall*)(SCObject*, int, int*, int*)', sampapi.GetAddress(0xA8C80)),
        Render = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA8F60)),
        Process = ffi.cast('void(__thiscall*)(SCObject*, float)', sampapi.GetAddress(0xA9650)),
        ConstructMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA9EE0)),
        Draw = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA9F90)),
        ShutdownMaterialText = ffi.cast('void(__thiscall*)(SCObject*)', sampapi.GetAddress(0xA8ED0)),
    }
    mt.set_handler('struct SCObject', '__index', SCObject_mt)
    
    return {
        new = CObject_new,
    }
end

MODULES['v037r5.CObjectEdit'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CObjectEdit
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CPoint'
    shared.require 'CRect'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SObjectEditType {
        OBJECT_EDIT_TYPE_NONE = 0,
        OBJECT_EDIT_TYPE_ATTACHEDOBJECT = 2,
        OBJECT_EDIT_TYPE_OBJECT = 1,
    };
    typedef enum SObjectEditType SObjectEditType;
    
    enum SObjectEditMode {
        OBJECT_EDIT_MODE_POSITION = 0,
        OBJECT_EDIT_MODE_ROTATION = 1,
        OBJECT_EDIT_MODE_SCALE = 2,
    };
    typedef enum SObjectEditMode SObjectEditMode;
    
    enum SObjectEditProcessType {
        OBJECT_EDIT_PROCESS_TYPE_XAXIS = 0,
        OBJECT_EDIT_PROCESS_TYPE_YAXIS = 1,
        OBJECT_EDIT_PROCESS_TYPE_ZAXIS = 2,
        OBJECT_EDIT_PROCESS_TYPE_SETPOSITION = 3,
        OBJECT_EDIT_PROCESS_TYPE_SETROTATION = 4,
        OBJECT_EDIT_PROCESS_TYPE_SETSCALE = 5,
        OBJECT_EDIT_PROCESS_TYPE_SAVE = 10,
    };
    typedef enum SObjectEditProcessType SObjectEditProcessType;
    
    typedef struct SCObjectEdit SCObjectEdit;
    #pragma pack(push, 1)
    struct SCObjectEdit {
        SCPoint m_CharMaxSize;
        SCRect m_xAxisButtonRect;
        SCRect m_yAxisButtonRect;
        SCRect m_zAxisButtonRect;
        SCRect m_PositionButtonRect;
        SCRect m_RotationButtonRect;
        SCRect m_ScaleButtonRect;
        SCRect m_SaveButtonRect;
        int m_nEditType;
        int m_nEditMode;
        BOOL m_bEnabled;
        BOOL m_bRenderedThisFrame;
        ID m_nEditObjectId;
        unsigned int m_nAttachedObjectIndex;
        BOOL m_bIsPlayerObject;
        SCVector m_vRotation;
        unsigned int m_nLastSentNotificationTick;
        bool m_bRenderScaleButton;
        bool m_bEditingRightNow;
        bool m_bTopXOfObjectIsOnLeftOfScreen;
        bool m_bTopYOfObjectIsOnLeftOfScreen;
        bool m_bTopZOfObjectIsOnLeftOfScreen;
        SCPoint m_EditStartPos;
        SCPoint m_CursorPosInGame;
        BOOL m_bObjectXSizeYCoordDiffMoreThanX;
        BOOL m_bObjectYSizeYCoordDiffMoreThanX;
        BOOL m_bObjectZSizeYCoordDiffMoreThanX;
        SCMatrix m_entityMatrix;
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXLine* m_pLine;
        struct ID3DXFont* m_pIconFontSmall;
        struct ID3DXFont* m_pIconFontBig;
        int m_nProcessType;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectEdit', 0x117)
    
    local CObjectEdit_constructor = ffi.cast('SCObjectEdit*(__thiscall*)(SCObjectEdit*, IDirect3DDevice9*)', 0x71B60)
    local function CObjectEdit_new(...)
        local obj = ffi.new('struct SCObjectEdit[1]')
        CObjectEdit_constructor(obj, ...)
        return obj
    end
    
    local GetMaxSizeChar = ffi.cast('const char*(__cdecl*)()', sampapi.GetAddress(0x71F90))
    
    local SCObjectEdit_mt = {
        WorldToScreen = ffi.cast('float(__thiscall*)(SCObjectEdit*, SCVector*, float*)', sampapi.GetAddress(0x71C20)),
        RenderAxes = ffi.cast('int(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x71D20)),
        GetRenderChar = ffi.cast('const char*(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x71FA0)),
        TryChangeProcessType = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x720A0)),
        SetEditMode = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditMode)', sampapi.GetAddress(0x721F0)),
        ResetMousePos = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x723C0)),
        EnterEditObject = ffi.cast('void(__thiscall*)(SCObjectEdit*, ID, BOOL)', sampapi.GetAddress(0x72420)),
        SendEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x728B0)),
        SendAttachedEditEndNotification = ffi.cast('void(__thiscall*)(SCObjectEdit*, int)', sampapi.GetAddress(0x72AC0)),
        Disable = ffi.cast('void(__thiscall*)(SCObjectEdit*, BOOL)', sampapi.GetAddress(0x72BC0)),
        RenderControlsForObject = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, SCMatrix*, float)', sampapi.GetAddress(0x72C30)),
        ApplyChanges = ffi.cast('void(__thiscall*)(SCObjectEdit*, SObjectEditProcessType, float)', sampapi.GetAddress(0x73460)),
        ProcessMouseMove = ffi.cast('float(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x73480)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectEdit*, int, int, int)', sampapi.GetAddress(0x73550)),
        Render = ffi.cast('void(__thiscall*)(SCObjectEdit*)', sampapi.GetAddress(0x73780)),
    }
    mt.set_handler('struct SCObjectEdit', '__index', SCObjectEdit_mt)
    
    local function RefObjectEdit() return ffi.cast('SCObjectEdit**', sampapi.GetAddress(0x26EB60))[0] end
    
    return {
        new = CObjectEdit_new,
        GetMaxSizeChar = GetMaxSizeChar,
        RefObjectEdit = RefObjectEdit,
    }
end

MODULES['v037r5.CObjectMaterialText'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CObjectMaterialText
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectMaterialText SCObjectMaterialText;
    #pragma pack(push, 1)
    struct SCObjectMaterialText {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
        struct ID3DXSprite* m_pSprite_0;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectMaterialText', 0xc)
    
    local CObjectMaterialText_constructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*, IDirect3DDevice9*)', 0x70880)
    local CObjectMaterialText_destructor = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', 0x708A0)
    local function CObjectMaterialText_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectMaterialText[1]'), CObjectMaterialText_destructor)
        CObjectMaterialText_constructor(obj, ...)
        return obj
    end
    
    local SCObjectMaterialText_mt = {
        OnResetDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x70860)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCObjectMaterialText*)', sampapi.GetAddress(0x70830)),
        Create = ffi.cast('IDirect3DTexture9 * (__thiscall*)(SCObjectMaterialText*, const char*, const char*, char, int, int, D3DCOLOR, D3DCOLOR, bool, char)', sampapi.GetAddress(0x708B0)),
    }
    mt.set_handler('struct SCObjectMaterialText', '__index', SCObjectMaterialText_mt)
    
    local function RefObjectMaterialTextManager() return ffi.cast('SCObjectMaterialText**', sampapi.GetAddress(0x26EBA4))[0] end
    
    return {
        new = CObjectMaterialText_new,
        RefObjectMaterialTextManager = RefObjectMaterialTextManager,
    }
end

MODULES['v037r5.CObjectPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CObjectPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CObject'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_OBJECTS = 1000,
    };
    
    typedef struct SCObjectPool SCObjectPool;
    #pragma pack(push, 1)
    struct SCObjectPool {
        int m_nLargestId;
        BOOL m_bNotEmpty[1000];
        SCObject* m_pObject[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectPool', 0x1f44)
    
    local CObjectPool_constructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0x12800)
    local CObjectPool_destructor = ffi.cast('void(__thiscall*)(SCObjectPool*)', 0x13160)
    local function CObjectPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCObjectPool[1]'), CObjectPool_destructor)
        CObjectPool_constructor(obj, ...)
        return obj
    end
    
    local SCObjectPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x127A0)),
        GetCount = ffi.cast('int(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12830)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0x12850)),
        Create = ffi.cast('BOOL(__thiscall*)(SCObjectPool*, ID, int, SCVector, SCVector, float)', sampapi.GetAddress(0x128D0)),
        Find = ffi.cast('SCObject * (__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0x129D0)),
        GetId = ffi.cast('int(__thiscall*)(SCObjectPool*, struct CObject*)', sampapi.GetAddress(0x12A10)),
        Process = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12A50)),
        ConstructMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12B10)),
        ShutdownMaterials = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12B50)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12B90)),
        DrawLast = ffi.cast('void(__thiscall*)(SCObjectPool*)', sampapi.GetAddress(0x12BD0)),
        Get = ffi.cast('SCObject * (__thiscall*)(SCObjectPool*, ID)', sampapi.GetAddress(0x2DE0)),
    }
    mt.set_handler('struct SCObjectPool', '__index', SCObjectPool_mt)
    
    return {
        new = CObjectPool_new,
    }
end

MODULES['v037r5.CObjectSelection'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CObjectSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectSelection SCObjectSelection;
    #pragma pack(push, 1)
    struct SCObjectSelection {
        BOOL m_bIsActive;
        ID m_nHoveredObject;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectSelection', 0x6)
    
    local CObjectSelection_constructor = ffi.cast('void(__thiscall*)(SCObjectSelection*)', 0x6DA00)
    local function CObjectSelection_new(...)
        local obj = ffi.new('struct SCObjectSelection[1]')
        CObjectSelection_constructor(obj, ...)
        return obj
    end
    
    local SCObjectSelection_mt = {
        DefineObject = ffi.cast('ID(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6DA10)),
        DrawLabels = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6DA60)),
        Enable = ffi.cast('void(__thiscall*)(SCObjectSelection*, BOOL)', sampapi.GetAddress(0x6DB80)),
        Draw = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6DC00)),
        SendNotification = ffi.cast('void(__thiscall*)(SCObjectSelection*)', sampapi.GetAddress(0x6DCD0)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCObjectSelection*, int, int, int)', sampapi.GetAddress(0x6DE40)),
    }
    mt.set_handler('struct SCObjectSelection', '__index', SCObjectSelection_mt)
    
    local function RefObjectSelection() return ffi.cast('SCObjectSelection**', sampapi.GetAddress(0x26EB64))[0] end
    
    return {
        new = CObjectSelection_new,
        RefObjectSelection = RefObjectSelection,
    }
end

MODULES['v037r5.CPed'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CPed
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    typedef struct SCObject SCObject;
    struct SCObject;
    
    enum {
        MAX_ACCESSORIES = 10,
    };
    
    enum SStuffType {
        STUFF_TYPE_NONE = 0,
        STUFF_TYPE_BEER = 1,
        STUFF_TYPE_DYN_BEER = 2,
        STUFF_TYPE_PINT_GLASS = 3,
        STUFF_TYPE_CIGGI = 4,
    };
    typedef enum SStuffType SStuffType;
    
    typedef struct SAccessory SAccessory;
    #pragma pack(push, 1)
    struct SAccessory {
        int m_nModel;
        int m_nBone;
        SCVector m_offset;
        SCVector m_rotation;
        SCVector m_scale;
        D3DCOLOR m_firstMaterialColor;
        D3DCOLOR m_secondMaterialColor;
    };
    #pragma pack(pop)
    
    typedef struct SCPed SCPed;
    #pragma pack(push, 1)
    struct SCPed : SCEntity {
        BOOL m_bUsingCellphone;
        struct {
            BOOL m_bNotEmpty[10];
            SAccessory m_info[10];
            SCObject* m_pObject[10];
        } m_accessories;
        struct CPed* m_pGamePed;
        unsigned int pad_2a8[2];
        unsigned char m_nPlayerNumber;
        unsigned int pad_2b1[2];
        GTAREF m_parachuteObject;
        GTAREF m_urinatingParticle;
        struct {
            int m_nType;
            GTAREF m_object;
            unsigned int m_nDrunkLevel;
        } m_stuff;
        GTAREF m_arrow;
        unsigned char field_2de;
        BOOL m_bDoesDancing;
        unsigned int m_nDanceStyle;
        unsigned int m_nLastDanceMove;
        unsigned char pad_2de[20];
        BOOL m_bDoesUrinating;
        unsigned char pad[55];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAccessory', 0x34)
    shared.validate_size('struct SCPed', 0x32d)
    
    local CPed_constructor = ffi.cast('void(__thiscall*)(SCPed*)', 0xABA70)
    local function CPed_new(...)
        local obj = ffi.new('struct SCPed[1]')
        CPed_constructor(obj, ...)
        return obj
    end
    
    local SCPed_mt = {
        ResetPointers = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABBB0)),
        SetInitialState = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABBD0)),
        GetAim = ffi.cast('SAim * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xABBF0)),
        SetAim = ffi.cast('void(__thiscall*)(SCPed*, const SAim*)', sampapi.GetAddress(0xABC30)),
        GetCurrentWeapon = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABC50)),
        GetVehicleRef = ffi.cast('GTAREF(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABC90)),
        DeleteArrow = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABCB0)),
        IsOnScreen = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABCE0)),
        SetImmunities = ffi.cast('void(__thiscall*)(SCPed*, BOOL, BOOL, BOOL, BOOL, BOOL)', sampapi.GetAddress(0xABD00)),
        GetHealth = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABD50)),
        SetHealth = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xABD70)),
        GetArmour = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABD90)),
        SetArmour = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xABDB0)),
        GetFlags = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABDD0)),
        SetFlags = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xABDF0)),
        IsDead = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABE10)),
        GetState = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABE40)),
        SetState = ffi.cast('void(__thiscall*)(SCPed*, char)', sampapi.GetAddress(0xABE50)),
        GetRotation = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABE90)),
        ForceRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xABF10)),
        SetRotation = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xABF60)),
        IsPassenger = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xABFC0)),
        GetVehicle = ffi.cast('struct CVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC000)),
        ClearWeapons = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC010)),
        SetArmedWeapon = ffi.cast('void(__thiscall*)(SCPed*, int, bool)', sampapi.GetAddress(0xAC060)),
        RemoveWeaponWhenEnteringVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC140)),
        GetCurrentWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC140)),
        CurrentWeaponHasAmmo = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC160)),
        GetDistanceToEntity = ffi.cast('float(__thiscall*)(SCPed*, const SCEntity*)', sampapi.GetAddress(0xAC1A0)),
        GetVehicleSeatIndex = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC200)),
        PutIntoVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, int)', sampapi.GetAddress(0xAC290)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, BOOL)', sampapi.GetAddress(0xAC410)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAC4E0)),
        WarpFromVehicle = ffi.cast('void(__thiscall*)(SCPed*, SCVector)', sampapi.GetAddress(0xAC570)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCPed*, const SCVector*, float)', sampapi.GetAddress(0xAC750)),
        SetControllable = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xAC790)),
        GetDeathInfo = ffi.cast('char(__thiscall*)(SCPed*, ID*)', sampapi.GetAddress(0xAC850)),
        GetFloor = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xACA10)),
        GetCurrentWeaponInfo = ffi.cast('struct CWeaponInfo * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xACAC0)),
        HandsUp = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACB10)),
        DoesHandsUp = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACB60)),
        HoldObject = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xACBC0)),
        EnableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACD10)),
        DisableJetpack = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACD60)),
        HasJetpack = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACDC0)),
        EnablePassengerDrivebyMode = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xACF90)),
        Extinguish = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD0F0)),
        GetCurrentWeaponAmmo = ffi.cast('unsigned short(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD150)),
        GetWeaponSlot = ffi.cast('struct CWeapon * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD190)),
        SetWalkStyle = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xAD1D0)),
        PerformAnimation = ffi.cast('void(__thiscall*)(SCPed*, const char*, const char*, float, int, int, int, int, int)', sampapi.GetAddress(0xAD230)),
        LinkToInterior = ffi.cast('void(__thiscall*)(SCPed*, char, BOOL)', sampapi.GetAddress(0xAD340)),
        DestroyParachute = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD3E0)),
        OpenParachute = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD4D0)),
        ProcessParachuteEvent = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xAD620)),
        IsOnGround = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD860)),
        ResetDamageEntity = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD880)),
        RemoveWeaponModel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAD8B0)),
        GetAimZ = ffi.cast('float(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD8F0)),
        SetAimZ = ffi.cast('void(__thiscall*)(SCPed*, float)', sampapi.GetAddress(0xAD930)),
        GetContactEntity = ffi.cast('struct CEntity * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD9A0)),
        GetContactVehicle = ffi.cast('struct CVehicle * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD9B0)),
        GetStat = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAD9E0)),
        PerformingCustomAnimation = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADA00)),
        StartDancing = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xADAD0)),
        StopDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADB20)),
        DoesDancing = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADB60)),
        GetAnimationForDance = ffi.cast('const char*(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xADB70)),
        DropStuff = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADC00)),
        GetStuff = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADC90)),
        ApplyStuff = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADCA0)),
        ProcessDrunk = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADDF0)),
        GetDrunkLevel = ffi.cast('int(__thiscall*)(SCPed*)', sampapi.GetAddress(0xADFA0)),
        SetDrunkLevel = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xADFB0)),
        ApplyCommandTask = ffi.cast('void(__thiscall*)(SCPed*, const char*, int, int, int, int, int, int, int, int, int)', sampapi.GetAddress(0xADFD0)),
        DestroyCommandTask = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE020)),
        EnableCellphone = ffi.cast('void(__thiscall*)(SCPed*, BOOL)', sampapi.GetAddress(0xAE070)),
        UsingCellphone = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE0A0)),
        SetFightingStyle = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAE0D0)),
        StartUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE100)),
        StopUrinating = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE1E0)),
        DoesUrinating = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE260)),
        GetLoadedShoppingDataSubsection = ffi.cast('const char*(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAE2E0)),
        LoadShoppingDataSubsection = ffi.cast('void(__thiscall*)(SCPed*, const char*)', sampapi.GetAddress(0xAE300)),
        GetAimedPed = ffi.cast('struct CPed * (__thiscall*)(SCPed*)', sampapi.GetAddress(0xAEF60)),
        SetKeys = ffi.cast('void(__thiscall*)(SCPed*, short, short, short)', sampapi.GetAddress(0xAF340)),
        GetKeys = ffi.cast('short(__thiscall*)(SCPed*, short*, short*)', sampapi.GetAddress(0xAF5D0)),
        CreateArrow = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAF730)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAFF50)),
        Kill = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAFFD0)),
        SetWeaponAmmo = ffi.cast('void(__thiscall*)(SCPed*, unsigned char, unsigned short)', sampapi.GetAddress(0xB0080)),
        ProcessDancing = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xB00B0)),
        GiveStuff = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xB02D0)),
        Destroy = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xB0FA0)),
        SetCameraMode = ffi.cast('void(__thiscall*)(SCPed*, char)', sampapi.GetAddress(0x14340)),
        SetCameraExtZoomAndAspectRatio = ffi.cast('void(__thiscall*)(SCPed*, float, float)', sampapi.GetAddress(0x14360)),
        HasAccessory = ffi.cast('BOOL(__thiscall*)(SCPed*)', sampapi.GetAddress(0xAEE30)),
        DeleteAccessory = ffi.cast('void(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAEE50)),
        GetAccessoryState = ffi.cast('BOOL(__thiscall*)(SCPed*, int)', sampapi.GetAddress(0xAEEB0)),
        DeleteAllAccessories = ffi.cast('void(__thiscall*)(SCPed*)', sampapi.GetAddress(0xB0AB0)),
        AddAccessory = ffi.cast('void(__thiscall*)(SCPed*, int, const SAccessory*)', sampapi.GetAddress(0xB0B10)),
        GetAccessory = ffi.cast('SCObject * (__thiscall*)(SCPed*, int)', sampapi.GetAddress(0x13680)),
        GetCameraMode = ffi.cast('char(__thiscall*)(SCPed*)', sampapi.GetAddress(0x2CD0)),
        GetBonePosition = ffi.cast('void(__thiscall*)(SCPed*, unsigned int, SCVector*)', sampapi.GetAddress(0xAE480)),
    }
    mt.set_handler('struct SCPed', '__index', SCPed_mt)
    
    local AimStuff = {}
    
    return {
        new = CPed_new,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CPickupPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CPickupPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SPickup SPickup;
    #pragma pack(push, 1)
    struct SPickup {
        int m_nModel;
        int m_nType;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SWeaponPickup SWeaponPickup;
    #pragma pack(push, 1)
    struct SWeaponPickup {
        bool m_bExists;
        ID m_nExOwner;
    };
    #pragma pack(pop)
    
    enum {
        MAX_PICKUPS = 4096,
    };
    
    typedef struct SCPickupPool SCPickupPool;
    #pragma pack(push, 1)
    struct SCPickupPool {
        int m_nCount;
        GTAREF m_handle[4096];
        int m_nId[4096];
        long unsigned int m_nTimer[4096];
        SWeaponPickup m_weapon[4096];
        SPickup m_object[4096];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPickup', 0x14)
    shared.validate_size('struct SWeaponPickup', 0x3)
    shared.validate_size('struct SCPickupPool', 0x23004)
    
    local CPickupPool_constructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0x84A0)
    local CPickupPool_destructor = ffi.cast('void(__thiscall*)(SCPickupPool*)', 0x13410)
    local function CPickupPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPickupPool[1]'), CPickupPool_destructor)
        CPickupPool_constructor(obj, ...)
        return obj
    end
    
    local SCPickupPool_mt = {
        Create = ffi.cast('void(__thiscall*)(SCPickupPool*, SPickup*, int)', sampapi.GetAddress(0x12F20)),
        CreateWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, int, SCVector, int, ID)', sampapi.GetAddress(0x13180)),
        Delete = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x13320)),
        DeleteWeapon = ffi.cast('void(__thiscall*)(SCPickupPool*, ID)', sampapi.GetAddress(0x13380)),
        GetIndex = ffi.cast('int(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x133E0)),
        SendNotification = ffi.cast('void(__thiscall*)(SCPickupPool*, int)', sampapi.GetAddress(0x13440)),
        Process = ffi.cast('void(__thiscall*)(SCPickupPool*)', sampapi.GetAddress(0x13520)),
    }
    mt.set_handler('struct SCPickupPool', '__index', SCPickupPool_mt)
    
    return {
        new = CPickupPool_new,
    }
end

MODULES['v037r5.CPlayerInfo'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CPlayerInfo
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.CRemotePlayer'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.Synchronization'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerInfo SCPlayerInfo;
    #pragma pack(push, 1)
    struct SCPlayerInfo {
        int pad_0;
        int m_nScore;
        BOOL m_bIsNPC;
        int m_nPing;
        SCRemotePlayer* m_pPlayer;
        int __aling;
        string m_szNick;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerInfo', 0x30)
    
    local CPlayerInfo_constructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*, const char*, BOOL)', 0x141B0)
    local CPlayerInfo_destructor = ffi.cast('void(__thiscall*)(SCPlayerInfo*)', 0x13F60)
    local function CPlayerInfo_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerInfo[1]'), CPlayerInfo_destructor)
        CPlayerInfo_constructor(obj, ...)
        return obj
    end
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CPlayerInfo_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CPlayerPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CPlayerPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.CLocalPlayer'
    shared.require 'v037r5.CPlayerInfo'
    shared.require 'v037r5.CRemotePlayer'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.Synchronization'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    enum {
        MAX_PLAYERS = 1004,
    };
    
    typedef struct SCPlayerPool SCPlayerPool;
    #pragma pack(push, 1)
    struct SCPlayerPool {
        struct {
            int m_nScore;
            ID m_nId;
            int __align;
            string m_szName;
            int m_nPing;
            SCLocalPlayer* m_pObject;
        } m_localInfo;
        BOOL m_bNotEmpty[1004];
        BOOL m_bPrevCollisionFlag[1004];
        SCPlayerInfo* m_pObject[1004];
        int m_nLargestId;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerPool', 0x2f3e)
    
    local CPlayerPool_constructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x13FD0)
    local CPlayerPool_destructor = ffi.cast('void(__thiscall*)(SCPlayerPool*)', 0x14120)
    local function CPlayerPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerPool[1]'), CPlayerPool_destructor)
        CPlayerPool_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerPool_mt = {
        UpdateLargestId = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13750)),
        Process = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x137C0)),
        Find = ffi.cast('ID(__thiscall*)(SCPlayerPool*, struct CPed*)', sampapi.GetAddress(0x138C0)),
        Deactivate = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13B10)),
        ForceCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13C90)),
        RestoreCollision = ffi.cast('void(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x13D10)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID, int)', sampapi.GetAddress(0x14090)),
        Create = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID, const char*, BOOL)', sampapi.GetAddress(0x14250)),
        GetPlayer = ffi.cast('SCRemotePlayer * (__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10F0)),
        GetLocalPlayerName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0xA4E0)),
        IsDisconnected = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10D0)),
        IsConnected = ffi.cast('BOOL(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x10B0)),
        SetLocalPlayerName = ffi.cast('void(__thiscall*)(SCPlayerPool*, const char*)', sampapi.GetAddress(0xB8A0)),
        SetAt = ffi.cast('void(__thiscall*)(SCPlayerPool*, ID, SCPlayerInfo*)', sampapi.GetAddress(0x13730)),
        GetScore = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6E850)),
        GetPing = ffi.cast('int(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x6E880)),
        GetName = ffi.cast('const char*(__thiscall*)(SCPlayerPool*, ID)', sampapi.GetAddress(0x175C0)),
        GetLocalPlayerPing = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6E8C0)),
        GetLocalPlayerScore = ffi.cast('int(__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x6E8B0)),
        GetCount = ffi.cast('int(__thiscall*)(SCPlayerPool*, BOOL)', sampapi.GetAddress(0x139F0)),
        GetLocalPlayer = ffi.cast('SCLocalPlayer * (__thiscall*)(SCPlayerPool*)', sampapi.GetAddress(0x1A40)),
        FindAccessory = ffi.cast('SCObject * (__thiscall*)(SCPlayerPool*, struct CObject*)', sampapi.GetAddress(0x13B70)),
    }
    mt.set_handler('struct SCPlayerPool', '__index', SCPlayerPool_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CPlayerPool_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CPlayerTags'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CPlayerTags
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerTags SCPlayerTags;
    #pragma pack(push, 1)
    struct SCPlayerTags {
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DStateBlock9* m_pStates;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerTags', 0xc)
    
    local CPlayerTags_constructor = ffi.cast('void(__thiscall*)(SCPlayerTags*, IDirect3DDevice9*)', 0x6CCF0)
    local CPlayerTags_destructor = ffi.cast('void(__thiscall*)(SCPlayerTags*)', 0x6CD20)
    local function CPlayerTags_new(...)
        local obj = ffi.gc(ffi.new('struct SCPlayerTags[1]'), CPlayerTags_destructor)
        CPlayerTags_constructor(obj, ...)
        return obj
    end
    
    local SCPlayerTags_mt = {
        EndHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CD50)),
        BeginLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CD80)),
        EndLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6CD90)),
        DrawLabel = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, const char*, D3DCOLOR, float, bool, int)', sampapi.GetAddress(0x6CDA0)),
        DrawHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*, SCVector*, float, float, float)', sampapi.GetAddress(0x6D0A0)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6D650)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6D680)),
        BeginHealthBar = ffi.cast('void(__thiscall*)(SCPlayerTags*)', sampapi.GetAddress(0x6D6B0)),
    }
    mt.set_handler('struct SCPlayerTags', '__index', SCPlayerTags_mt)
    
    local function RefPlayerTags() return ffi.cast('SCPlayerTags**', sampapi.GetAddress(0x26EB48))[0] end
    
    return {
        new = CPlayerTags_new,
        RefPlayerTags = RefPlayerTags,
    }
end

MODULES['v037r5.CRemotePlayer'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CRemotePlayer
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CPed'
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v037r5.CVehicle'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.ControllerState'
    shared.require 'v037r5.Synchronization'
    shared.require 'v037r5.AimStuff'
    
    shared.ffi.cdef[[
    enum SPlayerState {
        PLAYER_STATE_NONE = 0,
        PLAYER_STATE_ONFOOT = 17,
        PLAYER_STATE_DRIVER = 19,
        PLAYER_STATE_PASSENGER = 18,
        PLAYER_STATE_WASTED = 32,
        PLAYER_STATE_SPAWNED = 33,
    };
    typedef enum SPlayerState SPlayerState;
    
    enum SUpdateType {
        UPDATE_TYPE_NONE = 0,
        UPDATE_TYPE_ONFOOT = 16,
        UPDATE_TYPE_INCAR = 17,
        UPDATE_TYPE_PASSENGER = 18,
    };
    typedef enum SUpdateType SUpdateType;
    
    enum SPlayerStatus {
        PLAYER_STATUS_TIMEOUT = 2,
    };
    typedef enum SPlayerStatus SPlayerStatus;
    
    typedef struct SCRemotePlayer SCRemotePlayer;
    #pragma pack(push, 1)
    struct SCRemotePlayer {
        int field_1;
        BOOL m_bDrawLabels;
        BOOL m_bHasJetpack;
        unsigned char m_nSpecialAction;
        char pad_2[12];
        SIncarData m_incarData;
        STrailerData m_trailerData;
        SAimData m_aimData;
        SPassengerData m_passengerData;
        SOnfootData m_onfootData;
        unsigned char m_nTeam;
        unsigned char m_nState;
        unsigned char m_nSeatId;
        int field_3;
        BOOL m_bPassengerDriveBy;
        char pad_1[76];
        SCVector m_positionDifference;
        struct {
            float real;
            SCVector imag;
        } m_incarTargetRotation;
        SCVector m_onfootTargetPosition;
        SCVector m_onfootTargetSpeed;
        SCVector m_incarTargetPosition;
        SCVector m_incarTargetSpeed;
        float m_fReportedArmour;
        float m_fReportedHealth;
        SAnimation m_animation;
        unsigned char m_nUpdateType;
        TICK m_lastUpdate;
        TICK m_lastTimestamp;
        BOOL m_bPerformingCustomAnimation;
        int m_nStatus;
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
        SCPed* m_pPed;
        SCVehicle* m_pVehicle;
        ID m_nId;
        ID m_nVehicleId;
        BOOL m_bMarkerState;
        struct {
            int x;
            int y;
            int z;
        } m_markerPosition;
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCRemotePlayer', 0x1fd)
    
    local CRemotePlayer_constructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x165E0)
    local CRemotePlayer_destructor = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', 0x16660)
    local function CRemotePlayer_new(...)
        local obj = ffi.gc(ffi.new('struct SCRemotePlayer[1]'), CRemotePlayer_destructor)
        CRemotePlayer_constructor(obj, ...)
        return obj
    end
    
    local SCRemotePlayer_mt = {
        ProcessHead = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x143A0)),
        SetMarkerState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, BOOL)', sampapi.GetAddress(0x14500)),
        SetMarkerPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, int, int, int)', sampapi.GetAddress(0x14540)),
        SurfingOnVehicle = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x145F0)),
        SurfingOnObject = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14620)),
        ProcessSurfing = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14650)),
        OnEnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14800)),
        OnExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x148F0)),
        ProcessSpecialAction = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14950)),
        UpdateOnfootSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14C40)),
        UpdateOnfootRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x14FF0)),
        SetOnfootTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCVector*, SCVector*)', sampapi.GetAddress(0x150D0)),
        UpdateIncarSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15140)),
        UpdateIncarRotation = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15460)),
        SetIncarTargetSpeedAndPosition = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, SCVector*)', sampapi.GetAddress(0x155E0)),
        UpdateTrain = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, float)', sampapi.GetAddress(0x15650)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        ResetData = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x15FA0)),
        GetDistanceToPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*, SCRemotePlayer*)', sampapi.GetAddress(0x160A0)),
        GetDistanceToLocalPlayer = ffi.cast('float(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16120)),
        SetColor = ffi.cast('void(__thiscall*)(SCRemotePlayer*, D3DCOLOR)', sampapi.GetAddress(0x16150)),
        GetColorAsRGBA = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16170)),
        GetColorAsARGB = ffi.cast('D3DCOLOR(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16180)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*, ID, BOOL)', sampapi.GetAddress(0x161A0)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16230)),
        ChangeState = ffi.cast('void(__thiscall*)(SCRemotePlayer*, char, char)', sampapi.GetAddress(0x16270)),
        GetStatus = ffi.cast('int(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x16330)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Process = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x166B0)),
        Spawn = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*, int, int, int, SCVector*, float, D3DCOLOR, char)', sampapi.GetAddress(0x17130)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Update = ffi.cast('void(__thiscall*)(SCRemotePlayer*, SAimData*)', sampapi.GetAddress(0x15760)),
        Remove = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x17530)),
        Kill = ffi.cast('void(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x17570)),
        Chat = ffi.cast('void(__thiscall*)(SCRemotePlayer*, const char*)', sampapi.GetAddress(0x17610)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCRemotePlayer*)', sampapi.GetAddress(0x1080)),
    }
    mt.set_handler('struct SCRemotePlayer', '__index', SCRemotePlayer_mt)
    
    local Synchronization = {}
    
    local AimStuff = {}
    
    return {
        new = CRemotePlayer_new,
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v037r5.CScoreboard'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CScoreboard
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    typedef struct SCScoreboard SCScoreboard;
    #pragma pack(push, 1)
    struct SCScoreboard {
        BOOL m_bIsEnabled;
        int m_nPlayerCount;
        float m_position[2];
        float m_fScalar;
        float m_size[2];
        float pad_[5];
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        int m_nCurrentOffset;
        BOOL m_bIsSorted;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCScoreboard', 0x44)
    
    local CScoreboard_constructor = ffi.cast('void(__thiscall*)(SCScoreboard*, IDirect3DDevice9*)', 0x6EA30)
    local function CScoreboard_new(...)
        local obj = ffi.new('struct SCScoreboard[1]')
        CScoreboard_constructor(obj, ...)
        return obj
    end
    
    local SCScoreboard_mt = {
        Recalc = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6E930)),
        GetRect = ffi.cast('void(__thiscall*)(SCScoreboard*, SCRect*)', sampapi.GetAddress(0x6E990)),
        Close = ffi.cast('void(__thiscall*)(SCScoreboard*, bool)', sampapi.GetAddress(0x6E9E0)),
        ResetDialogControls = ffi.cast('void(__thiscall*)(SCScoreboard*, CDXUTDialog*)', sampapi.GetAddress(0x6EAB0)),
        SendNotification = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6EC10)),
        UpdateList = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6ED30)),
        Draw = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6F0B0)),
        Enable = ffi.cast('void(__thiscall*)(SCScoreboard*)', sampapi.GetAddress(0x6F3D0)),
    }
    mt.set_handler('struct SCScoreboard', '__index', SCScoreboard_mt)
    
    local function RefScoreboard() return ffi.cast('SCScoreboard**', sampapi.GetAddress(0x26EB4C))[0] end
    
    return {
        new = CScoreboard_new,
        RefScoreboard = RefScoreboard,
    }
end

MODULES['v037r5.CSpawnScreen'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CSpawnScreen
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v037r5.CFont'
    shared.require 'v037r5.CFonts'
    
    shared.ffi.cdef[[
    typedef struct SCSpawnScreen SCSpawnScreen;
    #pragma pack(push, 1)
    struct SCSpawnScreen {
        BOOL m_bEnabled;
        char* m_szSpawnText;
        SCFonts* m_pFont;
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DStateBlock9* m_pStateBlockSaved;
        struct IDirect3DStateBlock9* m_pStateBlockDraw;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSpawnScreen', 0x20)
    
    local function RefSpawnScreen() return ffi.cast('SCSpawnScreen**', sampapi.GetAddress(0x26EB90))[0] end
    local CSpawnScreen_constructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*, IDirect3DDevice9*)', 0x70EF0)
    local CSpawnScreen_destructor = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', 0x70F30)
    local function CSpawnScreen_new(...)
        local obj = ffi.gc(ffi.new('struct SCSpawnScreen[1]'), CSpawnScreen_destructor)
        CSpawnScreen_constructor(obj, ...)
        return obj
    end
    
    local SCSpawnScreen_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCSpawnScreen*, const char*)', sampapi.GetAddress(0x70B90)),
        OnResetDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x70BF0)),
        OnLostDevice = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x70EA0)),
        Draw = ffi.cast('void(__thiscall*)(SCSpawnScreen*)', sampapi.GetAddress(0x70F90)),
    }
    mt.set_handler('struct SCSpawnScreen', '__index', SCSpawnScreen_mt)
    
    return {
        RefSpawnScreen = RefSpawnScreen,
        new = CSpawnScreen_new,
    }
end

MODULES['v037r5.CSrvNetStats'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CSrvNetStats
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCSrvNetStats SCSrvNetStats;
    #pragma pack(push, 1)
    struct SCSrvNetStats {
        long unsigned int m_dwLastTotalBytesSent;
        long unsigned int m_dwLastTotalBytesRecv;
        long unsigned int m_dwLastUpdateTick;
        long unsigned int m_dwBPSUpload;
        long unsigned int m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSrvNetStats', 0x18)
    
    local CSrvNetStats_constructor = ffi.cast('void(__thiscall*)(SCSrvNetStats*, IDirect3DDevice9*)', 0x71220)
    local function CSrvNetStats_new(...)
        local obj = ffi.new('struct SCSrvNetStats[1]')
        CSrvNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCSrvNetStats_mt = {
        Draw = ffi.cast('void(__thiscall*)(SCSrvNetStats*)', sampapi.GetAddress(0x71260)),
    }
    mt.set_handler('struct SCSrvNetStats', '__index', SCSrvNetStats_mt)
    
    local function RefServerNetStatistics() return ffi.cast('SCSrvNetStats**', sampapi.GetAddress(0x26EB70))[0] end
    
    return {
        new = CSrvNetStats_new,
        RefServerNetStatistics = RefServerNetStatistics,
    }
end

MODULES['v037r5.CTextDraw'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CTextDraw
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STransmit STransmit;
    #pragma pack(push, 1)
    struct STransmit {
        union {
            struct {
                unsigned char m_bBox : 1;
                unsigned char m_bLeft : 1;
                unsigned char m_bRight : 1;
                unsigned char m_bCenter : 1;
                unsigned char m_bProportional : 1;
            };
            unsigned char m_nFlags;
        };
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        float m_fBoxWidth;
        float m_fBoxHeight;
        D3DCOLOR m_boxColor;
        unsigned char m_nShadow;
        bool m_bOutline;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nStyle;
        unsigned char is_selectable;
        float m_fX;
        float m_fY;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
    };
    #pragma pack(pop)
    
    typedef struct SData SData;
    #pragma pack(push, 1)
    struct SData {
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        unsigned char unknown;
        unsigned char m_bCenter;
        unsigned char m_bBox;
        float m_fBoxSizeX;
        float m_fBoxSizeY;
        D3DCOLOR m_boxColor;
        unsigned char m_nProportional;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nShadow;
        unsigned char m_nOutline;
        unsigned char m_bLeft;
        unsigned char m_bRight;
        int m_nStyle;
        float m_fX;
        float m_fY;
        unsigned char pad_[8];
        long unsigned int field_99B;
        long unsigned int field_99F;
        long unsigned int m_nIndex;
        unsigned char is_selectable;
        short unsigned int m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        short unsigned int m_aColor[2];
        unsigned char field_9BE;
        unsigned char drawn_this_frame;
        unsigned char text_contains_keys;
        long unsigned int computed_left;
        long unsigned int computed_top;
        long unsigned int computed_right;
        long unsigned int computed_bottom;
        unsigned char is_selected;
        long unsigned int color_if_selected;
    };
    #pragma pack(pop)
    
    typedef struct SCTextDraw SCTextDraw;
    #pragma pack(push, 1)
    struct SCTextDraw {
        char m_szText[801];
        char m_szString[1602];
        SData m_data;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STransmit', 0x3f)
    shared.validate_size('struct SData', 0x73)
    shared.validate_size('struct SCTextDraw', 0x9d6)
    
    local CTextDraw_constructor = ffi.cast('void(__thiscall*)(SCTextDraw*, STransmit*, const char*)', 0xB36E0)
    local CTextDraw_destructor = ffi.cast('void(__thiscall*)(SCTextDraw*)', 0xB2F50)
    local function CTextDraw_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDraw[1]'), CTextDraw_destructor)
        CTextDraw_constructor(obj, ...)
        return obj
    end
    
    local SCTextDraw_mt = {
        SetText = ffi.cast('void(__thiscall*)(SCTextDraw*, const char*)', sampapi.GetAddress(0xB36E0)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDraw*)', sampapi.GetAddress(0xB3480)),
    }
    mt.set_handler('struct SCTextDraw', '__index', SCTextDraw_mt)
    
    return {
        new = CTextDraw_new,
    }
end

MODULES['v037r5.CTextDrawPool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CTextDrawPool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CTextDraw'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_TEXTDRAWS = 2048,
        MAX_LOCAL_TEXTDRAWS = 256,
    };
    
    typedef struct SCTextDrawPool SCTextDrawPool;
    #pragma pack(push, 1)
    struct SCTextDrawPool {
        BOOL m_bNotEmpty[2304];
        SCTextDraw* m_pObject[2304];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawPool', 0x4800)
    
    local CTextDrawPool_constructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1E7A0)
    local CTextDrawPool_destructor = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', 0x1E8D0)
    local function CTextDrawPool_new(...)
        local obj = ffi.gc(ffi.new('struct SCTextDrawPool[1]'), CTextDrawPool_destructor)
        CTextDrawPool_constructor(obj, ...)
        return obj
    end
    
    local SCTextDrawPool_mt = {
        Delete = ffi.cast('void(__thiscall*)(SCTextDrawPool*, ID)', sampapi.GetAddress(0x1E7F0)),
        Draw = ffi.cast('void(__thiscall*)(SCTextDrawPool*)', sampapi.GetAddress(0x1E830)),
        Create = ffi.cast('SCTextDraw * (__thiscall*)(SCTextDrawPool*, int, STransmit*, const char*)', sampapi.GetAddress(0x1E910)),
    }
    mt.set_handler('struct SCTextDrawPool', '__index', SCTextDrawPool_mt)
    
    return {
        new = CTextDrawPool_new,
    }
end

MODULES['v037r5.CTextDrawSelection'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CTextDrawSelection
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCTextDrawSelection SCTextDrawSelection;
    #pragma pack(push, 1)
    struct SCTextDrawSelection {
        BOOL m_bIsActive;
        D3DCOLOR m_hoveredColor;
        ID m_nHoveredId;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawSelection', 0xa)
    
    local SCTextDrawSelection_mt = {
        ResetTextDraws = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x712B0)),
        RawProcess = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x71310)),
        Process = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x71410)),
        Enable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*, D3DCOLOR)', sampapi.GetAddress(0x71440)),
        SendNotification = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x71480)),
        Disable = ffi.cast('void(__thiscall*)(SCTextDrawSelection*)', sampapi.GetAddress(0x71520)),
        MsgProc = ffi.cast('BOOL(__thiscall*)(SCTextDrawSelection*, int, int, int)', sampapi.GetAddress(0x71570)),
    }
    mt.set_handler('struct SCTextDrawSelection', '__index', SCTextDrawSelection_mt)
    
    local function RefTextDrawSelection() return ffi.cast('SCTextDrawSelection**', sampapi.GetAddress(0x26EB68))[0] end
    
    return {
        RefTextDrawSelection = RefTextDrawSelection,
    }
end

MODULES['v037r5.CVehicle'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CVehicle
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_LICENSE_PLATE_TEXT = 32,
    };
    
    typedef struct SCVehicle SCVehicle;
    #pragma pack(push, 1)
    struct SCVehicle : SCEntity {
        SCVehicle* m_pTrailer;
        struct CVehicle* m_pGameVehicle;
        BOOL m_bEngineOn;
        BOOL m_bIsLightsOn;
        BOOL m_bIsInvulnerable;
        int pad_5c;
        BOOL m_bIsLocked;
        bool m_bIsObjective;
        BOOL m_bObjectiveBlipCreated;
        TICK m_timeSinceLastDriven;
        BOOL m_bHasBeenDriven;
        int pad_71;
        BOOL m_bEngineState;
        unsigned char m_nPrimaryColor;
        unsigned char m_nSecondaryColor;
        BOOL m_bNeedsToUpdateColor;
        BOOL m_bUnoccupiedSync;
        BOOL m_bRemoteUnocSync;
        BOOL m_bKeepModelLoaded;
        BOOL m_bHasSiren;
        struct IDirect3DTexture9* m_pLicensePlate;
        char m_szLicensePlateText[33];
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCVehicle', 0xb8)
    
    local CVehicle_constructor = ffi.cast('void(__thiscall*)(SCVehicle*, int, SCVector, float, BOOL, BOOL)', 0xB83D0)
    local function CVehicle_new(...)
        local obj = ffi.new('struct SCVehicle[1]')
        CVehicle_constructor(obj, ...)
        return obj
    end
    
    local SCVehicle_mt = {
        -- Add = ...
        -- Remove = ...
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB7090)),
        ResetPointers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB70C0)),
        HasDriver = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB70E0)),
        IsOccupied = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7130)),
        SetInvulnerable = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB7190)),
        SetLocked = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB7230)),
        GetHealth = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB72A0)),
        SetHealth = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB72C0)),
        SetColor = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER, NUMBER)', sampapi.GetAddress(0xB72E0)),
        UpdateColor = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7330)),
        GetSubtype = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7390)),
        IsSunk = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB73B0)),
        IsWrecked = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB73D0)),
        DriverIsPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB73F0)),
        HasPlayerPed = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7420)),
        IsTrainPart = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7460)),
        HasTurret = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB74A0)),
        EnableSiren = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB7540)),
        SirenEnabled = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7560)),
        SetLandingGearState = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB75A0)),
        GetLandingGearState = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7630)),
        SetHydraThrusters = ffi.cast('void(__thiscall*)(SCVehicle*, int)', sampapi.GetAddress(0xB76A0)),
        GetHydraThrusters = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB76C0)),
        ProcessMarkers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB76E0)),
        Lock = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB7840)),
        UpdateLastDrivenTime = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7870)),
        GetTrainSpeed = ffi.cast('float(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB78E0)),
        SetTrainSpeed = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB7900)),
        SetTires = ffi.cast('void(__thiscall*)(SCVehicle*, char)', sampapi.GetAddress(0xB7940)),
        GetTires = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7A30)),
        UpdateDamage = ffi.cast('void(__thiscall*)(SCVehicle*, int, int, char)', sampapi.GetAddress(0xB7AC0)),
        GetPanelsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7B80)),
        GetDoorsDamage = ffi.cast('int(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7BB0)),
        GetLightsDamage = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7BE0)),
        AttachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7C10)),
        DetachTrailer = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7C30)),
        SetTrailer = ffi.cast('void(__thiscall*)(SCVehicle*, SCVehicle*)', sampapi.GetAddress(0xB7C80)),
        GetTrailer = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7C90)),
        GetTractor = ffi.cast('SCVehicle * (__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7CF0)),
        IsTrailer = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7D70)),
        IsTowtruck = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7DD0)),
        IsRC = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7E00)),
        EnableLights = ffi.cast('void(__thiscall*)(SCVehicle*, bool)', sampapi.GetAddress(0xB7E50)),
        RemovePassengers = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB7EE0)),
        AddComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB7FC0)),
        RemoveComponent = ffi.cast('BOOL(__thiscall*)(SCVehicle*, unsigned short)', sampapi.GetAddress(0xB80B0)),
        SetPaintjob = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB80F0)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB8140)),
        SetLicensePlateText = ffi.cast('void(__thiscall*)(SCVehicle*, const char*)', sampapi.GetAddress(0xB8150)),
        SetRotation = ffi.cast('void(__thiscall*)(SCVehicle*, float)', sampapi.GetAddress(0xB8170)),
        ConstructLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB81A0)),
        ShutdownLicensePlate = ffi.cast('void(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB81F0)),
        HasSiren = ffi.cast('BOOL(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB8330)),
        GetMaxPassengers = ffi.cast('char(__thiscall*)(SCVehicle*)', sampapi.GetAddress(0xB8340)),
        SetWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB8370)),
        ClearWindowOpenFlag = ffi.cast('void(__thiscall*)(SCVehicle*, NUMBER)', sampapi.GetAddress(0xB83A0)),
        EnableEngine = ffi.cast('void(__thiscall*)(SCVehicle*, BOOL)', sampapi.GetAddress(0xB8A70)),
    }
    mt.set_handler('struct SCVehicle', '__index', SCVehicle_mt)
    
    return {
        new = CVehicle_new,
    }
end

MODULES['v037r5.CVehiclePool'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.CVehiclePool
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v037r5.CEntity'
    shared.require 'v037r5.CVehicle'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_VEHICLES = 2000,
        WAITING_LIST_SIZE = 100,
    };
    
    typedef struct SVehicleInfo SVehicleInfo;
    #pragma pack(push, 1)
    struct SVehicleInfo {
        ID m_nId;
        int m_nType;
        SCVector m_position;
        float m_fRotation;
        NUMBER m_nPrimaryColor;
        NUMBER m_nSecondaryColor;
        float m_fHealth;
        char m_nInterior;
        int m_nDoorDamageStatus;
        int m_nPanelDamageStatus;
        char m_nLightDamageStatus;
        bool m_bDoorsLocked;
        bool m_bHasSiren;
    };
    #pragma pack(pop)
    
    typedef struct SCVehiclePool SCVehiclePool;
    #pragma pack(push, 1)
    struct SCVehiclePool {
        int m_nCount;
        struct {
            SVehicleInfo m_entry[100];
            BOOL m_bNotEmpty[100];
        } m_waitingList;
        SCVehicle* m_pObject[2000];
        BOOL m_bNotEmpty[2000];
        struct CVehicle* m_pGameObject[2000];
        unsigned int pad_6ef4[2000];
        ID m_nLastUndrivenId[2000];
        TICK m_lastUndrivenProcessTick[2000];
        BOOL m_bIsActive[2000];
        BOOL m_bIsDestroyed[2000];
        TICK m_tickWhenDestroyed[2000];
        SCVector m_spawnedAt[2000];
        BOOL m_bNeedsToInitializeLicensePlates;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SVehicleInfo', 0x28)
    shared.validate_size('struct SCVehiclePool', 0x17898)
    
    local CVehiclePool_constructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1EA10)
    local CVehiclePool_destructor = ffi.cast('void(__thiscall*)(SCVehiclePool*)', 0x1F060)
    local function CVehiclePool_new(...)
        local obj = ffi.gc(ffi.new('struct SCVehiclePool[1]'), CVehiclePool_destructor)
        CVehiclePool_constructor(obj, ...)
        return obj
    end
    
    local SCVehiclePool_mt = {
        UpdateCount = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E9B0)),
        Delete = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1EA80)),
        ChangeInterior = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, int)', sampapi.GetAddress(0x1EB00)),
        SetParams = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID, bool, bool)', sampapi.GetAddress(0x1EB30)),
        Find = ffi.cast('ID(__thiscall*)(SCVehiclePool*, struct CVehicle*)', sampapi.GetAddress(0x1EB90)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1EBC0)),
        GetRef = ffi.cast('GTAREF(__thiscall*)(SCVehiclePool*, int)', sampapi.GetAddress(0x1EBC0)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EC00)),
        GetNearest = ffi.cast('ID(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EC00)),
        AddToWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*, const SVehicleInfo*)', sampapi.GetAddress(0x1ED10)),
        ConstructLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1ED70)),
        ShutdownLicensePlates = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EDE0)),
        Create = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, SVehicleInfo*)', sampapi.GetAddress(0x1F080)),
        SendDestroyNotification = ffi.cast('void(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1F230)),
        ProcessWaitingList = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1F300)),
        Process = ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1F3C0)),
        Get = ffi.cast('SCVehicle * (__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1120)),
        DoesExist = ffi.cast('BOOL(__thiscall*)(SCVehiclePool*, ID)', sampapi.GetAddress(0x1150)),
    }
    mt.set_handler('struct SCVehiclePool', '__index', SCVehiclePool_mt)
    
    return {
        new = CVehiclePool_new,
    }
end

MODULES['v037r5.Commands'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Commands
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local Default = ffi.cast('CMDPROC', sampapi.GetAddress(0x684E0))
    local TestDeathWindow = ffi.cast('CMDPROC', sampapi.GetAddress(0x68500))
    local ToggleCameraTargetLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x685E0))
    local SetChatPageSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x685F0))
    local SetChatFontSize = ffi.cast('CMDPROC', sampapi.GetAddress(0x68670))
    local DrawNameTagStatus = ffi.cast('CMDPROC', sampapi.GetAddress(0x68720))
    local DrawChatTimestamps = ffi.cast('CMDPROC', sampapi.GetAddress(0x68730))
    local ToggleAudioStreamMessages = ffi.cast('CMDPROC', sampapi.GetAddress(0x68790))
    local ToggleURLMessages = ffi.cast('CMDPROC', sampapi.GetAddress(0x68800))
    local ToggleHUDScaleFix = ffi.cast('CMDPROC', sampapi.GetAddress(0x68870))
    local PrintMemory = ffi.cast('CMDPROC', sampapi.GetAddress(0x688B0))
    local SetFrameLimiter = ffi.cast('CMDPROC', sampapi.GetAddress(0x688D0))
    local ToggleHeadMoves = ffi.cast('CMDPROC', sampapi.GetAddress(0x68960))
    local Quit = ffi.cast('CMDPROC', sampapi.GetAddress(0x689E0))
    local CmpStat = ffi.cast('CMDPROC', sampapi.GetAddress(0x689F0))
    local SavePosition = ffi.cast('CMDPROC', sampapi.GetAddress(0x68A00))
    local SavePositionOnly = ffi.cast('CMDPROC', sampapi.GetAddress(0x68B80))
    local PrintCurrentInterior = ffi.cast('CMDPROC', sampapi.GetAddress(0x68FD0))
    local ToggleObjectsLight = ffi.cast('CMDPROC', sampapi.GetAddress(0x69000))
    local ToggleDebugLabels = ffi.cast('CMDPROC', sampapi.GetAddress(0x69020))
    local SendRconCommand = ffi.cast('CMDPROC', sampapi.GetAddress(0x69030))
    local Debug = {}
    
    Debug.SetPlayerSkin = ffi.cast('CMDPROC', sampapi.GetAddress(0x68D00))
    Debug.CreateVehicle = ffi.cast('CMDPROC', sampapi.GetAddress(0x68D70))
    Debug.EnableVehicleSelection = ffi.cast('CMDPROC', sampapi.GetAddress(0x68EB0))
    Debug.SetWorldWeather = ffi.cast('CMDPROC', sampapi.GetAddress(0x68ED0))
    Debug.SetWorldTime = ffi.cast('CMDPROC', sampapi.GetAddress(0x68F20))
    local Setup = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x69110))
    
    return {
        Default = Default,
        TestDeathWindow = TestDeathWindow,
        ToggleCameraTargetLabels = ToggleCameraTargetLabels,
        SetChatPageSize = SetChatPageSize,
        SetChatFontSize = SetChatFontSize,
        DrawNameTagStatus = DrawNameTagStatus,
        DrawChatTimestamps = DrawChatTimestamps,
        ToggleAudioStreamMessages = ToggleAudioStreamMessages,
        ToggleURLMessages = ToggleURLMessages,
        ToggleHUDScaleFix = ToggleHUDScaleFix,
        PrintMemory = PrintMemory,
        SetFrameLimiter = SetFrameLimiter,
        ToggleHeadMoves = ToggleHeadMoves,
        Quit = Quit,
        CmpStat = CmpStat,
        SavePosition = SavePosition,
        SavePositionOnly = SavePositionOnly,
        PrintCurrentInterior = PrintCurrentInterior,
        ToggleObjectsLight = ToggleObjectsLight,
        ToggleDebugLabels = ToggleDebugLabels,
        SendRconCommand = SendRconCommand,
        Debug = Debug,
        Setup = Setup,
    }
end

MODULES['v037r5.ControllerState'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.ControllerState
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SControllerState SControllerState;
    #pragma pack(push, 1)
    struct SControllerState {
        short int m_sLeftStickX;
        short int m_sLeftStickY;
        union {
            struct {
                unsigned char m_bLeftShoulder1 : 1;
                unsigned char m_bShockButtonL : 1;
                unsigned char m_bButtonCircle : 1;
                unsigned char m_bButtonCross : 1;
                unsigned char m_bButtonTriangle : 1;
                unsigned char m_bButtonSquare : 1;
                unsigned char m_bRightShoulder2 : 1;
                unsigned char m_bRightShoulder1 : 1;
                unsigned char m_bLeftShoulder2 : 1;
                unsigned char m_bShockButtonR : 1;
                unsigned char m_bPedWalk : 1;
                unsigned char m_bRightStickDown : 1;
                unsigned char m_bRightStickUp : 1;
                unsigned char m_bRightStickRight : 1;
                unsigned char m_bRightStickLeft : 1;
            };
            short int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SControllerState', 0x6)
    
end

MODULES['v037r5.DebugScript'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.DebugScript
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCObjectPool SCObjectPool;
    struct SCObjectPool;
    
    enum {
        LINE_BUFFER_LENGTH = 256,
    };
    ]]
    
    local function RefPrivateObjectPool() return ffi.cast('SCObjectPool**', sampapi.GetAddress(0x14FFAC))[0] end
    local function RefObjectCount() return ffi.cast('unsigned short*', sampapi.GetAddress(0x14FFB0))[0] end
    local function RefNewCameraPos() return ffi.cast('SCVector*', sampapi.GetAddress(0x14FFA0))[0] end
    local Initialize = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E9B0))
    local ProcessLine = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E8A0))
    local GetCommandParams = ffi.cast('char*(__cdecl*)(char*)', sampapi.GetAddress(0x9E4B0))
    local CreateVehicle = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E610))
    local CreateObject = ffi.cast('void(__cdecl*)(const char*)', sampapi.GetAddress(0x9E500))
    
    return {
        RefPrivateObjectPool = RefPrivateObjectPool,
        RefObjectCount = RefObjectCount,
        RefNewCameraPos = RefNewCameraPos,
        Initialize = Initialize,
        ProcessLine = ProcessLine,
        GetCommandParams = GetCommandParams,
        CreateVehicle = CreateVehicle,
        CreateObject = CreateObject,
    }
end

MODULES['v037r5.Exception'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Exception
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_EXCEPTIONS = 9,
    };
    ]]
    
    local function RefCount() return ffi.cast('int*', sampapi.GetAddress(0x125A58))[0] end
    local function RefContextRecord() return ffi.cast('void**', sampapi.GetAddress(0x121A50))[0] end
    local function ArrayCrashDialogText() return ffi.cast('char* ', sampapi.GetAddress(0x121A58)) end
    local Print = ffi.cast('BOOL(__stdcall*)(int, void*, const char*)', sampapi.GetAddress(0x609B0))
    local SendCrashReport = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x607A0))
    local CrashDialogProc = ffi.cast('BOOL(__stdcall*)(void*, unsigned int, unsigned int, long)', sampapi.GetAddress(0x60870))
    local ConstructCrashDialogText = ffi.cast('void(__cdecl*)(BOOL)', sampapi.GetAddress(0x605B0))
    local Handler = ffi.cast('long(__stdcall*)(void*)', sampapi.GetAddress(0x60970))
    
    return {
        RefCount = RefCount,
        RefContextRecord = RefContextRecord,
        ArrayCrashDialogText = ArrayCrashDialogText,
        Print = Print,
        SendCrashReport = SendCrashReport,
        CrashDialogProc = CrashDialogProc,
        ConstructCrashDialogText = ConstructCrashDialogText,
        Handler = Handler,
    }
end

MODULES['v037r5.GUI'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.GUI
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefResourceMgr() return ffi.cast('CDXUTDialogResourceManager**', sampapi.GetAddress(0x26EC20))[0] end
    local function RefGameUi() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26EC24))[0] end
    local function RefScoreboard() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26EC28))[0] end
    local function RefDialog() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26EC30))[0] end
    local function RefClassSelection() return ffi.cast('CDXUTDialog**', sampapi.GetAddress(0x26EC2C))[0] end
    local function RefCursor() return ffi.cast('IDirect3DSurface9**', sampapi.GetAddress(0x26EC3C))[0] end
    local function RefDevice() return ffi.cast('IDirect3DDevice9**', sampapi.GetAddress(0x26EB40))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC5620))
    local OnLostDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC3F50))
    local OnResetDevice = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC41B0))
    local GameUIEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5530))
    local ScoreboardEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC5570))
    local DialogEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC54A0))
    local ClassSelectionEventHandler = ffi.cast('void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)', sampapi.GetAddress(0xC55A0))
    
    return {
        RefResourceMgr = RefResourceMgr,
        RefGameUi = RefGameUi,
        RefScoreboard = RefScoreboard,
        RefDialog = RefDialog,
        RefClassSelection = RefClassSelection,
        RefCursor = RefCursor,
        RefDevice = RefDevice,
        Initialize = Initialize,
        OnLostDevice = OnLostDevice,
        OnResetDevice = OnResetDevice,
        GameUIEventHandler = GameUIEventHandler,
        ScoreboardEventHandler = ScoreboardEventHandler,
        DialogEventHandler = DialogEventHandler,
        ClassSelectionEventHandler = ClassSelectionEventHandler,
    }
end

MODULES['v037r5.InputHandler'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.InputHandler
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ANTICHEAT_DETECT_COUNT = 10,
    };
    ]]
    
    local SwitchWindowedMode = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0x61310))
    local function RefPrevWindowProc() return ffi.cast('void**', sampapi.GetAddress(0x12DE60))[0] end
    local function RefAntiCheatDetectCount() return ffi.cast('unsigned int*', sampapi.GetAddress(0x26EBD0))[0] end
    local WindowProc = ffi.cast('int(__stdcall*)(unsigned int, unsigned int, long)', sampapi.GetAddress(0x61650))
    local KeyPressHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x61360))
    local CharInputHandler = ffi.cast('BOOL(__cdecl*)(unsigned int)', sampapi.GetAddress(0x61590))
    local Initialize = ffi.cast('BOOL(__cdecl*)()', sampapi.GetAddress(0x61EC0))
    
    return {
        SwitchWindowedMode = SwitchWindowedMode,
        RefPrevWindowProc = RefPrevWindowProc,
        RefAntiCheatDetectCount = RefAntiCheatDetectCount,
        WindowProc = WindowProc,
        KeyPressHandler = KeyPressHandler,
        CharInputHandler = CharInputHandler,
        Initialize = Initialize,
    }
end

MODULES['v037r5.KeyStuff'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.KeyStuff
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local function RefLocalPlayerKeys() return ffi.cast('struct CPad*', sampapi.GetAddress(0x1527C8))[0] end
    local function ArrayPlayerKeys() return ffi.cast('struct CPad* ', sampapi.GetAddress(0x152900)) end
    local function RefInternalKeys() return ffi.cast('struct CPad**', sampapi.GetAddress(0x114AE8))[0] end
    local function RefDriveByLeft() return ffi.cast('bool**', sampapi.GetAddress(0x114AEC))[0] end
    local function RefDriveByRight() return ffi.cast('bool**', sampapi.GetAddress(0x114AF0))[0] end
    local function RefSavedDriveByLeft() return ffi.cast('bool*', sampapi.GetAddress(0x1625A8))[0] end
    local function RefSavedDriveByRight() return ffi.cast('bool*', sampapi.GetAddress(0x1625A9))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA72A0))
    local UpdateKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA72C0))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA7300))
    local SetKeys = ffi.cast('void(__cdecl*)(int, const struct CPad*)', sampapi.GetAddress(0xA7340))
    local ApplyKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA7300))
    local GetInternalKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA73B0))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA73C0))
    local GetKeys = ffi.cast('struct CPad * (__cdecl*)()', sampapi.GetAddress(0xA73C0))
    local ResetKeys = ffi.cast('void(__cdecl*)(int)', sampapi.GetAddress(0xA73E0))
    local ResetInternalKeys = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xA7400))
    
    return {
        RefLocalPlayerKeys = RefLocalPlayerKeys,
        ArrayPlayerKeys = ArrayPlayerKeys,
        RefInternalKeys = RefInternalKeys,
        RefDriveByLeft = RefDriveByLeft,
        RefDriveByRight = RefDriveByRight,
        RefSavedDriveByLeft = RefSavedDriveByLeft,
        RefSavedDriveByRight = RefSavedDriveByRight,
        Initialize = Initialize,
        UpdateKeys = UpdateKeys,
        ApplyKeys = ApplyKeys,
        SetKeys = SetKeys,
        ApplyKeys = ApplyKeys,
        GetInternalKeys = GetInternalKeys,
        GetKeys = GetKeys,
        GetKeys = GetKeys,
        ResetKeys = ResetKeys,
        ResetInternalKeys = ResetInternalKeys,
    }
end

MODULES['v037r5.RPCHandlers'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.RPCHandlers
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    local ScrSetPlayerSkillLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF5E0))
    local ScrCreate3DTextLabel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF720))
    local ScrDestroy3DTextLabel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF8D0))
    local ScrChatBubble = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF990))
    local ScrShowDialog = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFAF0))
    local ScrSetCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10170))
    local ScrDisableCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE5A0))
    local ScrSetRaceCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10280))
    local ScrDisableRaceCheckpoint = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE5B0))
    local UpdateScoresPingsIps = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x103E0))
    local SrvNetStats = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE5C0))
    local ScrGamemodeRestart = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE650))
    local ConnectionRejected = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10540))
    local ScrClientMessage = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEF90))
    local ScrSetWorldTime = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEEF0))
    local ScrCreatePickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF080))
    local ScrDestroyPickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF140))
    local ScrDestroyWeaponPickup = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF1E0))
    local ScmEvent = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF280))
    local ScrSetWeather = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF370))
    local ScrSetPlayerTime = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF420))
    local ScrToggleClock = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xF500))
    local ScrSetIngameTimer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFF30))
    local ScrWorldPlayerAdd = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10B00))
    local ScrWorldPlayerDeath = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10D40))
    local ScrWorldPlayerRemove = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10E00))
    local ScrWorldVehicleAdd = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE670))
    local ScrWorldVehicleRemove = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10EE0))
    local DamageVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x111C0))
    local ScrSetVehicleParamsEx = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x112F0))
    local EnterVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x115D0))
    local ExitVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x116F0))
    local ScrServerJoin = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFCE0))
    local ScrServerQuit = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFE70))
    local ScrInitGame = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x10660))
    local Chat = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x122F0))
    local RequestClass = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xFFD0))
    local RequestSpawn = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x100A0))
    local EditAttachedObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x117E0))
    local EditObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x118A0))
    local EnterEditObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE8B0))
    local ScrCancelEdit = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xE970))
    local ScrUpdateCameraTarget = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEA20))
    local ClientCheck = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11A60))
    local ScrCreateActor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0xEAB0))
    local ScrDestroyActor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x11E00))
    local ScrDisableVehicleCollisions = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17DE0))
    local ScrSetPlayerMapIcon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A790))
    local ScrRemovePlayerMapIcon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A8B0))
    local ScrSetPlayerAmmo = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AC10))
    local ScrSetGravity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1ACD0))
    local ScrSetVehicleHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AD70))
    local ScrAttachTrailerToVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AE50))
    local ScrDetachTrailerFromVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AF90))
    local ScrCreateObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B340))
    local ScrSetObjectPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BA10))
    local ScrSetObjectRotation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BB20))
    local ScrDestroyObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BC20))
    local ScrCreateExplosion = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BD10))
    local ScrShowPlayerNametagForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BE20))
    local ScrMoveObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1BF00))
    local ScrStopObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C0B0))
    local ScrSetNumberPlate = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C230))
    local ScrTogglePlayerSpectating = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C350))
    local ScrPlayerSpectatePlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C400))
    local ScrPlayerSpectateVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C4E0))
    local ScrMoveVehicleComponent = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C5C0))
    local ScrForceClassSelection = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x180D0))
    local ScrAttachObjectToPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C6A0))
    local ScrSetPlayerWantedLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CCF0))
    local ScrShowTextDraw = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CD90))
    local ScrHideTextDrawForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CEC0))
    local ScrTextDrawSetString = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CF70))
    local ScrGangZoneCreate = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D080))
    local ScrGangZoneDestroy = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D1A0))
    local ScrGangZoneFlash = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D250))
    local ScrGangZoneStopFlash = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D310))
    local ScrApplyAnimation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A950))
    local ScrClearAnimations = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18580))
    local ScrSetPlayerSpecialAction = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18690))
    local ScrEnableStuntBonusForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17D50))
    local ScrSetPlayerFightingStyle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18740))
    local ScrSetPlayerVelocity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18850))
    local ScrSetVehicleVelocity = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18950))
    local ScrPlayCrimeReport = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19050))
    local ScrSetSpawnInfo = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17F50))
    local ScrSetPlayerTeam = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19710))
    local ScrSetPlayerSkin = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19190))
    local ScrSetPlayerName = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1DFD0))
    local ScrSetPlayerPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19320))
    local ScrSetPlayerPositionFindZ = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19440))
    local ScrSetPlayerHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19550))
    local ScrPutPlayerInVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19600))
    local ScrRemovePlayerFromVehicle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17FF0))
    local ScrSetPlayerColor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19800))
    local ScrDisplayGametext = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x198F0))
    local ScrSetPlayerInterior = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19A00))
    local ScrSetPlayerCameraPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19AA0))
    local ScrSetPlayerCameraLookAt = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19B70))
    local ScrSetVehiclePosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19C70))
    local ScrSetVehicleZAngle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19D80))
    local ScrSetVehicleParamsForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19E60))
    local ScrSetCameraBehindPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18080))
    local ScrTogglePlayerControllable = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A290))
    local ScrPlaySound = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A330))
    local ScrSetPlayerWorldBounds = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A410))
    local ScrGivePlayerMoney = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A500))
    local ScrSetPlayerFacingAngle = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A5A0))
    local ScrResetPlayerMoney = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18090))
    local ScrResetPlayerWeapons = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x180A0))
    local ScrGivePlayerWeapon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A640))
    local ScrLinkVehicleToInterior = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19F30))
    local ScrSetPlayerArmor = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1AB60))
    local ScrDeathMessage = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1DD70))
    local ScrSetPlayerShopName = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x17E50))
    local ScrSetPlayerDrunkLevel = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18DB0))
    local ScrSetPlayerArmedWeapon = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18E50))
    local ScrSetPlayerAttachedObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x18F00))
    local ScrPlayAudioStream = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D3C0))
    local ScrStopAudioStream = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x180F0))
    local ScrRemoveBuildingForPlayer = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D530))
    local ScrAttachCameraToObject = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x19FF0))
    local ScrInterpolateCamera = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1A0F0))
    local ClickTextDraw = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D650))
    local ScrSetObjectMaterial = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1B6A0))
    local ScrStopObjectCameraCollision = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C170))
    local ScrSetActorAnimation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D750))
    local ScrSetActorRotation = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1D9F0))
    local ScrSetActorPosition = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1DAD0))
    local ScrSetActorHealth = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1DBE0))
    local ScrInitMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1C870))
    local ScrShowMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CB90))
    local ScrHideMenu = ffi.cast('void(*)(SRPCParameters*)', sampapi.GetAddress(0x1CC40))
    
    return {
        ScrSetPlayerSkillLevel = ScrSetPlayerSkillLevel,
        ScrCreate3DTextLabel = ScrCreate3DTextLabel,
        ScrDestroy3DTextLabel = ScrDestroy3DTextLabel,
        ScrChatBubble = ScrChatBubble,
        ScrShowDialog = ScrShowDialog,
        ScrSetCheckpoint = ScrSetCheckpoint,
        ScrDisableCheckpoint = ScrDisableCheckpoint,
        ScrSetRaceCheckpoint = ScrSetRaceCheckpoint,
        ScrDisableRaceCheckpoint = ScrDisableRaceCheckpoint,
        UpdateScoresPingsIps = UpdateScoresPingsIps,
        SrvNetStats = SrvNetStats,
        ScrGamemodeRestart = ScrGamemodeRestart,
        ConnectionRejected = ConnectionRejected,
        ScrClientMessage = ScrClientMessage,
        ScrSetWorldTime = ScrSetWorldTime,
        ScrCreatePickup = ScrCreatePickup,
        ScrDestroyPickup = ScrDestroyPickup,
        ScrDestroyWeaponPickup = ScrDestroyWeaponPickup,
        ScmEvent = ScmEvent,
        ScrSetWeather = ScrSetWeather,
        ScrSetPlayerTime = ScrSetPlayerTime,
        ScrToggleClock = ScrToggleClock,
        ScrSetIngameTimer = ScrSetIngameTimer,
        ScrWorldPlayerAdd = ScrWorldPlayerAdd,
        ScrWorldPlayerDeath = ScrWorldPlayerDeath,
        ScrWorldPlayerRemove = ScrWorldPlayerRemove,
        ScrWorldVehicleAdd = ScrWorldVehicleAdd,
        ScrWorldVehicleRemove = ScrWorldVehicleRemove,
        DamageVehicle = DamageVehicle,
        ScrSetVehicleParamsEx = ScrSetVehicleParamsEx,
        EnterVehicle = EnterVehicle,
        ExitVehicle = ExitVehicle,
        ScrServerJoin = ScrServerJoin,
        ScrServerQuit = ScrServerQuit,
        ScrInitGame = ScrInitGame,
        Chat = Chat,
        RequestClass = RequestClass,
        RequestSpawn = RequestSpawn,
        EditAttachedObject = EditAttachedObject,
        EditObject = EditObject,
        EnterEditObject = EnterEditObject,
        ScrCancelEdit = ScrCancelEdit,
        ScrUpdateCameraTarget = ScrUpdateCameraTarget,
        ClientCheck = ClientCheck,
        ScrCreateActor = ScrCreateActor,
        ScrDestroyActor = ScrDestroyActor,
        ScrDisableVehicleCollisions = ScrDisableVehicleCollisions,
        ScrSetPlayerMapIcon = ScrSetPlayerMapIcon,
        ScrRemovePlayerMapIcon = ScrRemovePlayerMapIcon,
        ScrSetPlayerAmmo = ScrSetPlayerAmmo,
        ScrSetGravity = ScrSetGravity,
        ScrSetVehicleHealth = ScrSetVehicleHealth,
        ScrAttachTrailerToVehicle = ScrAttachTrailerToVehicle,
        ScrDetachTrailerFromVehicle = ScrDetachTrailerFromVehicle,
        ScrCreateObject = ScrCreateObject,
        ScrSetObjectPosition = ScrSetObjectPosition,
        ScrSetObjectRotation = ScrSetObjectRotation,
        ScrDestroyObject = ScrDestroyObject,
        ScrCreateExplosion = ScrCreateExplosion,
        ScrShowPlayerNametagForPlayer = ScrShowPlayerNametagForPlayer,
        ScrMoveObject = ScrMoveObject,
        ScrStopObject = ScrStopObject,
        ScrSetNumberPlate = ScrSetNumberPlate,
        ScrTogglePlayerSpectating = ScrTogglePlayerSpectating,
        ScrPlayerSpectatePlayer = ScrPlayerSpectatePlayer,
        ScrPlayerSpectateVehicle = ScrPlayerSpectateVehicle,
        ScrMoveVehicleComponent = ScrMoveVehicleComponent,
        ScrForceClassSelection = ScrForceClassSelection,
        ScrAttachObjectToPlayer = ScrAttachObjectToPlayer,
        ScrSetPlayerWantedLevel = ScrSetPlayerWantedLevel,
        ScrShowTextDraw = ScrShowTextDraw,
        ScrHideTextDrawForPlayer = ScrHideTextDrawForPlayer,
        ScrTextDrawSetString = ScrTextDrawSetString,
        ScrGangZoneCreate = ScrGangZoneCreate,
        ScrGangZoneDestroy = ScrGangZoneDestroy,
        ScrGangZoneFlash = ScrGangZoneFlash,
        ScrGangZoneStopFlash = ScrGangZoneStopFlash,
        ScrApplyAnimation = ScrApplyAnimation,
        ScrClearAnimations = ScrClearAnimations,
        ScrSetPlayerSpecialAction = ScrSetPlayerSpecialAction,
        ScrEnableStuntBonusForPlayer = ScrEnableStuntBonusForPlayer,
        ScrSetPlayerFightingStyle = ScrSetPlayerFightingStyle,
        ScrSetPlayerVelocity = ScrSetPlayerVelocity,
        ScrSetVehicleVelocity = ScrSetVehicleVelocity,
        ScrPlayCrimeReport = ScrPlayCrimeReport,
        ScrSetSpawnInfo = ScrSetSpawnInfo,
        ScrSetPlayerTeam = ScrSetPlayerTeam,
        ScrSetPlayerSkin = ScrSetPlayerSkin,
        ScrSetPlayerName = ScrSetPlayerName,
        ScrSetPlayerPosition = ScrSetPlayerPosition,
        ScrSetPlayerPositionFindZ = ScrSetPlayerPositionFindZ,
        ScrSetPlayerHealth = ScrSetPlayerHealth,
        ScrPutPlayerInVehicle = ScrPutPlayerInVehicle,
        ScrRemovePlayerFromVehicle = ScrRemovePlayerFromVehicle,
        ScrSetPlayerColor = ScrSetPlayerColor,
        ScrDisplayGametext = ScrDisplayGametext,
        ScrSetPlayerInterior = ScrSetPlayerInterior,
        ScrSetPlayerCameraPosition = ScrSetPlayerCameraPosition,
        ScrSetPlayerCameraLookAt = ScrSetPlayerCameraLookAt,
        ScrSetVehiclePosition = ScrSetVehiclePosition,
        ScrSetVehicleZAngle = ScrSetVehicleZAngle,
        ScrSetVehicleParamsForPlayer = ScrSetVehicleParamsForPlayer,
        ScrSetCameraBehindPlayer = ScrSetCameraBehindPlayer,
        ScrTogglePlayerControllable = ScrTogglePlayerControllable,
        ScrPlaySound = ScrPlaySound,
        ScrSetPlayerWorldBounds = ScrSetPlayerWorldBounds,
        ScrGivePlayerMoney = ScrGivePlayerMoney,
        ScrSetPlayerFacingAngle = ScrSetPlayerFacingAngle,
        ScrResetPlayerMoney = ScrResetPlayerMoney,
        ScrResetPlayerWeapons = ScrResetPlayerWeapons,
        ScrGivePlayerWeapon = ScrGivePlayerWeapon,
        ScrLinkVehicleToInterior = ScrLinkVehicleToInterior,
        ScrSetPlayerArmor = ScrSetPlayerArmor,
        ScrDeathMessage = ScrDeathMessage,
        ScrSetPlayerShopName = ScrSetPlayerShopName,
        ScrSetPlayerDrunkLevel = ScrSetPlayerDrunkLevel,
        ScrSetPlayerArmedWeapon = ScrSetPlayerArmedWeapon,
        ScrSetPlayerAttachedObject = ScrSetPlayerAttachedObject,
        ScrPlayAudioStream = ScrPlayAudioStream,
        ScrStopAudioStream = ScrStopAudioStream,
        ScrRemoveBuildingForPlayer = ScrRemoveBuildingForPlayer,
        ScrAttachCameraToObject = ScrAttachCameraToObject,
        ScrInterpolateCamera = ScrInterpolateCamera,
        ClickTextDraw = ClickTextDraw,
        ScrSetObjectMaterial = ScrSetObjectMaterial,
        ScrStopObjectCameraCollision = ScrStopObjectCameraCollision,
        ScrSetActorAnimation = ScrSetActorAnimation,
        ScrSetActorRotation = ScrSetActorRotation,
        ScrSetActorPosition = ScrSetActorPosition,
        ScrSetActorHealth = ScrSetActorHealth,
        ScrInitMenu = ScrInitMenu,
        ScrShowMenu = ScrShowMenu,
        ScrHideMenu = ScrHideMenu,
    }
end

MODULES['v037r5.Scripting'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Scripting
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SOpcodeInfo SOpcodeInfo;
    #pragma pack(push, 2)
    struct SOpcodeInfo {
        short unsigned int m_wOpCode;
        char m_szParams[16];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOpcodeInfo', 0x12)
    
    local function RefThread() return ffi.cast('SCRunningScript**', sampapi.GetAddress(0x26B558))[0] end
    local function ArrayBuffer() return ffi.cast('unsigned char* ', sampapi.GetAddress(0x26B458)) end
    local function RefLastUsedOpcode() return ffi.cast('unsigned long*', sampapi.GetAddress(0x26B55C))[0] end
    local function ArrayThreadLocals() return ffi.cast('unsigned long** ', sampapi.GetAddress(0x26B410)) end
    local function RefLocalDebug() return ffi.cast('BOOL*', sampapi.GetAddress(0x26B560))[0] end
    local function RefProcessOneCommand() return ffi.cast('SProcessOneCommandFn*', sampapi.GetAddress(0x1173B8))[0] end
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xB2550))
    local ExecBuffer = ffi.cast('int(__cdecl*)()', sampapi.GetAddress(0xB22D0))
    -- FunctionProcessCommand = ...
    
    return {
        RefThread = RefThread,
        ArrayBuffer = ArrayBuffer,
        RefLastUsedOpcode = RefLastUsedOpcode,
        ArrayThreadLocals = ArrayThreadLocals,
        RefLocalDebug = RefLocalDebug,
        RefProcessOneCommand = RefProcessOneCommand,
        Initialize = Initialize,
        ExecBuffer = ExecBuffer,
    }
end

MODULES['v037r5.Settings'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Settings
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        SETTINGS_STRING_LEN = 256,
    };
    
    typedef struct SSettings SSettings;
    #pragma pack(push, 1)
    struct SSettings {
        BOOL m_bDebugMode;
        BOOL m_bOnlineGame;
        BOOL m_bWindowedMode;
        char m_szPass[257];
        char m_szHost[257];
        char m_szPort[257];
        char m_szNick[257];
        char m_szDebugScript[257];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SSettings', 0x511)
    
    local Initialize = ffi.cast('void(__cdecl*)()', sampapi.GetAddress(0xC45B0))
    local GetFromCommandLine = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xC3EC0))
    local GetFromQuotes = ffi.cast('void(__cdecl*)(const char*, char*)', sampapi.GetAddress(0xC3F10))
    
    local function RefSettings() return ffi.cast('SSettings*', sampapi.GetAddress(0x26DFE8))[0] end
    
    return {
        Initialize = Initialize,
        GetFromCommandLine = GetFromCommandLine,
        GetFromQuotes = GetFromQuotes,
        RefSettings = RefSettings,
    }
end

MODULES['v037r5.SpecialAction'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.SpecialAction
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum SSpecialAction {
        SPECIAL_ACTION_NONE = 0,
        SPECIAL_ACTION_DUCK = 1,
        SPECIAL_ACTION_USEJETPACK = 2,
        SPECIAL_ACTION_ENTER_VEHICLE = 3,
        SPECIAL_ACTION_EXIT_VEHICLE = 4,
        SPECIAL_ACTION_DANCE1 = 5,
        SPECIAL_ACTION_DANCE2 = 6,
        SPECIAL_ACTION_DANCE3 = 7,
        SPECIAL_ACTION_DANCE4 = 8,
        SPECIAL_ACTION_HANDSUP = 9,
        SPECIAL_ACTION_USECELLPHONE = 10,
        SPECIAL_ACTION_SITTING = 11,
        SPECIAL_ACTION_STOPUSECELLPHONE = 12,
        SPECIAL_ACTION_DRINK_BEER = 20,
        SPECIAL_ACTION_SMOKE_CIGGY = 21,
        SPECIAL_ACTION_DRINK_WINE = 22,
        SPECIAL_ACTION_DRINK_SPRUNK = 23,
        SPECIAL_ACTION_CUFFED = 24,
        SPECIAL_ACTION_CARRY = 25,
        SPECIAL_ACTION_URINATING = 68,
    };
    typedef enum SSpecialAction SSpecialAction;
    ]]
    
end

MODULES['v037r5.Synchronization'] = function()
    local __ver = 'v037r5'
    -- SOURCE MODULE: v037r5.Synchronization
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v037r5.Animation'
    shared.require 'v037r5.ControllerState'
    
    shared.ffi.cdef[[
    typedef struct SOnfootData SOnfootData;
    #pragma pack(push, 1)
    struct SOnfootData {
        SControllerState m_controllerState;
        SCVector m_position;
        float m_fQuaternion[4];
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nSpecialAction;
        SCVector m_speed;
        SCVector m_surfingOffset;
        ID m_nSurfingVehicleId;
        SAnimation m_animation;
    };
    #pragma pack(pop)
    
    typedef struct SIncarData SIncarData;
    #pragma pack(push, 1)
    struct SIncarData {
        ID m_nVehicle;
        SControllerState m_controllerState;
        float m_fQuaternion[4];
        SCVector m_position;
        SCVector m_speed;
        float m_fHealth;
        unsigned char m_nDriverHealth;
        unsigned char m_nDriverArmor;
        unsigned char m_nCurrentWeapon;
        bool m_bSirenEnabled;
        bool m_bLandingGear;
        ID m_nTrailerId;
        union {
            short unsigned int m_aHydraThrustAngle[2];
            float m_fTrainSpeed;
        };
    };
    #pragma pack(pop)
    
    enum SWeaponState {
        WS_NO_BULLETS = 0,
        WS_LAST_BULLET = 1,
        WS_MORE_BULLETS = 2,
        WS_RELOADING = 3,
    };
    typedef enum SWeaponState SWeaponState;
    
    typedef struct SAimData SAimData;
    #pragma pack(push, 1)
    struct SAimData {
        unsigned char m_nCameraMode;
        SCVector m_aimf1;
        SCVector m_aimPos;
        float m_fAimZ;
        unsigned char m_nCameraExtZoom : 6;
        unsigned char m_nWeaponState : 2;
        char m_nAspectRatio;
    };
    #pragma pack(pop)
    
    typedef struct STrailerData STrailerData;
    #pragma pack(push, 1)
    struct STrailerData {
        ID m_nId;
        SCVector m_position;
        float m_fQuaternion[4];
        SCVector m_speed;
        SCVector m_turnSpeed;
    };
    #pragma pack(pop)
    
    typedef struct SPassengerData SPassengerData;
    #pragma pack(push, 1)
    struct SPassengerData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SUnoccupiedData SUnoccupiedData;
    #pragma pack(push, 1)
    struct SUnoccupiedData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        SCVector m_roll;
        SCVector m_direction;
        SCVector m_position;
        SCVector m_speed;
        SCVector m_turnSpeed;
        float m_fHealth;
    };
    #pragma pack(pop)
    
    typedef struct SBulletData SBulletData;
    #pragma pack(push, 1)
    struct SBulletData {
        unsigned char m_nTargetType;
        ID m_nTargetId;
        SCVector m_origin;
        SCVector m_target;
        SCVector m_center;
        unsigned char m_nWeapon;
    };
    #pragma pack(pop)
    
    typedef struct SSpectatorData SSpectatorData;
    #pragma pack(push, 1)
    struct SSpectatorData {
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SStatsData SStatsData;
    #pragma pack(push, 1)
    struct SStatsData {
        int m_nMoney;
        int m_nDrunkLevel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SOnfootData', 0x44)
    shared.validate_size('struct SIncarData', 0x3f)
    shared.validate_size('struct SAimData', 0x1f)
    shared.validate_size('struct STrailerData', 0x36)
    shared.validate_size('struct SPassengerData', 0x18)
    shared.validate_size('struct SUnoccupiedData', 0x43)
    shared.validate_size('struct SBulletData', 0x28)
    shared.validate_size('struct SSpectatorData', 0x12)
    shared.validate_size('struct SStatsData', 0x8)
    
    -- CompressAspectRatio = ...
    -- DecompressAspectRatio = ...
    -- CompressCameraExtZoom = ...
    -- DecompressCameraExtZoom = ...
end

MODULES['v03dl.AimStuff'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.AimStuff
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    
        AimStuff
        Based on BlastHack SAMP-API C++ implementation.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = shared.ffi
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SAim SAim;
    
    #pragma pack(push, 1)
    struct SAim {
        SCVector front;
        SCVector source;
        SCVector sourceBeforeLookBehind;
        SCVector up;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAim', 0x30)
    
    -- Memory references
    
    local function RefLocalPlayerCameraExtZoom()
        return ffi.cast('float*', sampapi.GetAddress(0x181E60))[0]
    end
    
    local function RefLocalPlayerAspectRatio()
        return ffi.cast('float*', sampapi.GetAddress(0x184A18))[0]
    end
    
    local function RefInternalCameraExtZoom()
        return ffi.cast('float**', sampapi.GetAddress(0x1419BC))[0]
    end
    
    local function RefInternalAspectRatio()
        return ffi.cast('float**', sampapi.GetAddress(0x1419B8))[0]
    end
    
    local function ArrayCameraExtZoom()
        return ffi.cast('float*', sampapi.GetAddress(0x181F40))
    end
    
    local function ArrayAspectRatio()
        return ffi.cast('float*', sampapi.GetAddress(0x184A48))
    end
    
    local function ArrayCameraMode()
        return ffi.cast('char*', sampapi.GetAddress(0x181E68))
    end
    
    local function RefInternalCameraMode()
        return ffi.cast('char**', sampapi.GetAddress(0x15195C))[0]
    end
    
    local function RefLocalPlayerAim()
        return ffi.cast('SAim*', sampapi.GetAddress(0x182288))
    end
    
    local function ArrayPlayerAim()
        return ffi.cast('SAim*', sampapi.GetAddress(0x1822B8))
    end
    
    local function RefInternalAim()
        return ffi.cast('SAim**', sampapi.GetAddress(0x1419B0))[0]
    end
    
    -- Functions
    
    local UpdateCameraExtZoomAndAspectRatio =
        ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C240))
    
    local ApplyCameraExtZoomAndAspectRatio =
        ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C260))
    
    local SetCameraExtZoomAndAspectRatio =
        ffi.cast('void(__stdcall*)(NUMBER, float, float)', sampapi.GetAddress(0x9C280))
    
    local GetAspectRatio =
        ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C2A0))
    
    local GetCameraExtZoom =
        ffi.cast('float(__stdcall*)()', sampapi.GetAddress(0x9C2B0))
    
    local ApplyCameraExtZoomAndAspectRatioForPlayer =
        ffi.cast('void(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C2D0))
    
    local SetCameraMode =
        ffi.cast('void(__stdcall*)(char, NUMBER)', sampapi.GetAddress(0x9C310))
    
    local GetCameraModeForPlayer =
        ffi.cast('char(__stdcall*)(NUMBER)', sampapi.GetAddress(0x9C330))
    
    local GetCameraMode =
        ffi.cast('char(__stdcall*)()', sampapi.GetAddress(0x9C340))
    
    local Initialize =
        ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C350))
    
    local UpdateAim =
        ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C3C0))
    
    local ApplyAim =
        ffi.cast('void(__stdcall*)()', sampapi.GetAddress(0x9C3E0))
    
    local GetAim =
        ffi.cast('SAim*(__stdcall*)()', sampapi.GetAddress(0x9C400))
    
    local SetAim =
        ffi.cast('void(__stdcall*)(int, const SAim*)', sampapi.GetAddress(0x9C410))
    
    local ApplyAimForPlayer =
        ffi.cast('void(__stdcall*)(int)', sampapi.GetAddress(0x9C440))
    
    local GetAimForPlayer =
        ffi.cast('SAim*(__stdcall*)(int)', sampapi.GetAddress(0x9C470))
    
    return {
        RefLocalPlayerCameraExtZoom = RefLocalPlayerCameraExtZoom,
        RefLocalPlayerAspectRatio = RefLocalPlayerAspectRatio,
        RefInternalCameraExtZoom = RefInternalCameraExtZoom,
        RefInternalAspectRatio = RefInternalAspectRatio,
    
        ArrayCameraExtZoom = ArrayCameraExtZoom,
        ArrayAspectRatio = ArrayAspectRatio,
        ArrayCameraMode = ArrayCameraMode,
    
        RefInternalCameraMode = RefInternalCameraMode,
    
        RefLocalPlayerAim = RefLocalPlayerAim,
        ArrayPlayerAim = ArrayPlayerAim,
        RefInternalAim = RefInternalAim,
    
        UpdateCameraExtZoomAndAspectRatio = UpdateCameraExtZoomAndAspectRatio,
        ApplyCameraExtZoomAndAspectRatio = ApplyCameraExtZoomAndAspectRatio,
        SetCameraExtZoomAndAspectRatio = SetCameraExtZoomAndAspectRatio,
    
        GetAspectRatio = GetAspectRatio,
        GetCameraExtZoom = GetCameraExtZoom,
    
        ApplyCameraExtZoomAndAspectRatioForPlayer = ApplyCameraExtZoomAndAspectRatioForPlayer,
    
        SetCameraMode = SetCameraMode,
        GetCameraModeForPlayer = GetCameraModeForPlayer,
        GetCameraMode = GetCameraMode,
    
        Initialize = Initialize,
    
        UpdateAim = UpdateAim,
        ApplyAim = ApplyAim,
        GetAim = GetAim,
        SetAim = SetAim,
    
        ApplyAimForPlayer = ApplyAimForPlayer,
        GetAimForPlayer = GetAimForPlayer
    }
end

MODULES['v03dl.Animation'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Animation
    
    --[[
        Project: SAMP-API.lua
        Developers: LUCHARE, ARMOR
    
        SA-MP 0.3.DL-1
        Based on BlastHack SAMP-API.
    ]]
    
    local shared = __bundle_require("shared")local ffi = shared.ffi
    
    ffi.cdef[[
    typedef struct SAnimation SAnimation;
    
    #pragma pack(push, 1)
    struct SAnimation {
        union {
            struct {
                unsigned short m_nId;
                unsigned char m_nFramedelta;
                unsigned char m_nLoopA : 1;
                unsigned char m_nLockX : 1;
                unsigned char m_nLockY : 1;
                unsigned char m_nLockF : 1;
                unsigned char m_nTime : 2;
                unsigned char : 2;
            };
            int m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAnimation', 0x4)
    
    return {}
end

MODULES['v03dl.CActor'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CActor
    
    --[[
        Project: SAMP-API.lua
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
        Based on BlastHack SAMP-API C++ implementation.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = shared.ffi
    
    shared.require 'v03dl.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCActor SCActor;
    
    #pragma pack(push, 1)
    struct SCActor : SCEntity {
        struct CPed* m_pGamePed;
        GTAREF m_marker;
        GTAREF m_arrow;
        bool m_bNeedsToCreateMarker;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCActor', 0x56)
    
    -- Constructor
    
    local CActor_constructor =
        ffi.cast(
            'void(__thiscall*)(SCActor*, int, SCVector, float)',
            sampapi.GetAddress(0x9BD30)
        )
    
    local function CActor_new(...)
        local obj = ffi.new('struct SCActor[1]')
        CActor_constructor(obj, ...)
        return obj
    end
    
    -- Methods
    
    local SCActor_mt = {
        Destroy = ffi.cast(
            'void(__thiscall*)(SCActor*)',
            sampapi.GetAddress(0x9BE80)
        ),
    
        PerformAnimation = ffi.cast(
            'void(__thiscall*)(SCActor*, const char*, const char*, float, int, int, int, int, int)',
            sampapi.GetAddress(0x9BEE0)
        ),
    
        SetRotation = ffi.cast(
            'void(__thiscall*)(SCActor*, float)',
            sampapi.GetAddress(0x9BFF0)
        ),
    
        GetHealth = ffi.cast(
            'float(__thiscall*)(SCActor*)',
            sampapi.GetAddress(0x9C030)
        ),
    
        SetHealth = ffi.cast(
            'void(__thiscall*)(SCActor*, float)',
            sampapi.GetAddress(0x9C050)
        ),
    
        SetInvulnerable = ffi.cast(
            'void(__thiscall*)(SCActor*, bool)',
            sampapi.GetAddress(0x9C180)
        ),
    }
    
    mt.set_handler('struct SCActor', '__index', SCActor_mt)
    
    return {
        new = CActor_new,
    }
end

MODULES['v03dl.CActorPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CActorPool
    
    --[[
        Project: SAMP-API.lua
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
        Based on BlastHack SAMP-API C++ implementation.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = shared.ffi
    
    shared.require 'v03dl.CEntity'
    shared.require 'v03dl.CActor'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SActorInfo SActorInfo;
    
    #pragma pack(push, 1)
    struct SActorInfo {
        ID m_nId;
        int m_nModel;
        int pad_1;
        SCVector m_position;
        float m_fRotation;
        float m_fHealth;
        bool m_bInvulnerable;
    };
    #pragma pack(pop)
    
    enum {
        MAX_ACTORS = 1000,
    };
    
    typedef struct SCActorPool SCActorPool;
    
    #pragma pack(push, 1)
    struct SCActorPool {
        int m_nLargestId;
        SCActor* m_pObject[1000];
        BOOL m_bNotEmpty[1000];
        struct CPed* m_pGameObject[1000];
        int pad_2ee4[1000];
        int pad_3e84[1000];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SActorInfo', 0x1F)
    shared.validate_size('struct SCActorPool', 0x4E24)
    
    -- Constructor / Destructor
    
    local CActorPool_constructor =
        ffi.cast(
            'void(__thiscall*)(SCActorPool*)',
            sampapi.GetAddress(0x16C0)
        )
    
    local CActorPool_destructor =
        ffi.cast(
            'void(__thiscall*)(SCActorPool*)',
            sampapi.GetAddress(0x18E0)
        )
    
    local function CActorPool_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCActorPool[1]'),
            CActorPool_destructor
        )
    
        CActorPool_constructor(obj, ...)
    
        return obj
    end
    
    -- Methods
    
    local SCActorPool_mt = {
        Get = ffi.cast(
            'SCActor*(__thiscall*)(SCActorPool*, ID)',
            sampapi.GetAddress(0x1615)
        ),
    
        DoesExist = ffi.cast(
            'BOOL(__thiscall*)(SCActorPool*, ID)',
            sampapi.GetAddress(0x1640)
        ),
    
        UpdateLargestId = ffi.cast(
            'void(__thiscall*)(SCActorPool*)',
            sampapi.GetAddress(0x1660)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCActorPool*, ID)',
            sampapi.GetAddress(0x16F0)
        ),
    
        Find = ffi.cast(
            'ID(__thiscall*)(SCActorPool*, struct CPed*)',
            sampapi.GetAddress(0x18B0)
        ),
    
        Create = ffi.cast(
            'BOOL(__thiscall*)(SCActorPool*, SActorInfo*)',
            sampapi.GetAddress(0x1900)
        ),
    }
    
    mt.set_handler('struct SCActorPool', '__index', SCActorPool_mt)
    
    return {
        new = CActorPool_new,
    }
end

MODULES['v03dl.CAudio'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CAudio
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SSoundId {
        SOUND_OFF = 0,
        SOUND_DISABLE_OUTDOOR_AMBIENCE_TRACK = 1,
    };
    typedef enum SSoundId SSoundId;
    
    typedef struct SCAudio SCAudio;
    #pragma pack(push, 1)
    struct SCAudio {
        BOOL m_bSoundLoaded;
        bool m_bOutdoorAmbienceTrackDisabled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudio', 0x5)
    
    local SCAudio_mt = {
        GetRadioStation = ffi.cast(
            'int(__thiscall*)(SCAudio*)',
            sampapi.GetAddress(0xA2030)
        ),
    
        StartRadio = ffi.cast(
            'void(__thiscall*)(SCAudio*, int)',
            sampapi.GetAddress(0xA2060)
        ),
    
        StopRadio = ffi.cast(
            'void(__thiscall*)(SCAudio*)',
            sampapi.GetAddress(0xA2260)
        ),
    
        GetRadioVolume = ffi.cast(
            'float(__thiscall*)(SCAudio*)',
            sampapi.GetAddress(0xA20A0)
        ),
    
        StopOutdoorAmbienceTrack = ffi.cast(
            'void(__thiscall*)(SCAudio*)',
            sampapi.GetAddress(0xA20B0)
        ),
    
        SetOutdoorAmbienceTrack = ffi.cast(
            'void(__thiscall*)(SCAudio*, int)',
            sampapi.GetAddress(0xA20C0)
        ),
    
        Play = ffi.cast(
            'void(__thiscall*)(SCAudio*, int, SCVector)',
            sampapi.GetAddress(0xA20E0)
        ),
    
        IsOutdoorAmbienceTrackDisabled = ffi.cast(
            'bool(__thiscall*)(SCAudio*)',
            sampapi.GetAddress(0xA21C0)
        ),
    }
    
    mt.set_handler('struct SCAudio', '__index', SCAudio_mt)
end

MODULES['v03dl.CAudioStream'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CAudioStream
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        AUDIOSTREAM_MAX_STRING = 256,
    };
    
    typedef struct SCAudioStream SCAudioStream;
    #pragma pack(push, 1)
    struct SCAudioStream {
        bool m_bInitialized;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCAudioStream', 0x1)
    
    -- Static references
    local function RefStream()
        return ffi.cast('int*', sampapi.GetAddress(0x16C7CC))
    end
    
    local function RefIsPlaying()
        return ffi.cast('bool*', sampapi.GetAddress(0x16C7D0))
    end
    
    local function RefPosition()
        return ffi.cast('SCVector*', sampapi.GetAddress(0x16C7D4))
    end
    
    local function RefIs3d()
        return ffi.cast('bool*', sampapi.GetAddress(0x16C7E0))
    end
    
    -- Static arrays
    local function ArrayIcyUrl()
        return ffi.cast('char*', sampapi.GetAddress(0x16C6C8))
    end
    
    local function ArrayInfo()
        return ffi.cast('char*', sampapi.GetAddress(0x16C5C0))
    end
    
    local function ArrayUrl()
        return ffi.cast('char*', sampapi.GetAddress(0x16C4B8))
    end
    
    local function RefNeedsToDestroy()
        return ffi.cast('bool*', sampapi.GetAddress(0x1407BA))
    end
    
    local function RefRadius()
        return ffi.cast('float*', sampapi.GetAddress(0x1407BC))
    end
    
    local function ArrayIcyName()
        return ffi.cast('char*', sampapi.GetAddress(0x16C3B0))
    end
    
    -- Static functions
    local ConstructInfo = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0x66040)
    )
    
    local SyncProc = ffi.cast(
        'void(__stdcall*)(int, int, int, void*)',
        sampapi.GetAddress(0x66170)
    )
    
    local Process = ffi.cast(
        'void(__cdecl*)(void*)',
        sampapi.GetAddress(0x66180)
    )
    
    -- Instance methods
    local SCAudioStream_mt = {
        Reset = ffi.cast(
            'BOOL(__thiscall*)(SCAudioStream*)',
            sampapi.GetAddress(0x65F00)
        ),
    
        Stop = ffi.cast(
            'BOOL(__thiscall*)(SCAudioStream*, bool)',
            sampapi.GetAddress(0x65FE0)
        ),
    
        Play = ffi.cast(
            'BOOL(__thiscall*)(SCAudioStream*, const char*, SCVector, float, bool)',
            sampapi.GetAddress(0x663E0)
        ),
    
        ControlGameRadio = ffi.cast(
            'void(__thiscall*)(SCAudioStream*)',
            sampapi.GetAddress(0x66500)
        ),
    
        DrawInfo = ffi.cast(
            'void(__thiscall*)(SCAudioStream*)',
            sampapi.GetAddress(0x66530)
        ),
    }
    
    mt.set_handler('struct SCAudioStream', '__index', SCAudioStream_mt)
    
    local function RefAudioStream()
        return ffi.cast('SCAudioStream**', sampapi.GetAddress(0x2ACA1C))
    end
    
    return {
        RefStream = RefStream,
        RefIsPlaying = RefIsPlaying,
        RefPosition = RefPosition,
        RefIs3d = RefIs3d,
    
        ArrayIcyUrl = ArrayIcyUrl,
        ArrayInfo = ArrayInfo,
        ArrayUrl = ArrayUrl,
    
        RefNeedsToDestroy = RefNeedsToDestroy,
        RefRadius = RefRadius,
        ArrayIcyName = ArrayIcyName,
    
        ConstructInfo = ConstructInfo,
        SyncProc = SyncProc,
        Process = Process,
    
        RefAudioStream = RefAudioStream,
    }
end

MODULES['v03dl.CCamera'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CCamera
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCCamera SCCamera;
    #pragma pack(push, 1)
    struct SCCamera {
        SCEntity* m_pAttachedTo;
        SCMatrix* m_pMatrix;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCCamera', 0x8)
    
    local CCamera_constructor = ffi.cast(
        'void(__thiscall*)(SCCamera*)',
        sampapi.GetAddress(0x9FDA0)
    )
    
    local CCamera_destructor = ffi.cast(
        'void(__thiscall*)(SCCamera*)',
        sampapi.GetAddress(0x9FDB0)
    )
    
    local function CCamera_new(...)
        local obj = ffi.gc(ffi.new('struct SCCamera[1]'), CCamera_destructor)
        CCamera_constructor(obj, ...)
        return obj
    end
    
    local SCCamera_mt = {
        Fade = ffi.cast(
            'void(__thiscall*)(SCCamera*, BOOL)',
            sampapi.GetAddress(0x9D280)
        ),
    
        GetMatrix = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCMatrix*)',
            sampapi.GetAddress(0x9D2A0)
        ),
    
        SetMatrix = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCMatrix)',
            sampapi.GetAddress(0x9D320)
        ),
    
        TakeControl = ffi.cast(
            'void(__thiscall*)(SCCamera*, struct CEntity*, short, short)',
            sampapi.GetAddress(0x9D3B0)
        ),
    
        SetMoveVector = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)',
            sampapi.GetAddress(0x9D3D0)
        ),
    
        SetTrackVector = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCVector*, SCVector*, int, bool)',
            sampapi.GetAddress(0x9D440)
        ),
    
        Attach = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCEntity*)',
            sampapi.GetAddress(0x9D4A0)
        ),
    
        SetToOwner = ffi.cast(
            'void(__thiscall*)(SCCamera*)',
            sampapi.GetAddress(0x9D4F0)
        ),
    
        GetDistanceToPoint = ffi.cast(
            'float(__thiscall*)(SCCamera*, SCVector*)',
            sampapi.GetAddress(0x9D540)
        ),
    
        Restore = ffi.cast(
            'void(__thiscall*)(SCCamera*)',
            sampapi.GetAddress(0x9D580)
        ),
    
        Set = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCVector, SCVector)',
            sampapi.GetAddress(0x9D5C0)
        ),
    
        PointAt = ffi.cast(
            'void(__thiscall*)(SCCamera*, SCVector, int)',
            sampapi.GetAddress(0x9D620)
        ),
    
        Detach = ffi.cast(
            'void(__thiscall*)(SCCamera*)',
            sampapi.GetAddress(0x9D670)
        ),
    }
    
    mt.set_handler('struct SCCamera', '__index', SCCamera_mt)
    
    return {
        new = CCamera_new,
    }
end

MODULES['v03dl.CChat'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CChat
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v03dl.CFonts'
    
    shared.ffi.cdef[[
    enum SEntryType {
        ENTRY_TYPE_NONE = 0,
        ENTRY_TYPE_CHAT = 2,
        ENTRY_TYPE_INFO = 4,
        ENTRY_TYPE_DEBUG = 8,
    };
    typedef enum SEntryType SEntryType;
    
    enum SDisplayMode {
        DISPLAY_MODE_OFF = 0,
        DISPLAY_MODE_NOSHADOW = 1,
        DISPLAY_MODE_NORMAL = 2,
    };
    typedef enum SDisplayMode SDisplayMode;
    
    enum {
        MAX_MESSAGES = 100,
    };
    
    typedef struct SChatEntry SChatEntry;
    #pragma pack(push, 1)
    struct SChatEntry {
        int m_timestamp;
        char m_szPrefix[28];
        char m_szText[144];
        char unused[64];
        int m_nType;
        D3DCOLOR m_textColor;
        D3DCOLOR m_prefixColor;
    };
    #pragma pack(pop)
    
    typedef struct SCChat SCChat;
    #pragma pack(push, 1)
    struct SCChat {
        unsigned int m_nPageSize;
        char* m_szLastMessage;
        int m_nMode;
        bool m_bTimestamps;
        BOOL m_bDoesLogExist;
        char m_szLogPath[261];
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        struct CDXUTScrollBar* m_pScrollbar;
        D3DCOLOR m_textColor;
        D3DCOLOR m_infoColor;
        D3DCOLOR m_debugColor;
        long int m_nWindowBottom;
        SChatEntry m_entry[100];
        SCFonts* m_pFontRenderer;
        struct ID3DXSprite* m_pTextSprite;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
        BOOL m_bRenderToSurface;
        struct ID3DXRenderToSurface* m_pRenderToSurface;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        int pad_[2];
        BOOL m_bRedraw;
        long int m_nScrollbarPos;
        long int m_nCharHeight;
        long int m_nTimestampWidth;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SChatEntry', 0xFC)
    shared.validate_size('struct SCChat', 0x63EA)
    
    local function RefChat()
        return ffi.cast('SCChat**', sampapi.GetAddress(0x2ACA10))
    end
    
    local CChat_constructor = ffi.cast(
        'void(__thiscall*)(SCChat*, IDirect3DDevice9*, SCFonts*, const char*)',
        sampapi.GetAddress(0x67DF0)
    )
    
    local function CChat_new(...)
        local obj = ffi.new('struct SCChat[1]')
        CChat_constructor(obj, ...)
        return obj
    end
    
    local SCChat_mt = {
        GetMode = ffi.cast(
            'int(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x60D30)
        ),
    
        SwitchMode = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x60D40)
        ),
    
        RecalcFontSize = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66B90)
        ),
    
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66C10)
        ),
    
        UpdateScrollbar = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66C70)
        ),
    
        SetPageSize = ffi.cast(
            'void(__thiscall*)(SCChat*, int)',
            sampapi.GetAddress(0x66D10)
        ),
    
        PageUp = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66D40)
        ),
    
        PageDown = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66DA0)
        ),
    
        ScrollToBottom = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66E00)
        ),
    
        Scroll = ffi.cast(
            'void(__thiscall*)(SCChat*, int)',
            sampapi.GetAddress(0x66E30)
        ),
    
        FilterOutInvalidChars = ffi.cast(
            'void(__thiscall*)(SCChat*, char*)',
            sampapi.GetAddress(0x66E90)
        ),
    
        PushBack = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x66EC0)
        ),
    
        RenderEntry = ffi.cast(
            'void(__thiscall*)(SCChat*, const char*, SCRect, D3DCOLOR)',
            sampapi.GetAddress(0x66EE0)
        ),
    
        Log = ffi.cast(
            'void(__thiscall*)(SCChat*, int, const char*, const char*)',
            sampapi.GetAddress(0x67240)
        ),
    
        ResetDialogControls = ffi.cast(
            'void(__thiscall*)(SCChat*, CDXUTDialog*)',
            sampapi.GetAddress(0x67310)
        ),
    
        Render = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x673B0)
        ),
    
        AddEntry = ffi.cast(
            'void(__thiscall*)(SCChat*, int, const char*, const char*, D3DCOLOR, D3DCOLOR)',
            sampapi.GetAddress(0x67650)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x67870)
        ),
    
        RenderToSurface = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x67940)
        ),
    
        AddChatMessage = ffi.cast(
            'void(__thiscall*)(SCChat*, const char*, D3DCOLOR, const char*)',
            sampapi.GetAddress(0x67A90)
        ),
    
        AddMessage = ffi.cast(
            'void(__thiscall*)(SCChat*, D3DCOLOR, const char*)',
            sampapi.GetAddress(0x67BE0)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCChat*)',
            sampapi.GetAddress(0x67C40)
        ),
    }
    
    mt.set_handler('struct SCChat', '__index', SCChat_mt)
    
    return {
        RefChat = RefChat,
        new = CChat_new,
    }
end

MODULES['v03dl.CChatBubble'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CChatBubble
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SPlayer SPlayer;
    
    #pragma pack(push, 1)
    struct SPlayer {
        BOOL m_bExists;
        char m_szText[256];
        int m_creationTick;
        int m_lifeSpan;
        D3DCOLOR m_color;
        float m_fDrawDistance;
        int m_nMaxLineLength;
    };
    #pragma pack(pop)
    
    typedef struct SCChatBubble SCChatBubble;
    
    #pragma pack(push, 1)
    struct SCChatBubble {
        SPlayer m_player[1004];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPlayer', 0x118)
    shared.validate_size('struct SCChatBubble', 0x44A20)
    
    local CChatBubble_constructor = ffi.cast(
        'void(__thiscall*)(SCChatBubble*)',
        sampapi.GetAddress(0x66860)
    )
    
    local function CChatBubble_new(...)
        local obj = ffi.new('struct SCChatBubble[1]')
        CChatBubble_constructor(obj, ...)
        return obj
    end
    
    local SCChatBubble_mt = {
        Add = ffi.cast(
            'void(__thiscall*)(SCChatBubble*, ID, const char*, D3DCOLOR, float, int)',
            sampapi.GetAddress(0x66890)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCChatBubble*)',
            sampapi.GetAddress(0x66950)
        ),
    }
    
    mt.set_handler('struct SCChatBubble', '__index', SCChatBubble_mt)
    
    local function RefChatBubble()
        return ffi.cast('SCChatBubble**', sampapi.GetAddress(0x2ACA08))
    end
    
    return {
        new = CChatBubble_new,
        RefChatBubble = RefChatBubble,
    }
end

MODULES['v03dl.CConfig'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CConfig
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ENTRIES = 512,
        MAX_ENTRY_NAME = 40,
    };
    
    enum SValueType {
        VALUE_TYPE_NONE = 0,
        VALUE_TYPE_INT = 1,
        VALUE_TYPE_STRING = 2,
        VALUE_TYPE_FLOAT = 3,
    };
    typedef enum SValueType SValueType;
    
    typedef struct SConfigEntry SConfigEntry;
    
    #pragma pack(push, 1)
    struct SConfigEntry {
        char m_szName[41];
        BOOL m_bReadOnly;
        int m_nType;
        int m_nValue;
        float m_fValue;
        char* m_szValue;
    };
    #pragma pack(pop)
    
    typedef struct SCConfig SCConfig;
    
    #pragma pack(push, 1)
    struct SCConfig {
        SConfigEntry m_entry[512];
        BOOL m_bNotEmpty[512];
        char m_szFilename[261];
        int m_nFirstFree;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SConfigEntry', 0x3D)
    shared.validate_size('struct SCConfig', 0x8309)
    
    local CConfig_constructor = ffi.cast(
        'void(__thiscall*)(SCConfig*, const char*)',
        sampapi.GetAddress(0x65E60)
    )
    
    local CConfig_destructor = ffi.cast(
        'void(__thiscall*)(SCConfig*)',
        sampapi.GetAddress(0x65680)
    )
    
    local function CConfig_new(...)
        local obj = ffi.gc(ffi.new('struct SCConfig[1]'), CConfig_destructor)
        CConfig_constructor(obj, ...)
        return obj
    end
    
    local SCConfig_mt = {
        FindFirstFree = ffi.cast(
            'void(__thiscall*)(SCConfig*)',
            sampapi.GetAddress(0x656C0)
        ),
    
        GetIndex = ffi.cast(
            'int(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x65710)
        ),
    
        DoesExist = ffi.cast(
            'bool(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x65D30)
        ),
    
        CreateEntry = ffi.cast(
            'int(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x657B0)
        ),
    
        GetIntValue = ffi.cast(
            'int(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x65890)
        ),
    
        GetStringValue = ffi.cast(
            'const char*(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x658C0)
        ),
    
        GetFloatValue = ffi.cast(
            'float(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x658F0)
        ),
    
        Free = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x65920)
        ),
    
        GetValueType = ffi.cast(
            'int(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x65980)
        ),
    
        GetEntry = ffi.cast(
            'SConfigEntry*(__thiscall*)(SCConfig*, int)',
            sampapi.GetAddress(0x659B0)
        ),
    
        GetType = ffi.cast(
            'int(__thiscall*)(SCConfig*, const char*)',
            sampapi.GetAddress(0x659E0)
        ),
    
        Save = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*)',
            sampapi.GetAddress(0x65A50)
        ),
    
        WriteIntValue = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*, const char*, int, BOOL)',
            sampapi.GetAddress(0x65B00)
        ),
    
        WriteStringValue = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*, const char*, const char*, BOOL)',
            sampapi.GetAddress(0x65B60)
        ),
    
        WriteFloatValue = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*, const char*, float, BOOL)',
            sampapi.GetAddress(0x65C00)
        ),
    
        Write = ffi.cast(
            'void(__thiscall*)(SCConfig*, const char*, char*)',
            sampapi.GetAddress(0x65C60)
        ),
    
        Load = ffi.cast(
            'BOOL(__thiscall*)(SCConfig*)',
            sampapi.GetAddress(0x65CF0)
        ),
    }
    
    mt.set_handler('struct SCConfig', '__index', SCConfig_mt)
    
    local function RefConfig()
        return ffi.cast('SCConfig**', sampapi.GetAddress(0x2ACA0C))
    end
    
    return {
        new = CConfig_new,
        RefConfig = RefConfig,
    }
end

MODULES['v03dl.CDeathWindow'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CDeathWindow
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum {
        MAX_DEATHMESSAGES = 5,
    };
    
    typedef struct SCDeathWindow SCDeathWindow;
    
    #pragma pack(push, 1)
    struct SCDeathWindow {
        BOOL m_bEnabled;
    
        struct {
            char m_szKiller[25];
            char m_szVictim[25];
            D3DCOLOR m_killerColor;
            D3DCOLOR m_victimColor;
            char m_nWeapon;
        } m_entry[5];
    
        int m_nLongestNickWidth;
        int m_position[2];
    
        struct ID3DXFont* m_pFont;
        struct ID3DXFont* m_pWeaponFont1;
        struct ID3DXFont* m_pWeaponFont2;
        struct ID3DXSprite* m_pSprite;
        struct IDirect3DDevice9* m_pDevice;
    
        BOOL m_bAuxFontInited;
    
        struct ID3DXFont* m_pAuxFont1;
        struct ID3DXFont* m_pAuxFont2;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCDeathWindow', 0x157)
    
    local CDeathWindow_constructor = ffi.cast(
        'void(__thiscall*)(SCDeathWindow*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6A650)
    )
    
    local CDeathWindow_destructor = ffi.cast(
        'void(__thiscall*)(SCDeathWindow*)',
        sampapi.GetAddress(0x69B40)
    )
    
    local function CDeathWindow_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCDeathWindow[1]'),
            CDeathWindow_destructor
        )
    
        CDeathWindow_constructor(obj, ...)
        return obj
    end
    
    local SCDeathWindow_mt = {
        InitializeAuxFonts = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*)',
            sampapi.GetAddress(0x69BB0)
        ),
    
        PushBack = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*)',
            sampapi.GetAddress(0x69C20)
        ),
    
        DrawText = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR, int)',
            sampapi.GetAddress(0x69C40)
        ),
    
        DrawWeaponSprite = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*, const char*, SCRect, D3DCOLOR)',
            sampapi.GetAddress(0x69D40)
        ),
    
        GetWeaponSpriteRectSize = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*, void*)',
            sampapi.GetAddress(0x69DD0)
        ),
    
        GetWeaponSpriteId = ffi.cast(
            'const char*(__thiscall*)(SCDeathWindow*, char)',
            sampapi.GetAddress(0x69E50)
        ),
    
        ResetFonts = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*)',
            sampapi.GetAddress(0x6A150)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*)',
            sampapi.GetAddress(0x6A2E0)
        ),
    
        AddEntry = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)',
            sampapi.GetAddress(0x6A5D0)
        ),
    
        AddMessage = ffi.cast(
            'void(__thiscall*)(SCDeathWindow*, const char*, const char*, D3DCOLOR, D3DCOLOR, char)',
            sampapi.GetAddress(0x6A6B0)
        ),
    }
    
    mt.set_handler('struct SCDeathWindow', '__index', SCDeathWindow_mt)
    
    local function RefDeathWindow()
        return ffi.cast('SCDeathWindow**', sampapi.GetAddress(0x26EB88))
    end
    
    return {
        new = CDeathWindow_new,
        RefDeathWindow = RefDeathWindow,
    }
end

MODULES['v03dl.CDialog'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CDialog
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    enum SDialogType {
        DIALOG_MESSAGEBOX = 0,
        DIALOG_INPUT = 1,
        DIALOG_LIST = 2,
        DIALOG_PASSWORD = 3,
        DIALOG_TABLIST = 4,
        DIALOG_HEADERSLIST = 5,
    };
    typedef enum SDialogType SDialogType;
    
    typedef struct SCDialog SCDialog;
    
    #pragma pack(push, 1)
    struct SCDialog {
        struct IDirect3DDevice9* m_pDevice;
        unsigned long m_position[2];
        unsigned long m_size[2];
        unsigned long m_buttonOffset[2];
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListbox;
        struct CDXUTIMEEditBox* m_pEditbox;
        BOOL m_bIsActive;
        int m_nType;
        int m_nId;
        char* m_szText;
        unsigned long m_textSize[2];
        char m_szCaption[65];
        BOOL m_bServerside;
    };
    #pragma pack(pop)
    ]]
    
    local CDialog_constructor = ffi.cast(
        'void(__thiscall*)(SCDialog*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6EEC0)
    )
    
    local function CDialog_new(...)
        local obj = ffi.new('struct SCDialog[1]')
        CDialog_constructor(obj, ...)
        return obj
    end
    
    local SCDialog_mt = {
        GetScreenRect = ffi.cast(
            'void(__thiscall*)(SCDialog*, SCRect*)',
            sampapi.GetAddress(0x6F0F0)
        ),
    
        GetTextScreenLength = ffi.cast(
            'int(__thiscall*)(SCDialog*, const char*)',
            sampapi.GetAddress(0x6F120)
        ),
    
        Hide = ffi.cast(
            'void(__thiscall*)(SCDialog*)',
            sampapi.GetAddress(0x6F2A0)
        ),
    
        ResetDialogControls = ffi.cast(
            'void(__thiscall*)(SCDialog*, CDXUTDialog*)',
            sampapi.GetAddress(0x6F460)
        ),
    
        Show = ffi.cast(
            'void(__thiscall*)(SCDialog*, int, int, const char*, const char*, const char*, const char*, BOOL)',
            sampapi.GetAddress(0x6FA50)
        ),
    
        Close = ffi.cast(
            'void(__thiscall*)(SCDialog*, char)',
            sampapi.GetAddress(0x700D0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCDialog*)',
            sampapi.GetAddress(0x6F2D0)
        ),
    }
    
    mt.set_handler('struct SCDialog', '__index', SCDialog_mt)
    
    local function RefDialog()
        return ffi.cast('SCDialog**', sampapi.GetAddress(0x2AC9E0))
    end
    
    return {
        new = CDialog_new,
        RefDialog = RefDialog,
    }
end

MODULES['v03dl.CEntity'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CEntity
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        Special thanks:
            SAMemory (https://www.blast.hk/threads/20472/) for implementing the basic functions.
            SAMP-API (https://github.com/BlastHackNet/SAMP-API) for the structures and addresses.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCEntity SCEntity;
    
    struct CEntity;
    struct RwObject;
    
    #pragma pack(push, 1)
    struct SCEntity {
        void** m_lpVtbl;
        char pad_4[60];
        struct CEntity* m_pGameEntity;
        GTAREF m_handle;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCEntity', 0x48)
    
    local CEntity_constructor = ffi.cast(
        'void(__thiscall*)(SCEntity*)',
        sampapi.GetAddress(0x9BCE0)
    )
    
    local function CEntity_new(...)
        local obj = ffi.new('struct SCEntity[1]')
        CEntity_constructor(obj, ...)
        return obj
    end
    
    local SCEntity_mt = {
        GetMatrix = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCMatrix*)',
            sampapi.GetAddress(0x9E950)
        ),
    
        SetMatrix = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCMatrix)',
            sampapi.GetAddress(0x9EA00)
        ),
    
        GetSpeed = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector*)',
            sampapi.GetAddress(0x9EB20)
        ),
    
        SetSpeed = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector)',
            sampapi.GetAddress(0x9EB50)
        ),
    
        GetTurnSpeed = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector*)',
            sampapi.GetAddress(0x9EC70)
        ),
    
        SetTurnSpeed = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector)',
            sampapi.GetAddress(0x9ECA0)
        ),
    
        ApplyTurnSpeed = ffi.cast(
            'void(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9ECD0)
        ),
    
        GetDistanceFromCentreOfMassToBaseOfModel = ffi.cast(
            'float(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9ECF0)
        ),
    
        GetBoundCentre = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector*)',
            sampapi.GetAddress(0x9ED30)
        ),
    
        SetModelIndex = ffi.cast(
            'void(__thiscall*)(SCEntity*, int)',
            sampapi.GetAddress(0x9ED90)
        ),
    
        GetModelIndex = ffi.cast(
            'int(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9EE70)
        ),
    
        Teleport = ffi.cast(
            'void(__thiscall*)(SCEntity*, SCVector)',
            sampapi.GetAddress(0x9EE80)
        ),
    
        GetDistanceToLocalPlayer = ffi.cast(
            'float(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9EF00)
        ),
    
        GetDistanceToCamera = ffi.cast(
            'float(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9EFD0)
        ),
    
        GetDistanceToPoint = ffi.cast(
            'float(__thiscall*)(SCEntity*, SCVector)',
            sampapi.GetAddress(0x9F0F0)
        ),
    
        DoesExist = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9F210)
        ),
    
        EnforceWorldBoundries = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*, float, float, float, float)',
            sampapi.GetAddress(0x9F260)
        ),
    
        HasExceededWorldBoundries = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*, float, float, float, float)',
            sampapi.GetAddress(0x9F400)
        ),
    
        GetEulerInverted = ffi.cast(
            'void(__thiscall*)(SCEntity*, float*, float*, float*)',
            sampapi.GetAddress(0x9F730)
        ),
    
        IsIgnored = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9FB20)
        ),
    
        IsStationary = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9FC20)
        ),
    
        GetCollisionFlag = ffi.cast(
            'BOOL(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9F4A0)
        ),
    
        SetCollisionFlag = ffi.cast(
            'void(__thiscall*)(SCEntity*, BOOL)',
            sampapi.GetAddress(0x9F470)
        ),
    
        GetRwObject = ffi.cast(
            'struct RwObject*(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9F8A0)
        ),
    
        DeleteRwObject = ffi.cast(
            'void(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9F9F0)
        ),
    
        UpdateRwFrame = ffi.cast(
            'void(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9EAC0)
        ),
    
        GetDistanceToLocalPlayerNoHeight = ffi.cast(
            'float(__thiscall*)(SCEntity*)',
            sampapi.GetAddress(0x9F030)
        ),
    
        SetCollisionProcessed = ffi.cast(
            'void(__thiscall*)(SCEntity*, BOOL)',
            sampapi.GetAddress(0x9F4C0)
        ),
    }
    
    mt.set_handler('struct SCEntity', '__index', SCEntity_mt)
    
    return {
        new = CEntity_new,
    }
end

MODULES['v03dl.CFont'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CFont
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct ID3DXFont ID3DXFont;
    typedef struct SCFont SCFont;
    
    #pragma pack(push, 1)
    struct SCFont {
        void** m_lpVtbl;
        ID3DXFont* m_pFont;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFont', 0x8)
    
    local CFont_constructor = ffi.cast(
        'void(__thiscall*)(SCFont*)',
        sampapi.GetAddress(0x6B8D0)
    )
    
    local function CFont_new()
        local obj = ffi.new('struct SCFont[1]')
        CFont_constructor(obj)
        return obj
    end
    
    -- Inline CFont(ID3DXFont* pFont) constructor.
    local function CFont_newWithFont(pFont)
        local obj = ffi.new('struct SCFont[1]')
    
        obj[0].m_lpVtbl = ffi.cast(
            'void**',
            sampapi.GetAddress(0xEA410)
        )
    
        obj[0].m_pFont = pFont
    
        return obj
    end
    
    return {
        new = CFont_new,
        newWithFont = CFont_newWithFont,
    }
end

MODULES['v03dl.CFonts'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CFonts
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v03dl.CFont'
    
    shared.ffi.cdef[[
    typedef struct ID3DXSprite ID3DXSprite;
    typedef struct IDirect3DDevice9 IDirect3DDevice9;
    
    typedef struct SCFonts SCFonts;
    
    #pragma pack(push, 1)
    struct SCFonts {
        SCFont* m_pFont;
        SCFont* m_pLittleFont;
        SCFont* m_pShadow;
        SCFont* m_pLittleShadow;
        SCFont* m_pLicensePlateFont;
        ID3DXSprite* m_pDefaultSprite;
        IDirect3DDevice9* m_pDevice;
        char* m_szTempBuffer;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCFonts', 0x20)
    
    local function RefFontRenderer()
        return ffi.cast(
            'SCFonts**',
            sampapi.GetAddress(0x2ACA2C)
        )
    end
    
    local CFonts_constructor = ffi.cast(
        'void(__thiscall*)(SCFonts*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6B530)
    )
    
    local CFonts_destructor = ffi.cast(
        'void(__thiscall*)(SCFonts*)',
        sampapi.GetAddress(0x6AB40)
    )
    
    local function CFonts_new(pDevice)
        local obj = ffi.gc(
            ffi.new('struct SCFonts[1]'),
            CFonts_destructor
        )
    
        CFonts_constructor(obj, pDevice)
        return obj
    end
    
    local SCFonts_mt = {
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCFonts*)',
            sampapi.GetAddress(0x6ABC0)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCFonts*)',
            sampapi.GetAddress(0x6AC00)
        ),
    
        GetTextScreenSize = ffi.cast(
            'void(__thiscall*)(SCFonts*, void*, const char*, int)',
            sampapi.GetAddress(0x6AC40)
        ),
    
        GetLittleTextScreenSize = ffi.cast(
            'void(__thiscall*)(SCFonts*, void*, const char*, int)',
            sampapi.GetAddress(0x6ACF0)
        ),
    
        DrawText = ffi.cast(
            'void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, D3DCOLOR, BOOL)',
            sampapi.GetAddress(0x6ADA0)
        ),
    
        DrawLittleText = ffi.cast(
            'void(__thiscall*)(SCFonts*, ID3DXSprite*, const char*, SCRect, int, D3DCOLOR, BOOL)',
            sampapi.GetAddress(0x6AF20)
        ),
    
        DrawLicensePlateText = ffi.cast(
            'void(__thiscall*)(SCFonts*, const char*, SCRect, D3DCOLOR)',
            sampapi.GetAddress(0x6B090)
        ),
    
        Reset = ffi.cast(
            'void(__thiscall*)(SCFonts*)',
            sampapi.GetAddress(0x6B320)
        ),
    }
    
    mt.set_handler('struct SCFonts', '__index', SCFonts_mt)
    
    return {
        RefFontRenderer = RefFontRenderer,
        new = CFonts_new,
    }
end

MODULES['v03dl.CGame'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CGame
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v03dl.CPed'
    shared.require 'v03dl.CObject'
    shared.require 'v03dl.CVehicle'
    shared.require 'v03dl.CAudio'
    shared.require 'v03dl.CCamera'
    
    shared.ffi.cdef[[
    enum SCursorMode {
        CURSOR_NONE = 0,
        CURSOR_LOCKKEYS_NOCURSOR = 1,
        CURSOR_LOCKCAMANDCONTROL = 2,
        CURSOR_LOCKCAM = 3,
        CURSOR_LOCKCAM_NOCURSOR = 4,
    };
    typedef enum SCursorMode SCursorMode;
    
    typedef struct CWeaponInfo CWeaponInfo;
    typedef struct IDirect3DDevice9 IDirect3DDevice9;
    
    typedef struct SCGame SCGame;
    
    #pragma pack(push, 1)
    struct SCGame {
        SCAudio* m_pAudio;
        SCCamera* m_pCamera;
        SCPed* m_pPlayerPed;
    
        struct {
            SCVector m_position;
            SCVector m_size;
            BOOL m_bEnabled;
            GTAREF m_handle;
        } m_checkpoint;
    
        struct {
            SCVector m_currentPosition;
            SCVector m_nextPosition;
            float m_fSize;
            char m_nType;
            BOOL m_bEnabled;
            GTAREF m_marker;
            GTAREF m_handle;
        } m_racingCheckpoint;
    
        int m_nCursorMode;
        unsigned int m_nInputEnableWaitFrames;
        BOOL m_bClockEnabled;
        int field_61;
        BOOL m_bHeadMove;
        int m_nFrameLimiter;
        char field_6d;
        bool m_aKeepLoadedVehicleModels[212];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCGame', 0x142)
    
    local function RefGame()
        return ffi.cast(
            'SCGame**',
            sampapi.GetAddress(0x2ACA3C)
        )
    end
    
    local function RefGameTextMessage()
        return ffi.cast(
            'char**',
            sampapi.GetAddress(0x18E1CC)
        )
    end
    
    local function ArrayUsedPlayerSlots()
        return ffi.cast(
            'BOOL*',
            sampapi.GetAddress(0x18E1D8)
        )
    end
    
    local CGame_constructor = ffi.cast(
        'void(__thiscall*)(SCGame*)',
        sampapi.GetAddress(0x9FDC0)
    )
    
    local function CGame_new()
        local obj = ffi.new('struct SCGame[1]')
        CGame_constructor(obj)
        return obj
    end
    
    local SCGame_mt = {
        GetPlayerPed = ffi.cast(
            'SCPed*(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0x1010)
        ),
    
        FindGroundZ = ffi.cast(
            'float(__thiscall*)(SCGame*, SCVector)',
            sampapi.GetAddress(0xA0240)
        ),
    
        SetCursorMode = ffi.cast(
            'void(__thiscall*)(SCGame*, int, BOOL)',
            sampapi.GetAddress(0xA0530)
        ),
    
        InitGame = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA06D0)
        ),
    
        StartGame = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0720)
        ),
    
        IsMenuVisible = ffi.cast(
            'BOOL(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0760)
        ),
    
        IsStarted = ffi.cast(
            'BOOL(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0770)
        ),
    
        RequestModel = ffi.cast(
            'void(__thiscall*)(SCGame*, int, int)',
            sampapi.GetAddress(0xA0780)
        ),
    
        LoadRequestedModels = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA07A0)
        ),
    
        IsModelAvailable = ffi.cast(
            'BOOL(__thiscall*)(SCGame*, int)',
            sampapi.GetAddress(0xA07B0)
        ),
    
        ReleaseModel = ffi.cast(
            'void(__thiscall*)(SCGame*, int, bool)',
            sampapi.GetAddress(0xA07E0)
        ),
    
        SetWorldTime = ffi.cast(
            'void(__thiscall*)(SCGame*, char, char)',
            sampapi.GetAddress(0xA08F0)
        ),
    
        GetWorldTime = ffi.cast(
            'void(__thiscall*)(SCGame*, char*, char*)',
            sampapi.GetAddress(0xA0920)
        ),
    
        LetTimeGo = ffi.cast(
            'void(__thiscall*)(SCGame*, bool)',
            sampapi.GetAddress(0xA0940)
        ),
    
        SetWorldWeather = ffi.cast(
            'void(__thiscall*)(SCGame*, char)',
            sampapi.GetAddress(0xA0980)
        ),
    
        SetFrameLimiter = ffi.cast(
            'void(__thiscall*)(SCGame*, int)',
            sampapi.GetAddress(0xA09F0)
        ),
    
        SetMaxStats = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0A20)
        ),
    
        DisableTrainTraffic = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0A50)
        ),
    
        RefreshRenderer = ffi.cast(
            'void(__thiscall*)(SCGame*, float, float)',
            sampapi.GetAddress(0xA0A60)
        ),
    
        RequestAnimation = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA0A90)
        ),
    
        IsAnimationLoaded = ffi.cast(
            'BOOL(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA0AB0)
        ),
    
        ReleaseAnimation = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA0AD0)
        ),
    
        DisplayGameText = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*, int, int)',
            sampapi.GetAddress(0xA0B20)
        ),
    
        DeleteRacingCheckpoint = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0B80)
        ),
    
        CreateMarker = ffi.cast(
            'GTAREF(__thiscall*)(SCGame*, int, SCVector, int, int)',
            sampapi.GetAddress(0xA0BB0)
        ),
    
        DeleteMarker = ffi.cast(
            'void(__thiscall*)(SCGame*, GTAREF)',
            sampapi.GetAddress(0xA0CE0)
        ),
    
        GetCurrentInterior = ffi.cast(
            'char(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0D00)
        ),
    
        UpdateFarClippingPlane = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0D20)
        ),
    
        IncreasePlayerMoney = ffi.cast(
            'void(__thiscall*)(SCGame*, int)',
            sampapi.GetAddress(0xA0D90)
        ),
    
        GetPlayerMoney = ffi.cast(
            'int(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0DB0)
        ),
    
        GetWeaponName = ffi.cast(
            'const char*(__thiscall*)(SCGame*, int)',
            sampapi.GetAddress(0xA0DC0)
        ),
    
        CreatePickup = ffi.cast(
            'void(__thiscall*)(SCGame*, int, int, SCVector, GTAREF*)',
            sampapi.GetAddress(0xA1010)
        ),
    
        CreateWeaponPickup = ffi.cast(
            'GTAREF(__thiscall*)(SCGame*, int, int, SCVector)',
            sampapi.GetAddress(0xA10F0)
        ),
    
        GetDevice = ffi.cast(
            'IDirect3DDevice9*(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1190)
        ),
    
        Restart = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA11D0)
        ),
    
        GetWeaponInfo = ffi.cast(
            'CWeaponInfo*(__thiscall*)(SCGame*, int, int)',
            sampapi.GetAddress(0xA1200)
        ),
    
        SetWorldGravity = ffi.cast(
            'void(__thiscall*)(SCGame*, float)',
            sampapi.GetAddress(0xA1220)
        ),
    
        SetWantedLevel = ffi.cast(
            'void(__thiscall*)(SCGame*, char)',
            sampapi.GetAddress(0xA1240)
        ),
    
        SetNumberOfIntroTextLinesThisFrame = ffi.cast(
            'void(__thiscall*)(SCGame*, unsigned short)',
            sampapi.GetAddress(0xA1250)
        ),
    
        DrawGangZone = ffi.cast(
            'void(__thiscall*)(SCGame*, float*, char)',
            sampapi.GetAddress(0xA1260)
        ),
    
        EnableZoneDisplaying = ffi.cast(
            'void(__thiscall*)(SCGame*, bool)',
            sampapi.GetAddress(0xA1340)
        ),
    
        EnableStuntBonus = ffi.cast(
            'void(__thiscall*)(SCGame*, bool)',
            sampapi.GetAddress(0xA1360)
        ),
    
        LoadScene = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA13D0)
        ),
    
        GetUsedMemory = ffi.cast(
            'int(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA13F0)
        ),
    
        GetStreamingMemory = ffi.cast(
            'int(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1400)
        ),
    
        SetRequiredVehicleModels = ffi.cast(
            'void(__thiscall*)(SCGame*, unsigned char*)',
            sampapi.GetAddress(0xA1430)
        ),
    
        GetTimer = ffi.cast(
            'int(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1590)
        ),
    
        LoadAnimationsAndModels = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA16C0)
        ),
    
        LoadCollisionFile = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA19A0)
        ),
    
        LoadCullZone = ffi.cast(
            'void(__thiscall*)(SCGame*, const char*)',
            sampapi.GetAddress(0xA19C0)
        ),
    
        UsingGamepad = ffi.cast(
            'BOOL(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA19E0)
        ),
    
        DisableAutoAiming = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA19F0)
        ),
    
        EnableHUD = ffi.cast(
            'void(__thiscall*)(SCGame*, BOOL)',
            sampapi.GetAddress(0xA1BD0)
        ),
    
        SetCheckpoint = ffi.cast(
            'void(__thiscall*)(SCGame*, SCVector*, SCVector*)',
            sampapi.GetAddress(0xA1C00)
        ),
    
        CreateRacingCheckpoint = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1CC0)
        ),
    
        ProcessCheckpoints = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1D40)
        ),
    
        ResetMoney = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1EE0)
        ),
    
        SetRacingCheckpoint = ffi.cast(
            'void(__thiscall*)(SCGame*, int, SCVector*, SCVector*, float)',
            sampapi.GetAddress(0xA1F20)
        ),
    
        EnableRadar = ffi.cast(
            'void(__thiscall*)(SCGame*, BOOL)',
            sampapi.GetAddress(0xA0B00)
        ),
    
        GetWindowHandle = ffi.cast(
            'void*(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0x2D40)
        ),
    
        GetAudio = ffi.cast(
            'SCAudio*(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0x2D50)
        ),
    
        GetCamera = ffi.cast(
            'SCCamera*(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0x2D60)
        ),
    
        DoesHeadMoves = ffi.cast(
            'BOOL(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0x2D70)
        ),
    
        EnableClock = ffi.cast(
            'void(__thiscall*)(SCGame*, bool)',
            sampapi.GetAddress(0xA1280)
        ),
    
        Sleep = ffi.cast(
            'void(__thiscall*)(SCGame*, int, int)',
            sampapi.GetAddress(0x9FED0)
        ),
    
        CreatePed = ffi.cast(
            'SCPed*(__thiscall*)(SCGame*, int, SCVector, float, int, int)',
            sampapi.GetAddress(0x9FF50)
        ),
    
        RemovePed = ffi.cast(
            'BOOL(__thiscall*)(SCGame*, SCPed*)',
            sampapi.GetAddress(0xA0050)
        ),
    
        CreateVehicle = ffi.cast(
            'SCVehicle*(__thiscall*)(SCGame*, int, SCVector, float, BOOL)',
            sampapi.GetAddress(0xA0090)
        ),
    
        CreateObject = ffi.cast(
            'SCObject*(__thiscall*)(SCGame*, int, SCVector, SCVector, float, char, char)',
            sampapi.GetAddress(0xA0170)
        ),
    
        ProcessInputEnabling = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA0410)
        ),
    
        ProcessFrameLimiter = ffi.cast(
            'void(__thiscall*)(SCGame*)',
            sampapi.GetAddress(0xA1A30)
        ),
    }
    
    mt.set_handler('struct SCGame', '__index', SCGame_mt)
    
    return {
        RefGame = RefGame,
        new = CGame_new,
        RefGameTextMessage = RefGameTextMessage,
        ArrayUsedPlayerSlots = ArrayUsedPlayerSlots,
    }
end

MODULES['v03dl.CGangZonePool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CGangZonePool
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SGangZone SGangZone;
    typedef struct SCGangZonePool SCGangZonePool;
    
    #pragma pack(push, 1)
    struct SGangZone {
        struct {
            float left;
            float bottom;
            float right;
            float top;
        } m_rect;
    
        D3DCOLOR m_color;
        D3DCOLOR m_altColor;
    };
    
    enum {
        MAX_GANGZONES = 1024,
    };
    
    struct SCGangZonePool {
        SGangZone* m_pObject[MAX_GANGZONES];
        BOOL m_bNotEmpty[MAX_GANGZONES];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SGangZone', 0x18)
    shared.validate_size('struct SCGangZonePool', 0x2000)
    
    local CGangZonePool_constructor = ffi.cast(
        'void(__thiscall*)(SCGangZonePool*)',
        sampapi.GetAddress(0x2150)
    )
    
    local CGangZonePool_destructor = ffi.cast(
        'void(__thiscall*)(SCGangZonePool*)',
        sampapi.GetAddress(0x2180)
    )
    
    local function CGangZonePool_new()
        local obj = ffi.gc(
            ffi.new('struct SCGangZonePool[1]'),
            CGangZonePool_destructor
        )
    
        CGangZonePool_constructor(obj)
        return obj
    end
    
    local SCGangZonePool_mt = {
        Create = ffi.cast(
            'void(__thiscall*)(SCGangZonePool*, ID, float, float, float, float, D3DCOLOR)',
            sampapi.GetAddress(0x21B0)
        ),
    
        StartFlashing = ffi.cast(
            'void(__thiscall*)(SCGangZonePool*, ID, D3DCOLOR)',
            sampapi.GetAddress(0x2230)
        ),
    
        StopFlashing = ffi.cast(
            'void(__thiscall*)(SCGangZonePool*, ID)',
            sampapi.GetAddress(0x2250)
        ),
    
        Delete = ffi.cast(
            'void(__thiscall*)(SCGangZonePool*, ID)',
            sampapi.GetAddress(0x2270)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCGangZonePool*)',
            sampapi.GetAddress(0x22A0)
        ),
    }
    
    mt.set_handler('struct SCGangZonePool', '__index', SCGangZonePool_mt)
    
    return {
        new = CGangZonePool_new,
    }
end

MODULES['v03dl.CHelpDialog'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CHelpDialog
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCHelpDialog SCHelpDialog;
    
    #pragma pack(push, 1)
    struct SCHelpDialog {
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCHelpDialog', 0x4)
    
    local CHelpDialog_constructor = ffi.cast(
        'void(__thiscall*)(SCHelpDialog*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6B566)
    )
    
    local function CHelpDialog_new(...)
        local obj = ffi.new('struct SCHelpDialog[1]')
        CHelpDialog_constructor(obj, ...)
        return obj
    end
    
    local SCHelpDialog_mt = {
        Show = ffi.cast(
            'void(__thiscall*)(SCHelpDialog*)',
            sampapi.GetAddress(0x6B570)
        ),
    }
    
    mt.set_handler('struct SCHelpDialog', '__index', SCHelpDialog_mt)
    
    local function RefHelpDialog()
        return ffi.cast(
            'SCHelpDialog**',
            sampapi.GetAddress(0x2ACA04)
        )
    end
    
    return {
        new = CHelpDialog_new,
        RefHelpDialog = RefHelpDialog,
    }
end

MODULES['v03dl.CHttpClient'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CHttpClient
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        RECEIVE_BUFFER_SIZE = 4096,
    };
    
    enum SRequestType {
        GET = 1,
        POST = 2,
        HEAD = 3,
    };
    typedef enum SRequestType SRequestType;
    
    typedef struct SRequest SRequest;
    #pragma pack(push, 1)
    struct SRequest {
        unsigned short m_nPort;
        int m_nType;
        char* m_szHost;
        char* m_szFile;
        char* m_szData;
        char* m_szReferer;
    };
    #pragma pack(pop)
    
    enum SContentType {
        CONTENT_UNKNOWN = 0,
        CONTENT_TEXT = 1,
        CONTENT_HTML = 2,
    };
    typedef enum SContentType SContentType;
    
    typedef struct SResponse SResponse;
    #pragma pack(push, 1)
    struct SResponse {
        char* m_szHeader;
        char* m_szResponse;
        unsigned int m_nHeaderLen;
        unsigned int m_nResponseLen;
        unsigned int m_nResponseCode;
        unsigned int m_nContentType;
    };
    #pragma pack(pop)
    
    enum SErrorCode {
        ERROR_SUCCESS = 0,
        ERROR_BAD_HOST = 1,
        ERROR_NO_SOCKET = 2,
        ERROR_CANNOT_CONNECT = 3,
        ERROR_CANNOT_WRITE = 4,
        ERROR_TOO_BIG_CONTENT = 5,
        ERROR_INCORRECT_RESPONSE = 6,
    };
    typedef enum SErrorCode SErrorCode;
    
    typedef struct SCHttpClient SCHttpClient;
    #pragma pack(push, 1)
    struct SCHttpClient {
        int m_nSocket;
        SRequest m_request;
        SResponse m_response;
        SErrorCode m_error;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SRequest', 0x16)
    shared.validate_size('struct SResponse', 0x18)
    shared.validate_size('struct SCHttpClient', 0x36)
    
    local CHttpClient_constructor = ffi.cast(
        'void(__thiscall*)(SCHttpClient*)',
        sampapi.GetAddress(0x2310)
    )
    
    local CHttpClient_destructor = ffi.cast(
        'void(__thiscall*)(SCHttpClient*)',
        sampapi.GetAddress(0x2370)
    )
    
    local function CHttpClient_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCHttpClient[1]'),
            CHttpClient_destructor
        )
        CHttpClient_constructor(obj, ...)
        return obj
    end
    
    local SCHttpClient_mt = {
        GetHeaderValue = ffi.cast(
            'bool(__thiscall*)(SCHttpClient*, const char*, char*, int)',
            sampapi.GetAddress(0x23E0)
        ),
    
        InitializeRequest = ffi.cast(
            'void(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)',
            sampapi.GetAddress(0x24E0)
        ),
    
        HandleEntity = ffi.cast(
            'void(__thiscall*)(SCHttpClient*)',
            sampapi.GetAddress(0x26B0)
        ),
    
        Connect = ffi.cast(
            'bool(__thiscall*)(SCHttpClient*, const char*, int)',
            sampapi.GetAddress(0x29D0)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCHttpClient*)',
            sampapi.GetAddress(0x2A90)
        ),
    
        Disconnect = ffi.cast(
            'void(__thiscall*)(SCHttpClient*)',
            sampapi.GetAddress(0x2470)
        ),
    
        ProcessUrl = ffi.cast(
            'SErrorCode(__thiscall*)(SCHttpClient*, int, const char*, const char*, const char*)',
            sampapi.GetAddress(0x2C70)
        ),
    
        Send = ffi.cast(
            'bool(__thiscall*)(SCHttpClient*, const char*)',
            sampapi.GetAddress(0x2480)
        ),
    
        Receive = ffi.cast(
            'int(__thiscall*)(SCHttpClient*, char*, int)',
            sampapi.GetAddress(0x24C0)
        ),
    }
    
    mt.set_handler('struct SCHttpClient', '__index', SCHttpClient_mt)
    
    return {
        new = CHttpClient_new,
    }
end

MODULES['v03dl.CInput'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CInput
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    shared.require 'v03dl.Commands'
    
    shared.ffi.cdef[[
    enum {
        MAX_CLIENT_CMDS = 144,
        MAX_CMD_LENGTH = 32,
    };
    
    typedef struct SCInput SCInput;
    
    #pragma pack(push, 1)
    struct SCInput {
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pGameUi;
        struct CDXUTEditBox* m_pEditbox;
        CMDPROC m_pCommandProc[144];
        char m_szCommandName[144][33];
        int m_nCommandCount;
        BOOL m_bEnabled;
        char m_szInput[129];
        char m_szRecallBufffer[10][129];
        char m_szCurrentBuffer[129];
        int m_nCurrentRecall;
        int m_nTotalRecall;
        CMDPROC m_pDefaultCommand;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCInput', 0x1AFC)
    
    local function RefInputBox()
        return ffi.cast(
            'SCInput**',
            sampapi.GetAddress(0x2ACA14)
        )
    end
    
    local CInput_constructor = ffi.cast(
        'void(__thiscall*)(SCInput*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x68E10)
    )
    
    local function CInput_new(...)
        local obj = ffi.new('struct SCInput[1]')
        CInput_constructor(obj, ...)
        return obj
    end
    
    local SCInput_mt = {
        GetRect = ffi.cast(
            'void(__thiscall*)(SCInput*, SCRect*)',
            sampapi.GetAddress(0x68E80)
        ),
    
        Open = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x68EC0)
        ),
    
        Close = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x68FC0)
        ),
    
        AddRecall = ffi.cast(
            'void(__thiscall*)(SCInput*, const char*)',
            sampapi.GetAddress(0x69010)
        ),
    
        RecallUp = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x69070)
        ),
    
        RecallDown = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x690E0)
        ),
    
        EnableCursor = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x69130)
        ),
    
        GetCommandHandler = ffi.cast(
            'CMDPROC(__thiscall*)(SCInput*, const char*)',
            sampapi.GetAddress(0x69150)
        ),
    
        SetDefaultCommand = ffi.cast(
            'void(__thiscall*)(SCInput*, CMDPROC)',
            sampapi.GetAddress(0x691A0)
        ),
    
        AddCommand = ffi.cast(
            'void(__thiscall*)(SCInput*, const char*, CMDPROC)',
            sampapi.GetAddress(0x691B0)
        ),
    
        MsgProc = ffi.cast(
            'BOOL(__thiscall*)(SCInput*, int, int, int)',
            sampapi.GetAddress(0x69210)
        ),
    
        ResetDialogControls = ffi.cast(
            'void(__thiscall*)(SCInput*, CDXUTDialog*)',
            sampapi.GetAddress(0x69280)
        ),
    
        Send = ffi.cast(
            'void(__thiscall*)(SCInput*, const char*)',
            sampapi.GetAddress(0x69340)
        ),
    
        ProcessInput = ffi.cast(
            'void(__thiscall*)(SCInput*)',
            sampapi.GetAddress(0x69410)
        ),
    }
    
    mt.set_handler('struct SCInput', '__index', SCInput_mt)
    
    return {
        RefInputBox = RefInputBox,
        new = CInput_new,
    }
end

MODULES['v03dl.CLabel'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CLabel
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCLabel SCLabel;
    
    #pragma pack(push, 1)
    struct SCLabel {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLabel', 0x8)
    
    local CLabel_constructor = ffi.cast(
        'void(__thiscall*)(SCLabel*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6B5F0)
    )
    
    local CLabel_destructor = ffi.cast(
        'void(__thiscall*)(SCLabel*)',
        sampapi.GetAddress(0x6B610)
    )
    
    local function CLabel_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCLabel[1]'),
            CLabel_destructor
        )
        CLabel_constructor(obj, ...)
        return obj
    end
    
    local SCLabel_mt = {
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCLabel*)',
            sampapi.GetAddress(0x6B630)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCLabel*)',
            sampapi.GetAddress(0x6B640)
        ),
    
        HasNoObstacles = ffi.cast(
            'BOOL(__thiscall*)(SCLabel*, SCVector)',
            sampapi.GetAddress(0x6B650)
        ),
    
        Begin = ffi.cast(
            'void(__thiscall*)(SCLabel*)',
            sampapi.GetAddress(0x6B6B0)
        ),
    
        End = ffi.cast(
            'void(__thiscall*)(SCLabel*)',
            sampapi.GetAddress(0x6B6C0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCLabel*, SCVector*, const char*, D3DCOLOR, BOOL, bool)',
            sampapi.GetAddress(0x6B6D0)
        ),
    }
    
    mt.set_handler('struct SCLabel', '__index', SCLabel_mt)
    
    local function RefLabel()
        return ffi.cast(
            'SCLabel**',
            sampapi.GetAddress(0x2AC9EC)
        )
    end
    
    return {
        new = CLabel_new,
        RefLabel = RefLabel,
    }
end

MODULES['v03dl.CLabelPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CLabelPool
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STextLabel STextLabel;
    
    #pragma pack(push, 1)
    struct STextLabel {
        char* m_pText;
        D3DCOLOR m_color;
        SCVector m_position;
        float m_fDrawDistance;
        bool m_bBehindWalls;
        ID m_nAttachedToPlayer;
        ID m_nAttachedToVehicle;
    };
    #pragma pack(pop)
    
    enum {
        MAX_TEXT_LABELS = 2048,
    };
    
    typedef struct SCLabelPool SCLabelPool;
    
    #pragma pack(push, 1)
    struct SCLabelPool {
        STextLabel m_object[2048];
        BOOL m_bNotEmpty[2048];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STextLabel', 0x1D)
    shared.validate_size('struct SCLabelPool', 0x10800)
    
    local CLabelPool_constructor = ffi.cast(
        'void(__thiscall*)(SCLabelPool*)',
        sampapi.GetAddress(0x1190)
    )
    
    local CLabelPool_destructor = ffi.cast(
        'void(__thiscall*)(SCLabelPool*)',
        sampapi.GetAddress(0x15E0)
    )
    
    local function CLabelPool_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCLabelPool[1]'),
            CLabelPool_destructor
        )
        CLabelPool_constructor(obj, ...)
        return obj
    end
    
    local SCLabelPool_mt = {
        Create = ffi.cast(
            'void(__thiscall*)(SCLabelPool*, ID, const char*, D3DCOLOR, SCVector, float, bool, ID, ID)',
            sampapi.GetAddress(0x11D0)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCLabelPool*, ID)',
            sampapi.GetAddress(0x12E0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCLabelPool*)',
            sampapi.GetAddress(0x1350)
        ),
    }
    
    mt.set_handler('struct SCLabelPool', '__index', SCLabelPool_mt)
    
    return {
        new = CLabelPool_new,
    }
end

MODULES['v03dl.CLicensePlate'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CLicensePlate
    
    --[[
        Project: SAMP-API.lua
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        DEFAULT_PLATE_TEXT_COLOR = -297515920,
        DEFAULT_PLATE_BG_COLOR = -4278616,
    };
    
    typedef struct SCLicensePlate SCLicensePlate;
    
    #pragma pack(push, 1)
    struct SCLicensePlate {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXRenderToSurface* m_pRenderer;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DSurface9* m_pSurface;
        unsigned int m_displayMode[4];
        struct IDirect3DTexture9* m_pDefaultPlate;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCLicensePlate', 0x24)
    
    local CLicensePlate_constructor = ffi.cast(
        'void(__thiscall*)(SCLicensePlate*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x6D3F0)
    )
    
    local CLicensePlate_destructor = ffi.cast(
        'void(__thiscall*)(SCLicensePlate*)',
        sampapi.GetAddress(0x6D420)
    )
    
    local function CLicensePlate_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCLicensePlate[1]'),
            CLicensePlate_destructor
        )
        CLicensePlate_constructor(obj, ...)
        return obj
    end
    
    local SCLicensePlate_mt = {
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCLicensePlate*)',
            sampapi.GetAddress(0x6D1F0)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCLicensePlate*)',
            sampapi.GetAddress(0x6D240)
        ),
    
        Create = ffi.cast(
            'IDirect3DTexture9*(__thiscall*)(SCLicensePlate*, const char*)',
            sampapi.GetAddress(0x6D2C0)
        ),
    }
    
    mt.set_handler('struct SCLicensePlate', '__index', SCLicensePlate_mt)
    
    local function RefLicensePlateManager()
        return ffi.cast(
            'SCLicensePlate**',
            sampapi.GetAddress(0x2ACA30)
        )
    end
    
    return {
        new = CLicensePlate_new,
        RefLicensePlateManager = RefLicensePlateManager,
    }
end

MODULES['v03dl.CLocalPlayer'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CLocalPlayer
    
    --[[
        Project: SAMP-API.lua
        Class: CLocalPlayer
        Version: SA-MP 0.3.DL-1
    
        Based on BlastHack / LUCHARE SAMP-API 0.3.DL-1.
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CPed'
    shared.require 'v03dl.CVehicle'
    shared.require 'v03dl.Animation'
    shared.require 'v03dl.ControllerState'
    shared.require 'v03dl.Synchronization'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum SSpectatingMode {
        SPECTATING_MODE_VEHICLE = 3,
        SPECTATING_MODE_PLAYER = 4,
        SPECTATING_MODE_FIXED = 15,
        SPECTATING_MODE_SIDE = 14,
    };
    typedef enum SSpectatingMode SSpectatingMode;
    
    enum SSpectatingType {
        SPEC_TYPE_NONE = 0,
        SPEC_TYPE_PLAYER = 1,
        SPEC_TYPE_VEHICLE = 2,
    };
    typedef enum SSpectatingType SSpectatingType;
    
    enum SSurfingMode {
        SURF_MODE_NONE = 0,
        SURF_MODE_UNFIXED = 1,
        SURF_MODE_FIXED = 2,
    };
    typedef enum SSurfingMode SSurfingMode;
    
    typedef struct SCameraTarget SCameraTarget;
    #pragma pack(push, 1)
    struct SCameraTarget {
        ID m_nObject;
        ID m_nVehicle;
        ID m_nPlayer;
        ID m_nActor;
    };
    #pragma pack(pop)
    
    typedef struct SSpawnInfo SSpawnInfo;
    #pragma pack(push, 1)
    struct SSpawnInfo {
        NUMBER m_nTeam;
        int m_nSkin;
        int m_nCustomSkin;
        char field_9;
        SCVector m_position;
        float m_fRotation;
        int m_aWeapon[3];
        int m_aAmmo[3];
    };
    #pragma pack(pop)
    
    typedef struct SCLocalPlayer SCLocalPlayer;
    #pragma pack(push, 1)
    struct SCLocalPlayer {
        SCPed* m_pPed;
    
        STrailerData m_trailerData;
        SOnfootData m_onfootData;
        SPassengerData m_passengerData;
        SIncarData m_incarData;
        SAimData m_aimData;
    
        BOOL m_bIsActive;
        BOOL m_bIsWasted;
        ID m_nCurrentVehicle;
        ID m_nLastVehicle;
    
        SAnimation m_animation;
        int field_104;
    
        SCameraTarget m_cameraTarget;
        TICK m_lastCameraTargetUpdate;
    
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
    
        TICK m_lastAnyUpdate;
        BOOL m_bDoesSpectating;
        NUMBER m_nTeam;
        short field_131;
    
        TICK m_lastUpdate;
        TICK m_lastSpecUpdate;
        TICK m_lastAimUpdate;
        TICK m_lastStatsUpdate;
    
        BOOL m_bClearedToSpawn;
        TICK m_lastSelectionTick;
        TICK m_initialSelectionTick;
    
        SSpawnInfo m_spawnInfo;
    
        BOOL m_bHasSpawnInfo;
        TICK m_lastWeaponsUpdate;
    
        struct {
            ID m_nAimedPlayer;
            ID m_nAimedActor;
            NUMBER m_nCurrentWeapon;
            NUMBER m_aLastWeapon[13];
            int m_aLastWeaponAmmo[13];
        } m_weaponsData;
    
        BOOL m_bPassengerDriveBy;
        char m_nCurrentInterior;
        BOOL m_bInRCMode;
        char m_szName[256];
    
        struct {
            ID m_nEntityId;
            TICK m_lastUpdate;
    
            union {
                SCVehicle* m_pVehicle;
                SCObject* m_pObject;
            };
    
            BOOL m_bStuck;
            BOOL m_bIsActive;
            SCVector m_position;
            int field_1E;
            int m_nMode;
        } m_surfing;
    
        struct {
            BOOL m_bEnableAfterDeath;
            int m_nSelected;
            BOOL m_bWaitingForSpawnRequestReply;
            BOOL m_bIsActive;
        } m_classSelection;
    
        TICK m_zoneDisplayingEnd;
    
        struct {
            char m_nMode;
            char m_nType;
            int m_nObject;
            BOOL m_bProcessed;
        } m_spectating;
    
        struct {
            ID m_nVehicleUpdating;
            int m_nBumper;
            int m_nDoor;
            char m_bLight;
            char m_bWheel;
        } m_damage;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCameraTarget', 0x8)
    shared.validate_size('struct SSpawnInfo', 0x35)
    
    local function CLocalPlayer_new(...)
        local obj = ffi.new('struct SCLocalPlayer[1]')
        ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x4AF0)
        )(obj, ...)
        return obj
    end
    
    -- Static references.
    -- These functions return pointers to the original game variables.
    -- Use [0] to read or write their values.
    
    local function RefIncarSendrate()
        return ffi.cast('int*', sampapi.GetAddress(0x13C0AC))
    end
    
    local function RefOnfootSendrate()
        return ffi.cast('int*', sampapi.GetAddress(0x13C0A8))
    end
    
    local function RefFiringSendrate()
        return ffi.cast('int*', sampapi.GetAddress(0x13C0B0))
    end
    
    local function RefSendMultiplier()
        return ffi.cast('int*', sampapi.GetAddress(0x13C0B4))
    end
    
    local SCLocalPlayer_mt = {
        GetPed = ffi.cast(
            'SCPed* (__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x2DA0)
        ),
    
        ResetData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x2EC0)
        ),
    
        ProcessHead = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x2FD0)
        ),
    
        SetSpecialAction = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, char)',
            sampapi.GetAddress(0x3110)
        ),
    
        GetSpecialAction = ffi.cast(
            'char(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3390)
        ),
    
        UpdateSurfing = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x34B0)
        ),
    
        SetSurfing = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, SCVehicle*, BOOL)',
            sampapi.GetAddress(0x3630)
        ),
    
        ProcessSurfing = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3650)
        ),
    
        NeedsToUpdate = ffi.cast(
            'BOOL(__thiscall*)(SCLocalPlayer*, const void*, const void*, unsigned int)',
            sampapi.GetAddress(0x3970)
        ),
    
        GetIncarSendRate = ffi.cast(
            'int(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x39C0)
        ),
    
        GetOnfootSendRate = ffi.cast(
            'int(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3A00)
        ),
    
        GetUnoccupiedSendRate = ffi.cast(
            'int(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3A40)
        ),
    
        SetSpawnInfo = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, const SSpawnInfo*)',
            sampapi.GetAddress(0x3AF0)
        ),
    
        Spawn = ffi.cast(
            'BOOL(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3B20)
        ),
    
        SetColor = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, D3DCOLOR)',
            sampapi.GetAddress(0x3DE0)
        ),
    
        GetColorAsRGBA = ffi.cast(
            'D3DCOLOR(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3E00)
        ),
    
        GetColorAsARGB = ffi.cast(
            'D3DCOLOR(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3E20)
        ),
    
        ProcessOnfootWorldBounds = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3E40)
        ),
    
        ProcessIncarWorldBounds = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3EA0)
        ),
    
        RequestSpawn = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3F40)
        ),
    
        PrepareForClassSelection = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x3F60)
        ),
    
        PrepareForClassSelection_Outcome = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, BOOL)',
            sampapi.GetAddress(0x3FB0)
        ),
    
        EnableSpectating = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, BOOL)',
            sampapi.GetAddress(0x4080)
        ),
    
        SpectateForVehicle = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, ID)',
            sampapi.GetAddress(0x40F0)
        ),
    
        SpectateForPlayer = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, ID)',
            sampapi.GetAddress(0x4140)
        ),
    
        NeedsToSendOnfootData = ffi.cast(
            'BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)',
            sampapi.GetAddress(0x41C0)
        ),
    
        NeedsToSendIncarData = ffi.cast(
            'BOOL(__thiscall*)(SCLocalPlayer*, short, short, short)',
            sampapi.GetAddress(0x41F0)
        ),
    
        DefineCameraTarget = ffi.cast(
            'bool(__thiscall*)(SCLocalPlayer*, SCameraTarget*)',
            sampapi.GetAddress(0x4300)
        ),
    
        UpdateCameraTarget = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x45C0)
        ),
    
        DrawCameraTargetLabel = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x4710)
        ),
    
        SendUnoccupiedData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, ID, char)',
            sampapi.GetAddress(0x4BD0)
        ),
    
        SendOnfootData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x4DB0)
        ),
    
        SendAimData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5090)
        ),
    
        SendTrailerData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, ID)',
            sampapi.GetAddress(0x5240)
        ),
    
        SendPassengerData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5400)
        ),
    
        WastedNotification = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5660)
        ),
    
        RequestClass = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, int)',
            sampapi.GetAddress(0x5720)
        ),
    
        ChangeInterior = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, char)',
            sampapi.GetAddress(0x57C0)
        ),
    
        Chat = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, const char*)',
            sampapi.GetAddress(0x5860)
        ),
    
        EnterVehicle = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, int, BOOL)',
            sampapi.GetAddress(0x5920)
        ),
    
        ExitVehicle = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, int)',
            sampapi.GetAddress(0x5A40)
        ),
    
        SendStats = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5B50)
        ),
    
        UpdateVehicleDamage = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, ID)',
            sampapi.GetAddress(0x5C20)
        ),
    
        NextClass = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5E30)
        ),
    
        PrevClass = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5EC0)
        ),
    
        ProcessClassSelection = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5F40)
        ),
    
        UpdateWeapons = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x5F40)
        ),
    
        ProcessSpectating = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x6360)
        ),
    
        SendTakeDamage = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, int, float, int, int)',
            sampapi.GetAddress(0x66B0)
        ),
    
        SendGiveDamage = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*, int, float, int, int)',
            sampapi.GetAddress(0x67C0)
        ),
    
        ProcessUnoccupiedSync = ffi.cast(
            'bool(__thiscall*)(SCLocalPlayer*, ID, SCVehicle*)',
            sampapi.GetAddress(0x6C10)
        ),
    
        EnterVehicleAsPassenger = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x6DE0)
        ),
    
        SendIncarData = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x6E80)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCLocalPlayer*)',
            sampapi.GetAddress(0x72D0)
        ),
    }
    
    mt.set_handler('struct SCLocalPlayer', '__index', SCLocalPlayer_mt)
    
    local Synchronization = {}
    local AimStuff = {}
    
    return {
        new = CLocalPlayer_new,
    
        RefIncarSendrate = RefIncarSendrate,
        RefOnfootSendrate = RefOnfootSendrate,
        RefFiringSendrate = RefFiringSendrate,
        RefSendMultiplier = RefSendMultiplier,
    
        Synchronization = Synchronization,
        AimStuff = AimStuff,
    }
end

MODULES['v03dl.CMenu'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CMenu
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENU_ITEMS = 12,
        MAX_COLUMNS = 2,
        MAX_MENU_LINE = 32,
    };
    
    typedef struct SInteraction SInteraction;
    #pragma pack(push, 1)
    struct SInteraction {
        BOOL m_bMenu;
        BOOL m_bRow[MAX_MENU_ITEMS];
        BOOL m_bPadding[3];
    };
    #pragma pack(pop)
    
    typedef struct SCMenu SCMenu;
    #pragma pack(push, 1)
    struct SCMenu {
        unsigned char m_nId;
        char m_szTitle[MAX_MENU_LINE];
        char m_szItems[MAX_MENU_ITEMS][MAX_COLUMNS][MAX_MENU_LINE];
        char m_szHeader[MAX_COLUMNS][MAX_MENU_LINE];
        float m_fPosX;
        float m_fPosY;
        float m_fFirstColumnWidth;
        float m_fSecondColumnWidth;
        unsigned char m_nColumns;
        SInteraction m_interaction;
        unsigned char m_nColumnCount[MAX_COLUMNS];
        GTAREF m_panel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SInteraction', 0x40)
    shared.validate_size('struct SCMenu', 0x3B8)
    
    local CMenu_constructor = ffi.cast(
        'void(__thiscall*)(SCMenu*, float, float, char, float, float, const SInteraction*)',
        sampapi.GetAddress(0xA7160)
    )
    
    local CMenu_Hide = ffi.cast(
        'void(__thiscall*)(SCMenu*)',
        sampapi.GetAddress(0xA7260)
    )
    
    local function CMenu_new(...)
        local obj = ffi.new('struct SCMenu[1]')
    
        if select('#', ...) == 0 then
            -- Default constructor: CMenu() { Hide(); }
            CMenu_Hide(obj)
        else
            CMenu_constructor(obj, ...)
        end
    
        return obj
    end
    
    local SCMenu_mt = {
        AddItem = ffi.cast(
            'void(__thiscall*)(SCMenu*, NUMBER, NUMBER, const char*)',
            sampapi.GetAddress(0xA7200)
        ),
    
        SetColumnTitle = ffi.cast(
            'void(__thiscall*)(SCMenu*, NUMBER, const char*)',
            sampapi.GetAddress(0xA7230)
        ),
    
        Hide = CMenu_Hide,
    
        GetItem = ffi.cast(
            'char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)',
            sampapi.GetAddress(0xA7280)
        ),
    
        GetTitle = ffi.cast(
            'char*(__thiscall*)(SCMenu*)',
            sampapi.GetAddress(0xA72A0)
        ),
    
        MS = ffi.cast(
            'char*(__thiscall*)(SCMenu*, NUMBER, NUMBER)',
            sampapi.GetAddress(0xA72D0)
        ),
    
        GetActiveRow = ffi.cast(
            'char(__thiscall*)(SCMenu*)',
            sampapi.GetAddress(0xA7300)
        ),
    
        Show = ffi.cast(
            'void(__thiscall*)(SCMenu*)',
            sampapi.GetAddress(0xA7330)
        ),
    }
    
    mt.set_handler('struct SCMenu', '__index', SCMenu_mt)
    
    return {
        new = CMenu_new,
    }
end

MODULES['v03dl.CMenuPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CMenuPool
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CMenu'
    
    shared.ffi.cdef[[
    enum {
        MAX_MENUS = 128,
    };
    
    typedef struct SCMenuPool SCMenuPool;
    
    #pragma pack(push, 1)
    struct SCMenuPool {
        SCMenu* m_pObject[MAX_MENUS];
        BOOL m_bNotEmpty[MAX_MENUS];
        NUMBER m_nCurrent;
        bool m_bCanceled;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCMenuPool', 0x402)
    
    local CMenuPool_constructor = ffi.cast(
        'void(__thiscall*)(SCMenuPool*)',
        sampapi.GetAddress(0x7B40)
    )
    
    local CMenuPool_destructor = ffi.cast(
        'void(__thiscall*)(SCMenuPool*)',
        sampapi.GetAddress(0x7EB0)
    )
    
    local function CMenuPool_new()
        local obj = ffi.gc(
            ffi.new('struct SCMenuPool[1]'),
            CMenuPool_destructor
        )
    
        CMenuPool_constructor(obj)
        return obj
    end
    
    local SCMenuPool_mt = {
        Create = ffi.cast(
            'SCMenu*(__thiscall*)(SCMenuPool*, NUMBER, float, float, char, float, float, const SInteraction*)',
            sampapi.GetAddress(0x7B90)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCMenuPool*, NUMBER)',
            sampapi.GetAddress(0x7C60)
        ),
    
        Show = ffi.cast(
            'void(__thiscall*)(SCMenuPool*, NUMBER)',
            sampapi.GetAddress(0x7CB0)
        ),
    
        Hide = ffi.cast(
            'void(__thiscall*)(SCMenuPool*, NUMBER)',
            sampapi.GetAddress(0x7D10)
        ),
    
        GetTextPointer = ffi.cast(
            'char*(__thiscall*)(SCMenuPool*, const char*)',
            sampapi.GetAddress(0x7D50)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCMenuPool*)',
            sampapi.GetAddress(0x7EF0)
        ),
    }
    
    mt.set_handler('struct SCMenuPool', '__index', SCMenuPool_mt)
    
    return {
        new = CMenuPool_new,
    }
end

MODULES['v03dl.CNetGame'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CNetGame
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v03dl.CPlayerPool'
    shared.require 'v03dl.CVehiclePool'
    shared.require 'v03dl.CPickupPool'
    shared.require 'v03dl.CGangZonePool'
    shared.require 'v03dl.CTextDrawPool'
    shared.require 'v03dl.CMenuPool'
    shared.require 'v03dl.CObjectPool'
    shared.require 'v03dl.CActorPool'
    shared.require 'v03dl.CLabelPool'
    
    shared.ffi.cdef[[
    enum SMarkersMode {
        MARKERS_MODE_OFF = 0,
        MARKERS_MODE_GLOBAL = 1,
        MARKERS_MODE_STREAMED = 2,
    };
    typedef enum SMarkersMode SMarkersMode;
    
    enum SGameMode {
        GAME_MODE_WAITCONNECT = 0x1,
        GAME_MODE_CONNECTING = 0x2,
        GAME_MODE_CONNECTED = 0x5,
        GAME_MODE_WAITJOIN = 0x6,
        GAME_MODE_RESTARTING = 0xB,
    };
    typedef enum SGameMode SGameMode;
    
    enum {
        NETMODE_STATS_UPDATE_DELAY = 1000,
        NETMODE_INCAR_SENDRATE = 30,
        NETMODE_ONFOOT_SENDRATE = 30,
        NETMODE_FIRING_SENDRATE = 30,
        LANMODE_INCAR_SENDRATE = 15,
        LANMODE_ONFOOT_SENDRATE = 15,
        NETMODE_SEND_MULTIPLIER = 2,
        NETMODE_AIM_UPDATE_DELAY = 500,
        NETMODE_HEAD_UPDATE_DELAY = 1000,
        NETMODE_TARGET_UPDATE_DELAY = 100,
        NETMODE_PLAYERS_UPDATE_DELAY = 3000,
    };
    
    struct Packet;
    struct RakClientInterface;
    
    typedef struct SPools SPools;
    #pragma pack(push, 1)
    struct SPools {
        SCMenuPool* m_pMenu;
        SCActorPool* m_pActor;
        SCPlayerPool* m_pPlayer;
        SCVehiclePool* m_pVehicle;
        SCPickupPool* m_pPickup;
        SCObjectPool* m_pObject;
        SCGangZonePool* m_pGangZone;
        SCLabelPool* m_pLabel;
        SCTextDrawPool* m_pTextDraw;
    };
    #pragma pack(pop)
    
    typedef struct SNetSettings SNetSettings;
    #pragma pack(push, 1)
    struct SNetSettings {
        bool m_bUseCJWalk;
        unsigned int m_nDeadDropsMoney;
        float m_fWorldBoundaries[4];
        bool m_bAllowWeapons;
        float m_fGravity;
        bool m_bEnterExit;
        BOOL m_bVehicleFriendlyFire;
        bool m_bHoldTime;
        bool m_bInstagib;
        bool m_bZoneNames;
        bool m_bFriendlyFire;
        BOOL m_bClassesAvailable;
        float m_fNameTagsDrawDist;
        bool m_bManualVehicleEngineAndLight;
        unsigned char m_nWorldTimeHour;
        unsigned char m_nWorldTimeMinute;
        unsigned char m_nWeather;
        bool m_bNoNametagsBehindWalls;
        int m_nPlayerMarkersMode;
        float m_fChatRadius;
        bool m_bNameTags;
        bool m_bLtdChatRadius;
    };
    #pragma pack(pop)
    
    typedef struct SCNetGame SCNetGame;
    #pragma pack(push, 1)
    struct SCNetGame {
        char pad_0[44];
        struct RakClientInterface* m_pRakClient;
        char m_szHostAddress[257];
        char m_szHostname[257];
        bool m_bDisableCollision;
        bool m_bUpdateCameraTarget;
        bool m_bNametagStatus;
        int m_nPort;
        BOOL m_bLanMode;
        GTAREF m_aMapIcons[100];
        int m_nGameState;
        TICK m_lastConnectAttempt;
        SNetSettings* m_pSettings;
        char pad_2[5];
        SPools* m_pPools;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPools', 0x24)
    shared.validate_size('struct SNetSettings', 0x3A)
    
    local function RefNetGame()
        return ffi.cast('SCNetGame**', sampapi.GetAddress(0x2ACA24))
    end
    
    local function RefLastPlayersUpdateRequest()
        return ffi.cast('TICK*', sampapi.GetAddress(0x156B30))
    end
    
    local CNetGame_constructor = ffi.cast(
        'void(__thiscall*)(SCNetGame*, const char*, int, const char*, const char*)',
        sampapi.GetAddress(0xB610)
    )
    
    local CNetGame_destructor = ffi.cast(
        'void(__thiscall*)(SCNetGame*)',
        sampapi.GetAddress(0x9570)
    )
    
    local function CNetGame_new(...)
        local obj = ffi.gc(
            ffi.new('struct SCNetGame[1]'),
            CNetGame_destructor
        )
    
        CNetGame_constructor(obj, ...)
        return obj
    end
    
    local SCNetGame_mt = {
        GetPickupPool = ffi.cast(
            'SCPickupPool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x81D0)
        ),
    
        GetMenuPool = ffi.cast(
            'SCMenuPool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x81E0)
        ),
    
        SetState = ffi.cast(
            'void(__thiscall*)(SCNetGame*, int)',
            sampapi.GetAddress(0x81F0)
        ),
    
        InitializePools = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8230)
        ),
    
        InitialNotification = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8450)
        ),
    
        InitializeGameLogic = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x85E0)
        ),
    
        Connect = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8630)
        ),
    
        SpawnScreen = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x86A0)
        ),
    
        Packet_RSAPublicKeyMismatch = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8A40)
        ),
    
        Packet_ConnectionBanned = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8A60)
        ),
    
        Packet_ConnectionRequestAcepted = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8A80)
        ),
    
        Packet_NoFreeIncomingConnections = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8AA0)
        ),
    
        Packet_DisconnectionNotification = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8AD0)
        ),
    
        Packet_InvalidPassword = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8B10)
        ),
    
        Packet_ConnectionAttemptFailed = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x8B50)
        ),
    
        UpdatePlayers = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8C00)
        ),
    
        DeleteMarker = ffi.cast(
            'void(__thiscall*)(SCNetGame*, NUMBER)',
            sampapi.GetAddress(0x8CA0)
        ),
    
        ResetPlayerPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8CD0)
        ),
    
        ResetVehiclePool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8D70)
        ),
    
        ResetTextDrawPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8E10)
        ),
    
        ResetObjectPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8EB0)
        ),
    
        ResetGangZonePool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8F50)
        ),
    
        ResetPickupPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8FF0)
        ),
    
        ResetMenuPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x9050)
        ),
    
        ResetLabelPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x90E0)
        ),
    
        ResetActorPool = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x9180)
        ),
    
        Packet_UnoccupiedSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9730)
        ),
    
        Packet_BulletSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9830)
        ),
    
        Packet_AimSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9930)
        ),
    
        Packet_PassengerSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9A20)
        ),
    
        Packet_TrailerSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9B10)
        ),
    
        Packet_MarkersSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9C00)
        ),
    
        Packet_AuthKey = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0x9DF0)
        ),
    
        ResetMarkers = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x9FB0)
        ),
    
        CreateMarker = ffi.cast(
            'void(__thiscall*)(SCNetGame*, NUMBER, SCVector, char, int, int)',
            sampapi.GetAddress(0x9FF0)
        ),
    
        ResetPools = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0xA1E0)
        ),
    
        ShutdownForRestart = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0xA230)
        ),
    
        Packet_PlayerSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0xA420)
        ),
    
        Packet_VehicleSync = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0xA6F0)
        ),
    
        Packet_ConnectionLost = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0xA9D0)
        ),
    
        Packet_ConnectionSucceeded = ffi.cast(
            'void(__thiscall*)(SCNetGame*, struct Packet*)',
            sampapi.GetAddress(0xAA60)
        ),
    
        UpdateNetwork = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0xAF40)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0xB290)
        ),
    
        ProcessGameStuff = ffi.cast(
            'void(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x8810)
        ),
    
        GetPlayerPool = ffi.cast(
            'SCPlayerPool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x1170)
        ),
    
        GetObjectPool = ffi.cast(
            'SCObjectPool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x2E40)
        ),
    
        GetActorPool = ffi.cast(
            'SCActorPool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x2E50)
        ),
    
        GetState = ffi.cast(
            'int(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x2E60)
        ),
    
        LanMode = ffi.cast(
            'BOOL(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x2E70)
        ),
    
        GetVehiclePool = ffi.cast(
            'SCVehiclePool*(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x1180)
        ),
    
        GetRakClient = function(self)
            return self.m_pRakClient
        end,
    
        GetCounter = ffi.cast(
            'long long(__thiscall*)(SCNetGame*)',
            sampapi.GetAddress(0x85D0)
        ),
    }
    
    mt.set_handler('struct SCNetGame', '__index', SCNetGame_mt)
    
    return {
        RefNetGame = RefNetGame,
        RefLastPlayersUpdateRequest = RefLastPlayersUpdateRequest,
        new = CNetGame_new,
    }
end

MODULES['v03dl.CNetStats'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CNetStats
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCNetStats SCNetStats;
    
    #pragma pack(push, 1)
    struct SCNetStats {
        unsigned long m_dwLastTotalBytesSent;
        unsigned long m_dwLastTotalBytesRecv;
        unsigned long m_dwLastUpdateTick;
        unsigned long m_dwBPSUpload;
        unsigned long m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCNetStats', 0x18)
    
    local CNetStats_constructor = ffi.cast(
        'void(__thiscall*)(SCNetStats*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x607C0)
    )
    
    local function CNetStats_new(...)
        local obj = ffi.new('struct SCNetStats[1]')
        CNetStats_constructor(obj, ...)
        return obj
    end
    
    local SCNetStats_mt = {
        Draw = ffi.cast(
            'void(__thiscall*)(SCNetStats*)',
            sampapi.GetAddress(0x607F0)
        ),
    }
    
    mt.set_handler('struct SCNetStats', '__index', SCNetStats_mt)
    
    local function RefNetStats()
        return ffi.cast('SCNetStats**', sampapi.GetAddress(0x2AC9FC))
    end
    
    return {
        new = CNetStats_new,
        RefNetStats = RefNetStats,
    }
end

MODULES['v03dl.CObject'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CObject
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CEntity'
    shared.require 'v03dl.CVehicle'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    struct CSprite2d;
    struct RwTexture;
    struct IDirect3DTexture9;
    
    enum {
        MAX_MATERIALS = 16,
    };
    
    enum SMaterialType {
        MATERIAL_TYPE_NONE = 0,
        MATERIAL_TYPE_TEXTURE = 1,
        MATERIAL_TYPE_TEXT = 2,
    };
    typedef enum SMaterialType SMaterialType;
    
    enum SMaterialSize {
        MATERIAL_SIZE_32X32 = 10,
        MATERIAL_SIZE_64X32 = 20,
        MATERIAL_SIZE_64X64 = 30,
        MATERIAL_SIZE_128X32 = 40,
        MATERIAL_SIZE_128X64 = 50,
        MATERIAL_SIZE_128X128 = 60,
        MATERIAL_SIZE_256X32 = 70,
        MATERIAL_SIZE_256X64 = 80,
        MATERIAL_SIZE_256X128 = 90,
        MATERIAL_SIZE_256X256 = 100,
        MATERIAL_SIZE_512X64 = 110,
        MATERIAL_SIZE_512X128 = 120,
        MATERIAL_SIZE_512X256 = 130,
        MATERIAL_SIZE_512X512 = 140,
    };
    
    typedef struct SMaterialText SMaterialText;
    #pragma pack(push, 1)
    struct SMaterialText {
        char m_nMaterialIndex;
        char pad_0[137];
        char m_nMaterialSize;
        char m_szFont[65];
        char m_nFontSize;
        bool m_bBold;
        D3DCOLOR m_fontColor;
        D3DCOLOR m_backgroundColor;
        char m_align;
    };
    #pragma pack(pop)
    
    typedef struct SObjectMaterial SObjectMaterial;
    #pragma pack(push, 1)
    struct SObjectMaterial {
        union {
            struct CSprite2d* m_pSprite[MAX_MATERIALS];
            struct RwTexture* m_pTextBackground[MAX_MATERIALS];
        };
    
        D3DCOLOR m_color[MAX_MATERIALS];
        char pad_6[68];
        int m_nType[MAX_MATERIALS];
        BOOL m_bTextureWasCreated[MAX_MATERIALS];
    
        SMaterialText m_textInfo[MAX_MATERIALS];
        char* m_szText[MAX_MATERIALS];
        struct IDirect3DTexture9* m_pBackgroundTexture[MAX_MATERIALS];
        struct IDirect3DTexture9* m_pTexture[MAX_MATERIALS];
    };
    #pragma pack(pop)
    
    typedef struct SCObject SCObject;
    #pragma pack(push, 1)
    struct SCObject : SCEntity {
        char pad_0[6];
        int m_nModel;
        char pad_1;
        bool m_bDontCollideWithCamera;
        float m_fDrawDistance;
        float field_58;
        SCVector m_position;
        float m_fDistanceToCamera;
        bool m_bDrawLast;
        char pad_2[64];
        SCVector m_rotation;
        char pad_3[5];
        ID m_nAttachedToVehicle;
        ID m_nAttachedToObject;
        SCVector m_attachOffset;
        SCVector m_attachRotation;
        bool m_bSyncRotation;
        SCMatrix m_targetMatrix;
        char pad_4[148];
        char m_bMoving;
        float m_fSpeed;
        char pad_5[99];
    
        SObjectMaterial m_material;
    
        BOOL m_bHasCustomMaterial;
        char pad_9[13];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SMaterialText', 0xD7)
    shared.validate_size('struct SObjectMaterial', 0xF74)
    shared.validate_size('struct SCObject', 0x119C)
    
    local CObject_constructor = ffi.cast(
        'void(__thiscall*)(SCObject*, int, SCVector, SCVector, float, int, char, char)',
        sampapi.GetAddress(0xA8D00)
    )
    
    local function CObject_new(...)
        local obj = ffi.new('struct SCObject[1]')
        CObject_constructor(obj, ...)
        return obj
    end
    
    local SCObject_mt = {
        GetDistance = ffi.cast(
            'float(__thiscall*)(SCObject*, const SCMatrix*)',
            sampapi.GetAddress(0xA7BB0)
        ),
    
        Stop = ffi.cast(
            'void(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA7C20)
        ),
    
        SetRotation = ffi.cast(
            'void(__thiscall*)(SCObject*, const SCVector*)',
            sampapi.GetAddress(0xA7C90)
        ),
    
        SetAttachedToVehicle = ffi.cast(
            'void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*)',
            sampapi.GetAddress(0xA7D00)
        ),
    
        SetAttachedToObject = ffi.cast(
            'void(__thiscall*)(SCObject*, ID, const SCVector*, const SCVector*, char)',
            sampapi.GetAddress(0xA7D90)
        ),
    
        AttachToVehicle = ffi.cast(
            'void(__thiscall*)(SCObject*, SCVehicle*)',
            sampapi.GetAddress(0xA7E30)
        ),
    
        AttachToObject = ffi.cast(
            'void(__thiscall*)(SCObject*, SCObject*)',
            sampapi.GetAddress(0xA7EB0)
        ),
    
        Rotate = ffi.cast(
            'void(__thiscall*)(SCObject*, SCVector)',
            sampapi.GetAddress(0xA7FB0)
        ),
    
        AttachedToMovingEntity = ffi.cast(
            'BOOL(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA80B0)
        ),
    
        SetMaterial = ffi.cast(
            'void(__thiscall*)(SCObject*, int, int, const char*, const char*, D3DCOLOR)',
            sampapi.GetAddress(0xA8120)
        ),
    
        SetMaterialText = ffi.cast(
            'void(__thiscall*)(SCObject*, int, const char*, char, const char*, char, bool, D3DCOLOR, D3DCOLOR, char)',
            sampapi.GetAddress(0xA82A0)
        ),
    
        GetMaterialSize = ffi.cast(
            'bool(__thiscall*)(SCObject*, int, int*, int*)',
            sampapi.GetAddress(0xA8870)
        ),
    
        Render = ffi.cast(
            'void(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA8B50)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCObject*, float)',
            sampapi.GetAddress(0xA9240)
        ),
    
        ConstructMaterialText = ffi.cast(
            'void(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA9AD0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA9B80)
        ),
    
        ShutdownMaterialText = ffi.cast(
            'void(__thiscall*)(SCObject*)',
            sampapi.GetAddress(0xA8AC0)
        ),
    }
    
    mt.set_handler('struct SCObject', '__index', SCObject_mt)
    
    return {
        new = CObject_new,
    }
end

MODULES['v03dl.CObjectEdit'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CObjectEdit
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CPoint'
    shared.require 'CRect'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    struct IDirect3DDevice9;
    struct ID3DXLine;
    struct ID3DXFont;
    
    enum SObjectEditType {
        OBJECT_EDIT_TYPE_NONE = 0,
        OBJECT_EDIT_TYPE_ATTACHEDOBJECT = 2,
        OBJECT_EDIT_TYPE_OBJECT = 1,
    };
    typedef enum SObjectEditType SObjectEditType;
    
    enum SObjectEditMode {
        OBJECT_EDIT_MODE_POSITION = 0,
        OBJECT_EDIT_MODE_ROTATION = 1,
        OBJECT_EDIT_MODE_SCALE = 2,
    };
    typedef enum SObjectEditMode SObjectEditMode;
    
    enum SObjectEditProcessType {
        OBJECT_EDIT_PROCESS_TYPE_XAXIS = 0,
        OBJECT_EDIT_PROCESS_TYPE_YAXIS = 1,
        OBJECT_EDIT_PROCESS_TYPE_ZAXIS = 2,
        OBJECT_EDIT_PROCESS_TYPE_SETPOSITION = 3,
        OBJECT_EDIT_PROCESS_TYPE_SETROTATION = 4,
        OBJECT_EDIT_PROCESS_TYPE_SETSCALE = 5,
        OBJECT_EDIT_PROCESS_TYPE_SAVE = 10,
    };
    typedef enum SObjectEditProcessType SObjectEditProcessType;
    
    typedef struct SCObjectEdit SCObjectEdit;
    #pragma pack(push, 1)
    struct SCObjectEdit {
        SCPoint m_CharMaxSize;
    
        SCRect m_xAxisButtonRect;
        SCRect m_yAxisButtonRect;
        SCRect m_zAxisButtonRect;
        SCRect m_PositionButtonRect;
        SCRect m_RotationButtonRect;
        SCRect m_ScaleButtonRect;
        SCRect m_SaveButtonRect;
    
        int m_nEditType;
        int m_nEditMode;
        BOOL m_bEnabled;
        BOOL m_bRenderedThisFrame;
        ID m_nEditObjectId;
        unsigned int m_nAttachedObjectIndex;
        BOOL m_bIsPlayerObject;
    
        SCVector m_vRotation;
        unsigned int m_nLastSentNotificationTick;
    
        bool m_bRenderScaleButton;
        bool m_bEditingRightNow;
        bool m_bTopXOfObjectIsOnLeftOfScreen;
        bool m_bTopYOfObjectIsOnLeftOfScreen;
        bool m_bTopZOfObjectIsOnLeftOfScreen;
    
        SCPoint m_EditStartPos;
        SCPoint m_CursorPosInGame;
    
        BOOL m_bObjectXSizeYCoordDiffMoreThanX;
        BOOL m_bObjectYSizeYCoordDiffMoreThanX;
        BOOL m_bObjectZSizeYCoordDiffMoreThanX;
    
        SCMatrix m_entityMatrix;
    
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXLine* m_pLine;
        struct ID3DXFont* m_pIconFontSmall;
        struct ID3DXFont* m_pIconFontBig;
    
        int m_nProcessType;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectEdit', 0x117)
    
    local CObjectEdit_constructor = ffi.cast(
        'void(__thiscall*)(SCObjectEdit*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x71600)
    )
    
    local function CObjectEdit_new(...)
        local obj = ffi.new('struct SCObjectEdit[1]')
        CObjectEdit_constructor(obj, ...)
        return obj
    end
    
    local SCObjectEdit_mt = {
        WorldToScreen = ffi.cast(
            'float(__thiscall*)(SCObjectEdit*, SCVector*, float*)',
            sampapi.GetAddress(0x716C0)
        ),
    
        RenderAxes = ffi.cast(
            'int(__thiscall*)(SCObjectEdit*, SCMatrix*, float)',
            sampapi.GetAddress(0x717C0)
        ),
    
        GetRenderChar = ffi.cast(
            'const char*(__thiscall*)(SCObjectEdit*, BOOL)',
            sampapi.GetAddress(0x71A40)
        ),
    
        TryChangeProcessType = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*)',
            sampapi.GetAddress(0x71B40)
        ),
    
        SetEditMode = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, SObjectEditMode)',
            sampapi.GetAddress(0x71C90)
        ),
    
        ResetMousePos = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*)',
            sampapi.GetAddress(0x71E60)
        ),
    
        EnterEditObject = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, ID, BOOL)',
            sampapi.GetAddress(0x71EC0)
        ),
    
        SendEditEndNotification = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, int)',
            sampapi.GetAddress(0x72350)
        ),
    
        SendAttachedEditEndNotification = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, int)',
            sampapi.GetAddress(0x72560)
        ),
    
        Disable = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, BOOL)',
            sampapi.GetAddress(0x72660)
        ),
    
        RenderControlsForObject = ffi.cast(
            'BOOL(__thiscall*)(SCObjectEdit*, SCMatrix*, float)',
            sampapi.GetAddress(0x726D0)
        ),
    
        ApplyChanges = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*, SObjectEditProcessType, float)',
            sampapi.GetAddress(0x72F00)
        ),
    
        ProcessMouseMove = ffi.cast(
            'float(__thiscall*)(SCObjectEdit*)',
            sampapi.GetAddress(0x72F20)
        ),
    
        MsgProc = ffi.cast(
            'BOOL(__thiscall*)(SCObjectEdit*, int, int, int)',
            sampapi.GetAddress(0x72FF0)
        ),
    
        Render = ffi.cast(
            'void(__thiscall*)(SCObjectEdit*)',
            sampapi.GetAddress(0x73220)
        ),
    }
    
    mt.set_handler('struct SCObjectEdit', '__index', SCObjectEdit_mt)
    
    local function GetMaxSizeChar()
        return ffi.cast(
            'const char*(__cdecl*)()',
            sampapi.GetAddress(0x71A30)
        )()
    end
    
    local function RefObjectEdit()
        return ffi.cast(
            'SCObjectEdit**',
            sampapi.GetAddress(0x2AC9F0)
        )
    end
    
    return {
        new = CObjectEdit_new,
        GetMaxSizeChar = GetMaxSizeChar,
        RefObjectEdit = RefObjectEdit,
    }
end

MODULES['v03dl.CObjectMaterialText'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CObjectMaterialText
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    struct IDirect3DDevice9;
    struct ID3DXSprite;
    struct IDirect3DTexture9;
    
    typedef struct SCObjectMaterialText SCObjectMaterialText;
    #pragma pack(push, 1)
    struct SCObjectMaterialText {
        struct IDirect3DDevice9* m_pDevice;
        struct ID3DXSprite* m_pSprite;
        struct ID3DXSprite* m_pSprite_0;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectMaterialText', 0xC)
    
    local CObjectMaterialText_constructor = ffi.cast(
        'void(__thiscall*)(SCObjectMaterialText*, IDirect3DDevice9*)',
        sampapi.GetAddress(0x70320)
    )
    
    local CObjectMaterialText_destructor = ffi.cast(
        'void(__thiscall*)(SCObjectMaterialText*)',
        sampapi.GetAddress(0x70340)
    )
    
    local function CObjectMaterialText_new(...)
        local obj = ffi.new('struct SCObjectMaterialText[1]')
        CObjectMaterialText_constructor(obj, ...)
        return ffi.gc(obj, CObjectMaterialText_destructor)
    end
    
    local SCObjectMaterialText_mt = {
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCObjectMaterialText*)',
            sampapi.GetAddress(0x702D0)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCObjectMaterialText*)',
            sampapi.GetAddress(0x70300)
        ),
    
        Create = ffi.cast(
            'IDirect3DTexture9*(__thiscall*)(SCObjectMaterialText*, const char*, const char*, char, int, int, D3DCOLOR, D3DCOLOR, bool, char)',
            sampapi.GetAddress(0x70350)
        ),
    }
    
    mt.set_handler('struct SCObjectMaterialText', '__index', SCObjectMaterialText_mt)
    
    local function RefObjectMaterialTextManager()
        return ffi.cast(
            'SCObjectMaterialText**',
            sampapi.GetAddress(0x2ACA34)
        )
    end
    
    return {
        new = CObjectMaterialText_new,
        RefObjectMaterialTextManager = RefObjectMaterialTextManager,
    }
end

MODULES['v03dl.CObjectPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CObjectPool
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CObject'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_OBJECTS = 2100,
    };
    
    typedef struct SCGameObject SCGameObject;
    typedef struct SCObjectPool SCObjectPool;
    
    #pragma pack(push, 1)
    struct SCObjectPool {
        int m_nLargestId;
        BOOL m_bNotEmpty[MAX_OBJECTS];
        SCObject* m_pObject[MAX_OBJECTS];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectPool', 0x41A4)
    
    local CObjectPool_constructor = ffi.cast(
        'void(__thiscall*)(SCObjectPool*)',
        sampapi.GetAddress(0x12700)
    )
    
    local CObjectPool_destructor = ffi.cast(
        'void(__thiscall*)(SCObjectPool*)',
        sampapi.GetAddress(0x13060)
    )
    
    local function CObjectPool_new(...)
        local obj = ffi.new('struct SCObjectPool[1]')
        CObjectPool_constructor(obj, ...)
        return ffi.gc(obj, CObjectPool_destructor)
    end
    
    local SCObjectPool_mt = {
        UpdateLargestId = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x126A0)
        ),
    
        GetCount = ffi.cast(
            'int(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12730)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCObjectPool*, ID)',
            sampapi.GetAddress(0x12750)
        ),
    
        Create = ffi.cast(
            'BOOL(__thiscall*)(SCObjectPool*, ID, int, SCVector, SCVector, float)',
            sampapi.GetAddress(0x127D0)
        ),
    
        Find = ffi.cast(
            'SCObject*(__thiscall*)(SCObjectPool*, SCGameObject*)',
            sampapi.GetAddress(0x128D0)
        ),
    
        GetId = ffi.cast(
            'int(__thiscall*)(SCObjectPool*, SCGameObject*)',
            sampapi.GetAddress(0x12910)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12950)
        ),
    
        ConstructMaterials = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12A10)
        ),
    
        ShutdownMaterials = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12A50)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12A90)
        ),
    
        DrawLast = ffi.cast(
            'void(__thiscall*)(SCObjectPool*)',
            sampapi.GetAddress(0x12AD0)
        ),
    
        Get = ffi.cast(
            'SCObject*(__thiscall*)(SCObjectPool*, ID)',
            sampapi.GetAddress(0x2E10)
        ),
    }
    
    mt.set_handler('struct SCObjectPool', '__index', SCObjectPool_mt)
    
    return {
        new = CObjectPool_new,
    }
end

MODULES['v03dl.CObjectSelection'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CObjectSelection
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCObjectSelection SCObjectSelection;
    #pragma pack(push, 1)
    struct SCObjectSelection {
        BOOL m_bIsActive;
        ID m_nHoveredObject;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCObjectSelection', 0x6)
    
    local CObjectSelection_constructor = ffi.cast(
        'void(__thiscall*)(SCObjectSelection*)',
        sampapi.GetAddress(0x6D440)
    )
    
    local function CObjectSelection_new(...)
        local obj = ffi.new('struct SCObjectSelection[1]')
        CObjectSelection_constructor(obj, ...)
        return obj
    end
    
    local SCObjectSelection_mt = {
        DefineObject = ffi.cast(
            'ID(__thiscall*)(SCObjectSelection*)',
            sampapi.GetAddress(0x6D450)
        ),
    
        DrawLabels = ffi.cast(
            'void(__thiscall*)(SCObjectSelection*)',
            sampapi.GetAddress(0x6D4A0)
        ),
    
        Enable = ffi.cast(
            'void(__thiscall*)(SCObjectSelection*, BOOL)',
            sampapi.GetAddress(0x6D5C0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCObjectSelection*)',
            sampapi.GetAddress(0x6D640)
        ),
    
        SendNotification = ffi.cast(
            'void(__thiscall*)(SCObjectSelection*)',
            sampapi.GetAddress(0x6D710)
        ),
    
        MsgProc = ffi.cast(
            'BOOL(__thiscall*)(SCObjectSelection*, int, int, int)',
            sampapi.GetAddress(0x6D880)
        ),
    }
    
    mt.set_handler('struct SCObjectSelection', '__index', SCObjectSelection_mt)
    
    local function RefObjectSelection()
        return ffi.cast(
            'SCObjectSelection**',
            sampapi.GetAddress(0x2AC9F4)
        )
    end
    
    return {
        new = CObjectSelection_new,
        RefObjectSelection = RefObjectSelection,
    }
end

MODULES['v03dl.CPed'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CPed
    
    --[[
        Project: SAMP-API.lua <https://github.com/imring/SAMP-API.lua>
        Developers: imring, LUCHARE, FYP
    
        SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CEntity'
    shared.require 'v03dl.AimStuff'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCObject SCObject;
    typedef struct SCVehicle SCVehicle;
    typedef struct SCWeapon SCWeapon;
    typedef struct SCWeaponInfo SCWeaponInfo;
    
    enum {
        MAX_ACCESSORIES = 10,
    };
    
    enum SStuffType {
        STUFF_TYPE_NONE = 0,
        STUFF_TYPE_BEER = 1,
        STUFF_TYPE_DYN_BEER = 2,
        STUFF_TYPE_PINT_GLASS = 3,
        STUFF_TYPE_CIGGI = 4,
    };
    typedef enum SStuffType SStuffType;
    
    typedef struct SAccessory SAccessory;
    #pragma pack(push, 1)
    struct SAccessory {
        int m_nModel;
        int m_nBone;
        SCVector m_offset;
        SCVector m_rotation;
        SCVector m_scale;
        D3DCOLOR m_firstMaterialColor;
        D3DCOLOR m_secondMaterialColor;
    };
    #pragma pack(pop)
    
    typedef struct SCPed SCPed;
    #pragma pack(push, 1)
    struct SCPed : SCEntity {
        BOOL m_bUsingCellphone;
    
        struct {
            BOOL m_bNotEmpty[MAX_ACCESSORIES];
            SAccessory m_info[MAX_ACCESSORIES];
            SCObject* m_pObject[MAX_ACCESSORIES];
        } m_accessories;
    
        struct CPed* m_pGamePed;
        unsigned int pad_2a8[2];
        unsigned char m_nPlayerNumber;
        unsigned int pad_2b1[2];
        GTAREF m_parachuteObject;
        GTAREF m_urinatingParticle;
    
        struct {
            int m_nType;
            GTAREF m_object;
            unsigned int m_nDrunkLevel;
        } m_stuff;
    
        GTAREF m_arrow;
        unsigned char field_2de;
        BOOL m_bDoesDancing;
        unsigned int m_nDanceStyle;
        unsigned int m_nLastDanceMove;
        unsigned char pad_2de[20];
        BOOL m_bDoesUrinating;
        unsigned char pad[55];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SAccessory', 0x34)
    shared.validate_size('struct SCPed', 0x32D)
    
    local CPed_constructor = ffi.cast(
        'void(__thiscall*)(SCPed*)',
        sampapi.GetAddress(0xAB690)
    )
    
    local CPed_constructorWithModel = ffi.cast(
        'void(__thiscall*)(SCPed*, int, int, SCVector, float)',
        sampapi.GetAddress(0xB08E0)
    )
    
    local function CPed_new()
        local obj = ffi.new('struct SCPed[1]')
        CPed_constructor(obj)
        return obj
    end
    
    local function CPed_newWithModel(nPlayerNumber, nModel, position, fRotation)
        local obj = ffi.new('struct SCPed[1]')
        CPed_constructorWithModel(obj, nPlayerNumber, nModel, position, fRotation)
        return obj
    end
    
    local SCPed_mt = {
        ResetPointers = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB7D0)),
        SetInitialState = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB7F0)),
    
        GetAim = ffi.cast('SAim*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB810)),
        SetAim = ffi.cast('void(__thiscall*)(SCPed*, const SAim*)',
            sampapi.GetAddress(0xAB850)),
    
        GetCurrentWeapon = ffi.cast('char(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB870)),
        GetVehicleRef = ffi.cast('GTAREF(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB8B0)),
        DeleteArrow = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB8D0)),
        IsOnScreen = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB900)),
    
        SetImmunities = ffi.cast(
            'void(__thiscall*)(SCPed*, BOOL, BOOL, BOOL, BOOL, BOOL)',
            sampapi.GetAddress(0xAB920)
        ),
    
        GetHealth = ffi.cast('float(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB970)),
        SetHealth = ffi.cast('void(__thiscall*)(SCPed*, float)',
            sampapi.GetAddress(0xAB990)),
        GetArmour = ffi.cast('float(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB9B0)),
        SetArmour = ffi.cast('void(__thiscall*)(SCPed*, float)',
            sampapi.GetAddress(0xAB9D0)),
        GetFlags = ffi.cast('int(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAB9F0)),
        SetFlags = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xABA10)),
        IsDead = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABA30)),
        GetState = ffi.cast('char(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABA60)),
        SetState = ffi.cast('void(__thiscall*)(SCPed*, char)',
            sampapi.GetAddress(0xABA70)),
    
        GetRotation = ffi.cast('float(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABAB0)),
        ForceRotation = ffi.cast('void(__thiscall*)(SCPed*, float)',
            sampapi.GetAddress(0xABB30)),
        SetRotation = ffi.cast('void(__thiscall*)(SCPed*, float)',
            sampapi.GetAddress(0xABB80)),
        IsPassenger = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABBE0)),
        GetVehicle = ffi.cast('SCVehicle*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABC20)),
        ClearWeapons = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABC30)),
        SetArmedWeapon = ffi.cast('void(__thiscall*)(SCPed*, int, bool)',
            sampapi.GetAddress(0xABC80)),
        RemoveWeaponWhenEnteringVehicle = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABD30)),
        GetCurrentWeaponSlot = ffi.cast('SCWeapon*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABD60)),
        CurrentWeaponHasAmmo = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABD80)),
    
        GetDistanceToEntity = ffi.cast(
            'float(__thiscall*)(SCPed*, const SCEntity*)',
            sampapi.GetAddress(0xABDC0)
        ),
    
        GetVehicleSeatIndex = ffi.cast('int(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xABE20)),
        PutIntoVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, int)',
            sampapi.GetAddress(0xABEB0)),
        EnterVehicle = ffi.cast('void(__thiscall*)(SCPed*, GTAREF, BOOL)',
            sampapi.GetAddress(0xAC030)),
        ExitVehicle = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC100)),
        WarpFromVehicle = ffi.cast('void(__thiscall*)(SCPed*, SCVector)',
            sampapi.GetAddress(0xAC190)),
        SetSpawnInfo = ffi.cast('void(__thiscall*)(SCPed*, const SCVector*, float)',
            sampapi.GetAddress(0xAC370)),
        SetControllable = ffi.cast('void(__thiscall*)(SCPed*, BOOL)',
            sampapi.GetAddress(0xAC3B0)),
        GetDeathInfo = ffi.cast('char(__thiscall*)(SCPed*, ID*)',
            sampapi.GetAddress(0xAC470)),
    
        GetFloor = ffi.cast('SCEntity*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC630)),
        GetCurrentWeaponInfo = ffi.cast('SCWeaponInfo*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC6E0)),
        HandsUp = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC730)),
        DoesHandsUp = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC780)),
    
        EnableJetpack = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC930)),
        DisableJetpack = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC980)),
        HasJetpack = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAC9E0)),
    
        EnablePassengerDrivebyMode = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xACF90)),
        Extinguish = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD0F0)),
        GetCurrentWeaponAmmo = ffi.cast('unsigned short(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD150)),
        GetWeaponSlot = ffi.cast('SCWeapon*(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xACDB0)),
    
        SetWalkStyle = ffi.cast('void(__thiscall*)(SCPed*, const char*)',
            sampapi.GetAddress(0xACDF0)),
        PerformAnimation = ffi.cast(
            'void(__thiscall*)(SCPed*, const char*, const char*, float, int, int, int, int, int)',
            sampapi.GetAddress(0xACE50)
        ),
        LinkToInterior = ffi.cast('void(__thiscall*)(SCPed*, char, BOOL)',
            sampapi.GetAddress(0xACF60)),
        DestroyParachute = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD000)),
        OpenParachute = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD0F0)),
        ProcessParachuteEvent = ffi.cast('void(__thiscall*)(SCPed*, const char*)',
            sampapi.GetAddress(0xAD240)),
        IsOnGround = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD480)),
        ResetDamageEntity = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD4A0)),
        RemoveWeaponModel = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAD4D0)),
        GetAimZ = ffi.cast('float(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD510)),
        SetAimZ = ffi.cast('void(__thiscall*)(SCPed*, float)',
            sampapi.GetAddress(0xAD550)),
    
        GetContactEntity = ffi.cast('SCEntity*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD5A0)),
        GetContactVehicle = ffi.cast('SCVehicle*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD5B0)),
        GetStat = ffi.cast('int(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD5E0)),
        PerformingCustomAnimation = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD600)),
        StartDancing = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAD6D0)),
        StopDancing = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD720)),
        DoesDancing = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD760)),
        GetAnimationForDance = ffi.cast('const char*(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAD770)),
    
        DropStuff = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD800)),
        GetStuff = ffi.cast('int(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD890)),
        ApplyStuff = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD8A0)),
        ProcessDrunk = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAD9F0)),
        GetDrunkLevel = ffi.cast('int(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADBA0)),
        SetDrunkLevel = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xADBB0)),
    
        ApplyCommandTask = ffi.cast(
            'void(__thiscall*)(SCPed*, const char*, int, int, int, int, int, int, int, int, int)',
            sampapi.GetAddress(0xADBD0)
        ),
        DestroyCommandTask = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADC20)),
        EnableCellphone = ffi.cast('void(__thiscall*)(SCPed*, BOOL)',
            sampapi.GetAddress(0xADC70)),
        UsingCellphone = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADCA0)),
        SetFightingStyle = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xADCD0)),
        StartUrinating = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADD00)),
        StopUrinating = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADDE0)),
        DoesUrinating = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADE60)),
        GetLoadedShoppingDataSubsection = ffi.cast('const char*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xADEE0)),
        LoadShoppingDataSubsection = ffi.cast('void(__thiscall*)(SCPed*, const char*)',
            sampapi.GetAddress(0xADF00)),
    
        GetAimedPed = ffi.cast('struct CPed*(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAEB60)),
        SetKeys = ffi.cast('void(__thiscall*)(SCPed*, short, short, short)',
            sampapi.GetAddress(0xAEF40)),
        GetKeys = ffi.cast('short(__thiscall*)(SCPed*, short*, short*)',
            sampapi.GetAddress(0xAF1D0)),
        CreateArrow = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAF330)),
        SetModelIndex = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAFB50)),
        Kill = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAFBD0)),
        SetWeaponAmmo = ffi.cast('void(__thiscall*)(SCPed*, unsigned char, unsigned short)',
            sampapi.GetAddress(0xAFC80)),
        ProcessDancing = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAFCB0)),
        GiveStuff = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAFED0)),
        Destroy = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xB0BA0)),
    
        SetCameraMode = ffi.cast('void(__thiscall*)(SCPed*, char)',
            sampapi.GetAddress(0x141E0)),
        SetCameraExtZoomAndAspectRatio = ffi.cast('void(__thiscall*)(SCPed*, float, float)',
            sampapi.GetAddress(0x14200)),
    
        HasAccessory = ffi.cast('BOOL(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xAEA30)),
        DeleteAccessory = ffi.cast('void(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAEA50)),
        GetAccessoryState = ffi.cast('BOOL(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0xAEAB0)),
        DeleteAllAccessories = ffi.cast('void(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0xB06B0)),
        AddAccessory = ffi.cast('void(__thiscall*)(SCPed*, int, const SAccessory*)',
            sampapi.GetAddress(0xB0710)),
        GetAccessory = ffi.cast('SCObject*(__thiscall*)(SCPed*, int)',
            sampapi.GetAddress(0x13580)),
        GetCameraMode = ffi.cast('char(__thiscall*)(SCPed*)',
            sampapi.GetAddress(0x2D00)),
        GetBonePosition = ffi.cast('void(__thiscall*)(SCPed*, unsigned int, SCVector*)',
            sampapi.GetAddress(0xAE080)),
    }
    
    mt.set_handler('struct SCPed', '__index', SCPed_mt)
    
    return {
        new = CPed_new,
        newWithModel = CPed_newWithModel,
        StuffType = SStuffType,
    }
end

MODULES['v03dl.CPickupPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CPickupPool
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SPickup SPickup;
    #pragma pack(push, 1)
    struct SPickup {
        int m_nModel;
        int m_nType;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SWeaponPickup SWeaponPickup;
    #pragma pack(push, 1)
    struct SWeaponPickup {
        bool m_bExists;
        ID m_nExOwner;
    };
    #pragma pack(pop)
    
    enum {
        MAX_PICKUPS = 4096,
    };
    
    typedef struct SCPickupPool SCPickupPool;
    #pragma pack(push, 1)
    struct SCPickupPool {
        int m_nCount;
        GTAREF m_handle[MAX_PICKUPS];
        int m_nId[MAX_PICKUPS];
        unsigned long m_nTimer[MAX_PICKUPS];
        SWeaponPickup m_weapon[MAX_PICKUPS];
        SPickup m_object[MAX_PICKUPS];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SPickup', 0x14)
    shared.validate_size('struct SWeaponPickup', 0x3)
    shared.validate_size('struct SCPickupPool', 0x23004)
    
    local CPickupPool_constructor = ffi.cast(
        'void(__thiscall*)(SCPickupPool*)',
        sampapi.GetAddress(0x8190)
    )
    
    local CPickupPool_destructor = ffi.cast(
        'void(__thiscall*)(SCPickupPool*)',
        sampapi.GetAddress(0x13310)
    )
    
    local function CPickupPool_new()
        local obj = ffi.gc(
            ffi.new('struct SCPickupPool[1]'),
            CPickupPool_destructor
        )
        CPickupPool_constructor(obj)
        return obj
    end
    
    local SCPickupPool_mt = {
        Create = ffi.cast(
            'void(__thiscall*)(SCPickupPool*, SPickup*, int)',
            sampapi.GetAddress(0x13170)
        ),
    
        CreateWeapon = ffi.cast(
            'void(__thiscall*)(SCPickupPool*, int, SCVector, int, ID)',
            sampapi.GetAddress(0x13080)
        ),
    
        Delete = ffi.cast(
            'void(__thiscall*)(SCPickupPool*, int)',
            sampapi.GetAddress(0x13220)
        ),
    
        DeleteWeapon = ffi.cast(
            'void(__thiscall*)(SCPickupPool*, ID)',
            sampapi.GetAddress(0x13280)
        ),
    
        GetIndex = ffi.cast(
            'int(__thiscall*)(SCPickupPool*, int)',
            sampapi.GetAddress(0x132E0)
        ),
    
        SendNotification = ffi.cast(
            'void(__thiscall*)(SCPickupPool*, int)',
            sampapi.GetAddress(0x13340)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCPickupPool*)',
            sampapi.GetAddress(0x13420)
        ),
    }
    
    mt.set_handler('struct SCPickupPool', '__index', SCPickupPool_mt)
    
    return {
        new = CPickupPool_new,
    }
end

MODULES['v03dl.CPlayerInfo'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CPlayerInfo
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCRemotePlayer SCRemotePlayer;
    
    typedef struct SCPlayerInfo SCPlayerInfo;
    #pragma pack(push, 1)
    struct SCPlayerInfo {
        int m_nScore;
        BOOL m_bIsNPC;
        SCRemotePlayer* m_pPlayer;
        unsigned int m_nPing;
        unsigned int __align;
        unsigned char m_szNick[28];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerInfo', 0x30)
    
    local CPlayerInfo_constructor = ffi.cast(
        'void(__thiscall*)(SCPlayerInfo*, const char*, BOOL)',
        sampapi.GetAddress(0x14060)
    )
    
    local CPlayerInfo_destructor = ffi.cast(
        'void(__thiscall*)(SCPlayerInfo*)',
        sampapi.GetAddress(0x13E10)
    )
    
    local function CPlayerInfo_new(szName, bIsNPC)
        local obj = ffi.gc(
            ffi.new('struct SCPlayerInfo[1]'),
            CPlayerInfo_destructor
        )
        CPlayerInfo_constructor(obj, szName, bIsNPC)
        return obj
    end
    
    return {
        new = CPlayerInfo_new,
    }
end

MODULES['v03dl.CPlayerPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CPlayerPool
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CPlayerInfo'
    shared.require 'v03dl.CRemotePlayer'
    
    shared.ffi.cdef[[
    enum {
        MAX_PLAYERS = 1004,
    };
    
    typedef struct SCLocalPlayer SCLocalPlayer;
    typedef struct SCPlayerPool SCPlayerPool;
    typedef struct SCGamePed SCGamePed;
    typedef struct SCGameObject SCGameObject;
    typedef struct SCObject SCObject;
    
    #pragma pack(push, 1)
    struct SCPlayerPool {
        ID m_nLocalPlayerId;
        int __align;
        unsigned char m_szLocalPlayerName[28];
        SCLocalPlayer* pLocalPlayer;
        int m_nLargestId;
        SCPlayerInfo* m_pObject[1004];
        BOOL m_bNotEmpty[1004];
        BOOL m_bPrevCollisionFlag[1004];
        int m_nLocalPlayerPing;
        int m_nLocalPlayerScore;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerPool', 0x2F42)
    
    local CPlayerPool_constructor = ffi.cast(
        'void(__thiscall*)(SCPlayerPool*)',
        sampapi.GetAddress(0x13E80)
    )
    
    local CPlayerPool_destructor = ffi.cast(
        'void(__thiscall*)(SCPlayerPool*)',
        sampapi.GetAddress(0x13FD0)
    )
    
    local function CPlayerPool_new()
        local obj = ffi.gc(
            ffi.new('struct SCPlayerPool[1]'),
            CPlayerPool_destructor
        )
        CPlayerPool_constructor(obj)
        return obj
    end
    
    local SCPlayerPool_mt = {
        UpdateLargestId = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x13650)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x136C0)
        ),
    
        Find = ffi.cast(
            'ID(__thiscall*)(SCPlayerPool*, SCGamePed*)',
            sampapi.GetAddress(0x137C0)
        ),
    
        Deactivate = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x139F0)
        ),
    
        ForceCollision = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x13B50)
        ),
    
        RestoreCollision = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x13BD0)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCPlayerPool*, ID, int)',
            sampapi.GetAddress(0x13F40)
        ),
    
        Create = ffi.cast(
            'BOOL(__thiscall*)(SCPlayerPool*, ID, const char*, BOOL)',
            sampapi.GetAddress(0x14100)
        ),
    
        GetPlayer = ffi.cast(
            'SCRemotePlayer*(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x10F0)
        ),
    
        GetLocalPlayerName = ffi.cast(
            'const char*(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0xA1D0)
        ),
    
        IsDisconnected = ffi.cast(
            'BOOL(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x10D0)
        ),
    
        IsConnected = ffi.cast(
            'BOOL(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x10B0)
        ),
    
        SetLocalPlayerName = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*, const char*)',
            sampapi.GetAddress(0xB580)
        ),
    
        SetAt = ffi.cast(
            'void(__thiscall*)(SCPlayerPool*, ID, SCPlayerInfo*)',
            sampapi.GetAddress(0x13630)
        ),
    
        GetScore = ffi.cast(
            'int(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x6E290)
        ),
    
        GetPing = ffi.cast(
            'int(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x6E2B0)
        ),
    
        GetName = ffi.cast(
            'const char*(__thiscall*)(SCPlayerPool*, ID)',
            sampapi.GetAddress(0x170D0)
        ),
    
        GetLocalPlayerPing = ffi.cast(
            'int(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x6E2F0)
        ),
    
        GetLocalPlayerScore = ffi.cast(
            'int(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x6E2E0)
        ),
    
        GetCount = ffi.cast(
            'int(__thiscall*)(SCPlayerPool*, BOOL)',
            sampapi.GetAddress(0x138C0)
        ),
    
        GetLocalPlayer = ffi.cast(
            'SCLocalPlayer*(__thiscall*)(SCPlayerPool*)',
            sampapi.GetAddress(0x1A80)
        ),
    
        FindAccessory = ffi.cast(
            'SCObject*(__thiscall*)(SCPlayerPool*, SCGameObject*)',
            sampapi.GetAddress(0x13A40)
        ),
    }
    
    mt.set_handler('struct SCPlayerPool', '__index', SCPlayerPool_mt)
    
    return {
        new = CPlayerPool_new,
    }
end

MODULES['v03dl.CPlayerTags'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CPlayerTags
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct SCPlayerTags SCPlayerTags;
    
    struct IDirect3DDevice9;
    struct IDirect3DStateBlock9;
    struct ID3DXSprite;
    
    #pragma pack(push, 1)
    struct SCPlayerTags {
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DStateBlock9* m_pStates;
        struct ID3DXSprite* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCPlayerTags', 0xC)
    
    local CPlayerTags_constructor = ffi.cast(
        'void(__thiscall*)(SCPlayerTags*, struct IDirect3DDevice9*)',
        sampapi.GetAddress(0x6C730)
    )
    
    local CPlayerTags_destructor = ffi.cast(
        'void(__thiscall*)(SCPlayerTags*)',
        sampapi.GetAddress(0x6C760)
    )
    
    local function CPlayerTags_new(pDevice)
        local obj = ffi.gc(
            ffi.new('struct SCPlayerTags[1]'),
            CPlayerTags_destructor
        )
        CPlayerTags_constructor(obj, pDevice)
        return obj
    end
    
    local SCPlayerTags_mt = {
        EndHealthBar = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6C790)
        ),
    
        BeginLabel = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6C7C0)
        ),
    
        EndLabel = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6C7D0)
        ),
    
        DrawLabel = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*, SCVector*, const char*, D3DCOLOR, float, bool, int)',
            sampapi.GetAddress(0x6C7E0)
        ),
    
        DrawHealthBar = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*, SCVector*, float, float, float)',
            sampapi.GetAddress(0x6CAE0)
        ),
    
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6D090)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6D0C0)
        ),
    
        BeginHealthBar = ffi.cast(
            'void(__thiscall*)(SCPlayerTags*)',
            sampapi.GetAddress(0x6D0F0)
        ),
    }
    
    mt.set_handler('struct SCPlayerTags', '__index', SCPlayerTags_mt)
    
    local function RefPlayerTags()
        return ffi.cast(
            'SCPlayerTags**',
            sampapi.GetAddress(0x2AC9D8)
        )
    end
    
    return {
        new = CPlayerTags_new,
        RefPlayerTags = RefPlayerTags,
    }
end

MODULES['v03dl.CRemotePlayer'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CRemotePlayer
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CMatrix'
    shared.require 'CVector'
    shared.require 'v03dl.CPed'
    shared.require 'v03dl.CVehicle'
    shared.require 'v03dl.Animation'
    shared.require 'v03dl.Synchronization'
    
    shared.ffi.cdef[[
    enum SPlayerState {
        PLAYER_STATE_NONE = 0,
        PLAYER_STATE_ONFOOT = 17,
        PLAYER_STATE_DRIVER = 19,
        PLAYER_STATE_PASSENGER = 18,
        PLAYER_STATE_WASTED = 32,
        PLAYER_STATE_SPAWNED = 33,
    };
    
    enum SUpdateType {
        UPDATE_TYPE_NONE = 0,
        UPDATE_TYPE_ONFOOT = 16,
        UPDATE_TYPE_INCAR = 17,
        UPDATE_TYPE_PASSENGER = 18,
    };
    
    enum SPlayerStatus {
        PLAYER_STATUS_TIMEOUT = 2,
    };
    
    typedef struct SCRemotePlayer SCRemotePlayer;
    
    #pragma pack(push, 1)
    struct SCRemotePlayer {
        ID m_nId;
        ID m_nVehicleId;
        SCPed* m_pPed;
        SCVehicle* m_pVehicle;
    
        int field_14;
        BOOL m_bDrawLabels;
        BOOL m_bHasJetpack;
    
        unsigned char m_nSpecialAction;
        unsigned char m_nTeam;
        unsigned char m_nState;
        unsigned char m_nSeatId;
    
        int field_1C;
        BOOL m_bPassengerDriveBy;
    
        SPassengerData m_passengerData;
        SOnfootData m_onfootData;
        SIncarData m_incarData;
        STrailerData m_trailerData;
        SAimData m_aimData;
    
        int pad_114[3];
    
        SCVector m_onfootTargetPosition;
        SCVector m_onfootTargetSpeed;
        SCVector m_incarTargetPosition;
        SCVector m_incarTargetSpeed;
    
        unsigned char pad_150[64];
    
        SCVector m_positionDifference;
    
        struct {
            float real;
            SCVector imag;
        } m_incarTargetRotation;
    
        float m_fReportedArmour;
        float m_fReportedHealth;
    
        int pad_1B4[3];
    
        SAnimation m_animation;
        unsigned char m_nUpdateType;
    
        TICK m_lastUpdate;
        TICK m_lastTimestamp;
    
        BOOL m_bPerformingCustomAnimation;
        int m_nStatus;
    
        struct {
            SCVector m_direction;
            TICK m_lastUpdate;
            TICK m_lastLook;
        } m_head;
    
        BOOL m_bMarkerState;
    
        struct {
            int x;
            int y;
            int z;
        } m_markerPosition;
    
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    local CRemotePlayer_constructor = ffi.cast(
        'void(__thiscall*)(SCRemotePlayer*)',
        sampapi.GetAddress(0x16250)
    )
    
    local CRemotePlayer_destructor = ffi.cast(
        'void(__thiscall*)(SCRemotePlayer*)',
        sampapi.GetAddress(0x162C0)
    )
    
    local function CRemotePlayer_new()
        local obj = ffi.gc(
            ffi.new('struct SCRemotePlayer[1]'),
            CRemotePlayer_destructor
        )
        CRemotePlayer_constructor(obj)
        return obj
    end
    
    local SCRemotePlayer_mt = {
        ProcessHead = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14240)
        ),
    
        SetMarkerState = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, BOOL)',
            sampapi.GetAddress(0x14390)
        ),
    
        SetMarkerPosition = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, int, int, int)',
            sampapi.GetAddress(0x143D0)
        ),
    
        SurfingOnVehicle = ffi.cast(
            'BOOL(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14470)
        ),
    
        SurfingOnObject = ffi.cast(
            'BOOL(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x144A0)
        ),
    
        ProcessSurfing = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x144D0)
        ),
    
        OnEnterVehicle = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14660)
        ),
    
        OnExitVehicle = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14730)
        ),
    
        ProcessSpecialAction = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14780)
        ),
    
        UpdateOnfootSpeedAndPosition = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x149F0)
        ),
    
        UpdateOnfootRotation = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14D80)
        ),
    
        SetOnfootTargetSpeedAndPosition = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SCVector*, SCVector*)',
            sampapi.GetAddress(0x14E50)
        ),
    
        UpdateIncarSpeedAndPosition = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x14EC0)
        ),
    
        UpdateIncarRotation = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x151C0)
        ),
    
        SetIncarTargetSpeedAndPosition = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, SCVector*)',
            sampapi.GetAddress(0x15330)
        ),
    
        UpdateTrain = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SCMatrix*, SCVector*, float)',
            sampapi.GetAddress(0x153A0)
        ),
    
        UpdateAim = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SAimData*)',
            sampapi.GetAddress(0x154A0)
        ),
    
        UpdateUnoccupied = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SUnoccupiedData*)',
            sampapi.GetAddress(0x15600)
        ),
    
        UpdateTrailer = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, STrailerData*)',
            sampapi.GetAddress(0x15950)
        ),
    
        ResetData = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15C60)
        ),
    
        GetDistanceToPlayer = ffi.cast(
            'float(__thiscall*)(SCRemotePlayer*, SCRemotePlayer*)',
            sampapi.GetAddress(0x15D50)
        ),
    
        GetDistanceToLocalPlayer = ffi.cast(
            'float(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15DD0)
        ),
    
        SetColor = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, D3DCOLOR)',
            sampapi.GetAddress(0x15E00)
        ),
    
        GetColorAsRGBA = ffi.cast(
            'D3DCOLOR(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15E20)
        ),
    
        GetColorAsARGB = ffi.cast(
            'D3DCOLOR(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15E30)
        ),
    
        EnterVehicle = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, ID, BOOL)',
            sampapi.GetAddress(0x15E50)
        ),
    
        ExitVehicle = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15EE0)
        ),
    
        ChangeState = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, char, char)',
            sampapi.GetAddress(0x15F10)
        ),
    
        GetStatus = ffi.cast(
            'int(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x15FD0)
        ),
    
        UpdateBullet = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SBulletData*)',
            sampapi.GetAddress(0x16010)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x16310)
        ),
    
        Spawn = ffi.cast(
            'BOOL(__thiscall*)(SCRemotePlayer*, int, int, int, SCVector*, float, D3DCOLOR, char)',
            sampapi.GetAddress(0x16C50)
        ),
    
        UpdateOnfoot = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SOnfootData*, TICK)',
            sampapi.GetAddress(0x16DA0)
        ),
    
        UpdateIncar = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SIncarData*, TICK)',
            sampapi.GetAddress(0x16E70)
        ),
    
        UpdatePassenger = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, SPassengerData*, TICK)',
            sampapi.GetAddress(0x16F60)
        ),
    
        Remove = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x17040)
        ),
    
        Kill = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x17080)
        ),
    
        Chat = ffi.cast(
            'void(__thiscall*)(SCRemotePlayer*, const char*)',
            sampapi.GetAddress(0x17120)
        ),
    
        DoesExist = ffi.cast(
            'BOOL(__thiscall*)(SCRemotePlayer*)',
            sampapi.GetAddress(0x1080)
        ),
    }
    
    mt.set_handler('struct SCRemotePlayer', '__index', SCRemotePlayer_mt)
    
    return {
        new = CRemotePlayer_new,
    }
end

MODULES['v03dl.CScoreboard'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CScoreboard
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CRect'
    
    shared.ffi.cdef[[
    typedef struct SCScoreboard SCScoreboard;
    
    struct IDirect3DDevice9;
    struct CDXUTDialog;
    struct CDXUTListBox;
    
    #pragma pack(push, 1)
    struct SCScoreboard {
        BOOL m_bIsEnabled;
        int m_nPlayerCount;
        float m_position[2];
        float m_fScalar;
        float m_size[2];
        float pad[5];
        struct IDirect3DDevice9* m_pDevice;
        struct CDXUTDialog* m_pDialog;
        struct CDXUTListBox* m_pListBox;
        int m_nCurrentOffset;
        BOOL m_bIsSorted;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCScoreboard', 0x44)
    
    local CScoreboard_constructor = ffi.cast(
        'void(__thiscall*)(SCScoreboard*, struct IDirect3DDevice9*)',
        sampapi.GetAddress(0x6E460)
    )
    
    local function CScoreboard_new(pDevice)
        local obj = ffi.new('struct SCScoreboard[1]')
        CScoreboard_constructor(obj, pDevice)
        return obj
    end
    
    local SCScoreboard_mt = {
        Recalc = ffi.cast(
            'void(__thiscall*)(SCScoreboard*)',
            sampapi.GetAddress(0x6E360)
        ),
    
        GetRect = ffi.cast(
            'void(__thiscall*)(SCScoreboard*, SCRect*)',
            sampapi.GetAddress(0x6E3C0)
        ),
    
        Close = ffi.cast(
            'void(__thiscall*)(SCScoreboard*, bool)',
            sampapi.GetAddress(0x6E410)
        ),
    
        ResetDialogControls = ffi.cast(
            'void(__thiscall*)(SCScoreboard*, struct CDXUTDialog*)',
            sampapi.GetAddress(0x6E4E0)
        ),
    
        SendNotification = ffi.cast(
            'void(__thiscall*)(SCScoreboard*)',
            sampapi.GetAddress(0x6E640)
        ),
    
        UpdateList = ffi.cast(
            'void(__thiscall*)(SCScoreboard*)',
            sampapi.GetAddress(0x6E760)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCScoreboard*)',
            sampapi.GetAddress(0x6EAF0)
        ),
    
        Enable = ffi.cast(
            'void(__thiscall*)(SCScoreboard*)',
            sampapi.GetAddress(0x6EE10)
        ),
    }
    
    mt.set_handler('struct SCScoreboard', '__index', SCScoreboard_mt)
    
    local function RefScoreboard()
        return ffi.cast(
            'SCScoreboard**',
            sampapi.GetAddress(0x2AC9DC)
        )
    end
    
    return {
        new = CScoreboard_new,
        RefScoreboard = RefScoreboard,
    }
end

MODULES['v03dl.CSpawnScreen'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CSpawnScreen
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CFonts'
    
    shared.ffi.cdef[[
    typedef struct SCSpawnScreen SCSpawnScreen;
    
    struct IDirect3DDevice9;
    struct IDirect3DTexture9;
    struct IDirect3DStateBlock9;
    
    #pragma pack(push, 1)
    struct SCSpawnScreen {
        BOOL m_bEnabled;
        char* m_szSpawnText;
        SCFonts* m_pFont;
        struct IDirect3DDevice9* m_pDevice;
        struct IDirect3DTexture9* m_pTexture;
        struct IDirect3DStateBlock9* m_pStateBlockSaved;
        struct IDirect3DStateBlock9* m_pStateBlockDraw;
        void* m_pSprite;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSpawnScreen', 0x20)
    
    local CSpawnScreen_constructor = ffi.cast(
        'void(__thiscall*)(SCSpawnScreen*, struct IDirect3DDevice9*)',
        sampapi.GetAddress(0x70990)
    )
    
    local CSpawnScreen_destructor = ffi.cast(
        'void(__thiscall*)(SCSpawnScreen*)',
        sampapi.GetAddress(0x709D0)
    )
    
    local function CSpawnScreen_new(pDevice)
        local obj = ffi.gc(
            ffi.new('struct SCSpawnScreen[1]'),
            CSpawnScreen_destructor
        )
        CSpawnScreen_constructor(obj, pDevice)
        return obj
    end
    
    local SCSpawnScreen_mt = {
        SetText = ffi.cast(
            'void(__thiscall*)(SCSpawnScreen*, const char*)',
            sampapi.GetAddress(0x70630)
        ),
    
        OnResetDevice = ffi.cast(
            'void(__thiscall*)(SCSpawnScreen*)',
            sampapi.GetAddress(0x70690)
        ),
    
        OnLostDevice = ffi.cast(
            'void(__thiscall*)(SCSpawnScreen*)',
            sampapi.GetAddress(0x70940)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCSpawnScreen*)',
            sampapi.GetAddress(0x70A30)
        ),
    }
    
    mt.set_handler('struct SCSpawnScreen', '__index', SCSpawnScreen_mt)
    
    local function RefSpawnScreen()
        return ffi.cast(
            'SCSpawnScreen**',
            sampapi.GetAddress(0x2ACA20)
        )
    end
    
    return {
        RefSpawnScreen = RefSpawnScreen,
        new = CSpawnScreen_new,
    }
end

MODULES['v03dl.CSrvNetStats'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CSrvNetStats
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCSrvNetStats SCSrvNetStats;
    
    struct IDirect3DDevice9;
    
    #pragma pack(push, 1)
    struct SCSrvNetStats {
        unsigned long m_dwLastTotalBytesSent;
        unsigned long m_dwLastTotalBytesRecv;
        unsigned long m_dwLastUpdateTick;
        unsigned long m_dwBPSUpload;
        unsigned long m_dwBPSDownload;
        struct IDirect3DDevice9* m_pDevice;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCSrvNetStats', 0x18)
    
    local CSrvNetStats_constructor = ffi.cast(
        'void(__thiscall*)(SCSrvNetStats*, struct IDirect3DDevice9*)',
        sampapi.GetAddress(0x70CC0)
    )
    
    local function CSrvNetStats_new(pDevice)
        local obj = ffi.new('struct SCSrvNetStats[1]')
        CSrvNetStats_constructor(obj, pDevice)
        return obj
    end
    
    local SCSrvNetStats_mt = {
        Draw = ffi.cast(
            'void(__thiscall*)(SCSrvNetStats*)',
            sampapi.GetAddress(0x70D00)
        ),
    }
    
    mt.set_handler('struct SCSrvNetStats', '__index', SCSrvNetStats_mt)
    
    local function RefServerNetStatistics()
        return ffi.cast(
            'SCSrvNetStats**',
            sampapi.GetAddress(0x2ACA00)
        )
    end
    
    return {
        new = CSrvNetStats_new,
        RefServerNetStatistics = RefServerNetStatistics,
    }
end

MODULES['v03dl.CTextDraw'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CTextDraw
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    typedef struct STransmit STransmit;
    typedef struct SData SData;
    typedef struct SCTextDraw SCTextDraw;
    
    #pragma pack(push, 1)
    
    struct STransmit {
        union {
            struct {
                unsigned char m_bBox : 1;
                unsigned char m_bLeft : 1;
                unsigned char m_bRight : 1;
                unsigned char m_bCenter : 1;
                unsigned char m_bProportional : 1;
            };
            unsigned char m_nFlags;
        };
    
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        float m_fBoxWidth;
        float m_fBoxHeight;
        D3DCOLOR m_boxColor;
        unsigned char m_nShadow;
        bool m_bOutline;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nStyle;
        unsigned char unknown;
        float m_fX;
        float m_fY;
        unsigned short m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        unsigned short m_aColor[2];
    };
    
    struct SData {
        float m_fLetterWidth;
        float m_fLetterHeight;
        D3DCOLOR m_letterColor;
        unsigned char unknown;
        unsigned char m_bCenter;
        unsigned char m_bBox;
        float m_fBoxSizeX;
        float m_fBoxSizeY;
        D3DCOLOR m_boxColor;
        unsigned char m_nProportional;
        D3DCOLOR m_backgroundColor;
        unsigned char m_nShadow;
        unsigned char m_nOutline;
        unsigned char m_bLeft;
        unsigned char m_bRight;
        int m_nStyle;
        float m_fX;
        float m_fY;
        unsigned char pad_[8];
        unsigned long field_99B;
        unsigned long field_99F;
        unsigned long m_nIndex;
        unsigned char field_9A7;
        unsigned short m_nModel;
        SCVector m_rotation;
        float m_fZoom;
        unsigned short m_aColor[2];
        unsigned char field_9BE;
        unsigned char field_9BF;
        unsigned char field_9C0;
        unsigned long field_9C1;
        unsigned long field_9C5;
        unsigned long field_9C9;
        unsigned long field_9CD;
        unsigned char field_9D1;
        unsigned long field_9D2;
    };
    
    struct SCTextDraw {
        char m_szText[801];
        char m_szString[1602];
        SData m_data;
    };
    
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct STransmit', 0x3F)
    shared.validate_size('struct SData', 0x73)
    shared.validate_size('struct SCTextDraw', 0x9D6)
    
    local CTextDraw_constructor = ffi.cast(
        'void(__thiscall*)(SCTextDraw*, STransmit*, const char*)',
        sampapi.GetAddress(0xB32E0)
    )
    
    local CTextDraw_destructor = ffi.cast(
        'void(__thiscall*)(SCTextDraw*)',
        sampapi.GetAddress(0xB2B50)
    )
    
    local function CTextDraw_new(pTransmit, szText)
        local obj = ffi.gc(
            ffi.new('struct SCTextDraw[1]'),
            CTextDraw_destructor
        )
    
        CTextDraw_constructor(obj, pTransmit, szText)
        return obj
    end
    
    local SCTextDraw_mt = {
        SetText = ffi.cast(
            'void(__thiscall*)(SCTextDraw*, const char*)',
            sampapi.GetAddress(0xB2B60)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCTextDraw*)',
            sampapi.GetAddress(0xB3080)
        ),
    }
    
    mt.set_handler('struct SCTextDraw', '__index', SCTextDraw_mt)
    
    return {
        new = CTextDraw_new,
    }
end

MODULES['v03dl.CTextDrawPool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CTextDrawPool
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CTextDraw'
    
    shared.ffi.cdef[[
    enum {
        MAX_TEXTDRAWS = 2048,
        MAX_LOCAL_TEXTDRAWS = 256,
    };
    
    typedef struct SCTextDrawPool SCTextDrawPool;
    
    #pragma pack(push, 1)
    struct SCTextDrawPool {
        BOOL m_bNotEmpty[MAX_TEXTDRAWS + MAX_LOCAL_TEXTDRAWS];
        SCTextDraw* m_pObject[MAX_TEXTDRAWS + MAX_LOCAL_TEXTDRAWS];
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawPool', 0x4800)
    
    local CTextDrawPool_constructor = ffi.cast(
        'void(__thiscall*)(SCTextDrawPool*)',
        sampapi.GetAddress(0x1E260)
    )
    
    local CTextDrawPool_destructor = ffi.cast(
        'void(__thiscall*)(SCTextDrawPool*)',
        sampapi.GetAddress(0x1E390)
    )
    
    local function CTextDrawPool_new()
        local obj = ffi.gc(
            ffi.new('struct SCTextDrawPool[1]'),
            CTextDrawPool_destructor
        )
    
        CTextDrawPool_constructor(obj)
        return obj
    end
    
    local SCTextDrawPool_mt = {
        Delete = ffi.cast(
            'void(__thiscall*)(SCTextDrawPool*, ID)',
            sampapi.GetAddress(0x1E2B0)
        ),
    
        Draw = ffi.cast(
            'void(__thiscall*)(SCTextDrawPool*)',
            sampapi.GetAddress(0x1E2F0)
        ),
    
        Create = ffi.cast(
            'SCTextDraw*(__thiscall*)(SCTextDrawPool*, int, STransmit*, const char*)',
            sampapi.GetAddress(0x1E3D0)
        ),
    }
    
    mt.set_handler('struct SCTextDrawPool', '__index', SCTextDrawPool_mt)
    
    return {
        new = CTextDrawPool_new,
    }
end

MODULES['v03dl.CTextDrawSelection'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CTextDrawSelection
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCTextDrawSelection SCTextDrawSelection;
    
    #pragma pack(push, 1)
    struct SCTextDrawSelection {
        BOOL m_bIsActive;
        D3DCOLOR m_hoveredColor;
        ID m_nHoveredId;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCTextDrawSelection', 0x0A)
    
    local SCTextDrawSelection_mt = {
        ResetTextDraws = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*)',
            sampapi.GetAddress(0x70D50)
        ),
    
        RawProcess = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*)',
            sampapi.GetAddress(0x70DB0)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*)',
            sampapi.GetAddress(0x70EB0)
        ),
    
        Enable = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*, D3DCOLOR)',
            sampapi.GetAddress(0x70EE0)
        ),
    
        SendNotification = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*)',
            sampapi.GetAddress(0x70F20)
        ),
    
        Disable = ffi.cast(
            'void(__thiscall*)(SCTextDrawSelection*)',
            sampapi.GetAddress(0x70FC0)
        ),
    
        MsgProc = ffi.cast(
            'BOOL(__thiscall*)(SCTextDrawSelection*, int, int, int)',
            sampapi.GetAddress(0x71010)
        ),
    }
    
    mt.set_handler('struct SCTextDrawSelection', '__index', SCTextDrawSelection_mt)
    
    local function CTextDrawSelection_new()
        local obj = ffi.new('struct SCTextDrawSelection[1]')
        obj[0].m_bIsActive = 0
        obj[0].m_hoveredColor = 0xFFFFFFFF
        obj[0].m_nHoveredId = -1
        return obj
    end
    
    local function RefTextDrawSelection()
        return ffi.cast(
            'SCTextDrawSelection**',
            sampapi.GetAddress(0x2AC9F8)
        )
    end
    
    return {
        new = CTextDrawSelection_new,
        RefTextDrawSelection = RefTextDrawSelection,
    }
end

MODULES['v03dl.CVehicle'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CVehicle
    
    --[[
        Project: SAMP-API.lua
        Version: SA-MP 0.3.DL-1
    ]]
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CEntity'
    shared.require 'CMatrix'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_LICENSE_PLATE_TEXT = 32,
    };
    
    typedef struct SCVehicle SCVehicle;
    
    struct CEntity;
    struct CVehicle;
    struct IDirect3DTexture9;
    
    #pragma pack(push, 1)
    struct SCVehicle {
        // CEntity base fields (flattened for LuaJIT FFI)
        void** m_lpVtbl;
        char pad_4[60];
        struct CEntity* m_pGameEntity;
        GTAREF m_handle;
    
        // CVehicle fields
        SCVehicle* m_pTrailer;
        struct CVehicle* m_pGameVehicle;
        BOOL m_bEngineOn;
        BOOL m_bIsLightsOn;
        BOOL m_bIsInvulnerable;
        int pad_5c;
        BOOL m_bIsLocked;
        bool m_bIsObjective;
        BOOL m_bObjectiveBlipCreated;
        TICK m_timeSinceLastDriven;
        BOOL m_bHasBeenDriven;
        int pad_71;
        BOOL m_bEngineState;
        unsigned char m_nPrimaryColor;
        unsigned char m_nSecondaryColor;
        BOOL m_bNeedsToUpdateColor;
        BOOL m_bUnoccupiedSync;
        BOOL m_bRemoteUnocSync;
        BOOL m_bKeepModelLoaded;
        BOOL m_bHasSiren;
        struct IDirect3DTexture9* m_pLicensePlate;
        char m_szLicensePlateText[MAX_LICENSE_PLATE_TEXT + 1];
        GTAREF m_marker;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SCVehicle', 0xB8)
    
    local CVehicle_constructor = ffi.cast(
        'void(__thiscall*)(SCVehicle*, int, SCVector, float, BOOL, BOOL)',
        sampapi.GetAddress(0xB7F00)
    )
    
    local function CVehicle_new(nModel, position, fRotation, bKeepModelLoaded, bHasSiren)
        local obj = ffi.new('struct SCVehicle[1]')
        CVehicle_constructor(
            obj,
            nModel,
            position,
            fRotation,
            bKeepModelLoaded,
            bHasSiren
        )
        return obj
    end
    
    local SCVehicle_mt = {
        ChangeInterior = ffi.cast(
            'void(__thiscall*)(SCVehicle*, int)',
            sampapi.GetAddress(0xB6BD0)
        ),
    
        ResetPointers = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6C00)
        ),
    
        HasDriver = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6C20)
        ),
    
        IsOccupied = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6C70)
        ),
    
        SetInvulnerable = ffi.cast(
            'void(__thiscall*)(SCVehicle*, BOOL)',
            sampapi.GetAddress(0xB6CD0)
        ),
    
        SetLocked = ffi.cast(
            'void(__thiscall*)(SCVehicle*, BOOL)',
            sampapi.GetAddress(0xB6D70)
        ),
    
        GetHealth = ffi.cast(
            'float(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6DE0)
        ),
    
        SetHealth = ffi.cast(
            'void(__thiscall*)(SCVehicle*, float)',
            sampapi.GetAddress(0xB6E00)
        ),
    
        SetColor = ffi.cast(
            'void(__thiscall*)(SCVehicle*, NUMBER, NUMBER)',
            sampapi.GetAddress(0xB6E20)
        ),
    
        UpdateColor = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6E70)
        ),
    
        GetSubtype = ffi.cast(
            'int(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6ED0)
        ),
    
        IsSunk = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6EF0)
        ),
    
        IsWrecked = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6F10)
        ),
    
        DriverIsPlayerPed = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6F30)
        ),
    
        HasPlayerPed = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6F60)
        ),
    
        IsTrainPart = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6FA0)
        ),
    
        HasTurret = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB6FE0)
        ),
    
        EnableSiren = ffi.cast(
            'void(__thiscall*)(SCVehicle*, bool)',
            sampapi.GetAddress(0xB7080)
        ),
    
        SirenEnabled = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB70A0)
        ),
    
        SetLandingGearState = ffi.cast(
            'void(__thiscall*)(SCVehicle*, BOOL)',
            sampapi.GetAddress(0xB70E0)
        ),
    
        GetLandingGearState = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7170)
        ),
    
        SetHydraThrusters = ffi.cast(
            'void(__thiscall*)(SCVehicle*, int)',
            sampapi.GetAddress(0xB71E0)
        ),
    
        GetHydraThrusters = ffi.cast(
            'int(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7200)
        ),
    
        ProcessMarkers = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7220)
        ),
    
        Lock = ffi.cast(
            'void(__thiscall*)(SCVehicle*, BOOL)',
            sampapi.GetAddress(0xB7380)
        ),
    
        UpdateLastDrivenTime = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB73B0)
        ),
    
        GetTrainSpeed = ffi.cast(
            'float(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7420)
        ),
    
        SetTrainSpeed = ffi.cast(
            'void(__thiscall*)(SCVehicle*, float)',
            sampapi.GetAddress(0xB7440)
        ),
    
        SetTires = ffi.cast(
            'void(__thiscall*)(SCVehicle*, char)',
            sampapi.GetAddress(0xB7480)
        ),
    
        GetTires = ffi.cast(
            'char(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7570)
        ),
    
        UpdateDamage = ffi.cast(
            'void(__thiscall*)(SCVehicle*, int, int, char)',
            sampapi.GetAddress(0xB7600)
        ),
    
        GetPanelsDamage = ffi.cast(
            'int(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB76C0)
        ),
    
        GetDoorsDamage = ffi.cast(
            'int(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB76F0)
        ),
    
        GetLightsDamage = ffi.cast(
            'char(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7720)
        ),
    
        AttachTrailer = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7750)
        ),
    
        DetachTrailer = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7770)
        ),
    
        SetTrailer = ffi.cast(
            'void(__thiscall*)(SCVehicle*, SCVehicle*)',
            sampapi.GetAddress(0xB77C0)
        ),
    
        GetTrailer = ffi.cast(
            'SCVehicle*(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB77D0)
        ),
    
        GetTractor = ffi.cast(
            'SCVehicle*(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7830)
        ),
    
        IsTrailer = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB78B0)
        ),
    
        IsTowtruck = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7910)
        ),
    
        IsRC = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7940)
        ),
    
        EnableLights = ffi.cast(
            'void(__thiscall*)(SCVehicle*, bool)',
            sampapi.GetAddress(0xB7990)
        ),
    
        RemovePassengers = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7A20)
        ),
    
        AddComponent = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*, unsigned short)',
            sampapi.GetAddress(0xB7B00)
        ),
    
        RemoveComponent = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*, unsigned short)',
            sampapi.GetAddress(0xB7BE0)
        ),
    
        SetPaintjob = ffi.cast(
            'void(__thiscall*)(SCVehicle*, NUMBER)',
            sampapi.GetAddress(0xB7C20)
        ),
    
        DoesExist = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7C70)
        ),
    
        SetLicensePlateText = ffi.cast(
            'void(__thiscall*)(SCVehicle*, const char*)',
            sampapi.GetAddress(0xB7C80)
        ),
    
        SetRotation = ffi.cast(
            'void(__thiscall*)(SCVehicle*, float)',
            sampapi.GetAddress(0xB7CA0)
        ),
    
        ConstructLicensePlate = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7CD0)
        ),
    
        ShutdownLicensePlate = ffi.cast(
            'void(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7D20)
        ),
    
        HasSiren = ffi.cast(
            'BOOL(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7E60)
        ),
    
        GetMaxPassengers = ffi.cast(
            'char(__thiscall*)(SCVehicle*)',
            sampapi.GetAddress(0xB7E70)
        ),
    
        SetWindowOpenFlag = ffi.cast(
            'void(__thiscall*)(SCVehicle*, NUMBER)',
            sampapi.GetAddress(0xB7EA0)
        ),
    
        ClearWindowOpenFlag = ffi.cast(
            'void(__thiscall*)(SCVehicle*, NUMBER)',
            sampapi.GetAddress(0xB7ED0)
        ),
    
        EnableEngine = ffi.cast(
            'void(__thiscall*)(SCVehicle*, BOOL)',
            sampapi.GetAddress(0xB85A0)
        ),
    }
    
    mt.set_handler('struct SCVehicle', '__index', SCVehicle_mt)
    
    return {
        new = CVehicle_new,
    }
end

MODULES['v03dl.CVehiclePool'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.CVehiclePool
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local mt = __bundle_require("metatype")local ffi = require 'ffi'
    
    shared.require 'v03dl.CVehicle'
    shared.require 'CVector'
    
    shared.ffi.cdef[[
    enum {
        MAX_VEHICLES = 2000,
        WAITING_LIST_SIZE = 100,
    };
    
    typedef struct SCGameVehicle SCGameVehicle;
    typedef struct SVehicleInfo SVehicleInfo;
    typedef struct SCVehiclePool SCVehiclePool;
    
    #pragma pack(push, 1)
    
    struct SVehicleInfo {
        ID m_nId;
        int m_nType;
        SCVector m_position;
        float m_fRotation;
        NUMBER m_nPrimaryColor;
        NUMBER m_nSecondaryColor;
        float m_fHealth;
        char m_nInterior;
        int m_nDoorDamageStatus;
        int m_nPanelDamageStatus;
        char m_nLightDamageStatus;
        bool m_bDoorsLocked;
        bool m_bHasSiren;
    };
    
    struct SCVehiclePool {
        int m_nCount;
    
        struct {
            SVehicleInfo m_entry[100];
            BOOL m_bNotEmpty[100];
        } m_waiting;
    
        SCVehicle* m_pObject[2000];
        BOOL m_bNotEmpty[2000];
        SCGameVehicle* m_pGameObject[2000];
        int pad_6ef4[2000];
        ID m_nLastUndrivenId[2000];
        TICK m_lastUndrivenProcessTick[2000];
        BOOL m_bIsActive[2000];
        BOOL m_bIsDestroyed[2000];
        TICK m_tickWhenDestroyed[2000];
        SCVector m_spawnedAt[2000];
        BOOL m_bNeedsToInitializeLicensePlates;
    };
    
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SVehicleInfo', 0x28)
    shared.validate_size('struct SCVehiclePool', 0x17898)
    
    local CVehiclePool_constructor =
        ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1E4D0))
    
    local CVehiclePool_destructor =
        ffi.cast('void(__thiscall*)(SCVehiclePool*)', sampapi.GetAddress(0x1EB20))
    
    local function CVehiclePool_new()
        local obj = ffi.gc(
            ffi.new('struct SCVehiclePool[1]'),
            CVehiclePool_destructor
        )
        CVehiclePool_constructor(obj)
        return obj
    end
    
    local SCVehiclePool_mt = {
        UpdateCount = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1E470)
        ),
    
        Delete = ffi.cast(
            'BOOL(__thiscall*)(SCVehiclePool*, ID)',
            sampapi.GetAddress(0x1E540)
        ),
    
        ChangeInterior = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*, ID, int)',
            sampapi.GetAddress(0x1E5C0)
        ),
    
        SetParams = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*, ID, bool, bool)',
            sampapi.GetAddress(0x1E5F0)
        ),
    
        Find = ffi.cast(
            'ID(__thiscall*)(SCVehiclePool*, SCGameVehicle*)',
            sampapi.GetAddress(0x1E650)
        ),
    
        GetRefById = ffi.cast(
            'GTAREF(__thiscall*)(SCVehiclePool*, int)',
            sampapi.GetAddress(0x1E680)
        ),
    
        GetRefByGameVehicle = ffi.cast(
            'GTAREF(__thiscall*)(SCVehiclePool*, SCGameVehicle*)',
            sampapi.GetAddress(0x1E6A0)
        ),
    
        GetNearest = ffi.cast(
            'ID(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1E6C0)
        ),
    
        GetNearestToPoint = ffi.cast(
            'ID(__thiscall*)(SCVehiclePool*, SCVector)',
            sampapi.GetAddress(0x1E730)
        ),
    
        AddToWaitingList = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*, const SVehicleInfo*)',
            sampapi.GetAddress(0x1E7D0)
        ),
    
        ConstructLicensePlates = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1E830)
        ),
    
        ShutdownLicensePlates = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1E8A0)
        ),
    
        Create = ffi.cast(
            'BOOL(__thiscall*)(SCVehiclePool*, SVehicleInfo*)',
            sampapi.GetAddress(0x1EB40)
        ),
    
        SendDestroyNotification = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*, ID)',
            sampapi.GetAddress(0x1ECF0)
        ),
    
        ProcessWaitingList = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1EDC0)
        ),
    
        Process = ffi.cast(
            'void(__thiscall*)(SCVehiclePool*)',
            sampapi.GetAddress(0x1EE80)
        ),
    
        Get = ffi.cast(
            'SCVehicle*(__thiscall*)(SCVehiclePool*, ID)',
            sampapi.GetAddress(0x1120)
        ),
    
        DoesExist = ffi.cast(
            'BOOL(__thiscall*)(SCVehiclePool*, ID)',
            sampapi.GetAddress(0x1150)
        ),
    }
    
    mt.set_handler('struct SCVehiclePool', '__index', SCVehiclePool_mt)
    
    return {
        new = CVehiclePool_new,
    }
end

MODULES['v03dl.Commands'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Commands
    
    local sampapi = require 'sampapi'
    local ffi = require 'ffi'
    
    local function getCommand(address)
        return ffi.cast('CMDPROC', sampapi.GetAddress(address))
    end
    
    local Default = getCommand(0x67F50)
    local TestDeathWindow = getCommand(0x67F70)
    local ToggleCameraTargetLabels = getCommand(0x68050)
    local SetChatPageSize = getCommand(0x68060)
    local SetChatFontSize = getCommand(0x680E0)
    local DrawNameTagStatus = getCommand(0x68190)
    local DrawChatTimestamps = getCommand(0x681A0)
    local ToggleAudioStreamMessages = getCommand(0x68200)
    local ToggleURLMessages = getCommand(0x68270)
    local PrintMemory = getCommand(0x682F0)
    local SetFrameLimiter = getCommand(0x68310)
    local ToggleHeadMoves = getCommand(0x683A0)
    local Quit = getCommand(0x68420)
    local CmpStat = getCommand(0x68430)
    local SavePosition = getCommand(0x68440)
    local SavePositionOnly = getCommand(0x685C0)
    local PrintCurrentInterior = getCommand(0x68A10)
    local ToggleObjectsLight = getCommand(0x68A40)
    local ToggleDebugLabels = getCommand(0x68A60)
    local SendRconCommand = getCommand(0x68A70)
    
    local Debug = {
        SetPlayerSkin = getCommand(0x68740),
        CreateVehicle = getCommand(0x687B0),
        EnableVehicleSelection = getCommand(0x688F0),
        SetWorldWeather = getCommand(0x68910),
        SetWorldTime = getCommand(0x68960),
    }
    
    local Setup = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0x68B50)
    )
    
    return {
        Default = Default,
        TestDeathWindow = TestDeathWindow,
        ToggleCameraTargetLabels = ToggleCameraTargetLabels,
        SetChatPageSize = SetChatPageSize,
        SetChatFontSize = SetChatFontSize,
        DrawNameTagStatus = DrawNameTagStatus,
        DrawChatTimestamps = DrawChatTimestamps,
        ToggleAudioStreamMessages = ToggleAudioStreamMessages,
        ToggleURLMessages = ToggleURLMessages,
        PrintMemory = PrintMemory,
        SetFrameLimiter = SetFrameLimiter,
        ToggleHeadMoves = ToggleHeadMoves,
        Quit = Quit,
        CmpStat = CmpStat,
        SavePosition = SavePosition,
        SavePositionOnly = SavePositionOnly,
        PrintCurrentInterior = PrintCurrentInterior,
        ToggleObjectsLight = ToggleObjectsLight,
        ToggleDebugLabels = ToggleDebugLabels,
        SendRconCommand = SendRconCommand,
        Debug = Debug,
        Setup = Setup,
    }
end

MODULES['v03dl.ControllerState'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.ControllerState
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    
    shared.ffi.cdef[[
    typedef struct SControllerState SControllerState;
    
    #pragma pack(push, 1)
    struct SControllerState {
        short m_sLeftStickX;
        short m_sLeftStickY;
    
        union {
            struct {
                unsigned char m_bLeftShoulder1 : 1;
                unsigned char m_bShockButtonL : 1;
                unsigned char m_bButtonCircle : 1;
                unsigned char m_bButtonCross : 1;
                unsigned char m_bButtonTriangle : 1;
                unsigned char m_bButtonSquare : 1;
                unsigned char m_bRightShoulder2 : 1;
                unsigned char m_bRightShoulder1 : 1;
    
                unsigned char m_bLeftShoulder2 : 1;
                unsigned char m_bShockButtonR : 1;
                unsigned char m_bPedWalk : 1;
                unsigned char m_bRightStickDown : 1;
                unsigned char m_bRightStickUp : 1;
                unsigned char m_bRightStickRight : 1;
                unsigned char m_bRightStickLeft : 1;
            };
    
            short m_value;
        };
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('struct SControllerState', 0x6)
    
    return {}
end

MODULES['v03dl.DebugScript'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.DebugScript
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v03dl.CObjectPool'
    
    shared.ffi.cdef[[
    enum {
        LINE_BUFFER_LENGTH = 256,
    };
    
    typedef struct SCObjectPool SCObjectPool;
    ]]
    
    local function RefPrivateObjectPool()
        return ffi.cast(
            'SCObjectPool**',
            sampapi.GetAddress(0x18DE44)
        )
    end
    
    local function RefObjectCount()
        return ffi.cast(
            'unsigned short*',
            sampapi.GetAddress(0x18DE48)
        )
    end
    
    local function RefNewCameraPos()
        return ffi.cast(
            'SCVector*',
            sampapi.GetAddress(0x18DE38)
        )
    end
    
    local Initialize = ffi.cast(
        'void(__cdecl*)(const char*)',
        sampapi.GetAddress(0x9E7F0)
    )
    
    local ProcessLine = ffi.cast(
        'void(__cdecl*)(const char*)',
        sampapi.GetAddress(0x9E6E0)
    )
    
    local GetCommandParams = ffi.cast(
        'char*(__cdecl*)(char*)',
        sampapi.GetAddress(0x9E2F0)
    )
    
    local CreateVehicle = ffi.cast(
        'void(__cdecl*)(const char*)',
        sampapi.GetAddress(0x9E450)
    )
    
    local CreateObject = ffi.cast(
        'void(__cdecl*)(const char*)',
        sampapi.GetAddress(0x9E340)
    )
    
    return {
        RefPrivateObjectPool = RefPrivateObjectPool,
        RefObjectCount = RefObjectCount,
        RefNewCameraPos = RefNewCameraPos,
    
        Initialize = Initialize,
        ProcessLine = ProcessLine,
        GetCommandParams = GetCommandParams,
        CreateVehicle = CreateVehicle,
        CreateObject = CreateObject,
    }
end

MODULES['v03dl.Exception'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Exception
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_EXCEPTIONS = 9,
    };
    ]]
    
    local function RefCount()
        return ffi.cast(
            'int*',
            sampapi.GetAddress(0x163A70)
        )
    end
    
    local function RefContextRecord()
        return ffi.cast(
            'void**',
            sampapi.GetAddress(0x15FA68)
        )
    end
    
    local function ArrayCrashDialogText()
        return ffi.cast(
            'char*',
            sampapi.GetAddress(0x15FA70)
        )
    end
    
    local Print = ffi.cast(
        'BOOL(__stdcall*)(int, void*, const char*)',
        sampapi.GetAddress(0x60470)
    )
    
    local SendCrashReport = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0x60260)
    )
    
    local CrashDialogProc = ffi.cast(
        'BOOL(__stdcall*)(void*, unsigned int, unsigned int, long)',
        sampapi.GetAddress(0x60330)
    )
    
    local ConstructCrashDialogText = ffi.cast(
        'void(__cdecl*)(BOOL)',
        sampapi.GetAddress(0x60070)
    )
    
    local Handler = ffi.cast(
        'long(__stdcall*)(void*)',
        sampapi.GetAddress(0x60430)
    )
    
    return {
        RefCount = RefCount,
        RefContextRecord = RefContextRecord,
        ArrayCrashDialogText = ArrayCrashDialogText,
    
        Print = Print,
        SendCrashReport = SendCrashReport,
        CrashDialogProc = CrashDialogProc,
        ConstructCrashDialogText = ConstructCrashDialogText,
        Handler = Handler,
    }
end

MODULES['v03dl.GUI'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.GUI
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct CDXUTDialog CDXUTDialog;
    typedef struct CDXUTControl CDXUTControl;
    typedef struct CDXUTDialogResourceManager CDXUTDialogResourceManager;
    typedef struct IDirect3DSurface9 IDirect3DSurface9;
    typedef struct IDirect3DDevice9 IDirect3DDevice9;
    ]]
    
    local function RefResourceMgr()
        return ffi.cast(
            'CDXUTDialogResourceManager**',
            sampapi.GetAddress(0x2ACAB0)
        )
    end
    
    local function RefGameUi()
        return ffi.cast(
            'CDXUTDialog**',
            sampapi.GetAddress(0x2ACAB4)
        )
    end
    
    local function RefScoreboard()
        return ffi.cast(
            'CDXUTDialog**',
            sampapi.GetAddress(0x2ACAB8)
        )
    end
    
    local function RefDialog()
        return ffi.cast(
            'CDXUTDialog**',
            sampapi.GetAddress(0x2ACAC0)
        )
    end
    
    local function RefClassSelection()
        return ffi.cast(
            'CDXUTDialog**',
            sampapi.GetAddress(0x2ACABC)
        )
    end
    
    local function RefCursor()
        return ffi.cast(
            'IDirect3DSurface9**',
            sampapi.GetAddress(0x2ACACC)
        )
    end
    
    local function RefDevice()
        return ffi.cast(
            'IDirect3DDevice9**',
            sampapi.GetAddress(0x2AC9D0)
        )
    end
    
    local Initialize = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xC6CE0)
    )
    
    local OnLostDevice = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xC5620)
    )
    
    local OnResetDevice = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xC5880)
    )
    
    local GameUIEventHandler = ffi.cast(
        'void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)',
        sampapi.GetAddress(0xC6BF0)
    )
    
    local ScoreboardEventHandler = ffi.cast(
        'void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)',
        sampapi.GetAddress(0xC6C30)
    )
    
    local DialogEventHandler = ffi.cast(
        'void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)',
        sampapi.GetAddress(0xC6B60)
    )
    
    local ClassSelectionEventHandler = ffi.cast(
        'void(__stdcall*)(unsigned int, int, CDXUTControl*, void*)',
        sampapi.GetAddress(0xC6C60)
    )
    
    return {
        RefResourceMgr = RefResourceMgr,
        RefGameUi = RefGameUi,
        RefScoreboard = RefScoreboard,
        RefDialog = RefDialog,
        RefClassSelection = RefClassSelection,
        RefCursor = RefCursor,
        RefDevice = RefDevice,
    
        Initialize = Initialize,
        OnLostDevice = OnLostDevice,
        OnResetDevice = OnResetDevice,
    
        GameUIEventHandler = GameUIEventHandler,
        ScoreboardEventHandler = ScoreboardEventHandler,
        DialogEventHandler = DialogEventHandler,
        ClassSelectionEventHandler = ClassSelectionEventHandler,
    }
end

MODULES['v03dl.InputHandler'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.InputHandler
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    enum {
        MAX_ANTICHEAT_DETECT_COUNT = 0xA,
    };
    ]]
    
    local SwitchWindowedMode = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0x60D90)
    )
    
    local function RefPrevWindowProc()
        return ffi.cast(
            'void**',
            sampapi.GetAddress(0x16BE78)
        )
    end
    
    local function RefAntiCheatDetectCount()
        return ffi.cast(
            'unsigned int*',
            sampapi.GetAddress(0x2ACA60)
        )
    end
    
    local WindowProc = ffi.cast(
        'int(__stdcall*)(unsigned int, unsigned int, long)',
        sampapi.GetAddress(0x610D0)
    )
    
    local KeyPressHandler = ffi.cast(
        'BOOL(__cdecl*)(unsigned int)',
        sampapi.GetAddress(0x60DE0)
    )
    
    local CharInputHandler = ffi.cast(
        'BOOL(__cdecl*)(unsigned int)',
        sampapi.GetAddress(0x61010)
    )
    
    local Initialize = ffi.cast(
        'BOOL(__cdecl*)()',
        sampapi.GetAddress(0x61940)
    )
    
    return {
        SwitchWindowedMode = SwitchWindowedMode,
        RefPrevWindowProc = RefPrevWindowProc,
        RefAntiCheatDetectCount = RefAntiCheatDetectCount,
        WindowProc = WindowProc,
        KeyPressHandler = KeyPressHandler,
        CharInputHandler = CharInputHandler,
        Initialize = Initialize,
    }
end

MODULES['v03dl.KeyStuff'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.KeyStuff
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.ffi.cdef[[
    typedef struct SCPad SCPad;
    ]]
    
    -- Globalne CPad promenljive
    
    local function RefLocalPlayerKeys()
        return ffi.cast(
            'SCPad*',
            sampapi.GetAddress(0x190660)
        )
    end
    
    local function ArrayPlayerKeys()
        return ffi.cast(
            'SCPad*',
            sampapi.GetAddress(0x190798)
        )
    end
    
    local function RefInternalKeys()
        return ffi.cast(
            'SCPad**',
            sampapi.GetAddress(0x152AC0)
        )
    end
    
    local function RefDriveByLeft()
        return ffi.cast(
            'bool**',
            sampapi.GetAddress(0x152AC4)
        )
    end
    
    local function RefDriveByRight()
        return ffi.cast(
            'bool**',
            sampapi.GetAddress(0x152AC8)
        )
    end
    
    local function RefSavedDriveByLeft()
        return ffi.cast(
            'bool*',
            sampapi.GetAddress(0x1A0440)
        )
    end
    
    local function RefSavedDriveByRight()
        return ffi.cast(
            'bool*',
            sampapi.GetAddress(0x1A0441)
        )
    end
    
    -- Funkcije
    
    local Initialize = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xA6FE0)
    )
    
    local UpdateKeys = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xA7000)
    )
    
    local ApplyKeys = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xA7040)
    )
    
    local SetKeys = ffi.cast(
        'void(__cdecl*)(int, const SCPad*)',
        sampapi.GetAddress(0xA7080)
    )
    
    local ApplyKeysForPlayer = ffi.cast(
        'void(__cdecl*)(int)',
        sampapi.GetAddress(0xA70A0)
    )
    
    local GetInternalKeys = ffi.cast(
        'SCPad*(__cdecl*)()',
        sampapi.GetAddress(0xA70F0)
    )
    
    local GetKeys = ffi.cast(
        'SCPad*(__cdecl*)()',
        sampapi.GetAddress(0xA7100)
    )
    
    local GetKeysForPlayer = ffi.cast(
        'SCPad*(__cdecl*)(int)',
        sampapi.GetAddress(0xA7110)
    )
    
    local ResetKeys = ffi.cast(
        'void(__cdecl*)(int)',
        sampapi.GetAddress(0xA7120)
    )
    
    local ResetInternalKeys = ffi.cast(
        'void(__cdecl*)()',
        sampapi.GetAddress(0xA7140)
    )
    
    return {
        RefLocalPlayerKeys = RefLocalPlayerKeys,
        ArrayPlayerKeys = ArrayPlayerKeys,
        RefInternalKeys = RefInternalKeys,
        RefDriveByLeft = RefDriveByLeft,
        RefDriveByRight = RefDriveByRight,
        RefSavedDriveByLeft = RefSavedDriveByLeft,
        RefSavedDriveByRight = RefSavedDriveByRight,
    
        Initialize = Initialize,
        UpdateKeys = UpdateKeys,
        ApplyKeys = ApplyKeys,
        SetKeys = SetKeys,
        ApplyKeysForPlayer = ApplyKeysForPlayer,
        GetInternalKeys = GetInternalKeys,
        GetKeys = GetKeys,
        GetKeysForPlayer = GetKeysForPlayer,
        ResetKeys = ResetKeys,
        ResetInternalKeys = ResetInternalKeys,
    }
end

MODULES['v03dl.RPCHandlers'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.RPCHandlers
    
    local sampapi = require 'sampapi'
    local ffi = require 'ffi'
    
    ffi.cdef[[
    typedef struct SRPCParameters SRPCParameters;
    ]]
    
    local GetAddress = sampapi.GetAddress
    local RPCHandlers = {}
    
    local addresses = {
        ScrSetPlayerSkillLevel = 0xF4B0,
        ScrCreate3DTextLabel = 0xF5E0,
        ScrDestroy3DTextLabel = 0xF790,
        ScrChatBubble = 0xF850,
        ScrShowDialog = 0xF9C0,
        ScrSetCheckpoint = 0x10040,
        ScrDisableCheckpoint = 0xE430,
        ScrSetRaceCheckpoint = 0x10150,
        ScrDisableRaceCheckpoint = 0xE440,
        UpdateScoresPingsIps = 0x102B0,
        SrvNetStats = 0xE450,
        ScrGamemodeRestart = 0xE4E0,
        ConnectionRejected = 0x10410,
        ScrClientMessage = 0xEE60,
        ScrSetWorldTime = 0xEDC0,
        ScrCreatePickup = 0xEF50,
        ScrDestroyPickup = 0xF010,
        ScrDestroyWeaponPickup = 0xF0B0,
        ScmEvent = 0xF150,
        ScrSetWeather = 0xF240,
        ScrSetPlayerTime = 0xF2F0,
        ScrToggleClock = 0xF3D0,
        ScrSetIngameTimer = 0xFE00,
        ScrWorldPlayerAdd = 0x109D0,
        ScrWorldPlayerDeath = 0x10C20,
        ScrWorldPlayerRemove = 0x10CE0,
        ScrWorldVehicleAdd = 0xE500,
        ScrWorldVehicleRemove = 0x10DC0,
        DamageVehicle = 0x11090,
        ScrSetVehicleParamsEx = 0x111C0,
        EnterVehicle = 0x114A0,
        ExitVehicle = 0x115C0,
        ScrServerJoin = 0xFBB0,
        ScrServerQuit = 0xFD40,
        ScrInitGame = 0x10530,
        Chat = 0x121C0,
        RequestClass = 0xFEA0,
        RequestSpawn = 0xFF70,
        EditAttachedObject = 0x116B0,
        EditObject = 0x11770,
        EnterEditObject = 0xE740,
        ScrCancelEdit = 0xE800,
        ScrUpdateCameraTarget = 0xE8B0,
        ClientCheck = 0x11930,
        ScrCreateActor = 0xE940,
        ScrDestroyActor = 0x11CD0,
    
        ScrDisableVehicleCollisions = 0x178F0,
        ScrSetPlayerMapIcon = 0x1A2C0,
        ScrRemovePlayerMapIcon = 0x1A3E0,
        ScrSetPlayerAmmo = 0x1A740,
        ScrSetGravity = 0x1A800,
        ScrSetVehicleHealth = 0x1A8A0,
        ScrAttachTrailerToVehicle = 0x1A980,
        ScrDetachTrailerFromVehicle = 0x1AAC0,
        ScrCreateObject = 0x1AE70,
        ScrSetObjectPosition = 0x1B540,
        ScrSetObjectRotation = 0x1B650,
        ScrDestroyObject = 0x1B750,
        ScrCreateExplosion = 0x1B840,
        ScrShowPlayerNametagForPlayer = 0x1B950,
        ScrMoveObject = 0x1BA30,
        ScrStopObject = 0x1BBE0,
        ScrSetNumberPlate = 0x1BD60,
        ScrTogglePlayerSpectating = 0x1BE80,
        ScrPlayerSpectatePlayer = 0x1BF30,
        ScrPlayerSpectateVehicle = 0x1C010,
        ScrMoveVehicleComponent = 0x1C0F0,
        ScrForceClassSelection = 0x17BE0,
        ScrAttachObjectToPlayer = 0x1C1D0,
        ScrSetPlayerWantedLevel = 0x1C7B0,
        ScrShowTextDraw = 0x1C850,
        ScrHideTextDrawForPlayer = 0x1C980,
        ScrTextDrawSetString = 0x1CF70,
        ScrGangZoneCreate = 0x1CB40,
        ScrGangZoneDestroy = 0x1CC60,
        ScrGangZoneFlash = 0x1CD10,
        ScrGangZoneStopFlash = 0x1CDD0,
        ScrApplyAnimation = 0x1A480,
        ScrClearAnimations = 0x18090,
        ScrSetPlayerSpecialAction = 0x181A0,
        ScrEnableStuntBonusForPlayer = 0x17860,
        ScrSetPlayerFightingStyle = 0x18250,
        ScrSetPlayerVelocity = 0x18350,
        ScrSetVehicleVelocity = 0x18450,
        ScrPlayCrimeReport = 0x18B40,
        ScrSetSpawnInfo = 0x17A60,
        ScrSetPlayerTeam = 0x19240,
        ScrSetPlayerSkin = 0x18C80,
        ScrSetPlayerName = 0x1DA90,
        ScrSetPlayerPosition = 0x18E50,
        ScrSetPlayerPositionFindZ = 0x18F70,
        ScrSetPlayerHealth = 0x19080,
        ScrPutPlayerInVehicle = 0x19130,
        ScrRemovePlayerFromVehicle = 0x17B00,
        ScrSetPlayerColor = 0x19330,
        ScrDisplayGametext = 0x19420,
        ScrSetPlayerInterior = 0x19530,
        ScrSetPlayerCameraPosition = 0x195D0,
        ScrSetPlayerCameraLookAt = 0x196A0,
        ScrSetVehiclePosition = 0x197A0,
        ScrSetVehicleZAngle = 0x198B0,
        ScrSetVehicleParamsForPlayer = 0x19990,
        ScrSetCameraBehindPlayer = 0x17B90,
        ScrTogglePlayerControllable = 0x19DC0,
        ScrPlaySound = 0x19E60,
        ScrSetPlayerWorldBounds = 0x19F40,
        ScrGivePlayerMoney = 0x1A030,
        ScrSetPlayerFacingAngle = 0x1A0D0,
        ScrResetPlayerMoney = 0x17BA0,
        ScrResetPlayerWeapons = 0x17BB0,
        ScrGivePlayerWeapon = 0x1A170,
        ScrLinkVehicleToInterior = 0x19A60,
        ScrSetPlayerArmor = 0x1A690,
        ScrDeathMessage = 0x1D830,
        ScrSetPlayerShopName = 0x17960,
        ScrSetPlayerDrunkLevel = 0x188B0,
        ScrSetPlayerArmedWeapon = 0x18950,
        ScrSetPlayerAttachedObject = 0x18A00,
        ScrPlayAudioStream = 0x1CE80,
        ScrStopAudioStream = 0x17C00,
        ScrRemoveBuildingForPlayer = 0x1CFF0,
        ScrAttachCameraToObject = 0x19B20,
        ScrInterpolateCamera = 0x19C20,
        ClickTextDraw = 0x1D110,
        ScrSetObjectMaterial = 0x1B1D0,
        ScrStopObjectCameraCollision = 0x1BCA0,
        ScrSetActorAnimation = 0x1D210,
        ScrSetActorRotation = 0x1D4B0,
        ScrSetActorPosition = 0x1D590,
        ScrSetActorHealth = 0x1D6A0,
        ScrInitMenu = 0x1C390,
        ScrShowMenu = 0x1C650,
        ScrHideMenu = 0x1C700,
    }
    
    local RPCHandler = ffi.cast('void(__cdecl*)(SRPCParameters*)')
    
    for name, address in pairs(addresses) do
        RPCHandlers[name] = RPCHandler(GetAddress(address))
    end
    
    return RPCHandlers
end

MODULES['v03dl.Scripting'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Scripting
    
    local sampapi = require 'sampapi'
    local ffi = require 'ffi'
    
    ffi.cdef[[
    typedef struct SCRunningScript SCRunningScript;
    
    typedef struct SOpcodeInfo {
        unsigned short m_wOpCode;
        char m_szParams[16];
    } SOpcodeInfo;
    
    typedef int (__thiscall *SProcessOneCommandFn)(SCRunningScript*);
    typedef int (__cdecl *SFunctionProcessCommandFn)(const SOpcodeInfo*, ...);
    ]]
    
    local GetAddress = sampapi.GetAddress
    
    shared = sampapi.shared
    shared.validate_size('SOpcodeInfo', 0x12)
    
    local function RefThread()
        return ffi.cast('SCRunningScript**', GetAddress(0x2A93F0))
    end
    
    local function ArrayBuffer()
        return ffi.cast('unsigned char*', GetAddress(0x2A92F0))
    end
    
    local function RefLastUsedOpcode()
        return ffi.cast('unsigned long*', GetAddress(0x2A93F4))
    end
    
    local function ArrayThreadLocals()
        return ffi.cast('unsigned long**', GetAddress(0x2A92A8))
    end
    
    local function RefLocalDebug()
        return ffi.cast('BOOL*', GetAddress(0x2A93F8))
    end
    
    local function RefProcessOneCommand()
        return ffi.cast('SProcessOneCommandFn*', GetAddress(0x155390))
    end
    
    local Initialize =
        ffi.cast('void(__cdecl*)()', GetAddress(0xB2150))
    
    local ExecBuffer =
        ffi.cast('int(__cdecl*)()', GetAddress(0xB1ED0))
    
    local FunctionProcessCommand =
        ffi.cast('SFunctionProcessCommandFn', GetAddress(0xB1F10))
    
    return {
        RefThread = RefThread,
        ArrayBuffer = ArrayBuffer,
        RefLastUsedOpcode = RefLastUsedOpcode,
        ArrayThreadLocals = ArrayThreadLocals,
        RefLocalDebug = RefLocalDebug,
        RefProcessOneCommand = RefProcessOneCommand,
        Initialize = Initialize,
        ExecBuffer = ExecBuffer,
        FunctionProcessCommand = FunctionProcessCommand,
    }
end

MODULES['v03dl.Settings'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Settings
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    ffi.cdef[[
    enum {
        SETTINGS_STRING_LEN = 256
    };
    
    typedef struct SSettings {
        BOOL m_bDebugMode;
        BOOL m_bOnlineGame;
        BOOL m_bWindowedMode;
        char m_szPass[257];
        char m_szHost[257];
        char m_szPort[257];
        char m_szNick[257];
        char m_szDebugScript[257];
    } SSettings;
    ]]
    
    shared.validate_size('SSettings', 0x511)
    
    local GetAddress = sampapi.GetAddress
    
    local Initialize =
        ffi.cast('void(__cdecl*)()', GetAddress(0xC5C90))
    
    local GetFromCommandLine =
        ffi.cast('void(__cdecl*)(const char*, char*)', GetAddress(0xC5590))
    
    local GetFromQuotes =
        ffi.cast('void(__cdecl*)(const char*, char*)', GetAddress(0xC55E0))
    
    local function RefSettings()
        return ffi.cast('SSettings*', GetAddress(0x2ABE78))
    end
    
    return {
        Initialize = Initialize,
        GetFromCommandLine = GetFromCommandLine,
        GetFromQuotes = GetFromQuotes,
        RefSettings = RefSettings,
    }
end

MODULES['v03dl.SpecialAction'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.SpecialAction
    
    local ffi = require 'ffi'
    
    ffi.cdef[[
    enum SSpecialAction {
        SPECIAL_ACTION_NONE = 0,
        SPECIAL_ACTION_DUCK = 1,
        SPECIAL_ACTION_USEJETPACK = 2,
        SPECIAL_ACTION_ENTER_VEHICLE = 3,
        SPECIAL_ACTION_EXIT_VEHICLE = 4,
        SPECIAL_ACTION_DANCE1 = 5,
        SPECIAL_ACTION_DANCE2 = 6,
        SPECIAL_ACTION_DANCE3 = 7,
        SPECIAL_ACTION_DANCE4 = 8,
        SPECIAL_ACTION_HANDSUP = 9,
        SPECIAL_ACTION_USECELLPHONE = 10,
        SPECIAL_ACTION_SITTING = 11,
        SPECIAL_ACTION_STOPUSECELLPHONE = 12,
        SPECIAL_ACTION_DRINK_BEER = 20,
        SPECIAL_ACTION_SMOKE_CIGGY = 21,
        SPECIAL_ACTION_DRINK_WINE = 22,
        SPECIAL_ACTION_DRINK_SPRUNK = 23,
        SPECIAL_ACTION_CUFFED = 24,
        SPECIAL_ACTION_CARRY = 25,
        SPECIAL_ACTION_URINATING = 68
    };
    
    typedef enum SSpecialAction SSpecialAction;
    ]]
    
    return {}
end

MODULES['v03dl.Synchronization'] = function()
    local __ver = 'v03dl'
    -- SOURCE MODULE: v03dl.Synchronization
    
    local sampapi = require 'sampapi'
    local shared = sampapi.shared
    local ffi = require 'ffi'
    
    shared.require 'CVector'
    shared.require 'v03dl.Animation'
    shared.require 'v03dl.ControllerState'
    
    ffi.cdef[[
    typedef struct SOnfootData SOnfootData;
    #pragma pack(push, 1)
    struct SOnfootData {
        SControllerState m_controllerState;
        SCVector m_position;
        float m_fQuaternion[4];
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nSpecialAction;
        SCVector m_speed;
        SCVector m_surfingOffset;
        ID m_nSurfingVehicleId;
        SAnimation m_animation;
    };
    #pragma pack(pop)
    
    typedef struct SIncarData SIncarData;
    #pragma pack(push, 1)
    struct SIncarData {
        ID m_nVehicle;
        SControllerState m_controllerState;
        float m_fQuaternion[4];
        SCVector m_position;
        SCVector m_speed;
        float m_fHealth;
        unsigned char m_nDriverHealth;
        unsigned char m_nDriverArmor;
        unsigned char m_nCurrentWeapon;
        bool m_bSirenEnabled;
        bool m_bLandingGear;
        ID m_nTrailerId;
        union {
            unsigned short m_aHydraThrustAngle[2];
            float m_fTrainSpeed;
        };
    };
    #pragma pack(pop)
    
    enum SWeaponState {
        WS_NO_BULLETS = 0,
        WS_LAST_BULLET = 1,
        WS_MORE_BULLETS = 2,
        WS_RELOADING = 3
    };
    
    typedef struct SAimData SAimData;
    #pragma pack(push, 1)
    struct SAimData {
        unsigned char m_nCameraMode;
        SCVector m_aimf1;
        SCVector m_aimPos;
        float m_fAimZ;
        unsigned char m_nCameraExtZoom : 6;
        unsigned char m_nWeaponState : 2;
        char m_nAspectRatio;
    };
    #pragma pack(pop)
    
    typedef struct STrailerData STrailerData;
    #pragma pack(push, 1)
    struct STrailerData {
        ID m_nId;
        SCVector m_position;
        float m_fQuaternion[4];
        SCVector m_speed;
        SCVector m_turnSpeed;
    };
    #pragma pack(pop)
    
    typedef struct SPassengerData SPassengerData;
    #pragma pack(push, 1)
    struct SPassengerData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        unsigned char m_nCurrentWeapon;
        unsigned char m_nHealth;
        unsigned char m_nArmor;
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SUnoccupiedData SUnoccupiedData;
    #pragma pack(push, 1)
    struct SUnoccupiedData {
        ID m_nVehicleId;
        unsigned char m_nSeatId;
        SCVector m_roll;
        SCVector m_direction;
        SCVector m_position;
        SCVector m_speed;
        SCVector m_turnSpeed;
        float m_fHealth;
    };
    #pragma pack(pop)
    
    typedef struct SBulletData SBulletData;
    #pragma pack(push, 1)
    struct SBulletData {
        unsigned char m_nTargetType;
        ID m_nTargetId;
        SCVector m_origin;
        SCVector m_target;
        SCVector m_center;
        unsigned char m_nWeapon;
    };
    #pragma pack(pop)
    
    typedef struct SSpectatorData SSpectatorData;
    #pragma pack(push, 1)
    struct SSpectatorData {
        SControllerState m_controllerState;
        SCVector m_position;
    };
    #pragma pack(pop)
    
    typedef struct SStatsData SStatsData;
    #pragma pack(push, 1)
    struct SStatsData {
        int m_nMoney;
        int m_nDrunkLevel;
    };
    #pragma pack(pop)
    ]]
    
    shared.validate_size('SOnfootData', 0x44)
    shared.validate_size('SIncarData', 0x3F)
    shared.validate_size('SAimData', 0x1F)
    shared.validate_size('STrailerData', 0x36)
    shared.validate_size('SPassengerData', 0x18)
    shared.validate_size('SUnoccupiedData', 0x43)
    shared.validate_size('SBulletData', 0x28)
    shared.validate_size('SSpectatorData', 0x12)
    shared.validate_size('SStatsData', 0x08)
    
    local function CompressAspectRatio(value)
        return ffi.cast('int8_t', math.floor(value * 255))
    end
    
    local function DecompressAspectRatio(value)
        return tonumber(value) / 255
    end
    
    local bit = require("bit")
    
    local function CompressCameraExtZoom(value)
        return bit.band(math.floor(value * 63), 63)
    end
    
    local function DecompressCameraExtZoom(value)
        return bit.band(value, 63) / 63
    end
    
    return {
        CompressAspectRatio = CompressAspectRatio,
        DecompressAspectRatio = DecompressAspectRatio,
        CompressCameraExtZoom = CompressCameraExtZoom,
        DecompressCameraExtZoom = DecompressCameraExtZoom,
    }
end

print('[MGSA SAMPAPI] Starting strict bundle initialization')

local ok, api = xpcall(function()
    return __bundle_require('init')
end, debug.traceback)

if not ok then
    state.status = 'failed'
    state.error = api
    print('[MGSA SAMPAPI INIT ERROR] ' .. tostring(api))
    error(api, 0)
end

state.api = api

api.require = function(mod, addVersion)
    if type(mod) ~= 'string' then
        error('[MGSA SAMPAPI] Module name must be a string', 2)
    end

    local key = mod:gsub('/', '.')
    local version = api.GetSAMPVersion()
    local ver = VERSION_MAP[version]

    if addVersion then
        if not ver then
            error('[MGSA SAMPAPI] Unknown SA-MP version', 2)
        end
        key = ver .. '.' .. key
    elseif not MODULES[key] and ver and MODULES[ver .. '.' .. key] then
        key = ver .. '.' .. key
    end

    if not MODULES[key] then
        local msg = '[MGSA SAMPAPI] Refusing external fallback. Missing module: ' .. key
        print(msg)
        print(debug.traceback())
        error(msg, 2)
    end

    -- Generic modules must pass through shared.require.
    -- This preserves the original package.loading recursion guard.
    if not key:match('^v037r1%.')
        and not key:match('^v037r3%.')
        and not key:match('^v037r5%.')
        and not key:match('^v03dl%.') then
        if api.shared and api.shared.require then
            return api.shared.require(key)
        end
    end

    return __bundle_require(key)
end

state.api = api
state.status = 'ready'

print('[MGSA SAMPAPI] Bundle initialized successfully')
return api