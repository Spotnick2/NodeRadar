# NodeRadar on Forever: what the probe measures

`Tools/NodeRadarProbe` is a ForeverProbe module (`..\ForeverProbe\docs\GUIDE.md`). Its lines go to
the `/fp` console and `NodeRadarProbeDB.log`, never to chat.

## Running it

```powershell
pwsh Tools\deploy.ps1 -Probe         # NodeRadar, ForeverProbe, then NodeRadarProbe
```

In game: `/console scriptErrors 1`, `/reload`, then **`/fp steps nr release`** (NodeRadar's
release check, #3) and follow the panel. It needs a character with Herbalism or Mining, outdoors
near nodes, one full client exit along the way. End with `/reload`; the session reads the results
from `SavedVariables\NodeRadarProbe.lua`, `ForeverProbe.lua` and `NodeRadar.lua`.

## The `release` procedure (#3)

NodeRadar itself, end to end (docs/PLAN.md, "Release check, in game"):

| Step | Measures |
|---|---|
| 1–2 | NodeRadar on, a gathering tracking on; its settings, learned counts, the minimap skin, the gamepad |
| 3–5 | **Does the restore cost a global cooldown?** The probe's own toggle (NodeRadar's learning paused meanwhile, put back after, or at the next login): for 2 s after `SetTracking(i, true)`, Retail's GCD spell (61304), the tracking spell's cooldown, and action slots 1–12 that start a ≤ 1.6 s cooldown. Then: did you see a sweep? Decides `learn`'s default |
| 6 | NodeRadar learns an unknown name **by itself** (the line lists the unknown names it sees) |
| 7 | it learns one **by gathering** |
| 8–9 | a walk: NodeRadar's alerts counted (a secure hook on `Alert.Fire`); one per new node? |
| 10–11 | `/nr test`: the ring at the centre, with a screenshot; the skin named in the note |
| 12–14 | tracking off with a restore pending, as mid-experiment; `/reload`; NodeRadar restores it by itself (20 s) |
| 15–17 | cooldown set to 7 and the learned count noted; **a full client exit**; both read back, then the cooldown put back |

`/fp steps nr walk` is steps 1–2, 6 and 8–9 alone: NodeRadar learning a name by itself (learning on
for that step, the player's own setting put back after, a default kept a default) and the walk's
alerts.

The commands, for one-offs (`/fp nr` lists them):

| Command | What |
|---|---|
| `state` | build, the map's rect and scales, zoom, rotation, gathering tracking, vignettes |
| `under` | what `GetMinimapMouseover()` reads now, and its data's shape |
| `hover` | keep the blip under the cursor (names, cursor pixels, offset from the map's centre, geometry) |
| `point [soft]` | each coordinate convention at the kept blip: far point, at once, 0.1 s later; `soft` with the soft cursor on |
| `sweep [conv] [step] [soft]` | sample the whole map; names, where (the centre of their hits, from the map's centre), milliseconds |
| `radar [seconds] [soft]` / `stop` | a sweep every 0.3 s, logging names as they appear |
| `soft on\|off` | `Minimap:SetUsingSoftCursor` |
| `ping [dx dy]` | `Minimap:PingLocation`, at the kept blip by default |
| `vignettes` | every vignette the client lists |
| `sound [kit]` | `PlaySound(kit, "Master")`, MAP_PING (3175) by default |
| `ring` | v1's ring on the minimap, and `GetFileIDFromPath` of its texture |
| `toggle [gcd]` | gathering tracking off and on, sweeping each time; what vanished (`gcd`: and the global cooldown of the restore) |
| `pairs` | names paired with the game-object IDs in range; `ClosestGameObjectPosition` for each |

## The `ids` procedure (round 3, #7)

A sweep reads every named blip, so this measures three ways to tell gathering nodes from the rest.

| Step | Measures |
|---|---|
| 1–2 | Find Herbs or Find Minerals on; a soft sweep: every blip's name, position and **line colour** |
| 3–4 | **the owner's idea:** `C_Minimap.SetTracking(i, false)`, sweep, `SetTracking(i, true)`, sweep. Check: something vanished while off, and tracking came back on |
| 5 | is tracking back on; did anything else happen (a cast, an error, a cooldown)? |
| 6 | a 2–3 min walk with the soft radar: every `OBJECT_ENTERED_AOI` / `OBJECT_LEFT_AOI`, with a game object's ID from its GUID; each name paired with the IDs in range every time it was seen; `UNIT_SPELLCAST_SENT`'s target when gathering |
| 7 | the pairs, the AOI events by kind, `ClosestGameObjectPosition` for each ID in range |

Rounds 1 (`blips`) and 2 (`soft`) are gone from the probe; their results are below.

The conventions (`NodeRadarProbe.lua`, `CONVENTIONS`), each from the cursor's pixels: **`screen`**
(as is: measured in round 2), `center` (offsets from the map's centre in its units, what
`PingLocation` takes), `ui` (÷ the map's effective scale), `uiparent`, `centerpx` (centre offsets in
pixels), `bottomleft`, `topleft`, `unit` and `unittop` (0-1 across the map), `radius` (-1..1 from
the centre).

## Measured

### Round 1: `blips`, 1.60.1.70450 (owner's run, 2026-10-17, Valley of Trials, Find Herbs)

The map: 198×198 in its own units at (1907.8, 912.5), effective scale 0.640 (UIParent's too),
zoom 0, not rotating, view radius 233 yd. Tracking: Find Herbs is index 1 of 24 (spell 2383).

| Question | Result |
|---|---|
| What the mouseover reads over a blip | `{ type = 21, lines = { { leftText = "Wilted Peacebloom", type = 0, leftColor } } }`, plain (twice, two blips) |
| A convention that reads the blip with the cursor **off** the map | **None of the ten.** The far point read nothing, the blip read `nil` at once and 0.1 s later (two runs) |
| A whole-map sweep, cursor off the map | 0 names in 625 points, each convention, 1.5–2.5 ms |
| Sweeps while the owner hovered a blip (convention `screen`, the first, since none had passed) | **Found 2 names**: the hovered Wilted Peacebloom, first at (17, 17), and **Thazz'ril's Pick** (a quest object) at (−31, 73). 34 sweeps in 10 s, 4.0 ms average, 12.1 ms max; the mouseover read the hovered blip after every sweep; no flicker seen (owner) |
| The ride (radar, cursor off the map) | 257 sweeps, 1.9 ms average, **0 names** |
| Mount | **No mounts on the beta** (owner): step skipped |
| Vignettes | 0 |
| `PlaySound(3175)`, `PlaySound(8332)` | both willPlay true, both heard |
| v1's ring | `ping4` exists (file ID 131009); **`SetFrameStrata("HIGHLIGHT")` throws** (a draw layer, not a strata), so v1's ring never showed. The probe's Retry then hit a half-built ring (probe bug, fixed in round 2) |

**So:** `UpdateMouseoverAtPoint` works, but only while the hardware cursor is on the minimap. A
radar needs it to work with the cursor in the world. Round 2 measures
`Minimap:SetUsingSoftCursor(true)` (the gamepad soft cursor's switch, never called by Blizzard's
UI), which conventions place the point right (with the cursor on an empty part of the map), and
`Minimap:PingLocation` to mark a found node.

**For the port:** no mounted-only default (no mounts); the ring needs a real strata.

### Round 2: `soft`, 1.60.1.70450 (owner's run, 2026-10-17, Valley of Trials, Find Herbs, grouped with a second character)

Same map (198×198, scale 0.640). The owner hovered a Wilted Peacebloom at (−17.9, 21.3) from the
map's centre.

| Question | Result |
|---|---|
| The convention, cursor on an **empty** part of the map | **`screen`**: `GetCursorPosition`'s space, as is. The far point read nothing, the blip read the herb at once (not 0.1 s later: the hardware cursor takes the mouseover back by then). The other nine read nothing |
| The convention, cursor **off** the map, **`SetUsingSoftCursor(true)`** | **`screen` again, and it reads the herb at once and still 0.1 s later.** The soft cursor is what makes the point count without the hardware cursor |
| A whole-map sweep, cursor on the map / soft cursor | Both: Wilted Peacebloom ×33 hits, Burning Blade Medallion ×4, in 3.0 / 5.3 ms. The "where it is" check FAILED, but the probe's fault: it averages every hit of a name, and several Wilted Peaceblooms were on the map (the screenshot shows them right of the player; the walk found another at (65, −47)), so the average (18, −1) sat between them. The port must cluster hits into separate nodes |
| The player's own hover after the soft cursor | works (step 8) |
| Soft sweeps 3 times a second for 10 s while hovering | 33 sweeps, 4.0 ms average, 7.2 ms max; the hover read right after every one; no flicker (owner) |
| `Minimap:PingLocation(-17.9, 21.3)` | the ping showed **on the blip**, with its sound (owner, twice). `GetPingPosition` → (−0.0906, 0.1075): the offset ÷ the map's width. **The grouped second character saw it too**: a ping is sent to the group |
| A 70 s walk with the soft radar | 236 sweeps, 4.3 ms average, 27.4 ms max; 6 names (see below) |
| v1's ring with the `HIGH` strata | shows (owner) |

**What a sweep finds is every minimap blip with a name, not just nodes.** The walk logged Burning
Blade Medallion and Thazz'ril's Pick (two quests ready for turn-in, in the quest tracker), Karuzo
Loco (the grouped second character) and Drakuza Memphisto (the player, at the centre) besides
Stunted Silverleaf and Wilted Peacebloom. Other addons' pins (RestedXP's step arrow, HereBeDragons
icons) are frames, not blips, and never appear. The port has to tell nodes from the rest.

**So (#2 answered):** with `Minimap:SetUsingSoftCursor(true)` around a sweep of
`Minimap:UpdateMouseoverAtPoint(x, y)` in screen pixels and `C_TooltipInfo.GetMinimapMouseover()`,
an addon reads the minimap's blips with the cursor anywhere, at about 4 ms a sweep, without
disturbing the player's own hover. **For the port (#3):** turn the soft cursor on only for the
sweep; cluster hits into nodes; keep only gathering nodes; never ping by default in a group (it
goes to the group), or mark the node with our own ring at its position instead.

### Round 3: `ids`, 1.60.1.70450 (owner's run, 2026-10-17, Valley of Trials to Sen'jin, Find Herbs) (#7)

| Way to tell nodes from other blips | Result |
|---|---|
| **Turning gathering tracking off and on** (the owner's idea) | **Works.** From addon code, out of combat: `C_Minimap.SetTracking(1, false)` turned Find Herbs off (`MINIMAP_UPDATE_TRACKING` at once); a sweep 1.5 s later had lost **exactly the two herbs** (Stunted Silverleaf, Wilted Peacebloom) and kept the three quest lines. `SetTracking(1, true)` **casts Find Herbs** (`UNIT_SPELLCAST_SENT` spell 2383) and tracking was back on 0.1 s later; the herbs were back in the next sweep. No blocked action; the owner noticed nothing else |
| **Line colour** | **Useless:** every blip is `#ffd200` (gold): herbs, quest lines, town NPCs |
| **Object IDs** (`OBJECT_ENTERED_AOI` / `OBJECT_LEFT_AOI`) | **Nothing:** 0 events in a 4-minute walk past herbs, NPCs and boars. Whether the registration was refused isn't known: the probe registered before its saved log was bound, so a refusal only reached the console. So no pairs, and `ClosestGameObjectPosition` had no ID to try |
| **Learning names from gathering** (`UNIT_SPELLCAST_SENT`) | **Works:** Herb Gathering (2366) reports the node as its target, as the client names it: "Silverleaf", "Wilted Peacebloom" |

What a sweep reads, besides nodes: quest titles **and their objective lines** ("Carry Your Weight",
"- 0/8 Canvas Scraps", "Report to Sen'jin Village"), and **town NPCs** shown by the town trackers
("Lar Prowltusk", "Xar'Ti", "Vel'rin Fang", "Master Vornal"). The walk: 768 sweeps over 4 minutes,
3.6 ms average, 12 ms max, **in and out of combat** (boars), with no blocked action. Several names
can share one spot (a quest and its objective line).

**So (#7 answered):** a node is a name that vanishes when its gathering tracking goes off. The port
learns names, per name and once each: from gathering casts for free, and by turning the tracking off
and on when a sweep sees a name it doesn't know yet, out of combat. A name is the client's own,
localized and exact ("Wilted Peacebloom" is its own name), so nothing is hard-coded.

### Release check, run 1: `release`, 1.60.1.70450 (owner's run, 2026-10-17, Durotar, Find Herbs; Glass MiniMap and Leatrix Maps)

| Check | Result |
|---|---|
| **The restore's global cooldown** | **Yes.** After `SetTracking(1, true)`: the tracking spell's cooldown went active, and action slots 2, 3 and 4 started a ≤ 1.6 s cooldown (220 samples); Retail's GCD spell (61304) never did. The owner saw the sweep. So **`learn` ships off**: learning is by gathering, and by toggle only for players who turn it on (`/nr learn`) |
| The toggle | Find Herbs off and back on, `UNIT_SPELLCAST_SENT` 2383 at the restore; Silverleaf vanished and came back, eight quest lines stayed |
| NodeRadar learning by itself; the walk's alerts | **Never ran: every sweep was skipped.** NodeRadar's gamepad guard read `GamePadEnable`, which is **true on this keyboard-and-mouse client** with "Enable Gamepad UI" off (the owner's options). Fixed: the guard reads the Gamepad UI the way Blizzard does, `InputUtil.IsGamepadUIEnabled()`. Re-run as `/fp steps nr walk` |
| Learning by gathering | works: Silverleaf, Peacebloom, Earthroot |
| `/nr test` | the ring and the sound (owner), under Glass MiniMap |
| A `/reload` with a restore pending | NodeRadar restored tracking 1.2 s after the login (`UNIT_SPELLCAST_SENT` 2383), nothing left pending |
| **A full client exit** | the cooldown set to 7 and 3 learned names both came back; no NodeRadar failure |

### Release check, the walk: `walk`, 1.60.1.70450 (owner's run, 2026-10-17, Durotar)

- **The radar runs** with the gamepad fix: Gamepad UI false, `GamePadEnable` true, gamepad cursor
  false.
- **Learning by itself:** within 1 s it learned "A Solvent Spirit" (a quest) as **not a node**.
- **Alerts:** Peacebloom twice in 2½ minutes, once per node, no repeats (owner: yes).
- **Names carry escape codes** (`NodeRadar.lua`'s learned names). A node above or below the player
  reads `|TInterface\Minimap\Minimap-PositionArrows:…|tPeacebloom`: the position arrow's texture
  comes first, so it was a different name and pinged only once the player reached its height (the
  owner's "too slow"). Quest lines carry colours (`For Honor|cffffffff`, `- 0/1 … slain|r`). Fixed:
  `Scan.Plain` strips textures, atlases, colours and links; names saved before are cleaned at
  login; the export tool cleans too.
- **The cadence follows the speed** (the owner): about 2 yards between sweeps (0.29 s at 100%,
  0.48 s at 60%, 0.71 s at 40%, 0.2 s at most), and 2 s standing still. Later 4 yards (#11, "Memory").
- **The ring:** `Interface\Cooldown\ping4` draws in a black square (no additive blend), and isn't
  Blizzard's ping animation (owner). Replaced by the sonar (the owner's pick): two rings ripple out
  from the node and a glow stays on it for 3 s, green for herbs, gold for ore, from our own art
  (`Tools/make_media.py`) drawn additively. Not yet seen in game.
- **Respawns** alert like any new node. A node gathered by the player no longer counts as one
  blinking at the edge, so the next of its name within 20 s alerts.

### Memory: `memory` and `blipsize`, 1.60.1.70450 (owner's runs, 2026-10-18, Tirisfal) (#11)

The owner saw NodeRadar at 54 to 82 MB in the game menu's addon memory, with the game degrading;
its CPU there was 0.1 to 0.3%.

| Measured | Result |
|---|---|
| NodeRadar's memory, then a full `collectgarbage("collect")` | 3021 KB, **84 KB after**; a minute of play later, 85 KB after another: **no leak** |
| `C_TooltipInfo.GetMinimapMouseover()` at an empty point | **a table**, not nil: `dataInstanceID, lines, type`, one line; **2.5 KB a read**, empty or not |
| `Minimap:UpdateMouseoverAtPoint` | allocates nothing |
| One sweep (625 reads, step 8) | **2830 KB of garbage**; moving at 3 to 5 sweeps a second, about 10 MB/s. The minute's samples swung between 15 and 78 MB |
| Blip hit areas, sampled every unit (zoom 5 and 4: the same) | a **square**: a quest object (Tomb Weed, opened with spell 22810) 15 x 15; an NPC 25 x 25; a quest's objective area larger than 49 x 49. Herbs read 3 x 3 hits at step 8 in earlier rounds (Wilted Peacebloom, Stunted Silverleaf x9), so a node is **at least 17 units wide**. No herb was in view for an exact measure |

So the cost is garbage for the shared collector, which the per-addon CPU figure doesn't show.
Fixed (#11): a step of 14 (196 reads on a 198-unit map, a third of 625; it never misses a 17-unit
square at any offset) and about 4 yards between sweeps moving (0.57 s at 100%, 0.95 s at 60%,
1.43 s at 40%, 0.5 s at most), 2 s standing still: about a sixth of the garbage while moving.
The wider grid bridges a gap narrower than 14 units, so two nodes of a name side by side (26 units
apart) read as one and the second never alerted (Codex, PR #12): a cluster of several cells of a
name known to be a node is read again at a step of 7 (as fine as the old 8) and grouped anew,
however wide (a chain of three is as wide as a quest's area). A node on one cell costs nothing
more; a pair a few reads; a quest's area, or any name not known as a node, isn't read again.

### Sounds (owner, 2026-10-18, 1.60.1.70450) (#13)

Played from the Options page with `PlaySoundFile`: FileDataID **569006** (`Spell_Uni_SonarPing_01`)
and **7466154** (`12.0_UI_Alert_Tonal_Radar_Ping`, a 12.0 file) both play, as does NodeRadar's own
`Media\Sonar.ogg`. They're the page's Sonar ping, Radar ping and NodeRadar's sonar, beside the
minimap ping (kit 3175).

Later the same day the owner replaced NodeRadar's own synthesised sonar with six Pixabay sounds
(README, "Sounds"): Sonar, Radar blip, Deep-sea sonar, Bell chime, Notification, Sci-fi HUD ping,
converted by `Tools/import_sounds.py`. The sound became a dropdown, `WowStyle1DropdownTemplate`
with radio items, as Blizzard's AddOns list on this build (`Blizzard_AddOnList/AddonList.xml:126`);
the radio group stays as the fallback.

### Skill and Cultivation: `skill` and `cultivation`, 1.60.1.70450 (owner's runs, 2026-10-18, Durotar) (#26)

`skill` on an Orc herbalist (Herbalism 24/75, then 25 in the Barrens' Razormane Grounds), `cultivation` on a Tauren
without Herbalism.

| What | Measured |
|---|---|
| `C_SkillInfo.GetSkillLineInfoByID(182)` | plain, every field: `rank=24, modifier=0, maxRank=75, tempPoints=0, skillID=182, skillLineCategoryID=11`, the name and description. **Nil** for a profession the character doesn't have (186, Mining) |
| A skill-up | `SKILL_LINES_CHANGED` fired and `rank` read 25 at once |
| A node's world tooltip (`C_TooltipInfo.GetWorldCursor()`, hovering Silverleaf in the world) | two lines: `Silverleaf` (gold, `ffd200`) and **`Herbalism` in orange (`ff8040`)**: the profession line carries the node's difficulty colour, as in Classic. Silverleaf needs 1, the skill was 24: orange, Classic's band below +25 |
| A node above the skill (Mageroyal, Razormane Grounds, Herbalism 25) | the tooltip's `Herbalism` line **red (`ff2020`)**; gathering **refused**: `UI_ERROR_MESSAGE` type **291**, "Requires Herbalism 50", Classic's requirement. Earthroot (15) read orange at 25, and gathering it raised the skill to 26 |
| A herb gathered without Herbalism (the Tauren) | refused: `UI_ERROR_MESSAGE` type **290**, "Requires Herbalism" |
| Cultivation | the Tauren knows **20552** (`C_SpellBook.IsSpellKnown` true); **1312643 is not known**. Neither is known to the Orc |
| Its cooldown, out of combat at the cast | only the global cooldown: `isActive=true, isOnGCD=true, duration=1.5` (category 133, shared by both IDs) |
| Its cooldown out of combat, 3.5 min later | plain: **`duration=900`** (15 min), `isActive=true`, `isOnGCD=false`, category 2578, `startTime` about 4 s after the button (its 3 s cast) |
| Its cooldown in combat, 11 s after the cast (and again 3.7 min after) | `startTime`, `duration`, `modRate`, `activeCategory` **secret**; **`isActive=true` and `isOnGCD=false` plain**: a cooldown longer than the global one runs, readable as a boolean in combat |

So Forever keeps Classic's per-node requirements (type 291 with the level; type 290 without the
profession), the skill filter can read the skill plainly, and Cultivation's state is readable everywhere as
"on cooldown" = `isActive` and not `isOnGCD` (both plain in combat, where the durations are secret).

### A blip's map coordinates: `coords`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#27)

The conversion is HereBeDragons-Pins' minimap drawing inverted (`HereBeDragons-Pins-2.0.lua`): the
blip's offset in the map's own units x `C_Minimap.GetViewRadius()` / the map's half-width = yards,
up is north and right is east, the zone map's y grows southward, each axis over its own side of
`C_Map.GetMapWorldSize`.

| What | Measured |
|---|---|
| `GetViewRadius()` outdoors | zoom 0 **233.3**, 3 **133.3**, 5 **66.7** yards (HereBeDragons' table: 466.7, 266.7, 133.3 across) |
| indoors | zoom 0 **150**, 2 **90**, 5 **25** (HereBeDragons: 300, 180, 50 across) |
| The map's half-width | 99 units (a 198-unit map), at every zoom |
| North-up, Earthroot seen 60 yd away | predicted (46.76, 45.77), the player stood at (46.82, 45.96) to gather it: **7.5 yd** |
| North-up, Peacebloom seen 136 yd away | predicted (44.28, 45.33), stood at (44.34, 45.26): **4.0 yd** |
| Rotate Minimap | **Forever's Options have no such setting** (owner); `rotateMinimap` read `"0"` throughout. The rotating case wasn't measured |
| The map | Durotar (1411, 5287 x 3525 yd) outdoors and inside a building alike |

Within reach of the node both times (a gather is cast from about 5 yards), from a sweep whose grid
is 14 units (33 yards at zoom 0): the conversion is right.

### Blizzard's waypoint marker: `waypoint`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#29)

Our user waypoint on the nearest node (NodeRadar's `Scan.MapPosition`), then super-tracked.

| What | Measured |
|---|---|
| Setting it from addon code | `C_Map.CanSetUserWaypointOnMap(1411)` true, `C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(...))` **true**, `C_SuperTrack.SetSuperTrackedUserWaypoint(true)` took; no `ADDON_ACTION_*` |
| The navigation frame | `C_Navigation.GetFrame()` present, `HasValidScreenPosition` true, `GetDistance` followed the player in (93, 66, 11 yd), `WasClampedToScreen` true when the node was behind |
| **The on-screen marker** | **not drawn as Retail draws it**: the screenshots and the owner see the waypoint's pin on the minimap and no marker with a distance. Yet `SuperTrackedFrame` (Blizzard_QuestNavigation, loaded) **is shown** while the waypoint is super-tracked (`waypointframe`, 3 s after Set, the node 11 yd ahead). The first run's reads all said hidden whatever the state (a Lua 5.1 `and` dropped `IsShown`'s value, Codex on #39). Nothing else on that screenshot (its one small square is Decursive's, the owner). Forever removes the In-Game Navigation option (`Blizzard_SettingsDefinitions_Frame/Camelot/InterfaceOverrides.lua`: `AdjustInGameNavigationSettings` is empty) |
| Arrival, standing on the node | nothing visible, no `NAVIGATION_DESTINATION_REACHED` |
| The events, ours | `USER_WAYPOINT_UPDATED` inside `SetUserWaypoint` (synchronous); `SUPER_TRACKING_CHANGED` **after** our setter returned, or not at all (it's a `UniqueEvent`) |
| The player's own waypoint (Ctrl-click on the world map) over ours | it replaced ours, `USER_WAYPOINT_UPDATED` and `SUPER_TRACKING_CHANGED`, and it was **not** super-tracked |
| Clearing: the waypoint first | the waypoint gone, but `IsSuperTrackingUserWaypoint` and `IsSuperTrackingAnything` still **true** (twice in this run, and again by the old final cleanup after the reload) |
| Clearing: the tracking first, then the waypoint | both false: the order to use |
| Across a `/reload` | the waypoint and its super-track both kept; right after the reload, no navigation frame yet (`GetFrame` nil), `HasValidScreenPosition` true, the distance from before |
| Across a logout | not measured |

`/console showInGameNavigation 1` (the hidden option's CVar) brought no marker back either (owner).

So on Forever the user waypoint works but draws no marker on screen: #29's first choice is out
unless Forever turns the navigation on. **Superseded in part by `marker` (2026-10-19, below):** with
`showInGameNavigation` at 1, Blizzard draws the distance ("22 yds") at the spot, and the navigation
frame follows the node across the screen: an anchor for a marker of our own.

### Item icons, first round: `icons`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#28)

Glass MiniMap on, its map 198 x 198 units at an effective scale of 0.64, zoom 0 (233 yd radius).

| What | Measured |
|---|---|
| **A herb's hit area** (Earthroot x7, Peacebloom x1; every unit over ±30) | a **square of 25 x 25** sample points every time: 625 hits, the box full, all four corners. Never a disc, never another size. The 17 of #11 was a lower bound |
| Its centre against the drawn dot | **within about 2 units**. Our crosses (4 x 1 units) were too small to see in game: the owner saw only the boxes (note at the first: "it's a blue square not a red cross"), and the boxes sat around the dots (yes, three times). Zoomed in, the screenshots show a red + inside each dot, drawn over it, on the dot's centre for some and 1 to 2 units right and below for others (a fixed piece of the dot's art would sit the same in every dot). The dot is about 8 units across, a third of the box |
| Its centre against the sweep's grid | off by up to 5 units (+4 +2, +3 -5, +2 +3), about 12 yd at this zoom: the grid's centroid isn't a position to draw on |
| Overlapping hit areas | another blip's line (a quest's objective area, "Legging It") under the same point didn't change the herb's square: hits are by name |
| Two nodes of a name, a node at the rim | not met (one group every time, none at the rim) |
| A second zoom | **not measured**: the zoom read 4 when the step saw it, and 0 again by Measure. Glass MiniMap resets the zoom when the player moves (owner), so a measure has to follow the zoom at once. #11 found a quest object's square the same at zoom 5 and 4 |
| The cost | 3721 reads per blip; 2 blips in 97 ms, 3 in 154 ms: **about 13 µs a read** |
| **A node below the player** (the owner stood on top of it) | `\|TInterface\Minimap\Minimap-PositionArrows:0:0:0:0:16:32:0:16:16:32\|tEarthroot`: a 16 x 32 file, its **lower half** (texels 0-16 by 16-32). The minimap drew a small white **downward** triangle under that node's dot, inside its hit area. (The procedure's step asked for a node above; it takes any arrow) |
| A node above | not met (the step was done by hand); presumably the upper half (`0:16:0:16`), not seen |
| `C_Item.GetItemIconByID` for the 40 NODE_INFO items (enUS) | **all 40 answered, the 37 uncached too**, the same file IDs as `C_Item.GetItemInfoInstant`'s icon (Mageroyal 785: 133436; Copper Ore 2770: 134566) |

So a node's blip answers over a fixed 25-unit square around its dot: one edge per axis, found by
halving inside the grid's 14-unit bracket, places it within about 2 units; and the icon needs no
item cache. Whether the 1-2 units are the dot's own offset or our rounding waits for marks big
enough to see (the icons themselves).

### Item icons, second round: `iconcheck`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#28)

NodeRadar's icons on (`Icons.lua` as committed), Glass MiniMap on, then the stock map for four steps.

| What | Measured |
|---|---|
| Icons over the dots, standing still | yes (owner); the screenshot shows each node's item icon where its dot was, no dot beside one |
| Hovering an icon | Blizzard's tooltip as without icons: `GameTooltip`'s first line read the node (`Earthroot`, with its arrow escape), the owner said yes. The icons are mouse-through |
| Standing on a node | the 12-unit icon covers the player's arrow; **acceptable** at this size (owner) |
| **A node above the player** | `\|TInterface\Minimap\Minimap-PositionArrows:0:0:0:0:16:32:0:16:0:16\|tSilverleaf`: the file's **upper half**, drawn as a small white **upward** triangle above the dot. With the icon on, it shows just above the icon's top edge: "barely but yes" (owner). No chevron of our own |
| Right after a zoom (to 4), running, turning while running | the icons on their dots (owner, three yes); the screenshots agree |
| Indoors | no nodes in view there, no icons: nothing to compare |
| **A gather** (Earthroot) | its record **2.6 yd** from `UnitPosition` at the cast (north +2.5, west +0.6), within gathering reach. A flipped axis would put it tens of yards off: the first value is north and the second west, as HereBeDragons-2.0 has it |
| **The cost**, the same loop for 60 s each | icons off: 105 sweeps, 30677 reads (292 a sweep), 67 MB allocated by all addons (640 KB a sweep), worst sweep 11.7 ms. Icons on: 86 sweeps, 25560 reads (297 a sweep), 56 MB (653 KB a sweep), worst sweep 9.0 ms. So **about 2% more per sweep**, within the noise of two rides (fewer sweeps the second time: a slower ride) |
| **The stock map** (Glass MiniMap off) | the map 198 x 198 units at the same scale and zoom: Silverleaf x2 and Earthroot, each **a 25 x 25 square**. The probe's red crosses (the measured centre) are visible here, on each icon's centre; the icons on their dots there too (owner's yes; note "blue square not red cross" for the boxes, as in round 1) |
| The setting put back | `icons` back to the player's default (nil) after the reloads |

So the icons sit on their nodes standing, zooming, running and turning, cost nothing noticeable, and
leave Blizzard's above and below arrows visible; the 25-unit square holds on the stock map, which is
also 198 units here, so whether it scales with a map's size is still unknown.

### Glass discs around the icons: `glass`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#41)

LibGlass-1.0 minor 11 as Glass MiniMap loaded it. Each look is a disc built as Glass MiniMap's `Ring.AddDisc`
builds one (`disc_small`, the icon inset 18% and masked round), a child of NodeRadar's icon frame.

| Look | Owner |
|---|---|
| A: 18 units, clean (Glass MiniMap's), the icon 12 | yes |
| B: 22 units, clean, the icon 14 | yes |
| C: 15 units, clean, the icon 9 | yes; note: "i think we can have an optional size" |
| D: 18 units, pearl | yes |
| E: 18 units, clean, no shadow | yes |
| The best | note: "honestly at this size, it doesn't change much, I'd probably take the minimap setup by default" |
| Running with A | the discs stayed on their nodes (yes) |

The screenshots: every look builds and follows its icon; the glass reads as a thin ring round the
icon, and at these sizes the presets and the shadow are hard to tell apart. Blizzard's above and
below arrows still show at the disc's edge. Two observations, not explained yet:
- In the running screenshot the two Silverleaf showed as Blizzard's dots, not icons, 0.7 s after
  the step listed both as icons. The two were about 33 units apart, near the "crowded" distance (36).
- In the plain screenshot, two nodes that had just come into view were still dots: they hadn't been
  measured yet, which is expected.

### Bronze rings around the icons: `bronze`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar, Blizzard's minimap) (#41)

Glass MiniMap off. Each look is Blizzard's round minimap button as LibDBIcon lays it out (`MiniMap-TrackingBorder`
136430 and `UI-Minimap-Background` 136467, the icon masked round with `TempPortraitAlphaMask`), scaled to the icon.

| Look | Owner |
|---|---|
| F: the icon 12 (the ring about 22 units) | yes |
| G: the icon 10 (the ring about 18) | yes |
| H: the icon 14 (the ring about 26) | yes |
| The best | unsure; note: "same as the other, make it a choice" (a size setting) |
| Running with F | the rings stayed on their nodes (yes) |

The screenshots: every ring is centred on its node, the icon round inside it, the same bronze as the
minimap's own border. **The ring hides Blizzard's arrow for a node below the player**: the plain
screenshot shows the downward triangle under three nodes (Earthroot, two Peacebloom), and with any ring
on they're gone. The upward triangle above a node above stayed visible at F's size. So with a ring (or
a large icon) the height has to be drawn by us. No icon blinked in the running screenshot.

### NodeRadar's own icon frames: `styles`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#41)

The #41 build: `iconStyle` and `iconSize`, Glass MiniMap on, then off for the last steps.

| What | Measured |
|---|---|
| Following the minimap, Glass MiniMap on | glass, medium (read back: `glass 12`); each disc on its node (yes) |
| Glass small and large; bronze small, medium and large; no frame | each read back as set (`glass 10`, `glass 14`, `bronze 10`/`12`/`14`, `plain 12`); right at every size (yes, yes) |
| Our arrow | shown for a node below (Peacebloom, bronze): the screenshot shows a small downward triangle under each ring of a node below, an upward one over a node above. The owner answered "unsure" so the screenshots would decide; asked after: "if it's the mini-arrows next to the nodes they are ok" |
| Hovering a framed icon | Blizzard's tooltip as without icons (`Peacebloom` with its arrow escape); yes |
| A dimmed node | none in view (skipped); Blizzard's minimap step later showed Mageroyal dimmed |
| The rim | the framed icon faded out at the edge (yes); the step was done by hand, its wait never saw an icon below 0.95 alpha |
| **The Options page** | **it overflows** (owner's note): from "Each icon's frame" down, the page draws past the Options window's bottom. Fixed after the run: the page scrolls (GlassPanel's `UIPanelScrollFrameTemplate` recipe); the owner checked it in game: fixed |
| The cost, 60 s each on one loop | off: 102 sweeps, 270 reads and 670 KB a sweep, worst 14.8 ms. Glass: 104 sweeps, 264 reads, 699 KB, worst 11.7 ms. Bronze: 97 sweeps, 253 reads, 682 KB, **worst 100.8 ms**: one spike, the rest as the others; the owner's computer was likely downloading something then: not NodeRadar's |
| Following the minimap, Glass MiniMap off | bronze, medium (`bronze 12`), on their nodes (yes) |
| Settings put back | `icons`, `iconStyle`, `iconSize` back to the player's (nil) |

### The compass, first round: `compass`, 1.60.1.70450 (owner's run, 2026-10-18, Durotar) (#29)

A draft ring under the screen's centre, its arrow at `bearing - GetPlayerFacing()` toward one of #28's
records, the bearing from `UnitPosition` as `atan2(-east, north)`.

| What | Measured |
|---|---|
| **`GetPlayerFacing()`**, the minimap's arrow pointed by the owner | north 6.215, west 1.658, south 3.244, east 4.736 rad: **counter-clockwise from north**, 0 to 2π, each within 0.1 of 0, π/2, π, 3π/2 |
| Across north | 6.238 → 0.420 between two polls: it wraps at 2π, as expected |
| The bearing to a record | Silverleaf at 3.05 rad (south), 72.7 yd; facing it (the node above the arrow on the minimap) read 3.04: **0.01 rad apart** |
| **The arrow, the node ahead** | at the ring's top (yes) |
| **The arrow, the node on the left** (off by +1.43 rad) | on the ring's left side, pointing left (yes; screenshot) |
| **The walk** to the node following the compass, then a gather | 72.7 yd at the start, 72.0 yd walked in a straight line (start to gather), the record 1.0 yd from the player at the cast: the distance and the record hold over 70 yards |
| Led to the node | yes (no note on the draft's look) |
| `UnitOnTaxi` on a flight | **not measured**: the flight was skipped, and the landing step read false at once (a flaw of the step: it didn't wait for a flight) |

So `atan2(-east, north) - GetPlayerFacing()` (counter-clockwise from straight ahead) points the compass
right, and #28's records are good to a yard or so at 70 yards. The flight stays to measure.

### The compass, second round: `compass2`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

NodeRadar's own compass, the alerted-node design, with the icons off.

| What | Measured |
|---|---|
| The ring after an alert | up 0.0 s after it when the node was measured at once (146-186 yd off), 5.2 s once; it pointed at the node (yes) |
| **The ring vanishing** | gone 124, 135, 143 and 128 yd from its node, 1 to 18 s after the alert: right after a zoom in (the owner: "it vanished"; the node 143 yd off fell past the shrunk view, its record dropped at the rim, and the design dismissed the target), and among Peacebloom (likely a clump's merged centroid missing the record twice) |
| Riding to it by the ring | led there (yes); gone at 14.9 and 15.0 yd |
| The 60 s timeout | gone at 60.0 s, twice |
| A click on the ring | reached the world (yes) |
| Edit Mode, combat | nothing odd, no error (no, no) |
| A flight | not measured (Orgrimmar: no node in view) |
| The cost, the compass alone | 103 sweeps in 60 s, 262 reads a sweep, worst 12.4 ms: the icons-off cost |
| **The owner's verdict** | "it does not necessarily point to the closest herb and also vanishes with herbs on the minimap"; a skip for a node out of reach, later |

So the compass now points at the nearest gatherable record, chosen again every sweep (docs/PLAN.md).

### The compass, third round: `compass3`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

The nearest-gatherable-node compass, the icons off. 18 target changes logged with every candidate's distance.

| What | Measured |
|---|---|
| **The nearest** | every change picked the nearest candidate (Silverleaf 78 over Peacebloom 79 and Silverleaf 143; Earthroot 105 over Peacebloom 112 and Silverleaf 133; Peacebloom 135 over Earthroot 146); the owner: it points at the nearest node (yes) |
| After a gather | on to the next nearest (yes) |
| Riding, gathering by the ring alone | no flicking between two, nothing odd (no) |
| **A zoom in** (to 4) | no node left in the shrunk view, so no record and no ring (the screenshot: no dot on the minimap either); the owner: the ring wasn't on a node in view (no, as there was none) |
| A clump of one herb | still useful (yes) |
| Within 15 yards | hidden at a Peacebloom, shown again walking away |
| The look | the screenshot: a green ring for a herb, "78 yd", the arrow on its side toward the node |
| A flight, the cost | skipped (round 2 measured the compass alone at the icons-off cost) |

So the compass points at the nearest gatherable node and moves on as the player gathers. A zoom in
leaves it nothing to point at until nodes are in the smaller view: it follows the minimap, as the
icons do. (The probe's shown/hidden lines read "-1.0 yd": a `t and bearing()` in its logging kept
one value; fixed after the run.)

### The compass's look, first round: `compasslook`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

Glass drafts over NodeRadar's own target (LibGlass minor 11, as Glass MiniMap loaded it): a disc, the
node's item icon masked round in the middle, Blizzard's triangle on the rim, the distance in a small
glass pill under it.

| Look | Owner |
|---|---|
| Today's green ring (comparison) | the screenshot: the green ring, "115 yd" inside, the triangle on its edge |
| A: a glass disc 96, the icon, a pill | yes; note: "we could try to make the ring to the size of the icon and put the arrow outside the ring?" |
| B: A with Glass MiniMap's ring art (`ring_rim`, `ring_dark`) | yes; note: "that one looks nice" |
| C: a glass disc 72 | yes; note: "smaller is better, less clutter" |
| **The best** | **C** |
| Riding with A | readable (yes) |

The screenshots: all three read well over the ground; on C the triangle sits on the glass right
beside the icon. Next: a disc just around the icon, the arrow outside it, with and without Glass
MiniMap's ring art.

### The compass's look, second round: `compasslook2`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

Glass discs just around the node's icon, the arrow orbiting outside, the distance pill under it; the
disc takes the mouse for the item's tooltip.

| Look | Owner |
|---|---|
| D: 44 units, the icon 30, Glass MiniMap's ring art | "i like it but the arrow is on the pill" (pointing behind, the arrow orbits down onto the pill: the screenshots); "a bit weird with the white around the outer of the ring" (that art's light edge at this size) |
| E: the same, the plain glass rim | yes |
| F: 36 units, the icon 24 | "the size should be an option"; "F seems to have rough edges" (the small disc textures below ~40 units) |
| The best | "D or E seemed fine" |
| The item's tooltip on hover (`GameTooltip:SetItemByID`, FrameXML's accessor) | the item's (yes) |
| A click on the disc | **didn't reach the world**: the disc takes the mouse for the tooltip (the owner clicked on it, not beside it). `Frame:SetMouseClickEnabled(false)` with `SetPropagateMouseClicks(true)` (both in the dump) should keep the hover and pass clicks through: to measure |
| Riding with D | readable (yes) |

So: E's rim, the disc just around the icon, the arrow outside it with the pill clear of its orbit, a
size option (not under ~44 units), the tooltip on hover with clicks passing through.

### The compass's look, NodeRadar's own: `compass4`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

The built look: the item icon in a disc framed as the icons are, the arrow orbiting outside, the
distance in a pill below, the tooltip on hover with the disc taking mouse motion only.

| What | Measured |
|---|---|
| Glass at medium, small, large | each read back (`glass medium`, `small`, `large`); right (yes, yes). The screenshots: the icon in the glass disc, the arrow outside it, the pill below, all scaling together |
| Bronze, the icon alone | read back (`bronze medium`, `plain medium`); right (yes). **But their pills were empty** in the screenshots: the text is only written when the whole-yard distance changes, and a look switched to with the same distance never got it. Fixed after the run (a look switched to resets it; a regression test) |
| The item's tooltip on hover | "Silverleaf, Crafting Reagent, Sell Price 10" above the disc (the screenshot); the item's (yes) |
| **Left and right clicks on the disc** | reached the world (yes): `SetMouseClickEnabled(false)` with motion on |
| **A camera drag started on the disc** | the camera turned (yes) |
| Pointing behind (the node -3.0 rad) | the arrow at the bottom, clear of the pill (yes; the screenshot) |
| Edit Mode in and out, combat | no error, nothing odd (no, no) |
| Riding | readable at a glance (yes) |

### The compass refined: `compass5`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

Our own art (a shadow, a dark lens, a greyscale rim tinted pearl or bronze, a 25-degree arc and a
white outlined triangle turning with the bearing, a fixed capsule), no LibGlass.

| What | Measured |
|---|---|
| Pearl at medium, small, large; bronze; no frame | each read back (`glass medium`, `small`, `large`, `bronze medium`, `plain medium`); liked, each right (yes, yes). The screenshots: the lens dark behind the icon, the pearl rim bright on top, bronze muted, no frame the lens alone; the capsule always filled |
| Four headings | ahead 0.01 rad, left 1.61, behind-right -2.36, behind -3.05: the arrow at the top pointing up, at 9 o'clock pointing left, at the bottom pointing down, its arc on the rim beneath it; arrow and arc together, clear of the capsule (yes). The diagonal's screenshot came after the turn on to behind (taken at the next step's completion) |
| **The triangle at a slant** | 44 px wide by 44 tall, near equilateral: around 0.5 rad its three corners look alike and it reads as pointing sideways (the pearl-medium screenshot). Straight up, left and down read right. A narrower triangle is the fix |
| Bright ground, a dark wall | readable on both (yes) |
| A far node (153-180 yd) | the three digits fit the capsule (yes) |
| The tooltip | "Earthroot" (the screenshot); the item's, the look unchanged (yes) |
| Clicks and a camera drag on the icon | reached the world (yes; "You need to be closer to interact" twice in the log, the right-clicks on the world) |
| Edit Mode in and out, combat | no error, nothing odd (no) |
| Riding | readable at a glance (yes) |

### A yellow frame: `yellow`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#50)

| What | Measured |
|---|---|
| **Blizzard's tracking dots' colour** | two Silverleaf dots, the icons off, a 4K JPEG at native resolution: the yellow pixels' median (173 of them) RGB (222, 178, 40), the brighter half's (234, 190, 28). Each dot is a lit yellow disc with a darker ring and a yellow rim. Taken as `{ 0.92, 0.75, 0.11 }`, the lit yellow |
| Our ring at the provisional `{ 1, 0.82, 0 }` | rendered (249, 211, 3) in the same spot: a touch brighter and greener than the dots; the owner found it a match at every size (yes). The measured value went in after the run (closer to the dots, a little more orange) |
| Yellow at small, medium, large | read back (`yellow 10`, `12`, `14`); each on its node, the ring around the icon, the dark edges holding on the orange map (the screenshots) |
| The height arrow on yellow | Silverleaf above: our arrow above the ring, clear of it |
| The compass's rim yellow | `yellow medium`; liked (yes): yellow on top, darker below, as pearl and bronze |
| **The narrower arrow** (30 px base) | at 0.52 rad (ahead-left) and -2.48 (behind-right) it points clearly along the slant; the owner: yes at the slants. Ahead-right and behind-left were passed by hand (their screenshots show the arrow straight ahead and straight behind, read right) |

### Choosing herbs and ores: `track`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar, Herbalism 38) (#47)

| What | Measured |
|---|---|
| The sub-pages | **Herbs and Ores under NodeRadar** with a +/− (the screenshots), each full on its first visit (yes, yes): `RegisterCanvasLayoutSubcategory` as measured by the siblings |
| The lists | 28 herb items and 12 ore items in enUS. Herb items share their node's name (Peacebloom gives Peacebloom), so the herbs' rows read the same named or not; the 12 ore rows all had the item's name (Copper Ore, ...) |
| What smart chose at 38 | Silverleaf, Peacebloom, Earthroot followed; the 25 above 38 skipped (Mageroyal 50 on); ores untouched (no Mining). The owner: right (yes) |
| A herb skipped (Silverleaf) | its icon dimmed and the compass left it (hidden, no other node) at once (yes); with Blizzard's dot, its record gone and only the dot (yes); tracked again, its icon back at the next sweep |
| The four presets | each set the list as computed at 38, waited for and logged; the checkboxes followed (yes) |
| **Smart off, then on** | off: logged. On: the step was passed by hand and answered no; its screenshot shows the list re-applied (skill-ups only) but the Smart box unticked, and smart read off: most likely clicked twice (on, then off, which keeps the list). Round 2 logs every toggle |
| A node's tooltip in the world | not seen: Next can't be pressed while hovering a node (the owner's note). Round 2 reads it itself |
| The owner's verdict | "looks perfect in the settings"; "do a few columns instead of a long list" (done: three columns, a tooltip per row); the full test of skipping needs the live game's node density |

### Choosing herbs and ores, round 2: `track2`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar, Herbalism 38) (#47)

| What | Measured |
|---|---|
| Herbs and Ores in three columns | every row one line, the skills coloured (red past 38, white on Ores without Mining); names fit (yes) but three cut short at 112: Khadgar's Whisker, Mountain Silversage, Lesser Bloodstone Ore (the screenshot). Widened to 140 after the run |
| A row's tooltip | Goldthorn: "Goldthorn 170" in red (the line read back); Thorium Ore's two veins at 245 and 275 (yes) |
| **Smart off, then on** | each click logged once: `SMART false (was true)`, `SMART true (was false)`; on, the box ticked and the list re-applied (yes). Round 1's "no" was two clicks |
| **A node's own tooltip** | Silverleaf (needs 1) at Herbalism 38: the name gold, then "Herbalism" in **yellow (1.00, 1.00, 0.00)**: 37 past its requirement, in the classic yellow band (+25 to +50). The tooltip colours by difficulty, as Classic; the grey line (+100) is still unseen |
| Icons and dots side by side after a layer change (the owner's screenshot, outside the procedure) | two dots about 23 map units apart by the player, under the 25-unit square a node is measured by: probably the known crowding limit (README), not the layer. `/fp nr icons` (new) dumps each blip with its nearest record, each record and each failed measure, for the next time. Its first runs (#219, the dots gone by then): every blip matched within 1.1 to 1.9 units, no failed measure; a Silverleaf that spawned between two dumps was measured by the second (1.9 units off its blip). The same load logged `RegisterEvent MINIMAP_PING` refused as unknown, never before (#217, #218 clean; the client unchanged since 10-16): unexplained, the probe's ping log only |

### Dots left unmeasured: `/fp nr icons`, 1.60.1.70450 (the owner, 2026-10-19, Durotar) (#28, #47)

The owner saw dots beside icons, some by the player's arrow, and a dot closer than the compass's
target. Two dumps:

| What | Measured |
|---|---|
| Run #219 (no reasons yet) | a Silverleaf blip at (-18.5, -8.0), 6 grid cells (matched nodes: 8 to 16), no record within 34.7 units, its measure failed 5 s before; another, 75 units out, failed too: not by the player's arrow, so not the arrow |
| **Run #220, re-measured with reasons** | two Silverleaf blips at (-25.5, -71.0) and (-29.0, -36.0), 35 apart on y: **"crowded: its name again past the top"** and **"... past the bottom"**. `edge` read one point 24 out: that lands inside the neighbour's 25-unit square (24 + 12.5 > 35), though a 10-unit gap lies between them |
| The fix | `edge` steps out by 4 to the first point that doesn't read the name, then halves (docs/PLAN.md, "Measuring a blip"; Codex to consensus): squares 30 and 35 apart measured offline on their exact centres. To check in game: such pairs get icons, and the compass points at them |

### The compass after a gather: `gather`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#29)

The owner's video (2 fps) before the fix: the ring showed the next node as the gather landed, hid half
a second later, came back about 3 s on, as the loot window closed (the herb's dot measured anew at
the player's feet, the nearest, within 15 yards). With its dot left out while it lingers:

| What | Measured |
|---|---|
| The ring every 0.25 s for 6 s after a gather | **0 of 24 samples hidden**: on the next node (an Earthroot) throughout, the loot window open from 0.50 s to the end; the owner: it stayed (yes). Offline before the fix, the same procedure read 19 of 21 hidden |

### Moving the compass: `compassmove`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#57)

First by hand ("alt-drag works in game"), then the round:

| What | Measured |
|---|---|
| Alt over the compass | the grip up, the icon's tooltip gone under it; "Drag to move" over the compass while Alt is held, gone when it's let go (yes) |
| A drag | dropped at (-341.1, 337.8): saved and anchored there |
| **After a `/reload`** | anchored at the same (-341.1, 337.8); where it was left (yes) |
| **Past the right edge** | the screen 2133.3 units wide here: saved at 1028.7, exactly 2133.3 / 2 - 38 (the footprint's half-width at medium): fully on screen (yes), "under the smart bars, but yes": Glass Action Bars' bars drew over it there (a higher strata than the compass's; left as is) |
| Alt let go mid-drag | it stopped following the mouse (yes) |
| Locked, Alt held | no grip |
| `/nr compass reset` | works (the owner, tried before the round; the round's step was passed before the command). The put-back, the same `place()` with the spot cleared, brought it home too: `anchored CENTER 0, -160` |

### LibCompass-1.0's ring on a fake target: `libcompass`, 1.60.1.71139 (owner's run, 2026-12-02, Orgrimmar's Cleft of Shadow) (#143)

The compass moved into the embedded library LibCompass-1.0 (#143, PR #154). On 71139 the scan
finds no positions, so NodeRadar's own compass never shows in play: the round made its own ring
from NodeRadar's embedded copy (commit `1b8c014`, minor 1, `ready` 1, media
`Interface\AddOns\NodeRadar\Libs\LibCompass-1.0\Media\`), set up as NodeRadar's (bronze, medium,
`near` 15, an item tooltip), pointed at a spot 40 yards ahead, re-`Show`n every second as the sweep
would. Run #794, 17 steps; no Lua error (Bugsy); a follower in the party throughout.

| What | Measured |
|---|---|
| The look | the ring under the character, Peacebloom's icon, the arrow straight ahead, "40 yd" (yes; the screenshot as compass5's) |
| Turning, keyboard only | the arrow kept to the spot: 138° off ahead at 33 yd, drawn behind and to the left (yes) |
| Walking in | hidden at 13.8 yd |
| Walking out | shown again past 15 yd: every later step logged it shown at 24.2 yd. The step itself was ended by hand at 11.8 yd (its check failed: the owner read it as "it hides at the destination") |
| The tooltip | Peacebloom's item tooltip above the ring (the owner's own screenshot, at 24 yd). The step's check failed only because the ring was still inside 15 yd then: no ring to hover |
| Clicks through | a right-drag over the ring turned the camera (yes) |
| Alt-drag | saved at (125.0, -158.3), then (19.4, -134.4) |
| Locked, Alt held | the grip shown 0 times (yes) |
| Sizes and styles | small (scale 0.846), large (1.154), plain (no rim, no arc; the lens, icon and pill kept), yellow: each as asked (yes) |
| Done | the store cleared, the ring hidden, the ticker stopped |

So the library draws, points, hides and wakes, tooltips, drags and locks as NodeRadar's own ring did
on 70450. NodeRadar's choosing (freshness, snoozes, the party) is offline-tested only.

### The navigation frame as an anchor: `marker`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#61)

The technique tested: put the user waypoint on a node, set `showInGameNavigation` to 1, and anchor
our own art to `C_Navigation.GetFrame()` (Blizzard's marker could be hidden by hooking
`SuperTrackedFrame.UpdateAlpha` to alpha 0). Our gold square anchored to that frame, our waypoint
on the nearest node:

| What | Measured |
|---|---|
| `showInGameNavigation` | already **1** when the round started (not 0: something had set it before, another addon or the waypoint round's `/console`); `C_CVar.SetCVar` -> true; put back to 1 |
| Blizzard's own drawing | with the option at 1, **Blizzard's distance text ("22 yds") under our square**, no marker icon in the screenshot ("i see blizzard's distance") |
| **Our square on the frame** | out in the world at the node's spot, 22 yd ahead (the compass read 20 yd to the same Silverleaf); "close, not right on it", "very close": the pin has no height and the spot is projected at the player's, so on uneven ground it's off by the slope |
| **Turning** | the square moved across the screen with the node (from -99 to +263 units) and stayed on it (yes) |
| Behind | `WasClampedToScreen` true, the square held at the screen's edge (1054, -97) (yes) |
| 102 yd away | clamped at the screen's bottom (-53, -587): the node was off screen; "doesn't look like it" (no) |
| Setting it | `SetUserWaypoint` -> true, super-tracked; the first read's distance (644 yd) was stale, the navigation updating a moment later |

So a marker on a far node is possible on Forever: our own art on `C_Navigation.GetFrame()`, at the
player's height, following the camera, clamped at the edge. Its price: the
player's map pin and tracked quest are borrowed (NodeRadar has kept off them so far), the option
must be 1, and Blizzard's distance text shows unless hidden.

### Snoozing, the minimap button: `snooze`, 1.60.1.70450 (owner's run, 2026-10-19, Durotar) (#46)

| What | Measured |
|---|---|
| The button | registered (LibDataBroker, LibDBIcon minor 56); **taken by Glass MiniMap Bar** (yes) |
| Its tooltip | the owner's screenshots: "NodeRadar", "The compass has no node now", then "The compass: Silverleaf, 149 yd", the click hints. LibDBIcon shows it on its own `LibDBIconTooltip`, not `GameTooltip`: the round's check read the wrong one (passed by hand; fixed after) |
| **The key binding** | Key Bindings > NodeRadar, bound and pressed: snoozed (0 to 1), the compass from a Silverleaf at 48 yd to one at 99 yd, one icon dimmed; the chat line said for how long (yes) |
| The menu's compass toggle | unticked, reopened: "The compass is off"; ticked back (yes) |
| Right-click | the Options page open |
| The menu's snooze | **not seen**: the step was passed by hand 1 s after it began ("unsure"), and the next found 0 snoozed |
| The AddOns compartment | hidden by Glass MiniMap: not tried |
| `/reload` | the snooze gone after it (0 snoozed) |
| Esc closing Options | opens the game menu: Blizzard's (`SettingsPanelMixin:TransitionBackOpeningPanel` toggles the game menu after any close, unless Edit Mode is up), whoever opened it |

### Icons that turned back into dots: `/fp nr icons`, 1.60.1.70450 (the owner, 2026-10-19, Razormane Grounds) (#28)

Two Silverleafs about 32 units apart: icons, then two dots after a fight, icons again, dots again
after the player climbed a rock (the owner wondered about the height arrows). The dump with the dots
showing:

| What | Measured |
|---|---|
| The sweep | **one** Silverleaf blip at (-11.5, -38.5), **21 cells** (two nodes' worth: one is about 8 to 16), no record near it |
| Measured on the spot | "crowded: its name again past the right": the walk from a centroid between the two reads into the second |
| An Earthroot in the same sweep | its height arrow ("below") and its record within 1.6 units: the arrows aren't the cause |

So the pair's squares, a few units apart, came out of the sweep as one blip from some spots, its
centroid between them: both records missed (8 units from the centroid) and dropped, and the
merged blip couldn't be measured; moving changed the grid's alignment and split them again. Fixed
by covering (docs/PLAN.md, "Then covered"): a record stays while a blip of its name has a cell in
its square, and a covering blip isn't measured. To check in game: the same spot, moving around and
fighting, the two icons stay.

### Never a yellow dot: `/fp steps nr nodots`, 1.60.1.70450 (the owner, 2026-10-19, Durotar) (#67)

| What | Measured |
|---|---|
| Overlap counts (`/fp nr twice`, the whole map at step 4, 2,401 reads) | every name read **at most once** at a point ("Silverleaf at most x1", "Peacebloom at most x1"); whether two dots overlapped in view then isn't known |
| At the spot chosen, before the reload | 4 records (3 Peacebloom, 1 Earthroot), each within 0.4 to 1.6 units of its blip, 0 provisional, 0 unexplained. The nearest pair of a name was 42 units apart (two blips): **no merged pair was in view** |
| Right after the reload, standing still | the same 4 records at once, 0 provisional; the owner: each shows an icon, no yellow dot (yes) |
| Riding three minutes | 0 of 181 reads with a provisional icon (every node measured before the next read); no herb or ore dot without an icon away from the edge (the owner: no; "some nodes never blipped") |

So nothing regressed for lone nodes, and nothing was left unexplained while riding. The merged
pair itself (the owner's two Silverleafs, one 21-cell blip) is still to be seen in game: its peel
is covered offline only (`test_nodots`: pairs on x, y and the diagonal at four grid phases).

### The skill in the minimap's tooltip: `/fp steps nr tooltip`, 1.60.1.70450 (the owner, 2026-10-19, Durotar, Herbalism 42) (#62)

| What | Measured |
|---|---|
| The client's strings | `ITEM_MIN_SKILL` "Requires %s (%d)"; `Enum.TooltipDataType.MinimapMouseover` **21** (as the plan assumed) |
| The skill lines | Herbalism (182): name "Herbalism", rank 42, modifier 0, plain; Mining (186): **nil** (no profession: "absent", red) |
| Holding on an Earthroot, 10 s | the tooltip `Earthroot` (its height arrow inline), then `\|cffffff00Requires Herbalism (15)\|r`: **yellow** at 42 (27 above, the yellow band); 5 sweeps under the cursor, the line missing in **0 of 11** reads; the owner: it stayed on the herb with its line (yes) |
| Clicks, zoom | a ping and zooming in and out: no Lua error, nothing blocked (no); `NodeRadar.failures.tooltip` nil |
| An ore | **never on the minimap without Mining** (the owner: no Find Minerals, no ore dot), so the "absent" red line can't show there; it's a fallback. The ore screenshot caught the client's own **world** tooltip for a Copper Vein, "Requires Mining" in red with no number (anchored at the default spot, not the cursor): not ours |

Round 2 (the owner, 2026-10-20, Razormane Grounds, Herbalism 42): **the red line seen**. One
hover over a Silverleaf and a Mageroyal side by side: the tooltip `Silverleaf` / `Mageroyal`, then
`|cffffff00Silverleaf: Requires Herbalism (1)|r` (yellow at 42) and
`|cffff2020Mageroyal: Requires Herbalism (50)|r` (**red**, above the skill), one line per distinct
node with its name, as planned; the owner: yes; `failures.tooltip` nil.

Round 1's step 2 passed on a unit's tooltip (Master Gadrin's coloured "Press F6" line) and its
ask was skipped; the probe now counts only a whole coloured line ending in the skill's number
(rev 2). The red a player does meet, a node above the skill, is covered offline only
(`test_tooltip`): none was in view.

### Indoors and out: `/fp steps nr cave`, 1.60.1.70450 (the owner, 2026-10-20, the Razor Hill inn, Herbalism) (#63)

| What | Measured |
|---|---|
| The swap | **4 of 4** (in, out, in, out) fire `MINIMAP_UPDATE_ZOOM` with **no `Minimap:SetZoom` call**; `IsIndoors()` turns first (seen by a per-frame poll in the same frame 3 times, 0.1 s before the event once), `GetZoom()` at the event |
| Each mode's zoom | kept apart: in at 0 (as left indoors), out at 0; after zooming to 5 inside, the next visit came in at 5 and went out at 0 |
| NodeRadar | each swap's event called `Alert.Reset` (`NodeRadar.lua:206`): the next update a **silent baseline**, every time. The tester's missed pings on the way out (cause (a) in the plan); no node was in view at a swap to see one missed (the owner: too far from nodes) |
| The player's zoom | **31** events, each after a `SetZoom` call (wheel and buttons, a call a level); a `SetZoom(5)` at 5 fired **no** event |
| The view radius | indoors 150, 120, 90, 60, 40, 25 at zoom 0 to 5; outdoors 233.3, 200, 166.7, 133.3, 100, 66.7 (as #27) |
| The rest | no held step, no stale gap (updates every 2 s standing, 0.6 s moving); two Silverleaf fires outdoors, a rise with no drop |
| Rows | only Silverleaf, outdoors, its height arrow inline, `leftColor` ffd200 (48 second reads): **grey not measured**, no node in or near the inn |

### NodeRadar's marker in the world: `/fp steps nr world`, 1.60.1.70450 (the owner, 2026-10-20, Durotar, Herbalism 42) (#61)

| What | Measured |
|---|---|
| The stars | shown on the node's spot (Silverleaf, 144 yd: the navigation's distance 144.48, ours 144.4); the owner: "close but not exactly on it" (the spot at the player's height). In the screenshots **too small and faint**: a speck at 140 yards, a small teal star at 16-18 |
| **Blizzard's own marker** | with `showInGameNavigation` 1 and our waypoint super-tracked, **a small gold diamond** on the spot, its distance ("142 yds") under it: more than the first round's distance alone |
| NodeRadar's point | equal to `C_Map.GetMapPosFromWorldPos(instance, CreateVector2D(north, west), map)` of the record within 0.0001 and 0.0009 (map percent): the vector is (north, west), as HereBeDragons reads it |
| **A churn (fixed)** | riding, NodeRadar cleared and set its waypoint **every sweep** (about 0.6 s): the target's point, recomputed from the moving player, differed by more than 1e-6 each time. Each set restarted the settling, so the stars blinked. Standing, none. Now the point is kept while the target is the same record |
| A switch, two nodes as far | the navigation frame moved 0.01 to 0.12 s after a new waypoint (8 switches, churn included); the stars at 0.30 to 0.55 s; the owner: no flash at the old node |
| The player's pin | Ctrl-click on the world map: `USER_WAYPOINT_UPDATED` (ours forgotten), then the map's own super-track off; theirs kept 7 s, untouched. Removed: NodeRadar's back 4 s later (the next sweep), on the same node |
| Combat, the map | a fight (5 casts) and the map: no `ADDON_ACTION_BLOCKED` or `_FORBIDDEN`, no error (the owner) |
| A reload, a logout | both: at load no saved point (**the clear at logout stuck**) and no waypoint; `NAVIGATION_FRAME_CREATED` 2.0 s after the load (reload), 8.2 s (logout); the stars back. `NAVIGATION_FRAME_DESTROYED` as the UI unloaded |
| The CVar from 0 | 0, then the marker on: 1, NodeRadar to put back 0; the stars at once |
| Super-tracked by something else | 0 of 469 s (no quest accepted: both quest steps skipped, so the auto super-track is still unmeasured) |
| Far (100 yd) | "too far to see the node due to terrain" (unsure) |

### Marker occlusion trial (owner's beta feedback, 2026-10-20) (#61)

The owner accepted the revised sparkle animation. A subsequent trial hid the stars whenever
`C_Navigation.GetTargetState()` returned `Enum.NavigationState.Occluded`, retaining the waypoint
and checking for visibility again while hidden. The owner reported "no sparkles at all, just the
blizzard diamond". The gate was removed and the accepted sparkle version redeployed.

This is a failed visibility trial, not a measured clear/blocked state comparison: no raw state
values or Lua errors were supplied. It is consistent with the gate rejecting the projected
waypoint throughout the test, but does not establish why or prove the API always reports occlusion.
Before another attempt, capture the state in both views; the waypoint's height still differs from
the gathering object's on uneven terrain.

### What the stars can know about seeing the node: `/fp steps nr sight` (70450, 2026-10-21) (#61)

Durotar, Razormane Grounds, a Silverleaf each time; the owner's answers and the screenshots.

| Measured | Result |
|---|---|
| `C_Navigation.GetTargetState()`, held 10 s in each view | `Occluded` in every one: a clear view at 50 yd (21 of 21), behind a rock wall at 39 yd (19 of 19, and 20 of 20 for the crest step, the same spot), a node up on a rise at 57 yd (20 of 20). On a 300-sample walk: `Occluded` 248, `Invalid` 50, `InRange` 16. **Not the node's line of sight.** Every view was on sloping ground, where the marker's point (at the player's height) is under the hillside, so it may track that point's visibility; unmeasured on flat ground |
| `UnitPosition("player")`'s height | 0 (no height): nothing gives the player's height, or the node's |
| A waypoint's z (`UiMapPoint.CreateFromCoordinates(map, x, y, z)`) | stored and read back (0, 200, -200), but Blizzard's marker stays at the same screen point (1028, 927) and `GetDistance` at 74.5 for each: **the navigation ignores z**, and its distance is horizontal |
| How far a node draws | a Silverleaf left view at 114 yd (the owner's Gone): the model isn't culled before the radar's range |
| The minimap's height arrow | "above" for a node 50 yd up a slope: the arrow is relative to the player, so it fires on any slope. The stars there were short of the herb, at the player's height (corrected 2026-10-21: the owner's screenshot at 37 yd) |
| The owner, clear view at 50 yd | couldn't see the herb itself, the stars on its spot (the screenshot: small, faint, on open ground) |
| The owner, behind the rock | the node hidden, the stars drawn on the rock face |

So no client signal tells whether the node is in sight, or how high it stands above the ground
under it. The approach step (the arrow's threshold) gave nothing: no height to set it against, and
its record drifted to a farther node.

### Soft-interact nameplates on herbs and ores: `/fp steps nr plates` (70450, 2026-10-22) (#78)

Durotar, Razormane Grounds; Silverleaf and Peacebloom; 855 samples, every half second.

| Measured | Result |
|---|---|
| The CVars | all set and read back: `softTargetInteract` 1 -> 3, `SoftTargetIconGameObject` 0 -> 1, `SoftTargetNameplateInteract` 0 -> 1, `SoftTargetInteractArc` 0 -> 2, `SoftTargetInteractRange` 10 -> 60, `nameplateGameObjectMaxDistance` 30 -> 60 (`SoftTargetInteractOnlyInRange` and `...RangeIsHard` already 0). Still as set after a `/reload` |
| How far | a node's plate appeared at 15.4-15.6 yd and went at 15.3-15.7 yd, every time, with the range at 60: **about 15 yards, whatever the CVars** |
| How many | **one object plate at a time: the soft target's.** Two Silverleafs in view at 33 yd: no plate. Other interactables compete for it: a Prickly Pear Fruit (Durotar's cactus) took it once, the game's gear icon over it |
| Reading it | `UnitName` on the plate's unit and on `"softinteract"` reads the node's name (Silverleaf, Peacebloom); `UnitIsUnit(plate unit, "softinteract")` is true; `UnitExists("softinteract")` is **false** for a game object (true for an NPC); `UnitIsGameObject` true |
| The height | a star of ours anchored to the plate's `BOTTOM` (parented to `UIParent`) sat on a Silverleaf up a slope at 15 yd: the owner, "yes", and the screenshot: the plate is on the object, at its height |
| The plate's alpha | 0.3-1.0 on a node's plate (fading in as it appears, among others); the rock view was beyond 15 yd, so occlusion is unmeasured |
| `PLAYER_SOFT_INTERACT_CHANGED` | never fired, though the target changed (plates added and removed): use `NAME_PLATE_UNIT_ADDED` / `_REMOVED` |
| Combat | not measured (the fight ended before the probe's poll saw it) |
| Taint | no `ADDON_ACTION_BLOCKED` / `_FORBIDDEN` |

So the soft-interact plate marks the node exactly, height included, but only the one the game
targets and only within about 15 yards: where the compass hides.

### Which interact CVars the plate needs: `/fp steps nr ablate` (70450, 2026-10-22) (#78)

A Peacebloom at 14.3 yards, its plate shown with the plates round's six CVars set. Each one put back
alone to the owner's value for two polls, the plate looked for, then ours set again (the plate back
each time).

| Put back alone | The plate |
|---|---|
| `softTargetInteract` 3 -> 1 | **gone** |
| `SoftTargetIconGameObject` 1 -> 0 | **gone** |
| `SoftTargetInteractRange` 60 -> 10 | **gone** (14.3 yards is past 10) |
| `SoftTargetNameplateInteract` 1 -> 0 | kept |
| `SoftTargetInteractArc` 2 -> 0 | kept (facing it) |
| `nameplateGameObjectMaxDistance` 60 -> 30 | kept |

The marker claims the three it needs, and only those.

### The marker's first run: the CVars overwritten after login (70450, 2026-10-22) (#78, PR #79)

The owner's first runs of #78's marker: no stars. `NodeRadarDB.softCVars` read all three claims
`cancelled`, and `Config.wtf` held none of them (the game's defaults). NodeRadar had set them at
`PLAYER_LOGIN`; a moment later the client put its own values back, and the `CVAR_UPDATE` that fired
was taken as someone else's change. Another addon's source says the same of these CVars on this
client: synced settings can arrive after `PLAYER_LOGIN` and overwrite an addon's, so it sets them
again at `VARIABLES_LOADED` and `PLAYER_ENTERING_WORLD`. The marker now waits 5 seconds after
entering the world before it writes or judges anything. The exact timing is unmeasured: the
`softmark` round reads the claims after a reload and a full exit.

For the next marker run, NodeRadarProbe saves NodeRadar's CVar decisions in
`NodeRadarProbeDB.markerLog` (claim, restore, or give-up with the reason and value).
Its existing `cvarlog` records the client calls and `CVAR_UPDATE` events. Both
logs are in NodeRadarProbe's SavedVariables after a full exit.

The 2026-10-22 12:54 softmark run started with all three claims already
cancelled (`1 / 0 / 10`); every subsequent claim was skipped for that reason.
The probe had only set the already-enabled marker to true. Its setup now turns
the marker off and on explicitly so a fresh round clears those cancellations.
This run does not establish what originally cancelled them.

The 2026-10-22 13:00 saved run (#475, softmark revision 2) did claim all three
settings and recorded stars on Silverleaf at 11.8 yards. The near and slope
questions were answered yes. In step 9 the probe deliberately disabled the
marker during combat; completing that step by hand bypassed its callback that
would enable it again. The marker stayed off and restored its CVars after combat.
Revision 3 restores that temporary toggle independently of the current step,
keeps the pending restore across reloads, and clears combat state between rounds.
Offline regression checks cover Done, Skip, and stopping the round in combat;
the revised procedure still needs an in-game check.

The 2026-10-22 19:30 saved run (#481–482, revision 3) recorded Peacebloom's
stars at 14.0 yards (near, answered yes) and 10.3 yards (slope, unsure).
The owner's note says the sparkles require facing directly through the node,
rock or not; the rock sample had no plates, so it does not establish occlusion.
Skipped-node and combat steps were skipped; the saved round is at step 10.

This run identifies a cancellation cause: at 397541.30 all three settings were
restored by NodeRadar at logout with their claims retained, then all three were
cancelled by delayed CVAR_UPDATE events for those restored values. Login at
397564.91 kept those cancellations. The earlier 377411.90 logout shows the same
sequence. The marker now suspends claim judging from PLAYER_LOGOUT until the
next login's settling window finishes. A regression reproduces the delayed
events and checks that claims survive and are reapplied at login; client
verification of this fix is still pending.

The next saved run (#495–498, 2026-10-22 22:32) confirmed near and slope
placement on Silverleaf at 12.2 yards; the rock sample held its plate at 14.2
yards, but the combined visibility question was answered no (no occlusion
conclusion). Skipped-node and combat checks were skipped. Settings remained
cancelled after reload and full exit. This time the logout restores at 408377.38
retained claims, but CVAR_UPDATE at 408389.41 cancelled them in the next load,
before PLAYER_LOGIN. The guard now starts at file load, not PLAYER_LOGIN; its
regression delivers those pre-login events before checking login reapplication.

The owner also reported Find Herbs off on returning to the game. `softmark`
does not call SetTracking, and saved `NodeRadarDB.learn` is false. Existing logs
show herbs enabled after login but do not identify an earlier disabling caller.
The passive `cvarlog` recorder now includes SetTracking/ClearAllTracking caller
stacks and gathering-state snapshots at load, login, entering world, logout, and
MINIMAP_UPDATE_TRACKING. It never changes tracking. Cause remains unconfirmed.

The underlying waypoint-anchor approach was already implemented and tested in
NodeRadar #61 (the marker/world/sight rounds above, October 19–21): stars at
144 yards, incorrect height on slopes, and no usable node-visibility signal.
PLAN.md records its replacement by #78. Repeating that approach alone would
repeat a known limitation. Reference-addon comparisons are kept in local notes.

### Combined beacon implementation (2026-10-22; appearance accepted in game)

Following the owner's request, the distant marker is now a readable pulsing
column with node name, approximate distance, and the minimap's above/below hint.
The exact close-range stars suppress it when a qualifying plate appears.
This reuses #61's measured camera-following anchor with explicit height
uncertainty; it does not claim a solution to the terrain or occlusion limits.
See PLAN.md, "Combined marker", for ownership and acceptance criteria.
The offline suite and mutation checks cover behavior; no live screenshot or
in-game success is implied by those checks.

The owner's first combined-marker screenshot confirmed a visible Peacebloom
beacon at about 90 yards, with the compass also showing 90 yards. Feedback:
too large at that distance, needs distance scaling and animation, and no
duplicate distance readout. The revision uses independently twinkling/drifting
stars, scales the art with distance, fades from 45 to 60 yards, and releases
navigation outside 60 yards. The label keeps the name and height hint only.
The owner subsequently confirmed this was "quite an improvement" in game.

The next visual pass follows the owner's six-second FFXIV video (2026-10-18
23-12-09): a compact group of diagonal white flares over pale teal vapor, with
quick flashes and a slower dissolve. Both markers now use three staggered
wisps that drift upward, expand, and fade; the approach stars occupy a compact
ellipse. Range, distance scaling, ownership, and the nearby handoff are unchanged.
The vapor texture is generated by Tools/make_media.py. The owner confirmed
that this final vapor-and-sparkle appearance works in game and approved committing
it to the PR. Offline checks cover its lifecycle; this acceptance does not establish
terrain occlusion or remove the known approximate-height limitation.

### Party addon messages: `/fp steps nr party` (70790, 2026-11-05) (#83)

The owner's two accounts on one install: Drakuza (Herbalism 46) and Kalizo (no gathering
profession), grouped, one following the other. The round ran in **both** windows at once, so
each side both sent and listened: a two-way run, not the planned one-way one. Prefix `NRProbe`.
Result codes from `ChatConstantsDocumentation`: 0 success, 3 `AddonMessageThrottle`, 5 `NotInGroup`.

- **Registration:** `C_ChatInfo.RegisterAddonMessagePrefix` returned 0 on every load, both clients.
- **Delivery:** `PARTY` works both ways, about 0.2 to 0.3 s after the send. **Every send that
  returned 0 arrived, in order, no duplicates** (62 of 62 one way; the same the other).
- **The throttle:** at two a second, the first 18 or 19 sends returned 0, then every other send
  returned **3**, and **a 3 is lost for good** (none of 25 arrived): no queue. A burst of five right
  after: one 0, four 3. So about a 10-message allowance refilling at one a second.
- **The echo:** each sender's listener receives its own `PARTY` and `RAID` messages, `sender` equal
  to its own `GetUnitName("player", false)`. From the other character, `sender` equals that
  character's `GetUnitName(unit, false)` from the roster (`party1`, `raid1`/`raid2`), exactly:
  `"Name Surname"`, a space, no realm. `UnitName(unit)` splits it into name and surname (for the
  player too). Same realm only; another realm's form unmeasured.
- **Same spot:** the two characters side by side read `UnitPosition` 0.40 north and 2.80 west apart
  (2.83 yards: their real separation), instance 2991 on both. Coordinates agree across the two
  clients.
- **Transitions:** across the sender's `/reload`, no message of the old session came after one of
  the new. Messages sent while the **receiver** was loading all arrived at once when it finished,
  in order. Leaving the group: the sender's sends returned **5** and were lost. Re-inviting, the
  inviter saw itself grouped 6.6 s before the other did; its sends in that window returned **0 and
  were lost**. Delivery resumed within a second of the other's `GROUP_ROSTER_UPDATE`.
- **Combat:** `InChatMessagingLockdown()` false in and out of combat on both; sends in combat
  returned 0 and arrived (one side in combat receiving too).
- **Raid:** after converting, `RAID` and `PARTY` both returned 0 and both arrived, each on its own
  channel: `PARTY` still works inside a raid.
- **Sizes: not measured.** The four size sends came right after the burst: all returned 3. Re-run
  with `/fp steps nr partysizes` (sent alone, 3 s apart, after 15 s quiet).
- No Lua error, no secret, no failure.

**For the design (docs/PLAN.md, "Party nodes"):** the 1 s gap holds the send rate at the refill
rate; a 3 must leave the state untouched (as planned), the next sweep retries. A rejoin can lose a
snapshot that returned 0, so the heartbeat (10 s) is what heals it. `seq` stays as cheap insurance:
order held here, but one run proves no guarantee. The roster set by `GetUnitName(unit, false)` and
the echo by the player's own are confirmed.

`partygeo` and `partyplate` haven't run yet (no record on either account).

### Party sizes, the main's geometry, the plate without Herbalism (70790, 2026-11-05) (#83)

`/fp steps nr partysizes` (from the herbalist, after 15 s quiet, each send alone 3 s apart), then
`partygeo` and `partyplate` on Kalizo (no gathering profession).

- **Sizes:** all four sends returned 0 and arrived. 255 bytes: byte for byte. **256 bytes: returned
  0 but arrived cut to 255** (the last byte gone, on the echo too): over 255 fails silently. An 82-byte
  payload with a non-ASCII name (`Ærendæl Çağdaş Ünsal-Ångström Ñoño Žižek Šćepanović`): intact. The
  empty snapshot (`1|<session>|1|0|`, 17 bytes): received.
- **Geometry with no tracking** (Shen'dar Highlands, 56 samples standing, riding at 7 yd/s, zoom 5
  and 0, outdoors, "indoors", outdoors again): `UnitPosition` (four values, instance 2991),
  `C_Minimap.GetViewRadius`, the minimap's size (198) and `Scan.Where()` were readable in every
  sample, never secret, never nil. View radius 233.33 at zoom 0, 66.67 at zoom 5. It didn't change
  at the "indoors" spot, so that spot likely wasn't a minimap indoors (#63 measured the real swap):
  the indoor radius without tracking is unmeasured, and the drawing reads it live anyway.
- **The plate without Herbalism:** with the marker's three CVars, a Silverleaf got the soft-interact
  plate: `nameplate1`, `UnitName` "Silverleaf", `UnitIsGameObject` true, `UnitIsUnit(unit,
  "softinteract")` true (`UnitExists("softinteract")` false, as with Herbalism). Nothing visible
  over the herb (the owner's "no", the screenshot agrees): the plate exists but draws no name. That's
  all the marker needs: its stars are its own frame anchored to the plate. The CVars were put back.
- The screenshot's HUD read "Layer: 3": the realm has layers. Grouped characters were on the same
  instance; different layers remain unmeasured.

### Party nodes in game: `/fp steps nr partylook` (70790, 2026-11-05) (#83)

Kalizo (no profession, `partyNodes` on, its own `icons` **off**) with Drakuza (Herbalism,
`shareNodes` on, Find Herbs) following, Shen'dar Village.

- **Drawn:** two Peacebloom from Drakuza's snapshots (seq 39, 4.6 s old) on Kalizo's minimap, in
  the minimap's own look (glass with Glass MiniMap), each with the blue pip on its upper right. The
  owner: yes, and in the same spot as on the herbalist's minimap. Each frame's anchor equals the
  offset expected from `UnitPosition` and the view radius to 0.1 px (77.4 yd north, 26.1 west; 47.4
  south, 84.9 east). The screenshot agrees.
- **Gone at the gather:** the snapshot without the gathered node (seq 50) arrived about 0.1 to 0.25 s
  after the node's last sighting (inferred from the sender's age: the round's wait started after the
  owner came back).
- **Gone on leaving the group:** the list empty within 0.6 s of `GROUP_ROSTER_UPDATE`.
- **The restyle wasn't seen with an icon:** the herbs had left the list (Drakuza rode off or picked
  them) during the icons toggle and `iconstyle yellow`/`auto`, so that step's yes had nothing to
  show. Covered offline (test_share: restyled with icons off).
- No error, failure, secret or taint on either client.

### Party nodes' step 2: `/fp steps nr partyguide` (70790, 2026-11-06) (#83)

Kalizo (no profession, `partyNodes` on; the round turned its `compass` and `marker` on and put them
back) with Drakuza (Herbalism, `shareNodes` on, Find Herbs) riding ahead. The complete run
started 12:15:36 (an earlier one was stopped from the panel, its settings put back).

- **The compass:** its target a party Silverleaf (`party true`, item 765) at 184 yd, the ring
  shown with the herb's icon and the distance. The owner: the arrow points at the herb.
- **The stars:** at 7.4 yd, `Marker.Nearby()` true and `Share.Near` true, the ring hidden (within
  `Compass.NEAR`, as designed); the screenshot has the star over the herb. The owner: yes, and no
  beacon.
- **The sonar:** one `Alert.Sonar(75.78, -2.89, "herbs")` in a 22.6 s window, for a Peacebloom
  Drakuza's alert had just found; no second call. The owner: the green ripple at that herb, at about
  the same time. The delay after the message wasn't logged.
- **The beacon: not shown.** At 20.9 yd from the party target, `beacon shown false, waypoint ours no`;
  the decision log's reason in range was `navigation unavailable`, so the target was fresh and in
  range but our user waypoint was never placed. The owner's yes had a note, "it only sparkles at 15
  yards or less": they saw the stars, not the beacon. `Far.Reconcile` places the waypoint only when
  the slot is free (no user waypoint, nothing super-tracked) and the navigation CVar is claimed;
  which of those held wasn't logged: `partybeacon`, below.
- No error, failure, secret or taint.

### Why the beacon didn't show: `/fp steps nr partybeacon` (70790, 2026-11-06) (#83)

The owner's hunter (Mining, Find Minerals on) receiving the druid's herbs, Thendal Grove. The
compass on a party Peacebloom at 20.8 yd (own nodes first: no ore of its own in view).

- **The slot was taken by a quest:** `IsSuperTrackingAnything` true, `IsSuperTrackingQuest` true
  (quest 92463), the user waypoint false; no corpse, content, map pin or vignette. The navigation
  frame present, valid, 150 yd away and **clamped** to the screen edge. `free()` false, so
  `Far.Reconcile` never claimed the navigation CVar (`showInGameNavigation` stayed 0,
  `farNavigation` nil) nor placed the waypoint: `want` set (map 2521, 0.4464, 0.2094, party
  Peacebloom), `ours` none, reason `navigation unavailable`. The same at the second read 12 s later.
- **Who super-tracked it:** a levelling guide addon. The screenshot has its gold arrow at the top
  centre, labelled with the guide's step and "149yd", the clamped navigation frame, pointing at
  that step's quest turn-in. The owner answered "no" to "is a quest tracked?": they hadn't tracked
  one themselves. So with such a guide running, the quest slot is never free, and the beacon, which
  never takes the slot from someone else (docs/PLAN.md, "Free"), never shows, for a local target
  as much as a party one. Not a step-2 defect. The partyguide run's missing beacon was the same:
  its beacon screenshot has the guide's arrow too, on its own step at 84 yd.
- `want`'s point agrees with the minimap's coordinates (the player at 44.3, 21.0; the herb 20.8 yd
  away at 44.6, 20.9).
- No error, failure, secret or taint.

### 70862: the mouseover can't be pointed: `/fp steps nr health`, 1.60.1.70862 (the owner, 2026-11-07, Ratchet, Herbalism 98) (#90)

The radar went blind with the client update. Gates all passed (enabled, tracking on, skill read,
no combat, no taxi, no failure), yet every sweep read 0 blips with herb dots on the minimap.
Hovering a dot with the real mouse still showed its tooltip, our skill line included. The round's
reads, cursor and point compared:

- **The real cursor on the minimap:** every read, at the cursor or 30 units away, with the soft
  cursor on or off, returned what lay under the real cursor (a quest marker in one run,
  Stranglekelp in the next), whatever point `Minimap:UpdateMouseoverAtPoint` was given.
- **The real cursor off the minimap:** with the soft cursor on, the herb's point given in six
  spaces (`GetCursorPosition`'s, UI units, map-local in units and scaled, normalised 0..1,
  centre-relative), after `Minimap:UpdateBlips()`, and read a frame later: all **nothing**. A full
  sweep: 0 blips.
- The 70862 API dump is identical to 70790's for these functions (Blizzard's documentation too).
  Stanzilla/WoWUIBugs#894 (someone else's report of the same thing): "This is intentional and an
  unwanted interaction. The API will be removed entirely in a future update ... Minimap is off
  limits."

So from 70862 `UpdateMouseoverAtPoint` does nothing: the minimap's mouseover is resolved only
under the real cursor. NodeRadar stops sweeping from that build (`API.Blind`, `NR.BLIND_FROM`).
The way back is to move the minimap under the cursor (#91), measured in its own round.

### 70888: still not pointed: `/fp steps nr health`, 1.60.1.70888 (the owner, 2026-11-10, Herbalism 125)

The same round again on the next build, to see whether it came back. Its API dump is identical to
70862's for every documented function, widget method and namespace function (the one change is
`PARTY_INVITE_REQUEST`'s new `isCrossShard`), so only behaviour could say. It hasn't come back:

- **The real cursor on the minimap:** at the dot remembered from step A, with the soft cursor on, off
  and read a frame later, every read returned Silverleaf, the herb under the real cursor at step B,
  not the point given.
- **The real cursor off the minimap** (C0: over the minimap false): the point in the six spaces, after
  `Minimap:UpdateBlips()`, and read a frame later: all **nothing**; every
  `UpdateMouseoverAtPoint` call returned without error. A full sweep: **0 blips**, with herb dots on
  the map. The sweep covers the whole map, so this holds even though step A's cursor wasn't on the
  dot itself (its read there was empty).
- No error, failure, secret or taint. The probe's preamble reads three functions v1.8.1 no longer has
  (`Alert.Quiet`, `API.OnTaxi`, `API.InCombat`: "READ FAILED"), a stale probe, nothing the client did.

So `NR.BLIND_FROM` (70862) stays open-ended, and the scan (#91) remains the way to read the map.

### 70938: the minimap's names are secret: `/fp steps nr held` and `secret`, 1.60.1.70938 (the owner, 2026-11-12, Shen'dar Village) (#139)

The scan read nothing after the update. A session on 70938 logged 75 bursts, 0 valid, every one
`unread (secret)`; the session before it on 70888 had 42 valid of 63. The 70938 API dump changes
nothing around the minimap or tooltips (only `C_TradeSkillUI.HasNoReagentCost` and
`C_TransmogOutfitInfo`'s secondary-slot signatures), and Blizzard's UI source between 70888 and
70938 doesn't touch `Blizzard_Minimap`. So the change is in the engine.

- **`C_TooltipInfo.GetMinimapMouseover()` still returns a plain table**, `{ dataInstanceID, type = 21,
  lines }`, and `lines` is a plain table. **`lines[1].leftText` is secret, and so is `leftColor`**
  (the whole colour table). `type` (0) is plain; there's no `rightText`, `id`, `args` or `guid`.
  `dataInstanceID` is plain and changes every frame.
- **The same on the scan's moved map and on a real hover with the map at home** (the `secret`
  round: the scan off, the owner's mouse on a gathering node's dot: 185 + 941 + 505 samples, every one
  secret), **and on a non-node icon** (a quest icon: 182 + 1038). Nothing plain tells a node from any
  other icon.
- **GameTooltip's own text is secret too:** `GameTooltipTextLeft1:GetText()` and `GetTextColor()`;
  the font string's `HasAnySecretAspect()` is true, `HasSecretValues()` false.
  `GameTooltip:GetTooltipData()` holds the same secret line. `GameTooltip:HasSecretValues()` and
  `IsPreventingSecretValues()` are false.
- **A `TooltipDataProcessor` post-call for type 21 gets the same secret data** (it fired once a
  frame on the hover). So `Tooltip.lua`'s "Requires" line adds nothing; the owner saw the name and no
  such line.
- `C_Secrets.HasSecretRestrictions()` is true, `canaccesssecrets()` false.
  `hasanysecretvalues(data)` is **false** with a secret nested in `lines`: it doesn't look inside.
- **An empty read is still plain** (nil, or no lines; the `held` round), so whether something is
  under the point is readable, not what it is.
- The held-button round (`held`, the same evening) found the same secret `leftText` on every look,
  whatever button was held, so it isn't something the scan's input causes.

So from 70938 the scan has nothing to read (#139: it stops on that build and says why), as the
sweep had nothing from 70862. Not reported on Stanzilla/WoWUIBugs yet.

### 71037: a node's name is still secret, a town service's is plain: chat `/run` lines, 1.60.1.71037 (the owner, 2026-11-21) (#146)

The API dump from 70938 to 71037 changes nothing around the minimap or tooltips
(`C_BattleNet.IsGameAccountOnSameRealm`, `C_Mail.IsCODEnabled`, `BNetGameAccountInfo.hasRealmInfo`).
So a real hover was read in game, each line run from chat on a 3-second `C_Timer.After`: press
Enter, then rest the mouse on a minimap icon with the map at home. One sample each.

| A minimap icon hovered | `GameTooltip:GetTooltipData()` | its `lines[1].leftText` | `C_TooltipInfo.GetMinimapMouseover()` | `GameTooltip:GetOwner() == Minimap` |
|---|---|---|---|---|
| A Peacebloom node (Find Herbs) | type 21 | **secret** (the tooltip showed "Peacebloom") | a table | not read |
| An Innkeeper (the tracking menu's town service) | type 21 | **plain**: `Innkeeper Pala (Innkeeper)`, also `GameTooltipTextLeft1:GetText()` | **nil** | false |

- **A gathering node's name is still secret**, as on 70938: the scan still has nothing to read on 71037.
- **A town service's name is plain**, through GameTooltip, while `GetMinimapMouseover()` returns
  nil for it. On 70938 the same call answered on a quest icon with a secret name; whether a quest
  icon changed on 71037 isn't measured. So the secrecy now looks aimed at gathering nodes, which
  reads as deliberate.
- The tooltip's owner isn't `Minimap` on the innkeeper icon; what owns it wasn't read.
- The scan's own stop (#139) wasn't exercised on 71037: the sessions there logged 0 bursts (the
  scan never got to look), and `NodeRadarDB.secretNames` still names 70959.

### Reading by moving the minimap: `/fp steps nr movescan` and `/fp nr movetest`, 1.60.1.70862 (the owner, 2026-11-08, the Barrens, Herbalism 98 to 114) (#91)

Eight revisions of the round and its one-shot command (`/fp nr movetest <size> <dx> <dy> [variant]
[ub] [x<N>] [nofocus]`, and `ladder`). The probe borrows `Minimap` only (never the cluster or its
container), saves and restores its anchors, size, alpha, clamp, mouse states, strata and children's
mouse states, and reads every one back.

- **Protection:** `Minimap:IsProtected()` false, `MinimapCluster` true,
  `MinimapCluster.MinimapContainer` false (the parent chain container, cluster, `UIParent`). Its
  points: `CENTER` on the container's `CENTER`, 198 units, effective scale 0.64, `LOW` level 3.
- **Restore:** every readback in every run OK (dozens: off screen, resized, after each step, the
  children compared by frame identity). Nothing runs once a test is over.
- **The read follows where the map is drawn:** the map moved so a point of it rests under the
  still cursor, `C_TooltipInfo.GetMinimapMouseover()` lists what lies at that point, but **only when
  `Minimap` is the top mouse focus** (`GetMouseFoci()[1]`): over our own console (`TOOLTIP`) every
  read was nil, even with the minimap raised to `TOOLTIP`. At normal size the first frame after a
  move reads; after a resize, the first frame reads nothing ("no text") and the next ones read.
- **A small map lists every node once per node:** shrunk to **24 px** (15 px on screen), one read
  centred on the player listed every herb in range (Briarthorn, Mageroyal, Wild Steelbloom) and a
  second Mageroyal as `x2`, with the players, rares (Echeyakee) and quest objects. 32 px read too;
  **20 px and smaller listed players and rares but never a gathering node.**
- **Hidden:** alpha 0 with `SetIconScale(0.01)` set while off screen still reads at 24 px. Without
  the icon scale, the owner saw dots and the arrow flash under the cursor.
- **Stale reads:** without `Minimap:UpdateBlips()` after a placement, the first placements of a
  burst could miss the nodes (2 of 5) and the next read them; with it, 5 of 5 read every node.
- **Mouselook:** with a mouse button held to steer, `GetMouseFoci()` is empty, the cursor is frozen
  and every read is nil. Nothing can be read while the player steers with the mouse.
- **Side effects seen:** Blizzard's minimap tooltip (`GameTooltip`, the node names) shows at the
  cursor during a scan; Glass MiniMap's ring and pills travel with `Minimap` (anchored to it) and
  don't follow its alpha (GlassMiniMap#56); NodeRadar's LibDBIcon button travels too.
- Not measured: the exact size of a node's hit square on screen, and whether a 24 px read covers
  the minimap's rim (a node at the edge).

### The scan's last round: `/fp steps nr movescan2` and `movescan3`, 1.60.1.70862 (the owner, 2026-11-08, Tirisfal Glades, Mining 1) (#91)

The plan's probe list (docs/PLAN.md, "Probe before the code"), measured with the plan's burst:
borrow and prepare, place, settle, read and restore, read back. Copper Veins, effective scale 0.64
unless said. `movescan2` ran three times: the first two measured a looted node (no seed check
then), the third verified every seed before measuring it. Every restore and readback in all
three runs was OK; no blocked action, no Lua error.

- **A node's hit square: 16 × 16 screen px** on a map of 61 px or more (96 and 198 units), at
  both zooms (view radius 233 and 200 yd), icon scale 0.01. Its centre sits up to 3.5 px off the
  node's projected spot (x -1.5 to -3.5, y -0.5 to -1.5), so a window is not symmetric around it.
  On maps of 31 and 41 px (48 and 64 units) the run is 24 to 27 px in x and 18 to 19 in y, the x
  cut by the map's own edge (a lower bound); the node lay well inside the circle (7%), so it's not
  the rim. Read at +1 and +2 after a placement agreed every time (0 differences in ~600).
- **The presence read** (the map 12.8 to 18 px on screen, centred or at the seed's place) listed
  the seeded node at every size tried, at the rim (67 to 85% of the radius), and at a second
  effective scale (0.85). The smallest tried, 12.8 px, lists Copper Veins: the first round's "20
  units lists no gathering node" (herbs, the Barrens) does not hold here. 15.4 px reads in both.
  Two veins in range read `x2` at the presence size and once each at a 96-unit verification.
- **Known empty vs unread:** a valid read with no node still has lines (the player, a quest
  object: 1 or 2 non-node lines); a read one frame after a resize (unsettled) has no lines at all.
  Nil never came from a valid read.
- **Tooltip:** `hooksecurefunc(GameTooltip, "SetMinimapMouseover", ...)` installs (the method
  exists at login). Hiding there while a flag is on: shown 0 of ~1000 frames over held and short
  bursts, the settle frame included; with the flag off, shown 98% of the frames (the screenshots:
  the node names, the quest line and "Requires Mining (1)" at the cursor).
- **Clicks and mouselook mid-burst** (8 left, 8 right, 8 mouselook starts): every press during a
  borrow ended the burst, the restore OK; `MINIMAP_PING` never fired. The control (clicks left on,
  one click) didn't ping either, so a click reaching the borrowed map is not excluded, only unseen.
- **Combat:** two of three fights started inside a borrow; the map was home 0.3 s later each time.
  `Minimap` moves in combat without a block (a forced burst in each fight), but **nothing reads in
  combat**: the top focus is none.
- **Edit Mode** entered inside a borrow: home at once, OK.
- **Low frame rate:** not measured. `maxFPS` alone left 127 fps: it applies only with `useMaxFPS`
  on (the probe now sets both and puts both back).
- **What moves with `Minimap`** (rects before and during a borrow): Glass MiniMap's frames under
  `MinimapContainer` (the ring, the zone-name bar, `PlayerCoords`, the zoom buttons, bars),
  `MinimapBackdrop`, `Minimap.ZoomHitArea`, NodeRadar's LibDBIcon button, and
  **`QueueStatusButton` (the LFG eye), anchored to `Minimap`**: hidden here (no queue on that
  character), unmeasured while shown. `GameTimeFrame` stays home.
- **A skin pulling `Minimap` home on `SetPoint`:** every read unread (the top focus `WorldFrame`),
  no restore failure. When it also sets the alpha to 1, the map shows for 2 frames per burst: the
  owner saw "the full minimap flashing".
- **On foot, a burst every 2 s for 60 s:** 18 bursts, all valid, 35 to 48 ms each (5 frames).
  The owner found the blinks noticeable and annoying: Glass MiniMap's ring and coordinates flashing
  at the mouse (GlassMiniMap#56), not the home minimap going blank.
- **With Glass MiniMap #56's dev build and the handshake** (`movescan3` again, run #133):
  `ScanBegin` acquired in 57 of 57 bursts, no `ScanEnd` threw. What still moves with `Minimap`:
  `QueueStatusButton` (hidden), `MinimapContainer.PlayerCoords` (Blizzard's, alpha 0 under Glass
  MiniMap), and two children of `Minimap` that take its alpha. Glass MiniMap's frames and
  NodeRadar's button stay home (the button is anchored to Glass MiniMap's bar there). On foot, 28
  bursts at speed 7, all valid: the owner **did not notice the blinks**, not annoying.
- **The ground after the blinks:** drawn, not blank or patchy (the owner, and the screenshot of
  the home minimap after the riding step). Alpha 0 doesn't blank it here.
- **Low frame rate**, `maxFPS` 20 with `useMaxFPS`: a burst took 197 to 203 ms over its 5 frames
  (about 25 fps), none over the 250 ms budget, all valid; the home minimap is away about 150 ms.
- **Moving between placement and read:** a burst is too short to tell. Walking at speed 7, the
  player moved 0.1 yd in a 5-frame burst (2.8 yd in a held one); the reads matched the static hit
  square. Weakly in favour of the world at the read; unresolved.


### The blank ground after a look: `/fp steps nr blank`, `blankmask`, `blankzoom`, `blankquest`, `blankmove`, `blankcursor`, `blanklake`, 1.60.1.70888 (the owner, 2026-11-11/12, Tirisfal Glades) (#111)

Seen: after a scan look the minimap's ground (terrain) drawn as a flat dark disc while the arrow,
the POIs, NodeRadar's icons and the ring are still drawn; back on its own within 1 to 3 s while
the player moves. Screenshots 0.5 s after each restore, each checked by eye.
- **Nothing a probe borrow did blanked it**, from a fresh baseline each time:
  - standing still: alpha 0, off screen (-2000), `SetSize(20)`, all of them with `SetIconScale(0.01)`
    and `UpdateBlips`, 6 frames, 4 times each: 0 of 16;
  - standing still, the zoom nudged mid-borrow as HereBeDragons does (`SetZoom(z + 1)`, `SetZoom(z)`,
    one frame; `MINIMAP_UPDATE_ZOOM` fired), with alpha 0, without it, with a repaint after the
    restore, and with an empty mask texture (`Minimap:SetMaskTexture`, a transparent TGA) instead of
    alpha 0: 0 of 5;
  - running (only NodeRadar, ForeverProbe, NodeRadarProbe): each of those alone and together, and
    the mask: 0 of 20;
  - running: a presence look's own placement (alpha 0, the map 15.4 px under the cursor,
    `UpdateBlips`, the mouseover read), with the quest areas off and back on at alpha 0 (the scan's
    order), and with the mask: 0 of 12.
- **Real looks:** blank in about half the shots, alternating with drawn ones within seconds, in
  two stretches at Brightwater Lake (2026-11-11 23:59 and 00:43, the owner's ~90 add-ons with Glass
  MiniMap, walking slowly), then drawn for minutes as the looks went on. `MINIMAP_UPDATE_ZOOM`
  never fired; the zoom stayed 0. Not seen again in 36 real looks on 2026-11-12: the stock UI
  running (8), Glass MiniMap alone (8), the full set walking (8), and Brightwater Lake again, walking
  through the point where the tiles in view change (12). The owner exited and restarted the game
  between the blanks and the clean runs, and thinks the restart may have cleared it: a client state
  that survives `/reload` is possible (unmeasured).
- **So:** neither alpha 0, the resize, the move, a zoom nudge nor the quest areas' toggle blanks it
  on its own, and the empty mask isn't needed to avoid it. The cause is unmeasured; Codex's review
  ranks another add-on reacting to a look first (not Glass MiniMap alone, measured), then an engine
  state the exact multi-frame sequence leaves behind. No defect found in the scan's restore order.
- **`GetMouseFoci()` over the 3D world on the stock UI is empty** (`WorldFrame:IsMouseEnabled()`
  false, not mouselooking, cursor read fine): the scan read that as "not over the world" and never
  looked without another add-on (one of the owner's draws a full-screen frame below the map, which
  counts). An empty list now counts as over the world; mouselook (also empty) is refused first.

### Pixel snapping on the icons: `/fp nr snap`, 1.60.1.70888 (the owner, 2026-11-12, Tirisfal Glades, Mining) (#122)

NodeRadar's icon textures snap to the pixel grid by default (`IsSnappingToPixelGrid()` true,
`GetTexelSnappingBias()` 0.30). `SetSnapToPixelGrid(false)` and `SetTexelSnappingBias(0)` on the
icon's 12 regions (its textures and masks), held for 27 s while walking past a located node with
the scan on: **no visible difference** (the owner, with screenshots of both). Left as it is; the
toggle stays in the probe in case the icon is ever seen shifting against its dot.

### The scan's busy waits and the real ground: `/fp steps nr scanbusy` and `ground`, 1.60.1.70888 (the owner, 2026-11-12, Tirisfal Glades and Brill, Mining) (#113, #114, #116, #117)

- **`scanbusy`:** the refusal named as expected for something on the cursor, a loot window open and
  no gathering tracking (`Trouble()` "no tracking", the red line in Options seen on the second
  look). The first look after a fight came 0.2 s after it ended. Aiming a spell, a unit hovered and
  the cursor beside the minimap were refused for an earlier reason first ("the cursor is not over
  the world" while aiming, "a tooltip is shown" over a unit or a button): the round waits for one
  exact reason, so those three are inconclusive. No look while aiming. Two looks each landed in the
  unit and the near-the-minimap steps, at times the log can't match to the hover.
- **`ground`, the stock UI** (Glass MiniMap off): `ScanFace.Ground()` = tiles. Our copy beside the
  real minimap lines up and its colour is close, zoomed out (radius 233) and at the closest zoom
  (radius 67): the same roads, buildings and terrain, the arrow at the centre (the owner, and the
  screenshots). Indoors the radar face, as it should. With Glass MiniMap loaded the shape reads
  unknown and the radar face is drawn (Glass MiniMap draws its own stand-in there anyway). A scan
  look replaces a preview: run the round with the scan off.
- **Empty reads (#125):** 154 of 255 presence reads that session came back with no lines, in runs
  (2 to 58 in a row), Glass MiniMap on or off. Each read's context (indoors, resting, mounted, speed,
  zoom, radius, alpha, icon scale, tooltip, last loot) was the same for empty and valid reads. The
  runs came after mouselook or a click and ended when the mouse really moved: the hover stays stale
  until then. What had re-armed the scan were fractional cursor jitters (0.4 and 1.1 px,
  `GetCursorPosition`, 0.4 s and 16 s after mouselook), not moves. Two empty reads in a row now wait
  for the mouse, and a move counts from 2 px away from where the cursor sat (`MS.REARM_PX`); with
  the first of those, the next session had 5 empty reads in 95 looks, no run over 2.

### NodeRadar's memory churn: `/fp nr mem` and `/fp nr alloc`, 1.60.1.70888 (the owner, 2026-11-12, two gatherers, ~90 add-ons)

The game menu showed NodeRadar at 50 to 82 MB (the figure counts garbage not yet collected).
`mem` measures its growth per phase (20 s each, `UpdateAddOnMemoryUsage` every 0.5 s), `alloc`
which of its functions allocate (`collectgarbage("count")` across every call for 20 s).

| Phase | Before | AnyOn cached | Childless frames skipped |
|---|---|---|---|
| As is | 492 KB/s | 71 KB/s | 45 KB/s |
| Others' icons not quieted | 285 KB/s | 19 KB/s | 5.5 KB/s |
| The scan off | 0.8 KB/s | 0.4 KB/s | 0.7 KB/s |
| The scan on, icons/compass/marker off | 843 KB/s | 161 KB/s | 37 KB/s |

- **`Learn.AnyOn` was 12.4 KB a call, about every frame** (727 calls in 20 s): `GetTrackingInfo`
  returns a new table for each of the character's ~30 tracking types. Now cached, read again on
  `MINIMAP_UPDATE_TRACKING`, our own `SetTracking` and every 5 s.
- **`MoveScan.FindFollower` was 1.4 MB a search** (every 10 s, UIParent three levels deep): its
  tables are now kept and emptied, and no closure per frame visited.
- **The minimap carried 1,175 to 1,388 frames** (Questie and RestedXP pins, six levels deep): the
  walks ask `GetNumChildren` first and build no list for a childless one.
- `QuestAreas` was 19 KB a call (twice a look): the quest filter's index is kept and checked.
- What remains is mostly the follower search every 10 s (kept: an addon frame anchored to the map
  must be found before it travels with a look) and each look's walk.
