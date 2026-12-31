local _, ns = ...
local L = ns.L

-- Prix des objets demandés : notre propre relevé à l'hôtel des ventes, ou Auctionator s'il est installé
local Prices = {}
ns.Prices = Prices

local needed = {} -- [ID de l'objet] = quantité demandée
for _, writ in pairs(ns.Writs) do needed[writ.item] = math.max(writ.count, needed[writ.item] or 0) end

local queue, current, token, ahOpen = {}, nil, 0, false

local function store()
  TrackWritDB = TrackWritDB or { chars = {} }
  TrackWritDB.prices = TrackWritDB.prices or {}
  local key = GetRealmName() .. "-" .. (UnitFactionGroup("player") or "")
  TrackWritDB.prices[key] = TrackWritDB.prices[key] or {}
  return TrackWritDB.prices[key]
end

-- Coût des unités les moins chères jusqu'à la quantité demandée
local function record(itemID, listings)
  table.sort(listings, function(a, b) return a.unit < b.unit end)
  local left, cost = needed[itemID], 0
  for _, l in ipairs(listings) do
    local n = math.min(left, l.count)
    cost, left = cost + n * l.unit, left - n
    if left == 0 then break end
  end
  store()[itemID] = { cost = cost, found = needed[itemID] - left, time = time() }
end

local function nextSearch()
  if current or not ahOpen then return end
  local AH = C_AuctionHouse
  if #queue == 0 then return end
  if AH.IsThrottledMessageSystemReady and not AH.IsThrottledMessageSystemReady() then return end
  current = table.remove(queue, 1)
  token = token + 1
  local mine = token
  AH.SendSearchQuery(AH.MakeItemKey(current),
    { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }, true)
  -- Sans réponse après 10 s, on passe à l'objet suivant
  C_Timer.After(10, function()
    if current and token == mine then
      current = nil
      if #queue == 0 then print(L.SCAN_DONE) else nextSearch() end
    end
  end)
end

local function finish(itemID, listings)
  if needed[itemID] then record(itemID, listings) end
  if itemID ~= current then return end
  current = nil
  if #queue == 0 then print(L.SCAN_DONE) else nextSearch() end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
  pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event, arg)
  local AH = C_AuctionHouse
  if event == "AUCTION_HOUSE_SHOW" then
    ahOpen = true
  elseif event == "AUCTION_HOUSE_CLOSED" then
    ahOpen = false
    if current or #queue > 0 then print(L.SCAN_STOP) end
    queue, current = {}, nil
  elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
    nextSearch()
  elseif event == "COMMODITY_SEARCH_RESULTS_UPDATED" then
    if not needed[arg] then return end
    local listings = {}
    for i = 1, AH.GetNumCommoditySearchResults(arg) or 0 do
      local r = AH.GetCommoditySearchResultInfo(arg, i)
      if r then listings[#listings + 1] = { unit = r.unitPrice, count = r.quantity } end
    end
    finish(arg, listings)
  elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
    local itemID = arg and arg.itemID
    if not needed[itemID] then return end
    local listings = {}
    for i = 1, AH.GetNumItemSearchResults(arg) or 0 do
      local r = AH.GetItemSearchResultInfo(arg, i)
      -- On ignore les ventes sans achat immédiat
      if r and (r.buyoutAmount or 0) > 0 and (r.quantity or 0) > 0 then
        listings[#listings + 1] = { unit = r.buyoutAmount / r.quantity, count = r.quantity }
      end
    end
    finish(itemID, listings)
  end
end)

-- /tw prices : cherche les objets des commissions que ce personnage n'a pas terminées
function Prices.Scan()
  if not ahOpen then print(L.OPEN_AH) return end
  if current or #queue > 0 then return end
  local seen = {}
  for _, writ in pairs(ns.Writs) do
    if not seen[writ.item] and not C_QuestLog.IsQuestFlaggedCompleted(writ.quest) then
      seen[writ.item] = true
      queue[#queue + 1] = writ.item
    end
  end
  table.sort(queue)
  print(L.SCANNING:format(#queue))
  nextSearch()
end

-- Icônes des pièces du jeu, à la hauteur du texte
local function coin(name)
  return "|TInterface\\MoneyFrame\\UI-" .. name .. "Icon:0:0:2:0|t"
end
local GOLD, SILVER, COPPER = coin("Gold"), coin("Silver"), coin("Copper")

local function money(copper)
  copper = math.floor(copper + 0.5)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  if g > 0 then return g .. GOLD .. " " .. s .. SILVER .. " " .. c .. COPPER end
  if s > 0 then return s .. SILVER .. " " .. c .. COPPER end
  return c .. COPPER
end

local function age(seconds)
  if seconds < 3600 then return math.floor(seconds / 60) .. " min" end
  if seconds < 86400 then return math.floor(seconds / 3600) .. " h" end
  return math.floor(seconds / 86400) .. " d"
end

local function auctionator(itemID)
  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (api and api.GetAuctionPriceByItemID) then return end
  local ok, price = pcall(api.GetAuctionPriceByItemID, "TrackWrit", itemID)
  if not ok or type(price) ~= "number" or price <= 0 then return end
  local days
  if api.GetAuctionAgeByItemID then
    local okAge, d = pcall(api.GetAuctionAgeByItemID, "TrackWrit", itemID)
    if okAge and type(d) == "number" then days = d end
  end
  return price, days
end

-- Texte de la ligne « prix » pour une commission
function Prices.Text(writ)
  local own = store()[writ.item]
  local price, days = auctionator(writ.item)
  -- Auctionator ne l'emporte que si son relevé est plus récent que le nôtre
  if price and (not own or (days and days < math.floor((time() - own.time) / 86400))) then
    local text = money(price * writ.count) .. " (Auctionator"
    if days then text = text .. ", " .. L.AGO:format(days .. " d") end
    return text .. ")"
  end
  if not own then return L.NO_PRICE end
  local text
  if own.found == 0 then
    text = L.NONE_SALE
  elseif own.found < writ.count then
    text = money(own.cost) .. ", " .. L.SHORT:format(own.found)
  else
    text = money(own.cost)
  end
  return text .. " (" .. L.AGO:format(age(time() - own.time)) .. ")"
end
