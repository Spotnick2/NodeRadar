-- Compass.lua: which way to the nearest node (#29, experimental, off by
-- default; docs/PLAN.md, "The compass, experimental").
--
-- The nearest node the player can gather that NodeRadar has measured (#28's
-- records), chosen again at every radar sweep, so it moves on as the player
-- gathers and rides (the owner: following the alerted node fell short). Its
-- item icon on a dark lens under the character, a thin rim (pearl with the
-- icons' glass frame, bronze with their bronze, none with none: #41), an arrow
-- outside the rim toward it with a highlight arc on the rim beneath, the
-- distance in a capsule below, the item's tooltip on hover ("The ring,
-- refined"). Within 15 yards it hides: the glow on the node is the soft
-- target's, and NodeRadar never touches the soft-targeting settings (owner).
--
-- The ring itself is LibCompass-1.0's (#143, embedded: Libs\LibCompass-1.0,
-- the sibling ..\LibCompass in development): the drawing, the bearing, the
-- distance, Alt-drag, the tooltip's lifecycle and the art. What stays here is
-- what to point at and when: choosing the nearest node, its freshness, the
-- grace, snoozes, death and taxis, the item tooltip's content, the options
-- and the account-wide saved position.
--
-- Measured on 70450 (docs/FOREVER-PROBE.md, "The compass, first round"):
-- GetPlayerFacing is counter-clockwise from north, 0 to 2pi; a point's bearing
-- from UnitPosition (north, west) is atan2(-east, north); an arrow at
-- bearing - facing pointed true. The facing is the character's, not the
-- camera's: turning the camera alone doesn't turn the arrow.

NodeRadar = NodeRadar or {}
local NR = NodeRadar
local API = NR.API
local Compass = {}
NR.Compass = Compass

local LC = LibStub("LibCompass-1.0")

Compass.NEAR = 15      -- yards: hidden this close (the soft target takes over; Forever loses it at 15)
Compass.HYSTERESIS = 5 -- yards: another node must be this much nearer to take over
Compass.GRACE = 2      -- seconds past the idle interval without a sweep before it hides
-- The look is the library's; its geometry kept readable here for the options and the tests.
Compass.SIZES = LC.SIZES                                         -- small, medium, large (outer diameter)
Compass.DISC, Compass.ICON, Compass.ARROW = LC.DISC, LC.ICON, LC.ARROW
Compass.ORBIT, Compass.REACH, Compass.PILL_TOP = LC.ORBIT, LC.REACH, LC.PILL_TOP
Compass.PILL, Compass.FOOT = LC.PILL, LC.FOOT
Compass.HOME = { 0, -160 }                                       -- the default place: under the character
-- Snoozing (#46): a node put aside for a while, by its spot. Durations in
-- seconds; "session" until a reload or a logout (they're never saved).
Compass.SNOOZE_NEAR = 8                                          -- world yards: the same node, measured again
Compass.SNOOZES = { ["15"] = 900, ["30"] = 1800, ["60"] = 3600, session = math.huge }
Compass.TINTS = { glass = { 0.97, 0.97, 1 }, bronze = { 0.80, 0.62, 0.38 },    -- the rim: pearl, bronze,
                  yellow = NR.Icons.YELLOW }                                    -- the dots' yellow (#50)
-- The library's style for each icon frame: a tinted rim, or none (the lens and the icon only).
local STYLES = { none = { plain = true } }
for name, tint in pairs(Compass.TINTS) do STYLES[name] = { tint = tint } end

local target           -- the record pointed at
local lastSweep        -- the last radar sweep reconciled
local style            -- the icons' frame the ring was last dressed for

function Compass.On()
    local db = NR.db
    return db and db.compass and db.enabled and true or false
end

-- The ring and distant beacon share a target; nearby stars find their own plate.
function Compass.Choosing()
    local db = NR.db
    return db and db.enabled and (db.compass or db.marker) and true or false
end

-- The player in UnitPosition's frame: north, west; nil when unreadable.
local function here()
    local ok, n, w = pcall(UnitPosition, "player")
    if not ok then return nil end
    n, w = API.Num(n), API.Num(w)
    if n and w then return n, w end
end

local function onTaxi()
    local ok, v = pcall(UnitOnTaxi, "player")
    return ok and API.Yes(v)
end

local function yards(r, pn, pw) return math.sqrt((r.north - pn) ^ 2 + (r.west - pw) ^ 2) end

-- The item a record gives (NODE_INFO), or a party node's own (#83), or nil.
local function itemOf(t)
    if t and t.party then return t.item end
    local info = t and NR.Learn.Info(t.name)
    return info and API.Num(info.item)
end

-- Each candidate by its own freshness (#83, Codex): a local record while the
-- local sweep is recent, a party node while Share says it's live.
local function localFresh()
    return API.LocalFresh(lastSweep, Compass.GRACE)
end
local function live(t)
    if t.party then return NR.Share.Live(t) end
    return localFresh()
end

--------------------------------------------------------------------------------
-- The ring: one LibCompass instance
--------------------------------------------------------------------------------

local ring = LC:New({
    size = "medium",
    style = STYLES.bronze,
    home = Compass.HOME,
    -- compassX, compassY: account-wide, nil for the default place (Codex: outside DEFAULTS).
    position = {
        get = function()
            local db = NR.db
            if db then return API.Num(db.compassX), API.Num(db.compassY) end
        end,
        set = function(x, y)
            if NR.db then NR.db.compassX, NR.db.compassY = x, y end
        end,
    },
    near = Compass.NEAR,
    -- Hidden, the target kept, when the node isn't fresh, the player is dead or on a taxi;
    -- the next usable sweep shows it again.
    policy = function(t) return live(t) and not API.Dead() and not onTaxi() end,
    -- The item's tooltip, or none (a refusal or no data hides it). FrameXML's accessor answers
    -- false when it has no data for the item (it hid the tooltip): passed on, or the library
    -- would show it again, blank (Codex, PR #154).
    tooltip = function(tip, t)
        local item = itemOf(t)
        if not item then return false end
        local ok, shown = pcall(tip.SetItemByID, tip, item)
        if not ok then
            API.Fail("tooltip", shown)
            return false
        end
        return shown == true
    end,
    report = function(text, kind) API.Fail(kind or "compass", text) end,
})

-- The rim for the icons' frame (Icons.Style()), the size, the lock: set at
-- each sweep and when the style or the size changes.
local function dress()
    style = NR.Icons.Style()
    ring.SetStyle(STYLES[style] or STYLES.none)
    ring.SetSize(Compass.SIZES[NR.db.compassSize] and NR.db.compassSize or NR.DEFAULTS.compassSize)
    ring.SetLocked(NR.db.compassLock and true or false)
    -- A node above or below the player keeps the ring inside 15 yards (its stars can't show it).
    target.keepNear = target.height ~= nil or nil
end

--------------------------------------------------------------------------------
-- Snoozing (#46): { name, north, west, instance, untilT }, in memory only
--------------------------------------------------------------------------------

local snoozes = {}

local function instanceNow()
    local ok, _, _, _, inst = pcall(UnitPosition, "player")
    return ok and API.Num(inst) or nil
end

-- Whether a record is snoozed: a live snooze of its name, in this instance,
-- within SNOOZE_NEAR yards of its spot (the node measured again is a new
-- record). Expired ones are dropped as they're met.
function Compass.Snoozed(r)
    if not (r and #snoozes > 0) then return false end
    local now, inst, kept, hit = GetTime(), instanceNow(), {}, false
    for _, s in ipairs(snoozes) do
        if now < s.untilT then
            kept[#kept + 1] = s
            if s.name == r.name and s.instance == inst then
                local dn, dw = s.north - r.north, s.west - r.west
                if math.sqrt(dn * dn + dw * dw) <= Compass.SNOOZE_NEAR then hit = true end
            end
        end
    end
    snoozes = kept
    return hit
end

function Compass.SnoozeCount()
    local now, n = GetTime(), 0
    for _, s in ipairs(snoozes) do if now < s.untilT then n = n + 1 end end
    return n
end

-- After a snooze or a clear: the compass chooses again (not a sweep: its
-- freshness kept) and the icons re-dim at once (Codex: Icons.draw reads a
-- cached dim).
local function snoozesChanged()
    Compass.Refresh()
    NR.Icons.Show()
end

-- A record put aside for a duration (a key of SNOOZES), by default the
-- compass's target. Returns the record snoozed, or nil.
function Compass.Snooze(duration, record)
    local secs = Compass.SNOOZES[tostring(duration)]
    local r = record or target
    if not (secs and r) then return nil end
    snoozes[#snoozes + 1] = { name = r.name, north = r.north, west = r.west, instance = instanceNow(),
                              untilT = GetTime() + secs }
    snoozesChanged()
    return r
end

function Compass.ClearSnoozes()
    snoozes = {}
    snoozesChanged()
end

--------------------------------------------------------------------------------
-- The target: the nearest gatherable record
--------------------------------------------------------------------------------

-- The compass's node now, its item's name and distance, for the menu and
-- the button's tooltip: record, label, yards; or nil.
function Compass.Target()
    if not (Compass.On() and target) then return nil end
    local pn, pw = here()
    local item = itemOf(target)
    local name = item and NR.Track.ItemName({ item = item }) or target.name
    return target, name, pn and math.floor(yards(target, pn, pw) + 0.5) or nil
end

-- The node chosen: a record, or nil.
function Compass.Chosen() return Compass.Choosing() and target or nil end

-- Chosen from the records as they are now: the nearest gatherable (#26's
-- filter as the alert uses it, read fresh), unless the current one is still
-- kept, still gatherable and within HYSTERESIS yards of it (Codex, #29).
local function choose()
    local pn, pw = here()
    if not pn then target = nil; return end
    local best, bestD, kept
    local function consider(r)
        local d = yards(r, pn, pw)
        if not bestD or d < bestD then best, bestD = r, d end
        if r == target then kept = d end
    end
    if localFresh() then
        for _, r in ipairs(NR.Icons.Records()) do
            -- The incumbent too: a skipped (#47) or snoozed (#46) one goes, outright.
            if NR.Alert.Wanted(r.name) and not Compass.Snoozed(r) then consider(r) end
        end
    end
    -- The party's nodes (#83): wanted by their sender; snoozes apply. Own nodes
    -- first (the owner, two gatherers): only with no candidate of one's own.
    if not best and NR.Share.Showing() then
        for _, e in ipairs(NR.Share.List()) do
            if NR.Share.Live(e) and not Compass.Snoozed(e) then consider(e) end
        end
    end
    if kept and best ~= target and kept - bestD < Compass.HYSTERESIS then best = target end
    target = best
end

-- The scan's trace (#137, part 4): one line when the target's identity changes, the reset
-- included, formatted only then (a gather's aftermath, read from the next session's log).
local traced = nil      -- the target last traced (nil: none, as at load)
local function traceTarget()
    if target == traced then return end
    traced = target
    if not API.Blind() then return end
    if not target then API.Trace("compass: target none"); return end
    local pn, pw = here()
    API.Trace(("compass: target %s%s%s"):format(tostring(target.name), target.party and " (party)" or "",
        pn and (", %.0f yd"):format(yards(target, pn, pw)) or ""))
end

local function refresh()
    local previous = target
    choose()
    traceTarget()
    if previous ~= target and NR.FarMarker then NR.FarMarker.TargetGone() end
    if not (target and Compass.On()) then ring.Hide(); return end
    dress()
    ring.Show(target)                                  -- evaluated at once: never a frame stale
end

-- After each radar sweep's Icons.Update, before the alert and the learner.
function Compass.Reconcile(result, now)
    if not Compass.Choosing() then return end
    lastSweep = now
    refresh()
end

-- A gather took records out (Icons.Gathered, once the list is filtered), a
-- snooze, the party's nodes changed or Share's ticker (#83): chosen again at
-- once. Not a sweep: the local freshness isn't renewed. A party target's
-- beacon gets its map point here, the receiver never sweeping (before the
-- ring's own early return: the marker alone needs it).
function Compass.Refresh()
    if not Compass.Choosing() then
        if target then Compass.Reset() end
        return
    end
    refresh()
    if target and target.party and NR.FarMarker then NR.FarMarker.Update() end
end

-- The style or the size changed (NR.Set), or the glass latch tripped in the
-- icons' pass: the ring dressed again now (the library applies a style or a size at once).
function Compass.Restyle()
    if not (Compass.On() and target) then return end
    dress()
end

-- Back to the default place (/nr compass reset, /nr reset), shown or not.
function Compass.ResetPosition()
    ring.ResetPosition()
end

-- The lock set or lifted (NR.Set): a drag under way ends, the grip follows.
function Compass.UpdateGrip()
    ring.SetLocked(NR.db and NR.db.compassLock and true or false)
end

-- The records cleared (Icons.Clear): a local target goes; a party node's
-- stays (#83: no beacon churn at a tracking change), unless nothing chooses.
function Compass.LocalCleared()
    if target and target.party and Compass.Choosing() then return end
    Compass.Reset()
end

-- The compass turned off: no target.
function Compass.Reset()
    target = nil
    traceTarget()
    if NR.FarMarker then NR.FarMarker.TargetGone() end
    ring.Hide()
end

-- The tests' and the probe's handles: the ring's widgets (LibCompass's `_test`,
-- not its contract) and what's chosen here.
Compass._test = setmetatable({
    ring = ring,
    target = function() return target end,
    style = function() return style end,
}, { __index = function(_, k) return ring._test and ring._test[k] end })
