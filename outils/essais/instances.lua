-- GuildUpSMB : essai de l'historique des instances (GuildUp_Instances.lua) dans le faux client
-- (outils/essais/faux_client.lua), avec la page Activité (GuildUp_Journal.lua) et ses onglets.
-- Scénario : pas de sortie hors instance ni seul membre de la guilde du groupe ; sortie créée à deux membres
-- (membres hors guilde écartés) ; butin lu dans le chat (le mien, celui d'un membre avec l'addon gardé sans être
-- envoyé, celui d'un membre sans l'addon envoyé, le gris et le hors guilde ignorés) ; doublon reçu ; boss (nom
-- caché ignoré) ; sortie puis retour dans l'instance : la même sortie ; sortie reçue qui chevauche la mienne :
-- fondue (alias) ; autre instance reçue : une sortie de plus ; relais à la demande « Q » ; onglet de la page.
-- Usage, depuis la racine du dépôt :  lua outils/essais/instances.lua GuildUpSMB   (code de sortie 1 si un essai rate)
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, db, cadres, unites = client.ns, client.db, client.cadres, client.unites
local envoyes, Charger, Etape = client.envoyes, client.Charger, client.Etape

local GUILDE = GetGuildInfo()
local MORTEMINES = 36

-- l'instance où je suis, et mon groupe, pilotés par l'essai
local instance -- nil : dehors
GetInstanceInfo = function()
	if not instance then return "Forêt d'Elwynn", "none", 0, "", 5, 0, false, 0 end
	return instance.nom, instance.genre or "party", 1, "Normal", 5, 0, false, instance.id
end
IsInRaid = function() return false end
local groupe = {}
GetNumGroupMembers = function() return #groupe > 0 and (#groupe + 1) or 0 end
local function Groupe(liste)
	for i = 1, 4 do unites["party" .. i] = nil end
	groupe = liste
	for i, m in ipairs(liste) do unites["party" .. i] = m end
end
ns.NomComplet = function(u) return unites[u] and unites[u].cle end
ns.Coeur.EstDeMaGuilde = function(u) return unites[u] and unites[u].guilde or false end
-- Ronan a l'addon (il s'est annoncé pendant la session), Lena non
ns.VersionMembre = function(cle) if cle == "Ronan-Forever" then return "7.16.0", 0, true end end
-- qualité des objets : 1002 épique, 1004 vert, 2589 blanc, les autres bleus
local QUALITE = { [1002] = 4, [1004] = 2, [2589] = 1 }
ns.InfoObjet = function(o) return "Objet " .. o, "[Objet " .. o .. "]", QUALITE[o] or 3, "icone" end

local RONAN = { nom = "Ronan", cle = "Ronan-Forever", guilde = true }
local LENA = { nom = "Lena", cle = "Lena-Forever", guilde = true }
local PAUL = { nom = "Paul", cle = "Paul-Ailleurs", guilde = false }

-- les textes posés dans la page, pour les retrouver
Charger("GuildUp_Style.lua")
local textes = {}
local VraiTexte = ns.UI.Texte
ns.UI.Texte = function(...)
	local t = VraiTexte(...)
	textes[#textes + 1] = t
	return t
end
local function TexteMontre(motif)
	for _, t in ipairs(textes) do
		if t.__texte and t.__texte:find(motif, 1, true) then return true end
	end
	return false
end

Charger("GuildUp_Journal.lua")
local premierCadre = #cadres + 1
Charger("GuildUp_Instances.lua")
local ev
for i = premierCadre, #cadres do if cadres[i].__scripts.OnEvent then ev = cadres[i] end end
local OnEvent, OnUpdate = ev.__scripts.OnEvent, ev.__scripts.OnUpdate
local ecouteur = client.Ecouteur()

local function Sorties()
	local c = db.instances and db.instances[GUILDE]
	local liste = {}
	for _, s in pairs(c and c.s or {}) do liste[#liste + 1] = s end
	table.sort(liste, function(a, b) return a.d < b.d end)
	return liste
end
local function Vider() for i = #envoyes, 1, -1 do envoyes[i] = nil end end
local function Envoye(motif)
	for _, m in ipairs(envoyes) do if m:find(motif) then return m end end
end
local function Butin(s, objet)
	for _, e in ipairs(s.l) do if e.o == objet then return e end end
end
local function Lien(objet, couleur)
	return ("|cff%s|Hitem:%d::::|h[Objet %d]|h|r"):format(couleur or "0070dd", objet, objet)
end

Etape("le module se charge et déclare sa page", function()
	assert(ev and OnEvent and OnUpdate, "pas de cadre d'évènements")
	assert(type(ecouteur) == "function", "aucune écoute")
	assert(type(client.CreerPage()) == "function", "le module n'a pas déclaré sa page du menu")
end)

OnEvent(ev, "PLAYER_ENTERING_WORLD")

Etape("une demande « Q » part à la connexion, et rien n'est noté dehors", function()
	assert(Envoye("^Q~%w+$"), "pas de demande Q")
	assert(#Sorties() == 0, "une sortie hors instance")
end)

Etape("seul membre de la guilde du groupe : pas de sortie", function()
	instance = { nom = "Les Mortemines", id = MORTEMINES }
	Groupe({ PAUL })
	OnEvent(ev, "GROUP_ROSTER_UPDATE")
	assert(#Sorties() == 0, "une sortie avec un seul membre de la guilde")
end)

Etape("deux membres de la guilde dans le groupe : la sortie commence", function()
	Vider()
	Groupe({ PAUL, RONAN, LENA })
	OnEvent(ev, "GROUP_ROSTER_UPDATE")
	local s = Sorties()
	assert(#s == 1, "attendu 1 sortie, vu " .. #s)
	s = s[1]
	assert(s.i == MORTEMINES and s.n == "Les Mortemines", "mauvaise instance")
	assert(s.m["Miko-Forever"] and s.m["Ronan-Forever"] and s.m["Lena-Forever"], "membres manquants")
	assert(not s.m["Paul-Ailleurs"], "un joueur hors guilde compté comme membre")
	assert(Envoye("^S~" .. s.id:gsub("%-", "%%-") .. "~"), "la sortie n'est pas annoncée")
	local m = Envoye("^M~")
	assert(m and m:find("Ronan%-Forever") and not m:find("Paul"), "membres mal envoyés : " .. tostring(m))
end)

local MA_SORTIE = Sorties()[1].id

Etape("butin lu dans le chat : le mien, celui des membres, pas le gris ni celui des autres", function()
	Vider()
	client.Avancer(30)
	OnEvent(ev, "CHAT_MSG_LOOT", "Vous recevez le butin : " .. Lien(1000) .. ".")
	OnEvent(ev, "CHAT_MSG_LOOT", "Ronan reçoit le butin : " .. Lien(1001) .. "x2.")
	OnEvent(ev, "CHAT_MSG_LOOT", "Lena reçoit le butin : " .. Lien(1002) .. ".")
	OnEvent(ev, "CHAT_MSG_LOOT", "Paul reçoit le butin : " .. Lien(1003) .. ".")
	OnEvent(ev, "CHAT_MSG_LOOT", "Vous recevez le butin : " .. Lien(2589, "ffffff") .. ".")
	local s = Sorties()[1]
	assert(#s.l == 3, "attendu 3 objets, vu " .. #s.l)
	assert(Butin(s, 1000).q == "Miko-Forever", "mon objet mal attribué")
	local r = Butin(s, 1001)
	assert(r and r.q == "Ronan-Forever" and r.n == 2, "l'objet de Ronan mal lu")
	assert(not Butin(s, 1003), "le butin d'un joueur hors guilde gardé")
	assert(not Butin(s, 2589), "un objet gris gardé")
	assert(Envoye("^L~.-~Miko%-Forever~"), "mon butin n'est pas envoyé")
	assert(Envoye("^L~.-~Lena%-Forever~"), "le butin d'un membre sans l'addon n'est pas envoyé")
	assert(not Envoye("^L~.-~Ronan%-Forever~"), "le butin de Ronan envoyé alors qu'il a l'addon")
end)

Etape("le même objet reçu de Ronan n'est pas compté deux fois", function()
	local s = Sorties()[1]
	ecouteur("GuildUpIns", ("L~%s~Ronan-Forever~%s:2:%s"):format(MA_SORTIE, ns.Base36(1001), ns.Base36(31)),
		"GUILD", "Ronan-Forever")
	assert(#s.l == 3, "doublon ajouté : " .. #s.l)
end)

Etape("boss vaincu, et nom caché ignoré", function()
	Vider()
	client.secrets["Boss caché"] = true
	OnEvent(ev, "ENCOUNTER_END", 1, "Boss caché", 1, 5, 1)
	OnEvent(ev, "ENCOUNTER_END", 2, "Rhahk'Zor", 1, 5, 0)
	OnEvent(ev, "ENCOUNTER_END", 3, "Edwin VanCleef", 1, 5, 1)
	local s = Sorties()[1]
	assert(s.b["Edwin VanCleef"], "boss non noté")
	assert(not s.b["Rhahk'Zor"], "un combat perdu compté")
	assert(not s.b["Boss caché"], "un nom caché lu")
	assert(Envoye("^B~.-Edwin VanCleef"), "boss non envoyé")
end)

Etape("sortir puis revenir dans l'instance : la même sortie", function()
	client.Avancer(120)
	instance = nil
	OnEvent(ev, "ZONE_CHANGED_NEW_AREA")
	local fin = Sorties()[1].f
	client.Avancer(300)
	instance = { nom = "Les Mortemines", id = MORTEMINES }
	OnEvent(ev, "ZONE_CHANGED_NEW_AREA")
	OnUpdate(ev, 6)
	local s = Sorties()
	assert(#s == 1, "une deuxième sortie au retour : " .. #s)
	assert(s[1].f > fin, "la fin n'avance plus")
end)

Etape("une sortie reçue qui chevauche la mienne s'y fond", function()
	local s = Sorties()[1]
	local autre = ns.Base36(s.d + 10) .. "-" .. ns.Base36(MORTEMINES)
	ecouteur("GuildUpIns", ("S~%s~%s~%s~%s~Les Mortemines"):format(autre, ns.Base36(MORTEMINES), ns.Base36(s.d + 10),
		ns.Base36(s.f)), "GUILD", "Lena-Forever")
	ecouteur("GuildUpIns", ("L~%s~Lena-Forever~%s:1:5"):format(autre, ns.Base36(1003)), "GUILD", "Lena-Forever")
	assert(#Sorties() == 1, "la sortie reçue n'a pas été fondue")
	assert(Butin(s, 1003), "le butin reçu sous l'autre id est perdu")
end)

Etape("une autre instance reçue : une sortie de plus", function()
	local d = ns.Maintenant() - 86400
	ecouteur("GuildUpIns", ("S~%s-%s~%s~%s~%s~Donjon du Rempart-du-Néant"):format(ns.Base36(d), ns.Base36(48),
		ns.Base36(48), ns.Base36(d), ns.Base36(d + 3600)), "GUILD", "Ronan-Forever")
	assert(#Sorties() == 2, "attendu 2 sorties, vu " .. #Sorties())
	ecouteur("GuildUpIns", "S~abc~zz~1~0~Rien", "GUILD", "Ronan-Forever")
	assert(#Sorties() == 2, "une sortie abîmée gardée")
end)

Etape("le relais renvoie les sorties à qui les demande", function()
	Vider()
	ecouteur("GuildUpIns", "Q~0", "GUILD", "Ronan-Forever")
	local n = 0
	for _, m in ipairs(envoyes) do if m:find("^S~") then n = n + 1 end end
	assert(n == 2, "attendu 2 sorties renvoyées, vu " .. n)
	assert(Envoye("^M~") and Envoye("^B~") and Envoye("^L~"), "sortie renvoyée incomplète")
end)

Etape("butin par membre : verts, bleus et épiques", function()
	ecouteur("GuildUpIns", ("L~%s~Ronan-Forever~%s:1:%s"):format(MA_SORTIE, ns.Base36(1004), ns.Base36(200)),
		"GUILD", "Ronan-Forever")
	local n = ns.ButinParMembre()
	assert(n["Miko-Forever"] and n["Miko-Forever"].bleu == 1, "mes bleus mal comptés")
	assert(n["Ronan-Forever"].bleu == 1 and n["Ronan-Forever"].vert == 1, "le butin de Ronan mal compté")
	assert(n["Lena-Forever"].epique == 1 and n["Lena-Forever"].bleu == 1, "le butin de Lena mal compté")
	assert(not n["Paul-Ailleurs"], "un joueur hors guilde compté")
end)

Etape("la page Instances du menu", function()
	local CreerPage = client.CreerPage()
	assert(CreerPage, "pas de page Instances")
	local p = CreerPage(UIParent)
	p.Ouvrir()
	assert(TexteMontre("Instances de la guilde"), "le titre de la page manque")
	assert(TexteMontre("gardés 60 jours"), "le sous-titre manque")
	assert(TexteMontre("Les Mortemines"), "la sortie n'apparaît pas")
	assert(TexteMontre("Edwin VanCleef"), "les boss n'apparaissent pas")
	assert(TexteMontre("Butin (5)"), "le butin n'est pas compté")
	assert(TexteMontre("Épiques"), "le tableau du butin par membre n'apparaît pas")
	p.Maj()
end)

local function Sortie(id)
	local c = db.instances and db.instances[GUILDE]
	return c and (c.s[id] or (c.alias[id] and c.s[c.alias[id]]))
end
local function Fil()
	local j = db.journal and db.journal[GUILDE]
	return (j and j.e) or {}
end
--------------------------------------------------------------------------------
-- 7.19.0 : ordre des boss, rattrapage qui converge, record, pastille, fil
--------------------------------------------------------------------------------

Etape("les boss sortent dans l'ordre où ils sont tombés, pas dans l'ordre alphabétique", function()
	local s = Sortie(MA_SORTIE)
	-- trois boss d'affilée dans ma sortie, dans un ordre qui n'est pas l'alphabétique
	for _, nom in ipairs({ "Rhahk'Zor", "Sneed", "Aboyeur" }) do
		client.Avancer(60)
		OnEvent(ev, "BOSS_KILL", 0, nom)
	end
	local ordre = {}
	for nom, quand in pairs(s.b) do ordre[#ordre + 1] = { nom = nom, t = quand } end
	table.sort(ordre, function(a, b) return a.t < b.t end)
	local noms = {}
	for _, x in ipairs(ordre) do noms[#noms + 1] = x.nom end
	assert(table.concat(noms, ","):find("Rhahk'Zor,Sneed,Aboyeur", 1, true),
		"ordre inattendu : " .. table.concat(noms, ", "))
	for _, x in ipairs(ordre) do assert(x.t > 0, "le boss " .. x.nom .. " n'a pas d'heure") end
	-- et le message envoyé porte bien l'heure
	assert(Envoye("^B~[%w%-]+~.*Aboyeur:%w+"), "l'heure du boss n'est pas envoyée")
end)

Etape("un boss reçu au format d'avant la 7.19.0 est accepté", function()
	local s = Sortie(MA_SORTIE)
	ecouteur("GuildUpIns", ("B~%s~Vieux Croûton"):format(MA_SORTIE), "GUILD", "Ronan-Forever")
	assert(s.b["Vieux Croûton"] ~= nil, "un boss sans heure est refusé")
	assert((tonumber(s.b["Vieux Croûton"]) or 0) == 0, "une heure a été inventée")
	-- et une vraie heure reçue ensuite la remplace
	ecouteur("GuildUpIns", ("B~%s~Vieux Croûton:%s"):format(MA_SORTIE, ns.Base36(90)), "GUILD", "Ronan-Forever")
	assert((tonumber(s.b["Vieux Croûton"]) or 0) > 0, "l'heure reçue ensuite n'a pas été gardée")
end)

Etape("chaque objet est rattaché au dernier boss tombé avant lui", function()
	local s = Sortie(MA_SORTIE)
	client.Avancer(30)
	local avant = #s.l
	OnEvent(ev, "CHAT_MSG_LOOT", ("Vous recevez le butin : %s."):format(Lien(1007)))
	assert(#s.l == avant + 1, "le butin n'a pas été pris")
	local p = client.CreerPage()(UIParent)
	p.Ouvrir()
	-- le dernier boss tombé avant cet objet est Aboyeur (les trois kills précèdent le butin)
	assert(TexteMontre("· Aboyeur"), "l'objet n'est pas rattaché au boss")
end)

-- une sortie reçue de Ronan : début il y a « age » secondes, durée totale, et ses boss { nom, secondes }
local function SortieRecue(i, nom, age, duree, boss)
	local d = ns.Maintenant() - age
	local id = ("%s-%s"):format(ns.Base36(d), ns.Base36(i))
	ecouteur("GuildUpIns", ("S~%s~%s~%s~%s~%s"):format(id, ns.Base36(i), ns.Base36(d), ns.Base36(d + duree), nom),
		"GUILD", "Ronan-Forever")
	ecouteur("GuildUpIns", ("M~%s~Ronan-Forever,Lena-Forever"):format(id), "GUILD", "Ronan-Forever")
	for _, b in ipairs(boss) do
		ecouteur("GuildUpIns", ("B~%s~%s:%s"):format(id, b[1], ns.Base36(b[2])), "GUILD", "Ronan-Forever")
	end
	return id
end
local function Record(cle) return db.instances[GUILDE].rec[cle] end

Etape("record : du début au boss final, et rien sans boss final", function()
	-- abandonnée après un boss : plus courte que toutes les autres, et pourtant pas un record
	SortieRecue(MORTEMINES, "Les Mortemines", 90000, 400, { { "Rhahk'Zor", 350 }, { "Sneed", 390 } })
	-- finie : le temps s'arrête à VanCleef, pas à la sortie de l'instance une demi-heure plus tard
	SortieRecue(MORTEMINES, "Les Mortemines", 80000, 4200, { { "Rhahk'Zor", 600 }, { "Edwin VanCleef", 2400 } })
	-- arrivé pour le dernier combat : un seul boss, ce n'est pas un temps
	SortieRecue(MORTEMINES, "Les Mortemines", 60000, 900, { { "Edwin VanCleef", 500 } })
	OnUpdate(ev, 10)
	local r = Record("36:")
	assert(r and r.d == 2400, "record attendu 2400 s, vu " .. tostring(r and r.d))
	assert(r.nb == 2 and #r.m == 2, "les membres du record manquent")
	-- plus rapide, et moins rapide
	SortieRecue(MORTEMINES, "Les Mortemines", 50000, 2100, { { "Rhahk'Zor", 500 }, { "Edwin VanCleef", 2000 } })
	SortieRecue(MORTEMINES, "Les Mortemines", 40000, 3000, { { "Rhahk'Zor", 500 }, { "Edwin VanCleef", 2900 } })
	OnUpdate(ev, 10)
	assert(Record("36:").d == 2000, "le plus rapide n'a pas gagné : " .. Record("36:").d)
end)

Etape("record : une aile a le sien, en français comme en anglais", function()
	SortieRecue(189, "Monastère écarlate", 30000, 1500, { { "Herod", 900 }, { "Grand Inquisiteur Whitemane", 1400 } })
	SortieRecue(329, "Stratholme", 28000, 3000, { { "Timmy the Cruel", 700 }, { "Baron Rivendare", 2700 } })
	OnUpdate(ev, 10)
	assert(Record("189:arm").d == 900 and Record("189:cat").d == 1400, "les ailes du Monastère sont mélangées")
	assert(Record("329:baron").d == 2700 and not Record("329:ecar"), "les côtés de Stratholme sont mélangés")
end)

Etape("record : instance inconnue, le plus de boss d'abord, puis le plus court", function()
	SortieRecue(7777, "Donjon neuf", 26000, 600, { { "Un", 400 } })
	SortieRecue(7777, "Donjon neuf", 22000, 2000, { { "Un", 400 }, { "Deux", 1800 } })
	SortieRecue(7777, "Donjon neuf", 18000, 2000, { { "Un", 400 }, { "Deux", 1500 } })
	OnUpdate(ev, 10)
	assert(Record("7777:").b == 2 and Record("7777:").d == 1500, "mauvais record : " .. Record("7777:").d)
end)

Etape("les records survivent aux sorties oubliées, et se voient sur la page", function()
	local c = db.instances[GUILDE]
	local garde = c.s
	c.s = {}
	local p = client.CreerPage()(UIParent)
	p.Ouvrir()
	for _, f in ipairs(cadres) do
		local b = rawget(f, "boutons")
		if b and b[2] and b[2].texte.__texte == "Records" then b[2].__scripts.OnClick(b[2]) end
	end
	assert(TexteMontre("Stratholme (Côté Fléau)"), "les records ne sont pas listés")
	assert(TexteMontre("33 min"), "le temps du record n'est pas affiché")
	local survol
	for _, f in ipairs(cadres) do if rawget(f, "record") then survol = f end end
	survol.__scripts.OnEnter(survol)
	c.s = garde
	p.Ouvrir()
	assert(TexteMontre("record"), "la sortie choisie ne parle pas du record")
end)

Etape("fiche d'une instance : ce que la guilde y a fait, et qui ne l'a jamais finie", function()
	local c = db.instances[GUILDE]
	local fi = c.fi[329]
	assert(#fi.d == 1 and fi.b["Baron Rivendare"] and fi.m["Ronan-Forever"], "la fiche de Stratholme est vide")
	assert(#c.fi[MORTEMINES].d == 5, "sorties aux Mortemines : " .. #c.fi[MORTEMINES].d)
	-- la guilde : Ronan (deux personnages réunis par son pseudo), Lena, Miko
	ns.RosterGuilde = function() return { { cle = "Ronan-Forever" }, { cle = "Ronette-Forever" }, { cle = "Lena-Forever" }, { cle = "Zoe-Forever" } } end
	ns.Identite = function(cle) if cle:find("^Ron") then return { pseudo = "Ron", principal = "Ronan-Forever" } end end
	fi.m["Lena-Forever"] = nil
	local p = client.CreerPage()(UIParent)
	p.Ouvrir()
	for _, f in ipairs(cadres) do
		local b = rawget(f, "boutons")
		if b and b[3] and b[3].texte.__texte == "Instances" then b[3].__scripts.OnClick(b[3]) end
	end
	assert(TexteMontre("Gnomeregan") and TexteMontre("jamais"), "les donjons jamais faits ne sont pas listés")
	local ligne
	for _, f in ipairs(cadres) do if rawget(f, "instance") == 329 then ligne = f end end
	ligne.__scripts.OnClick(ligne)
	assert(TexteMontre("L'ont finie (1) : Ronan"), "qui l'a finie")
	assert(TexteMontre("Commencée, pas finie (1) : Lena"), "qui l'a commencée")
	assert(TexteMontre("Jamais faite en guilde (1) : Zoe"), "qui ne l'a jamais faite")
	assert(TexteMontre("Côté écarlate : |cff9b9380boss final pas encore vaincu"), "ce qu'il reste à faire")
	assert(TexteMontre("Boss vaincus (2)"), "les boss")
	-- les sorties oubliées ne vident pas la fiche
	assert(ns.SortiesEntre(0, ns.Maintenant() + 1)[1].boss >= 1, "les sorties de la semaine")
end)

Etape("les fiches se complètent d'un membre à l'autre, sans rien compter deux fois", function()
	local c = db.instances[GUILDE]
	Vider()
	ecouteur("GuildUpIns", "J~1", "GUILD", "Ronan-Forever")
	local recus = {}
	for i, m in ipairs(envoyes) do recus[i] = m; assert(#m <= 255, "message trop long") end
	local somme = recus[#recus]:match("^J~(%w+)~Ronan%-Forever$")
	assert(somme and #recus > 5, "le relais n'envoie pas ses fiches")
	local avant = c.fi
	c.fi = {}
	for tour = 1, 2 do -- (reçues deux fois : même résultat)
		for _, m in ipairs(recus) do if not m:find("^J") then ecouteur("GuildUpIns", m, "GUILD", "Ronan-Forever") end end
	end
	assert(c.fi[MORTEMINES].n == "Les Mortemines" and #c.fi[MORTEMINES].d == #avant[MORTEMINES].d, "sorties perdues ou doublées")
	Vider()
	ecouteur("GuildUpIns", "J~" .. somme .. "~Miko-Forever", "GUILD", "Ronan-Forever")
	assert(#envoyes == 0, "les fiches reçues ne donnent pas la même somme")
	-- j'en sais plus que le relais : je complète la sienne
	c.fi[329].m["Lena-Forever"] = 1700000000
	ecouteur("GuildUpIns", "J~" .. somme .. "~Miko-Forever", "GUILD", "Ronan-Forever")
	assert(Envoye("^H~95~.*Lena%-Forever"), "je ne complète pas les fiches du relais")
	c.fi = avant
end)

Etape("les records se comparent à la connexion, dans les deux sens", function()
	local c = db.instances[GUILDE]
	Vider()
	ecouteur("GuildUpIns", "P~1", "GUILD", "Ronan-Forever")
	local n = 0
	for _, m in ipairs(envoyes) do if m:find("^R~") then n = n + 1; assert(#m <= 255, "message trop long") end end
	assert(n == 5, "attendu 5 records envoyés, vu " .. n)
	local somme = envoyes[#envoyes]:match("^P~(%w+)~Ronan%-Forever$")
	assert(somme, "la somme du relais ne suit pas")
	-- un autre membre reçoit tout ça : il a la même somme, et ne renvoie rien
	local recus = {}
	for i, m in ipairs(envoyes) do recus[i] = m end
	local avant = c.rec
	c.rec = {}
	for _, m in ipairs(recus) do if m:find("^R~") then ecouteur("GuildUpIns", m, "GUILD", "Ronan-Forever") end end
	Vider()
	ecouteur("GuildUpIns", "P~" .. somme .. "~Miko-Forever", "GUILD", "Ronan-Forever")
	assert(#envoyes == 0, "les records reçus ne donnent pas la même somme")
	-- s'il a mieux, il l'envoie
	c.rec["36:"].d = 1000
	ecouteur("GuildUpIns", "P~" .. somme .. "~Miko-Forever", "GUILD", "Ronan-Forever")
	assert(Envoye("^R~10~"), "le meilleur record n'est pas renvoyé")
	-- un moins bon ne remplace pas le mien, une absurdité non plus
	local B = ns.Base36
	ecouteur("GuildUpIns", ("R~%s~~2~%s~%s~2~X~A,B"):format(B(36), B(1500), B(ns.Maintenant())), "GUILD", "Ronan-Forever")
	ecouteur("GuildUpIns", ("R~%s~~2~%s~%s~2~X~A,B"):format(B(36), B(5), B(ns.Maintenant())), "GUILD", "Ronan-Forever")
	assert(c.rec["36:"].d == 1000, "record écrasé : " .. c.rec["36:"].d)
	c.rec = avant
end)

Etape("un boss dont l'heure est inconnue est transmis sans heure", function()
	local id = SortieRecue(MORTEMINES, "Les Mortemines", 10000, 2000, { { "Sneed", 300 } })
	ecouteur("GuildUpIns", ("B~%s~Gilnid,Cookie:0"):format(id), "GUILD", "Ronan-Forever")
	Vider()
	ecouteur("GuildUpIns", "Q~" .. ns.Base36(ns.Maintenant() - 11000), "GUILD", "Lena-Forever")
	local m
	for _, x in ipairs(envoyes) do if x:find("^B~") and x:find("Gilnid") then m = x end end
	assert(m and m:find("Gilnid,") and not m:find("Gilnid:") and not m:find("Cookie:"), "heure inventée : " .. tostring(m))
	assert(m:find("Sneed:" .. ns.Base36(300)), "l'heure connue est perdue : " .. m)
end)

Etape("le jeu ne donne pas de numéro d'instance : la sortie est notée quand même", function()
	instance = { nom = "Donjon sans numéro" }
	OnEvent(ev, "GROUP_ROSTER_UPDATE")
	local s = Sorties()[#Sorties()]
	assert(s.n == "Donjon sans numéro" and s.i >= 900000, "sortie non créée")
	instance = nil
	OnEvent(ev, "ZONE_CHANGED_NEW_AREA")
	db.instances[GUILDE].s[s.id] = nil
end)

Etape("le rattrapage renvoie les plus anciennes d'abord, pour que « depuis » avance pas à pas", function()
	-- beaucoup de sorties reçues, au-delà de ce qu'un relais renvoie d'un coup
	local base = ns.Maintenant() - 20 * 86400
	for k = 1, 30 do
		local d = base + k * 3600
		local id = ("%s-%s"):format(ns.Base36(d), ns.Base36(900 + k))
		ecouteur("GuildUpIns", ("S~%s~%s~%s~%s~Donjon %d"):format(id, ns.Base36(900 + k), ns.Base36(d),
			ns.Base36(d + 600), k), "GUILD", "Ronan-Forever")
	end
	Vider()
	ecouteur("GuildUpIns", "Q~" .. ns.Base36(base), "GUILD", "Ronan-Forever")
	local fins = {}
	for _, m in ipairs(envoyes) do
		local f = m:match("^S~[%w%-]+~%w+~%w+~(%w+)~")
		if f then fins[#fins + 1] = tonumber(f, 36) end
	end
	assert(#fins > 1, "le relais n'a rien renvoyé")
	for k = 2, #fins do
		assert(fins[k] >= fins[k - 1], "les sorties sont renvoyées de la plus récente à la plus ancienne : "
			.. "celui qui demande sauterait par-dessus les autres, perdues pour toujours")
	end
	assert(fins[1] <= base + 2 * 3600, "la plus ancienne du créneau n'est pas partie en premier")
end)

Etape("la pastille compte les sorties des autres depuis ma dernière visite", function()
	local c = db.instances[GUILDE]
	c.vu = 0
	local n = ns.NouveautesInstances()
	assert(n > 0, "aucune nouveauté comptée")
	-- les sorties où j'étais ne comptent pas : je les connais
	local mienne = Sorties()[1]
	c.vu = 0
	local avecMoi = 0
	for _, s in pairs(c.s) do if s.m["Miko-Forever"] then avecMoi = avecMoi + 1 end end
	local total = 0
	for _ in pairs(c.s) do total = total + 1 end
	assert(n == total - avecMoi, ("compté %d, attendu %d"):format(n, total - avecMoi))
	-- ouvrir la page remet le compteur à zéro
	local p = client.CreerPage()(UIParent)
	p.Ouvrir()
	assert(ns.NouveautesInstances() == 0, "la pastille ne retombe pas après la visite")
end)

Etape("une sortie finie et calmée est écrite une fois au fil d'activité", function()
	-- la sortie en cours se termine : je quitte l'instance
	instance = nil
	OnEvent(ev, "ZONE_CHANGED_NEW_AREA")
	local avant = #Fil()
	-- avant REPRISE, rien n'est écrit : tout le monde n'a pas encore reçu les mêmes données
	client.Avancer(60)
	for _ = 1, 2 do OnUpdate(ev, 10) end
	assert(#Fil() == avant, "la sortie est écrite au fil avant que les données soient calmées")
	-- passé REPRISE, la ligne part
	client.Avancer(16 * 60)
	for _ = 1, 2 do OnUpdate(ev, 10) end
	local ligne
	for _, x in ipairs(Fil()) do if x.g == "I" then ligne = x end end
	assert(ligne, "aucune ligne « I » au fil d'activité")
	assert(ligne.v:find("Les Mortemines", 1, true), "la ligne ne nomme pas l'instance : " .. ligne.v)
	assert(ns.PhraseActivite(ligne):find("Les Mortemines", 1, true), "la phrase du fil est muette")
	-- et une seule : le deuxième passage n'en rajoute pas
	local n = 0
	for _, x in ipairs(Fil()) do if x.g == "I" then n = n + 1 end end
	for _ = 1, 3 do OnUpdate(ev, 10) end
	local apres = 0
	for _, x in ipairs(Fil()) do if x.g == "I" then apres = apres + 1 end end
	assert(apres == n, "la même sortie est écrite deux fois au fil")
end)

Etape("les sorties déjà vieilles ne sont pas déversées dans le fil", function()
	local avant = 0
	for _, x in ipairs(Fil()) do if x.g == "I" then avant = avant + 1 end end
	-- les trente sorties reçues plus haut ont vingt jours : marquées, jamais écrites
	for _ = 1, 3 do OnUpdate(ev, 10) end
	local apres = 0
	for _, x in ipairs(Fil()) do if x.g == "I" then apres = apres + 1 end end
	assert(apres == avant, "des sorties vieilles de vingt jours ont inondé le fil")
end)

Etape("le diagnostic parle des instances", function()
	local lignes = {}
	ns.DiagInstances(function(l) lignes[#lignes + 1] = l end)
	assert(lignes[1] and lignes[1]:find("sortie%(s%) gardée%(s%)"), "diagnostic : " .. tostring(lignes[1]))
end)

os.exit(client.Bilan() and 0 or 1)
