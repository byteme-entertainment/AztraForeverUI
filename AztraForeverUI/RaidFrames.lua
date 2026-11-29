-- Raid frames (Edit Mode > Raid Frames, off by default): up to 40 own secure buttons, raid1..raid40, drawn with the raid-style party plate
-- (CompactParty.lua: BuildPlate, LayoutPlate, Draw, the bronze border). One column per raid group (a row per group with Use Horizontal Layout);
-- empty groups take no space. A button keeps its unit for good: in a fight its name follows the unit and the client's unit watch shows and hides
-- it, the places are worked out again after the fight (everything secure goes through AFUI.RunOutOfCombat).
AFUI = AFUI or {}
local CP = AFUI.CompactParty
local RF = { MAX = 40, SAMPLE = 25, SAMPLE_PETS = 5, frames = {}, pets = {}, all = {}, preview = false, context = "raid",
  DEFAULTS = { enabled = false, frameWidth = 72, frameHeight = 36, useHorizontal = false, displayBorder = true, backgroundOpacity = 0, displayPets = false, displayPowerBar = false,
    useClassColors = true, onlyDispellable = false, healthText = "None" } }
AFUI.RaidFrames = RF
RF.settings = {}
for k, v in pairs(RF.DEFAULTS) do RF.settings[k] = v end
local byUnit, dirty = {}, {}

-- The sample raid of Edit Mode: name, class.
local SAMPLE = { { "Thorgar", "WARRIOR" }, { "Lyria", "PRIEST" }, { "Vexil", "ROGUE" }, { "Mirelle", "MAGE" }, { "Korvash", "SHAMAN" },
  { "Brannok", "WARRIOR" }, { "Seraphe", "PALADIN" }, { "Fenwick", "HUNTER" }, { "Nyssa", "DRUID" }, { "Gorrim", "WARLOCK" },
  { "Aldric", "PALADIN" }, { "Sylvara", "DRUID" }, { "Rokthar", "HUNTER" }, { "Elowen", "PRIEST" }, { "Zarek", "ROGUE" },
  { "Isolde", "MAGE" }, { "Durnan", "SHAMAN" }, { "Velora", "WARLOCK" }, { "Hakon", "WARRIOR" }, { "Tamsin", "PRIEST" },
  { "Orrin", "HUNTER" }, { "Kaelis", "MAGE" }, { "Marduk", "WARLOCK" }, { "Wren", "DRUID" }, { "Ysolt", "SHAMAN" } }

---------------------------------------------------------------- pure helpers
-- roster = { { unit, group }, ... } -> { { unit, column, row }, ... }: the groups that have somebody are the columns, in group order; rows in roster order.
function RF.Slots(roster)
  local used, columns, n = {}, {}, 0
  for _, m in ipairs(roster) do used[m.group] = true end
  for g = 1, 8 do if used[g] then columns[g] = n; n = n + 1 end end
  local rows, out = {}, {}
  for _, m in ipairs(roster) do
    local row = rows[m.group] or 0
    rows[m.group] = row + 1
    out[#out + 1] = { unit = m.unit, column = columns[m.group] or 0, row = row }
  end
  return out
end

-- Outer width and height of `columns` groups of `rows` plates (default: the sample raid, 5 x 5), turned with Use Horizontal Layout.
function RF.Size(s, columns, rows)
  s = s or RF.settings
  columns, rows = columns or 5, rows or 5
  if s.useHorizontal then columns, rows = rows, columns end
  local framed = CP.HasBorder(s)
  local g, m = framed and CP.Gap(RF.frame) or 0, framed and CP.Margin(RF.frame) or 0
  return columns * s.frameWidth + (columns - 1) * g + 2 * m, rows * s.frameHeight + (rows - 1) * g + 2 * m
end

---------------------------------------------------------------- the sample raid
-- Draws a made up member over an empty plate (RF.sample, out of a raid in Edit Mode).
function RF.decorate(f)
  if not RF.sample then return end
  local d = SAMPLE[f.slot]
  if f.mini then d = f.slot <= RF.SAMPLE_PETS and { "Pet " .. f.slot, "HUNTER" } or nil end
  if not d then return end
  local s, max = RF.settings, 4000 + (f.slot * 137) % 3000
  local frac = (f.slot % 4 == 0) and 0.35 + (f.slot % 3) * 0.2 or 1
  local cur = math.floor(max * frac)
  local c = s.useClassColors and RAID_CLASS_COLORS and RAID_CLASS_COLORS[d[2]]
  local r, g, b = c and c.r or 0, c and c.g or 1, c and c.b or 0
  f.name:SetText(d[1]); f.name:SetVertexColor(1, 1, 1)
  f.health:SetMinMaxValues(0, max); f.health:SetValue(cur); f.health:SetStatusBarColor(r, g, b)
  CP.SetFill(f.health, frac, r, g, b)
  f.status:SetText(CP.HealthText(s.healthText, cur, max))
  if s.displayPowerBar and not f.mini then
    local p = PowerBarColor and PowerBarColor[0] or { r = 0, g = 0, b = 1 }
    f.power:SetMinMaxValues(0, 100); f.power:SetValue(80); f.power:SetStatusBarColor(p.r, p.g, p.b)
    CP.SetFill(f.power, 0.8, p.r, p.g, p.b)
    f.power:Show()
  else
    f.power:Hide()
  end
end

---------------------------------------------------------------- building
-- Right click. 2.5.3: the client's secure "togglemenu" (its own raid member menu, no addon code in between). 2.4.3 has no such action: a dropdown of ours
-- (made on the first use) with the plain player menu, since the raid menu's Main Tank / Focus entries are protected and would be blocked.
local dropdown
local function initMenu()
  local unit = RF.menuUnit
  if not (unit and UnitPopup_ShowMenu) then return end
  UnitPopup_ShowMenu(dropdown, UnitIsUnit(unit, "player") and "SELF" or "PLAYER", unit)
end
local function openMenu(f)
  if not (UIDropDownMenu_Initialize and ToggleDropDownMenu) then return end
  dropdown = dropdown or CreateFrame("Frame", "AFUI_RaidFrameDropDown", UIParent, "UIDropDownMenuTemplate")
  RF.menuUnit = f.realUnit
  UIDropDownMenu_Initialize(dropdown, initMenu, "MENU")
  ToggleDropDownMenu(1, nil, dropdown, f:GetName(), 47, 15)
end

local function button(name, unit, slot, mini)
  local f = CP.BuildPlate(name, RF.container, RF, unit, mini)
  f.slot = slot
  if AFUI.IS_243 then f.menu = openMenu else f:SetAttribute("type2", "togglemenu") end
  f:Hide()
  RF.all[#RF.all + 1] = f
  byUnit[unit] = f
  return f
end

local function buildPets() -- out of combat only, the first time Display Pets is on
  for i = 1, RF.MAX do RF.pets[i] = button("AFUI_RaidFramePet" .. i, "raidpet" .. i, i, true) end
end

local function build() -- out of combat only
  local c = CreateFrame("Frame", "AFUI_RaidFrameContainer", RF.frame)
  c:SetFrameStrata("LOW")
  c:SetPoint("TOPLEFT", RF.frame, "TOPLEFT", 0, 0)
  RF.container = c
  if CP.ART then
    c.back = c:CreateTexture(nil, "BACKGROUND"); c.back:SetAllPoints(c)
    RF.border = CP.BuildBorder(c)
  end
  for i = 1, RF.MAX do RF.frames[i] = button("AFUI_RaidFrame" .. i, "raid" .. i, i) end
  local acc = 0
  c:SetScript("OnUpdate", function(_, elapsed)
    if dirty[1] then RF.FlushAuras() end
    acc = acc + elapsed
    if acc < 0.2 then return end
    acc = 0
    CP.UpdateRange(RF.all)
    CP.TickTimers(RF.frames)
  end)
end

---------------------------------------------------------------- Blizzard's raid frames
-- Hidden by moving them under our hidden parent (they stay hidden however often the client shows them, in combat too); a reload brings them back.
-- The names come from FrameXML knowledge, not from a capture of the 2.5.3 client.
-- The client's raid-style party frames live in CompactRaidFrameContainer: with our party and unit frames both off, they are all the player has.
local function theirParty()
  if AFUI.ModuleEnabled("party") or AFUI.ModuleEnabled("unitframes") or not GetCVar then return false end
  local ok, v = pcall(GetCVar, "useCompactPartyFrames")
  return ok and v == "1"
end
local hooked = {}
function RF.HideBlizzard()
  if not (RF.frame and RF.settings.enabled) then return end
  local function hide(f) if f and f:GetParent() ~= AFUI.Hidden then AFUI.Kill(f) end end
  local manager, container = _G.CompactRaidFrameManager, _G.CompactRaidFrameContainer
  local keep = container and theirParty()
  if not keep then hide(container) end
  if not (keep and container:GetParent() == manager) then hide(manager) end
  for i = 1, math.max(40, _G.NUM_RAID_PULLOUT_FRAMES or 0) do hide(_G["RaidPullout" .. i]) end
  -- a pulled out group made later (Blizzard_RaidUI, load on demand)
  for _, name in ipairs({ "RaidPullout_Update", "RaidPullout_GenerateGroupFrame", "RaidPullout_GenerateClassFrame" }) do
    if not hooked[name] and type(_G[name]) == "function" then
      hooked[name] = true
      hooksecurefunc(name, function() AFUI.RunOutOfCombat(RF.HideBlizzard) end)
    end
  end
end

---------------------------------------------------------------- placement and shown state
local function roster()
  local list = {}
  if RF.sample then
    for i = 1, RF.SAMPLE do list[i] = { unit = "raid" .. i, group = math.floor((i - 1) / 5) + 1 } end
  else
    for i = 1, math.min(AFUI.RaidSize(), RF.MAX) do
      local _, _, group = GetRaidRosterInfo(i)
      list[i] = { unit = "raid" .. i, group = group or 1 }
    end
  end
  return list
end

-- A secure button's unit and shown state: the sample raid shows by hand, a real one by the client's unit watch.
local function watch(f, sampled)
  f.unit = RF.sample and "none" or f.realUnit
  if RF.sample then
    UnregisterUnitWatch(f); f.watched = nil
    if sampled then f:Show() else f:Hide() end
  else
    if not f.watched then RegisterUnitWatch(f); f.watched = true end
    if UnitExists(f.unit) then f:Show() else f:Hide() end
  end
end

local function frameShown(on)
  if RF.border then if on then RF.border:Show() else RF.border:Hide() end end
  if RF.container.back then if on then RF.container.back:Show() else RF.container.back:Hide() end end
end

local function place() -- out of combat only
  if not RF.frame then return end
  local s = RF.settings
  RF.frame:SetScale(RF.scale or 1)
  local bw, bh = RF.Size(s) -- the Edit Mode box: fixed by the settings, so the frames do not wander as groups come and go
  RF.frame:SetWidth(bw); RF.frame:SetHeight(bh)
  if not s.enabled then
    if RF.container then
      for _, f in ipairs(RF.all) do UnregisterUnitWatch(f); f.watched = nil; f:Hide() end
      RF.container:Hide()
    end
    return
  end
  if not RF.container then build() end
  RF.HideBlizzard()
  RF.sample = RF.preview and AFUI.RaidSize() == 0
  local at, columns, rows = {}, 0, 0
  for _, slot in ipairs(RF.Slots(roster())) do
    at[slot.unit] = slot
    columns, rows = math.max(columns, slot.column + 1), math.max(rows, slot.row + 1)
  end
  local framed = CP.HasBorder(s)
  local g, m = framed and CP.Gap(RF.frame) or 0, framed and CP.Margin(RF.frame) or 0
  local w, h = s.frameWidth, s.frameHeight
  local scale = math.min(h / 36, w / 72)
  local spare = 0 -- units not there yet wait in columns behind the raid, so one who joins in a fight covers nobody
  for i, f in ipairs(RF.frames) do
    local slot = at["raid" .. i]
    local col, row
    if slot then col, row = slot.column, slot.row
    else col, row = columns + math.floor(spare / 5), spare % 5; spare = spare + 1 end
    if s.useHorizontal then col, row = row, col end
    CP.LayoutPlate(f, w, h, scale)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", RF.container, "TOPLEFT", m + col * (w + g), -(m + row * (h + g)))
    watch(f, slot)
  end
  -- Display Pets: half high plates under the raid (to its right with rows), no wider than the raid so the waiting places above stay free.
  -- The pets that are there come first; the others wait after them for one summoned in a fight.
  local petRows, ph = 0, math.floor(h / 2)
  if s.displayPets then
    if not RF.pets[1] then buildPets() end
    local order, absent = {}, {}
    for i, f in ipairs(RF.pets) do
      local there = false
      if RF.sample then there = i <= RF.SAMPLE_PETS elseif columns > 0 then there = UnitExists(f.realUnit) and true or false end
      local list = there and order or absent
      list[#list + 1] = f
    end
    local there, across = #order, math.max(columns, 1)
    for _, f in ipairs(absent) do order[#order + 1] = f end
    petRows = math.ceil(there / across)
    for n, f in ipairs(order) do
      local a, d = (n - 1) % across, math.floor((n - 1) / across)
      local x, y
      if s.useHorizontal then x, y = m + (rows + d) * (w + g), m + a * (h + g)
      else x, y = m + a * (w + g), m + rows * (h + g) + d * (ph + g) end
      CP.LayoutPlate(f, w, ph, scale)
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", RF.container, "TOPLEFT", x, -y)
      watch(f, n <= there)
    end
  else
    for _, f in ipairs(RF.pets) do UnregisterUnitWatch(f); f.watched = nil; f:Hide() end
  end
  local cw, ch = RF.Size(s, math.max(columns, 1), math.max(rows, 1))
  if petRows > 0 then
    if s.useHorizontal then cw = cw + petRows * (w + g) else ch = ch + petRows * (ph + g) end
  end
  RF.container:SetWidth(cw); RF.container:SetHeight(ch)
  CP.Shade(RF.container.back, s)
  if RF.border then CP.FitBorder(RF.border, RF.frame) end
  frameShown(framed and columns > 0)
  RF.container:Show()
  RF.DrawAll()
  CP.UpdateRange(RF.all)
end

function RF.Refresh() AFUI.RunOutOfCombat(place) end

-- Settings from the Edit Mode layout (and the frame scale).
function RF.Apply(s)
  for k in pairs(RF.DEFAULTS) do
    if s[k] ~= nil then RF.settings[k] = s[k] end
  end
  RF.scale = s.scale or 1
  RF.Refresh()
end

function RF.SetPreview(on)
  RF.preview = on and true or false
  RF.Refresh()
end

---------------------------------------------------------------- drawing (safe in combat)
function RF.DrawAll()
  for _, f in ipairs(RF.all) do if f:IsShown() then CP.Draw(f) end end
end

function RF.FlushAuras()
  for i = 1, #dirty do
    local f = dirty[i]
    dirty[i] = nil
    if f.auraDirty then CP.DrawAuras(f) end
  end
end
local function mark(f)
  if f.auraDirty then return end
  f.auraDirty = true
  dirty[#dirty + 1] = f
end

function RF.Setup()
  if RF.frame then return end
  RF.frame = CreateFrame("Frame", "AFUI_RaidFrame", UIParent) -- the Edit Mode system: a plain, empty box
  RF.frame:SetFrameStrata("LOW")
  RF.frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 18, -147)
  local bw, bh = RF.Size()
  RF.frame:SetWidth(bw); RF.frame:SetHeight(bh)
  -- one unit, one frame
  local function one(fn) return function(_, unit)
    local f = unit and byUnit[unit]
    if f and RF.settings.enabled and not RF.sample then fn(f) end
  end end
  local bars = one(function(f) CP.DrawBars(f) end)
  AFUI.On("UNIT_HEALTH", bars); AFUI.On("UNIT_MAXHEALTH", bars)
  for _, e in ipairs(AFUI.POWER_EVENTS) do AFUI.On(e, bars) end
  local state = one(function(f) CP.DrawBars(f); CP.DrawHighlights(f); CP.DrawIcons(f); mark(f) end) -- auras: the one pass per frame
  for _, e in ipairs({ "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS", "PLAYER_FLAGS_CHANGED", "PARTY_MEMBER_ENABLE", "PARTY_MEMBER_DISABLE" }) do AFUI.On(e, state) end
  AFUI.On("UNIT_AURA", one(mark))
  AFUI.On("UNIT_THREAT_SITUATION_UPDATE", one(function(f) CP.DrawHighlights(f) end))
  AFUI.On("PLAYER_TARGET_CHANGED", function() for _, f in ipairs(RF.all) do CP.DrawHighlights(f) end end)
  for _, e in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PARTY_LOOT_METHOD_CHANGED" }) do
    AFUI.On(e, function() for _, f in ipairs(RF.all) do CP.DrawIcons(f) end end)
  end
  AFUI.On("UNIT_PET", function() if RF.settings.enabled and RF.settings.displayPets then RF.Refresh() end end)
  for _, e in ipairs(AFUI.GROUP_EVENTS) do
    AFUI.On(e, function()
      if InCombatLockdown() and RF.container and RF.settings.enabled then -- out of combat the refresh below draws
        RF.DrawAll() -- the names follow their units at once
        if AFUI.RaidSize() == 0 and not RF.preview then frameShown(false) end
      end
      RF.Refresh()
    end)
  end
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do AFUI.On(e, function() RF.Refresh() end) end
  AFUI.On("ADDON_LOADED", function() AFUI.RunOutOfCombat(RF.HideBlizzard) end)
  local AF = AFUI.AuraFilters
  if AF then -- a list, assignment or display option changed: icons laid out again (out of combat) and every frame redrawn
    local function relay() for _, f in ipairs(RF.frames) do CP.LayoutAuras(f) end end
    local function redraw() for _, f in ipairs(RF.frames) do mark(f) end RF.FlushAuras() end
    AF.OnChange(function() AFUI.RunOutOfCombat(relay); redraw() end)
    AFUI.On("SPELLS_CHANGED", function() for _, f in ipairs(RF.frames) do mark(f) end end)
  end
  RF.Refresh()
end

AFUI.RegisterModule("RaidFrames", { OnLogin = RF.Setup })
