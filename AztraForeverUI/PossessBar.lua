-- The 2.5.3 client puts the abilities of a unit the player controls (Teron's Vengeful Spirit, Mind Control ...) on the PET bar and has no
-- possess page. While one is controlled, ten secure buttons of ours (type "pet", pet slot 1..10) lie over bar 1, bar 1's first ten buttons are
-- hidden, bar 1's keys press ours and the pet bar is hidden. Everything that happens in combat is the secure state driver and its
-- restricted snippet; this file only prepares them out of combat. 2.4.3 pages the main bar itself: nothing here runs there.
AFUI = AFUI or {}
local P = {}
AFUI.PossessSkills = P

local COUNT, SIZE = 10, 45
local PREFIX = "AFUI_PossessSkillButton"
local KEY = "possessSkills"
P.LOG_MAX = 8

-- Detection is by NAME (secure macro conditionals), ENGLISH names only: another client language needs /afui possessname.
-- [pet:Name]: the controlled unit's name. A hunter's pet name cannot hold a space and warlock names are random, so none of these can be the player's own pet.
P.UNITS = {
  "Vengeful Spirit",                              -- Teron Gorefiend's ghost (Black Temple)
  "Razorgore the Untamed",                        -- Blackwing Lair, Orb of Domination
  "Deathknight Understudy", "Death Knight Understudy", -- Instructor Razuvious (Naxxramas); both spellings, the first is likelier
  "Human Footman", "Human Charger", "Human Cleric", "Human Conjurer", "Conjured Water Elemental", "King Llane", -- Karazhan chess, Alliance side
  "Orc Grunt", "Orc Wolf", "Orc Necrolyte", "Orc Warlock", "Summoned Daemon", "Warchief Blackhand",            -- Karazhan chess, Horde side
  "Power of the Blue Flight",                     -- Kil'jaeden's blue dragon (Sunwell); unsure of the unit name
}
-- [channeling:Spell,pet]: the player's own channel while a pet bar is up. Eyes of the Beast (the hunter's own pet) is deliberately not here.
P.CHANNELS = {
  "Mind Control",                                 -- priest
  "Gnomish Mind Control Cap",                     -- engineering; unsure it is a channel of this name
  "Control Piece",                                -- Karazhan chess; unsure
  "Possess",                                      -- Razorgore's orb; unsure
  "Power of the Blue Flight",                     -- unsure
}

-- Names that a player's own pet can carry (an unrenamed hunter pet is named after its family): never accepted from the command.
local OWN = {}
for _, n in ipairs({ "bat", "bear", "boar", "carrion bird", "cat", "crab", "crocolisk", "dragonhawk", "gorilla", "hyena", "nether ray", "owl", "raptor",
  "ravager", "scorpid", "serpent", "spider", "sporebat", "tallstrider", "turtle", "warp stalker", "wind serpent", "wolf",
  "imp", "voidwalker", "succubus", "felhunter", "felguard", "water elemental" }) do OWN[n] = true end

local function saved()
  local db = _G.AztraForeverUIDB
  if type(db) ~= "table" then return end
  if type(db.possessNames) ~= "table" then db.possessNames = {} end
  return db.possessNames
end

function P.Names()
  local out = {}
  for _, n in ipairs(P.UNITS) do out[#out + 1] = n end
  for _, n in ipairs(saved() or {}) do out[#out + 1] = n end
  return out
end

local function channelClause() return "[channeling:" .. table.concat(P.CHANNELS, "/") .. ",pet]" end
local function petClause() return "[pet:" .. table.concat(P.Names(), "/") .. "]" end
function P.Driver() return channelClause() .. "on;" .. petClause() .. "on;off" end
function P.PetDriver() return channelClause() .. "hide;" .. petClause() .. "hide;[pet]show;hide" end

-- Restricted code. Only bar 1's buttons 1..10 are covered (11 and 12 stay usable). A restricted handle's Show / Hide rewrite "statehidden"
-- unless told to skip it (the `true`). The mark keeps the client's ActionButton_Update from showing a covered button again: "afui" keeps its
-- key through a rebind (Bindings.lua), "afuih" was already hidden by the Icons setting and gets none. A covered button comes back shown;
-- the relayout after combat hides the empty ones again when "Always Show Buttons" is off.
P.SNIPPET = [[
  local on = newstate == "on"
  local i = 1
  local b = self:GetFrameRef("m1")
  while b do
    local mark = b:GetAttribute("statehidden")
    if on then
      if mark ~= "afui" and mark ~= "afuih" then
        if mark then b:SetAttribute("statehidden", "afuih") else b:SetAttribute("statehidden", "afui") end
      end
      b:Hide(true)
    elseif mark == "afuih" then
      b:SetAttribute("statehidden", true)
    elseif mark == "afui" then
      b:SetAttribute("statehidden", nil)
      b:Show(true)
    end
    i = i + 1
    b = self:GetFrameRef("m" .. i)
  end
  self:ClearBindings()
  if on then
    for n = 1, 10 do
      local k = 1
      local key = self:GetAttribute("key" .. n .. "-" .. k)
      while key do
        self:SetBindingClick(true, key, "AFUI_PossessSkillButton" .. n)
        k = k + 1
        key = self:GetAttribute("key" .. n .. "-" .. k)
      end
    end
    self:Show(true)
  else
    self:Hide(true)
  end
]]

---------------------------------------------------------------- look
-- name, texture, isToken, isActive, autoCastAllowed, autoCastEnabled; an older signature has a subtext before the texture.
function P.ActionInfo(i)
  if not _G.GetPetActionInfo then return end
  local name, a, b, c, d, e, f = GetPetActionInfo(i)
  local texture, token, active, allowed, enabled = a, b, c, d, e
  if type(b) == "string" or (type(b) == "number" and b > 1) then texture, token, active, allowed, enabled = b, c, d, e, f end
  if token then name, texture = _G[name] or name, _G[texture] or texture end
  return name, texture, token, active, allowed, enabled
end

local function UpdateButton(b)
  local i = b:GetID()
  local name, texture, _, active, allowed, enabled = P.ActionInfo(i)
  local icon = _G[b:GetName() .. "Icon"]
  if name and texture then
    icon:SetTexture(texture); icon:Show()
    if _G.GetPetActionSlotUsable then icon:SetDesaturated(not GetPetActionSlotUsable(i)) end
  else
    icon:Hide()
  end
  b:SetChecked(name and active and true or false)
  if name and allowed then b.autocast:SetAlpha(enabled and 1 or 0.4); b.autocast:Show() else b.autocast:Hide() end
  local set = _G.CooldownFrame_Set or _G.CooldownFrame_SetTimer
  if set and _G.GetPetActionCooldown then
    local start, duration, enable = GetPetActionCooldown(i)
    set(b.afuiCooldown or _G[b:GetName() .. "Cooldown"], start or 0, duration or 0, enable or 0)
  end
end

local function Tooltip(b)
  local name, _, token = P.ActionInfo(b:GetID())
  if not name or not GameTooltip then return end
  if _G.GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, b) else GameTooltip:SetOwner(b, "ANCHOR_RIGHT") end
  if token then GameTooltip:SetText(name, 1, 1, 1) else GameTooltip:SetPetAction(b:GetID()) end
  GameTooltip:Show()
end

function P.Refresh()
  if not (P.header and P.header:IsShown()) then return end
  for _, b in ipairs(P.buttons) do UpdateButton(b) end
end

---------------------------------------------------------------- build (out of combat)
-- Slots can change while bar 1 is covered (a page change): lay it out again once the unit is gone.
local function Relayout() AFUI.Bars.main.ApplySettings(AFUI.Bars.main.settings) end
local function Build()
  local main = AFUI.Bars.main
  local header = CreateFrame("Frame", "AFUI_PossessSkills", main.frame, "SecureHandlerStateTemplate")
  header:SetAllPoints(main.frame)
  header:Hide()
  P.header, P.buttons = header, {}
  for i = 1, COUNT do header:SetFrameRef("m" .. i, main.buttons[i]) end
  header:SetAttribute("_onstate-possess", P.SNIPPET)
  for i = 1, COUNT do
    local name = PREFIX .. i
    local b = CreateFrame("CheckButton", name, header, "SecureActionButtonTemplate")
    b:SetID(i)
    b:SetFrameLevel((main.buttons[i]:GetFrameLevel() or 1) + 1)
    b:CreateTexture(name .. "Icon", "BACKGROUND")
    b:CreateFontString(name .. "HotKey", "OVERLAY", "NumberFontNormalSmallGray")
    b:CreateFontString(name .. "Count", "OVERLAY", "NumberFontNormal")
    CreateFrame("Cooldown", name .. "Cooldown", b, "CooldownFrameTemplate")
    b:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
    AFUI.SkinButton(b, SIZE)
    b.autocast = b:CreateTexture(nil, "OVERLAY")
    b.autocast:SetTexture("Interface\\Buttons\\UI-AutoCastableOverlay")
    b.autocast:SetPoint("CENTER", b, "CENTER", 0, 0); b.autocast:SetWidth(SIZE * 1.7); b.autocast:SetHeight(SIZE * 1.7)
    b.autocast:Hide()
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false) -- registered for the release only: the client's key-down cvar must not swallow the press
    b:SetAttribute("type", "pet")
    b:SetAttribute("action", i)
    b:SetScript("OnEnter", Tooltip)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    for _, s in ipairs({ "OnEnter", "OnLeave" }) do -- bar 1 set to "mouseover" fades in and out under ours too
      local fn = main.frame:GetScript(s)
      if fn then b:HookScript(s, fn) end
    end
    b:SetScript("PostClick", UpdateButton)
    P.buttons[i] = b
  end
  header:SetScript("OnShow", function() P.Refresh(); P.Record() end)
  header:SetScript("OnHide", function() -- also fires when the whole UI hides: only a finished possession counts
    if header:GetAttribute("state-possess") ~= "on" then AFUI.RunOutOfCombat(Relayout) end
  end)
end

-- Bar 1's Edit Mode layout (at least ten places, so no ability is lost on a shorter bar) and its keys.
local function Prepare()
  local s = AFUI.Bars.main.settings
  local points = AFUI.LayoutButtons(math.max(s.numIcons, COUNT), s.numRows, SIZE, s.padding, s.orientation == "Vertical")
  for i, b in ipairs(P.buttons) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", P.header, "TOPLEFT", points[i][1], points[i][2])
    local keys = { GetBindingKey("ACTIONBUTTON" .. i) }
    local k = 1
    while keys[k] or P.header:GetAttribute("key" .. i .. "-" .. k) do
      P.header:SetAttribute("key" .. i .. "-" .. k, keys[k])
      k = k + 1
    end
    local hotkey = _G[b:GetName() .. "HotKey"]
    hotkey:SetWidth(36); hotkey:SetJustifyH("RIGHT")
    hotkey:SetText(keys[1] and AFUI.HotkeyText(keys[1]) or "")
  end
end

local function Apply()
  if AFUI.IS_243 or not AFUI.ModuleEnabled("actionbars") then return end
  local on = AFUI.GetSetting(KEY, true) ~= false
  if not on and not P.driven then return end
  if on then
    if not P.header then Build() end
    Prepare()
  end
  local driver = on and P.Driver() or nil
  if driver ~= P.driven then
    P.driven = driver
    if driver then RegisterStateDriver(P.header, "possess", driver)
    else UnregisterStateDriver(P.header, "possess"); P.header:SetAttribute("state-possess", "off") end
    if AFUI.SetPetBarDriver then AFUI.SetPetBarDriver(driver and P.PetDriver() or "[pet]show;hide") end
  end
  if driver then -- bar 1 was just laid out or rebound: run the snippet again on the state it is in
    P.header:SetAttribute("state-possess", P.header:GetAttribute("state-possess") or "off")
    P.Refresh()
  end
end
-- Bindings.lua calls this after every rebind (login, UPDATE_BINDINGS, a relayout of a bar).
function P.Apply() AFUI.RunOutOfCombat(Apply) end

if not AFUI.IS_243 then AFUI.ProvideSetting(KEY, true) end -- the option is listed on 2.5.3 only
AFUI.OnSettingChanged(KEY, P.Apply)
AFUI.RegisterModule("PossessSkills", { OnLogin = P.Apply })
for _, e in ipairs({ "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "PET_BAR_UPDATE_USABLE", "UNIT_PET" }) do
  AFUI.On(e, function() P.Refresh() end)
end

---------------------------------------------------------------- diagnostics
local function ask(fn, ...)
  local f = _G[fn]
  if type(f) ~= "function" then return end
  local ok, a, b = pcall(f, ...)
  if ok then return a, b end
end

-- A pet bar that is not the player's ordinary pet: remember what the client says about it, so a missed or misnamed mechanic can be fixed.
function P.Record()
  local db = _G.AztraForeverUIDB
  if AFUI.IS_243 or type(db) ~= "table" or not ask("UnitExists", "pet") then return end
  local family = ask("UnitCreatureFamily", "pet")
  local possessed = ask("UnitIsPossessed", "pet") and true or false
  local charmed = (ask("UnitIsCharmed", "player") or ask("UnitIsPossessed", "player")) and true or false
  local active = P.header and P.header:IsShown() and true or false
  if family and not (possessed or charmed or active) then return end
  local name = ask("UnitName", "pet")
  if not name then return end
  -- privacy: never another player's name, never the name a hunter or warlock gave their pet
  local _, class = ask("UnitClass", "player")
  if ask("UnitIsPlayer", "pet") then name = "<player>"
  elseif family and (class == "HUNTER" or class == "WARLOCK") then name = "<own pet>" end
  local actions = {}
  for i = 1, COUNT do
    local a = ask("GetPetActionInfo", i)
    actions[i] = a and tostring(a) or "-"
  end
  local entry = { name = name, family = family or "-", possessed = possessed, charmed = charmed, bonus = ask("GetBonusBarOffset") or "?",
    channel = ask("UnitChannelInfo", "player") or "-", active = active, actions = table.concat(actions, ",") }
  if type(db.possessLog) ~= "table" then db.possessLog = {} end
  local log = db.possessLog
  for i = #log, 1, -1 do if log[i].name == name and log[i].active == active then table.remove(log, i) end end
  log[#log + 1] = entry
  while #log > P.LOG_MAX do table.remove(log, 1) end
end
-- after the state driver had its turn (it polls every 0.2 s)
local function Later() P.Record(); if _G.C_Timer then C_Timer.After(0.5, P.Record) end end
for _, e in ipairs({ "UNIT_PET", "PET_BAR_UPDATE" }) do AFUI.On(e, Later) end

-- /afui bug and /afui bars
function P.Lines()
  if AFUI.IS_243 then return {} end
  local out = { "possess skills: setting=" .. tostring(AFUI.PeekSetting(KEY, true)) .. " active=" .. tostring(P.header and P.header:IsShown() and true or false)
    .. " added=" .. table.concat(saved() or {}, "/") }
  local log = _G.AztraForeverUIDB and AztraForeverUIDB.possessLog or {}
  for i = math.max(#log - 3, 1), #log do
    local e = log[i]
    out[#out + 1] = string.format("seen %d: name=%s family=%s possessed=%s charmed=%s bonus=%s channel=%s active=%s actions=%s", i, tostring(e.name),
      tostring(e.family), tostring(e.possessed), tostring(e.charmed), tostring(e.bonus), tostring(e.channel), tostring(e.active), tostring(e.actions))
  end
  return out
end

---------------------------------------------------------------- /afui possessname
local function say(msg) AFUI.Print("Aztra's Forever UI: " .. msg) end
function P.Command(rest)
  local list = saved()
  if not list then return say("saved variables are not loaded yet.") end
  rest = tostring(rest or ""):match("^%s*(.-)%s*$")
  if rest == "" then
    return say("added possessed unit names: " .. (list[1] and table.concat(list, ", ") or "none") .. ". /afui possessname <name> adds one, /afui possessname remove <name> takes it away.")
  end
  local gone = rest:match("^[Rr]emove%s+(.+)$")
  if gone then
    for i, n in ipairs(list) do
      if n:lower() == gone:lower() then table.remove(list, i); P.Apply(); return say("removed " .. n .. ".") end
    end
    return say(gone .. " is not in your list.")
  end
  -- these characters would break the macro condition
  if rest:find("[%[%];,/|%c]") or #rest > 60 then return say("that is not a unit name.") end
  if OWN[rest:lower()] then return say(rest .. " is a name your own pet can have: not added.") end
  for _, n in ipairs(P.Names()) do if n:lower() == rest:lower() then return say(n .. " is already listed.") end end
  list[#list + 1] = rest
  P.Apply()
  say("added " .. rest .. (_G.InCombatLockdown and InCombatLockdown() and " (applies after combat)." or "."))
  if not rest:find(" ") then say("a one word name could also be a pet of yours; it would take over bar 1 too.") end
end
AFUI.Slash.Register("possessname", P.Command, "add the name of a controlled unit whose skills belong on bar 1 (English or your client's name)", "/afui possessname [remove] <name>")
