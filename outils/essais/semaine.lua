-- GuildUpSMB : essai de l'objectif de la semaine (GuildUp_Semaine.lua), avec le vrai fil d'activité et la vraie page
-- d'accueil (GuildUp_Interface.lua). Le faux temps est déplacé d'une semaine à l'autre pour voir passer chaque
-- objectif ; l'essai vérifie le compte, la bulle unique, la série, et que rien ne part sur le réseau.
-- Usage, depuis la racine du dépôt :  lua outils/essais/semaine.lua GuildUpSMB
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, db, cadres, envoyes, bulles = client.ns, client.db, client.cadres, client.envoyes, client.bulles
local Charger, Etape = client.Charger, client.Etape
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
strsplit = function(sep, s) local t = {} for x in (s .. sep):gmatch("(.-)" .. sep) do t[#t + 1] = x end return unpack(t) end

local LUNDI = 345600 + 2972 * 604800 -- lundi 21 décembre 2026
local maintenant = LUNDI + 3600
ns.Maintenant = function() return maintenant end
IsInGuild = function() return true end
local tics = {}
C_Timer = { After = function(_, f) f() end, NewTicker = function(_, f) tics[#tics + 1] = f end }

Charger("GuildUp_Config.lua")
Charger("GuildUp_Style.lua")
Charger("GuildUp_Journal.lua")
local sorties = {}
ns.SortiesEntre = function(debut, fin)
	local l = {}
	for _, s in ipairs(sorties) do if s.t >= debut and s.t < fin then l[#l + 1] = s end end
	return l
end
local avant = #cadres
Charger("GuildUp_Semaine.lua")
local ev = cadres[avant + 1]
ev.__scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD")
local function Tic() for _, f in ipairs(tics) do f() end end
local function Vider(t) for i = #t, 1, -1 do t[i] = nil end end

Etape("première semaine : trois sorties en instance", function()
	local o = ns.ObjectifSemaine()
	assert(o.cible == 3 and o.n == 0 and o.page == "instances" and not o.atteint, o.texte)
	assert(ns.ResteSemaine(o.reste) == "encore 6 jours", ns.ResteSemaine(o.reste))
	sorties = { { t = LUNDI - 10, m = { A = true }, boss = 5 }, { t = LUNDI + 10, m = { A = true, B = true }, boss = 2 },
		{ t = LUNDI + 20, m = { A = true, C = true }, boss = 4 } }
	Tic()
	o = ns.ObjectifSemaine()
	assert(o.n == 2, "la sortie de dimanche compte, ou une autre manque : " .. o.n)
	assert(o.parts[1].cle == "A" and o.parts[1].n == 2, "la part de chacun")
	assert(#bulles == 0, "bulle avant l'heure")
end)

Etape("atteint : une bulle, une seule", function()
	sorties[4] = { t = LUNDI + 30, m = { B = true }, boss = 1 }
	Tic(); Tic()
	assert(#bulles == 1 and bulles[1].titre:find("atteint"), #bulles .. " bulle(s)")
	assert(ns.ObjectifSemaine().atteint)
end)

Etape("semaine suivante : quatre demandes honorées, comptées dans le vrai fil ; et la série", function()
	Vider(bulles)
	maintenant = maintenant + 7 * 86400
	for i = 1, 4 do ns.NoterActivite("D", "Ronan-Forever", (1000 + i) .. ":Lena-Forever") end
	ns.NoterActivite("D", "Ronan-Forever", "1001:Lena-Forever") -- la même : ne compte pas deux fois
	local o = ns.ObjectifSemaine()
	assert(o.cible == 4 and o.n == 4, o.n .. " / " .. o.cible)
	Tic()
	assert(bulles[1].texte:find("2 semaines de suite"), "pas de série")
end)

Etape("troisième : niveaux et métiers ; ce qui est arrivé la semaine d'avant ne compte pas", function()
	maintenant = maintenant + 7 * 86400
	ns.NoterActivite("N", "Ronan-Forever", "12")
	ns.NoterActivite("M", "Lena-Forever", "Forge")
	ns.NoterActivite("P", "Lena-Forever", "75 Forge")
	local o = ns.ObjectifSemaine()
	assert(o.cible == 6 and o.n == 3, o.n .. " / " .. o.cible)
	assert(o.serie == 2, "la semaine en cours casse la série")
end)

Etape("quatrième : rares, une capture notée « première » ici et « de plus » là ne compte qu'une fois", function()
	maintenant = maintenant + 7 * 86400
	ns.NoterActivite("W", "Ronan-Forever", "99")
	ns.NoterActivite("R", "Ronan-Forever", "99")
	ns.NoterActivite("R", "Lena-Forever", "99")
	assert(ns.ObjectifSemaine().n == 2, "vu " .. ns.ObjectifSemaine().n)
	assert(ns.ObjectifSemaine().serie == 0, "la troisième semaine a raté : la série repart de zéro")
end)

Etape("une cible réglée dans GuildUp_Config.lua", function()
	ns.Config.objectifsSemaine.rares = 5
	assert(ns.ObjectifSemaine().cible == 5)
	ns.Config.objectifsSemaine = nil
	assert(ns.ObjectifSemaine().cible == 2, "sans réglage, la cible d'origine")
end)

Etape("l'Accueil montre l'objectif, sa barre et la part de chacun", function()
	ns.NomCourt = function(n) return n end
	ns.CouleurClasse = function() return 1, 1, 1 end
	ns.CouleurClasseTexte = function() return "|cffffffff" end
	ns.AjouterPage = nil
	local textes = {}
	local Vrai = ns.UI.Texte
	ns.UI.Texte = function(...) local t = Vrai(...); textes[#textes + 1] = t; return t end
	Charger("GuildUp_Interface.lua")
	ns.OuvrirInterface("accueil")
	local vu, compte
	for _, t in ipairs(textes) do
		local x = rawget(t, "__texte") or ""
		vu = vu or x:find("Capturer 2 rares", 1, true)
		compte = compte or x:find("2 / 2", 1, true)
	end
	assert(vu and compte, "l'objectif n'est pas sur l'Accueil")
	local clic
	for _, f in ipairs(cadres) do if rawget(f, "o") then clic = f end end
	clic.__scripts.OnEnter(clic)
end)

Etape("hors guilde : rien, et aucun message réseau de tout l'essai", function()
	IsInGuild = function() return false end
	assert(ns.ObjectifSemaine() == nil)
	Tic()
	for _, m in ipairs(envoyes) do assert(m:find("^Q~"), "message envoyé : " .. m) end
	ns.DiagSemaine(function() end)
end)

os.exit(client.Bilan() and 0 or 1)
