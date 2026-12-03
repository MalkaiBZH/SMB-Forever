-- GuildUpSMB : habillages (l'apparence du kit d'interface ns.UI) et interface publique pour les autres addons.
--
-- Un habillage est une palette (les couleurs de UI.C, celles des rôles), les textures des cadres (UI.CADRE) et,
-- pour un autre addon, des retouches élément par élément. Le joueur le choisit dans la page Options, onglet
-- Apparence (GuildUpDB.habillage), ou avec /smb habillage ; il peut aussi changer la couleur d'accent
-- (GuildUpDB.accent = { r, v, b }) et l'opacité du fond de la fenêtre (GuildUpDB.opaciteFenetre).
-- Appliquer() écrit la palette dans UI.C sans changer les tables (tous les modules gardent leurs références),
-- puis UI.Reappliquer() recolore ce que le kit a déjà créé. Ce qu'un module a coloré lui-même garde l'ancienne
-- couleur jusqu'à sa prochaine mise à jour ou au rechargement de l'interface : la page Options le dit et
-- propose de recharger.
--
-- Interface publique : la table globale GuildUpSMB (la seule que l'addon expose).
--   GuildUpSMB.AjouterHabillage(id, definition)  ajoute un habillage à la liste (voir le README, « Habillages »)
--       definition = { nom, auteur, couleurs = { fond = { r, v, b, a }, ors = { r, v, b }, … }, roles = { tank =
--       { plein = { r, v, b }, clair = { r, v, b } }, … }, cadre = { fond, bord, epaisseur, marge, mosaique },
--       elements = { Bouton = function(bouton, …) end, Carte = …, Fenetre = …, Bulle = …, Medaillon = … },
--       appliquer = function(UI, couleurs) end }
--       renvoie true, ou nil et la raison du refus.
--   GuildUpSMB.Habillages()            liste { id, nom, auteur, integre }
--   GuildUpSMB.Habillage()             identifiant de l'habillage en vigueur
--   GuildUpSMB.ChoisirHabillage(id)    le choisit pour le joueur (true si connu)
--   GuildUpSMB.Couleurs()              copie de la palette en vigueur
--   GuildUpSMB.SurHabillage(fonction)  fonction(id, couleurs) après chaque application
--   GuildUpSMB.SurElement(genre, fonction)  fonction(élément, …) à chaque élément créé par le kit, quel que soit
--       l'habillage ; genre = nom du constructeur du kit (« Bouton », « Carte », « Rangee », « Onglets »…) ou
--       « Fenetre », « Bulle », « Medaillon », « Infobulle »
--   GuildUpSMB.Reappliquer()           recolore tout (après avoir modifié GuildUpSMB.UI.C soi-même)
--   GuildUpSMB.UI                      le kit lui-même ; GuildUpSMB.Version() ; GuildUpSMB.API = 1
-- Les fonctions données par un autre addon sont appelées sous pcall : son erreur ne casse pas l'addon, elle
-- est remise au gestionnaire d'erreurs du jeu. Aucun message réseau.

local NOM_ADDON, ns = ...

local UI = ns.UI
local C = UI.C
local BLANC = "Interface\\Buttons\\WHITE8X8"

local function DB() return ns.DB and ns.DB() end

--------------------------------------------------------------------------------
-- Palettes
--------------------------------------------------------------------------------

-- la palette d'origine (celle de GuildUp_Style.lua), jamais modifiée
local ORIGINE = {}
for k, v in pairs(C) do ORIGINE[k] = { v[1], v[2], v[3], v[4] } end
local ROLES_ORIGINE = {}
for role, r in pairs(UI.ROLES) do
	ROLES_ORIGINE[role] = { plein = { r.plein[1], r.plein[2], r.plein[3] }, clair = { r.clair[1], r.clair[2], r.clair[3] } }
end

local function Borne(v, min, max) return math.max(min, math.min(max, v)) end
local function Fois(c, k) return { Borne(c[1] * k, 0, 1), Borne(c[2] * k, 0, 1), Borne(c[3] * k, 0, 1), 1 } end
local function Melange(a, b, part)
	return { a[1] + (b[1] - a[1]) * part, a[2] + (b[2] - a[2]) * part, a[3] + (b[3] - a[3]) * part, 1 }
end

-- Bordures marquées : entre le contour discret et l'accent (les proportions sont celles de la palette d'origine)
local function Bordures(p)
	p.bordMoyen = Melange(p.bord, p.orFonce, 0.28)
	p.bordFort = Melange(p.bord, p.orFonce, 0.42)
end

-- Une palette entière à partir d'un fond sombre et d'un accent : les surfaces sont le fond plus ou moins
-- éclairé, dans les proportions de la palette d'origine
local function Palette(base, ors, orFonce, texte, gris)
	local p = {
		fond = { base[1], base[2], base[3], 0.98 },
		bandeau = Fois(base, 0.70), menu = Fois(base, 0.76), carte = Fois(base, 1.51), champ = Fois(base, 0.65),
		bord = Fois(base, 2.15), actif = Melange(Fois(base, 2.2), orFonce, 0.06),
		ors = ors, orFonce = orFonce, texte = texte, gris = gris,
	}
	Bordures(p)
	return p
end

local habillages = {} -- [id] = { id, nom, auteur, integre, couleurs, roles, cadre, elements, appliquer }
local ordre = {}      -- identifiants, dans l'ordre de la liste
local function Integre(id, nom, couleurs)
	habillages[id] = { id = id, nom = nom, integre = true, couleurs = couleurs }
	ordre[#ordre + 1] = id
end
Integre("smb", "SMB (brun et or)", {})
Integre("nuit", "Nuit (bleu)", Palette({ 0.050, 0.062, 0.085 }, { 0.60, 0.79, 1.00 }, { 0.32, 0.58, 0.93 }, { 0.87, 0.90, 0.94 }, { 0.52, 0.58, 0.66 }))
Integre("foret", "Forêt (vert)", Palette({ 0.052, 0.072, 0.056 }, { 0.66, 0.90, 0.58 }, { 0.38, 0.70, 0.38 }, { 0.88, 0.92, 0.86 }, { 0.54, 0.62, 0.52 }))
Integre("braise", "Braise (rouge)", Palette({ 0.085, 0.056, 0.052 }, { 1.00, 0.66, 0.54 }, { 0.87, 0.38, 0.27 }, { 0.93, 0.88, 0.85 }, { 0.64, 0.54, 0.50 }))
Integre("arcane", "Arcane (violet)", Palette({ 0.068, 0.055, 0.088 }, { 0.82, 0.70, 1.00 }, { 0.62, 0.44, 0.93 }, { 0.90, 0.88, 0.94 }, { 0.58, 0.54, 0.66 }))
Integre("ardoise", "Ardoise (gris)", Palette({ 0.066, 0.068, 0.072 }, { 0.90, 0.91, 0.93 }, { 0.62, 0.65, 0.71 }, { 0.90, 0.90, 0.90 }, { 0.56, 0.57, 0.60 }))

--------------------------------------------------------------------------------
-- Application
--------------------------------------------------------------------------------

local actif = "smb"
local surHabillage = {} -- fonctions des autres addons, appelées après chaque application
local surElement = {}   -- [genre] = { fonction, … }

-- Appel d'une fonction venue d'un autre addon : son erreur ne doit pas casser celui-ci
local function Proteger(fonction, ...)
	local ok, err = pcall(fonction, ...)
	if ok then return end
	local signaler = geterrorhandler and geterrorhandler()
	if signaler then signaler(err) else print("SMB Forever, habillage : " .. tostring(err)) end
end

local function Couleur(v) return { v[1], v[2], v[3], v[4] } end

local function CopiePalette()
	local t = {}
	for k, v in pairs(C) do t[k] = Couleur(v) end
	return t
end

-- habillage choisi par le joueur s'il est connu (un habillage d'un addon désactivé : celui d'origine)
local function Choisi()
	local db = DB()
	local id = db and db.habillage
	return (id and habillages[id]) or habillages.smb
end

local cadreActuel -- définition des textures de cadre en vigueur (nil : celles d'origine)

local function Appliquer()
	local db = DB()
	local h = Choisi()
	-- 1. la palette : celle d'origine, puis l'habillage, puis mes réglages (accent, opacité du fond)
	local p = {}
	for k, v in pairs(ORIGINE) do
		local n = h.couleurs and h.couleurs[k]
		p[k] = Couleur(n or v)
	end
	local accent = db and db.accent
	if type(accent) == "table" and tonumber(accent[1]) and tonumber(accent[2]) and tonumber(accent[3]) then
		p.orFonce = { Borne(accent[1], 0, 1), Borne(accent[2], 0, 1), Borne(accent[3], 0, 1) }
		p.ors = Melange(p.orFonce, { 1, 1, 1 }, 0.38)
		Bordures(p)
	end
	local opacite = db and tonumber(db.opaciteFenetre) -- (absente : celle de l'habillage)
	if opacite then p.fond[4] = Borne(opacite, 0.4, 1) end
	-- (sur place : les modules ont gardé ces tables ; une couleur à trois nombres reste à trois nombres)
	for k, v in pairs(p) do
		local c = C[k]
		c[1], c[2], c[3] = v[1], v[2], v[3]
		if ORIGINE[k][4] ~= nil then c[4] = v[4] or ORIGINE[k][4] end
	end
	-- 2. les couleurs des rôles
	for role, o in pairs(ROLES_ORIGINE) do
		local n = h.roles and h.roles[role]
		for _, cle in ipairs({ "plein", "clair" }) do
			local v = (n and n[cle]) or o[cle]
			local c = UI.ROLES[role][cle]
			c[1], c[2], c[3] = v[1], v[2], v[3]
		end
	end
	-- 3. les textures des cadres (une autre table quand elles changent : le kit repose alors les cadres)
	if h.cadre ~= cadreActuel then
		cadreActuel = h.cadre
		local d = h.cadre or {}
		local cadre = { bgFile = d.fond or BLANC, edgeFile = d.bord or BLANC, edgeSize = d.epaisseur or 1 }
		if d.marge then cadre.insets = { left = d.marge, right = d.marge, top = d.marge, bottom = d.marge } end
		if d.mosaique then cadre.tile, cadre.tileSize = true, d.mosaique end
		UI.CADRE = cadre
	end
	actif = h.id
	UI.Reappliquer()
	-- 4. l'habillage et les autres addons, puis ce qui est affiché
	if h.appliquer then Proteger(h.appliquer, UI, CopiePalette()) end
	for _, fonction in ipairs(surHabillage) do Proteger(fonction, h.id, CopiePalette()) end
	if ns.MajInterface then ns.MajInterface() end
end
ns.AppliquerHabillage = Appliquer

-- Liste pour la page Options : { id, nom, auteur, integre }
local function Liste()
	local t = {}
	for _, id in ipairs(ordre) do
		local h = habillages[id]
		t[#t + 1] = { id = id, nom = h.nom, auteur = h.auteur, integre = h.integre or false }
	end
	return t
end
ns.Habillages = Liste
ns.HabillageActif = function() return actif end

local function Choisir(id)
	local db = DB()
	if not (db and id and habillages[id]) then return false end
	db.habillage = id
	Appliquer()
	if ns.MajOptions then ns.MajOptions() end
	return true
end
ns.ChoisirHabillage = Choisir

--------------------------------------------------------------------------------
-- Éléments du kit : chaque création est signalée (habillage en vigueur, puis autres addons)
--------------------------------------------------------------------------------

local function Emettre(genre, element, ...)
	local h = habillages[actif]
	local fonction = h and h.elements and h.elements[genre]
	if fonction then Proteger(fonction, element, ...) end
	local l = surElement[genre]
	if l then
		for i = 1, #l do Proteger(l[i], element, ...) end
	end
end
UI.Emettre = Emettre -- (fenêtre, bulle, médaillon, infobulle : signalés par leur module)

-- Ce fichier est chargé juste après le kit : les modules suivants reprennent donc ces constructeurs-ci
local ELEMENTS = { "Cadre", "Bouton", "BoutonAlerte", "Fermer", "Pastille", "Carte", "Rangee", "Portrait", "Places",
	"Onglets", "Puces", "Liste", "Champ", "Case", "Choix", "Curseur" }
local GENRES = { Fenetre = true, Bulle = true, Medaillon = true, Infobulle = true }
for _, nom in ipairs(ELEMENTS) do
	GENRES[nom] = true
	local creer = UI[nom]
	UI[nom] = function(...)
		local element = creer(...)
		Emettre(nom, element, ...)
		return element
	end
end

--------------------------------------------------------------------------------
-- Interface publique
--------------------------------------------------------------------------------

-- une couleur donnée par un autre addon : trois ou quatre nombres entre 0 et 1
local function CouleurValide(v)
	if type(v) ~= "table" then return false end
	for i = 1, 3 do
		if type(v[i]) ~= "number" or v[i] < 0 or v[i] > 1 then return false end
	end
	return v[4] == nil or (type(v[4]) == "number" and v[4] >= 0 and v[4] <= 1)
end

-- Vérifie et recopie une définition (l'autre addon peut ensuite modifier sa table sans effet ici)
local function Recopier(id, d)
	if type(id) ~= "string" or not id:find("^[%w_%-]+$") or #id > 40 then
		return nil, "identifiant : des lettres sans accent, des chiffres, « _ » ou « - » (40 au plus)"
	end
	if habillages[id] and habillages[id].integre then return nil, "identifiant réservé : " .. id end
	if type(d) ~= "table" then return nil, "définition : une table attendue" end
	local h = { id = id, nom = (type(d.nom) == "string" and d.nom ~= "") and d.nom or id,
		auteur = type(d.auteur) == "string" and d.auteur or nil, couleurs = {}, roles = {} }
	if d.couleurs ~= nil then
		if type(d.couleurs) ~= "table" then return nil, "couleurs : une table attendue" end
		for cle, v in pairs(d.couleurs) do
			if ORIGINE[cle] then -- (une couleur inconnue de cette version est ignorée)
				if not CouleurValide(v) then return nil, "couleur « " .. tostring(cle) .. " » : { r, v, b } entre 0 et 1" end
				h.couleurs[cle] = Couleur(v)
			end
		end
	end
	if d.roles ~= nil then
		if type(d.roles) ~= "table" then return nil, "roles : une table attendue" end
		for role, r in pairs(d.roles) do
			if ROLES_ORIGINE[role] then
				if type(r) ~= "table" then return nil, "rôle « " .. tostring(role) .. " » : une table attendue" end
				h.roles[role] = {}
				for _, cle in ipairs({ "plein", "clair" }) do
					if r[cle] ~= nil then
						if not CouleurValide(r[cle]) then return nil, "rôle « " .. role .. " », « " .. cle .. " » : { r, v, b } entre 0 et 1" end
						h.roles[role][cle] = Couleur(r[cle])
					end
				end
			end
		end
	end
	if d.cadre ~= nil then
		local c = d.cadre
		if type(c) ~= "table" then return nil, "cadre : une table attendue" end
		for _, cle in ipairs({ "fond", "bord" }) do
			if c[cle] ~= nil and type(c[cle]) ~= "string" then return nil, "cadre." .. cle .. " : un chemin de texture attendu" end
		end
		for _, cle in ipairs({ "epaisseur", "marge", "mosaique" }) do
			if c[cle] ~= nil and (type(c[cle]) ~= "number" or c[cle] < 0 or c[cle] > 64) then return nil, "cadre." .. cle .. " : un nombre de 0 à 64 attendu" end
		end
		h.cadre = { fond = c.fond, bord = c.bord, epaisseur = c.epaisseur, marge = c.marge, mosaique = c.mosaique }
	end
	if d.elements ~= nil then
		if type(d.elements) ~= "table" then return nil, "elements : une table attendue" end
		h.elements = {}
		for genre, fonction in pairs(d.elements) do
			if GENRES[genre] then
				if type(fonction) ~= "function" then return nil, "elements." .. tostring(genre) .. " : une fonction attendue" end
				h.elements[genre] = fonction
			end
		end
	end
	if d.appliquer ~= nil then
		if type(d.appliquer) ~= "function" then return nil, "appliquer : une fonction attendue" end
		h.appliquer = d.appliquer
	end
	return h
end

local API = { API = 1, UI = UI }

function API.AjouterHabillage(id, definition)
	local h, raison = Recopier(id, definition)
	if not h then return nil, raison end
	if not habillages[id] then ordre[#ordre + 1] = id end
	habillages[id] = h
	-- c'est celui que le joueur avait choisi (ou qu'il utilise déjà) : appliqué tout de suite
	local db = DB()
	if db and (db.habillage == id or actif == id) then Appliquer() end
	if ns.MajOptions then ns.MajOptions() end
	return true
end
function API.Habillages() return Liste() end
function API.Habillage() return actif end
function API.ChoisirHabillage(id) return Choisir(id) end
function API.Couleurs() return CopiePalette() end
function API.Reappliquer() UI.Reappliquer() end
function API.Version() return ns.Version end
function API.SurHabillage(fonction)
	if type(fonction) ~= "function" then return nil, "une fonction attendue" end
	surHabillage[#surHabillage + 1] = fonction
	return true
end
function API.SurElement(genre, fonction)
	if not GENRES[genre] then return nil, "genre inconnu : " .. tostring(genre) end
	if type(fonction) ~= "function" then return nil, "une fonction attendue" end
	surElement[genre] = surElement[genre] or {}
	table.insert(surElement[genre], fonction)
	return true
end

GuildUpSMB = API

-- Pour /smb diag
ns.DiagHabillage = function(L)
	local externes = {}
	for _, id in ipairs(ordre) do
		if not habillages[id].integre then externes[#externes + 1] = id end
	end
	local db = DB()
	L(("habillage : %s (choisi : %s), accent personnel %s, %d habillage(s) d'autres addons%s"):format(
		actif, tostring(db and db.habillage or "smb"), (db and type(db.accent) == "table") and "oui" or "non",
		#externes, #externes > 0 and (" : " .. table.concat(externes, ", ")) or ""))
end
