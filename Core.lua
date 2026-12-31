local _, ns = ...
local L = ns.L

local PROFESSIONS = {
  [171] = "ALCHEMY", [164] = "BLACKSMITHING", [202] = "ENGINEERING",
  [165] = "LEATHERWORKING", [197] = "TAILORING",
}

local wanted = {} -- [ID de l'objet demandé] = true
for _, writ in pairs(ns.Writs) do wanted[writ.item] = true end

local me -- données du personnage connecté

local function status(questID)
  if C_QuestLog.IsQuestFlaggedCompleted(questID) then
    return "DONE", 1, 0.25, 0.25
  elseif C_QuestLog.IsOnQuest(questID) then
    return "ACTIVE", 1, 0.82, 0
  end
  return "TODO", 0.25, 1, 0.25
end

function ns.Character() return me end

local function initCharacter()
  TrackWritDB = TrackWritDB or { chars = {} }
  local realm, name = GetRealmName(), UnitName("player")
  local key = name .. "-" .. realm
  me = TrackWritDB.chars[key] or { recipes = {}, scanned = {} }
  me.name, me.realm = name, realm
  me.faction = UnitFactionGroup("player")
  me.class = select(2, UnitClass("player"))
  TrackWritDB.chars[key] = me
end

local function saveQuests()
  me.done, me.active = {}, {}
  for _, writ in pairs(ns.Writs) do
    local key = status(writ.quest)
    if key == "DONE" then me.done[writ.quest] = true
    elseif key == "ACTIVE" then me.active[writ.quest] = true end
  end
end

local function saveProfessions()
  if not (GetProfessions and GetProfessionInfo) then return end
  local profs = {}
  -- GetProfessions peut renvoyer des trous (nil), d'où pairs
  for _, index in pairs({ GetProfessions() }) do
    local prof = PROFESSIONS[select(7, GetProfessionInfo(index))]
    if prof then profs[prof] = true end
  end
  me.profs = profs
end

local function scanRecipes()
  local TS = C_TradeSkillUI
  if not (TS and TS.GetAllRecipeIDs) then return end
  -- Ne pas enregistrer les recettes d'un autre joueur
  if (TS.IsTradeSkillLinked and TS.IsTradeSkillLinked())
    or (TS.IsTradeSkillGuild and TS.IsTradeSkillGuild())
    or (TS.IsNPCCrafting and TS.IsNPCCrafting()) then return end
  local ids = TS.GetAllRecipeIDs()
  if not ids or #ids == 0 then return end
  for _, recipeID in ipairs(ids) do
    local info = TS.GetRecipeInfo(recipeID)
    if info and info.learned then
      local ok, schematic = pcall(TS.GetRecipeSchematic, recipeID, false)
      local itemID = ok and schematic and schematic.outputItemID
      if itemID and wanted[itemID] then me.recipes[itemID] = true end
    end
  end
  local base = TS.GetBaseProfessionInfo and TS.GetBaseProfessionInfo()
  local prof = base and PROFESSIONS[base.professionID]
  if prof then me.scanned[prof] = true end
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "QUEST_ACCEPTED", "QUEST_TURNED_IN",
  "QUEST_REMOVED", "SKILL_LINES_CHANGED", "TRADE_SKILL_LIST_UPDATE", "NEW_RECIPE_LEARNED" }) do
  pcall(frame.RegisterEvent, frame, event)
end
frame:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then initCharacter() end
  if not me then return end
  if event == "TRADE_SKILL_LIST_UPDATE" or event == "NEW_RECIPE_LEARNED" then
    scanRecipes()
  elseif event == "SKILL_LINES_CHANGED" then
    saveProfessions()
  else
    saveProfessions()
    -- L'historique des quêtes se met à jour avec un léger délai
    C_Timer.After(1, saveQuests)
  end
end)

local function colored(char)
  local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[char.class]
  return c and ("|c" .. c.colorStr .. char.name .. "|r") or char.name
end

-- Personnages du même royaume et de la même faction, triés par nom
local function characters()
  local list = {}
  for _, char in pairs(TrackWritDB and TrackWritDB.chars or {}) do
    if me and char.realm == me.realm and char.faction == me.faction then list[#list + 1] = char end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- Mes autres personnages (même royaume et faction) : qui peut la faire, qui l'a en cours
function ns.Alts(writ)
  local free, busy = {}, {}
  for _, char in ipairs(characters()) do
    if char ~= me and char.done then
      if char.active[writ.quest] then busy[#busy + 1] = colored(char)
      elseif not char.done[writ.quest] then free[#free + 1] = colored(char) end
    end
  end
  return free, busy
end

local function addDetails(tooltip, writ)
  local item = C_Item.GetItemNameByID(writ.item)
  if not item then
    C_Item.RequestLoadItemDataByID(writ.item)
    item = writ.name
  end
  tooltip:AddDoubleLine(L.ITEM, item .. " x" .. writ.count, 1, 0.82, 0, 1, 1, 1)
  tooltip:AddDoubleLine(L.PRICE, ns.Prices.Text(writ), 1, 0.82, 0, 1, 1, 1)

  local npc = writ.turnIn and ns.TurnIns[writ.turnIn]
  local where = L.UNKNOWN
  if npc then
    local map = C_Map.GetMapInfo(npc.map)
    where = ("%s, %s (%.1f, %.1f)"):format(npc.name, map and map.name or L.UNKNOWN, npc.x, npc.y)
  end
  tooltip:AddDoubleLine(L.CUSTOMER, where, 1, 0.82, 0, 1, 1, 1)

  local available, crafters = {}, {}
  for _, char in ipairs(characters()) do
    if char.done and not char.done[writ.quest] and not char.active[writ.quest] then
      available[#available + 1] = colored(char)
    end
    if char.recipes[writ.item] then
      crafters[#crafters + 1] = colored(char)
    else
      for _, prof in ipairs(writ.profs) do
        if char.profs and char.profs[prof] and not char.scanned[prof] then
          crafters[#crafters + 1] = colored(char) .. " (" .. L.OPEN_PROF .. ")"
          break
        end
      end
    end
  end
  local function row(label, names)
    tooltip:AddDoubleLine(label, #names > 0 and table.concat(names, ", ") or L.NOBODY, 1, 0.82, 0, 1, 1, 1)
  end
  row(L.AVAILABLE, available)
  row(L.CRAFTERS, crafters)
end

local lastItemID

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
  local itemID = data and data.id
  -- Le client moderne peut masquer certaines valeurs en combat
  if not itemID or (issecretvalue and issecretvalue(itemID)) then return end
  lastItemID = itemID

  local writ = ns.Writs[itemID]
  if not writ then return end
  local key, r, g, b = status(writ.quest)
  tooltip:AddLine(L[key], r, g, b)
  addDetails(tooltip, writ)
  if ns.GuildLines then ns.GuildLines(tooltip, itemID) end
end)

SLASH_TRACKWRIT1 = "/trackwrit"
SLASH_TRACKWRIT2 = "/tw"
SlashCmdList.TRACKWRIT = function(msg)
  msg = strtrim(msg or "")
  if msg:lower() == "id" then
    print("Item ID: " .. tostring(lastItemID))
    return
  end
  if msg:lower() == "prices" then ns.Prices.Scan() return end
  -- /tw forget Name-Realm : retire un personnage supprimé
  local forget = msg:match("^forget%s+(.+)$")
  if forget then
    local found = TrackWritDB.chars[forget] ~= nil
    TrackWritDB.chars[forget] = nil
    print((found and "OK: " or "?: ") .. forget)
    return
  end
  local done, active, total = 0, 0, 0
  for _, writ in pairs(ns.Writs) do
    total = total + 1
    local key = status(writ.quest)
    if key == "DONE" then done = done + 1
    elseif key == "ACTIVE" then active = active + 1 end
  end
  print(L.SUMMARY:format(done, active, total))
end
