-- The LibCompass check (/fp steps nr libcompass, LibCompassCheck.lua): LibCompass-1.0's ring on a
-- fake target, in game (#143). Runs locally only (ForeverProbe is private; CI skips it).
dofile("tests/wow_stubs.lua")
dofile("tests/harness.lua")
rawset(_G, "Screenshot", function() end)
rawset(_G, "EnumerateFrames", function() return nil end)

WoW.itemCached[2447] = true
local NR = loadAddon({})
local FP = loadForeverProbe()
local ns = loadProbe()
local P = ns._libcompass
check(type(P) == "table", "the round loads")
local R = P.state()
local KEY = "NodeRadarProbe/libcompass"
local LC = LibStub("LibCompass-1.0")

local function near(a, b, eps) return type(a) == "number" and math.abs(a - b) < (eps or 1e-6) end
local function store() return NodeRadarProbeDB.libcompass end

--------------------------------------------------------------------------------
-- 1. The steps fit the panel (ForeverProbe#56: a fixed 72 px body, about five lines).
--------------------------------------------------------------------------------
local function chars(s) return #(s:gsub("[\128-\191]", "")) end
for i, st in ipairs(P.STEPS) do
    local rows = {}
    for row in (st.text .. "\n"):gmatch("(.-)\n") do rows[#rows + 1] = row end
    check(#rows <= 5, ("step %d: at most five lines (%d)"):format(i, #rows))
    for j, row in ipairs(rows) do
        check(chars(row) <= 66, ("step %d line %d: at most 66 characters (%d)"):format(i, j, chars(row)))
    end
    check(not st.text:lower():find("numpad", 1, true), "step " .. i .. ": no numpad")
    check(type(st.leave) == "function", "step " .. i .. ": a leave (a Stop anywhere cleans up)")
end

--------------------------------------------------------------------------------
-- 2. The setup refuses without the library, or without the player's position.
--------------------------------------------------------------------------------
local realStub = rawget(_G, "LibStub")
rawset(_G, "LibStub", function() return nil end)
local ok, why = P.setup()
rawset(_G, "LibStub", realStub)
check(not ok and tostring(why):find("isn't loaded", 1, true), "no library: refused (" .. tostring(why) .. ")")
check(R.ring == nil and R.ticker == nil, "no library: nothing made, no ticker")

local readyWas = LC.ready
LC.ready = nil
ok, why = P.setup()
LC.ready = readyWas
check(not ok and tostring(why):find("didn't finish loading", 1, true), "a half-loaded library: refused (" .. tostring(why) .. ")")

WoW.pos = nil
ok, why = P.setup()
WoW.pos = { 0, 0, 1 }
check(not ok and tostring(why):find("can't be read", 1, true), "no position: refused (" .. tostring(why) .. ")")
check(R.ring == nil and R.ticker == nil, "no position: nothing made, no ticker")

--------------------------------------------------------------------------------
-- 3. The setup from the panel: Run makes the ring, shows it, starts the ticker.
--------------------------------------------------------------------------------
NodeRadarProbeDB.libcompass = { pos = { x = 300, y = 300 } }   -- an earlier run's place
WoW.facing = 0
check(P.start(), "the round starts")
FP.Steps.Run()
local rec = ForeverProbeDB.steps.records[KEY]
check(rec and rec.results[1] and rec.results[1].check == "PASS", "setup's check passes ("
    .. tostring(rec and rec.results[1] and rec.results[1].checkDetail) .. ")")
eq(rec.at, 2, "Run moves on to the look")
check(R.ring and R.ring.IsShown(), "the ring is shown")
check(R.ticker and not R.ticker.cancelled, "the ticker runs")
eq(store().pos, nil, "an earlier run's place is cleared")
eq(R.target.icon, 132447, "the target's icon: Peacebloom's item icon")
eq(R.target.item, 2447, "the tooltip's item: Peacebloom")
eq(R.ring.opts.near, NR.Compass.NEAR, "near: NodeRadar's")
local tint = R.ring.opts.style.tint
check(tint and tint[1] == NR.Compass.TINTS.bronze[1] and tint[3] == NR.Compass.TINTS.bronze[3], "the bronze tint")
check(type(R.ring.opts.tooltip) == "function", "an item tooltip")

--------------------------------------------------------------------------------
-- 4. The fake target: 40 yd straight ahead, for any facing (counter-clockwise from north;
-- UnitPosition's first value north, its second west). The library agrees: the arrow straight up.
--------------------------------------------------------------------------------
local ring = R.ring
local instances = #LC.instances
for _, f in ipairs({ 0, math.pi / 2, math.pi, 3 * math.pi / 2, 2.5 }) do
    WoW.facing, WoW.pos = f, { 100, -50, 7 }
    ok = P.setup()
    check(ok, ("facing %.2f: set up"):format(f))
    local t = R.target
    check(near(t.north, 100 + 40 * math.cos(f)) and near(t.west, -50 + 40 * math.sin(f)),
        ("facing %.2f: 40 yd ahead (%.2f, %.2f)"):format(f, t.north, t.west))
    eq(t.instance, 7, ("facing %.2f: the player's instance"):format(f))
    local d, a = P.where()
    check(near(d, 40) and near(a, 0), ("facing %.2f: 40 yd, 0 deg off ahead (%s, %s)"):format(f, tostring(d), tostring(a)))
    local _, _, _, x, y = ring._test.arrow:GetPoint(1)
    check(near(x, 0, 1e-3) and y > 0, ("facing %.2f: the arrow straight up (%s, %s)"):format(f, tostring(x), tostring(y)))
    eq(ring._test.text:GetText(), "40 yd", ("facing %.2f: the pill"):format(f))
end
check(R.ring == ring and #LC.instances == instances, "a second setup reuses the one ring")
local a1, a2 = P.ahead(0, 0, math.pi / 2, 40)
check(near(a1, 0) and near(a2, 40), "facing west (pi/2): ahead is west")

--------------------------------------------------------------------------------
-- 5. The ticker: Show again once a second, the wake-up call.
--------------------------------------------------------------------------------
WoW.facing, WoW.pos = 0, { 0, 0, 7 }
P.setup()
WoW.pos = { 35, 0, 7 }                            -- 5 yd from the spot
WoW.tick()
check(not ring.IsShown(), "inside 15 yd: hidden by the library")
WoW.pos = { 0, 0, 7 }                             -- back out
WoW.tick()
check(not ring.IsShown(), "back out: still hidden until a Show")
WoW.advance(1.1)
check(ring.IsShown(), "the ticker's Show wakes it")

--------------------------------------------------------------------------------
-- 6. Walking in: hidden counts only after it was seen shown on this visit.
--------------------------------------------------------------------------------
local walkIn, walkOut = P.STEPS[4], P.STEPS[5]
local fin, detail = walkIn.wait()
check(fin == false and detail:find("shown", 1, true), "shown: still waiting (" .. tostring(detail) .. ")")
WoW.pos = { 30, 0, 7 }
WoW.tick()
fin, detail = walkIn.wait()
check(fin == true and detail:find("hidden at 10.0 yd", 1, true), "then hidden: done, with the distance (" .. tostring(detail) .. ")")
check(walkIn.check(), "its check: hidden within 15")
walkIn.leave("done")
fin, detail = walkIn.wait()
check(fin == false, "a new visit, already hidden: not done (" .. tostring(detail) .. ")")
walkIn.leave("back")
fin = walkOut.wait()
check(fin == false, "walking out: hidden, still waiting")
WoW.pos = { 0, 0, 7 }
WoW.advance(1.1)
fin, detail = walkOut.wait()
check(fin == true and detail:find("40.0 yd", 1, true), "past 15: shown again (" .. tostring(detail) .. ")")
check(walkOut.check(), "its check: shown past 15")

--------------------------------------------------------------------------------
-- 7. The tooltip: the ring's own, Peacebloom's.
--------------------------------------------------------------------------------
local tip = P.STEPS[6]
check(tip.wait() == false, "no hover: waiting")
check(not tip.check(), "Done by hand with nothing seen: FAIL")
ring._test.disc:GetScript("OnEnter")(ring._test.disc)
check(GameTooltip:GetOwner() == ring._test.disc and GameTooltip:IsShown(), "hovering: the ring's tooltip shows")
-- No item data: FrameXML's accessor hides and answers false; the ring's tooltip stays hidden
-- (the callback passes the answer on: Codex, PR #154).
ring._test.disc:GetScript("OnLeave")(ring._test.disc)
WoW.noItemData[2447] = true
ring._test.disc:GetScript("OnEnter")(ring._test.disc)
check(not GameTooltip:IsShown(), "no item data: the ring's tooltip stays hidden, never blank")
WoW.noItemData[2447] = nil
ring._test.disc:GetScript("OnEnter")(ring._test.disc)
-- The item's own name on the first line, not just any tooltip of the ring's (Codex, PR #154).
local first = GameTooltip:CreateFontString(nil, "OVERLAY", "GameTooltipHeaderText")
rawset(_G, "GameTooltipTextLeft1", first)
WoW.itemCached[2447], WoW.itemNames[2447] = nil, "Peacebloom"
local fin2, why2 = tip.wait()
check(fin2 == false and why2:find("isn't loaded", 1, true), "the item's name not loaded: waiting (" .. tostring(why2) .. ")")
WoW.itemCached[2447] = true
first:SetText("")
fin2, why2 = tip.wait()
check(fin2 == false and why2:find("not \"Peacebloom\"", 1, true), "a blank first line: waiting (" .. tostring(why2) .. ")")
first:SetText("Peacebloom")
check(tip.wait() == true and tip.check(), "the step sees it")
tip.leave("done")
check(not tip.check(), "its observation goes with the step")
ring._test.disc:GetScript("OnLeave")(ring._test.disc)

--------------------------------------------------------------------------------
-- 8. Moving: done once the store holds a new place.
--------------------------------------------------------------------------------
local move = P.STEPS[8]
fin, detail = move.wait()
check(fin == false and detail:find("not moved", 1, true), "not moved yet (" .. tostring(detail) .. ")")
ring.opts.position.set(30, -100)
fin, detail = move.wait()
check(fin == true and detail == "saved at 30.0, -100.0", "the new place saved (" .. tostring(detail) .. ")")
check(store().pos.x == 30 and store().pos.y == -100, "in NodeRadarProbeDB.libcompass.pos")
move.leave("done")
check(not move.check(), "its observation goes with the step")

--------------------------------------------------------------------------------
-- 9. The lock, the sizes, the styles.
--------------------------------------------------------------------------------
P.STEPS[9].run()
check(ring.locked == true, "Lock locks it")
check(P.STEPS[10].check(), "locked, no grip: PASS")
ring._test.grip:Show()
check(not P.STEPS[10].check(), "a grip shown while locked: FAIL")
ring._test.grip:Hide()
P.STEPS[11].run()
check(ring.locked == false, "Unlock unlocks it")
P.STEPS[12].run()
check(near(ring._test.body:GetScale(), 44 / 52), "Small: scaled to 44")
P.STEPS[13].run()
check(near(ring._test.body:GetScale(), 60 / 52), "Large: scaled to 60")
P.STEPS[14].run()
check(not ring._test.rim:IsShown() and not ring._test.arc:IsShown(), "Plain: no rim, no arc")
P.STEPS[15].run()
local r, gr, b = ring._test.rim:GetVertexColor()
check(ring._test.rim:IsShown() and near(r, NR.Icons.YELLOW[1]) and near(b, NR.Icons.YELLOW[3]), "Yellow: the rim back, yellow")

--------------------------------------------------------------------------------
-- 10. The end: the final step, a Stop, the round left another way, a logout.
--------------------------------------------------------------------------------
local ticker = R.ticker
P.STEPS[17].run()
check(not ring.IsShown() and ring.Target() == nil, "final: hidden, no target")
eq(store().pos, nil, "final: the place reset")
check(R.ticker == nil and ticker.cancelled, "final: the ticker stopped")
WoW.advance(1.1)
check(not ring.IsShown(), "final: nothing shows it again")

local function startAgain(what)
    WoW.pos = { 0, 0, 7 }
    check(P.start(), what .. ": started again")
    FP.Steps.Run()
    check(ring.IsShown() and R.ticker, what .. ": running")
    return R.ticker
end

ticker = startAgain("Stop")
FP.Steps.Stop()
check(not ring.IsShown() and R.ticker == nil and ticker.cancelled, "Stop: ticker stopped, ring hidden")

ticker = startAgain("left")
ForeverProbeDB.steps.active = "SomeProbe/other"
WoW.advance(1.1)
check(not ring.IsShown() and R.ticker == nil and ticker.cancelled, "the round no longer running: the ticker cleans up")
ForeverProbeDB.steps.active = KEY
FP.Steps.Stop()

ticker = startAgain("logout")
WoW.fire("PLAYER_LOGOUT")
check(not ring.IsShown() and R.ticker == nil and ticker.cancelled, "logout: ticker stopped, ring hidden")

-- Nothing of the round goes to chat.
newChat()
startAgain("chat")
P.STEPS[9].run()
FP.Steps.Stop()
local chat = newChat()
check(#chat == 0, "nothing in chat (" .. tostring(chat[1]) .. ")")

done("test_probe_libcompass")
