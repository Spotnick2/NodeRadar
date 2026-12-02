-- harness.lua: the addon loaders. dofile it after wow_stubs.lua.
-- check, eq and done are WowTestKit's (done() also fails on a stray "|" in
-- any printed line). GlassMail's harness, trimmed: no embedded library.

TOC = "NodeRadar.toc"
TEST_LIBRARY = { enUS = { ["Silverleaf"] = "herbs", ["Stunted Silverleaf"] = "herbs", ["Wilted Peacebloom"] = "herbs" } }
PROBE_TOC = "Tools/NodeRadarProbe/NodeRadarProbe.toc"

-- Lua files listed in the TOC, in load order. The vendored libraries (Libs\,
-- #46) are left out unless `all`: behaviour tests never load them, the stubs
-- answer LibDataBroker and LibDBIcon with fakes (GuildSpy's recipe, Codex);
-- run.ps1's luac -p checks every file.
function tocFiles(toc, all)
    local files = {}
    for _, f in ipairs(Kit.tocFiles(toc or TOC)) do
        if all or not f:match("^Libs/") then files[#files + 1] = f end
    end
    return files
end

-- The probe's Lua files, in load order, as paths.
function probeFiles() return Kit.tocFiles("NodeRadarProbe.toc", "Tools/NodeRadarProbe/") end

-- The embedded LibCompass-1.0 (#143) comes from its checkout, not from Libs\
-- (gitignored, filled by the packager and Tools/deploy.ps1): $LIBCOMPASS, else
-- the sibling ..\LibCompass. CI fetches the ref .pkgmeta pins (tests/fetch_lib.sh).
LIBCOMPASS_XML = "Libs\\LibCompass-1.0\\LibCompass-1.0.xml"
function libCompassRoot()
    local root = os.getenv("LIBCOMPASS")
    if not root or root == "" then root = "../LibCompass" end
    return (root:gsub("\\", "/"):gsub("/$", ""))
end

-- The library's scripts, in its XML's order, as paths under its checkout.
function libCompassScripts()
    local root = libCompassRoot()
    local f = assert(io.open(root .. "/LibCompass-1.0.xml", "r"),
        "LibCompass-1.0 not found at " .. root .. " (set LIBCOMPASS to its checkout)")
    local xml = f:read("*a"):gsub("<!%-%-.-%-%->", "")
    f:close()
    local files = {}
    for file in xml:gmatch('<Script%s+file="([^"]+)"') do files[#files + 1] = root .. "/" .. file:gsub("\\", "/") end
    assert(#files > 0, "LibCompass-1.0.xml loads no script")
    return files
end

-- Load it the way the client does, (host, ns), under a real LibStub: the
-- library bundles one, and its LibStub.lua can't extend the stubs' fake (a
-- function, or a test's callable table). The fake in place answers first
-- (LibDataBroker, LibDBIcon, a test's LibGlass), the real one the rest.
function loadLibCompass()
    local fake = rawget(_G, "LibStub")
    rawset(_G, "LibStub", nil)
    for _, file in ipairs(libCompassScripts()) do assert(loadfile(file))("NodeRadar", {}) end
    local real = rawget(_G, "LibStub")
    rawset(_G, "LibStub", setmetatable({}, {
        __index = real,
        __call = function(_, major, silent)
            if fake then
                local lib, minor = fake(major, silent)
                if lib ~= nil then return lib, minor end
            end
            return real:GetLibrary(major, silent)
        end,
    }))
    return real
end

-- Load the addon the way the client does: every TOC file with (name, ns), its
-- saved tables (opts.db, opts.charDb), then ADDON_LOADED, PLAYER_LOGIN,
-- PLAYER_ENTERING_WORLD. LibCompass first, as the TOC loads its XML first.
function loadAddon(opts)
    opts = opts or {}
    local ns = {}
    loadLibCompass()
    for _, f in ipairs(tocFiles()) do assert(loadfile(f))("NodeRadar", ns) end
    -- Behaviour tests run on a small fixed library, whatever Data/Nodes.lua
    -- ships (#17): names like Earthroot stay unknown. test_export pins the real one.
    if not opts.realLibrary then NodeRadar.LIBRARY = opts.library or TEST_LIBRARY end
    NodeRadarDB, NodeRadarCharDB = opts.db, opts.charDb
    WoW.fire("ADDON_LOADED", "NodeRadar")
    WoW.fire("PLAYER_LOGIN")
    WoW.fire("PLAYER_ENTERING_WORLD", true, false)
    return NodeRadar
end

-- Chat lines printed since the last call.
local seenChat = 0
function newChat()
    local lines = {}
    for i = seenChat + 1, #WoW.chat do lines[#lines + 1] = WoW.chat[i] end
    seenChat = #WoW.chat
    return lines
end

function chatHas(pattern)
    for _, line in ipairs(WoW.chat) do
        if line:find(pattern) then return true end
    end
    return false
end

-- ForeverProbe, the probe host (..\ForeverProbe, or $FOREVERPROBE), loaded
-- into these stubs the way the client does: every TOC file with (name, ns),
-- then its ADDON_LOADED. It is private and local, so CI sets
-- FOREVERPROBE_OPTIONAL=1 and a probe test exits as SKIPPED there; locally a
-- missing checkout is an error, never a silent skip.
function loadForeverProbe()
    local root = (os.getenv("FOREVERPROBE") or "../ForeverProbe"):gsub("\\", "/"):gsub("/$", "")
    local toc = io.open(root .. "/ForeverProbe.toc", "rb")
    if not toc then
        if os.getenv("FOREVERPROBE_OPTIONAL") == "1" then
            io.write("SKIPPED: ForeverProbe isn't here (private, local only); the probe tests run locally\n")
            os.exit(0)
        end
        error("ForeverProbe checkout not found at " .. root .. ": clone it there or set FOREVERPROBE", 0)
    end
    local files = {}
    for line in toc:read("*a"):gmatch("[^\r\n]+") do
        if line:match("%.lua$") and not line:match("^#") then files[#files + 1] = root .. "/" .. line end
    end
    toc:close()
    for _, file in ipairs(files) do assert(loadfile(file))("ForeverProbe", {}) end
    WoW.fire("ADDON_LOADED", "ForeverProbe")
    return ForeverProbe
end

-- NodeRadarProbe, as the client loads it after its host. Returns its namespace.
function loadProbe()
    local ns = {}
    for _, f in ipairs(probeFiles()) do assert(loadfile(f))("NodeRadarProbe", ns) end
    WoW.fire("ADDON_LOADED", "NodeRadarProbe")
    WoW.fire("PLAYER_LOGIN")
    return ns
end

-- Widget methods that are real on the client although the dump's widget walk can't
-- see them (Kit.checkMethods' allow list: each with where it comes from).
METHOD_ALLOW = {
    -- A template's Lua mixin adds these (wow-ui-source, 70450). DropdownButton is an intrinsic
    -- <Button> (Blizzard_Menu/DropdownButton.xml): the kit records its calls on Button.
    ["Button:SetupMenu"] = "Blizzard_Menu/DropdownButton.lua (DropdownButtonMixin)",
    ["Button:GenerateMenu"] = "Blizzard_Menu/DropdownButton.lua (DropdownButtonMixin)",
    -- FrameXML's tooltip accessors (TooltipDataHandler.lua: `SetItemByID = "GetItemByID"`).
    ["GameTooltip:SetItemByID"] = "Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua (accessor table)",
}

-- Every widget method the test called exists on Forever (WowTestKit's check
-- against the pinned build's widget methods), and the `required` ones
-- ("Type:Method") were called. Returns how many methods were recorded.
function checkMethods(required)
    local recorded = Kit.checkMethods({ allow = METHOD_ALLOW })
    for _, m in ipairs(required or {}) do check(WoW.methodsCalled[m], "called: " .. m) end
    return recorded
end

