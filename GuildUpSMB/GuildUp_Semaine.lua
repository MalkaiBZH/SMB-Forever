-- GuildUpSMB : l'objectif de la semaine (carte de l'Accueil, /smb semaine). Un but commun à toute la guilde, le
-- même pour tout le monde, du lundi au dimanche (heure du serveur), avec une barre de progression.
--
-- Aucun message réseau : l'objectif se déduit du numéro de la semaine, et l'avancée se compte sur ce que chacun a
-- déjà, et que le rattrapage remet à jour à la connexion : le fil d'activité (ns.EntreesActivite, GuildUp_Journal.lua)
-- et les sorties en instance (ns.SortiesEntre, GuildUp_Instances.lua). Deux membres peuvent donc voir un compte un
-- peu différent tant que l'un n'a pas tout rattrapé.
--
-- Les objectifs tournent d'une semaine à l'autre, dans l'ordre de THEMES. Les cibles sont faites pour une guilde de
-- sept joueurs ; elles se changent dans GuildUp_Config.lua (ns.Config.objectifsSemaine), le même fichier pour tous.
--   instances     sorties en guilde (deux membres au moins) avec au moins un boss vaincu
--   demandes      demandes honorées (la même demande du même jour ne compte qu'une fois : règle du fil)
--   progression   niveaux gagnés, métiers appris et paliers de métier
--   rares         rares, rares élites et boss capturés pour le WoWdex
--   boss          boss vaincus en guilde, toutes sorties confondues
--
-- Bulle (catégorie « semaine ») quand l'objectif est atteint, une fois. Les semaines réussies sont gardées dans
-- GuildUpDB.semaines[guilde] = { [numéro de la semaine] = true } ; elles donnent la série (« 3 semaines de suite »).
-- Une semaine finie est encore recomptée pendant trois semaines : ce qui a été manqué peut arriver après coup.

local NOM_ADDON, ns = ...

local SEMAINE = 7 * 86400
local LUNDI = 4 * 86400          -- le 5 janvier 1970, premier lundi (le 1er était un jeudi)
local PREMIERE = 2972            -- semaine du 21 décembre 2026, celle de la 7.22.0 : rien ne compte avant
local RECOMPTE = 3               -- semaines passées encore recomptées
local VERIF = 60                 -- secondes entre deux regards

local Maintenant = ns.Maintenant
local NomJoueur = ns.NomJoueur

-- compte(debut, fin) rend le total et la part de chacun : { [clé] = nombre }
local function CompterFil(genres)
	return function(debut, fin)
		local n, parts, vus = 0, {}, {}
		for _, e in ipairs(ns.EntreesActivite and ns.EntreesActivite(debut, fin) or {}) do
			-- (une capture peut être notée « première » par un membre et « de plus » par un autre)
			local k = (e.g == "W" or e.g == "R") and (e.q .. "|" .. e.v) or nil
			if genres[e.g] and not (k and vus[k]) then
				if k then vus[k] = true end
				n = n + 1
				parts[e.q] = (parts[e.q] or 0) + 1
			end
		end
		return n, parts
	end
end
local function CompterSorties(parBoss)
	return function(debut, fin)
		local n, parts = 0, {}
		for _, s in ipairs(ns.SortiesEntre and ns.SortiesEntre(debut, fin) or {}) do
			local v = parBoss and s.boss or 1
			n = n + v
			for cle in pairs(s.m) do parts[cle] = (parts[cle] or 0) + v end
		end
		return n, parts
	end
end

local THEMES = {
	{ id = "instances", cible = 3, page = "instances", icone = "Interface\\Icons\\INV_Misc_Key_03",
		texte = "Faire %d sorties en instance à deux membres ou plus, avec au moins un boss vaincu", compter = CompterSorties(false) },
	{ id = "demandes", cible = 4, page = "demandes", icone = "Interface\\Icons\\INV_Misc_Gift_01",
		texte = "Honorer %d demandes de la guilde", compter = CompterFil({ D = true }) },
	{ id = "progression", cible = 6, page = "activite", icone = "Interface\\Icons\\Spell_Holy_BlessingOfStrength",
		texte = "Gagner à nous tous %d niveaux, métiers ou paliers de métier", compter = CompterFil({ N = true, M = true, P = true }) },
	{ id = "rares", cible = 2, page = "wowdex", icone = "Interface\\Icons\\Ability_Hunter_BeastTaming",
		texte = "Capturer %d rares ou boss pour le WoWdex", compter = CompterFil({ W = true, R = true }) },
	{ id = "boss", cible = 12, page = "instances", icone = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
		texte = "Vaincre %d boss en instance, en guilde", compter = CompterSorties(true) },
}

local function Numero(t) return math.floor((t - LUNDI) / SEMAINE) end
local function Debut(semaine) return LUNDI + semaine * SEMAINE end

local function Theme(semaine)
	local th = THEMES[(semaine - PREMIERE) % #THEMES + 1]
	local cibles = ns.Config and ns.Config.objectifsSemaine
	local cible = type(cibles) == "table" and tonumber(cibles[th.id]) or th.cible
	return th, math.max(1, math.floor(cible))
end

local function Coffre()
	local db = ns.DB and ns.DB()
	local guilde = IsInGuild() and GetGuildInfo and GetGuildInfo("player")
	if not db or not guilde then return nil end
	if type(db.semaines) ~= "table" then db.semaines = {} end
	if type(db.semaines[guilde]) ~= "table" then db.semaines[guilde] = {} end
	return db.semaines[guilde]
end

-- semaines réussies d'affilée ; celle en cours compte si elle l'est déjà, et ne casse rien sinon
local function Serie(c, semaine)
	local n = c[semaine] and 1 or 0
	local s = semaine - 1
	while c[s] do n, s = n + 1, s - 1 end
	return n
end

-- L'objectif en cours, pour l'Accueil : { texte, icone, page, n, cible, atteint, reste = secondes, serie,
-- parts = { { cle, n }, … } du plus grand au plus petit }, ou nil hors guilde
ns.ObjectifSemaine = function()
	local c = Coffre()
	if not c then return nil end
	local maintenant = Maintenant()
	local semaine = math.max(PREMIERE, Numero(maintenant))
	local th, cible = Theme(semaine)
	local n, parts = th.compter(Debut(semaine), Debut(semaine + 1))
	local liste = {}
	for cle, k in pairs(parts) do liste[#liste + 1] = { cle = cle, n = k } end
	table.sort(liste, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.cle < b.cle end)
	return { texte = th.texte:format(cible), icone = th.icone, page = th.page, n = n, cible = cible,
		atteint = n >= cible or c[semaine] == true, reste = Debut(semaine + 1) - maintenant,
		serie = Serie(c, semaine), parts = liste }
end

-- « encore 5 jours », « encore 7 h »
ns.ResteSemaine = function(secondes)
	local h = math.max(1, math.ceil((secondes or 0) / 3600))
	if h > 48 then return ("encore %d jours"):format(math.floor(h / 24)) end
	return ("encore %d h"):format(h)
end

local function Verifier()
	local c = Coffre()
	if not c then return end
	local semaine = Numero(Maintenant())
	for s = math.max(PREMIERE, semaine - RECOMPTE), semaine do
		if not c[s] then
			local th, cible = Theme(s)
			if th.compter(Debut(s), Debut(s + 1)) >= cible then
				c[s] = true
				if s == semaine and ns.Notifier then
					local serie = Serie(c, s)
					ns.Notifier("semaine", "Objectif de la semaine atteint !", th.texte:format(cible) .. " : c'est fait. Bravo à tous !"
						.. (serie > 1 and (" %d semaines de suite."):format(serie) or ""), "LEVEL_UP",
						function() if ns.OuvrirInterface then ns.OuvrirInterface("accueil") end end)
				end
				if ns.MajInterface then ns.MajInterface() end
			end
		end
	end
end

-- /smb semaine : l'objectif dans la discussion, et l'Accueil
ns.MontrerSemaine = function()
	local Message = (ns.Coeur and ns.Coeur.Message) or print
	local o = ns.ObjectifSemaine()
	if not o then Message("objectif de la semaine : il faut être dans une guilde.") return end
	local parts = {}
	for i = 1, math.min(5, #o.parts) do parts[i] = NomJoueur(o.parts[i].cle) .. " " .. o.parts[i].n end
	Message(("objectif de la semaine : %s. %d sur %d%s, %s.%s"):format(o.texte, o.n, o.cible, o.atteint and " (atteint)" or "",
		ns.ResteSemaine(o.reste), #parts > 0 and (" " .. table.concat(parts, ", ") .. ".") or ""))
	if ns.OuvrirInterface then ns.OuvrirInterface("accueil") end
end

ns.DiagSemaine = function(L)
	local o = ns.ObjectifSemaine()
	local semaine = Numero(Maintenant())
	L(("semaine : n° %d (%s), %s"):format(semaine, Theme(math.max(PREMIERE, semaine)).id,
		o and ("%d sur %d, série %d"):format(o.n, o.cible, o.serie) or "hors guilde"))
end

-- (le fil et les sorties se rattrapent dans la minute qui suit la connexion : on regarde après)
local ev = CreateFrame("Frame")
local premiere = true
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
	if not premiere then return end
	premiere = false
	C_Timer.After(90, function()
		pcall(Verifier)
		if C_Timer.NewTicker then C_Timer.NewTicker(VERIF, function() pcall(Verifier) end) end
	end)
end)
