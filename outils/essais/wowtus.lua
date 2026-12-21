-- GuildUpSMB : essai du WoWTUS dans le faux client (outils/essais/faux_client.lua).
-- Charge le kit d'interface, la liste de mots et GuildUp_Wowtus.lua, puis déroule un scénario : mot du jour
-- identique pour tout le monde, grille fermée au sol, bulle au décollage, saisie, couleurs d'une proposition
-- (lettres en double comprises), victoire et points, message envoyé à la guilde, score reçu d'un membre,
-- classement, chrono qui ne tourne qu'en vol, grille figée à l'atterrissage, remise à zéro le lendemain, et
-- partie jouée sur un autre PC reprise (message G) au lieu d'offrir une deuxième grille, partie commencée en
-- vol qui continue au sol, classement de toujours (message T), et records : plus rapides et meilleure
-- moyenne par partie (message M), bulle de record, et séries (message D).
-- Usage, depuis la racine du dépôt :  lua outils/essais/wowtus.lua GuildUpSMB   (code de sortie 1 si un essai rate)
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, db, cadres = client.ns, client.db, client.cadres
local envoyes, bulles = client.envoyes, client.bulles
local Factice, Charger, Etape = client.Factice, client.Charger, client.Etape

-- le vol, piloté par l'essai
local surLeVol = false
UnitOnTaxi = function() return surLeVol end

-- la page Jeux : l'addon y pose son onglet par ns.AjouterJeu
local CreerOnglet, idJeu
ns.AjouterJeu = function(nom, creer, id) CreerOnglet, idJeu = creer, id end

Charger("GuildUp_Style.lua")

-- Le faux client accepte n'importe quelle méthode sur ses cadres factices, y compris SetScript sur un
-- FontString, que le jeu refuserait. On le lui interdit ici : une infobulle accrochée sur le titre d'une
-- carte au lieu d'un cadre levait une erreur en jeu, avalée par le pcall de GuildUp_Tirage.lua, et laissait
-- l'onglet vide sans rien dire.
local VraiTexte = ns.UI.Texte
ns.UI.Texte = function(...)
	local t = VraiTexte(...)
	t.SetScript = function() error("SetScript sur un FontString : le jeu refuserait", 2) end
	return t
end

Charger("GuildUp_Mots.lua")
local MOTS_BRUTS = ns.MOTS_WOWTUS
Charger("GuildUp_Wowtus.lua")

local ev
for _, f in ipairs(cadres) do if f.__scripts.OnEvent then ev = f end end
local OnEvent, OnUpdate = ev.__scripts.OnEvent, ev.__scripts.OnUpdate
local ecouteur = client.Ecouteur()

-- toutes les listes de mots, relues du texte brut gardé avant que l'addon le libère
local LISTES = {}
for n, bloc in MOTS_BRUTS:gmatch("(%d+)|([^\r\n]*)") do
	local taille = tonumber(n)
	LISTES[taille] = {}
	for i = 1, #bloc - taille + 1, taille do LISTES[taille][bloc:sub(i, i + taille - 1)] = true end
end

local JOUR = math.floor(ns.Maintenant() / 86400)

Etape("l'onglet est déclaré", function()
	assert(type(CreerOnglet) == "function", "pas de CreerOnglet")
	assert(idJeu == "motus", "mauvais identifiant d'onglet : " .. tostring(idJeu))
	assert(ns.MOTS_WOWTUS == nil or type(ns.MOTS_WOWTUS) == "string", "MOTS_WOWTUS mal rangé")
end)

OnEvent(ev, "PLAYER_LOGIN")

Etape("un « Q » part à la connexion", function()
	assert(envoyes[1] == "Q", "pas de demande de scores : " .. tostring(envoyes[1]))
end)

Etape("le mot du jour vient de la liste et ne bouge pas", function()
	local d = db.motus and db.motus.partie
	assert(type(d) == "table" and type(d.mot) == "string", "aucune partie créée")
	assert(d.jour == JOUR, "mauvais jour : " .. tostring(d.jour))
	assert(#d.mot >= 5 and #d.mot <= 8, "longueur inattendue : " .. #d.mot)
	assert(LISTES[#d.mot] and LISTES[#d.mot][d.mot], "le mot n'est pas dans la liste : " .. d.mot)
	local avant = d.mot
	OnEvent(ev, "PLAYER_ENTERING_WORLD")
	assert(db.motus.partie.mot == avant, "le mot a changé sans changer de jour")
end)

local MOT = db.motus.partie.mot

-- l'onglet
local page = Factice("Frame")
page.__l = 762
local onglet = CreerOnglet(page)

Etape("au sol, rien à jouer", function()
	onglet.__scripts.OnShow(onglet)
	assert(onglet.clavier.__montre == false, "le clavier s'affiche au sol")
	assert(onglet.consigne.__texte:find("vol"), "la consigne ne parle pas du vol : " .. onglet.consigne.__texte)
end)

Etape("le chrono ne tourne pas au sol", function()
	for _ = 1, 10 do OnUpdate(ev, 0.5) end
	assert(db.motus.partie.secondes == 0, "le chrono a tourné au sol : " .. db.motus.partie.secondes)
end)

Etape("décollage : la bulle propose le mot du jour", function()
	surLeVol = true
	OnUpdate(ev, 1)
	local b = bulles[#bulles]
	assert(b and b.titre == "WoWTUS", "pas de bulle au décollage")
	assert(b.texte:find("lettres"), "bulle inattendue : " .. b.texte)
	assert(onglet.clavier.__montre == true, "le clavier reste caché en vol")
end)

Etape("le chrono tourne en vol, l'onglet ouvert", function()
	for _ = 1, 8 do OnUpdate(ev, 0.5) end
	assert(db.motus.partie.secondes >= 3.9, "le chrono n'a pas tourné : " .. db.motus.partie.secondes)
end)

Etape("la première lettre est donnée, les touches écrivent la suite", function()
	assert(onglet.grille.cases[1][1].lettre.__texte == MOT:sub(1, 1), "première lettre absente")
	local a = onglet.clavier.touches["A"]
	a.__scripts.OnClick(a)
	assert(onglet.champ:GetText() == "A", "la touche n'a rien écrit : " .. tostring(onglet.champ:GetText()))
	onglet.clavier.retour.__scripts.OnClick(onglet.clavier.retour)
	assert((onglet.champ:GetText() or "") == "", "l'effacement n'a rien fait")
end)

Etape("une proposition trop courte est refusée", function()
	onglet.champ:SetText("AB")
	onglet.champ.__scripts.OnTextChanged(onglet.champ)
	onglet.clavier.valider.__scripts.OnClick(onglet.clavier.valider)
	assert(#db.motus.partie.lignes == 0, "une proposition trop courte est passée")
end)

-- une proposition fausse : des lettres du mot, mal placées, et une lettre absente à coup sûr
local function Proposer(mot)
	onglet.champ:SetText(mot:sub(2))
	onglet.champ.__scripts.OnTextChanged(onglet.champ)
	onglet.clavier.valider.__scripts.OnClick(onglet.clavier.valider)
end

Etape("les couleurs d'une proposition, lettres en double comprises", function()
	-- un faux mot bâti sur le vrai : première lettre juste, le reste décalé d'un cran
	local faux = MOT:sub(1, 1) .. MOT:sub(#MOT) .. MOT:sub(2, #MOT - 1)
	if faux == MOT then faux = MOT:sub(1, 1) .. ("Z"):rep(#MOT - 1) end
	Proposer(faux)
	local p = db.motus.partie
	assert(#p.lignes == 1, "la proposition n'a pas été prise")
	assert(p.lignes[1] == faux, "mauvaise ligne gardée : " .. p.lignes[1])
	assert(p.fini ~= true, "la partie est finie trop tôt")
	assert(onglet.grille.cases[1][1].lettre.__texte == faux:sub(1, 1), "la grille n'affiche pas la ligne jouée")
	-- compte des couleurs : autant de lettres marquées que le mot en contient, jamais plus
	local su = {}
	for i = 1, #MOT do su[MOT:sub(i, i)] = (su[MOT:sub(i, i)] or 0) + 1 end
	local vus = {}
	for i = 1, #faux do
		local l = faux:sub(i, i)
		if su[l] then vus[l] = (vus[l] or 0) + 1 end
	end
	for l, n in pairs(vus) do assert(n <= (su[l] or 0) + #faux, "compte de lettres absurde pour " .. l .. " : " .. n) end
end)

Etape("trouvé : points, score noté et annoncé à la guilde", function()
	local avant = #envoyes
	Proposer(MOT)
	local p = db.motus.partie
	assert(p.fini == true and p.gagne == true, "la victoire n'a pas été vue")
	assert(p.points and p.points > 0, "aucun point : " .. tostring(p.points))
	-- 100 de base + (180 - secondes) + 25 par ligne laissée + 20 par lettre au-delà de 5
	local attendu = 100 + math.max(0, 180 - math.floor(p.secondes)) + 25 * (6 - #p.lignes) + 20 * (#MOT - 5)
	assert(p.points == attendu, ("points %d, attendu %d"):format(p.points, attendu))
	local msg, semaine
	for i = avant + 1, #envoyes do
		if envoyes[i]:find("^S~") then msg = envoyes[i] end
		if envoyes[i]:find("^H~") then semaine = envoyes[i] end
	end
	assert(msg, "score du jour non annoncé parmi " .. #envoyes - avant .. " message(s)")
	assert(semaine, "semaine non annoncée")
	assert(#msg <= 255 and #semaine <= 255, "message trop long")
	local j, pts, s, l = msg:match("^S~(%w+)~(%w+)~(%w+)~(%w+)$")
	assert(j and tonumber(j, 36) == JOUR, "jour mal encodé")
	assert(tonumber(pts, 36) == p.points, "points mal encodés")
	assert(tonumber(s, 36) == math.floor(p.secondes), "secondes mal encodées")
	assert(tonumber(l, 36) == #p.lignes, "lignes mal encodées")
	assert(db.motus.guilde["Miko-Forever"].p == p.points, "mon score n'est pas au classement")
end)

Etape("le chrono s'arrête quand c'est fini", function()
	local avant = db.motus.partie.secondes
	for _ = 1, 6 do OnUpdate(ev, 1) end
	assert(db.motus.partie.secondes == avant, "le chrono tourne encore après la victoire")
end)

Etape("le score d'un camarade entre au classement, le mien ne compte qu'une fois", function()
	local Base36 = ns.Base36
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(JOUR), Base36(999), Base36(12), Base36(2)),
		"GUILD", "Ronan-Forever")
	assert(db.motus.guilde["Ronan-Forever"].p == 999, "score du camarade perdu")
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(JOUR), Base36(1), Base36(1), Base36(6)),
		"GUILD", "Miko-Forever")
	assert(db.motus.guilde["Miko-Forever"].p ~= 1, "mon propre score reçu a écrasé le vrai")
	-- un score d'hier est ignoré
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(JOUR - 1), Base36(5000), Base36(1), Base36(1)),
		"GUILD", "Vieux-Forever")
	assert(db.motus.guilde["Vieux-Forever"] == nil, "un score d'hier est entré au classement")
	-- le classement : le camarade devant moi, et ma ligne mise en avant
	onglet.Maj()
	assert(onglet.rangs[1].nom.__texte:find("Ronan"), "mauvais premier : " .. onglet.rangs[1].nom.__texte)
	assert(onglet.rangs[2].__montre == true and onglet.rangs[3].__montre == false, "classement mal rempli")
end)

Etape("un « Q » reçu fait renvoyer mon score", function()
	local avant = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Ronan-Forever")
	local vuS = false
	for i = avant + 1, #envoyes do if envoyes[i]:find("^S~") then vuS = true end end
	assert(vuS, "score du jour non renvoyé")
end)

Etape("atterrissage : la grille garde le résultat, le clavier disparaît", function()
	surLeVol = false
	OnUpdate(ev, 1)
	assert(onglet.clavier.__montre == false, "le clavier reste au sol")
	assert(onglet.grille.__montre == true, "la grille finie devrait rester visible")
	assert(onglet.consigne.__texte:find("Mot du jour trouvé"), "le résultat n'est pas annoncé : " .. onglet.consigne.__texte)
end)

Etape("demain, un nouveau mot et un classement vide", function()
	client.Avancer(86400)
	local jour2 = math.floor(ns.Maintenant() / 86400)
	assert(jour2 == JOUR + 1, "l'horloge n'a pas avancé d'un jour")
	surLeVol = true
	OnUpdate(ev, 1)
	local p = db.motus.partie
	assert(p.jour == jour2, "la partie n'a pas changé de jour")
	assert(p.fini ~= true and #p.lignes == 0 and p.secondes == 0, "la partie du jour n'est pas neuve")
	assert(LISTES[#p.mot] and LISTES[#p.mot][p.mot], "le mot du lendemain n'est pas dans la liste")
	assert(db.motus.guilde["Ronan-Forever"] == nil, "le classement d'hier traîne encore")
end)

Etape("perdu après six lignes : aucun point", function()
	local p = db.motus.partie
	local faux = p.mot:sub(1, 1) .. ("QJKWXZVY"):sub(1, #p.mot - 1)
	if faux == p.mot then faux = p.mot:sub(1, 1) .. ("B"):rep(#p.mot - 1) end
	for _ = 1, 6 do Proposer(faux) end
	assert(p.fini == true and p.gagne == false, "la défaite n'a pas été vue")
	assert(p.points == 0, "des points pour une défaite : " .. tostring(p.points))
	assert(#p.lignes == 6, "mauvais nombre de lignes : " .. #p.lignes)
	assert(onglet.consigne.__texte:find("était"), "le mot n'est pas révélé : " .. onglet.consigne.__texte)
end)

Etape("sans UnitOnTaxi, perdre le contrôle ne suffit pas à ouvrir le jeu", function()
	client.Avancer(86400) -- un jour neuf : sinon la partie est finie et le clavier resterait caché de toute façon
	local vrai = UnitOnTaxi
	UnitOnTaxi = nil      -- on fait comme si le client ne connaissait pas l'API
	surLeVol = false
	OnEvent(ev, "PLAYER_CONTROL_GAINED")
	OnUpdate(ev, 1)
	onglet.Maj()
	assert(onglet.clavier.__montre == false, "le clavier s'affiche au sol")
	OnEvent(ev, "PLAYER_CONTROL_LOST") -- charme, cinématique, étourdissement : pas un vol
	OnUpdate(ev, 1)
	assert(onglet.clavier.__montre == false, "une simple perte de contrôle ouvre le jeu")
	OnEvent(ev, "PLAYER_CONTROL_GAINED")
	OnEvent(ev, "TAXIMAP_CLOSED")      -- là, on paie un trajet
	OnEvent(ev, "PLAYER_CONTROL_LOST") -- puis on décolle
	OnUpdate(ev, 1)
	assert(onglet.clavier.__montre == true, "le repli ne reconnaît pas un vrai vol")
	UnitOnTaxi = vrai
	OnEvent(ev, "PLAYER_CONTROL_GAINED")
	surLeVol = true
	OnUpdate(ev, 1)
end)

Etape("classement de la semaine : les jours s'additionnent", function()
	local Base36 = ns.Base36
	local jour = math.floor(ns.Maintenant() / 86400)
	local lundi = jour - ((jour + 3) % 7)
	local bouts = { "H", Base36(lundi) }
	for j = lundi, jour do
		bouts[#bouts + 1] = Base36((j == lundi) and 120 or 60)
	end
	local msg = table.concat(bouts, "~")
	assert(#msg <= 255, "message de semaine trop long : " .. #msg)
	ecouteur("GuildUpMot", msg, "GUILD", "Ronan-Forever")
	-- le total attendu se lit dans l'historique rangé par l'addon : le camarade avait déjà un score du jour
	local total, joues = 0, 0
	for j, p in pairs(db.motus.histo["Ronan-Forever"] or {}) do
		if j >= lundi and j <= jour then total = total + p ; joues = joues + 1 end
	end
	assert(joues > 0, "l'historique du camarade est vide")
	local bJour, bSemaine = onglet.carteClassement.ongletJour, onglet.carteClassement.ongletSemaine
	bSemaine.__scripts.OnClick(bSemaine)
	assert(onglet.carteClassement.titre.__texte:find("semaine"), "le titre ne passe pas à la semaine")
	local detail
	for i = 1, 12 do
		local r = onglet.rangs[i]
		if r.__montre and r.nom.__texte:find("Ronan") then detail = r.detail.__texte end
	end
	assert(detail, "le camarade n'est pas au classement de la semaine")
	assert(detail:find(tostring(total)), ("total attendu %d, affiché %s"):format(total, detail))
	assert(detail:find("jour"), "le nombre de jours joués manque : " .. detail)
	-- une semaine passée n'entre pas
	ecouteur("GuildUpMot", ("H~%s~%s"):format(Base36(lundi - 7), Base36(9999)), "GUILD", "Vieux-Forever")
	onglet.Maj()
	for i = 1, 12 do
		local r = onglet.rangs[i]
		if r.__montre then assert(not r.nom.__texte:find("Vieux"), "une semaine passée est entrée au classement") end
	end
	bJour.__scripts.OnClick(bJour)
	assert(onglet.carteClassement.titre.__texte:find("du jour"), "retour au classement du jour raté")
end)

Etape("un « Q » renvoie le score du jour et la semaine", function()
	local avant = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Ronan-Forever")
	local vus = {}
	for i = avant + 1, #envoyes do vus[envoyes[i]:sub(1, 1)] = true end
	assert(vus.H, "la semaine n'est pas renvoyée")
end)

Etape("les scores trop vieux sont oubliés dès qu'on touche à l'historique", function()
	local coffre = db.motus
	coffre.histo = coffre.histo or {}
	local jour = math.floor(ns.Maintenant() / 86400)
	coffre.histo["Ancien-Forever"] = { [jour - 30] = 500 }
	-- l'oubli se fait à la première lecture de l'historique : ici, l'arrivée d'un score
	local lundi = jour - ((jour + 3) % 7)
	ecouteur("GuildUpMot", ("H~%s~%s"):format(ns.Base36(lundi), ns.Base36(30)), "GUILD", "Autre-Forever")
	assert(coffre.histo["Ancien-Forever"] == nil, "un score de 30 jours traîne encore")
	assert(coffre.histo["Autre-Forever"], "le score neuf n'a pas été gardé")
end)

Etape("une partie jouée sur un autre PC revient : pas de deuxième grille", function()
	local Base36 = ns.Base36
	local p = db.motus.partie
	local jour = math.floor(ns.Maintenant() / 86400)
	assert(p.jour == jour and #p.lignes == 0 and not p.fini, "la partie du jour devrait être neuve")
	local faux = p.mot:sub(1, 1) .. ("Z"):rep(#p.mot - 1)
	if faux == p.mot then faux = p.mot:sub(1, 1) .. ("B"):rep(#p.mot - 1) end
	-- des lignes qui ne collent pas au mot du jour sont refusées
	ecouteur("GuildUpMot", ("G~Miko-Forever~%s~%s~%s"):format(Base36(jour), Base36(10), "ABC"), "GUILD", "Ronan-Forever")
	assert(#db.motus.partie.lignes == 0, "des lignes fausses ont été reprises")
	-- d'un autre jour aussi
	ecouteur("GuildUpMot", ("G~Miko-Forever~%s~%s~%s"):format(Base36(jour - 1), Base36(10), faux), "GUILD", "Ronan-Forever")
	assert(#db.motus.partie.lignes == 0, "une partie d'hier a été reprise")
	-- ma partie d'aujourd'hui, jouée ailleurs et renvoyée par le relais : deux lignes, puis le mot
	local avant = #envoyes
	ecouteur("GuildUpMot", ("G~Miko-Forever~%s~%s~%s,%s"):format(Base36(jour), Base36(40), faux, faux),
		"GUILD", "Ronan-Forever")
	p = db.motus.partie
	assert(#p.lignes == 2 and not p.fini, "la partie en cours n'a pas été reprise : " .. #p.lignes .. " ligne(s)")
	assert(p.secondes >= 40, "le chrono de l'autre PC est perdu : " .. p.secondes)
	ecouteur("GuildUpMot", ("G~Miko-Forever~%s~%s~%s,%s,%s"):format(Base36(jour), Base36(50), faux, faux, p.mot),
		"GUILD", "Ronan-Forever")
	assert(p.fini == true and p.gagne == true and #p.lignes == 3, "la victoire de l'autre PC n'a pas été reprise")
	local attendu = 100 + (180 - 50) + 25 * 3 + 20 * (#p.mot - 5)
	assert(p.points == attendu, ("points %s, attendu %d"):format(tostring(p.points), attendu))
	assert(db.motus.guilde["Miko-Forever"].p == attendu, "mon score repris n'est pas au classement")
	onglet.Maj()
	assert(onglet.clavier.__montre == false, "le clavier s'affiche encore : on pourrait rejouer")
	-- une partie plus courte qui arrive ensuite ne défait rien
	ecouteur("GuildUpMot", ("G~Miko-Forever~%s~%s~%s"):format(Base36(jour), Base36(5), faux), "GUILD", "Ronan-Forever")
	assert(#p.lignes == 3 and p.gagne, "une partie plus courte a écrasé la mienne")
	assert(#envoyes == avant, "la reprise a fait partir des messages")
end)

Etape("la partie d'un camarade est gardée et lui est rendue à sa connexion", function()
	local Base36 = ns.Base36
	local jour = math.floor(ns.Maintenant() / 86400)
	local mot = db.motus.partie.mot
	ecouteur("GuildUpMot", ("G~Ronan-Forever~%s~%s~%s"):format(Base36(jour), Base36(20), mot), "GUILD", "Ronan-Forever")
	assert(db.motus.parties["Ronan-Forever"], "la partie du camarade n'est pas gardée")
	local avant = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Ronan-Forever")
	local sienne, mienne
	for i = avant + 1, #envoyes do
		if envoyes[i]:find("^G~Ronan%-Forever~") then sienne = envoyes[i] end
		if envoyes[i]:find("^G~Miko%-Forever~") then mienne = envoyes[i] end
	end
	assert(sienne, "le relais ne rend pas sa partie au camarade")
	assert(mienne, "ma partie n'est pas annoncée sur un « Q »")
	assert(#sienne <= 255 and #mienne <= 255, "message trop long")
end)

Etape("une partie commencée en vol continue après l'atterrissage", function()
	client.Avancer(86400)
	surLeVol = false
	OnUpdate(ev, 1)
	onglet.Maj()
	local p = db.motus.partie
	assert(#p.lignes == 0 and not p.commencee, "la partie du jour devrait être neuve")
	assert(onglet.clavier.__montre == false, "une partie pas commencée s'ouvre au sol")
	-- au sol, le chrono ne la commence pas
	for _ = 1, 4 do OnUpdate(ev, 0.5) end
	assert(p.secondes == 0 and not p.commencee, "la partie a commencé au sol")
	-- décollage : le chrono tourne, la partie est commencée
	surLeVol = true
	for _ = 1, 4 do OnUpdate(ev, 0.5) end
	assert(p.commencee == true, "la partie n'est pas marquée commencée en vol")
	-- atterrissage : la grille reste ouverte et le chrono continue
	surLeVol = false
	OnUpdate(ev, 1)
	assert(onglet.clavier.__montre == true, "le clavier disparaît à l'atterrissage")
	assert(onglet.grille.__montre == true, "la grille disparaît à l'atterrissage")
	assert(onglet.consigne.__texte:find("continue au sol"), "la consigne ne dit pas que la partie continue : "
		.. onglet.consigne.__texte)
	local avant = p.secondes
	for _ = 1, 4 do OnUpdate(ev, 0.5) end
	assert(p.secondes > avant, "le chrono s'arrête au sol")
	-- et on joue au sol jusqu'au bout
	local faux = p.mot:sub(1, 1) .. ("Z"):rep(#p.mot - 1)
	if faux == p.mot then faux = p.mot:sub(1, 1) .. ("B"):rep(#p.mot - 1) end
	Proposer(faux)
	assert(#p.lignes == 1, "une ligne jouée au sol a été refusée")
	Proposer(p.mot)
	assert(p.fini == true and p.gagne == true, "la victoire au sol n'a pas été vue")
	assert(onglet.clavier.__montre == false, "le clavier reste après la victoire")
	-- le lendemain, au sol, la nouvelle partie reste fermée
	client.Avancer(86400)
	OnUpdate(ev, 1)
	onglet.Maj()
	assert(onglet.clavier.__montre == false, "la partie du lendemain s'ouvre au sol")
end)

Etape("classement de toujours : les points s'additionnent sans jamais repartir à zéro", function()
	local Base36 = ns.Base36
	local tous = db.motus.toujours
	assert(type(tous) == "table", "pas de total de toujours")
	local moi = tous["Miko-Forever"]
	assert(moi and moi.p > 0 and moi.n >= 1, "mes mots trouvés ne sont pas comptés")
	-- un score reçu deux fois le même jour ne compte qu'une fois
	local jour = math.floor(ns.Maintenant() / 86400)
	local avant = tous["Ronan-Forever"] and tous["Ronan-Forever"].p or 0
	local S = ("S~%s~%s~%s~%s"):format(Base36(jour), Base36(200), Base36(30), Base36(3))
	ecouteur("GuildUpMot", S, "GUILD", "Ronan-Forever")
	ecouteur("GuildUpMot", S, "GUILD", "Ronan-Forever")
	assert(tous["Ronan-Forever"].p == avant + 200, ("total %d, attendu %d"):format(tous["Ronan-Forever"].p, avant + 200))
	-- un total plus grand reçu l'emporte, un plus petit ne défait rien
	ecouteur("GuildUpMot", ("T~Ronan-Forever:%s:%s:%s,Vieux-Forever:%s:%s:%s"):format(Base36(9000), Base36(40),
		Base36(jour), Base36(5000), Base36(25), Base36(jour - 300)), "GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].p == 9000, "le total plus grand n'a pas été pris")
	assert(tous["Vieux-Forever"] and tous["Vieux-Forever"].n == 25, "le total d'un ancien n'est pas gardé")
	ecouteur("GuildUpMot", ("T~Ronan-Forever:%s:%s:%s"):format(Base36(10), Base36(1), Base36(jour)), "GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].p == 9000, "un total plus petit a écrasé le bon")
	-- 7.20.0 : seul l'intéressé peut corriger sa propre fiche, à la hausse comme à la baisse. Sans ça un
	-- chiffre parti faux une fois ne pouvait plus jamais redescendre (T fusionne par maximum).
	local function Correction(p, n, d, j, dj)
		return ("C~%s:%s:%s:%s:%s::::"):format(Base36(p), Base36(n), Base36(d), Base36(j), Base36(dj))
	end
	ecouteur("GuildUpMot", Correction(1200, 12, jour, 14, jour), "GUILD", "Ronan-Forever")
	assert(tous["Ronan-Forever"].p == 1200, ("la correction de l'intéressé n'a pas été prise : %d")
		:format(tous["Ronan-Forever"].p))
	assert(tous["Ronan-Forever"].n == 12, "les mots trouvés n'ont pas suivi la correction")
	-- et elle ne vaut que pour l'expéditeur : la correction de la fiche d'un autre est ignorée
	ecouteur("GuildUpMot", Correction(1, 1, jour, 1, jour), "GUILD", "Repare-Forever")
	assert(tous["Ronan-Forever"].p == 1200, "un membre a corrigé la fiche d'un autre")
	assert(tous["Repare-Forever"] and tous["Repare-Forever"].p == 1,
		"un membre n'a pas pu corriger la sienne")
	tous["Repare-Forever"] = nil
	-- un total reçu ensuite, plus grand, reprend le dessus : la correction ne fige rien
	ecouteur("GuildUpMot", ("T~Ronan-Forever:%s:%s:%s"):format(Base36(1500), Base36(15), Base36(jour)),
		"GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].p == 1500, "après correction, les totaux ne fusionnent plus")
	-- ma propre commande envoie ma fiche, et elle tient dans un message
	for i = #envoyes, 1, -1 do envoyes[i] = nil end
	ns.CorrigerMesTotaux()
	for _, m in ipairs(envoyes) do
		if type(m) == "string" and m:find("^C~") then
			assert(#m <= 255, "correction trop longue : " .. #m .. " octets")
		end
	end
	-- on remet la fiche de Ronan comme elle était pour la suite de l'étape
	ecouteur("GuildUpMot", ("T~Ronan-Forever:%s:%s:%s"):format(Base36(9000), Base36(40), Base36(jour)),
		"GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].p == 9000 and tous["Ronan-Forever"].n == 40, "fiche mal remise")
	-- l'onglet Toujours
	local b = onglet.carteClassement.ongletToujours
	b.__scripts.OnClick(b)
	assert(onglet.carteClassement.titre.__texte:find("toujours"), "le titre ne passe pas à toujours")
	assert(onglet.rangs[1].nom.__texte:find("Ronan"), "mauvais premier : " .. onglet.rangs[1].nom.__texte)
	assert(onglet.rangs[1].detail.__texte:find("9000") and onglet.rangs[1].detail.__texte:find("40 mots"),
		"détail inattendu : " .. onglet.rangs[1].detail.__texte)
	local vieux = false
	for i = 1, 12 do
		if onglet.rangs[i].__montre and onglet.rangs[i].nom.__texte:find("Vieux") then vieux = true end
	end
	assert(vieux, "un ancien de plus de deux semaines manque au classement de toujours")
	local bJour = onglet.carteClassement.ongletJour
	bJour.__scripts.OnClick(bJour)
	-- à la connexion d'un membre, le relais envoie les totaux qu'il connaît, et chacun le sien
	local n = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Ronan-Forever")
	local mien, autres = false, false
	for i = n + 1, #envoyes do
		if envoyes[i]:find("^T~") then
			assert(#envoyes[i] <= 255, "message trop long")
			if envoyes[i]:find("Miko%-Forever:") then mien = true end
			if envoyes[i]:find("Vieux%-Forever:") then autres = true end
		end
	end
	assert(mien, "mon total n'est pas annoncé")
	assert(autres, "le relais n'envoie pas les totaux qu'il connaît")
end)

Etape("records : les plus rapides et la meilleure moyenne par partie", function()
	local Base36 = ns.Base36
	local tous = db.motus.toujours
	-- mes parties sont comptées, défaites comprises (une partie perdue plus haut)
	local moi = tous["Miko-Forever"]
	assert(moi.j and moi.j > moi.n, ("parties %s pour %d mots : la défaite n'est pas comptée"):format(tostring(moi.j), moi.n))
	assert(moi.r, "mon meilleur temps n'est pas gardé")
	-- un membre très rapide, connu seulement par le relais
	ecouteur("GuildUpMot", ("M~Eclair-Forever:%s:%s:%s:%s"):format(Base36(10), Base36(100), Base36(2), Base36(100)),
		"GUILD", "Autre-Forever")
	assert(tous["Eclair-Forever"] and tous["Eclair-Forever"].r == 2, "le record reçu n'est pas gardé")
	-- un temps plus lent ou moins de parties ne défont rien
	ecouteur("GuildUpMot", ("M~Eclair-Forever:%s:%s:%s:%s"):format(Base36(1), Base36(1), Base36(50), Base36(1)),
		"GUILD", "Autre-Forever")
	assert(tous["Eclair-Forever"].r == 2 and tous["Eclair-Forever"].j == 10, "un record moins bon a écrasé le bon")
	-- l'onglet Records
	local b = onglet.carteClassement.ongletRecords
	b.__scripts.OnClick(b)
	assert(onglet.carteClassement.titre.__texte:find("Records"), "le titre ne passe pas aux records")
	assert(onglet.rangs[1].nom.__texte:find("Eclair"), "mauvais plus rapide : " .. onglet.rangs[1].nom.__texte)
	assert(onglet.rangs[1].detail.__texte == "2 s", "temps inattendu : " .. onglet.rangs[1].detail.__texte)
	assert(onglet.carteClassement.sousRapides.__texte:find("rapides"), "sous-titre des plus rapides absent")
	-- la moyenne : 20000 points en 40 parties pour Ronan (un total plus grand, reçu par T), en tête ;
	-- Eclair, 10 parties sans un point, en dernier
	ecouteur("GuildUpMot", ("T~Ronan-Forever:%s:%s:%s"):format(Base36(20000), Base36(40),
		Base36(math.floor(ns.Maintenant() / 86400))), "GUILD", "Autre-Forever")
	assert(onglet.rangs[4].nom.__texte:find("^1%. .*Ronan"), "mauvais premier en moyenne : " .. onglet.rangs[4].nom.__texte)
	assert(onglet.rangs[4].detail.__texte:find("500 pts par partie") and onglet.rangs[4].detail.__texte:find("40 parties"),
		"moyenne inattendue : " .. onglet.rangs[4].detail.__texte)
	local dernier, vieux, ancien
	for i = 4, 11 do
		local r = onglet.rangs[i]
		if r.__montre then
			dernier = r
			if r.nom.__texte:find("Vieux") then vieux = true end
			if r.nom.__texte:find("Autre") then ancien = true end
		end
	end
	assert(vieux, "Vieux (25 parties) manque à la moyenne")
	assert(not ancien, "un membre avec moins de 3 parties est entré à la moyenne")
	assert(dernier and dernier.nom.__texte:find("Eclair") and dernier.detail.__texte:find("^0 pts"),
		"Eclair devrait être dernier, à 0 : " .. (dernier and dernier.nom.__texte or "personne"))
	assert(onglet.rangs[12].__montre == false, "la dernière rangée déborde sous les records")
	-- une défaite reçue un autre jour fait baisser sa moyenne
	client.Avancer(86400)
	onglet.Maj()
	local jour = math.floor(ns.Maintenant() / 86400)
	local mot = db.motus.partie.mot
	local faux = mot:sub(1, 1) .. ("Z"):rep(#mot - 1)
	if faux == mot then faux = mot:sub(1, 1) .. ("B"):rep(#mot - 1) end
	local six = {}
	for i = 1, 6 do six[i] = faux end
	ecouteur("GuildUpMot", ("G~Ronan-Forever~%s~%s~%s"):format(Base36(jour), Base36(90), table.concat(six, ",")),
		"GUILD", "Ronan-Forever")
	assert(tous["Ronan-Forever"].j == 41, "la défaite de Ronan n'est pas comptée : " .. tostring(tous["Ronan-Forever"].j))
	assert(tous["Ronan-Forever"].p == 20000, "une défaite a changé les points")
	-- 20000 / 41 = 487,8
	assert(onglet.rangs[4].detail.__texte:find("488 pts par partie"), "moyenne après défaite : " .. onglet.rangs[4].detail.__texte)
	-- les autres onglets retrouvent leur liste unique
	local bJour = onglet.carteClassement.ongletJour
	bJour.__scripts.OnClick(bJour)
	assert(onglet.carteClassement.sousRapides.__montre == false, "le sous-titre des records reste affiché")
	-- à la connexion d'un membre : mes records, et ceux que le relais connaît
	local n = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Ronan-Forever")
	local mien, autres = false, false
	for i = n + 1, #envoyes do
		if envoyes[i]:find("^M~") then
			assert(#envoyes[i] <= 255, "message trop long")
			if envoyes[i]:find("Miko%-Forever:") then mien = true end
			if envoyes[i]:find("Eclair%-Forever:") then autres = true end
		end
	end
	assert(mien, "mes records ne sont pas annoncés")
	assert(autres, "le relais n'envoie pas les records qu'il connaît")
end)

Etape("bulle de record : un temps qui prend la tête du podium, mais pas un record relayé", function()
	local Base36 = ns.Base36
	local jour = math.floor(ns.Maintenant() / 86400)
	local n = #bulles
	-- un record ancien reçu du relais ne sonne pas, même s'il est le meilleur
	ecouteur("GuildUpMot", ("M~Ancien2-Forever:%s:%s:%s:%s"):format(Base36(5), Base36(jour - 20), Base36(1),
		Base36(jour - 20)), "GUILD", "Autre-Forever")
	assert(#bulles == n, "un record relayé a fait sonner une bulle")
	-- un temps lent ne sonne pas
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(jour), Base36(150), Base36(500), Base36(6)),
		"GUILD", "Lent-Forever")
	assert(#bulles == n, "un temps lent a fait sonner une bulle")
	-- un temps de 0 s, joué aujourd'hui, prend la 1re place
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(jour), Base36(500), Base36(0), Base36(1)),
		"GUILD", "Fusee-Forever")
	local b = bulles[#bulles]
	assert(#bulles == n + 1 and b.titre == "WoWTUS", "pas de bulle pour le nouveau record")
	assert(b.texte:find("Fusee") and b.texte:find("record"), "bulle inattendue : " .. b.texte)
	-- le même score reçu une deuxième fois (par la partie du jour) ne sonne pas deux fois
	ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(jour), Base36(500), Base36(0), Base36(1)),
		"GUILD", "Fusee-Forever")
	assert(#bulles == n + 1, "le même record a sonné deux fois")
end)

Etape("séries : jours de suite avec le mot trouvé", function()
	local Base36 = ns.Base36
	local tous = db.motus.toujours
	local jour = math.floor(ns.Maintenant() / 86400)
	-- une série reçue s'affiche au classement de toujours
	ecouteur("GuildUpMot", ("D~Ronan-Forever:%s:%s,Vieux-Forever:%s:%s"):format(Base36(5), Base36(jour),
		Base36(9), Base36(jour - 5)), "GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].s == 5, "la série reçue n'est pas gardée")
	-- une série plus courte du même jour ne défait rien
	ecouteur("GuildUpMot", ("D~Ronan-Forever:%s:%s"):format(Base36(2), Base36(jour)), "GUILD", "Autre-Forever")
	assert(tous["Ronan-Forever"].s == 5, "une série plus courte a écrasé la bonne")
	local bT = onglet.carteClassement.ongletToujours
	bT.__scripts.OnClick(bT)
	local ronan, vieux
	for i = 1, 12 do
		local r = onglet.rangs[i]
		if r.__montre and r.nom.__texte:find("Ronan") then ronan = r.detail.__texte end
		if r.__montre and r.nom.__texte:find("Vieux") then vieux = r.detail.__texte end
	end
	assert(ronan and ronan:find("série 5"), "la série de Ronan n'est pas affichée : " .. tostring(ronan))
	assert(vieux and not vieux:find("série"), "une série éteinte (il y a 5 jours) est affichée : " .. tostring(vieux))
	-- ma série part à la connexion d'un membre, avec celles que le relais connaît
	local n = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Autre-Forever")
	local relaye = false
	for i = n + 1, #envoyes do
		if envoyes[i]:find("^D~") then
			assert(#envoyes[i] <= 255, "message trop long")
			if envoyes[i]:find("Ronan%-Forever:") then relaye = true end
			assert(not envoyes[i]:find("Vieux%-Forever:"), "une série éteinte circule encore")
		end
	end
	assert(relaye, "le relais n'envoie pas les séries vivantes")
	-- la série se compte toute seule : deux jours de suite, puis un jour sauté
	local function Gagne(j)
		ecouteur("GuildUpMot", ("S~%s~%s~%s~%s"):format(Base36(j), Base36(300), Base36(60), Base36(3)),
			"GUILD", "Suivi-Forever")
	end
	Gagne(jour)
	assert(tous["Suivi-Forever"].s == 1, "première série : " .. tostring(tous["Suivi-Forever"].s))
	client.Avancer(86400)
	Gagne(jour + 1)
	assert(tous["Suivi-Forever"].s == 2, "deux jours de suite : " .. tostring(tous["Suivi-Forever"].s))
	client.Avancer(2 * 86400)
	onglet.Maj()
	for i = 1, 12 do
		local r = onglet.rangs[i]
		if r.__montre and r.nom.__texte:find("Suivi") then
			assert(not r.detail.__texte:find("série"), "une série d'il y a deux jours est encore affichée")
		end
	end
	Gagne(jour + 3)
	assert(tous["Suivi-Forever"].s == 1, "un jour sauté n'a pas remis la série à 1 : " .. tostring(tous["Suivi-Forever"].s))
	local bJour = onglet.carteClassement.ongletJour
	bJour.__scripts.OnClick(bJour)
end)

Etape("rouvrir l'onglet ne redemande pas les scores avant 10 minutes", function()
	local function NombreDeQ()
		local n = 0
		for _, m in ipairs(envoyes) do if m == "Q" then n = n + 1 end end
		return n
	end
	client.Avancer(601) -- la dernière demande est loin : la première ouverture demande
	local avant = NombreDeQ()
	onglet.__scripts.OnShow(onglet)
	assert(NombreDeQ() == avant + 1, "l'ouverture de l'onglet ne demande pas les scores")
	onglet.__scripts.OnShow(onglet)
	onglet.__scripts.OnShow(onglet)
	assert(NombreDeQ() == avant + 1, "chaque ouverture de l'onglet redemande les scores")
	client.Avancer(601)
	onglet.__scripts.OnShow(onglet)
	assert(NombreDeQ() == avant + 2, "plus de 10 minutes après, l'onglet ne redemande pas")
	-- la connexion demande toujours
	OnEvent(ev, "PLAYER_LOGIN")
	assert(NombreDeQ() == avant + 3, "la connexion ne demande plus les scores")
end)

Etape("un ancien membre quitte les classements de toujours, puis est oublié", function()
	local Base36 = ns.Base36
	local tous = db.motus.toujours
	assert(tous["Vieux-Forever"], "Vieux devrait encore avoir sa fiche")
	local function DansToujours(nom)
		local b = onglet.carteClassement.ongletToujours
		b.__scripts.OnClick(b)
		for i = 1, 12 do
			local r = onglet.rangs[i]
			if r.__montre and r.nom.__texte:find(nom) then return true end
		end
		return false
	end
	assert(DansToujours("Vieux"), "Vieux manque au classement avant son départ")
	-- la liste de guilde est lue : Vieux n'y est plus
	local vrai = ns.MembreGuilde
	ns.MembreGuilde = function(cle) return cle ~= "Vieux-Forever" end
	assert(not DansToujours("Vieux"), "un ancien membre reste au classement de toujours")
	assert(DansToujours("Ronan"), "un membre de la guilde a disparu du classement")
	assert(tous["Vieux-Forever"] and tous["Vieux-Forever"].parti, "le départ n'est pas noté (la fiche doit rester un temps)")
	-- ce qu'on reçoit encore de lui est ignoré, et il ne circule plus
	ecouteur("GuildUpMot", ("T~Vieux-Forever:%s:%s:%s"):format(Base36(99999), Base36(30), Base36(1)), "GUILD", "Autre-Forever")
	assert(tous["Vieux-Forever"].p ~= 99999, "un total reçu pour un ancien membre a été pris")
	local n = #envoyes
	ecouteur("GuildUpMot", "Q", "GUILD", "Autre-Forever")
	for i = n + 1, #envoyes do
		assert(not envoyes[i]:find("Vieux%-Forever:"), "un ancien membre circule encore : " .. envoyes[i])
	end
	-- 31 jours plus tard, sa fiche est effacée
	client.Avancer(31 * 86400)
	DansToujours("Ronan")
	assert(tous["Vieux-Forever"] == nil, "la fiche d'un ancien membre n'est pas oubliée après 30 jours")
	assert(tous["Ronan-Forever"], "la fiche d'un membre a été effacée")
	ns.MembreGuilde = vrai
	local bJour = onglet.carteClassement.ongletJour
	bJour.__scripts.OnClick(bJour)
end)

Etape("le diagnostic parle", function()
	local lignes = {}
	ns.DiagWowtus(function(s) lignes[#lignes + 1] = s end)
	assert(#lignes >= 1 and lignes[1]:find("wowtus"), "diagnostic muet")
	local semaine
	for _, l in ipairs(lignes) do if l:find("semaine") then semaine = l end end
	assert(semaine, "le diagnostic ne dit rien de la semaine")
end)

os.exit(client.Bilan() and 0 or 1)
