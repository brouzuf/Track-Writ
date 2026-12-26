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
