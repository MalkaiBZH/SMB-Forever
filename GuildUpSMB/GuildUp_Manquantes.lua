-- GuildUpSMB : les recettes que personne ne connaît dans la guilde (Registre des métiers, un métier ouvert, puce
-- « Manquantes » ; GuildUp_Metiers.lua les affiche). Aucun message réseau : la liste compare toutes les recettes du
-- métier (GuildUp_Craft.lua) à celles que les membres ont partagées en ouvrant leur fenêtre de métier.
--
-- Où l'apprendre : entraîneur, ou plan (GuildUp_Recettes.lua dit lesquelles ont un plan). Aucune donnée ne relie une
-- recette à l'objet qui l'apprend : on le retrouve par son nom, « Plans : Bottes barbares en fer » pour « Bottes
-- barbares en fer ». Les enchantements n'ont pas tout à fait le même nom (« Ench. de bottes (Agilité) » et « Formule :
-- Bottes enchantées (Agilité) ») : on compare alors leurs mots, sans « enchantement » ni les petits mots.
-- Une recette à plan dont le plan reste introuvable n'est pas listée, seulement comptée : le client de Forever
-- contient des centaines de recettes d'autres versions du jeu, que personne ne peut apprendre. De même pour une
-- recette sans plan dont l'objet n'existe pas dans la liste des objets.
-- Deux recettes du même nom (jeu d'origine et ajout) mènent au même plan : une seule ligne, connue si l'une l'est.
--
-- Niveau de métier : le client ne donne pas le vrai chiffre. On prend le plus petit entre le niveau où la recette
-- devient jaune et cinq fois le niveau d'objet du plan ; c'est le vrai niveau, ou un peu au-dessus.
-- Fournit ns.RecettesManquantes(metier, connues) -> { { code, plan = objet ou nil, seuil }, … }, nombre sans source.

local NOM_ADDON, ns = ...

local NIVEAU_MAX = 300
local AJOUTS = 100000 -- au-delà de ce numéro, un objet ne vient pas du jeu d'origine : il doit être dans la liste

local Simplifier = ns.Simplifier

-- mots d'un nom d'enchantement, triés, sans ceux qui changent entre le sort et la formule
local VIDES = { ench = true, enchant = true, enchantement = true, enchante = true, enchantee = true, enchantes = true,
	enchantees = true, d = true, de = true, du = true, des = true, la = true, le = true, l = true, ["a"] = true }
local function Mots(nom)
	local l = {}
	for mot in Simplifier(nom):gmatch("[%w\128-\255]+") do
		if not VIDES[mot] then l[#l + 1] = mot end
	end
	table.sort(l)
	return table.concat(l, " ")
end

local plans      -- [nom simplifié de ce qu'il apprend] = { objet, niveau }
local formules   -- [mots] = { objet, niveau }, pour les enchantements
local nomObjet   -- [objet] = nom simplifié
local function Preparer()
	if plans then return end
	plans, formules, nomObjet = {}, {}, {}
	for _, o in ipairs(ns.IndexObjets and ns.IndexObjets() or {}) do
		nomObjet[o[1]] = o[4]
		local appris = o[5] == 9 and o[3]:match("^[^:]+:%s*(.+)$") -- (classe 9 : recettes)
		if appris then
			local x = { o[1], o[6] }
			-- plusieurs plans du même nom : celui du jeu d'origine (le plus petit numéro)
			local k, m = Simplifier(appris), Mots(appris)
			if not plans[k] or x[1] < plans[k][1] then plans[k] = x end
			if not formules[m] or x[1] < formules[m][1] then formules[m] = x end
		end
	end
end

local function NomSort(id)
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, t = pcall(C_Spell.GetSpellInfo, id)
		if ok and type(t) == "table" then return t.name end
	end
	if GetSpellInfo then
		local ok, nom = pcall(GetSpellInfo, id)
		if ok then return nom end
	end
end

-- le catalogue d'un métier : une entrée par recette, gardé une fois fait (les données ne changent pas)
local catalogues = {}
local function Catalogue(metier)
	if catalogues[metier] then return catalogues[metier] end
	Preparer()
	local liste, vus, complet = {}, {}, true
	for _, r in ipairs(ns.RecettesDuMetier and ns.RecettesDuMetier(metier) or {}) do
		local code = r.objet > 0 and ("i" .. r.objet) or ("s" .. r.sort)
		local x = vus[code]
		if not x then
			x = { code = code, seuil = NIVEAU_MAX }
			vus[code] = x
			liste[#liste + 1] = x
			local aPlan = ns.RecetteDePlan and ns.RecetteDePlan(metier, code)
			local nom = nomObjet[r.objet]
			if aPlan then
				local p = nom and plans[nom]
				if not p and r.objet == 0 then
					local sort = NomSort(r.sort)
					if sort then p = plans[Simplifier(sort)] or formules[Mots(sort)] else complet = false end
				end
				if p then
					x.plan = p[1]
					if p[2] > 1 then x.seuil = math.min(x.seuil, p[2] * 5) end
				else
					x.sansSource = true
				end
			elseif r.objet > AJOUTS and not nom then
				x.sansSource = true
			end
		end
		if r.jaune > 0 then x.seuil = math.min(x.seuil, r.jaune) end
	end
	local parPlan, uniques = {}, {}
	for _, x in ipairs(liste) do
		local premier = x.plan and parPlan[x.plan]
		if premier then
			premier.aussi = premier.aussi or {}
			table.insert(premier.aussi, x.code)
		else
			if x.plan then parPlan[x.plan] = x end
			uniques[#uniques + 1] = x
		end
	end
	liste = uniques
	-- (un nom de sort pas encore connu du jeu : on refera le catalogue la prochaine fois)
	if complet then catalogues[metier] = liste end
	return liste
end

local function Connue(x, connues)
	if connues[x.code] then return true end
	for _, code in ipairs(x.aussi or {}) do if connues[code] then return true end end
	return false
end

ns.RecettesManquantes = function(metier, connues)
	local liste, sansSource = {}, 0
	for _, x in ipairs(Catalogue(metier)) do
		if not Connue(x, connues) then
			if x.sansSource then sansSource = sansSource + 1
			else liste[#liste + 1] = { code = x.code, plan = x.plan, seuil = x.seuil } end
		end
	end
	return liste, sansSource
end
