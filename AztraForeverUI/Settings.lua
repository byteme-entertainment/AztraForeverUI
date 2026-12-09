-- The "Aztra's Forever UI" settings window: /afui, /afui config, the Game Menu button and the gear in the Edit Mode dialog.
-- Forever's metal portrait frame (WinKit.window), the side tabs of its other windows (one per category), a scrolled two-column grid (label on the left, the control right-aligned in
-- a fixed column: Edit Mode's checkbox / dropdown / slider / red button), a tooltip on every option, "Defaults" (this page) and "Okay".
-- A search box in the title row lists the matching options of every page in the same grid (label or tooltip, plain text).
-- It never touches Blizzard's own option windows. Everything is our own frames: it opens in combat too.
--
-- HOW A MODULE OFFERS AN OPTION
--   Read it with AFUI.GetSetting("key", default) (Compat.lua). Asking marks the key "provided"; this panel lists an option only once its key was asked for (or its `requires`
--   says so), so an option whose feature is not in this build never shows. The options of the planned features are declared below (label, tooltip, default): a module only has to
--   read its key. To declare one more:
--     AFUI.Settings.Register{ category = "chat", key = "chatFoo", type = "check" | "dropdown" | "slider" | "button" | "text", label = "...", tooltip = "...", default = true,
--       values = { "a", { "b", "Shown label" } } (dropdown), min = 0, max = 1, step = 0.1, format = "%.1f" (slider), onClick = fn (button), text = "..." | fn, lines = n (text),
--       get = fn / set = fn (a value that lives elsewhere), requires = fn -> bool (visible when it says so, instead of the provided rule) }
--   and react to a change with AFUI.OnSettingChanged("chatFoo", function(value) ... end). Categories: general, profiles, actionbars, chat, tooltips, nameplates, tracker, windows, compat, about.
AFUI = AFUI or {}
local S = {}
AFUI.Settings = S

S.W, S.H = 640, 650 -- 650 fits ten side tabs at Forever's full pitch
S.LIST_W, S.COL_W, S.GAP, S.ROW_H, S.ROW_GAP = 580, 285, 10, 34, 2
S.LIST_X, S.LIST_Y, S.LIST_BOTTOM = 20, -92, 56 -- the list's TOPLEFT in the window, and the strip under it (the Defaults / Okay buttons)
S.TAB_H, S.TAB_TOP, S.TAB_PITCH, S.ARROW_H = 55, 60, 57, 18 -- side tab height, first tab's distance from the window top, Forever's pitch (never squeezed), scroll arrow height
S.TITLE = "Aztra's Forever UI"
S.CATEGORIES = {
  { key = "general", label = "General", icon = "Trade_Engineering", desc = "Windows, layouts and the setup helper." },
  { key = "profiles", label = "Profiles", icon = "INV_Shirt_GuildTabard_01", desc = "Save, copy, switch, export and import the whole configuration." },
  { key = "actionbars", label = "Action Bars", icon = "INV_Shield_06", desc = "What the action buttons show." },
  { key = "chat", label = "Chat", icon = "INV_Misc_Note_01", desc = "How the chat window looks and what its text does." },
  { key = "tooltips", label = "Tooltips & Bags", icon = "INV_Misc_Gem_01", desc = "Tooltips, vendor helpers and the details on bag and gear slots." },
  { key = "nameplates", label = "Nameplates", icon = "Ability_Marksmanship", desc = "The plates over units in the world." },
  { key = "tracker", label = "Tracker & Map", icon = "INV_Misc_Map_01", desc = "Quests on the tracker and on the map." },
  { key = "windows", label = "Windows", icon = "Spell_Holy_MagicalSentry", desc = "Aztra's Forever UI's version of each window, or Blizzard's own." },
  { key = "compat", label = "Compatibility", icon = "INV_Misc_Spyglass_03", desc = "Other addons that draw the same things, and what Aztra's Forever UI does about them." },
  { key = "about", label = "About", icon = "INV_Misc_Book_09", desc = "What this addon is and how to reach it." },
}
S.current = "general"
S.query = "" -- the search text, trimmed; "" = no search
S.SEARCH_W = 180

-- How many side tabs fit at the full pitch (8 px bottom margin); when not all n do, a down arrow takes the bottom strip and the column scrolls.
function S.TabCapacity(n)
  n = n or #S.CATEGORIES
  local function fit(reserve) return math.floor((S.H - S.TAB_TOP - 8 - reserve - S.TAB_H) / S.TAB_PITCH) + 1 end
  if n <= fit(0) then return n end
  return fit(S.ARROW_H)
end
S.tabFirst = 1 -- first visible category when the column scrolls
-- y (negative, from the window top) of side tab i of n, or nil when it is scrolled out of view
function S.TabY(i, n)
  n = n or #S.CATEGORIES
  local cap = S.TabCapacity(n)
  local first = math.max(1, math.min(S.tabFirst, n - cap + 1))
  if i < first or i >= first + cap then return nil end
  return -S.TAB_TOP - (i - first) * S.TAB_PITCH
end
function S.LayoutTabs()
  local w = S.Frame()
  if not (S.tabs and w) then return end
  local n = #S.CATEGORIES
  local cap = S.TabCapacity(n)
  S.tabFirst = math.max(1, math.min(S.tabFirst, n - cap + 1))
  for i, b in ipairs(S.tabs) do
    local y = S.TabY(i, n)
    if y then b:ClearAllPoints(); b:SetPoint("TOPLEFT", w, "TOPRIGHT", 0, y); b:Show() else b:Hide() end
  end
  if S.tabUp then
    if S.tabFirst > 1 then S.tabUp:Show() else S.tabUp:Hide() end
    if S.tabFirst + cap - 1 < n then S.tabDown:Show() else S.tabDown:Hide() end
  end
end
-- scroll the column by d tabs, or just far enough that tab `ensure` is in view
function S.TabScroll(d, ensure)
  local cap = S.TabCapacity(#S.CATEGORIES)
  local first = S.tabFirst + (d or 0)
  if ensure then if ensure < first then first = ensure elseif ensure >= first + cap then first = ensure - cap + 1 end end
  S.tabFirst = math.max(1, math.min(first, #S.CATEGORIES - cap + 1))
  S.LayoutTabs()
end

local function K() return AFUI.WinKit end
local function P() return AFUI.Professions and AFUI.Professions.Kit end
local function EW() return AFUI.EditModeWidgets end
local function say(msg) if AFUI.Print then AFUI.Print("|cffffd100Aztra's Forever UI|r: " .. msg) end end
local function safe(fn, ...) if type(fn) == "function" then local n, a = select("#", ...), { ... }; return xpcall(function() return fn(unpack(a, 1, n)) end, geterrorhandler()) end end

local function categoryIndex(key)
  for i, c in ipairs(S.CATEGORIES) do if c.key == key then return i end end
end

---------------------------------------------------------------- registry
local TYPES = { check = true, dropdown = true, slider = true, button = true, text = true }
S.entries = {}
local watched = {} -- keys whose changes refresh the open window

-- Adds (or replaces, same key / id) one option. false when it is malformed: a bad entry from another module must never break the panel.
function S.Register(o)
  if type(o) ~= "table" or not categoryIndex(o.category) then return false end
  o.type = o.type or "check"
  if not TYPES[o.type] then return false end
  local valued = o.type == "check" or o.type == "dropdown" or o.type == "slider"
  if valued and type(o.key) ~= "string" then return false end
  if o.type == "dropdown" and (type(o.values) ~= "table" or #o.values == 0) then return false end
  if o.type == "slider" and not (tonumber(o.min) and tonumber(o.max) and tonumber(o.step)) then return false end
  if o.type == "button" and type(o.onClick) ~= "function" then return false end
  if o.type ~= "text" and type(o.label) ~= "string" then return false end
  o.id = o.key or o.id or o.label
  if o.key and not watched[o.key] then -- a change made elsewhere (a slash command, Edit Mode) shows in the open window
    watched[o.key] = true
    AFUI.OnSettingChanged(o.key, function() S.Refresh() end)
  end
  for i, e in ipairs(S.entries) do
    if e.id == o.id then S.entries[i] = o; return true end
  end
  S.entries[#S.entries + 1] = o
  return true
end

-- Shown or not: `requires` decides when there is one; otherwise a valued option shows once its key was asked for; a button / text always shows.
function S.Visible(o)
  if o.requires then
    local ok, v = pcall(o.requires)
    return ok and v and true or false
  end
  if o.type == "button" or o.type == "text" then return true end
  return AFUI.SettingsProvided ~= nil and AFUI.SettingsProvided[o.key] == true
end

function S.Entries(category)
  local out = {}
  for _, o in ipairs(S.entries) do
    if o.category == category and S.Visible(o) then out[#out + 1] = o end
  end
  return out
end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- Every visible option of every page (in page order) whose label or tooltip contains the text, any case, no patterns.
function S.Search(text)
  local out, q = {}, trim(text):lower()
  if q == "" then return out end
  local function has(s) return type(s) == "string" and s:lower():find(q, 1, true) ~= nil end
  for _, c in ipairs(S.CATEGORIES) do
    for _, o in ipairs(S.Entries(c.key)) do
      if o.type ~= "text" and (has(o.label) or has(o.tooltip)) then out[#out + 1] = o end
    end
  end
  return out
end

-- What the list holds: the search results, else the current page.
function S.Shown()
  if S.query ~= "" then return S.Search(S.query) end
  return S.Entries(S.current)
end

function S.SetSearch(text)
  local q = trim(text)
  if q ~= S.query then -- the client's OnTextChanged also fires for our own SetText: no second rebuild (it would jump the scroll)
    S.query = q
    S.Rebuild()
  end
  return #S.Search(q)
end

function S.SearchSummary(n, query, pageLabel)
  local found = n == 0 and "No option matches" or n == 1 and "1 option matches" or (n .. " options match")
  return found .. ' "' .. query .. '". Esc or the X goes back to ' .. pageLabel .. "."
end

-- The value of an option, read without providing its key.
function S.Value(o)
  if o.get then
    local ok, v = pcall(o.get)
    if ok and v ~= nil then return v end
    return o.default
  end
  return AFUI.PeekSetting(o.key, o.default)
end

function S.Set(o, value)
  if o.set then safe(o.set, value) else AFUI.SetSetting(o.key, value) end
  S.Refresh()
end

-- A dropdown's choices as { value, label }.
function S.Choices(o)
  local out = {}
  for _, v in ipairs(o.values or {}) do
    if type(v) == "table" then out[#out + 1] = { v[1], v[2] or tostring(v[1]) } else out[#out + 1] = { v, tostring(v) } end
  end
  return out
end

-- How a value reads in the UI ("On", the choice's label, a formatted number).
function S.Display(o, v)
  if o.type == "check" then return v and "On" or "Off" end
  if o.type == "dropdown" then
    for _, c in ipairs(S.Choices(o)) do if c[1] == v then return c[2] end end
    return tostring(v)
  end
  if o.type == "slider" then return string.format(o.format or "%d", tonumber(v) or 0) end
  return tostring(v)
end

-- "Defaults": every option of the page back to its default (a button / text has none). Returns how many changed.
function S.ResetCategory(category)
  local n = 0
  for _, o in ipairs(S.Entries(category)) do
    if o.type == "check" or o.type == "dropdown" or o.type == "slider" then
      local d = o.default
      if o.resetTo then local ok, v = pcall(o.resetTo); if ok and v ~= nil then d = v end end -- a default that depends on the other addons loaded (Compatibility)
      if d ~= nil and S.Value(o) ~= d then S.Set(o, d); n = n + 1 end
    end
  end
  return n
end

---------------------------------------------------------------- layout (pure)
-- items = { { span = 1 | 2, h = height } } in order -> { { x, y, w, h } } (y down from the list's top) and the total height. Two columns; a full-row item starts a new row.
function S.Grid(items, colW, gap, rowGap)
  local out, y, col, rowH = {}, 0, 0, 0
  for i, it in ipairs(items) do
    local span = it.span == 2 and 2 or 1
    if span == 2 and col ~= 0 then y = y + rowH + rowGap; col, rowH = 0, 0 end
    out[i] = { x = col * (colW + gap), y = y, w = span == 2 and (2 * colW + gap) or colW, h = it.h }
    rowH = math.max(rowH, it.h)
    if span == 2 or col == 1 then y = y + rowH + rowGap; col, rowH = 0, 0 else col = 1 end
  end
  local total = col ~= 0 and (y + rowH) or (y - rowGap)
  return out, math.max(total, 0)
end

function S.ItemHeight(o)
  if o.type == "slider" then return 44 end
  if o.type == "text" then return (o.lines or 1) * 16 + 8 end
  return S.ROW_H
end
function S.Span(o) return (o.type == "slider" or o.type == "text") and 2 or 1 end

-- A label wider than the room beside its control is cut by the client: the room (px) a label has in a cell, and a conservative width of the text (7.2 px a character at 14).
function S.LabelRoom(o)
  if o.type == "check" then return S.COL_W - 8 - 44 end
  if o.type == "dropdown" then return S.COL_W - 8 - 146 end
  if o.type == "slider" then return 2 * S.COL_W + S.GAP - 8 - 300 end
  return S.COL_W - 16
end
function S.LabelWidth(o) return #(o.label or "") * 7.2 end

---------------------------------------------------------------- the planned options (a module only has to read its key)
local function def(o) S.Register(o) end

-- General: buttons for what already exists
def { category = "general", type = "button", id = "resetWindows", label = "Reset window positions",
  tooltip = "Puts every Aztra's Forever UI window back where it opens by default. The same as /afui resetwindows.",
  requires = function() return AFUI.WinKit ~= nil end,
  onClick = function() AFUI.WinKit.resetWindows(); say("window positions reset.") end }
def { category = "general", type = "button", id = "resetEditMode", label = "Reset Edit Mode layout to Modern",
  tooltip = "Switches this character to the Modern preset: every HUD element goes back to Forever's default place. Your saved layouts stay in the list.",
  requires = function() return AFUI.EditModeDialog ~= nil and AFUI.Layouts ~= nil end,
  onClick = function()
    if InCombatLockdown and InCombatLockdown() then say("not in combat."); return end
    if AFUI.EditModeDialog.Switch("preset", "Modern") then say("layout reset to Modern.") end
  end }
def { category = "general", type = "button", id = "openEditMode", label = "Open Edit Mode",
  tooltip = "Move, resize and save the HUD. The same as /editmode.",
  requires = function() return AFUI.EditMode ~= nil and AFUI.EditMode.Open ~= nil end,
  onClick = function() S.Close(); AFUI.EditMode.Open() end }
def { category = "general", type = "button", id = "wizard", label = "Run the setup wizard again",
  tooltip = "The first-run helper: the UI scale Forever is drawn at, nameplates, the Modern or Classic layout, vendor helpers and addons that clash. The same as /afui wizard.",
  requires = function() return AFUI.Wizard ~= nil end,
  onClick = function() AFUI.Wizard.Show() end }
def { category = "general", type = "button", id = "news", label = "What's new",
  tooltip = "The changes in this version: the window shown once after an update. The same as /afui news.",
  requires = function() return AFUI.Wizard ~= nil and AFUI.Wizard.ShowNews ~= nil end,
  onClick = function() AFUI.Wizard.ShowNews() end }
def { category = "general", type = "button", id = "commands", label = "List the slash commands",
  tooltip = "Prints every /afui command in the chat window. The same as /afui help.",
  onClick = function() AFUI.Slash.Help() end }

-- Action bars (ActionBars / BarExtras)
def { category = "actionbars", key = "bagBarMode", type = "dropdown", label = "Bag bar", default = "full",
  values = { { "full", "Full row" }, { "single", "Single icon" }, { "hidden", "Hidden" } },
  tooltip = "Full row: the backpack and your four bags. Single icon: one backpack button that shows your free slots and opens or closes every bag. Hidden: no bag bar at all; the B key and your key bindings still open the bags." }
def { category = "actionbars", key = "cooldownNumbers", label = "Cooldown numbers", default = true,
  tooltip = "Shows the time left as a number on a button that is on cooldown." }
def { category = "actionbars", key = "showHotkeys", label = "Key bindings on buttons", default = true,
  tooltip = "Shows the key bound to each action button in its corner." }
def { category = "actionbars", key = "showMacroNames", label = "Macro names on buttons", default = true,
  tooltip = "Shows a macro's name along the bottom of its button." }
def { category = "actionbars", key = "rangeTint", label = "Tint buttons out of range", default = true,
  tooltip = "Turns the icon of an ability red when its target is out of range or it cannot be used." }
def { category = "actionbars", key = "procGlow", label = "Glow on procs", default = true,
  tooltip = "Lights the border of a button when its ability just became usable (a proc)." }

def { category = "actionbars", key = "possessSkills", label = "Possessed unit's skills on bar 1", default = true,
  tooltip = "While you control another unit (Teron Gorefiend's ghost, Mind Control, the Karazhan chess pieces ...) its abilities replace your spells on bar 1 and the pet bar steps aside. /afui possessname adds a unit that is missed." }

-- Chat
def { category = "chat", key = "chatTimestamps", type = "dropdown", label = "Chat timestamps", default = "none",
  values = { { "none", "None" }, "15:27", "15:27:32", "03:27 PM", "03:27:32 PM" },
  tooltip = "Puts the time in front of every chat line, in the format you pick. The 24 hour formats start at 15:27, the 12 hour ones carry AM / PM." }
def { category = "chat", key = "chatFade", label = "Fade the chat window", default = true,
  tooltip = "The chat text and its tabs fade out after a while without activity and come back when you hover the window or a message arrives." }
def { category = "chat", key = "chatCopyLinks", label = "Click a web link to copy it", default = true,
  tooltip = "A web address in chat becomes a link: click it to open a box with the address selected, ready for Ctrl+C." }
def { category = "chat", key = "chatStrip", label = "Show the chat tab strip", default = true,
  tooltip = "The row of chat tabs above the chat window." }

def { category = "chat", key = "chatKeepHistory", label = "Keep chat between sessions", default = true,
  tooltip = "The last lines of every chat window (not the combat log) come back after /reload or a new login. Turning it off also erases what was saved. /afui chatlog clear erases it too." }
def { category = "chat", key = "chatGuildInWindow", label = "Guild chat in chat window", default = false,
  tooltip = "Off: guild and officer chat only appear in the Guild & Communities window (J). On: they also show in the chat windows." }

-- Tooltips and bags
def { category = "tooltips", key = "tooltipSellPrice", label = "Vendor price in tooltips", default = true,
  tooltip = "Adds what a vendor pays for an item to its tooltip." }
def { category = "tooltips", key = "bagItemLevel", label = "Item level in the bags", default = true,
  tooltip = "Writes the item level of each piece of gear in the corner of its bag slot." }
def { category = "tooltips", key = "charItemLevel", label = "Item level on the character", default = true,
  tooltip = "Writes the item level of each equipped piece on its slot in the character window, and your average above the weapons." }
def { category = "tooltips", key = "charGearScore", label = "GearScore on the character", default = true,
  tooltip = "Shows GearScore above the weapon slots, on your character and on players you inspect: grey, green, blue, purple or orange by how high it is." }
def { category = "tooltips", key = "sellJunkButton", label = "Sell Junk button at vendors", default = true,
  tooltip = "Adds a button to the vendor window that sells every grey item in your bags at once." }
def { category = "tooltips", key = "autoSellJunk", label = "Sell junk automatically", default = false,
  tooltip = "Sells the grey items in your bags as soon as you open a vendor window. Off by default: it cannot be undone except by buying the items back." }
def { category = "tooltips", key = "autoRepair", label = "Repair automatically", default = false,
  tooltip = "Repairs all your gear with your own gold when you open a vendor that can repair. Hold Shift while opening the window to skip it once." }
def { category = "tooltips", key = "bagNewGlow", label = "Glow on new items", default = true,
  tooltip = "Marks an item you just picked up with a glow in the bags until you move the mouse over it." }

def { category = "tooltips", key = "bagKeyring", label = "Show the keyring in the bags", default = true,
  tooltip = "In the combined bags window, shows your keys as a section at the end of the grid. The key button in the window's bottom strip does the same." }

-- Unit frames
def { category = "general", key = "barGlow", label = "Bar glow", default = true,
  tooltip = "A soft glow on the health and power bars of the unit frames, nameplates and party frames when health, mana, rage or energy changes. Off is the reduced-motion choice: no glow at all." }
def { category = "tooltips", key = "bagQuestMarker", label = "Quest item marker in the bags", default = true,
  tooltip = "Draws the quest border on the slot of every quest item, and an exclamation mark on one that starts a quest." }
def { category = "tooltips", key = "bagUpgradeArrow", label = "Upgrade arrow in the bags", default = true,
  tooltip = "Puts a green arrow on armor and weapons you can use whose item level is higher than what you wear in that slot. Rings and trinkets are compared with the weaker one." }
def { category = "tooltips", key = "bagAutoOpen", label = "Open bags automatically", default = true,
  tooltip = "Opens your bags when you talk to a vendor or open the bank, the mailbox, the auction house or a trade, and closes them again when that window closes. Bags you opened yourself stay open." }
def { category = "tooltips", key = "bagGroupCategory", label = "Group items by category", default = false,
  tooltip = "The Clean Up button sorts by category first: equipment, consumables, trade goods, quest, miscellaneous. After a clean up the combined bags window labels each group." }
def { category = "tooltips", key = "bagDontSell", label = "Don't sell marks (Alt-click)", default = true,
  tooltip = "Alt-click an item in your bags to lock it: a small lock appears and no junk selling, automatic or by button, ever sells it. Alt-click again to unlock. Off: the marks are hidden and ignored." }

-- Tooltip compare, item level and ids (Tooltips.lua), bag slots counter (Minimap.lua), tracker zones (Tracker.lua), combat text (CombatText.lua)
def { category = "tooltips", key = "tooltipCompareStats", label = "Compare stats with equipped", default = true,
  tooltip = "When the client shows the comparison tooltips (hold Shift over an item), the item's tooltip also lists what you would gain in green and lose in red against what you wear: stats, armor and weapon damage per second. Rings and trinkets are compared with both you wear, a two-hander with main hand and off hand together." }
def { category = "tooltips", key = "tooltipItemLevel", label = "Item level in tooltips", default = true,
  tooltip = "Adds an Item Level line to the tooltip of weapons and armor." }
def { category = "tooltips", key = "tooltipIds", label = "Show ItemID, SpellID and QuestID", default = false,
  tooltip = "Adds the numeric id to the tooltip of items, spells, buffs and quests. Useful for bug reports and for looking things up." }
def { category = "tooltips", key = "minimapBagSlots", label = "Free bag slots counter", default = false,
  tooltip = "A small free/total number above the bag bar. It turns red when three slots or fewer are left. Not shown with the single-icon bag bar, which has its own count." }
def { category = "tracker", key = "trackerZones", label = "Group quests by zone", default = true,
  tooltip = "The tracker groups quests under a zone header you can fold. The zone you are in comes first, and the quest selected in your quest log leads its zone. Off: one plain list." }
def { category = "general", key = "combatText", label = "Floating combat numbers", default = false,
  tooltip = "Damage and healing numbers drawn by this addon: yours on the right of the screen centre, what you take and receive on the left, crits larger with a flash. While on, the client's own damage and healing text is switched off (and put back when you turn this off)." }

-- Nameplates (the debuff row lives in NameplateAuras.lua, which keeps its own switch and the /afui npdebuffs command)
def { category = "nameplates", key = "npdebuffs", label = "Your debuffs on nameplates", default = true,
  tooltip = "Shows the debuffs you put on an enemy in a row above its nameplate. The same as /afui npdebuffs.",
  requires = function() return AFUI.NameplateAuras ~= nil end,
  get = function() return AFUI.NameplateAuras.Enabled() end,
  set = function(v) if AFUI.NameplateAuras.Enabled() ~= v then AFUI.NameplateAuras.Toggle() end end }
def { category = "nameplates", key = "nameplateTargetScale", type = "dropdown", label = "Target size", default = "subtle",
  values = { { "off", "Off" }, { "subtle", "Subtle" }, { "large", "Large" } },
  tooltip = "How much bigger the plate of your target is drawn. Off: the same size as the others. Subtle: a little bigger (8%). Large: 17% bigger.",
  requires = function() return AFUI.Nameplates ~= nil end }

-- Tracker and map
def { category = "tracker", key = "autoTrackQuests", label = "Track new quests automatically", default = true,
  tooltip = "A quest you accept is added to the quest tracker at once (once per quest: untick it and it stays off). Questie's own tracker has its own setting.",
  requires = function() return AFUI.Tracker ~= nil and AFUI.ModuleEnabled("tracker") end }
def { category = "tracker", key = "mapQuestPins", label = "Tracked quests on the map", default = true,
  tooltip = "Draws a numbered pin on the world map for each quest you track.",
  requires = function() return AFUI.MapQuestPins ~= nil end }
def { category = "tracker", key = "mapZoomButtons", label = "Always show zoom buttons", default = false,
  tooltip = "Keeps the + and - buttons beside the minimap visible. Off: they appear only while the mouse is over the minimap." }

-- Compatibility (AddonCompat.lua): which parts of the screen Aztra's Forever UI draws when another addon draws them too. Read when the game starts: a change shows after a reload.
local AC = AFUI.AddonCompat
if AC then
  def { category = "compat", type = "text", id = "compatWhat", lines = 3,
    text = "Some addons draw the same things as this one: bags, action bars, unit frames, chat, nameplates, the map. Tick what Aztra's Forever UI should draw; a part you leave off is left to the other addon. Until you choose, a part gives way to a loaded addon that draws it." }
  def { category = "compat", type = "text", id = "compatDetected", lines = 2, text = function() return AC.DetectedText() end }
  def { category = "compat", type = "text", id = "compatUse", lines = 1, text = "|cffffd100Use Aztra's Forever UI for:|r" }
  for _, grp in ipairs(AC.GROUPS) do
    if not grp.window then def { category = "compat", key = grp.key, label = grp.label, default = true, requires = function() return true end,
      tooltip = grp.tip .. " Off: Aztra's Forever UI does not draw this and leaves it to the other addon (or the game). On by default, off by default while an addon that draws the same thing is loaded and you have not chosen. A change shows after a reload.",
      get = function() return AC.Choice(grp.id) end, set = function(v) AC.SetChoice(grp.id, v) end, resetTo = function() return AC.Default(grp.id) end } end
  end
  def { category = "compat", type = "text", id = "compatPending", lines = 1, text = function() return AC.PendingText() end }
  def { category = "compat", type = "button", id = "compatReload", label = "Reload the UI to apply",
    tooltip = "Reloads the interface now (the same as /reload): the switches above are read when the game starts.",
    onClick = function() if _G.ReloadUI then ReloadUI() end end }
  def { category = "compat", type = "button", id = "compatNotice", label = "Show the clash notice again",
    tooltip = "Prints the chat notice about addons that draw the same things again. It is shown once per character at login, and again only for an addon that is new.",
    onClick = function() AC.ReshowNotice() end }
  def { category = "compat", type = "button", id = "compatReport", label = "Print the compatibility report",
    tooltip = "Prints every known addon that is loaded, what was done about it and the state of the switches, in the chat window. Paste it in a bug report. The same as /afui compat.",
    onClick = function() AC.Report() end }
end

-- Windows (AddonCompat.lua): one switch per window or HUD piece Aztra's Forever UI draws. On: ours. Off: the client's own, completely (no hook, skin, key or button of ours).
-- Read when the game starts, like the Compatibility switches: a change shows after a reload. The takeover switches of the Compatibility page (bags, action bars ...) are listed
-- here too, on the same keys, so a player finds every "use Blizzard's" choice in one place.
if AC then
  local function setBulk(on)
    for _, id in ipairs(AC.BulkIds()) do AC.SetChoice(id, on) end
    S.Refresh()
  end
  def { category = "windows", type = "text", id = "winWhat", lines = 3,
    text = "Tick a window to have Aztra's Forever UI draw it. Untick one to keep Blizzard's own version of just that window: nothing of ours touches it then (no skin, key, button or tooltip). Changes apply after a reload." }
  def { category = "windows", type = "button", id = "winAllBlizzard", label = "Use all Blizzard windows",
    tooltip = "Unticks every window below except the HUD section (minimap, buffs, action bars, unit frames, nameplates, chat, tooltips), which keep their own choice. Applies after a reload.",
    onClick = function() setBulk(false) end }
  def { category = "windows", type = "button", id = "winAllForever", label = "Use all Forever windows",
    tooltip = "Ticks every window below except the HUD section, which keeps its own choice. This includes the mailbox and the auction house, which are still beta. Applies after a reload.",
    onClick = function() setBulk(true) end }
  def { category = "windows", type = "text", id = "winPending", lines = 1, text = function() return AC.PendingText(true) end }
  def { category = "windows", type = "button", id = "winReload", label = "Reload the UI to apply",
    tooltip = "Reloads the interface now (the same as /reload): the switches below are read when the game starts.",
    onClick = function() if _G.ReloadUI then ReloadUI() end end }
  for i, sec in ipairs(AC.WINDOW_SECTIONS) do
    def { category = "windows", type = "text", id = "winHead" .. i, lines = 1, text = "|cffffd100" .. sec[1] .. "|r" }
    for _, id in ipairs(sec[2]) do
      local grp = AC.Group(id)
      if grp then
        local blizz = grp.window and "Blizzard's own version of this window stays" or "this is left to the game (or another addon)"
        def { category = "windows", key = grp.window and grp.key or ("win_" .. grp.key), label = grp.label, default = grp.default ~= false,
          requires = function() return true end,
          tooltip = grp.tip .. " Off: " .. blizz .. ", untouched. A change shows after a reload.",
          get = function() return AC.Choice(grp.id) end, set = function(v) AC.SetChoice(grp.id, v) end, resetTo = function() return AC.Default(grp.id) end }
      end
    end
  end
end

-- About
def { category = "about", type = "text", id = "aboutName", lines = 1,
  text = function() return "|cffffd100" .. S.TITLE .. "|r  " .. (S.Version() or "") end }
def { category = "about", type = "text", id = "aboutWhat", lines = 2,
  text = "Forever's default interface for the 2.5.3 client: the action bars, unit frames, nameplates, minimap, map, bags, chat, character, spellbook, talents and the other windows, drawn from Forever's own art." }
def { category = "about", type = "text", id = "aboutOptions", lines = 2,
  text = "Every option on the other pages takes effect at once. A page shows only the options this build can honour: a feature that is not part of it has none." }
def { category = "about", type = "text", id = "aboutCmds", lines = 2,
  text = "|cff66ccff/afui|r opens this window, |cff66ccff/afui help|r lists every slash command. Your window positions are kept per character." }

def { category = "about", type = "text", id = "aboutThanks", lines = 2,
  text = "|cffffd100Thank you for using and supporting Aztra's Forever UI.|r Made with love by Aztra." }
def { category = "about", type = "text", id = "aboutCrusader", lines = 2,
  text = function()
    local get = _G.GetAddOnMetadata
    local v = type(get) == "function" and get("AztraForeverUI", "Version") or nil
    v = v and (v:gsub("%-beta$", " Beta")) or ""
    return "|cffffd100Version " .. v .. ".|r This addon was specifically designed for |cff66ccffCrusader-Storm|r. Something wrong? Type |cff66ccff/afui bug|r and send the report." end }
-- WoW cannot open a browser: a link button shows the url in a small box, Ctrl+C copies it.
S.LINKS = {} -- add { id, label, url } entries here; each one becomes a button on the About page
S.LINK_HINT = "Press Ctrl+C to copy, then paste in your browser"
function S.ShowLink(l)
  if AFUI.ChatQoL and AFUI.ChatQoL.OpenUrl then return AFUI.ChatQoL.OpenUrl(l.url, l.label, S.LINK_HINT) end
  say(l.label .. ": " .. l.url) -- no copy box in this build: the chat line can still be selected
end
for _, l in ipairs(S.LINKS) do
  def { category = "about", type = "button", id = "aboutLink" .. l.id, label = l.label, onClick = function() S.ShowLink(l) end,
    tooltip = l.url .. "\nClick to show the link, then press Ctrl+C to copy it." }
end
def { category = "about", type = "text", id = "aboutRights", lines = 3,
  text = "|cffbfbfbfAll rights reserved. (c) 2026 ByteMe Entertainment.\nWorld of Warcraft and Forever UI artwork are property of Blizzard Entertainment.|r" }

function S.Version()
  local meta = _G.GetAddOnMetadata
  local v = type(meta) == "function" and meta("AztraForeverUI", "Version")
  return v and ("version " .. v) or nil
end

---------------------------------------------------------------- the window
local win, list, content, sf, header, desc, emptyText
local cells = {} -- entry id -> its cell frame

local function tipOn(cell, o, widgets)
  local function show()
    if not GameTooltip then return end
    GameTooltip:SetOwner(cell, "ANCHOR_RIGHT")
    GameTooltip:SetText(o.label or "", 1, 1, 1)
    if o.tooltip then GameTooltip:AddLine(o.tooltip, 1, 0.82, 0, true) end
    if o.default ~= nil and o.type ~= "button" then GameTooltip:AddLine("Default: " .. S.Display(o, o.default), 0.55, 0.55, 0.55) end
    if S.query ~= "" and o.category then GameTooltip:AddLine("Page: " .. S.CATEGORIES[categoryIndex(o.category)].label, 0.55, 0.55, 0.55) end
    GameTooltip:Show()
  end
  local function hide() if GameTooltip then GameTooltip:Hide() end end
  for _, w in ipairs(widgets) do
    w:HookScript("OnEnter", show)
    w:HookScript("OnLeave", hide)
  end
end

local function newCell(o)
  local Wd = EW()
  local span = S.Span(o)
  local w = span == 2 and (2 * S.COL_W + S.GAP) or S.COL_W
  local cell = CreateFrame(o.type == "text" and "Frame" or "Button", nil, content) -- a text row takes no mouse
  cell:SetWidth(w); cell:SetHeight(S.ItemHeight(o))
  cell.entry = o
  if o.type ~= "text" then local hl = cell:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(cell); AFUI.SetColor(hl, 1, 1, 1, 0.05) end
  local function label(text, room)
    local fs = cell:CreateFontString(nil, "OVERLAY", Wd.MEDIUM)
    fs:SetPoint("LEFT", cell, "LEFT", 8, 0); fs:SetWidth(room); fs:SetHeight(18); fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    fs:SetText(text)
    return fs
  end
  local control
  if o.type == "check" then
    cell.label = label(o.label, S.LabelRoom(o))
    control = Wd.Check(cell, "AFUI_Setting_" .. o.id, "", function(on) S.Set(o, on) end)
    control:SetPoint("RIGHT", cell, "RIGHT", -6, 0)
    cell:SetScript("OnClick", function() if control.Click then control:Click() end end)
  elseif o.type == "dropdown" then
    cell.label = label(o.label, S.LabelRoom(o))
    control = Wd.Dropdown(cell, "AFUI_Setting_" .. o.id, 130)
    control:SetPoint("RIGHT", cell, "RIGHT", -16, 0)
    control.SetItems(function()
      local items, cur = {}, S.Value(o)
      for _, c in ipairs(S.Choices(o)) do
        items[#items + 1] = { text = c[2], checked = c[1] == cur, func = function() S.Set(o, c[1]) end }
      end
      return items
    end)
  elseif o.type == "slider" then
    cell.label = label(o.label, S.LabelRoom(o))
    control = Wd.Slider(cell, "AFUI_Setting_" .. o.id, 240, o.min, o.max, o.step)
    control:SetPoint("RIGHT", cell, "RIGHT", -62, 0)
    control:SetScript("OnValueChanged", function(self)
      if cell.painting or not self.enabled then return end
      local v = math.floor(self:GetValue() / o.step + 0.5) * o.step
      if v ~= S.Value(o) then S.Set(o, v) else self.value:SetText(S.Display(o, v)) end
    end)
  elseif o.type == "button" then
    control = Wd.RedButton(cell, "AFUI_Setting_" .. o.id, o.label, w - 16, 28, "CENTER", 0, 0, function() safe(o.onClick) end)
  else -- text
    local fs = cell:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", cell, "TOPLEFT", 8, -4); fs:SetWidth(w - 16); fs:SetJustifyH("LEFT"); fs:SetHeight((o.lines or 1) * 16)
    cell.text = fs
  end
  cell.control = control
  if control and o.type ~= "text" then tipOn(cell, o, { cell, control }) end
  cells[o.id] = cell
  return cell
end

local function paint(o)
  local cell = cells[o.id]
  if not cell then return end
  local v = S.Value(o)
  if o.type == "check" then cell.control:SetChecked(v and true or false)
  elseif o.type == "dropdown" then cell.control:SetText(S.Display(o, v))
  elseif o.type == "slider" then
    cell.painting = true
    cell.control:SetValue(tonumber(v) or o.min); cell.control.value:SetText(S.Display(o, v))
    cell.painting = false
  elseif o.type == "text" then
    local t = type(o.text) == "function" and o.text() or o.text
    cell.text:SetText(t or "")
  end
end

-- The values of every shown cell, re-read (after a click, "Defaults", a slash command or another module's change).
-- The line under "Search results": a switch waiting for a reload matters more than the count (its own page's notice is not listed).
function S.SearchLine(n)
  local AC = AFUI.AddonCompat
  local pending = AC and AC.PendingText and AC.PendingText(true)
  if pending and pending:find("^Waiting") then return pending .. " Type /reload." end
  return S.SearchSummary(n, S.query, S.CATEGORIES[categoryIndex(S.current)].label)
end

function S.Refresh()
  if not (win and win:IsShown()) then return end
  local shown = S.Shown()
  for _, o in ipairs(shown) do paint(o) end
  if S.query ~= "" then desc:SetText(S.SearchLine(#shown)) end
end

-- The page: the cells of the current category in the grid, the scroll range and the empty message.
function S.Rebuild()
  if not win then return end
  local cat = S.CATEGORIES[categoryIndex(S.current)]
  local searching = S.query ~= ""
  for _, c in pairs(cells) do c:Hide() end
  local shown = S.Shown()
  header:SetText(searching and "Search results" or cat.label)
  desc:SetText(searching and S.SearchLine(#shown) or cat.desc or "")
  if searching then win.defaults:Hide() else win.defaults:Show() end
  local items = {}
  for i, o in ipairs(shown) do items[i] = { span = S.Span(o), h = S.ItemHeight(o) } end
  local pos, total = S.Grid(items, S.COL_W, S.GAP, S.ROW_GAP)
  for i, o in ipairs(shown) do
    local cell = cells[o.id] or newCell(o)
    local p = pos[i]
    cell:ClearAllPoints(); cell:SetPoint("TOPLEFT", content, "TOPLEFT", p.x, -p.y)
    cell:Show()
    paint(o)
  end
  content:SetHeight(math.max(total, 1))
  if #shown == 0 and not searching then emptyText:Show() else emptyText:Hide() end
  if S.bar then S.bar:Refresh() end
  sf:SetVerticalScroll(0)
  if S.bar then S.bar:Refresh() end
  for i, b in ipairs(S.tabs or {}) do b.afActive = not searching and S.CATEGORIES[i].key == S.current end
  if not searching then S.TabScroll(0, categoryIndex(S.current)) end
  if K() then K().refreshTabs() end
end

local searchBox

-- Leaves the search without rebuilding: the caller does.
local function dropSearch()
  S.query = ""
  if searchBox then searchBox:SetText(""); searchBox:ClearFocus() end
end

function S.ClearSearch()
  if searchBox then searchBox:SetText(""); searchBox:ClearFocus() end
  S.SetSearch("")
end

function S.Select(key)
  if not categoryIndex(key) then return false end
  S.current = key
  dropSearch()
  if win then S.Rebuild() end
  return true
end

-- The Spellbook's search box art (common-input / common-search), in the title row.
local function makeSearch(f)
  local e = CreateFrame("EditBox", "AFUI_SettingsSearch", f, "InputBoxTemplate")
  e:SetAutoFocus(false); e:SetWidth(S.SEARCH_W); e:SetHeight(20); e:SetMaxLetters(40); e:SetFrameLevel(f:GetFrameLevel() + 12)
  e:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, -33)
  for _, k in ipairs({ "Left", "Middle", "Right" }) do local t = _G["AFUI_SettingsSearch" .. k]; if t then t:Hide() end end
  local function art(layer, name) local t = e:CreateTexture(nil, layer); AFUI.SetAtlas(t, name); return t end
  local l = art("BACKGROUND", "common-input-left"); l:SetPoint("TOPLEFT", e, "TOPLEFT", -4, 3); l:SetPoint("BOTTOMLEFT", e, "BOTTOMLEFT", -4, -3); l:SetWidth(10)
  local r = art("BACKGROUND", "common-input-left"); r:SetPoint("TOPRIGHT", e, "TOPRIGHT", 4, 3); r:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", 4, -3); r:SetWidth(10)
  local en = AFUI_ATLAS and AFUI_ATLAS["common-input-left"]
  if en then r:SetTexCoord(en[5], en[4], en[6], en[7]) end
  local m = art("BACKGROUND", "common-input-middle"); m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
  local mag = art("OVERLAY", "common-search-magnifyingglass"); mag:SetWidth(10); mag:SetHeight(10); mag:SetPoint("LEFT", e, "LEFT", 1, -1)
  e:SetTextInsets(16, 20, 0, 0)
  local hint = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", e, "LEFT", 16, 0); hint:SetText("Search")
  local clear = CreateFrame("Button", "AFUI_SettingsSearchClear", e)
  clear:SetWidth(14); clear:SetHeight(14); clear:SetPoint("RIGHT", e, "RIGHT", -2, 0); clear:Hide()
  AFUI.SetButtonAtlas(clear, { "common-search-clearbutton", "common-search-clearbutton", "common-search-clearbutton" })
  clear:SetScript("OnClick", function() S.ClearSearch() end)
  e:SetScript("OnTextChanged", function(self)
    local text = self:GetText() or ""
    if text == "" then clear:Hide() else clear:Show(); hint:Hide() end
    if text == "" and not (self.HasFocus and self:HasFocus()) then hint:Show() end
    S.SetSearch(text)
  end)
  e:SetScript("OnEscapePressed", function() S.ClearSearch() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEditFocusGained", function() hint:Hide() end)
  e:SetScript("OnEditFocusLost", function(self) if (self:GetText() or "") == "" then hint:Show() end end)
  return e
end

local function build()
  if win then return win end
  local Kt, Wd, Pk = K(), EW(), P()
  if not (Kt and Wd and Pk and CreateFrame and UIParent) then return nil end
  local f = CreateFrame("Frame", "AFUI_SettingsFrame", UIParent)
  win = f
  f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:EnableMouse(true); f:SetClampedToScreen(true); f:Hide()
  f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 120, -90) -- where the Guild & Communities window opens: above the unit frames, clear of the buffs
  Kt.window(f, { icon = AFUI.IconPath("Trade_Engineering"), w = S.W, h = S.H })
  f.title = f.afLabels:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOP", f, "TOP", 0, -6); f.title:SetText(S.TITLE)
  local close = CreateFrame("Button", "AFUI_SettingsClose", f); Pk.closeButton(close, f)
  close:SetScript("OnClick", function() f:Hide() end)
  f.close = close
  Kt.makeMovable(f, nil, "settings")
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "AFUI_SettingsFrame") end

  -- the page title and its rule
  header = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  header:SetPoint("TOPLEFT", f, "TOPLEFT", 68, -31); header:SetJustifyH("LEFT") -- right of the medallion
  local rule = f:CreateTexture(nil, "ARTWORK"); AFUI.SetColor(rule, 0.45, 0.37, 0.2, 0.9)
  rule:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -58); rule:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -58); rule:SetHeight(1)
  desc = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  desc:SetPoint("TOPLEFT", f, "TOPLEFT", S.LIST_X, -64); desc:SetWidth(S.LIST_W); desc:SetHeight(14); desc:SetJustifyH("LEFT") -- one row: a long search is cut
  searchBox = makeSearch(f)

  -- the dark inset behind the list and its bar
  local inset = CreateFrame("Frame", nil, f)
  inset:SetFrameLevel(f:GetFrameLevel() + 1)
  inset:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -86); inset:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, S.LIST_BOTTOM - 4)
  Kt.panel(inset)
  f.inset = inset

  sf = CreateFrame("ScrollFrame", "AFUI_SettingsScroll", f)
  sf:SetFrameLevel(f:GetFrameLevel() + 2)
  sf:SetPoint("TOPLEFT", f, "TOPLEFT", S.LIST_X, S.LIST_Y)
  sf:SetWidth(S.LIST_W); sf:SetHeight(S.H + S.LIST_Y - S.LIST_BOTTOM)
  content = CreateFrame("Frame", nil, sf)
  content:SetWidth(S.LIST_W); content:SetHeight(1)
  sf:SetScrollChild(content)
  content:SetPoint("TOPLEFT", sf, "TOPLEFT", 0, 0)
  sf:EnableMouseWheel(true)
  list = sf
  local function viewH() return sf:GetHeight() or 0 end
  S.bar = Kt.scrollbar(sf, {
    get = function() return sf:GetVerticalScroll() or 0 end,
    set = function(v) sf:SetVerticalScroll(v) end,
    max = function() return math.max((content:GetHeight() or 0) - viewH(), 0) end, view = viewH, step = S.ROW_H * 2,
  }, { x = 3, parent = f })

  emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  emptyText:SetPoint("CENTER", sf, "CENTER", 0, 0); emptyText:SetWidth(360); emptyText:SetJustifyH("CENTER")
  emptyText:SetText("Nothing to set on this page yet. Its options appear here as soon as this part of the UI offers them.")
  emptyText:Hide()

  -- the buttons under the list
  local defaults = Wd.RedButton(f, "AFUI_SettingsDefaults", "Defaults", 130, 28, "BOTTOMLEFT", 16, 14, function() S.ResetCategory(S.current) end)
  tipOn(defaults, { label = "Defaults", tooltip = "Puts every option of this page back to its default. Other pages stay as they are.", type = "button" }, { defaults })
  local okay = Wd.RedButton(f, "AFUI_SettingsOkay", "Okay", 130, 28, "BOTTOMRIGHT", -16, 14, function() f:Hide() end)
  f.defaults, f.okay = defaults, okay

  -- the side tabs, one per category
  S.tabs = {}
  for i, c in ipairs(S.CATEGORIES) do
    local b = CreateFrame("Button", "AFUI_SettingsTab" .. i, f)
    Kt.sideTab(b, f, i, AFUI.IconPath(c.icon), c.label)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, S.TabY(i)) -- squeezed when the column would run past the window bottom
    b:SetScript("OnClick", function() S.Select(c.key) end)
    S.tabs[i] = b
  end
  -- scroll arrows + mouse wheel for when the categories outgrow the column (never shown with up to ten pages)
  local function tabArrow(which, anchor, y, d)
    local a = CreateFrame("Button", "AFUI_SettingsTab" .. which, f)
    a:SetWidth(S.TAB_H - 8); a:SetHeight(S.ARROW_H); a:SetFrameLevel(f:GetFrameLevel() + 20)
    a:SetPoint(anchor, f, anchor == "TOPLEFT" and "TOPRIGHT" or "BOTTOMRIGHT", 2, y)
    local n = "minimal-scrollbar-arrow-" .. (d < 0 and "top" or "bottom")
    AFUI.SetButtonAtlas(a, { n .. "-c60", n .. "-over-c60", n .. "-over-c60" }, 0.5)
    a:SetScript("OnClick", function() S.TabScroll(d) end)
    return a
  end
  S.tabUp, S.tabDown = tabArrow("Up", "TOPLEFT", -(S.TAB_TOP - S.ARROW_H - 4), -1), tabArrow("Down", "BOTTOMLEFT", 8, 1)
  for _, b in ipairs({ unpack(S.tabs) }) do b:EnableMouseWheel(true); b:SetScript("OnMouseWheel", function(_, d) S.TabScroll(d > 0 and -1 or 1) end) end
  S.LayoutTabs()

  return f
end

function S.Open(category)
  local f = build()
  if not f then return false end
  if category and categoryIndex(category) then S.current = category end
  dropSearch()
  f:Show()
  S.Rebuild() -- every time it opens: an option whose key was asked for meanwhile is there
  f:Raise()
  return true
end
function S.Close() if win then win:Hide() end end
function S.IsShown() return win ~= nil and win:IsShown() end
function S.Toggle() if S.IsShown() then S.Close() else S.Open() end end
function S.Frame() return win end

---------------------------------------------------------------- /afui config [page]
AFUI.Slash.Register("config", function(rest)
  local page = tostring(rest or ""):lower():gsub("%s", "")
  S.Open(categoryIndex(page) and page or nil)
end, "open this window (add a page: general, profiles, actionbars, chat, tooltips, nameplates, tracker, windows, compat, about)", "/afui [config]")
local function printLinks()
  say("links (the buttons on the About page open a box to copy them)")
  for _, l in ipairs(S.LINKS) do AFUI.Print("  |cff66ccff" .. l.label .. "|r  " .. l.url) end
end
AFUI.Slash.Register("about", printLinks, "print the author's links", "/afui about")
AFUI.Slash.Register("links", printLinks, "same as /afui about", "/afui links")
AFUI.Slash.Info("/editmode", "move and resize the HUD")
AFUI.Slash.Info("/professions  /prof", "open the professions overview")

