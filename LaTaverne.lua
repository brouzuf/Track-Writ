-- Module pour La Taverne (https://github.com/Oylex/la-taverne), voir son MODULES.md
local _, ns = ...
local LT = LaTaverne
if not LT or LT.API < 1 then return end

local fr = GetLocale() == "frFR"
local T = fr and {
  label = "Commissions (Track Writ)",
  desc = "Commissions de la guilde : artisans, liste de courses, demandes, offres et classement.",
  tab = "Commissions", title = "Commissions",
  info = "Seuls les joueurs qui ont La Taverne et Track Writ apparaissent.",
  bags = "Mes sacs", shop = "À fabriquer", board = "Échanges", search = "Chercher", rank = "Classement",
  take = "Guilde : peuvent la faire", craft = "Guilde : savent la fabriquer",
  canTake = "Peuvent la faire : ", canCraft = "Artisans : ", for_ = "Pour : ",
  nobody = "personne de connu", done = "Commissions : %d terminées sur %d",
  allies = "Partager avec les guildes alliées", empty = "Rien à afficher pour l'instant.",
  crafter = "Artisan", offer = "Offrir", want = "Je cherche", remove = "Retirer", whisper = "Chuchoter",
  wants = "cherche", offers = "offre", you = "Toi",
  youCan = "Toi : tu peux la faire", youActive = "Toi : quête en cours", youDone = "Toi : déjà faite",
  surplus = "%d en trop", offered = "Offerte à la guilde", altsCan = "Alts pouvant la faire : ", altsActive = "en cours sur : ", noAlt = "aucun",
  askCraft = "Salut ! Peux-tu me fabriquer %s x%d ?",
  askOffer = "Salut ! Ta commission %s m'intéresse.",
  askWant = "Salut ! J'ai la commission %s pour toi.",
} or {
  label = "Writs (Track Writ)",
  desc = "Guild writs: crafters, shopping list, requests, offers and ranking.",
  tab = "Writs", title = "Writs",
  info = "Only players who run both La Taverne and Track Writ show up.",
  bags = "My bags", shop = "To craft", board = "Trades", search = "Find", rank = "Ranking",
  take = "Guild: can take it", craft = "Guild: can craft it",
  canTake = "Can take it: ", canCraft = "Crafters: ", for_ = "For: ",
  nobody = "nobody known", done = "Writs: %d of %d completed",
  allies = "Share with the allied guilds", empty = "Nothing to show yet.",
  crafter = "Crafter", offer = "Offer", want = "Looking for", remove = "Remove", whisper = "Whisper",
  wants = "is looking for", offers = "offers", you = "You",
  youCan = "You: can take it", youActive = "You: quest in progress", youDone = "You: already done",
  surplus = "%d spare", offered = "Offered to the guild", altsCan = "Alts who can take it: ", altsActive = "in progress on: ", noAlt = "none",
  askCraft = "Hi! Could you craft %s x%d for me?",
  askOffer = "Hi! I'm interested in your %s.",
  askWant = "Hi! I have %s for you.",
}

local m = LT:RegisterModule({
  key = "TrackWrit_Guild", label = T.label, description = T.desc,
  addon = "TrackWrit", messages = { "STATE", "ASK" },
})

-- Ordre fixe des commissions : le bit i désigne la même commission chez tout le monde
local ids, index = {}, {}
for itemID in pairs(ns.Writs) do ids[#ids + 1] = itemID end
table.sort(ids)
for i, itemID in ipairs(ids) do index[itemID] = i end

local FIELDS = { "done", "active", "craft", "held", "want", "offer" }

-- Un caractère hexadécimal pour 4 commissions
local function encode(test)
  local out = {}
  for first = 1, #ids, 4 do
    local v = 0
    for k = 0, 3 do
      local itemID = ids[first + k]
      if itemID and test(itemID, ns.Writs[itemID]) then v = v + 2 ^ k end
    end
    out[#out + 1] = ("%x"):format(v)
  end
  return table.concat(out)
end

local function has(state, field, itemID)
  local i = index[itemID]
  local hex = state[field]
  local pos = math.floor((i - 1) / 4) + 1
  local v = tonumber(hex:sub(pos, pos), 16) or 0
  return math.floor(v / 2 ^ ((i - 1) % 4)) % 2 == 1
end

local function db()
  TrackWritDB = TrackWritDB or { chars = {} }
  TrackWritDB.guilds = TrackWritDB.guilds or {}
  TrackWritDB.board = TrackWritDB.board or {}
  return TrackWritDB
end

-- Les membres sont rangés par guilde : un reroll d'une autre guilde a sa propre liste
local function members()
  local guild = LT:GetMyGuild() or ""
  local all = db().guilds
  all[guild] = all[guild] or {}
  return all[guild]
end

local function board()
  local key = UnitName("player") .. "-" .. GetRealmName()
  local all = db().board
  all[key] = all[key] or { want = {}, offer = {} }
  return all[key]
end

local function inBags()
  local found = {}
  for bag = 0, 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local itemID = C_Container.GetContainerItemID(bag, slot)
      if itemID and ns.Writs[itemID] then found[itemID] = true end
    end
  end
  return found
end

-- Exemplaires dans les sacs et état de la quête. La commission reste dans les sacs
-- jusqu'à la remise : un exemplaire est donc réservé tant que la quête n'est pas faite.
local function mySituation(itemID)
  local w = ns.Writs[itemID]
  local count = (C_Item.GetItemCount and C_Item.GetItemCount(itemID)) or 0
  if C_QuestLog.IsQuestFlaggedCompleted(w.quest) then
    return "done", count, count
  end
  local state = C_QuestLog.IsOnQuest(w.quest) and "active" or "todo"
  return state, count, math.max(0, count - 1)
end

-- On peut offrir tout exemplaire, sauf celui réservé par une quête en cours
local function offerable(itemID)
  local state, count = mySituation(itemID)
  return count > (state == "active" and 1 or 0)
end

ns.Offerable = offerable

local function myState()
  local me = ns.Character and ns.Character()
  local bags, mine = inBags(), board()
  local function done(w) return C_QuestLog.IsQuestFlaggedCompleted(w.quest) end
  return {
    count = #ids,
    done = encode(function(_, w) return done(w) end),
    active = encode(function(_, w) return C_QuestLog.IsOnQuest(w.quest) end),
    craft = encode(function(_, w) return me and me.recipes[w.item] end),
    -- Commissions que je détiens et qu'il faudra fabriquer
    held = encode(function(id, w) return not done(w) and (bags[id] or C_QuestLog.IsOnQuest(w.quest)) end),
    -- Une demande ou une offre périmée n'est plus envoyée
    want = encode(function(id, w) return mine.want[id] and not done(w) and not bags[id] and not C_QuestLog.IsOnQuest(w.quest) end),
    offer = encode(function(id) return mine.offer[id] and offerable(id) end),
    class = select(2, UnitClass("player")),
  }
end

local function signature(state)
  local parts = {}
  for i, f in ipairs(FIELDS) do parts[i] = state[f] end
  return table.concat(parts)
end

-- Envoi groupé ; sans « force », rien ne part si rien n'a changé
local pending, forced, lastSent = false, false, nil
local function share(delay, force, tries)
  forced = forced or force
  if pending or not m:IsOn() then return end
  pending = true
  C_Timer.After(delay, function()
    pending = false
    local state = myState()
    local sig = signature(state)
    if not forced and sig == lastSent then return end
    local sent = m:Send("STATE", state, "guild")
    if db().shareAllies ~= false and #LT:GetAlliance() > 0 then m:Send("STATE", state, "ally") end
    if sent then
      lastSent, forced = sig, false
    elseif (tries or 0) < 3 then
      share(30, true, (tries or 0) + 1)
    end
  end)
end

local function valid(hex) return type(hex) == "string" and #hex == math.ceil(#ids / 4) and not hex:find("%X") end

local panel
local function refresh()
  if panel and panel:IsVisible() then panel:Refresh() end
end

m:On("STATE", function(sender, p, info)
  -- Une autre version de la table des commissions n'est pas comparable
  if info.isSelf or p.count ~= #ids then return end
  local entry = { scope = info.scope, guild = info.tag or info.guild,
    class = type(p.class) == "string" and p.class or nil, time = time() }
  for _, f in ipairs(FIELDS) do
    if not valid(p[f]) then return end
    entry[f] = p[f]
  end
  members()[sender] = entry
  refresh()
end)

m:On("ASK", function(_, _, info)
  if info.isSelf or (info.scope == "ally" and db().shareAllies == false) then return end
  share(2 + math.random() * 13, true)
end)

local function short(name) return name:match("^[^-]+") or name end

local function onlineNames()
  local online = {}
  if not GetNumGuildMembers then return online end
  for i = 1, GetNumGuildMembers() or 0 do
    local name, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
    if name and isOnline then online[short(name)] = true end
  end
  return online
end

-- Membres récents (60 jours), en ligne d'abord
local function known()
  local list, online = {}, onlineNames()
  for name, s in pairs(members()) do
    if s.held and time() - s.time < 60 * 86400 then
      list[#list + 1] = { name = name, s = s, online = online[short(name)] or false }
    end
  end
  table.sort(list, function(a, b)
    if a.online ~= b.online then return a.online end
    return a.name < b.name
  end)
  return list
end

local function colored(name, class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  return c and ("|c" .. c.colorStr .. name .. "|r") or name
end

local function label(member)
  local text = colored(member.name, member.s.class)
  if member.s.scope == "ally" then text = text .. " [" .. tostring(member.s.guild) .. "]" end
  if member.online then text = "|cff20ff20•|r " .. text end
  return text
end

local function join(list)
  if #list == 0 then return T.nobody end
  local texts = {}
  for i = 1, math.min(#list, 8) do texts[i] = label(list[i]) end
  local text = table.concat(texts, ", ")
  if #list > 8 then text = text .. " +" .. (#list - 8) end
  return text
end

local function takers(itemID, people)
  local list = {}
  for _, p in ipairs(people) do
    if not has(p.s, "done", itemID) and not has(p.s, "active", itemID) then list[#list + 1] = p end
  end
  return list
end

local function crafters(itemID, people)
  local list = {}
  for _, p in ipairs(people) do
    if has(p.s, "craft", itemID) then list[#list + 1] = p end
  end
  return list
end

-- Lignes ajoutées à l'infobulle d'une commission (appelé par Core.lua)
function ns.GuildLines(tooltip, itemID)
  if not m:IsOn() then return end
  if board().offer[itemID] and ns.Offerable(itemID) then tooltip:AddLine(T.offered, 0.56, 0.72, 0.91) end
  local people = known()
  tooltip:AddDoubleLine(T.take, join(takers(itemID, people)), 0.56, 0.72, 0.91, 1, 1, 1)
  tooltip:AddDoubleLine(T.craft, join(crafters(itemID, people)), 0.56, 0.72, 0.91, 1, 1, 1)
end

local function writName(itemID)
  local name = C_Item.GetItemNameByID(itemID)
  if not name then C_Item.RequestLoadItemDataByID(itemID) end
  return name or ("Craftsman's Writ: " .. ns.Writs[itemID].name)
end

local function craftedName(itemID)
  local w = ns.Writs[itemID]
  local name = C_Item.GetItemNameByID(w.item)
  if not name then C_Item.RequestLoadItemDataByID(w.item) end
  return name or w.name
end

-- Ouvre un chuchotement avec le texte prêt : c'est le joueur qui l'envoie
local function whisper(name, text)
  local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
  if not tell then return end
  tell(name)
  local get = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
  local box = get and get()
  if box and box.Insert then box:Insert(text) end
end

local clicks = {}
-- Chaque clic propose l'artisan suivant
local function crafterButton(itemID, people)
  local list = crafters(itemID, people)
  if #list == 0 then return end
  return { text = T.crafter, run = function()
    local n = (clicks[itemID] or 0) % #list + 1
    clicks[itemID] = n
    whisper(list[n].name, T.askCraft:format(craftedName(itemID), ns.Writs[itemID].count))
  end }
end

local function toggleButton(kind, itemID)
  local mine = board()[kind]
  return { text = mine[itemID] and T.remove or T[kind], run = function()
    mine[itemID] = not mine[itemID] or nil
    share(2)
    refresh()
  end }
end

local function statusLine(itemID)
  local state, _, spare = mySituation(itemID)
  local text
  if state == "done" then text = "|cffff4040" .. T.youDone .. "|r"
  elseif state == "active" then text = "|cffffd100" .. T.youActive .. "|r"
  else text = "|cff40ff40" .. T.youCan .. "|r" end
  if spare > 0 then text = text .. "  (" .. T.surplus:format(spare) .. ")" end
  return text
end

local function altsLine(itemID)
  local free, busy = ns.Alts(ns.Writs[itemID])
  local text = T.altsCan .. (#free > 0 and table.concat(free, ", ") or T.noAlt)
  if #busy > 0 then text = text .. "  |  |cffffd100" .. T.altsActive .. "|r" .. table.concat(busy, ", ") end
  return text
end

local function offerCheck(itemID)
  local mine = board().offer
  return { checked = mine[itemID] == true, run = function(self)
    mine[itemID] = self:GetChecked() and true or nil
    share(2)
    refresh()
  end }
end

-- Les cinq vues : chacune retourne des lignes { title, detail, itemID, first, second }
local views = {}

function views.bags()
  local rows, people, bags = {}, known(), inBags()
  for _, itemID in ipairs(ids) do
    local state, count = mySituation(itemID)
    -- Les quêtes en cours sont listées même sans objet dans les sacs
    if bags[itemID] or state == "active" then
      rows[#rows + 1] = { itemID = itemID,
        title = writName(itemID) .. (count > 1 and (" x" .. count) or ""),
        status = statusLine(itemID), alts = altsLine(itemID),
        detail = T.canTake .. join(takers(itemID, people)),
        check = offerable(itemID) and offerCheck(itemID) or nil, second = crafterButton(itemID, people) }
    end
  end
  return rows
end

function views.shop()
  local people, mine, demand = known(), myState(), {}
  for _, itemID in ipairs(ids) do
    local who = {}
    if has(mine, "held", itemID) then who[#who + 1] = { name = T.you, s = mine } end
    for _, p in ipairs(people) do
      if has(p.s, "held", itemID) then who[#who + 1] = p end
    end
    if #who > 0 then
      local item = ns.Writs[itemID].item
      demand[item] = demand[item] or { itemID = itemID, total = 0, who = {} }
      local d = demand[item]
      d.total = d.total + #who * ns.Writs[itemID].count
      for _, p in ipairs(who) do d.who[#d.who + 1] = p end
    end
  end
  local rows = {}
  for _, d in pairs(demand) do
    rows[#rows + 1] = { itemID = d.itemID, total = d.total, title = d.total .. " x " .. craftedName(d.itemID),
      detail = T.for_ .. join(d.who) .. "  |  " .. T.canCraft .. join(crafters(d.itemID, people)),
      first = crafterButton(d.itemID, people) }
  end
  table.sort(rows, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.itemID < b.itemID
  end)
  return rows
end

function views.board()
  local matches, others, own = {}, {}, {}
  local people, mine, bags = known(), myState(), inBags()
  for _, itemID in ipairs(ids) do
    local w = ns.Writs[itemID]
    for _, p in ipairs(people) do
      for _, kind in ipairs({ "offer", "want" }) do
        if has(p.s, kind, itemID) then
          -- Utile pour moi : une offre que je peux prendre, ou une demande que je peux combler
          local useful
          if kind == "offer" then
            useful = not has(mine, "done", itemID) and not has(mine, "active", itemID)
          else
            useful = bags[itemID]
          end
          local message = (kind == "offer" and T.askOffer or T.askWant):format(writName(itemID))
          local list = useful and matches or others
          list[#list + 1] = { itemID = itemID,
            title = label(p) .. " " .. (kind == "offer" and T.offers or T.wants) .. " : " .. writName(itemID),
            status = statusLine(itemID), alts = altsLine(itemID),
            detail = craftedName(itemID) .. " x" .. w.count,
            first = { text = T.whisper, run = function() whisper(p.name, message) end },
            second = crafterButton(itemID, people) }
        end
      end
    end
    for _, kind in ipairs({ "offer", "want" }) do
      if has(mine, kind, itemID) then
        own[#own + 1] = { itemID = itemID,
          title = T.you .. " : " .. (kind == "offer" and T.offer or T.want) .. " " .. writName(itemID),
          status = statusLine(itemID), alts = altsLine(itemID),
          detail = craftedName(itemID) .. " x" .. w.count, first = toggleButton(kind, itemID) }
      end
    end
  end
  for _, row in ipairs(others) do matches[#matches + 1] = row end
  for _, row in ipairs(own) do matches[#matches + 1] = row end
  return matches
end

function views.search()
  local rows, people, mine, bags = {}, known(), myState(), inBags()
  for _, itemID in ipairs(ids) do
    if not (has(mine, "done", itemID) or has(mine, "active", itemID) or bags[itemID]) then
      rows[#rows + 1] = { itemID = itemID, title = writName(itemID),
        status = statusLine(itemID), alts = altsLine(itemID),
        detail = T.canCraft .. join(crafters(itemID, people)),
        first = toggleButton("want", itemID), second = crafterButton(itemID, people) }
    end
  end
  return rows
end

local function countDone(s)
  local n = 0
  for _, itemID in ipairs(ids) do
    if has(s, "done", itemID) then n = n + 1 end
  end
  return n
end

function views.rank()
  local mine = myState()
  local all = { { name = UnitName("player"), s = mine, me = true } }
  for _, p in ipairs(known()) do all[#all + 1] = p end
  for _, p in ipairs(all) do p.total = countDone(p.s) end
  table.sort(all, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.name < b.name
  end)
  local rows, rank = {}, 0
  for i, p in ipairs(all) do
    -- Les ex æquo partagent le même rang
    if i == 1 or p.total ~= all[i - 1].total then rank = i end
    rows[#rows + 1] = { title = rank .. ". " .. label(p) .. (p.me and (" (" .. T.you .. ")") or ""),
      detail = T.done:format(p.total, #ids) }
  end
  return rows
end

ns.GuildViews = views -- pour les tests

local function initRow(K, row, data)
  if not row.title then
    K.RowBackground(row)
    row.buttons = {}
    for i = 1, 2 do
      local b = K.NewButton(row, "", 90, 20)
      b:SetPoint("RIGHT", -8 - (i - 1) * 94, 0)
      row.buttons[i] = b
    end
    row.check = K.NewCheckbox(row, T.offer)
    row.check:SetPoint("RIGHT", -160, 0)
    local function line(offset, font)
      local text = K.NewLabel(row, "", font)
      text:SetPoint("TOPLEFT", 8, offset)
      text:SetPoint("RIGHT", -200, 0)
      text:SetJustifyH("LEFT")
      text:SetWordWrap(false)
      return text
    end
    row.title = line(-4)
    row.status = line(-19, "GameFontHighlightSmall")
    row.alts = line(-33, "GameFontHighlightSmall")
    row.detail = line(-47, "GameFontDisableSmall")
    row:SetScript("OnEnter", function(self)
      if not self.data.itemID then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetItemByID(self.data.itemID)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
  end
  row.data = data
  row.title:SetText(data.title)
  row.status:SetText(data.status or "")
  row.alts:SetText(data.alts or "")
  row.detail:SetText(data.detail or "")
  -- Les rangées sont réutilisées : on réinitialise les deux boutons
  row.check:SetShown(data.check ~= nil)
  if data.check then
    row.check:SetChecked(data.check.checked)
    row.check:SetScript("OnClick", data.check.run)
  end
  local actions = {}
  if data.first then actions[#actions + 1] = data.first end
  if data.second then actions[#actions + 1] = data.second end
  for i, b in ipairs(row.buttons) do
    local action = actions[i]
    b:SetShown(action ~= nil)
    if action then
      b:SetText(action.text)
      b:SetScript("OnClick", action.run)
    end
  end
end

m:RegisterTab({
  key = "writs", label = T.tab, order = 210,
  icon = "Interface\\AddOns\\TrackWrit\\media\\icon",
  pages = { "trackwrit_guild" },
  build = {
    trackwrit_guild = function()
      local K = LT:Kit()
      local p = K.NewPanel()
      K.NewPageTitle(p, T.title, { T.title, T.info })
      p.view = "bags"
      for i, view in ipairs({ "bags", "shop", "board", "search", "rank" }) do
        local b = K.NewButton(p, T[view], 90)
        b:SetPoint("TOPLEFT", 4 + (i - 1) * 94, -32)
        b:SetScript("OnClick", function() p.view = view p:Refresh() end)
      end
      p.empty = K.NewLabel(p, T.empty, "GameFontDisable")
      p.empty:SetPoint("TOP", 0, -90)
      p.box = K.NewScrollList(p, 62, function(row, data) initRow(K, row, data) end)
      p.box:SetPoint("TOPLEFT", 0, -60)
      p.box:SetPoint("BOTTOMRIGHT", -20, 0)
      function p:Refresh()
        local rows = views[self.view]()
        self.empty:SetShown(#rows == 0)
        K.SetListData(self.box, rows)
      end
      panel = p
      return p
    end,
  },
  badge = function() return 0 end,
})

m:RegisterOptions({ order = 210, build = function(S)
  S.Section(T.label)
  S.Check(T.allies, nil,
    function() return db().shareAllies ~= false end,
    function(on) db().shareAllies = on end)
end })

-- Dans les infobulles de joueurs de La Taverne
m:RegisterPlayerLines({ order = 60, lines = function(name, _, lines)
  local s = members()[name]
  if s and s.held then lines[#lines + 1] = T.done:format(countDone(s), #ids) end
end })

LT:On("READY", function()
  if not m:IsOn() then return end
  C_Timer.After(20, function()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    m:Send("ASK", {}, "guild")
    if db().shareAllies ~= false and #LT:GetAlliance() > 0 then m:Send("ASK", {}, "ally") end
    share(5, true)
  end)
end)

local events = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "NEW_RECIPE_LEARNED",
  "TRADE_SKILL_CLOSE", "BAG_UPDATE_DELAYED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function() share(10) refresh() end)
