-- GuildUpSMB : historique des instances faites en guilde, avec leur butin (section « Instances » du menu,
-- /smb instances ; préfixe "GuildUpIns"). C'était un onglet de la page Activité jusqu'en 7.17.1 : la vue a
-- gardé sa forme, un cadre qui remplit la place qu'on lui donne, et CreerPage lui ajoute le titre et la ligne
-- de sous-titre que la page Activité dessinait pour elle, avec la même géométrie (marge de 16, tête de 60).
--
-- Une sortie de guilde : je suis dans un donjon ou un raid (GetInstanceInfo : « party » ou « raid ») et au moins
-- un autre membre de la guilde est dans mon groupe (deux membres au moins, moi compris). Elle commence quand
-- c'est vrai pour la première fois et dure tant que ça le reste (regardé toutes les VERIF secondes et à chaque
-- changement de groupe ou de zone). Revenir dans la même instance moins de REPRISE secondes après en être sorti
-- (une mort, une réparation) continue la même sortie ; entrer dans une instance où un coéquipier de la guilde a
-- déjà commencé une sortie, aussi.
-- Chaque participant qui a l'addon note la sortie de son côté : l'instance, le début et la fin, les membres de la
-- guilde du groupe, les boss vaincus avec leur heure (ENCOUNTER_END réussi, BOSS_KILL) et le butin des membres de
-- la sortie lu dans
-- le chat (CHAT_MSG_LOOT, « X reçoit le butin : [objet] »), de qualité QUALITE_MIN (verte) ou mieux. Le butin des
-- joueurs hors guilde n'est pas gardé.
-- Chacun envoie son propre butin, et celui des membres qui n'ont pas l'addon (ns.VersionMembre : pas annoncé
-- pendant la session). Plusieurs participants voient le même objet tomber : il n'est gardé qu'une fois (même
-- membre, même objet, même nombre, à ECART_BUTIN secondes près). Deux sorties reçues de la même instance qui se
-- chevauchent dans le temps (à REPRISE près) sont la même : la seconde devient un alias de la première.
--
-- Gardé dans GuildUpDB.instances[guilde] = { s = { [id] = sortie }, alias = { [id reçu] = id gardé } }, commun aux
-- personnages du compte ; sortie = { id, i = numéro de l'instance, n = nom, d = début, f = fin, m = { [clé] = true },
-- b = { [boss] = heure }, l = { { q = clé, o = objet, n = nombre, t = heure, k = qualité }, … },
-- vu = dernière fois que j'ai ouvert la page, j = { [id] = true } les sorties déjà écrites au fil }. Au plus
-- MAX_SORTIES sorties, oubliées OUBLI secondes après leur fin. La qualité k n'est jamais envoyée : chacun la lit
-- dans le jeu (ns.InfoObjet) et la garde. Elle sert au tableau « Butin par membre » de l'onglet (objets verts,
-- bleus et épiques de chaque personnage sur toutes les sorties gardées ; ns.ButinParMembre).
--
-- Réseau (canal GUILD, préfixe "GuildUpIns" ; nombres en base 36, id = « début-instance ») :
--   S~id~instance~début~fin~nom          une sortie (redite toutes les RAPPEL secondes tant qu'elle dure, et à la fin)
--   M~id~clé,clé,…                       ses membres de la guilde (en morceaux, ajoutés à ceux qu'on connaît)
--   B~id~boss:secondes,…               ses boss vaincus, et quand (secondes depuis le début de la sortie).
--                                      Un « boss » sans « :secondes » est accepté : c'est le format d'avant
--                                      la 7.19.0, gardé pour les membres qui n'ont pas encore mis à jour.
--   L~id~clé~objet:nombre:secondes,…     le butin d'un membre (secondes depuis le début de la sortie)
--   Q~depuis                             « renvoyez-moi les sorties » (une minute après la connexion) ; le relais
--                                        (ns.EstLeRelais) renvoie celles qui ont fini après « depuis »,
--                                        **les MAX_RELAIS plus anciennes** du créneau, chacune en entier
--                                        (S, M, B, L). Les plus anciennes, et pas les plus récentes : celui
--                                        qui demande repart de la fin de la sortie la plus récente qu'il
--                                        connaît, donc envoyer les récentes d'abord ferait sauter son
--                                        « depuis » par-dessus les autres, perdues pour toujours. En
--                                        remontant le temps pas à pas, chaque connexion comble la suite.
--
-- Une sortie finie depuis plus de REPRISE secondes et vieille de moins de FIL_RECENT est écrite une fois au fil
-- d'activité (ns.NoterActivite, genre « I ») : au bout de ce délai tout le monde a reçu les mêmes membres, boss et
-- butin, donc chacun calcule la même ligne et le fil n'en garde qu'une. Les sorties plus vieilles (celles qu'un
-- nouveau venu reçoit d'un coup) sont marquées comme déjà écrites sans rien écrire, pour ne pas inonder le fil.
-- Pas de souvenir : GuildUp_Souvenirs.lua ne pose les siens qu'à la position du joueur et hors instance.

local NOM_ADDON, ns = ...

local PREFIXE = "GuildUpIns"
local OUBLI = 60 * 86400          -- une sortie est oubliée 60 jours après sa fin
local MAX_SORTIES = 100
local MAX_RELAIS = 25             -- sorties renvoyées à un membre qui se connecte (les plus anciennes du créneau)
local REPRISE = 15 * 60           -- ressortir puis revenir moins de 15 min après : la même sortie
local ECART_BUTIN = 20            -- le même objet vu par deux membres à 20 s près : le même butin
local QUALITE_MIN = 2             -- verte et mieux
local VERIF = 5                   -- secondes entre deux regards sur le groupe
local RAPPEL = 300                -- une sortie en cours redit son heure de fin toutes les 5 min
local RATTRAPAGE = 14 * 86400     -- on ne redemande jamais plus loin
local FIL_RECENT = 3600           -- au-delà, une sortie finie n'est plus écrite au fil d'activité

local Normaliser = ns.Normaliser
local NomJoueur = ns.NomJoueur -- (affichage : « Pseudo (Prénom) »)
local MaCle = ns.MaCle
local Maintenant = ns.Maintenant
local Base36 = ns.Base36
local Secrete = ns.Secrete or function() return false end

local enCours           -- id de ma sortie en cours (nil hors sortie)
local dernierRappel = 0
local pret = false      -- vrai une fois ma propre demande partie (je peux alors servir de relais)
local vue               -- l'onglet, créé à la première ouverture

--------------------------------------------------------------------------------
-- Les sorties gardées
--------------------------------------------------------------------------------

-- les sorties de ma guilde (nil hors guilde ou avant le chargement des réglages)
local function Coffre()
	local db = ns.DB and ns.DB()
	local guilde = IsInGuild() and GetGuildInfo and GetGuildInfo("player")
	if not db or not guilde then return nil end
	if type(db.instances) ~= "table" then db.instances = {} end
	local c = db.instances[guilde]
	if type(c) ~= "table" then c = {}; db.instances[guilde] = c end
	if type(c.s) ~= "table" then c.s = {} end
	if type(c.alias) ~= "table" then c.alias = {} end
	if type(c.j) ~= "table" then c.j = {} end
	return c
end

local function Trouver(c, id)
	if not id then return nil end
	local s = c.s[id]
	if s then return s end
	local a = c.alias[id]
	return a and c.s[a]
end

-- Oublie les sorties trop vieilles, et les plus anciennes au-delà de MAX_SORTIES
local function Oublier(c)
	local limite = Maintenant() - OUBLI
	local liste = {}
	for id, s in pairs(c.s) do
		if type(s) ~= "table" or (tonumber(s.f) or 0) < limite then
			c.s[id] = nil
		else
			liste[#liste + 1] = s
		end
	end
	if #liste > MAX_SORTIES then
		table.sort(liste, function(a, b) return a.f > b.f end)
		for k = MAX_SORTIES + 1, #liste do c.s[liste[k].id] = nil end
	end
	for id, vers in pairs(c.alias) do
		if not c.s[vers] then c.alias[id] = nil end
	end
	for id in pairs(c.j) do
		if not c.s[id] then c.j[id] = nil end
	end
end

-- Une sortie reçue (ou la mienne) : celle qu'on connaît déjà sous cet id, sinon une sortie de la même instance
-- qui la chevauche dans le temps (l'id reçu en devient l'alias), sinon une nouvelle
local function Accueillir(c, id, i, nom, d, f)
	local s = Trouver(c, id)
	if not s then
		for _, x in pairs(c.s) do
			if x.i == i and d <= x.f + REPRISE and x.d <= f + REPRISE then s = x; break end
		end
		if s then
			c.alias[id] = s.id
		else
			s = { id = id, i = i, n = nom, d = d, f = f, m = {}, b = {}, l = {} }
			c.s[id] = s
			Oublier(c)
		end
	end
	if d < s.d then s.d = d end
	if f > s.f then s.f = f end
	if (not s.n or s.n == "") and nom and nom ~= "" then s.n = nom end
	return s
end

-- Ajoute un objet au butin de la sortie ; faux s'il y était déjà (vu par un autre membre)
local function AjouterButin(s, q, o, n, t)
	for _, e in ipairs(s.l) do
		if e.q == q and e.o == o and e.n == n and math.abs(e.t - t) <= ECART_BUTIN then return false end
	end
	s.l[#s.l + 1] = { q = q, o = o, n = n, t = t }
	return true
end

local function Liste(ensemble)
	local l = {}
	for k in pairs(ensemble or {}) do l[#l + 1] = k end
	table.sort(l)
	return l
end

-- Les boss dans l'ordre où ils sont tombés (s.b[nom] = heure ; 0 pour ceux reçus au format d'avant la 7.19.0,
-- qui restent donc en tête, faute de mieux). Rend { { nom, t }, … }.
local function BossEnOrdre(s)
	local l = {}
	for nom, quand in pairs(s.b or {}) do
		l[#l + 1] = { nom = nom, t = tonumber(quand) or 0 }
	end
	table.sort(l, function(a, b)
		if a.t ~= b.t then return a.t < b.t end
		return a.nom < b.nom
	end)
	return l
end

-- Le dernier boss tombé avant cette heure (pour rattacher un objet à un boss) ; nil si aucun
local function BossAvant(s, quand)
	local trouve
	for _, x in ipairs(BossEnOrdre(s)) do
		if x.t > 0 and x.t <= quand then trouve = x.nom else break end
	end
	return trouve
end

local function MajVue()
	if vue and vue:IsVisible() and vue.Maj then vue.Maj() end
end

--------------------------------------------------------------------------------
-- Réseau
--------------------------------------------------------------------------------

local function Envoyer(msg)
	if ns.EnvoyerAddon then ns.EnvoyerAddon(PREFIXE, msg, "GUILD") end
end

-- un nom (instance, boss) sans les séparateurs du protocole
local function Propre(t)
	return (tostring(t or ""):gsub("[~|,:]", ""))
end

local function EnvoyerEnMorceaux(debut, mots, taille)
	if #mots == 0 then return end
	local morceaux = ns.Morceaux and ns.Morceaux(mots, taille) or { table.concat(mots, ",") }
	for _, m in ipairs(morceaux) do
		if m ~= "" then Envoyer(debut .. m) end
	end
end

local function EnvoyerSortie(s)
	Envoyer(("S~%s~%s~%s~%s~%s"):format(s.id, Base36(s.i), Base36(s.d), Base36(s.f), Propre(s.n)))
end

local function EnvoyerMembres(s)
	EnvoyerEnMorceaux("M~" .. s.id .. "~", Liste(s.m), 200)
end

local function EnvoyerBoss(s)
	local mots = {}
	for _, x in ipairs(BossEnOrdre(s)) do
		mots[#mots + 1] = Propre(x.nom) .. ":" .. Base36(math.max(0, math.floor(x.t - s.d)))
	end
	EnvoyerEnMorceaux("B~" .. s.id .. "~", mots, 200)
end

-- le butin d'un membre : entrees = { { o, n, t }, … }
local function EnvoyerButin(s, q, entrees)
	local mots = {}
	for _, e in ipairs(entrees) do
		mots[#mots + 1] = ("%s:%s:%s"):format(Base36(e.o), Base36(e.n), Base36(math.max(0, e.t - s.d)))
	end
	EnvoyerEnMorceaux("L~" .. s.id .. "~" .. q .. "~", mots, 180)
end

-- une sortie en entier, pour le relais
local function EnvoyerTout(s)
	EnvoyerSortie(s)
	EnvoyerMembres(s)
	EnvoyerBoss(s)
	local parMembre = {}
	for _, e in ipairs(s.l) do
		parMembre[e.q] = parMembre[e.q] or {}
		table.insert(parMembre[e.q], e)
	end
	for _, q in ipairs(Liste(parMembre)) do EnvoyerButin(s, q, parMembre[q]) end
end

local function Recevoir(prefixe, msg, canal, expediteur)
	if prefixe ~= PREFIXE or canal ~= "GUILD" or not msg or not expediteur then return end
	local qui = Normaliser(expediteur)
	if not qui then return end
	local moi = MaCle()
	local solo = ns.TestSolo and ns.TestSolo()
	if qui == moi and not solo then return end -- mes propres envois, déjà rangés
	local c = Coffre()
	if not c then return end
	local genre = msg:sub(1, 1)
	if genre == "Q" then
		local depuis = tonumber(msg:match("^Q~(%w+)$") or "", 36)
		if not depuis or not pret or not (ns.EstLeRelais and ns.EstLeRelais(qui)) then return end
		local liste = {}
		for _, s in pairs(c.s) do
			if type(s) == "table" and s.f > depuis then liste[#liste + 1] = s end
		end
		-- les plus anciennes d'abord : « depuis » n'avance alors que d'un paquet, et la connexion suivante
		-- réclame la suite. En envoyant les plus récentes, tout ce qui est entre les deux était perdu.
		table.sort(liste, function(a, b) return a.f < b.f end)
		for k = 1, math.min(#liste, MAX_RELAIS) do EnvoyerTout(liste[k]) end
		return
	elseif genre == "S" then
		local id, i, d, f, nom = msg:match("^S~([%w%-]+)~(%w+)~(%w+)~(%w+)~(.*)$")
		i, d, f = tonumber(i or "", 36), tonumber(d or "", 36), tonumber(f or "", 36)
		if not (id and i and d and f) or f < d or f < Maintenant() - OUBLI then return end
		Accueillir(c, id, i, nom, d, f)
	elseif genre == "M" then
		local id, liste = msg:match("^M~([%w%-]+)~(.+)$")
		local s = Trouver(c, id)
		if not s then return end
		for cle in liste:gmatch("[^,]+") do s.m[cle] = true end
	elseif genre == "B" then
		local id, liste = msg:match("^B~([%w%-]+)~(.+)$")
		local s = Trouver(c, id)
		if not s then return end
		local debut = tonumber((id:match("^(%w+)%-")) or "", 36) or s.d
		for bout in liste:gmatch("[^,]+") do
			local nom, quand = bout:match("^(.-):(%w+)$")
			if nom and nom ~= "" then
				quand = debut + (tonumber(quand, 36) or 0)
			else
				nom, quand = bout, 0 -- format d'avant la 7.19.0 : on ne sait pas quand
			end
			local avant = tonumber(s.b[nom])
			-- la première heure connue gagne (0 = inconnue, qu'une vraie heure remplace)
			if s.b[nom] == nil or (avant or 0) == 0 then s.b[nom] = quand end
		end
	elseif genre == "L" then
		local id, q, liste = msg:match("^L~([%w%-]+)~([^~]+)~(.+)$")
		local s = Trouver(c, id)
		if not s then return end
		-- (le début de la sortie de l'expéditeur : celui de l'id, pas forcément celui qu'on a gardé)
		local debut = tonumber((id:match("^(%w+)%-")) or "", 36) or s.d
		for o, n, t in liste:gmatch("(%w+):(%w+):(%w+)") do
			o, n, t = tonumber(o, 36), tonumber(n, 36), tonumber(t, 36)
			if o and n and t then AjouterButin(s, q, o, n, debut + t) end
		end
	else
		return
	end
	MajVue()
end

--------------------------------------------------------------------------------
-- Ce que je vois : l'instance, mon groupe, les boss, le butin
--------------------------------------------------------------------------------

-- numéro et nom de l'instance où je suis, si c'est un donjon ou un raid ; nil sinon
local function InstanceActuelle()
	if not GetInstanceInfo then return nil end
	local ok, nom, genre, _, _, _, _, _, id = pcall(GetInstanceInfo)
	if not ok or Secrete(genre) or (genre ~= "party" and genre ~= "raid") then return nil end
	if Secrete(id) then return nil end
	id = tonumber(id)
	if not id then return nil end
	if Secrete(nom) then nom = nil end
	return id, nom
end

-- les unités de mon groupe, moi compris
local function UnitesDuGroupe()
	local unites = { "player" }
	local raid = IsInRaid and IsInRaid()
	local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
	for i = 1, n do
		local u = (raid and "raid" or "party") .. i
		if UnitExists(u) then unites[#unites + 1] = u end
	end
	return unites
end

local function CleDe(u)
	if u == "player" then return MaCle() end
	if not ns.NomComplet then return nil end
	local ok, cle = pcall(ns.NomComplet, u)
	if not ok or not cle or Secrete(cle) then return nil end
	return cle
end

-- les membres de la guilde de mon groupe (clés), moi compris
local function MembresDuGroupe()
	local EstDeMaGuilde = ns.Coeur and ns.Coeur.EstDeMaGuilde
	local moi = MaCle()
	local liste, vus = {}, {}
	for _, u in ipairs(UnitesDuGroupe()) do
		local cle = CleDe(u)
		if cle and not vus[cle] then
			local ok, membre = true, (u == "player")
			if not membre and EstDeMaGuilde then ok, membre = pcall(EstDeMaGuilde, u) end
			if ok and membre then
				vus[cle] = true
				liste[#liste + 1] = cle
			end
		end
	end
	if moi and not vus[moi] then liste[#liste + 1] = moi end
	return liste
end

-- la clé du joueur de mon groupe qui porte ce nom (« Miko », « Miko Banko » ou « Miko-Banko »)
local function CleDuNom(nom)
	if not nom or nom == "" then return nil end
	local norme = Normaliser(nom)
	for _, u in ipairs(UnitesDuGroupe()) do
		local cle = CleDe(u)
		local court = UnitName(u)
		if cle and (cle == norme or nom == court or nom == cle) then return cle end
	end
	return nil
end

-- Un membre qui a l'addon (il s'est annoncé pendant la session) envoie son butin lui-même
local function AAddon(cle)
	if cle == MaCle() then return true end
	if not ns.VersionMembre then return false end
	local _, _, session = ns.VersionMembre(cle)
	return session == true
end

local function Verifier()
	local c = Coffre()
	if not c then return end
	local i, nom = InstanceActuelle()
	local membres = i and MembresDuGroupe() or {}
	local maintenant = Maintenant()
	local s = enCours and Trouver(c, enCours)
	if not i or #membres < 2 or (s and s.i ~= i) then
		if s then
			if maintenant > s.f then s.f = maintenant end
			EnvoyerSortie(s)
		end
		if enCours then enCours = nil; MajVue() end
		if not i or #membres < 2 then return end
		s = nil
	end
	local neuve = false
	if not s then
		-- une sortie de cette instance encore fraîche, avec un de mes coéquipiers : la mienne d'avant une mort, ou
		-- celle d'un membre entré avant moi
		for _, x in pairs(c.s) do
			if type(x) == "table" and x.i == i and maintenant - x.f <= REPRISE and (not s or x.f > s.f) then
				for _, cle in ipairs(membres) do
					if x.m[cle] then s = x; break end
				end
			end
		end
		if not s then
			-- (une nouvelle, sans la fondre dans une sortie qui n'a aucun de mes coéquipiers : un autre groupe de la
			-- guilde dans la même instance)
			local id = Base36(maintenant) .. "-" .. Base36(i)
			s = { id = id, i = i, n = nom, d = maintenant, f = maintenant, m = {}, b = {}, l = {} }
			c.s[id] = s
			Oublier(c)
		end
		enCours = s.id
		neuve = true
		dernierRappel = maintenant
	end
	if maintenant > s.f then s.f = maintenant end
	if (not s.n or s.n == "") and nom then s.n = nom end
	local ajout = false
	for _, cle in ipairs(membres) do
		if not s.m[cle] then s.m[cle] = true; ajout = true end
	end
	if neuve then
		EnvoyerSortie(s)
		EnvoyerMembres(s)
	elseif ajout then
		EnvoyerMembres(s)
	end
	if not neuve and maintenant - dernierRappel >= RAPPEL then
		dernierRappel = maintenant
		EnvoyerSortie(s)
	end
	if neuve or ajout then MajVue() end
end

local function BossVaincu(nom)
	if not nom or Secrete(nom) or nom == "" then return end
	local c = Coffre()
	local s = c and enCours and Trouver(c, enCours)
	if not s or (tonumber(s.b[nom]) or 0) > 0 then return end
	s.b[nom] = Maintenant()
	EnvoyerBoss(s)
	MajVue()
end

-- « %s reçoit le butin : %s. » → motif Lua qui capture les « %s » et les « %d »
local function Motif(format)
	if type(format) ~= "string" or format == "" then return nil end
	local m = format:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
	m = m:gsub("%%%%%d%%%$s", "(.+)"):gsub("%%%%s", "(.+)")
	m = m:gsub("%%%%%d%%%$d", "(%%d+)"):gsub("%%%%d", "(%%d+)")
	return "^" .. m .. "$"
end

-- les phrases du butin, les plus longues d'abord (« …x2. » avant « … ») ; le texte français du jeu à défaut des
-- globales
local MOTIFS
local function Motifs()
	if MOTIFS then return MOTIFS end
	MOTIFS = {}
	local function Ajouter(format, defaut, moi, multiple)
		local m = Motif(format or defaut)
		if m then MOTIFS[#MOTIFS + 1] = { m = m, moi = moi, multiple = multiple } end
	end
	Ajouter(LOOT_ITEM_SELF_MULTIPLE, "Vous recevez le butin : %sx%d.", true, true)
	Ajouter(LOOT_ITEM_MULTIPLE, "%s reçoit le butin : %sx%d.", false, true)
	Ajouter(LOOT_ITEM_SELF, "Vous recevez le butin : %s.", true, false)
	Ajouter(LOOT_ITEM, "%s reçoit le butin : %s.", false, false)
	return MOTIFS
end

-- couleur du lien → qualité, quand le jeu ne connaît pas encore l'objet
local QUALITE_COULEUR = { ff9d9d9d = 0, ffffffff = 1, ff1eff00 = 2, ff0070dd = 3, ffa335ee = 4, ffff8000 = 5, ffe6cc80 = 6 }

local function Qualite(objet, lien)
	-- (pas « ns.InfoObjet and ns.InfoObjet(objet) » : le « and » ne garderait que le nom)
	if ns.InfoObjet then
		local _, _, q = ns.InfoObjet(objet)
		if q then return q end
	end
	local couleur = lien:match("|c(%x%x%x%x%x%x%x%x)")
	return couleur and QUALITE_COULEUR[couleur:lower()]
end

local function Butin(texte)
	if not texte or Secrete(texte) then return end
	local c = Coffre()
	local s = c and enCours and Trouver(c, enCours)
	if not s then return end
	for _, motif in ipairs(Motifs()) do
		local a, b, n
		if motif.moi then
			a, n = texte:match(motif.m)
		else
			a, b, n = texte:match(motif.m)
		end
		if a then
			local nom, lien
			if motif.moi then
				lien = a
			else
				nom, lien = a, b
			end
			if not motif.multiple then n = 1 end
			local cle = motif.moi and MaCle() or CleDuNom(nom)
			local objet = lien and tonumber(lien:match("item:(%d+)"))
			n = tonumber(n) or 1
			if not (cle and objet and s.m[cle]) then return end
			local q = Qualite(objet, lien)
			if q and q < QUALITE_MIN then return end
			local t = Maintenant()
			if AjouterButin(s, cle, objet, n, t) then
				s.l[#s.l].k = q
				-- mon butin, et celui des membres sans l'addon : personne d'autre ne l'enverrait
				if not AAddon(cle) or cle == MaCle() then EnvoyerButin(s, cle, { { o = objet, n = n, t = t } }) end
				MajVue()
			end
			return
		end
	end
end

--------------------------------------------------------------------------------
-- L'onglet « Instances » de la page Activité
--------------------------------------------------------------------------------

local MARGE_PAGE, HAUT_TETE = 16, 60 -- (la géométrie de page du reste de l'addon)
local MARGE_LISTE, LARGEUR_LISTE, HAUT_SORTIE, HAUT_OBJET = 12, 320, 52, 32
local HAUT_COMPTEURS, HAUT_COMPTEUR, LARGEUR_COLONNE = 230, 22, 52
-- les colonnes du butin par membre, aux couleurs de qualité du jeu
local QUALITES = {
	{ cle = "vert", nom = "Verts", couleur = "|cff1eff00" },
	{ cle = "bleu", nom = "Bleus", couleur = "|cff0070dd" },
	{ cle = "epique", nom = "Épiques", couleur = "|cffa335ee" },
}

local function Duree(secondes)
	local m = math.max(1, math.floor((secondes or 0) / 60))
	if m < 60 then return m .. " min" end
	return ("%d h %02d"):format(math.floor(m / 60), m % 60)
end

local function NomInstance(s)
	return (s.n and s.n ~= "") and s.n or ("Instance n° " .. tostring(s.i))
end

local function Nombre(n, un, plusieurs)
	return n .. " " .. (n > 1 and plusieurs or un)
end

-- qualité d'un objet du butin, gardée dans l'entrée (champ k, local, jamais envoyé) dès que le jeu la connaît
local function QualiteButin(e)
	if e.k then return e.k end
	local q
	if ns.InfoObjet then q = select(3, ns.InfoObjet(e.o)) end
	if q then
		e.k = q
	elseif ns.Precharger then
		ns.Precharger(e.o) -- (GET_ITEM_INFO_RECEIVED rafraîchira l'onglet)
	end
	return q
end

-- Butin par membre, sur toutes les sorties gardées : { [clé] = { vert, bleu, epique } } (un objet compte une fois,
-- quel que soit le nombre reçu ; légendaire et mieux comptent comme épiques)
local function ButinParMembre()
	local c = Coffre()
	local compte = {}
	for _, s in pairs(c and c.s or {}) do
		for _, e in ipairs(type(s) == "table" and s.l or {}) do
			local q = QualiteButin(e)
			local champ = (q == 2 and "vert") or (q == 3 and "bleu") or (q and q >= 4 and "epique") or nil
			if champ then
				compte[e.q] = compte[e.q] or { vert = 0, bleu = 0, epique = 0 }
				compte[e.q][champ] = compte[e.q][champ] + 1
			end
		end
	end
	return compte
end
ns.ButinParMembre = ButinParMembre -- (lu par outils/essais/instances.lua)

-- Le meilleur temps de la guilde sur une instance, parmi les sorties gardées. Une sortie sans aucun boss ne
-- compte pas : trois minutes pour aller chercher un corps feraient un record imbattable et absurde.
local function MeilleurTemps(i)
	local c = Coffre()
	local duree, quand
	for _, s in pairs(c and c.s or {}) do
		if type(s) == "table" and s.i == i and next(s.b or {}) then
			local d = (s.f or 0) - (s.d or 0)
			if d > 0 and (not duree or d < duree) then duree, quand = d, s.d end
		end
	end
	return duree, quand
end

-- Une sortie finie et calmée est écrite une fois au fil d'activité. La ligne est calculée à partir des données
-- rangées, les mêmes chez tout le monde au bout de REPRISE, et notée sous la clé du premier membre dans l'ordre
-- alphabétique : chacun écrit donc exactement la même, et le fil n'en garde qu'une (GuildUp_Journal.lua).
local function EcrireAuFil()
	local c = Coffre()
	if not c or not ns.NoterActivite then return end
	local maintenant = Maintenant()
	for id, s in pairs(c.s) do
		if type(s) == "table" and not c.j[id] and id ~= enCours and (s.f or 0) + REPRISE < maintenant then
			c.j[id] = true
			-- une sortie déjà vieille (celles qu'un nouveau venu reçoit d'un coup) : marquée, mais pas écrite
			if maintenant - s.f <= FIL_RECENT then
				local membres = Liste(s.m)
				local boss = 0
				for _ in pairs(s.b or {}) do boss = boss + 1 end
				if #membres >= 2 then
					ns.NoterActivite("I", membres[1], ("%d:%d:%d:%s"):format(#membres, boss,
						math.max(1, math.floor((s.f - s.d) / 60)), NomInstance(s)))
				end
			end
		end
	end
end

-- Pour la pastille du menu : les sorties finies depuis ma dernière visite de la page, où je n'étais pas (celles
-- que j'ai faites, je les connais déjà)
ns.NouveautesInstances = function()
	local c = Coffre()
	if not c then return 0 end
	local vu, moi, n = tonumber(c.vu) or 0, MaCle(), 0
	for _, s in pairs(c.s) do
		if type(s) == "table" and (s.f or 0) > vu and not (moi and s.m[moi]) then n = n + 1 end
	end
	return n
end

-- les sorties, de la plus récente à la plus ancienne
local function Sorties()
	local c = Coffre()
	local liste = {}
	if not c then return liste end
	Oublier(c)
	for _, s in pairs(c.s) do liste[#liste + 1] = s end
	table.sort(liste, function(a, b) return a.d > b.d end)
	return liste
end

local function CreerVue(zone)
	local UI = ns.UI
	local C = UI.C
	local f = CreateFrame("Frame", nil, zone)
	f:SetAllPoints()
	vue = f

	-- en bas à gauche, le butin de chaque membre : verts, bleus, épiques
	local compteurs = UI.Carte(f, "Butin par membre")
	compteurs:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	compteurs:SetSize(LARGEUR_LISTE, HAUT_COMPTEURS)
	compteurs.vide:SetText("Aucun objet vert ou mieux pour l'instant.")
	-- trois colonnes de chiffres, à droite d'une rangée
	local function Colonnes(r, modele)
		r.cols = {}
		for k = 1, 3 do
			local t = UI.Texte(r, modele, C.texte)
			t:SetWidth(LARGEUR_COLONNE)
			t:SetJustifyH("RIGHT")
			t:SetPoint("RIGHT", r, "RIGHT", -(3 - k) * LARGEUR_COLONNE, 0)
			r.cols[k] = t
		end
	end
	local entete = CreateFrame("Frame", nil, compteurs)
	entete:SetHeight(18)
	entete:SetPoint("TOPLEFT", compteurs, "TOPLEFT", 14, -36)
	entete:SetPoint("RIGHT", compteurs, "RIGHT", -22, 0)
	Colonnes(entete, "GameFontNormalSmall")
	for k, x in ipairs(QUALITES) do entete.cols[k]:SetText(x.couleur .. x.nom .. "|r") end
	entete.nom = UI.Texte(entete, "GameFontNormalSmall", C.gris)
	entete.nom:SetPoint("LEFT", entete, "LEFT", 0, 0)
	entete.nom:SetText("Membre")
	compteurs.liste = UI.Liste(compteurs)
	compteurs.liste:SetPoint("TOPLEFT", compteurs, "TOPLEFT", 14, -58)
	compteurs.liste:SetPoint("BOTTOMRIGHT", compteurs, "BOTTOMRIGHT", -8, 10)
	compteurs.lignes = {}
	local function LigneCompteur(i)
		local l = compteurs.lignes[i]
		if l then return l end
		l = CreateFrame("Frame", nil, compteurs.liste.contenu)
		l:SetHeight(HAUT_COMPTEUR)
		l:SetPoint("TOPLEFT", compteurs.liste.contenu, "TOPLEFT", 0, -(i - 1) * HAUT_COMPTEUR)
		l:SetPoint("RIGHT", compteurs.liste.contenu, "RIGHT", 0, 0)
		Colonnes(l, "GameFontHighlight")
		l.nom = UI.Texte(l, "GameFontHighlight", C.texte)
		l.nom:SetPoint("LEFT", l, "LEFT", 0, 0)
		l.nom:SetPoint("RIGHT", l.cols[1], "LEFT", -4, 0)
		l.nom:SetJustifyH("LEFT")
		compteurs.lignes[i] = l
		return l
	end
	local function MajCompteurs()
		local liste = {}
		for cle, n in pairs(ButinParMembre()) do liste[#liste + 1] = { cle = cle, n = n } end
		table.sort(liste, function(a, b)
			for _, x in ipairs({ "epique", "bleu", "vert" }) do
				if a.n[x] ~= b.n[x] then return a.n[x] > b.n[x] end
			end
			return a.cle < b.cle
		end)
		for i, x in ipairs(liste) do
			local l = LigneCompteur(i)
			l.nom:SetText(ns.NomMembreColore and ns.NomMembreColore(x.cle, x.cle) or NomJoueur(x.cle))
			for k, q in ipairs(QUALITES) do
				local n = x.n[q.cle]
				l.cols[k]:SetText(n > 0 and (q.couleur .. n .. "|r") or "|cff6b665c0|r")
			end
			l:Show()
		end
		for i = #liste + 1, #compteurs.lignes do compteurs.lignes[i]:Hide() end
		compteurs.vide:SetShown(#liste == 0)
		entete:SetShown(#liste > 0)
		compteurs.compte:SetText(#liste > 0 and tostring(#liste) or "")
		compteurs.liste:Hauteur(math.max(1, #liste * HAUT_COMPTEUR))
	end

	-- en haut à gauche, les sorties
	local gauche = UI.Carte(f, "Sorties en guilde")
	gauche:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	gauche:SetPoint("BOTTOMLEFT", compteurs, "TOPLEFT", 0, 12)
	gauche:SetWidth(LARGEUR_LISTE)
	gauche.vide:SetText("Aucune instance faite en guilde pour l'instant. Une sortie est notée dès que deux membres de la guilde sont dans le même groupe, dans un donjon ou un raid.")
	gauche.liste = UI.Liste(gauche)
	gauche.liste:SetPoint("TOPLEFT", gauche, "TOPLEFT", MARGE_LISTE, -38)
	gauche.liste:SetPoint("BOTTOMRIGHT", gauche, "BOTTOMRIGHT", -8, 10)
	gauche.rangees = {}
	local function Rangee(i)
		local r = gauche.rangees[i]
		if r then return r end
		r = UI.Rangee(gauche.liste.contenu, HAUT_SORTIE - 4)
		r:SetPoint("TOPLEFT", gauche.liste.contenu, "TOPLEFT", 0, -(i - 1) * HAUT_SORTIE)
		r:SetPoint("RIGHT", gauche.liste.contenu, "RIGHT", 0, 0)
		r.titre = UI.Texte(r, "GameFontNormal", C.texte)
		r.titre:SetPoint("TOPLEFT", r, "TOPLEFT", 12, -8)
		r.titre:SetPoint("RIGHT", r, "RIGHT", -10, 0)
		r.titre:SetJustifyH("LEFT")
		r.sous = UI.Texte(r, "GameFontHighlightSmall", C.gris)
		r.sous:SetPoint("TOPLEFT", r.titre, "BOTTOMLEFT", 0, -4)
		r.sous:SetPoint("RIGHT", r, "RIGHT", -10, 0)
		r.sous:SetJustifyH("LEFT")
		r:SetScript("OnClick", function(self)
			f.choisie = self.id
			f.Maj()
		end)
		gauche.rangees[i] = r
		return r
	end

	-- à droite, la sortie choisie
	local droite = UI.Carte(f, "")
	droite:SetPoint("TOPLEFT", gauche, "TOPRIGHT", 12, 0)
	droite:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	droite.vide:SetText("Choisis une sortie à gauche pour voir qui était là et ce qui est tombé.")
	droite.sous = UI.Texte(droite, "GameFontHighlightSmall", C.gris)
	droite.sous:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -34)
	droite.sous:SetPoint("RIGHT", droite, "RIGHT", -14, 0)
	droite.sous:SetJustifyH("LEFT")
	droite.membres = UI.Texte(droite, "GameFontHighlight", C.texte)
	droite.membres:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -56)
	droite.membres:SetPoint("RIGHT", droite, "RIGHT", -14, 0)
	droite.membres:SetJustifyH("LEFT")
	droite.membres:SetWordWrap(true)
	droite.boss = UI.Texte(droite, "GameFontHighlight", C.texte)
	droite.boss:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -94)
	droite.boss:SetPoint("RIGHT", droite, "RIGHT", -14, 0)
	droite.boss:SetJustifyH("LEFT")
	droite.boss:SetWordWrap(true)
	droite.titreButin = UI.Texte(droite, "GameFontNormal", C.ors)
	droite.titreButin:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -134)
	local filet = UI.Filet(droite)
	filet:SetPoint("TOPLEFT", droite.titreButin, "BOTTOMLEFT", 0, -6)
	filet:SetPoint("RIGHT", droite, "RIGHT", -14, 0)
	droite.aucunButin = UI.Texte(droite, "GameFontHighlightSmall", C.gris)
	droite.aucunButin:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -166)
	droite.aucunButin:SetPoint("RIGHT", droite, "RIGHT", -14, 0)
	droite.aucunButin:SetJustifyH("LEFT")
	droite.aucunButin:SetWordWrap(true)
	droite.aucunButin:SetText("Aucun objet vert ou mieux n'est tombé pour les membres de la guilde.")
	droite.liste = UI.Liste(droite)
	droite.liste:SetPoint("TOPLEFT", droite, "TOPLEFT", 14, -162)
	droite.liste:SetPoint("BOTTOMRIGHT", droite, "BOTTOMRIGHT", -8, 10)
	droite.objets = {}
	local function Objet(i)
		local l = droite.objets[i]
		if l then return l end
		l = CreateFrame("Frame", nil, droite.liste.contenu)
		l:SetHeight(HAUT_OBJET - 2)
		l:SetPoint("TOPLEFT", droite.liste.contenu, "TOPLEFT", 0, -(i - 1) * HAUT_OBJET)
		l:SetPoint("RIGHT", droite.liste.contenu, "RIGHT", 0, 0)
		if ns.IconeObjet then
			l.icone = ns.IconeObjet(l, 26, "Button")
		else
			l.icone = CreateFrame("Button", nil, l)
			l.icone:SetSize(26, 26)
			l.icone.image = l.icone:CreateTexture(nil, "ARTWORK")
			l.icone.image:SetAllPoints()
			l.icone.Poser = function(self, icone) self.image:SetTexture(icone) end
		end
		l.icone:SetPoint("LEFT", l, "LEFT", 0, 0)
		if ns.InfobulleObjet then ns.InfobulleObjet(l.icone) end
		l.qui = UI.Texte(l, "GameFontHighlightSmall", C.gris)
		l.qui:SetPoint("RIGHT", l, "RIGHT", -6, 0)
		l.qui:SetJustifyH("RIGHT")
		l.nom = UI.Texte(l, "GameFontHighlight", C.texte)
		l.nom:SetPoint("LEFT", l.icone, "RIGHT", 8, 0)
		l.nom:SetPoint("RIGHT", l.qui, "LEFT", -8, 0)
		l.nom:SetJustifyH("LEFT")
		droite.objets[i] = l
		return l
	end

	f.Maj = function()
		local sorties = Sorties()
		MajCompteurs()
		-- la liste de gauche
		local choisie
		for k, s in ipairs(sorties) do
			local r = Rangee(k)
			r.id = s.id
			local membres = #Liste(s.m)
			r.titre:SetText(NomInstance(s) .. ((s.id == enCours) and "  |cff6fd08c(en cours)|r" or ""))
			r.sous:SetText(("Il y a %s · %s · %s · %s"):format(ns.Depuis and ns.Depuis(s.d) or "?", Duree(s.f - s.d),
				Nombre(membres, "membre", "membres"), Nombre(#s.l, "objet", "objets")))
			r:Fort(s.id == f.choisie)
			r:Show()
			if s.id == f.choisie then choisie = s end
		end
		for k = #sorties + 1, #gauche.rangees do gauche.rangees[k]:Hide() end
		gauche.vide:SetShown(#sorties == 0)
		gauche.compte:SetText(#sorties > 0 and tostring(#sorties) or "")
		gauche.liste:Hauteur(math.max(1, #sorties * HAUT_SORTIE))
		if not choisie and sorties[1] then
			choisie = sorties[1]
			f.choisie = choisie.id
			if gauche.rangees[1] then gauche.rangees[1]:Fort(true) end
		end

		-- le détail à droite
		local montrer = choisie ~= nil
		for _, x in ipairs({ droite.sous, droite.membres, droite.boss, droite.titreButin, droite.liste }) do
			x:SetShown(montrer)
		end
		droite.vide:SetShown(not montrer)
		if not montrer then
			droite.titre:SetText("")
			droite.compte:SetText("")
			droite.aucunButin:Hide()
			return
		end
		local s = choisie
		droite.titre:SetText(NomInstance(s))
		droite.compte:SetText(s.id == enCours and "en cours" or "")
		local jour = date and date("%d/%m à %H:%M", s.d) or ""
		local texte = ("Le %s · %s"):format(jour, Duree(s.f - s.d))
		local record, quandRecord = MeilleurTemps(s.i)
		if record and next(s.b or {}) and (s.f - s.d) <= record then
			texte = texte .. " · |cfff1cf6bmeilleur temps de la guilde|r"
		elseif record then
			texte = texte .. ((" · record de la guilde : %s"):format(Duree(record)))
			if quandRecord and date then texte = texte .. date(" (le %d/%m)", quandRecord) end
		end
		droite.sous:SetText(texte)
		local noms = {}
		for _, cle in ipairs(Liste(s.m)) do
			noms[#noms + 1] = ns.NomMembreColore and ns.NomMembreColore(cle, cle) or NomJoueur(cle)
		end
		droite.membres:SetText("Avec : " .. (#noms > 0 and table.concat(noms, ", ") or "?"))
		local boss = {}
		for _, x in ipairs(BossEnOrdre(s)) do boss[#boss + 1] = x.nom end
		droite.boss:SetText(#boss > 0 and ("Boss vaincus : |cfff1cf6b" .. table.concat(boss, ", ") .. "|r")
			or "Aucun boss vaincu noté.")
		droite.titreButin:SetText(("Butin (%d)"):format(#s.l))
		-- le butin, dans l'ordre où il est tombé
		local butin = {}
		for _, e in ipairs(s.l) do butin[#butin + 1] = e end
		table.sort(butin, function(a, b) return a.t < b.t end)
		for k, e in ipairs(butin) do
			local l = Objet(k)
			local nom, _, qualite, icone = nil, nil, nil, nil
			if ns.InfoObjet then nom, _, qualite, icone = ns.InfoObjet(e.o) end
			if not nom then
				if ns.NomObjetListe then nom, qualite = ns.NomObjetListe(e.o) end
				if ns.Precharger then ns.Precharger(e.o) end
			end
			l.icone.objet = e.o
			l.icone:Poser(icone, qualite)
			local texte = nom and (e.n > 1 and ("%s x%d"):format(nom, e.n) or nom) or nil
			if ns.EcrireNomObjet then
				ns.EcrireNomObjet(l.nom, texte, qualite)
			else
				l.nom:SetText(texte or "chargement…")
			end
			local pour = ns.NomMembreColore and ns.NomMembreColore(e.q, e.q) or NomJoueur(e.q)
			local tombeApres = BossAvant(s, e.t)
			l.qui:SetText(tombeApres and (pour .. " |cff6b665c· " .. tombeApres .. "|r") or pour)
			l:Show()
		end
		for k = #butin + 1, #droite.objets do droite.objets[k]:Hide() end
		droite.aucunButin:SetShown(#butin == 0)
		droite.liste:Hauteur(math.max(1, #butin * HAUT_OBJET))
		local c = Coffre()
		if c then c.vu = Maintenant() end -- la page est sous les yeux : plus rien de nouveau à signaler
	end
	f.Ouvrir = function() f.Maj() end
	f.Sous = function()
		return "Les donjons et raids faits à deux membres de la guilde ou plus, gardés 60 jours"
	end
	return f
end

-- La page du menu : le titre, le sous-titre, et la vue dessous, dans la place qu'elle avait comme onglet
local function CreerPage(parent)
	local UI = ns.UI
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	local titre = UI.Texte(p, "GameFontNormalLarge", UI.C.ors)
	titre:SetPoint("TOPLEFT", p, "TOPLEFT", MARGE_PAGE, -16)
	titre:SetText("Instances de la guilde")
	local sous = UI.Texte(p, "GameFontHighlightSmall", UI.C.gris)
	sous:SetPoint("TOPLEFT", titre, "BOTTOMLEFT", 0, -4)
	local zone = CreateFrame("Frame", nil, p)
	zone:SetPoint("TOPLEFT", p, "TOPLEFT", MARGE_PAGE, -HAUT_TETE)
	zone:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -MARGE_PAGE, MARGE_PAGE)
	local f = CreerVue(zone)
	sous:SetText(f.Sous and f.Sous() or "")
	p.Maj = f.Maj
	p.Ouvrir = f.Ouvrir
	return p
end

if ns.AjouterPage then ns.AjouterPage("instances", CreerPage) end

-- Pour /smb diag : ma sortie en cours et ce qu'on garde
ns.DiagInstances = function(L)
	local c = Coffre()
	local n = 0
	if c then for _ in pairs(c.s) do n = n + 1 end end
	local i, nom = InstanceActuelle()
	L(("instances : %d sortie(s) gardée(s), %d nouveauté(s) ; ici %s, %d membre(s) de la guilde dans le groupe ;"
		.. " sortie en cours %s")
		:format(n, ns.NouveautesInstances(), i and (tostring(nom or "?") .. " (" .. i .. ")")
			or "hors donjon et raid",
			i and #MembresDuGroupe() or 0, tostring(enCours or "aucune")))
end

--------------------------------------------------------------------------------
-- Évènements
--------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
for _, nom in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "CHAT_MSG_LOOT",
	"ENCOUNTER_END", "BOSS_KILL", "GET_ITEM_INFO_RECEIVED" }) do
	pcall(ev.RegisterEvent, ev, nom)
end

local premiere = true
ev:SetScript("OnEvent", function(_, evenement, a1, a2, a3, a4, a5)
	if evenement == "CHAT_MSG_LOOT" then
		pcall(Butin, a1)
	elseif evenement == "ENCOUNTER_END" then
		if not Secrete(a5) and (a5 == 1 or a5 == true) then pcall(BossVaincu, a2) end
	elseif evenement == "BOSS_KILL" then
		pcall(BossVaincu, a2)
	elseif evenement == "GET_ITEM_INFO_RECEIVED" then
		MajVue()
	else
		pcall(Verifier)
		if evenement == "PLAYER_ENTERING_WORLD" and premiere then
			premiere = false
			-- (la guilde n'est pas connue tout de suite) : une minute après, je demande ce que j'ai manqué
			C_Timer.After(60, function()
				local c = Coffre()
				if c then
					local depuis = Maintenant() - RATTRAPAGE
					for _, s in pairs(c.s) do
						if type(s) == "table" and s.f > depuis then depuis = s.f end
					end
					Envoyer("Q~" .. Base36(depuis))
				end
				pret = true
			end)
		end
	end
end)

local tic = 0
ev:SetScript("OnUpdate", function(_, ecoule)
	tic = tic + (ecoule or 0)
	if tic < VERIF then return end
	tic = 0
	pcall(EcrireAuFil)
	pcall(Verifier)
end)

if ns.Ecouter then ns.Ecouter(PREFIXE, Recevoir) end
