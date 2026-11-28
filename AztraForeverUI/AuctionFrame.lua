-- Forever's Auction House over Blizzard's own AuctionFrame (NpcKit.lua): metal portrait frame showing the auctioneer, "Auction House" as the title, the Browse / Bids / Auctions tabs under
-- the frame, and a layout of our own for each page, 832 x 480 (A.LAYOUT is the one table: the code places from it, the specs check it):
--   Browse    search row (name + Recent, level range, rarity, usable / display on character, Search / Reset) | filter column + two toggles | sort headers over 8 result rows | pager
--   Bids      sort headers over 9 rows
--   Auctions  sell panel (item, stack size, number of stacks, duration, price type, starting and buyout price, deposit and its warning, Create / Undercut) | headers over 9 own auctions
--   footer    the player's money bottom left (every page), then the page's bid price / summary and its buttons
-- Every control, label, price input, radio and script is the CLIENT's (one label per control: its own); we add only what it has not (two toggles, Recent, Undercut, the buyout header,
-- the pager text, the summary and the deposit warning). The text of each result row is drawn by AuctionTools.lua from the client's own list API. The client re-sizes rows, headers and
-- filter buttons in its update functions, so the layout is applied again after each of them (A.Relayout).
-- Client frame tree: /afui dump of the real 2.5.3 client (tools/preview/auctiontree.lua). Blizzard_AuctionUI loads on demand: skinned on its ADDON_LOADED.
AFUI = AFUI or {}
local A = {}
AFUI.AuctionFrame = A

local function seq(prefix, n) return AFUI.NpcKit.Numbered(prefix, n) end
local function join(...)
  local out = {}
  for _, l in ipairs({ ... }) do for _, v in ipairs(l) do out[#out + 1] = v end end
  return out
end

A.W, A.H = 832, 480
A.PAGES = { "AuctionFrameBrowse", "AuctionFrameBid", "AuctionFrameAuctions" }
A.PAGE_TITLES = { "BrowseTitle", "BidTitle", "AuctionsTitle" } -- the page headings: the window title says it
A.SORTS = { "BrowseQualitySort", "BrowseLevelSort", "BrowseDurationSort", "BrowseHighBidderSort", "BrowseCurrentBidSort", "BidQualitySort", "BidLevelSort", "BidDurationSort",
  "BidBuyoutSort", "BidStatusSort", "BidBidSort", "AuctionsQualitySort", "AuctionsDurationSort", "AuctionsHighBidderSort", "AuctionsBidSort" }
A.LISTS = { { "BrowseButton1", "BrowseButton8" }, { "BidButton1", "BidButton9" }, { "AuctionsButton1", "AuctionsButton9" } }

---------------------------------------------------------------- layout
-- { name, x, y, w, h }: offsets (y down) from the top left of the page frame. "plate:" = a dark panel of ours; "~" = the client sizes it (anchor only).
local function rows(prefix, n, x, y, w)
  local out = {}
  for i = 1, n do out[i] = { prefix .. i, x, y + (i - 1) * 37, w, 37 } end
  return out
end
local function filters()
  local out = {}
  for i = 1, 15 do out[i] = { "AuctionFilterButton" .. i, 14, 80 + (i - 1) * 20, 134, 20 } end
  return out
end
A.LAYOUT = {
  window = { { "~AuctionFrameMoneyFrame", 16, 450, 125, 13 } },
  browse = join({
    { "BrowseNameText", 74, 30, 140, 12 }, { "BrowseName", 74, 44, 140, 22 }, { "AFUI_AHHistory", 220, 44, 62, 22 },
    { "BrowseLevelText", 290, 30, 84, 12 }, { "BrowseMinLevel", 292, 44, 30, 22 }, { "BrowseLevelHyphen", 329, 50, 8, 10 }, { "BrowseMaxLevel", 342, 44, 30, 22 },
    { "BrowseDropDown", 374, 40, 140, 32 }, -- its "Rarity" label hangs above it (the client's own anchor)
    { "IsUsableCheckButton", 522, 30, 20, 20 }, { "BrowseIsUsableText", 546, 35, 112, 10 },
    { "ShowOnPlayerCheckButton", 522, 52, 20, 20 }, { "BrowseShowOnCharacterText", 546, 57, 112, 10 },
    { "BrowseSearchButton", 662, 44, 76, 22 }, { "BrowseResetButton", 742, 44, 80, 22 },
    { "plate:AFUI_AHFilterPlate", 10, 76, 168, 308 }, { "BrowseFilterScrollFrame", 14, 80, 134, 300 },
  }, filters(), {
    { "AFUI_AHPerUnit", 12, 390, 20, 20 }, { "AFUI_AHHideOwn", 12, 412, 20, 20 },
    { "plate:AFUI_AHBrowsePlate", 186, 76, 636, 324 },
    { "BrowseQualitySort", 190, 78, 210, 18 }, { "BrowseLevelSort", 400, 78, 36, 18 }, { "BrowseDurationSort", 436, 78, 80, 18 },
    { "BrowseHighBidderSort", 516, 78, 92, 18 }, { "BrowseCurrentBidSort", 608, 78, 96, 18 }, { "AFUI_AHBuyoutHeader", 704, 78, 114, 18 },
  }, rows("BrowseButton", 8, 190, 100, 600), {
    { "BrowseScrollFrame", 190, 100, 600, 296 },
    { "BrowsePrevPageButton", 186, 406, 28, 24 }, { "AFUI_AHPage", 218, 410, 200, 16 }, { "BrowseNextPageButton", 422, 406, 28, 24 },
    { "~BrowseBidPrice", 224, 448, 176, 18 }, -- its "Bid" label hangs left of it
    { "BrowseBidButton", 574, 444, 80, 26 }, { "BrowseBuyoutButton", 658, 444, 80, 26 }, { "BrowseCloseButton", 742, 444, 80, 26 },
  }),
  bid = join({
    { "plate:AFUI_AHBidPlate", 10, 76, 812, 360 },
    { "BidQualitySort", 14, 78, 284, 18 }, { "BidLevelSort", 298, 78, 40, 18 }, { "BidDurationSort", 338, 78, 80, 18 },
    { "BidBuyoutSort", 418, 78, 140, 18 }, { "BidStatusSort", 558, 78, 100, 18 }, { "BidBidSort", 658, 78, 160, 18 },
  }, rows("BidButton", 9, 14, 100, 770), {
    { "BidScrollFrame", 14, 100, 770, 333 }, { "~BidBidPrice", 224, 448, 176, 18 },
    { "BidBidButton", 574, 444, 80, 26 }, { "BidBuyoutButton", 658, 444, 80, 26 }, { "BidCloseButton", 742, 444, 80, 26 },
  }),
  auctions = join({
    { "plate:AFUI_AHSellPlate", 10, 76, 232, 360 }, { "plate:AFUI_AHMinePlate", 250, 76, 572, 360 },
    { "AuctionsItemButton", 18, 82, 37, 37 }, { "AuctionsItemText", 62, 86, 174, 30 }, -- the slot's label, then the item's name
    { "AuctionsStackSizeEntry", 22, 134, 44, 22 }, { "AuctionsStackSizeMaxButton", 76, 134, 80, 22 },
    { "AuctionsNumStacksEntry", 22, 172, 44, 22 }, { "AuctionsNumStacksMaxButton", 76, 172, 80, 22 },
    { "AuctionsDurationText", 18, 200, 140, 10 },
    { "AuctionsShortAuctionButton", 18, 212, 20, 20 }, { "AuctionsMediumAuctionButton", 92, 212, 20, 20 }, { "AuctionsLongAuctionButton", 166, 212, 20, 20 },
    { "PriceDropDown", 80, 236, 130, 32 }, -- its "Price" label hangs left of it
    { "~StartPrice", 22, 282, 176, 18 }, { "~BuyoutPrice", 22, 316, 176, 18 },
    { "AuctionsDepositText", 18, 352, 60, 12 }, { "~AuctionsDepositMoneyFrame", 82, 351, 120, 13 }, { "AFUI_AHNoDeposit", 82, 352, 60, 12 }, { "AFUI_AHDepositWarn", 18, 368, 220, 24 },
    { "AuctionsCreateAuctionButton", 18, 402, 140, 26 }, { "AFUI_AHUndercut", 164, 402, 72, 26 },
    { "AuctionsQualitySort", 254, 78, 216, 18 }, { "AuctionsDurationSort", 470, 78, 80, 18 }, { "AuctionsHighBidderSort", 550, 78, 124, 18 }, { "AuctionsBidSort", 674, 78, 144, 18 },
  }, rows("AuctionsButton", 9, 254, 100, 536), {
    { "AuctionsScrollFrame", 254, 100, 536, 333 },
    { "AFUI_AHSummary", 254, 450, 340, 14 }, { "AuctionsCancelAuctionButton", 606, 444, 132, 26 }, { "AuctionsCloseButton", 742, 444, 80, 26 },
  }),
}
-- The client's own page labels (FontStrings of a page): kept, placed above and shown.
A.LABELS = { "BrowseNameText", "BrowseLevelText", "BrowseIsUsableText", "BrowseShowOnCharacterText", "AuctionsItemText", "AuctionsDurationText", "AuctionsDepositText" }

local function place(f, host, r, keepSize)
  f:ClearAllPoints(); f:SetPoint("TOPLEFT", host, "TOPLEFT", r[2], -r[3])
  if not keepSize then f:SetWidth(r[4]); f:SetHeight(r[5]) end
end

local plates = {}
local function plate(host, name, r)
  local p = plates[name]
  if not p then
    p = CreateFrame("Frame", name, host)
    p:SetFrameLevel(host:GetFrameLevel()); p.afOwn = true
    if AFUI.WinKit and AFUI.WinKit.panel then AFUI.WinKit.panel(p) end
    plates[name] = p
  end
  place(p, host, r)
end

function A.Apply(page, host)
  host = host or ({ browse = _G.AuctionFrameBrowse, bid = _G.AuctionFrameBid, auctions = _G.AuctionFrameAuctions, window = _G.AuctionFrame })[page]
  if not host then return end
  for _, r in ipairs(A.LAYOUT[page]) do
    local name = r[1]
    if name:sub(1, 6) == "plate:" then plate(host, name:sub(7), r)
    else
      local keep = name:sub(1, 1) == "~"
      local f = _G[keep and name:sub(2) or name]
      if f then
        place(f, host, r, keep)
        -- the client's dropdown is as wide as its three pieces say: the frame alone left its text and arrow outside the bar
        if name:find("DropDown$") then local m = _G[name .. "Middle"]; if m then m:SetWidth(r[4] - 50) end end
      end
    end
  end
end

-- The filter column: the client's tab art goes (its update shows it again and widens the buttons over the scroll bar).
function A.Filters()
  local sf = _G.BrowseFilterScrollFrame
  local w = (sf and sf:IsShown()) and 134 or 160
  for i = 1, 15 do
    local b = _G["AuctionFilterButton" .. i]
    if b then
      b:SetWidth(w)
      local nt = b.GetNormalTexture and b:GetNormalTexture(); if nt then nt:SetAlpha(0) end
    end
  end
end

-- A dash in the deposit line while the client's money frame shows no coin (an empty sell slot).
function A.Deposit()
  local none = _G.AFUI_AHNoDeposit
  if not none then return end
  local coins = false
  for _, c in ipairs({ "Gold", "Silver", "Copper" }) do
    local b = _G["AuctionsDepositMoneyFrame" .. c .. "Button"]
    if b and b:IsShown() then coins = true end
  end
  if coins then none:Hide() else none:Show() end
end

-- Small fixes the layout table cannot say.
local function extras()
  for _, n in ipairs(A.LABELS) do
    local t = _G[n]
    if t then t:SetAlpha(1); t:Show(); if t.SetJustifyH then t:SetJustifyH("LEFT") end end
  end
  local none, p = _G.BrowseNoResultsText, _G.AFUI_AHBrowsePlate
  if none and p then none:ClearAllPoints(); none:SetPoint("CENTER", p, "CENTER", 0, 0) end
  local c = _G.BrowseSearchCountText; if c then c:SetAlpha(0) end -- the pager text says it
  for _, n in ipairs({ "BrowsePrevPageButton", "BrowseNextPageButton" }) do -- "Prev" / "Next" run into the pager text: the arrows say it
    local b = _G[n]
    if b then for _, r in ipairs({ b:GetRegions() }) do if r:GetObjectType() == "FontString" then r:SetAlpha(0) end end end
  end
  local e, box = _G.AuctionsBuyoutErrorText, _G.BuyoutPrice -- under the buyout boxes: above them it runs into the starting price
  if e and box then e:ClearAllPoints(); e:SetPoint("TOPLEFT", box, "BOTTOMLEFT", -2, -3) end
end

function A.Relayout()
  for _, p in ipairs({ "window", "browse", "bid", "auctions" }) do A.Apply(p) end
  extras(); A.Filters(); A.Deposit()
end

-- Every FontString the client draws straight on a page goes (its labels sit where the old layout had them); `keep` lists the dynamic ones that stay.
-- Structural now (NpcKit.Sweep): every FontString / texture of a page and every child frame that is not listed in its layout and holds no control goes, whatever the client calls it; an
-- unlisted button / edit box / scroll frame stays so the page keeps working. `keep` = the dynamic FontStrings that stay.
local PAGE_HOST = { browse = "AuctionFrameBrowse", bid = "AuctionFrameBid", auctions = "AuctionFrameAuctions" }
local function quiet(page, keep, name)
  local N = AFUI.NpcKit
  if not (page and N and N.Sweep) then return end
  local names = {}
  for _, r in ipairs(A.LAYOUT[name] or {}) do local n = r[1]:gsub("^plate:", ""):gsub("^~", ""); names[n] = true end
  for k in pairs(keep) do names[k] = true end
  return N.Sweep(page, { keep = names, keepText = names, textures = true, interactive = true })
end

function A.Sweep()
  quiet(_G.AuctionFrameBrowse, { BrowseNoResultsText = true, BrowseSearchDotsText = true }, "browse")
  quiet(_G.AuctionFrameBid, {}, "bid")
  quiet(_G.AuctionFrameAuctions, {}, "auctions")
end

function A.Spec()
  return {
    frame = "AuctionFrame", close = "AuctionFrameCloseButton", move = "auction", npc = true, icon = "Interface\\Icons\\INV_Hammer_20",
    size = { w = A.W, h = A.H, cut = 0 },
    bare = A.PAGES,
    tabs = seq("AuctionFrameTab", 3),
    headers = A.SORTS,
    buttons = { "BrowseSearchButton", "BrowseResetButton", "BrowseCloseButton", "BrowseBuyoutButton", "BrowseBidButton", "BidCloseButton", "BidBuyoutButton", "BidBidButton",
      "AuctionsCreateAuctionButton", "AuctionsCancelAuctionButton", "AuctionsCloseButton", "AuctionsStackSizeMaxButton", "AuctionsNumStacksMaxButton" },
    edits = { "BrowseName", "BrowseMinLevel", "BrowseMaxLevel", "AuctionsStackSizeEntry", "AuctionsNumStacksEntry", "BrowseBidPriceGold", "BrowseBidPriceSilver", "BrowseBidPriceCopper",
      "BidBidPriceGold", "BidBidPriceSilver", "BidBidPriceCopper", "StartPriceGold", "StartPriceSilver", "StartPriceCopper", "BuyoutPriceGold", "BuyoutPriceSilver", "BuyoutPriceCopper" },
    checks = { "IsUsableCheckButton", "ShowOnPlayerCheckButton" },
    slots = { "AuctionsItemButton" }, -- the item to sell: the bags' empty slot behind it
    dropdowns = { "BrowseDropDown", "PriceDropDown" },
    rows = join(seq("BrowseButton", 8), seq("BidButton", 9), seq("AuctionsButton", 9), seq("AuctionFilterButton", 15)),
    strip = join(seq("BrowseButton", 8), seq("BidButton", 9), seq("AuctionsButton", 9)), -- the name bar art of each result row
    scrolls = { { "BrowseFilterScrollFrameScrollBar", 4 }, { "BrowseScrollFrameScrollBar", 6 }, { "BidScrollFrameScrollBar", 6 }, { "AuctionsScrollFrameScrollBar", 6 } },
    before = A.Before,
    after = A.After,
  }
end

-- Layout first (the scroll bars read their lists' final size), then the helper controls.
function A.Before(f)
  for _, n in ipairs(A.PAGE_TITLES) do local t = _G[n]; if t and t.SetAlpha then t:SetAlpha(0) end end
  AFUI.NpcKit.Title(f, _G.BUTTON_LAG_AUCTIONHOUSE or "Auction House")
  if AFUI.AuctionTools then AFUI.AuctionTools.Setup() end
  for _, p in ipairs({ "window", "browse", "bid", "auctions" }) do A.Apply(p) end
  A.Sweep()
end

-- The client's updates that move, resize or re-show what we laid out.
A.UPDATES = { "AuctionFrameBrowse_Update", "AuctionFrameBid_Update", "AuctionFrameAuctions_Update", "AuctionFrameFilters_Update", "AuctionFrameTab_OnClick", "AuctionsRadioButton_OnClick" }

-- Column headers, the client's and ours, in one style: small white text from the left.
function A.Headers()
  for _, n in ipairs(join(A.SORTS, { "AFUI_AHBuyoutHeader" })) do
    local b = _G[n]
    if b and b.SetNormalFontObject then
      b:SetNormalFontObject(GameFontHighlightSmall)
      local t = _G[n .. "Text"] or b:GetFontString()
      if t then t:SetFontObject(GameFontHighlightSmall); t:ClearAllPoints(); t:SetPoint("LEFT", b, "LEFT", 8, 0) end
    end
  end
end

function A.After()
  A.Headers()
  A.Relayout() -- WinKit.button sets its own height: the sizes of our layout go back on
  for _, n in ipairs(A.UPDATES) do if type(_G[n]) == "function" then hooksecurefunc(n, A.Relayout) end end
  if type(_G.MoneyFrame_Update) == "function" then
    hooksecurefunc("MoneyFrame_Update", function(who) if who == "AuctionsDepositMoneyFrame" or who == _G.AuctionsDepositMoneyFrame then A.Deposit() end end)
  end
  AFUI.On("NEW_AUCTION_UPDATE", A.Relayout) -- the stack and price type controls appear with an item
  for _, n in ipairs(A.PAGES) do
    local p = _G[n]
    if p and not p.afSweepHook then p.afSweepHook = true; p:HookScript("OnShow", function() A.Sweep(); A.Relayout() end) end -- the client may show its own pieces again
  end
end

-- /afui ahreport: what the sweep hid or kept on each Auction House page (paste it when a page looks wrong on a real client).
function A.Lines(safe) return AFUI.NpcKit.ReportLines({ "AuctionFrameBrowse", "AuctionFrameBid", "AuctionFrameAuctions" }, safe) end
function A.Report()
  local lines = A.Lines()
  if AFUI.Print then for _, l in ipairs(lines) do AFUI.Print(l) end end
  return lines
end
if AFUI.Slash and AFUI.Slash.Register then
  AFUI.Slash.Register("ahreport", A.Report, "what the Auction House skin hid or kept (paste it when a page looks wrong)", "/afui ahreport")
end

function A.Enabled() return AFUI.ModuleEnabled("auction") end -- Settings > Windows (useAuction; the old auctionRestyle setting still counts)

function A.Setup()
  if A.done or not A.Enabled() or not _G.AuctionFrame then return end
  A.done = true
  AFUI.RunOutOfCombat(function() AFUI.NpcKit.Skin(A.Spec()) end)
end

AFUI.On("ADDON_LOADED", function(_, name) if name == "Blizzard_AuctionUI" then A.Setup() end end)
AFUI.RegisterModule("AuctionFrame", { OnLogin = A.Setup })
