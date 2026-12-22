-- GuildUpSMB : essai du rattrapage à la connexion (GuildUp_Rattrapage.lua), avec les vrais modules.
-- Deux joueurs, chacun dans son faux client : le relais, qui a tout vu, et un membre qui revient. Leurs messages
-- passent de l'un à l'autre, et pendant ce temps un troisième membre fait des choses en direct. C'est ce direct qui
-- faisait perdre la suite jusqu'en 7.20.0 : l'essai exige que tout ce qui a été manqué arrive quand même.
-- Usage, depuis la racine du dépôt :  lua outils/essais/rattrapage.lua GuildUpSMB
local ICI = arg[0]:gsub("[^/\\]*$", "")
local RELAIS, ABSENT, DIRECT = "Relais-Forever", "Absent-Forever", "Direct-Forever"
local clients = {}

-- un joueur : son faux client, le module chargé, sa connexion faite ; C_Timer gardé en file (Attendre le vide)
local attente = {}
local function Joueur(cle, fichiers, db, prepare)
	local c = dofile(ICI .. "faux_client.lua")
	clients[#clients + 1] = c
	IsInGuild = function() return true end
	GetGuildInfo = function() return "SMB" end
	strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
	C_Timer = { After = function(_, fn) attente[#attente + 1] = fn end }
	c.ns.MaCle = function() return cle end
	for k, v in pairs(db) do c.db[k] = v end
	if prepare then prepare(c) end
	for _, f in ipairs(fichiers) do c.Charger(f) end
	return c
end
local function Vider()
	while #attente > 0 do table.remove(attente, 1)() end
end
local function Connexion(c)
	for _, f in ipairs(c.cadres) do
		if f.__scripts.OnEvent then f.__scripts.OnEvent(f, "PLAYER_ENTERING_WORLD") end
	end
	Vider()
end

-- fait circuler les messages jusqu'à ce que plus rien ne bouge ; rend le nombre de demandes « Q » de l'absent
local function Circuler(prefixe, relais, absent, direct)
	local vusR, vusA, demandes = 0, 0, 0
	repeat
		local bouge = false
		while vusA < #absent.envoyes do
			vusA, bouge = vusA + 1, true
			if absent.envoyes[vusA]:find("^Q~") then demandes = demandes + 1 end
			relais.Ecouteur()(prefixe, absent.envoyes[vusA], "GUILD", ABSENT)
			Vider()
		end
		if direct then direct(absent.Ecouteur(), absent.ns) end -- (en plein rattrapage)
		while vusR < #relais.envoyes do
			vusR, bouge = vusR + 1, true
			absent.Ecouteur()(prefixe, relais.envoyes[vusR], "GUILD", RELAIS)
			Vider()
		end
	until not bouge
	return demandes
end

-- Essaie un module : « total » choses manquées, une page de « page »
local function Module(m)
	local relais = Joueur(RELAIS, { m.fichier }, {}, m.prepare)
	local T = relais.ns.Maintenant()
	for k, v in pairs(m.remplir(T)) do relais.db[k] = v end
	Connexion(relais)
	for i = #relais.envoyes, 1, -1 do relais.envoyes[i] = nil end
	local absent = Joueur(ABSENT, { m.fichier }, {}, m.prepare)
	Connexion(absent)
	local demandes = Circuler(m.prefixe, relais, absent, m.direct)
	local n = m.compter(absent.db, T)
	assert(n == m.total, ("%d choses manquées récupérées sur %d, en %d demandes"):format(n, m.total, demandes))
	assert(demandes > 1, "tout est venu en une page : l'essai ne prouve rien")
	local curseur = m.curseur(absent.db)
	assert(curseur and curseur >= m.aJour(T), "le curseur n'est pas à jour : " .. tostring(curseur))
	-- connexion suivante : on repart du curseur, il n'y a plus rien d'ancien à renvoyer
	local avant = #relais.envoyes
	local garde = absent.db
	absent = Joueur(ABSENT, { m.fichier }, garde, m.prepare)
	Connexion(absent)
	Circuler(m.prefixe, relais, absent)
	assert(#relais.envoyes - avant <= 5, ("la connexion suivante fait tout renvoyer : %d messages")
		:format(#relais.envoyes - avant))
end

local temoin = dofile(ICI .. "faux_client.lua")
local Etape = temoin.Etape

Etape("la tranche part du plus ancien, et ne coupe jamais une même date en deux", function()
	local A = temoin.ns.ARenvoyer
	local l = {}
	for i = 1, 20 do l[i] = { t = i * 10 } end
	local function Vaut(p, d, ...) local a, b = A(...) assert(a == p and b == d, ("attendu %d..%d, vu %d..%d"):format(p, d, a, b)) end
	Vaut(1, 5, l, 0, 5)
	Vaut(20, 20, l, 190, 5)
	Vaut(1, 20, l, 0, 100)
	Vaut(0, -1, l, 200, 5)
	Vaut(0, -1, nil, 0, 5)
	Vaut(0, -1, l, 0, 0)
	l[6].t, l[7].t = 50, 50
	Vaut(1, 7, l, 0, 5)
end)

Etape("fil d'activité : 200 nouvelles manquées, pendant que la guilde vit", function()
	Module({ fichier = "GuildUp_Journal.lua", prefixe = "GuildUpJrn", total = 200,
		remplir = function(T)
			local e = {}
			for i = 1, 200 do e[i] = { t = T - (201 - i) * 600, g = "N", q = "Joueur" .. i .. "-Forever", v = "12" } end
			return { journal = { SMB = { e = e, vu = T } } }
		end,
		direct = function(_, ns) ns.NoterActivite("N", DIRECT, "20") end,
		compter = function(db, T)
			local n = 0
			for _, x in ipairs(db.journal.SMB.e) do if x.t < T then n = n + 1 end end
			return n
		end,
		curseur = function(db) return db.journal.SMB.curseur end, aJour = function(T) return T end })
end)

Etape("souvenirs : 150 manqués, pendant que la guilde vit", function()
	Module({ fichier = "GuildUp_Souvenirs.lua", prefixe = "GuildUpSvn", total = 150,
		remplir = function(T)
			local s = {}
			for i = 1, 150 do
				s[i] = { t = T - (151 - i) * 600, g = "N", q = "Joueur" .. i .. "-Forever", v = "10", c = 1, x = 0.5, y = 0.5 }
			end
			return { souvenirs = { SMB = s } }
		end,
		direct = function(Entendre, ns)
			Entendre("GuildUpSvn", ("S~%s~N~1~0.5~0.5~20"):format(ns.Base36(ns.Maintenant())), "GUILD", DIRECT)
		end,
		compter = function(db, T)
			local n = 0
			for _, x in ipairs(db.souvenirs.SMB) do if x.t < T then n = n + 1 end end
			return n
		end,
		curseur = function(db) return db.souvenirs.SMB.curseur end, aJour = function(T) return T end })
end)

Etape("instances : 45 sorties manquées, pendant que la guilde vit", function()
	Module({ fichier = "GuildUp_Instances.lua", prefixe = "GuildUpIns", total = 45,
		remplir = function(T)
			local s = {}
			for i = 1, 45 do
				local d = T - (46 - i) * 7200
				local id = temoin.ns.Base36(d) .. "-" .. temoin.ns.Base36(36)
				s[id] = { id = id, i = 36, n = "Les Mortemines", d = d, f = d + 1800, l = {},
					m = { [RELAIS] = true, [DIRECT] = true }, b = { ["Edwin VanCleef"] = d + 1500 } }
			end
			return { instances = { SMB = { s = s } } }
		end,
		direct = function(Entendre, ns)
			local t = ns.Maintenant()
			Entendre("GuildUpIns", ("S~%s-1a~1a~%s~%s~Autre"):format(ns.Base36(t - 60), ns.Base36(t - 60), ns.Base36(t)),
				"GUILD", DIRECT)
		end,
		compter = function(db)
			local n = 0
			for _, s in pairs(db.instances.SMB.s) do if s.i == 36 and next(s.b) and next(s.m) then n = n + 1 end end
			return n
		end,
		curseur = function(db) return db.instances.SMB.curseur end, aJour = function(T) return T end })
end)

Etape("WoWdex : 900 découvertes manquées, pendant que la guilde vit", function()
	local EPOQUE = 1704067200
	local function Jour(t) return math.floor((t - EPOQUE) / 86400) end
	Module({ fichier = "GuildUp_Wowdex.lua", prefixe = "GuildUpDex", total = 900,
		remplir = function(T)
			local d = {}
			for i = 1, 900 do d[100000 + i] = { c = "Joueur" .. (i % 9) .. "-Forever", j = Jour(T) - 1 - math.floor((900 - i) / 30) } end
			return { wowdexGuilde = { SMB = { d = d } } }
		end,
		direct = function(Entendre, ns) Entendre("GuildUpDex", "N~" .. ns.Base36(5), "GUILD", DIRECT) end,
		compter = function(db)
			local n = 0
			for id in pairs(db.wowdexGuilde.SMB.d) do if id > 100000 then n = n + 1 end end
			return n
		end,
		curseur = function(db) return db.wowdexGuilde.SMB.curseur end, aJour = Jour })
end)

Etape("deux relais répondent : une seule suite est demandée, et rien ne recule", function()
	local envoyes, coffre = {}, {}
	attente = {}
	C_Timer = { After = function(_, fn) attente[#attente + 1] = fn end }
	local r = temoin.ns.Rattrapage({ envoyer = function(m) envoyes[#envoyes + 1] = m end, coffre = function() return coffre end })
	local B = temoin.ns.Base36
	r.Demander()
	r.Recevoir("Miko-Forever~" .. B(500) .. "~1")
	r.Recevoir("Miko-Forever~" .. B(500) .. "~1")
	r.Recevoir("Miko-Forever~" .. B(400) .. "~1")
	r.Recevoir("Autre-Forever~" .. B(900) .. "~0")
	r.Recevoir("n'importe quoi")
	Vider()
	assert(#envoyes == 2 and envoyes[2] == "Q~" .. B(500), table.concat(envoyes, " "))
	assert(coffre.curseur == 500, "curseur : " .. tostring(coffre.curseur))
end)

local bon = temoin.Bilan()
for _, c in ipairs(clients) do bon = c.Bilan() and bon end
os.exit(bon and 0 or 1)
