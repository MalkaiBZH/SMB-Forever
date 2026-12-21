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

Etape("le diagnostic parle des instances", function()
	local lignes = {}
	ns.DiagInstances(function(l) lignes[#lignes + 1] = l end)
	assert(lignes[1] and lignes[1]:find("2 sortie"), "diagnostic : " .. tostring(lignes[1]))
end)

os.exit(client.Bilan() and 0 or 1)
