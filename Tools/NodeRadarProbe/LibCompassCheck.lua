--------------------------------------------------------------------------------
-- The LibCompass check (/fp steps nr libcompass, #143): the compass ring that NodeRadar now draws
-- through its embedded LibCompass-1.0, in game. A fake test: on a client where the scan finds no
-- node positions, NodeRadar's own compass never shows, so the round makes its own instance of the
-- library (configured as Compass.lua configures NodeRadar's: a tint from Compass.TINTS, an item
-- tooltip, near = Compass.NEAR) and points it at a made-up spot 40 yards ahead of the player.
-- NodeRadar's choosing is the offline tests'; this checks only what the client shows: the drawing,
-- the bearing, the near band, the tooltip, Alt-drag, the lock, the sizes and the styles.
--
-- The target's spot: UnitPosition's north and west, GetPlayerFacing counter-clockwise from north
-- (measured on 70450, docs/FOREVER-PROBE.md, "The compass, first round"), so straight ahead is
-- north + d cos(facing), west + d sin(facing). While the round runs a ticker calls Show once a
-- second, as NodeRadar's sweeps do (Show is the library's wake-up call). A Stop, leaving the round
-- any other way, the final step and a logout stop the ticker and hide the ring. An instance can't
-- be destroyed: one per session, reused by a second setup.
--
-- Lines: NodeRadarProbeDB.libcompass.lines, each "<time> libcompass: ...", and the /fp console.
-- The ring's position store is NodeRadarProbeDB.libcompass.pos. Never chat.
--------------------------------------------------------------------------------
local ADDON, NS = ...

local Probe = ForeverProbe:Module("NodeRadarProbe", { api = 1, cmd = "nr" })

local ROUND = "libcompass"
local KEY = Probe.name .. "/" .. ROUND
local MAX_LINES = 600
local AHEAD = 40                                          -- yards: the fake target, straight ahead
local ITEM = 2447                                         -- Peacebloom
local ICON = "Interface\\Icons\\INV_Misc_Flower_02"       -- its icon, when the item's isn't read
local NO_RING = "no ring: go Back to SETUP and press Run"

local function g(name) return rawget(_G, name) end
local function nr() local n = g("NodeRadar"); if type(n) == "table" then return n end end
local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) == true end
local function num(v) if type(v) == "number" and not secret(v) and v == v then return v end end

local function db()
    local d = g("NodeRadarProbeDB")
    if type(d) ~= "table" then return nil end
    if type(d.libcompass) ~= "table" then d.libcompass = {} end
    return d.libcompass
end

local function slog(text)
    local line = ("%.2f %s: %s"):format(GetTime(), ROUND, text)
    local d = db()
    if d then
        if type(d.lines) ~= "table" then d.lines = {} end
        d.lines[#d.lines + 1] = line
        while #d.lines > MAX_LINES do table.remove(d.lines, 1) end
    end
    Probe:Say(ROUND .. ": " .. text)
end

-- The round's state: the ring (one per session), its target, the ticker, per-step observations.
local R = { gripShows = 0 }

-- A spot `yards` straight ahead of (north, west) at `facing` (counter-clockwise from north).
local function ahead(north, west, facing, yards)
    return north + yards * math.cos(facing), west + yards * math.sin(facing)
end

-- The player: north, west, instance, facing; nil when any can't be read.
local function player()
    local ok, n, w, _, inst = pcall(UnitPosition, "player")
    if not ok then return nil end
    local okF, f = pcall(GetPlayerFacing)
    n, w, f = num(n), num(w), okF and num(f) or nil
    if n and w and f then return n, w, num(inst), f end
end

-- The player's distance to the target, and the target's angle from straight ahead in degrees
-- (counter-clockwise, -180 to 180); nil when unreadable.
local function where()
    local t = R.target
    local n, w, _, f = player()
    if not (t and n) then return nil end
    local dn, de = t.north - n, -(t.west - w)
    local a = math.atan2(-de, dn) - f
    a = (a + math.pi) % (2 * math.pi) - math.pi
    return math.sqrt(dn * dn + de * de), math.deg(a)
end

local function yd(v) return v and ("%.1f"):format(v) or "?" end

-- What the ring shows now, for the record.
local function describe()
    local ring = R.ring
    if not ring then return NO_RING end
    local d, a = where()
    local text = ring._test and ring._test.text and ring._test.text:GetText()
    return ("ring %s, %s yd, %s deg off ahead, pill %q"):format(ring.IsShown() and "shown" or "hidden",
        yd(d), a and ("%.0f"):format(a) or "?", secret(text) and "secret" or tostring(text))
end

-- Stops what the round runs: the ticker, the ring (hidden; the instance stays, unlocked next setup).
local function cleanup(why)
    local running = R.ticker ~= nil or R.target ~= nil
    if R.ticker then R.ticker:Cancel() end
    R.ticker, R.target = nil, nil
    if R.ring then R.ring.Hide() end
    if running then slog("cleanup (" .. tostring(why) .. "): ticker stopped, ring hidden") end
end

-- Once a second while the round runs: Show again (the wake-up call), as NodeRadar's sweeps do.
-- The round no longer running (Stop, another procedure, the panel's end) stops everything.
local function tick()
    local st = type(g("ForeverProbeDB")) == "table" and ForeverProbeDB.steps
    if not (type(st) == "table" and st.active == KEY) then
        cleanup("the round isn't running")
        return
    end
    if R.ring and R.target then R.ring.Show(R.target) end
end

local function store()
    return {
        get = function()
            local d = db()
            local p = d and d.pos
            if type(p) == "table" then return p.x, p.y end
        end,
        set = function(x, y)
            local d = db()
            if not d then return end
            d.pos = (x ~= nil and y ~= nil) and { x = x, y = y } or nil
            slog(("store: %s"):format(d.pos and ("%.1f, %.1f"):format(x, y) or "cleared (home)"))
        end,
    }
end

local function setup()
    local d = db()
    if d then
        d.started = date and date("%Y-%m-%d %H:%M:%S") or nil
        d.finished = nil
    end
    R.ready, R.why = false, nil
    local function refuse(why)
        R.why = why
        slog("setup refused: " .. why)
        return false, why
    end
    local version, build, bdate, interface = GetBuildInfo()
    local lib, minor = nil, nil
    if type(g("LibStub")) ~= "nil" then lib, minor = LibStub("LibCompass-1.0", true) end
    slog(("setup: build %s.%s (%s, interface %s), LibCompass-1.0 minor %s, ready %s, media %s"):format(
        tostring(version), tostring(build), tostring(bdate), tostring(interface), tostring(minor),
        tostring(lib and lib.ready), tostring(lib and lib.MEDIA)))
    if not lib then return refuse("LibCompass-1.0 isn't loaded (is NodeRadar on?)") end
    if lib.ready ~= minor then return refuse("LibCompass-1.0 didn't finish loading (ready " .. tostring(lib.ready) .. ")") end
    local C = nr() and NodeRadar.Compass
    if not (C and type(C.TINTS) == "table" and C.TINTS.bronze) then return refuse("NodeRadar's compass isn't loaded") end
    local n, w, inst, f = player()
    if not n then return refuse("your position or facing can't be read here (an instance?)") end
    if not R.ring then
        local ok, ring = pcall(lib.New, lib, {
            size = "medium",
            style = { tint = C.TINTS.bronze },
            home = C.HOME,
            position = store(),
            near = C.NEAR,
            -- As NodeRadar's: FrameXML's accessor answers false (and hides) with no item data,
            -- passed on so the library doesn't show it again blank (Codex, PR #154).
            tooltip = function(tip, t)
                local okT, shown = pcall(tip.SetItemByID, tip, t.item)
                if not okT then slog("tooltip: SetItemByID failed: " .. tostring(shown)); return false end
                if shown ~= true then slog("tooltip: SetItemByID answered " .. tostring(shown)) end
                return shown == true
            end,
            report = function(text, kind) slog(("library report (%s): %s"):format(tostring(kind), tostring(text))) end,
        })
        if not ok then return refuse("New failed: " .. tostring(ring)) end
        R.ring = ring
        local grip = ring._test and ring._test.grip
        if grip then grip:HookScript("OnShow", function() R.gripShows = R.gripShows + 1 end) end
    end
    local ring = R.ring
    ring.SetSize("medium")
    ring.SetStyle({ tint = C.TINTS.bronze })
    ring.SetLocked(false)
    ring.ResetPosition()                                -- per-run state: an earlier run's place goes
    local okI, icon = pcall(C_Item.GetItemIconByID, ITEM)
    icon = okI and num(icon) or ICON
    local tn, tw = ahead(n, w, f, AHEAD)
    R.target = { icon = icon, item = ITEM, north = tn, west = tw, instance = inst }
    ring.Show(R.target)
    if R.ticker then R.ticker:Cancel() end
    R.ticker = C_Timer.NewTicker(1, tick)
    R.ready = true
    local text = ("target %d yd ahead: north %.1f, west %.1f, instance %s (player %.1f, %.1f facing %.3f), icon %s; %s")
        :format(AHEAD, tn, tw, tostring(inst), n, w, f, tostring(icon), describe())
    slog("setup: " .. text)
    return true, text
end

-- The ring's dress after a step button changed it, for the record.
local function dressed(what)
    local ring = R.ring
    if not ring then return false, NO_RING end
    local w = ring._test or {}
    local text = ("%s: size %s (body scale %s), rim %s, arc %s, locked %s; %s"):format(what,
        tostring(ring.opts.size), tostring(w.body and w.body:GetScale()),
        tostring(w.rim and w.rim:IsShown()), tostring(w.arc and w.arc:IsShown()),
        tostring(ring.locked), describe())
    slog(text)
    return true, text
end

local function bullets(title, ...)
    local rows = { title }
    for i = 1, select("#", ...) do rows[#rows + 1] = "• " .. select(i, ...) end
    return table.concat(rows, "\n")
end

-- Every step: a Stop anywhere stops the ticker and hides the ring (then its own leave, if any).
local function step(s)
    local own = s.leave
    s.leave = function(outcome)
        if outcome == "stopped" then cleanup("stopped") end
        if own then own(outcome) end
    end
    return s
end

local seen = {}   -- [step id] = the observation that step waits on, cleared as it's left

local function walkIn()
    local ring = R.ring
    if not (ring and R.target) then return false, NO_RING end
    local d = where()
    if ring.IsShown() then
        seen.walkin = true
        return false, ("shown, %s yd"):format(yd(d))
    end
    if not seen.walkin then return false, ("hidden at %s yd: walk back out past 15 first"):format(yd(d)) end
    if ring.Target() ~= R.target then return false, "the ring lost its target" end
    slog(("walk in: hidden at %s yd"):format(yd(d)))
    return true, ("hidden at %s yd"):format(yd(d))
end

local function walkOut()
    local ring = R.ring
    if not (ring and R.target) then return false, NO_RING end
    local d = where()
    if not ring.IsShown() then return false, ("hidden, %s yd"):format(yd(d)) end
    slog(("walk out: shown again at %s yd"):format(yd(d)))
    return true, ("shown again at %s yd"):format(yd(d))
end

local function tooltipShown()
    local ring = R.ring
    if not (ring and R.target) then return false, NO_RING end
    local tip = g("GameTooltip")
    local disc = ring._test and ring._test.disc
    local okO, owner = pcall(tip.GetOwner, tip)
    if not (okO and owner == disc and disc and tip:IsShown()) then return false, "no tooltip of the ring's yet" end
    -- The item's own name on its first line, not just a tooltip of ours (Codex, PR #154: a blank one
    -- would pass otherwise).
    local okN, want = pcall(C_Item.GetItemNameByID, ITEM)
    want = okN and not secret(want) and type(want) == "string" and want ~= "" and want or nil
    if not want then
        pcall(C_Item.RequestLoadItemDataByID, ITEM)
        return false, "the item's name isn't loaded yet: keep the mouse there"
    end
    local first = g("GameTooltipTextLeft1")
    local text = first and first.GetText and first:GetText()
    if secret(text) then return false, "the tooltip's first line is secret" end
    if text ~= want then return false, ("the tooltip's first line is %q, not %q"):format(tostring(text), want) end
    seen.tooltip = "shown: " .. text
    slog("tooltip: " .. seen.tooltip)
    return true, seen.tooltip
end

local function moved()
    local ring = R.ring
    if not (ring and R.target) then return false, NO_RING end
    local d = db()
    local p = d and d.pos
    local now = type(p) == "table" and ("%.1f, %.1f"):format(p.x, p.y) or "home"
    if seen.move == nil then seen.move = now end
    if ring._test and ring._test.dragging() then return false, "dragging..." end
    if now == seen.move then return false, "at " .. now .. ": not moved yet" end
    seen.moved = "saved at " .. now
    slog(("move: saved at %s (was %s); %s"):format(now, seen.move, describe()))
    return true, seen.moved
end

local STEPS = {
    rev = 1,
    title = "LibCompass-1.0's ring, on a fake target (#143)",
    step({ text = bullets("SETUP: a fake compass target, 40 yd ahead of you.",
          "Outdoors, out of combat, standing still (a follower is fine).",
          "Watch under your character: a ring should appear.",
          "Press Run."),
      button = "Run", run = setup, check = function() return R.ready == true, R.why or describe() end }),
    step({ text = bullets("LOOK: a ring under your character, a Peacebloom icon in it.",
          "The arrow points straight ahead (the way you face).",
          "The pill under it says about 40 yd.",
          "Is that what you see? (A screenshot is taken.)"),
      ask = true, screenshot = "libcompass: look",
      check = function() return R.ring ~= nil and R.ring.IsShown(), describe() end }),
    step({ text = bullets("TURN: watch the arrow while you turn, keyboard only.",
          "It should keep pointing at the same spot as you turn.",
          "Stop with the spot to your side, then answer.",
          "Did it keep pointing at the spot? (A screenshot is taken.)"),
      ask = true, screenshot = "libcompass: turned",
      check = function() return R.ring ~= nil and R.ring.IsShown(), describe() end }),
    step({ text = bullets("WALK IN: walk to the spot the arrow points at.",
          "Watch: within 15 yd the ring should vanish.",
          "This step ends by itself once it's hidden (or press Done)."),
      wait = walkIn, leave = function() seen.walkin = nil end,
      check = function()
          local d = where()
          return R.ring ~= nil and not R.ring.IsShown() and d ~= nil and d <= 15, describe()
      end }),
    step({ text = bullets("WALK OUT: walk away from the spot again.",
          "Watch: past 15 yd the ring comes back within a second.",
          "This step ends by itself once it's back (or press Done)."),
      wait = walkOut,
      check = function()
          local d = where()
          return R.ring ~= nil and R.ring.IsShown() and d ~= nil and d > 15, describe()
      end }),
    step({ text = bullets("TOOLTIP: stand where the ring shows.",
          "Rest the mouse on the ring's icon and keep it there.",
          "Watch: Peacebloom's item tooltip shows above the ring.",
          "This step ends by itself (a screenshot is taken)."),
      wait = tooltipShown, screenshot = "libcompass: tooltip",
      check = function() return seen.tooltip ~= nil, seen.tooltip or "no tooltip seen" end,
      leave = function() seen.tooltip = nil end }),
    step({ text = bullets("CLICKS: mouse on the ring's icon, hold the RIGHT button",
          "and drag sideways: the camera should turn (clicks go through).",
          "Did the camera turn?"),
      ask = true }),
    step({ text = bullets("MOVE: hold Alt over the ring: a dark \"Drag to move\" box shows.",
          "Keep Alt held, drag it with the left button, let go.",
          "This step ends by itself once the new place is saved."),
      wait = moved, screenshot = "libcompass: moved",
      check = function() return seen.moved ~= nil, seen.moved or "no move seen" end,
      leave = function() seen.move, seen.moved = nil, nil end }),
    step({ text = bullets("LOCK: watch for the dark box after you press Lock.",
          "Press Lock, then hold Alt over the ring and try to drag.",
          "It should show no box and stay where it is."),
      button = "Lock", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetLocked(true)
          R.gripShows = 0
          return dressed("locked")
      end }),
    step({ text = bullets("ASK: locked, with Alt held, did it stay without the box?"),
      ask = true,
      check = function() return R.gripShows == 0, ("the grip showed %d times while locked"):format(R.gripShows) end }),
    step({ text = bullets("UNLOCK: press Unlock (Alt-drag works again; no need to try)."),
      button = "Unlock", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetLocked(false)
          return dressed("unlocked")
      end }),
    step({ text = bullets("SMALL: watch the ring: it should get smaller.",
          "Press Small (a screenshot follows)."),
      button = "Small", screenshot = "libcompass: small", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetSize("small")
          return dressed("small")
      end }),
    step({ text = bullets("LARGE: watch the ring: it should get larger than at first.",
          "Press Large (a screenshot follows)."),
      button = "Large", screenshot = "libcompass: large", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetSize("large")
          return dressed("large")
      end }),
    step({ text = bullets("PLAIN: watch the ring's bronze rim: it should go,",
          "the lens, the icon, the arrow and the pill staying.",
          "Press Plain (a screenshot follows)."),
      button = "Plain", screenshot = "libcompass: plain", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetStyle({ plain = true })
          return dressed("plain")
      end }),
    step({ text = bullets("YELLOW: watch the rim: it should come back, yellow.",
          "Press Yellow (a screenshot follows)."),
      button = "Yellow", screenshot = "libcompass: yellow", run = function()
          if not R.ring then return false, NO_RING end
          R.ring.SetStyle({ tint = NodeRadar.Compass.TINTS.yellow })
          return dressed("yellow")
      end }),
    step({ text = bullets("ASK: did small, large, plain (no rim) and yellow each show?"),
      ask = true }),
    step({ text = bullets("FINAL: press Done: the ring goes away, its place reset.",
          "Then /reload so the results are saved."),
      button = "Done", run = function()
          local d = db()
          local p = d and d.pos
          slog(("final: the store held %s"):format(type(p) == "table" and ("%.1f, %.1f"):format(p.x, p.y) or "home"))
          if R.ring then R.ring.ResetPosition() end
          cleanup("finished")
          if d then d.finished = date and date("%Y-%m-%d %H:%M:%S") or nil end
          return true, "saved at the next /reload"
      end, check = function() return true end }),
}

Probe:Steps(ROUND, STEPS)

-- At logout: the ticker stopped and the ring hidden (nothing of it survives a reload anyway).
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function() cleanup("logout") end)

NS._libcompass = { STEPS = STEPS, setup = setup, ahead = ahead, cleanup = cleanup, tick = tick, where = where,
                   state = function() return R end, start = function() return Probe:StartSteps(ROUND) end }
