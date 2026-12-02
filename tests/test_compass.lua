-- The compass (#29, experimental; docs/PLAN.md "The compass, experimental"):
-- the nearest gatherable record, chosen again every sweep with a 5-yard
-- hysteresis and after a gather; the ring's arrow at bearing - facing; hidden
-- within 15 yards and every other way, shown again at the next usable sweep;
-- the records kept for the compass with the icons off, each setting doing its
-- own part; the learner in the same step. Off, nothing runs.
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")

-- LibGlass-1.0 as Glass MiniMap loads it, faked: Disc and the pill's Apply
-- can be made to throw (the shared latch, Codex #29).
local G = { loaded = false, discs = 0 }
local lib = { New = function() return {
    Disc = function(host, size)
        G.discs = G.discs + 1
        if G.discThrows then error("Disc broke") end
        local g = { size = size, host = host, top = CreateFrame("Frame", nil, host) }
        G.last = g
        return g
    end,
    Apply = function(frame, size)
        if G.applyThrows then error("Apply broke") end
        G.pill = { frame = frame, size = size, top = CreateFrame("Frame", nil, frame) }
        return { top = G.pill.top }
    end,
    Font = function(parent) return parent:CreateFontString(nil, "OVERLAY", "GameFontNormal") end,
    Mask = function(host) return host:CreateTexture() end,
} end }
rawset(_G, "LibStub", setmetatable({}, { __call = function(_, major)
    if G.loaded and major == "LibGlass-1.0" then return lib, 11 end
end }))

WoW.tracking[1].active = true
WoW.BLIP_HALF = 12.5
WoW.cvars.rotateMinimap = "0"
WoW.map, WoW.mapPos, WoW.mapSize = 1411, { x = 0.5, y = 0.5 }, { 5287, 3525 }
TEST_LIBRARY.enUS["Earthroot"] = "herbs"
TEST_LIBRARY.enUS["Mageroyal"] = "herbs"
local NR = loadAddon()
NR.Track.SetSmart(false)                                   -- targeting here; smart is test_track's (#47)
local Icons, Compass = NR.Icons, NR.Compass
local C, T = Compass._test, Icons._test
WoW.itemCached[765] = true

local function K() return C_Minimap.GetViewRadius() / 99 end
local nodes = {}
local function node(name, x, y)                            -- at map offset (x, y) from the player now
    local n = { name = name, north = WoW.pos[1] + y * K(), west = WoW.pos[2] - x * K() }
    nodes[#nodes + 1] = n
    return n
end
local function place()
    local list = {}
    for _, n in ipairs(nodes) do
        if not n.gone then
            list[#list + 1] = { n.name, -(n.west - WoW.pos[2]) / K(), (n.north - WoW.pos[1]) / K(), kind = "herbs",
                                text = n.text }
        end
    end
    WoW.blips = list
end
local function step(dt)
    WoW.now = WoW.now + (dt or 1)
    place()
    local before = WoW.reads
    NR.Step(WoW.now)
    return WoW.reads - before
end
local function near(a, b, tol) return type(a) == "number" and math.abs(a - b) <= (tol or 0.05) end
local function target() return C.target() end
local function shown() return C.root._shown end
local function rec(name)
    for _, r in ipairs(T.records()) do if r.name == name then return r end end
end
local function at(n) return target() and near(target().north, n.north, 1) and near(target().west, n.west, 1) end
local function fresh()
    nodes = {}
    Icons.Clear()
    WoW.dead, WoW.onTaxi, WoW.posSecret = false, false, false
    WoW.pos = { 0, 0, 1 }
    WoW.facing = 0
    step(1)
end

--------------------------------------------------------------------------------
-- Off: nothing
--------------------------------------------------------------------------------

eq(NR.db.compass, false, "off by default")
eq(NR.db.icons, false, "...with the icons off by default")
fresh()
node("Silverleaf", 30, 30)
step(1)
eq(target(), nil, "off: no target")
eq(shown(), false, "...no ring")
eq(#T.records(), 0, "...no records, nothing measured")
check(C.root._parent == UIParent and C.root._mouse == false, "the ring: a child of UIParent, its root takes no mouse")

--------------------------------------------------------------------------------
-- The nearest gatherable record
--------------------------------------------------------------------------------

NR.Set("compass", true)
NR.db.iconStyle = "glass"                                  -- no LibGlass here: resolved to bronze
fresh()
local frames = T.frames
local far = node("Silverleaf", 60, 0)
local close = node("Silverleaf", 0, 40)
step(1)
check(at(close), "two nodes: the nearer")
check(shown(), "...the ring shown")
eq(T.frames, frames, "the icons off: no icon frame made")
eq(T.driver._scripts.OnUpdate, nil, "...no icon driver")
eq(G.discs, 0, "...the compass calls no LibGlass Disc (its own art)")
eq(C.style(), "bronze", "...glass not to be had: the bronze rim")
NR.db.iconStyle = nil
-- Chosen again as the player moves.
WoW.pos[2] = WoW.pos[2] - 50 * K()                         -- east: the far one comes close
step(1)
check(at(far), "riding east: the other is nearer now")
-- None: hidden.
fresh()
step(1)
eq(target(), nil, "no record: no target")
eq(shown(), false, "...no ring")
-- A node the skill can't gather never; with skillOnly off, it can.
fresh()
WoW.skillLines[182] = { skillID = 182, rank = 10, modifier = 0, maxRank = 300 }
local mag = node("Mageroyal", 0, 30)                       -- needs 50
local leaf = node("Silverleaf", 0, -60)
step(1)
check(at(leaf), "Mageroyal above the skill: passed over, the farther Silverleaf")
NR.Set("skillOnly", false)
step(1)
check(at(mag), "skillOnly off: the Mageroyal")
NR.Set("skillOnly", true)
step(1)
check(at(leaf), "...and back: not gatherable, replaced outright")
WoW.skillLines[182] = nil

-- A record missed once still chosen; recovered still; dropped at the second miss.
fresh()
local a = node("Silverleaf", 0, 40)
local b = node("Earthroot", 0, -70)
step(1)
check(at(a), "the Silverleaf the target")
a.gone = true
step(1)
eq(rec("Silverleaf") and rec("Silverleaf").misses, 1, "missed once")
check(at(a), "...still the target")
a.gone = nil
step(1)
check(at(a), "...recovered: still")
a.gone = true
step(1); step(1)
eq(rec("Silverleaf"), nil, "missed twice: dropped")
check(at(b), "...the Earthroot now")

-- Hysteresis: 3 yards nearer doesn't take over, exactly 5 does, equal stays put.
local function pair(dA, dB)
    fresh()
    local na = node("Silverleaf", 0, dA / K())
    step(1)
    local nb = node("Earthroot", 0, -(dB / K()))
    step(1)
    return na, nb
end
local na, nb = pair(60, 57)
check(at(na), "another 3 yards nearer: the current one stays")
na, nb = pair(60, 53)
check(at(nb), "7 yards nearer: it takes over (measured positions are within about half a yard)")
na, nb = pair(60, 60)
check(at(na), "as far: the current one stays")
-- The incumbent gone, the replacement under 5 yards farther: replaced.
fresh()
na = node("Silverleaf", 0, 40)
step(1)
nb = node("Earthroot", 0, -45)
step(1)
check(at(na), "the nearer one first")
WoW.pos[1] = WoW.pos[1] + 3 * K()
na.gone = true
step(1); step(1)
check(at(nb), "its record gone: the other, though farther")

-- A zoom in pushes it past the rim: on to one still in view, or hidden.
fresh()
na = node("Silverleaf", 0, 80)
nb = node("Earthroot", 0, -85)
step(1)
check(at(na), "the nearer at 80 units")
WoW.viewRadius = { [0] = 150, [1] = 100 }
Minimap._zoom = 1
na.north, na.west = na.north, na.west                       -- (the nodes don't move; the view shrinks)
step(1)
eq(rec("Silverleaf"), nil, "zoomed in: its record past the rim")
eq(target(), nil, "...both past it: no target")
eq(shown(), false, "...hidden")
Minimap._zoom = 0

-- No timeout, no alert tie: chosen on a baseline, in the cooldown, past 60 s.
fresh()
na = node("Silverleaf", 0, 40)
step(30)                                                   -- the alert's silent baseline after the pause
check(at(na), "on the alert's silent baseline")
for _ = 1, 70 do step(1) end
check(at(na) and shown(), "70 s later: still")

--------------------------------------------------------------------------------
-- The gather
--------------------------------------------------------------------------------

fresh()
na = node("Silverleaf", 0, 30)
nb = node("Earthroot", 0, -70)
step(1)
check(at(na), "the Silverleaf the target")
-- An unrelated gather: the hysteresis kept.
WoW.pos[1] = WoW.pos[1] + 25 * K()
Icons.Gathered("Mageroyal")
check(at(na), "an unrelated gather: kept")
-- Its name gathered: its record gone, on to the next at once.
Icons.Gathered("Silverleaf")
na.gone = true
check(target() and target().name == "Earthroot", "its name gathered: the next at once, no sweep")
-- A gather never revives a stale ring.
fresh()
na = node("Silverleaf", 0, 40)
nb = node("Earthroot", 0, -60)
step(1)
WoW.now = WoW.now + NR.db.interval + 3                     -- no sweep since
C.frame()
eq(shown(), false, "no recent sweep: hidden")
WoW.pos[1] = na.north
Icons.Gathered("Silverleaf")
eq(shown(), false, "...a gather doesn't revive it")
-- The owner's video: hidden at the herb's feet, gathered, its dot still on the
-- map while the loot is open: the ring on the next node, and stays there.
fresh()
na = node("Silverleaf", 0, 3)                              -- at the player's feet
nb = node("Earthroot", 0, -60)
step(1)
check(at(na) and not shown(), "at the Silverleaf's feet: its target, hidden (within 15 yards)")
Icons.Gathered("Silverleaf")
check(at(nb) and shown(), "gathered: the Earthroot at once, shown")
step(1)
check(at(nb) and shown(), "...its dot still there at the sweep: still the Earthroot, still shown")
step(1)
check(at(nb) and shown(), "...and at the next")
na.gone = true                                             -- looted: the dot goes
step(1)
check(at(nb) and shown(), "...the dot gone: the Earthroot still")

--------------------------------------------------------------------------------
-- The ring
--------------------------------------------------------------------------------

fresh()
na = node("Silverleaf", 0, 40)
step(1)
local function aim(f)
    WoW.facing = f
    C.frame()
    local p = C.arrow._points[1]
    return p[4], p[5], C.arrow._rotation
end
local R = Compass.ORBIT
-- The art's numbers (Tools/make_media.py): the base 0.3125 of the arrow below its centre, 1 unit
-- outside the rim; the apex 0.375 above; the capsule 3 units under that.
check(near(R - 0.3125 * Compass.ARROW, Compass.DISC / 2 + 1), "the arrow's base 1 unit outside the rim")
check(near(Compass.REACH, R + 0.375 * Compass.ARROW) and near(Compass.PILL_TOP, Compass.REACH + 3),
    "...the capsule 3 units below its farthest point")
eq(Compass.PILL_TOP, 41, "...41 under the centre at medium")
local x, y, rot = aim(0)
check(near(x, 0, 0.5) and near(y, R, 0.5) and near(rot, 0, 0.02), "the node ahead (north): the arrow at the top")
eq(C.arc._rotation, rot, "...the arc turned with it")
x, y, rot = aim(3 * math.pi / 2)
check(near(x, -R, 0.5) and near(y, 0, 0.5) and near(rot, math.pi / 2, 0.02), "facing east: on the left")
eq(C.arc._rotation, rot, "...the arc with it")
x, y = aim(math.pi)
check(near(x, 0, 0.5) and near(y, -R, 0.5), "facing south: behind")
local pp = C.pill._points[1]
check(pp and pp[1] == "TOP" and near(pp[5], -Compass.PILL_TOP), "...the capsule below the arrow's reach")
x, y = aim(math.pi / 2)
check(near(x, R, 0.5) and near(y, 0, 0.5), "facing west: on the right")
x, y = aim(2 * math.pi - 0.01)
check(near(x, 0, 1) and near(y, R, 0.5), "just short of 2pi: still ahead")
local saved = { WoW.pos[1], WoW.pos[2], 1 }
WoW.pos = { target().north - 30, target().west + 30, 1 }   -- 30 yd south and 30 yd west of it
x, y = aim(7 * math.pi / 4)
check(near(x, 0, 0.5) and near(y, R, 0.5), "a node north-east, facing north-east: ahead")
x, y = aim(0)
check(near(x, R * math.sin(math.pi / 4), 0.5) and near(y, R * math.cos(math.pi / 4), 0.5),
    "...facing north: up and to the right")
WoW.pos = saved
aim(0)
local d = math.floor(math.sqrt((target().north - WoW.pos[1]) ^ 2 + (target().west - WoW.pos[2]) ^ 2) + 0.5)
eq(C.text._text, d .. " yd", "the distance in whole yards, in the capsule")
eq(C.icon._file, target().icon, "the target's item icon on the lens")
eq(C.icon._rotation, nil, "...never turned")

--------------------------------------------------------------------------------
-- The look: our own art, the rim following the icons' frame, three sizes, the tooltip
--------------------------------------------------------------------------------

-- A pixel of a generated texture (Tools/make_media.py: 32-bit BGRA, top-left
-- origin, an 18-byte header): r, g, b, a in 0..255.
local function pixel(path, x, y)
    local fh = assert(io.open(path, "rb"))
    local data = fh:read("*a")
    fh:close()
    local w = data:byte(13) + 256 * data:byte(14)
    local i = 18 + (y * w + x) * 4 + 1
    local b, g, r, a = data:byte(i, i + 3)
    return r, g, b, a
end
-- The layers: the shadow, the lens, the icon, the rim, the arc, the arrow, the capsule.
local function file(t) return t._file and t._file:match("[^\\]+$") end
eq(file(C.shadow), "CompassShadow.tga", "the shadow")
eq(file(C.lens), "CompassLens.tga", "the lens")
eq(file(C.rim), "CompassRim.tga", "the rim")
eq(file(C.arc), "CompassArc.tga", "the arc")
eq(file(C.arrow), "CompassArrow.tga", "the arrow")
check(near(C.icon._width, 52 * 0.58), "the icon 0.58 of the diameter (30 at medium)")
check(near(C.shadow._width, Compass.DISC * 1.25) and near(C.shadow._points[1][5], -2), "the shadow larger, nudged down")
-- Following the minimap without Glass MiniMap: the bronze rim.
eq(C.style(), "bronze", "auto without Glass MiniMap: bronze")
check(C.rim._shown and near(C.rim._vertex[1], Compass.TINTS.bronze[1]), "...the rim tinted bronze")
eq(C.arrow._vertex, nil, "...the arrow never tinted")
-- Yellow (#50): the rim the tracking dots' colour.
NR.Set("iconStyle", "yellow")
eq(C.style(), "yellow", "yellow chosen: yellow")
check(C.rim._shown and C.arc._shown and near(C.rim._vertex[1], NR.Icons.YELLOW[1])
      and near(C.rim._vertex[2], NR.Icons.YELLOW[2]) and near(C.rim._vertex[3], NR.Icons.YELLOW[3]),
    "...the rim the dots' yellow, the arc on it")
NR.Set("iconStyle", "auto")
check(near(C.rim._vertex[1], Compass.TINTS.bronze[1]), "...auto: bronze again")
-- The arrow's art (#50): 30 px of base, so it reads at a slant; apex and base where they were.
eq(select(4, pixel(libCompassRoot() .. "/Media/CompassArrow.tga", 12, 50)), 0, "the arrow's art: clear where a 44 px base reached")
check(select(4, pixel(libCompassRoot() .. "/Media/CompassArrow.tga", 24, 50)) > 0, "...inside its 30 px base")
check(select(4, pixel(libCompassRoot() .. "/Media/CompassArrow.tga", 32, 10)) > 0, "...the apex still at the top")
eq(select(4, pixel(libCompassRoot() .. "/Media/CompassArrow.tga", 32, 54)), 0, "...nothing below the base")
-- The capsule: fixed whatever the number.
eq(C.pill._width, Compass.PILL[1], "the capsule 56 wide")
WoW.pos[1] = WoW.pos[1] - 60 * K()
step(1)
eq(C.pill._width, Compass.PILL[1], "...still, the distance changed: " .. tostring(C.text._text))
WoW.pos[1] = WoW.pos[1] + 60 * K()
step(1)
-- Sizes: the body scaled.
eq(C.body._scale, 1, "medium: unscaled")
for name, size in pairs({ small = 44, large = 60, medium = 52 }) do
    NR.Set("compassSize", name)
    check(near(C.body._scale, size / Compass.DISC), name .. ": scaled to " .. size)
end
-- Plain: the lens and the icon, no rim, no arc; the capsule filled at once.
local dist = C.text._text
NR.Set("iconStyle", "plain")
eq(C.style(), "plain", "plain chosen")
eq(C.rim._shown, false, "...no rim")
eq(C.arc._shown, false, "...no arc")
check(C.lens._shown ~= false and C.icon._shown ~= false, "...the lens and the icon")
eq(C.text._text, dist, "...the capsule's distance kept (compass4: empty pills)")
NR.Set("iconStyle", nil)
check(C.rim._shown, "back to the minimap's: the rim again")
-- The mouse: motion only on the disc, nothing else.
check(C.disc._motion == true and C.disc._click == false, "the disc: mouse motion only, clicks through")
check(C.pill._mouse == false and C.body._mouse == false and C.root._mouse == false, "...nothing else takes the mouse")
-- The tooltip: the target's item on hover, above; following a new target under a still cursor.
local disc = C.disc
disc._scripts.OnEnter(disc)
eq(GameTooltip._owner, disc, "hovering: the disc owns the tooltip")
eq(GameTooltip._anchor, "ANCHOR_TOP", "...above it")
eq(GameTooltip._item, NR.Learn.Info("Silverleaf").item, "...Silverleaf's item")
node("Earthroot", 0, 20)                                   -- nearer: the target changes, the cursor still
step(1)
eq(target().name, "Earthroot", "the Earthroot nearer now")
eq(GameTooltip._item, NR.Learn.Info("Earthroot").item, "...the tooltip follows it")
-- On to a node whose item isn't known, the cursor still: the tooltip hidden.
local info = NR.Learn.Info
NR.Learn.Info = function(name) if name ~= "Mageroyal" then return info(name) end end
node("Mageroyal", 0, 15)                                   -- 15 units: beyond 15 yards
step(1)
eq(target().name, "Mageroyal", "the Mageroyal nearer still")
eq(GameTooltip._shown, false, "...no item: the owned tooltip hidden")
NR.Learn.Info = info
disc._scripts.OnEnter(disc)
disc._scripts.OnLeave(disc)
eq(GameTooltip._shown, false, "leaving: hidden")
GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")            -- another's tooltip
GameTooltip:Show()
disc._scripts.OnLeave(disc)
eq(GameTooltip._shown, true, "...another's tooltip left alone")
GameTooltip:Hide()
-- A target whose node gives no item: no tooltip.
fresh()
node("Silverleaf", 0, 40)
step(1)
NR.Learn.Info = function() return nil end
GameTooltip._item = nil
disc._scripts.OnEnter(disc)
NR.Learn.Info = info
eq(GameTooltip._item, nil, "no item: no tooltip set")
-- An item the client has no data for: FrameXML's accessor hides the tooltip and answers false,
-- and it stays hidden (the library shows it only on a true answer: Codex, PR #154).
local item = NR.Learn.Info("Silverleaf").item
WoW.noItemData[item] = true
disc._scripts.OnEnter(disc)
eq(GameTooltip._shown, false, "no item data: the tooltip stays hidden, never shown blank")
WoW.noItemData[item] = nil
disc._scripts.OnEnter(disc)
eq(GameTooltip._shown, true, "...the data there: shown")
disc._scripts.OnLeave(disc)

-- Glass with Glass MiniMap: the pearl rim, and still no LibGlass call by the compass.
local function glassOn()
    Icons._test.reset()
    WoW.loadedAddons, G.loaded = { GlassMiniMap = true }, true
    G.discThrows, G.applyThrows, G.discs, G.pill = nil, nil, 0, nil
    NR.failures.glass = nil
end
glassOn()
fresh()
node("Silverleaf", 0, 40)
step(1)
eq(C.style(), "glass", "with Glass MiniMap: glass")
check(near(C.rim._vertex[1], 0.97) and near(C.rim._vertex[2], 0.97) and near(C.rim._vertex[3], 1),
    "...the rim pearl (near white, a touch cool)")
eq(G.discs, 0, "...no LibGlass Disc for the compass")
eq(G.pill, nil, "...nor a glass pill")
-- The latch, the icons tripping it: the rim bronze too.
fresh()                                                    -- no record left to draw glass for
glassOn()
NR.Set("icons", true)
node("Silverleaf", 0, 40)
G.discThrows = true                                        -- the icons' disc fails
step(1)
check(NR.failures.glass, "an icon's disc failed: the latch")
eq(C.style(), "bronze", "...the compass's rim bronze too")
NR.Set("icons", false)
-- The latch tripped by the icons outside a sweep (turned on): the rim bronze at once.
glassOn()
fresh()
node("Silverleaf", 0, 40)
step(1)
eq(C.style(), "glass", "the rim pearl, the icons off")
G.discThrows = true
NR.Set("icons", true)                                      -- the icons drawn now: their disc fails
check(NR.failures.glass, "...an icon's disc failed")
eq(C.style(), "bronze", "...the rim bronze at once, no sweep")
check(near(C.rim._vertex[1], Compass.TINTS.bronze[1]), "...tinted bronze")
NR.Set("icons", false)
-- A style change with the icons off reaches the compass.
glassOn()
G.loaded, WoW.loadedAddons = false, nil
fresh()
node("Silverleaf", 0, 40)
step(1)
NR.Set("iconStyle", "plain")
eq(C.style(), "plain", "icons off, the style changed: the compass follows at once")
NR.Set("iconStyle", nil)

--------------------------------------------------------------------------------
-- Shown and hidden
--------------------------------------------------------------------------------

-- Within 15 yards: hidden, kept; walking away, shown at the next sweep.
fresh()
na = node("Silverleaf", 0, 40)
step(1)
WoW.pos[1] = na.north - 14
C.frame()
eq(shown(), false, "within 15 yards: hidden")
check(at(na), "...the target kept")
WoW.pos[1] = na.north - 30
C.frame()
eq(shown(), false, "walking away: still hidden until a sweep")
step(1)
check(shown(), "...shown at the next sweep")
-- A node above: not hidden within 15 yards; level again, hidden.
na.text = "|TInterface\\Minimap\\Minimap-PositionArrows:0:0:0:0:16:32:0:16:0:16|tSilverleaf"
step(1)
eq(target().height, "above", "the node above")
WoW.pos[1] = na.north - 14
C.frame()
check(shown(), "...within 15 yards but above: still shown")
na.text = nil
step(1)
eq(target().height, nil, "...level again: no height")
eq(shown(), false, "...hidden within 15 yards")
-- The position or facing unreadable; no recent sweep; dead; a taxi: hidden, then shown again.
local function hides(label, set, unset)
    fresh()
    node("Silverleaf", 0, 40)
    step(1)
    set()
    C.frame()
    eq(shown(), false, label .. ": hidden")
    unset()
    step(1)
    check(shown(), "...shown again")
end
hides("the position unreadable", function() WoW.posSecret = true end, function() WoW.posSecret = false end)
hides("the facing unreadable", function() WoW.facing = nil end, function() WoW.facing = 0 end)
hides("no recent sweep", function() WoW.now = WoW.now + NR.db.interval + 3 end, function() end)
hides("dead", function() WoW.dead = true end, function() WoW.dead = false end)
hides("on a taxi", function() WoW.onTaxi = true end, function() WoW.onTaxi = false end)
-- Records cleared: hidden at once.
for _, ev in ipairs({ "PLAYER_DEAD", "LOADING_SCREEN_ENABLED", "MINIMAP_UPDATE_TRACKING" }) do
    fresh()
    node("Silverleaf", 0, 40)
    step(1)
    WoW.fire(ev)
    eq(target(), nil, ev .. ": no target")
    eq(shown(), false, "...hidden")
    if ev == "LOADING_SCREEN_ENABLED" then WoW.fire("LOADING_SCREEN_DISABLED") end
end
-- The compass or the radar off.
fresh()
node("Silverleaf", 0, 40)
step(1)
NR.Set("compass", false)
eq(target(), nil, "the compass off: no target")
eq(shown(), false, "...hidden")
NR.Set("compass", true)
step(1)
NR.Set("enabled", false)
eq(shown(), false, "the radar off: hidden")
NR.Set("enabled", true)

-- The learner starting in the same step, with no tracking event at all.
fresh()
node("Silverleaf", 0, 40)
step(1)
local consider, busy = NR.Learn.Consider, NR.Learn.Busy
local started = false
NR.Learn.Consider = function() started = true end
NR.Learn.Busy = function() return started end
step(1)
NR.Learn.Consider, NR.Learn.Busy = consider, busy
eq(target(), nil, "the learner starting, no event: no target")
eq(shown(), false, "...no ring")
eq(#T.records(), 0, "...no records")

--------------------------------------------------------------------------------
-- The records for both: each setting its own part
--------------------------------------------------------------------------------

fresh()
node("Silverleaf", 0, 40)
step(1)
local kept = #T.records()
check(kept > 0, "records kept for the compass alone")
NR.Set("icons", true)
local f = rec("Silverleaf").frame
check(f and f._shown, "icons on: the kept records drawn at once")
check(T.driver._scripts.OnUpdate, "...the icon driver on")
NR.Set("icons", false)
eq(#T.records(), kept, "icons off, the compass on: the records kept")
eq(f._shown, false, "...the icon hidden")
eq(T.driver._scripts.OnUpdate, nil, "...the driver off")
check(target(), "...the target untouched")
NR.Set("icons", true)
NR.Set("compass", false)
eq(#T.records(), kept, "the compass off: the records kept for the icons")
NR.Set("icons", false)
eq(#T.records(), 0, "both off: cleared")
NR.Set("compass", true)

-- /nr compass and the Options page.
fresh()
node("Silverleaf", 0, 40)
step(1)
SlashCmdList.NODERADAR("compass")
eq(NR.db.compass, false, "/nr compass: off")
eq(shown(), false, "...the ring hidden")
SlashCmdList.NODERADAR("compass")
eq(NR.db.compass, true, "...and on")
SlashCmdList.NODERADAR("compasssize large")
eq(NR.db.compassSize, "large", "/nr compasssize large")
SlashCmdList.NODERADAR("compasssize huge")
eq(NR.db.compassSize, "large", "/nr compasssize huge: refused")
NR.db.compassSize = nil
NR.Options._test.panel:Show()
local cb = NR.Options._test.checks.compass
check(cb and cb:GetChecked(), "Options: the experimental checkbox reads on")
-- Its own heading, saying experimental, right above the checkbox; the label says what it does.
local head = cb._points[1][2]
eq(head and head._text, "The compass (experimental)", "...under its own heading, labelled experimental")
local cbLabel
for _, r in ipairs({ NR.Options._test.page:GetRegions() }) do
    if r._points and r._points[1] and r._points[1][1] == "LEFT" and r._points[1][2] == cb then cbLabel = r end
end
check(cbLabel and cbLabel._text:find("^Show the compass"), "...its label: " .. tostring(cbLabel and cbLabel._text))
WoW.click(cb)
eq(NR.db.compass, false, "...a click turns it off")

--------------------------------------------------------------------------------
-- Moving it (#57): Alt-drag, as Apotheca
--------------------------------------------------------------------------------

NR.Set("compass", true)
fresh()
node("Silverleaf", 0, 60)
step(1)
check(shown(), "the compass shown")
local root, grip, hit = C.root, C.grip, C.hit
local function at() local p = root._points[#root._points]; return p and p[4], p and p[5] end
local function nearly(a, b) return type(a) == "number" and math.abs(a - b) < 0.01 end
local x0, y0 = at()
check(nearly(x0, 0) and nearly(y0, -160), "home: under the character, 0, -160")
-- The hit area: the footprint, 76 by 97 at medium, its top the arrow's reach above the centre.
check(nearly(hit._width, 76) and nearly(hit._height, 97), "the hit area 76 by 97 (the reach, the capsule's bottom)")
local hp = hit._points[1]
check(hp[1] == "TOP" and hp[2] == C.body and hp[3] == "CENTER" and nearly(hp[5], 38), "...its top 38 above the centre")
eq(hit._mouse, false, "...takes no mouse")
check(grip:GetFrameLevel() > C.arrow:GetParent():GetFrameLevel(), "the grip above the arrow")
-- The grip from live input.
C.frame()
eq(grip._shown, false, "no Alt: no grip")
WoW.altDown = true
WoW.mouseOver = nil
C.frame()
eq(grip._shown, false, "Alt with the mouse elsewhere: no grip")
WoW.mouseOver = hit
C.frame()
eq(grip._shown, true, "Alt over the compass: the grip")
eq(grip._mouse, true, "...it takes clicks")
WoW.altDown = false
C.frame()
eq(grip._shown, false, "Alt let go (no key event): gone at the next frame")
WoW.altDown = true
WoW.fire("MODIFIER_STATE_CHANGED", "LALT", 1)
eq(grip._shown, true, "Alt's key event: at once")
NR.Set("compassLock", true)
eq(grip._shown, false, "locked: gone at once")
C.frame()
eq(grip._shown, false, "...and stays gone")
grip._scripts.OnDragStart(grip)
eq(C.dragging(), false, "locked: a drag start (a click racing the lock) moves nothing")
eq(root._moving, nil, "...the root never moving")
NR.Set("compassLock", false)
C.frame()
eq(grip._shown, true, "unlocked: back")
eq(C.disc._click, false, "the disc still lets clicks through (only the grip catches them)")
-- A drag: moved, dropped, saved, placed.
local stops = 0
local stopImpl = WoW.Methods.StopMovingOrSizing
WoW.Methods.StopMovingOrSizing = function(w) stops = stops + 1; return stopImpl(w) end
grip._scripts.OnDragStart(grip)
eq(root._moving, true, "the drag starts: the root moves")
eq(C.dragging(), true, "...dragging")
local pts = root._points
step(1)                                                    -- a sweep mid-drag
check(root._points == pts, "a sweep during the drag doesn't re-anchor it")
WoW.dropAt = { 960 + 300, 540 + 100 }
grip._scripts.OnDragStop(grip)
eq(stops, 1, "dropped: stopped once")
check(nearly(NR.db.compassX, 300) and nearly(NR.db.compassY, 100), "...its offset saved: 300, 100")
local px, py = at()
check(nearly(px, 300) and nearly(py, 100) and #root._points == 1, "...placed there, one anchor")
-- Each edge: clamped so the whole footprint stays on the screen (1920 by 1080).
for _, case in ipairs({ { 2100, 540, 922, 0 }, { -200, 540, -922, 0 }, { 960, 1200, 0, 502 }, { 960, -200, 0, -481 } }) do
    grip._scripts.OnDragStart(grip)
    WoW.dropAt = { case[1], case[2] }
    grip._scripts.OnDragStop(grip)
    check(nearly(NR.db.compassX, case[3]) and nearly(NR.db.compassY, case[4]),
        ("dropped at %d, %d: clamped to %d, %d"):format(case[1], case[2], case[3], case[4]))
end
-- A saved spot off screen comes back on at the next placing; the size re-clamps.
NR.db.compassX, NR.db.compassY = 5000, 0
C.place()
px = at()
check(nearly(px, 922), "a saved spot off screen: placed on it")
NR.db.compassX = 922
NR.Set("compassSize", "large")
px = at()
check(nearly(px, 960 - 38 * 60 / 52), "large: re-clamped to the bigger footprint")
NR.Set("compassSize", "medium")
-- The UI's scale changed: placed again on the new screen.
UIParent._width = 1600
WoW.fire("UI_SCALE_CHANGED")
px = at()
check(nearly(px, 800 - 38), "UI_SCALE_CHANGED: placed on the smaller screen")
UIParent._width = 1920
WoW.fire("DISPLAY_SIZE_CHANGED")
-- A drag ends when Alt is let go, the lock is set, or the compass hides: stopped,
-- placed and saved, once.
local function midDrag(label, interrupt, restore)
    WoW.altDown, WoW.mouseOver = true, hit
    C.frame()
    stops = 0
    grip._scripts.OnDragStart(grip)
    WoW.dropAt = { 960 + 50, 540 + 20 }
    interrupt()
    eq(C.dragging(), false, label .. ": the drag ended")
    eq(stops, 1, "...stopped once")
    check(nearly(NR.db.compassX, 50) and nearly(NR.db.compassY, 20), "...where it was, saved")
    eq(grip._shown, false, "...the grip gone")
    restore()
end
midDrag("Alt let go", function() WoW.altDown = false; C.frame() end, function() end)
midDrag("locked", function() NR.Set("compassLock", true) end, function() NR.Set("compassLock", false) end)
midDrag("hidden (dead)", function() WoW.dead = true; C.frame() end, function() WoW.dead = false; step(1) end)
midDrag("the UI's scale", function() WoW.fire("UI_SCALE_CHANGED") end, function() end)
grip._scripts.OnHide(grip)
eq(stops, 1, "the grip's OnHide after a stop: nothing more (idempotent)")
WoW.Methods.StopMovingOrSizing = stopImpl
WoW.altDown, WoW.mouseOver = false, nil
-- The commands, with the compass off.
NR.Set("compass", false)
SlashCmdList.NODERADAR("compass reset")
eq(rawget(NR.db, "compassX"), nil, "/nr compass reset, the compass off: the offset cleared")
px, py = at()
check(nearly(px, 0) and nearly(py, -160), "...home again")
eq(NR.db.compass, false, "...the compass left off")
SlashCmdList.NODERADAR("compass lock")
eq(NR.db.compassLock, true, "/nr compass lock")
SlashCmdList.NODERADAR("compass unlock")
eq(NR.db.compassLock, false, "/nr compass unlock")
NR.db.compassX, NR.db.compassY = 120, 40
SlashCmdList.NODERADAR("reset")
eq(rawget(NR.db, "compassX"), nil, "/nr reset: the position cleared too (Codex)")
px, py = at()
check(nearly(px, 0) and nearly(py, -160), "...home")
-- Options: the lock.
NR.Options._test.panel:Hide()
NR.Options._test.panel:Show()
local lock = NR.Options._test.checks.compassLock
check(lock and not lock:GetChecked(), "Options: Lock its position, unchecked")
WoW.click(lock)
eq(NR.db.compassLock, true, "...a click locks it")
WoW.click(lock)
eq(NR.db.compassLock, false, "...and unlocks it")
-- A lock saved in an earlier session, read at load (written straight into the saved table, no
-- NR.Set): the ring is dressed with it once shown (#143: the lock is the library's to apply).
NR.Set("compass", true)
NR.db.compassLock = true
fresh()
node("Silverleaf", 0, 60)
step(1)
check(shown(), "the compass shown again")
WoW.altDown, WoW.mouseOver = true, hit
C.frame()
eq(grip._shown, false, "a lock saved before this session: no grip")
NR.Set("compassLock", false)
C.frame()
eq(grip._shown, true, "...unlocked: the grip")
WoW.altDown, WoW.mouseOver = false, nil

eq(WoW.softCursor, false, "the soft cursor is off")
checkMethods({ "Texture:SetRotation", "FontString:SetText", "Frame:SetMouseMotionEnabled",
               "Frame:SetMouseClickEnabled", "GameTooltip:SetItemByID" })
done("test_compass")
