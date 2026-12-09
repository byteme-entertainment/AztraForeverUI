-- /afui dump: the REAL client frame tree of the Blizzard windows we lay out, saved in AztraForeverUIDB.dump (read it with tools/dump2preview.mjs), so layouts are not
-- built from guessed trees. Read only: no frame is changed or hooked (auto mode polls from a frame of our own), and a restricted frame is never asked anything.
-- PRIVACY: a text is stored only when it is one of the client's own global strings (a static label) and does not sit in a mail / auction row, a letter or a sender field;
-- every other FontString and every edit box is stored as its length only.
AFUI = AFUI or {}
local D = {}
AFUI.Dump = D

D.MAX_DEPTH, D.MAX_NODES, D.MAX_TEXT, D.EVERY = 10, 6000, 80, 0.5
local SM = AFUI.SafeMeasure
local function say(msg) if AFUI.Print then AFUI.Print("AFUI dump: " .. msg) end end

local BARS = { "MainMenuBar", "BonusActionBarFrame", "OverrideActionBar", "PossessBarFrame", "PetActionBarFrame" }
-- key, the root frame(s), the page frame that must show too, our takeover switch, how the player gets there
D.WINDOWS = {
  { key = "mail_inbox", root = "MailFrame", page = "InboxFrame", group = "mail", how = "open a mailbox" },
  { key = "mail_send", root = "MailFrame", page = "SendMailFrame", group = "mail", how = "mailbox, Send Mail tab" },
  { key = "mail_open", root = "OpenMailFrame", group = "mail", how = "open a letter" },
  { key = "trainer", root = "ClassTrainerFrame", group = "trainer", how = "talk to a class trainer" },
  { key = "auction_browse", root = "AuctionFrame", page = "AuctionFrameBrowse", group = "auction", how = "auction house, Browse (search once)" },
  { key = "auction_bid", root = "AuctionFrame", page = "AuctionFrameBid", group = "auction", how = "auction house, Bids tab" },
  { key = "auction_auctions", root = "AuctionFrame", page = "AuctionFrameAuctions", group = "auction", how = "auction house, Auctions tab" },
  { key = "bank", root = "BankFrame", group = "bags", how = "talk to a banker" },
  { key = "raid", root = "FriendsFrame", page = "RaidFrame", group = "social", how = "Social window, Raid tab, while in a raid" },
  { key = "merchant", root = "MerchantFrame", group = "merchant", how = "talk to a vendor" },
  { key = "bars_possess", roots = BARS, group = "actionbars", how = "while possessing / in a vehicle or override bar" },
}

---------------------------------------------------------------- redaction
local SENSITIVE = { "^MailItem%d", "^OpenMailSender$", "^OpenMailSubject$", "^OpenMailBody", "^OpenMailScroll", "^SendMailBody", "^SendMailScroll",
  "^BrowseButton%d", "^BidButton%d", "^AuctionsButton%d" }
function D.Sensitive(name)
  if type(name) == "string" then for _, p in ipairs(SENSITIVE) do if name:find(p) then return true end end end
  return false
end
local function norm(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%s:]+$", "")) end
-- The client's global strings (UPPER_CASE names), as a set: what counts as a static label. Never the player's own name, realm or guild.
function D.Labels()
  local set = {}
  for k, v in pairs(_G) do
    if type(k) == "string" and type(v) == "string" and k:find("^%u[%u%d_]+$") then set[norm(v)] = true end
  end
  for _, n in ipairs(D.Names()) do set[n] = nil end
  return set
end
-- The player's character, realm and guild names (what no report may carry).
function D.Names()
  local out = {}
  local function add(fn, ...)
    local f = _G[fn]
    if type(f) ~= "function" then return end
    local ok, v = pcall(f, ...)
    if ok and type(v) == "string" and #v > 1 then
      out[#out + 1] = v
      if v:find("[%s%-]") then out[#out + 1] = (v:gsub("[%s%-]", "")) end
    end
  end
  add("UnitName", "player"); add("GetRealmName"); add("GetGuildInfo", "player")
  return out
end
local function length(s) local _, n = s:gsub("[^\128-\191]", ""); return n end

---------------------------------------------------------------- walk
local function num(v) if type(v) == "number" and v == v and v > -1e7 and v < 1e7 then return math.floor(v * 10 + 0.5) / 10 end end
local function all(o, method) -- every return value (SafeMeasure keeps five); only asked after MeasureBlocked said no
  if type(o[method]) ~= "function" then return {} end
  local ok, t = pcall(function() return { o[method](o) } end)
  return ok and t or {}
end

-- One capture of the trees under `roots` (frame objects); rects are relative to `origin`'s top left, y down, in the origin's units.
function D.Capture(roots, origin)
  local cap = { nodes = {}, restricted = 0 }
  local labels, index, rels = D.Labels(), {}, {}
  local os_ = SM(origin, "GetEffectiveScale") or 1
  local ol, ot = SM(origin, "GetLeft"), SM(origin, "GetTop")
  -- breadth first: a cut-off capture loses the deepest row art, never a window's own controls
  local queue = {}
  local function push(...) queue[#queue + 1] = { ... } end
  local function walk(o, parent, depth, scale, secret)
    if index[o] then return end
    if #cap.nodes >= D.MAX_NODES then cap.truncated = true; return end
    local n = { parent = parent }
    local i = #cap.nodes + 1
    cap.nodes[i] = n; index[o] = i
    if AFUI.MeasureBlocked(o) then n.type = "restricted"; cap.restricted = cap.restricted + 1; return end
    n.type = SM(o, "GetObjectType")
    local name = SM(o, "GetName")
    n.name = name
    if o.afOwn or (type(name) == "string" and name:sub(1, 5) == "AFUI_") then n.ours = true end
    secret = secret or D.Sensitive(name)
    n.shown = SM(o, "IsShown") and true or false
    n.visible = SM(o, "IsVisible") and true or false
    n.alpha = num(SM(o, "GetAlpha"))
    n.w, n.h = num(SM(o, "GetWidth")), num(SM(o, "GetHeight"))
    scale = SM(o, "GetEffectiveScale") or scale
    local l, t, w, h = SM(o, "GetLeft"), SM(o, "GetTop"), SM(o, "GetWidth"), SM(o, "GetHeight")
    if l and t and w and h and ol and ot then
      local k = scale / os_
      n.rect = { num(l * k - ol), num(ot - t * k), num(w * k), num(h * k) }
    end
    for p = 1, math.min(SM(o, "GetNumPoints") or 0, 8) do
      local point, rel, relPoint, x, y = SM(o, "GetPoint", p)
      if point then
        local a = { point = point, relPoint = relPoint, x = num(x), y = num(y) }
        if type(rel) == "string" then a.rel = rel
        elseif rel then
          a.rel = SM(rel, "GetName")
          if not a.rel then rels[#rels + 1] = { a, rel } end
        end
        n.points = n.points or {}
        n.points[#n.points + 1] = a
      end
    end
    n.strata, n.level = SM(o, "GetFrameStrata"), SM(o, "GetFrameLevel")
    if n.type == "FontString" or n.type == "EditBox" then
      local text = SM(o, "GetText")
      if type(text) == "string" and text ~= "" then
        if n.type == "FontString" and not secret and labels[norm(text)] then n.text = text:sub(1, D.MAX_TEXT)
        else n.textLen = length(text) end
      end
    elseif n.type == "Texture" then
      n.layer = SM(o, "GetDrawLayer")
      local tex, atlas = SM(o, "GetTexture"), SM(o, "GetAtlas")
      if type(tex) == "string" or type(tex) == "number" then n.texture = tex end
      if type(atlas) == "string" then n.atlas = atlas end
    end
    local regions, children = all(o, "GetRegions"), all(o, "GetChildren")
    if depth >= D.MAX_DEPTH then if #regions + #children > 0 then cap.truncated = true end; return end
    for _, r in ipairs(regions) do push(r, i, depth + 1, scale, secret) end
    for _, c in ipairs(children) do push(c, i, depth + 1, scale, secret) end
  end
  for _, r in ipairs(roots) do push(r, 0, 0, os_, false) end
  local head = 1
  while queue[head] do
    walk(unpack(queue[head], 1, 5)); head = head + 1
  end
  for _, p in ipairs(rels) do p[1].relIndex = index[p[2]]; if not p[1].relIndex then p[1].rel = "(unnamed)" end end
  return cap
end

---------------------------------------------------------------- windows
local function shown(name)
  local f = _G[name]
  if not f or AFUI.MeasureBlocked(f) then return false end
  if f.IsVisible then return SM(f, "IsVisible") and true or false end
  return SM(f, "IsShown") and true or false
end
function D.Possessed()
  local function q(fn) local f = _G[fn]; if type(f) == "function" then local ok, v = pcall(f); if ok then return v end end end
  return (q("HasOverrideActionBar") or q("HasVehicleActionBar") or q("IsPossessBarVisible") or q("HasTempShapeshiftActionBar") or q("GetBonusBarOffset") == 5) and true or false
end
function D.Open(w)
  if w.roots then return D.Possessed() end
  return shown(w.root) and (not w.page or shown(w.page))
end
-- Whether our skin is on the window this session, and the name it is stored under (the client's own layout is kept beside ours, as <key>_native).
function D.Skinned(w)
  if not AFUI.ModuleEnabled(w.group) then return false end
  if w.roots then return true end
  local f = _G[w.root]
  if w.key == "bank" then return AFUI.Bank and AFUI.Bank.done and true or false end
  return f and (f.afNpc or f.afWin) and true or false
end
local function store()
  local db = _G.AztraForeverUIDB
  if type(db) ~= "table" then return end
  if type(db.dump) ~= "table" then db.dump = {} end
  if type(db.dump.windows) ~= "table" then db.dump.windows = {} end
  return db.dump
end
local function keyOf(w) return D.Skinned(w) and w.key or (w.key .. "_native") end

function D.Take(w)
  local db = store()
  if not db then return end
  local roots = {}
  for _, n in ipairs(w.roots or { w.root }) do if _G[n] then roots[#roots + 1] = _G[n] end end
  local origin = w.roots and UIParent or roots[1]
  if not origin then return end
  local cap = D.Capture(roots, origin)
  local key = keyOf(w)
  cap.skinned, cap.switch = D.Skinned(w), AFUI.ModuleEnabled(w.group) and true or false
  cap.time = date and date("%Y-%m-%d %H:%M:%S") or nil
  local gv = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  cap.addon = gv and gv("AztraForeverUI", "Version") or nil
  cap.client, cap.build = GetBuildInfo()
  cap.ui = { w = num(SM(UIParent, "GetWidth")), h = num(SM(UIParent, "GetHeight")), scale = SM(UIParent, "GetEffectiveScale") }
  if w.roots and AFUI.Audit and AFUI.Audit.PageLines then cap.state = AFUI.Audit.PageLines() end
  db.windows[key] = cap
  return key, #cap.nodes
end

-- Names of the windows with no capture yet (either variant counts).
function D.Missing()
  local db, out = store(), {}
  for _, w in ipairs(D.WINDOWS) do
    if not (db and (db.windows[w.key] or db.windows[w.key .. "_native"])) then out[#out + 1] = w.key .. " (" .. w.how .. ")" end
  end
  return out
end

local function hints()
  local missing = D.Missing()
  say(#missing == 0 and "every window has a capture." or "still to capture: " .. table.concat(missing, "; "))
  say("for Blizzard's own (native) layout, switch the window off in Settings > Windows, reload, open it and dump again (the bank is under Bags & Bank).")
  say("saved on /reload or logout to WTF/Account/<ACCOUNT>/SavedVariables/AztraForeverUI.lua")
end

function D.Run()
  if not store() then return say("saved variables are not loaded yet") end
  local got = {}
  for _, w in ipairs(D.WINDOWS) do
    if D.Open(w) then
      local key, n = D.Take(w)
      if key then got[#got + 1] = key .. " (" .. n .. " objects)" end
    end
  end
  say(#got > 0 and "captured " .. table.concat(got, ", ") or "none of the listed windows is open.")
  hints()
  return got
end

---------------------------------------------------------------- auto mode: each window the first time it shows
local timer = CreateFrame("Frame")
timer:Hide()
D.timer = timer
local seen, wait = {}, 0
function D.Tick(elapsed)
  wait = wait + (elapsed or 0)
  if wait < D.EVERY then return end
  wait = 0
  local db = store()
  if not db then return end
  for _, w in ipairs(D.WINDOWS) do
    if not D.Open(w) then seen[w.key] = nil
    elseif not seen[w.key] then seen[w.key] = true -- one tick later: the client has laid it out
    elseif not db.windows[keyOf(w)] then
      local key, n = D.Take(w)
      if key then say("captured " .. key .. " (" .. n .. " objects)") end
    end
  end
end
timer:SetScript("OnUpdate", function(_, elapsed) D.Tick(elapsed) end)

function D.Command(rest)
  local word = tostring(rest or ""):lower():match("^%s*(%S*)")
  if word == "" then return D.Run() end
  local db = store()
  if not db then return say("saved variables are not loaded yet") end
  if word == "on" then db.auto = true; seen = {}; timer:Show(); say("on: each listed window is captured the first time you open it (/afui dump off to stop)."); hints()
  elseif word == "off" then db.auto = false; timer:Hide(); say("off."); hints()
  elseif word == "clear" then db.windows = {}; seen = {}; say("captures cleared.")
  else say("usage: /afui dump [on|off|clear]") end
end

AFUI.On("PLAYER_LOGIN", function() local db = store(); if db and db.auto then timer:Show() end end)
AFUI.Slash.Register("dump", D.Command, "save the client's real window layouts for the author (open a window first; on = capture each one as you open it)", "/afui dump [on|off|clear]")
