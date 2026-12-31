local _, ns = ...

-- Ordre : terminée, en cours, pas encore faite, bilan (%d faites, %d en cours, %d au total)
local texts = {
  enUS = { "Already completed", "In progress", "Not done yet", "Writs: %d completed, %d in progress (of %d)" },
  frFR = { "Déjà terminée", "En cours", "Pas encore faite", "Commissions : %d terminées, %d en cours (sur %d)" },
  deDE = { "Bereits abgeschlossen", "In Bearbeitung", "Noch nicht erledigt", "Aufträge: %d abgeschlossen, %d aktiv (von %d)" },
  esES = { "Ya completado", "En curso", "Aún sin hacer", "Encargos: %d completados, %d en curso (de %d)" },
  itIT = { "Già completata", "In corso", "Non ancora fatta", "Commissioni: %d completate, %d in corso (su %d)" },
  ptBR = { "Já concluída", "Em andamento", "Ainda não feita", "Encomendas: %d concluídas, %d em andamento (de %d)" },
  ruRU = { "Уже выполнено", "Выполняется", "Еще не выполнено", "Заказы: выполнено %d, в процессе %d (из %d)" },
  koKR = { "이미 완료함", "진행 중", "아직 완료하지 않음", "의뢰: 완료 %d, 진행 중 %d (전체 %d)" },
  zhCN = { "已完成", "进行中", "尚未完成", "订单：已完成 %d，进行中 %d（共 %d）" },
  zhTW = { "已完成", "進行中", "尚未完成", "訂單：已完成 %d，進行中 %d（共 %d）" },
}
texts.esMX = texts.esES
texts.enGB = texts.enUS

local t = texts[GetLocale()] or texts.enUS
ns.L = { DONE = t[1], ACTIVE = t[2], TODO = t[3], SUMMARY = t[4] }

-- Objet, client, non faite par, savent la fabriquer, métier à scanner, inconnu, aucun
local extra = {
  enUS = { "Item", "Deliver to", "Still available for", "Can craft it", "open the profession window", "unknown", "nobody known" },
  frFR = { "Objet", "Livrer à", "Encore possible pour", "Savent le fabriquer", "ouvrir la fenêtre du métier", "inconnu", "personne de connu" },
  deDE = { "Gegenstand", "Liefern an", "Noch möglich für", "Kann herstellen", "Berufsfenster öffnen", "unbekannt", "niemand bekannt" },
  esES = { "Objeto", "Entregar a", "Aún disponible para", "Pueden fabricarlo", "abre la ventana de la profesión", "desconocido", "nadie conocido" },
  itIT = { "Oggetto", "Consegnare a", "Ancora disponibile per", "Possono crearlo", "apri la finestra della professione", "sconosciuto", "nessuno noto" },
  ptBR = { "Item", "Entregar a", "Ainda disponível para", "Sabem criar", "abra a janela da profissão", "desconhecido", "ninguém conhecido" },
  ruRU = { "Предмет", "Доставить", "Еще доступно для", "Могут создать", "откройте окно профессии", "неизвестно", "никто не известен" },
  koKR = { "아이템", "배달 대상", "아직 가능한 캐릭터", "제작 가능", "전문 기술 창을 여세요", "알 수 없음", "알려진 캐릭터 없음" },
  zhCN = { "物品", "交付给", "仍可完成的角色", "可制作", "请打开专业窗口", "未知", "暂无已知角色" },
  zhTW = { "物品", "交付給", "仍可完成的角色", "可製作", "請開啟專業視窗", "未知", "尚無已知角色" },
}
extra.esMX = extra.esES
extra.enGB = extra.enUS
local e = extra[GetLocale()] or extra.enUS
for i, key in ipairs({ "ITEM", "CUSTOMER", "AVAILABLE", "CRAFTERS", "OPEN_PROF", "UNKNOWN", "NOBODY" }) do
  ns.L[key] = e[i]
end

-- Prix HV, pas de prix, aucun en vente, seulement %d en vente, ouvrir l'HV, recherche de %d objets, terminé, arrêtée, âge
local ah = {
  enUS = { "Auction price", "no data", "none for sale", "only %d for sale", "Open the Auction House first.", "Searching prices for %d items...", "Price search finished.", "Price search stopped.", "%s ago" },
  frFR = { "Prix à l'HV", "aucune donnée", "aucun en vente", "seulement %d en vente", "Ouvre d'abord l'hôtel des ventes.", "Recherche du prix de %d objets...", "Recherche des prix terminée.", "Recherche des prix arrêtée.", "il y a %s" },
  deDE = { "AH-Preis", "keine Daten", "keine Angebote", "nur %d im Angebot", "Öffne zuerst das Auktionshaus.", "Suche Preise für %d Gegenstände...", "Preissuche abgeschlossen.", "Preissuche abgebrochen.", "vor %s" },
  esES = { "Precio en subasta", "sin datos", "ninguno a la venta", "solo %d a la venta", "Abre primero la casa de subastas.", "Buscando precios de %d objetos...", "Búsqueda de precios terminada.", "Búsqueda de precios detenida.", "hace %s" },
  itIT = { "Prezzo all'asta", "nessun dato", "nessuno in vendita", "solo %d in vendita", "Apri prima la casa d'aste.", "Ricerca dei prezzi di %d oggetti...", "Ricerca dei prezzi completata.", "Ricerca dei prezzi interrotta.", "%s fa" },
  ptBR = { "Preço no leilão", "sem dados", "nenhum à venda", "apenas %d à venda", "Abra a casa de leilões primeiro.", "Buscando preços de %d itens...", "Busca de preços concluída.", "Busca de preços interrompida.", "há %s" },
  ruRU = { "Цена на аукционе", "нет данных", "нет в продаже", "в продаже только %d", "Сначала откройте аукцион.", "Поиск цен на предметы: %d...", "Поиск цен завершен.", "Поиск цен остановлен.", "%s назад" },
  koKR = { "경매장 가격", "정보 없음", "매물 없음", "매물 %d개뿐", "먼저 경매장을 여세요.", "아이템 %d개의 가격 검색 중...", "가격 검색 완료.", "가격 검색 중단.", "%s 전" },
  zhCN = { "拍卖行价格", "无数据", "无人出售", "仅有 %d 个在售", "请先打开拍卖行。", "正在查询 %d 件物品的价格……", "价格查询完成。", "价格查询已停止。", "%s前" },
  zhTW = { "拍賣場價格", "無資料", "無人出售", "僅有 %d 個在售", "請先開啟拍賣場。", "正在查詢 %d 件物品的價格……", "價格查詢完成。", "價格查詢已停止。", "%s前" },
}
ah.esMX = ah.esES
ah.enGB = ah.enUS
local a = ah[GetLocale()] or ah.enUS
for i, key in ipairs({ "PRICE", "NO_PRICE", "NONE_SALE", "SHORT", "OPEN_AH", "SCANNING", "SCAN_DONE", "SCAN_STOP", "AGO" }) do
  ns.L[key] = a[i]
end
