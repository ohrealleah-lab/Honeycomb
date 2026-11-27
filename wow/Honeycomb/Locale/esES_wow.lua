-- Spanish for the lines that exist only in the WoW addon (or were reworded for it), so
-- they aren't in the app's Spanish. Written by hand in the app's style; please review.
-- Loaded after the generated esES.lua, only when WoW is set to Spanish.
local _, ns = ...
if not ns.SPANISH then return end
local L = ns.L

L.you = "Tú"
L.yourTurn = "Tu turno"
L.opponentTurnFmt = "%s está pensando..."
L.pressStart = "Pulsa Iniciar Partida para jugar."
L.opensAfterCombat = "Honeycomb se abrirá cuando termine el combate."
L.rulesApplyNextMatch = "Los cambios se aplican desde la próxima partida."
L.pageFmt = "%d-%d de %d"
L.cardBackLabel = "Reverso de Carta:"
L.cardBackRainbow = "Abeja Arcoíris"
L.cardBackSoliBee = "SoliBee"
L.cardBackVulpera = "Vulpera"   -- like the Mac, the names aren't translated (Leah, 2026-11-26)
L.cardBackMoogle = "Moogle"
-- Creature card backs (feature 14): the names Spanish WoW uses, hand-written for review.
L.cardBackMurloc = "Múrloc"
L.cardBackHogger = "Hogger"
L.cardBackKobold = "Kóbold"
L.cardBackMoonkin = "Lechúcico"
L.cardBackFurbolg = "Fúrbolg"
L.cardBackHarpy = "Arpía"
L.cardBackRaptor = "Raptor"
L.cardBackKodo = "Kodo"
L.cardBackImp = "Diablillo"
L.cardBackVoidwalker = "Abisario"
L.cardBackInfernal = "Infernal"
L.cardBackWhelp = "Vástago de dragón"
L.cardBackOnyxia = "Onyxia"
L.cardBackRagnaros = "Ragnaros"
L.cardBackGryphon = "Grifo"
L.cardBackPanda = "Cachorro de panda"
L.cardBackBee = "Abeja"
L.cardBackWasp = "Avispa silítida"
L.feltPride = "Orgullo"
L.resetSize = "Restablecer Tamaño"
-- WoW keeps the same card pool on Start Over (no new set of cards), so these say so.
L.startOverBody = "¿Quieres empezar de cero? Empezar de nuevo borra tus mazos guardados y tu banco de cartas, y te da un nuevo mazo inicial."
L.startOverAlertBody = "Empezar de nuevo borra todos los mazos guardados y el progreso del banco de cartas. Esta acción no se puede deshacer."
L.gameSolitaire = "Solitario"
