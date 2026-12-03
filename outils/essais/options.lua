-- GuildUpSMB : essai de la page Options et de ce qu'elle règle, dans le faux client (outils/essais/faux_client.lua).
-- Charge le cœur, les outils, le kit d'interface, les habillages, le médaillon, les options, la carte, les
-- repères et les souvenirs, puis déroule : habillages (ceux de l'addon, celui d'un autre addon, refus d'une
-- définition fausse, couleur d'accent, retour à l'origine), repères (conditions d'affichage, apparence, aperçu),
-- souvenirs (genres, ancienneté), carte du monde, chaque onglet de la page (tout cliquer, tout survoler),
-- bulles, commandes /smb et réinitialisation.
-- Usage, depuis la racine du dépôt :  lua outils/essais/options.lua GuildUpSMB   (code de sortie 1 si un essai rate)
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, cadres, unites, db = client.ns, client.cadres, client.unites, client.db
local Factice, Charger, Etape = client.Factice, client.Charger, client.Etape

-- ce que le faux client n'a pas : mon personnage, les barres de nom (GuildUp_Plaques.lua n'est pas chargé),
-- les commandes, la carte du monde, les coordonnées du monde
unites.player = { id = 1, nom = "Miko-Forever" }
UnitClass = function() return "Guerrier", "WARRIOR" end
SlashCmdList = {}
GuildUpDB = db
local rafraichis = 0
ns.Plaques = { ToutRafraichir = function() rafraichis = rafraichis + 1 end, SurActivation = function() end,
	MajBarre = function() end, Bordures = function() return {} end, DeplacerAuras = function() end,
	PlacerIncantation = function() end, fondsPlaques = {}, misesEnPage = {}, modifiees = {} }
C_Timer.NewTicker = function() end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map.GetWorldPosFromMapPos = function(carte, v) return 0, CreateVector2D(v.x * 1000, v.y * 1000) end
GetPlayerFacing = function() return 0 end
local CARTE = 1429
client.Carte(CARTE)
WorldMapFrame = Factice("Frame")
local canevas = Factice("Canevas")
canevas.GetSize = function() return 1000, 600 end
WorldMapFrame.GetCanvas = function() return canevas end
WorldMapFrame.GetMapID = function() return CARTE end
WorldMapFrame.ScrollContainer = false

Charger("GuildUp_Config.lua")
Charger("GuildUp.lua")
local coeur = cadres[#cadres] -- (le cadre des évènements du cœur : ADDON_LOADED y arrive une fois tout chargé)
Charger("GuildUp_Outils.lua")
Charger("GuildUp_Style.lua")
Charger("GuildUp_Habillage.lua")
Charger("GuildUp_Bouton.lua")
Charger("GuildUp_Options.lua")
local creerOptions = client.CreerPage()
Charger("GuildUp_Carte.lua")
local ecouteurCarte = client.Ecouteur()
local evenementsCarte = cadres[#cadres]
Charger("GuildUp_Reperes.lua")
Charger("GuildUp_Souvenirs.lua")
local ecouteurSouvenirs = client.Ecouteur()
local UI, C = ns.UI, ns.UI.C

-- mes positions à moi (la carte du faux client ne sait pas où je suis)
ns.MaPosition = function() return CARTE, 0.4321, 0.6543 end

local function Clic(b, ...) b.__scripts.OnClick(b, ...) end
-- élément cliquable qui porte ce texte (une case, un bouton, une puce)
local function Trouver(texte)
	for i = #cadres, 1, -1 do
		local f = cadres[i]
		local t = rawget(f, "texte")
		if t and t.__texte == texte and f.__scripts.OnClick then return f end
	end
	error("pas d'élément « " .. texte .. " »")
end
local function Proche(a, b) return math.abs(a - b) < 0.0001 end

Etape("chargement : réglages par défaut, habillage d'origine", function()
	assert(ns.DB() == nil, "la base ne doit pas être lue avant ADDON_LOADED")
	coeur.__scripts.OnEvent(coeur, "ADDON_LOADED", "GuildUpSMB")
	assert(ns.DB() == db, "la base n'est pas celle de l'essai")
	assert(db.reperesTaille == 40 and db.habillage == "smb" and db.bullesDuree == 10, "réglages par défaut absents")
	assert(db.opaciteFenetre == nil and db.accent == nil, "accent et opacité : ceux de l'habillage tant que je n'y touche pas")
	assert(type(GuildUpSMB) == "table" and GuildUpSMB.API == 1, "pas d'interface publique")
	assert(GuildUpSMB.Habillage() == "smb", "habillage au départ : " .. tostring(GuildUpSMB.Habillage()))
	assert(Proche(C.fond[1], 0.078) and Proche(C.ors[2], 0.81) and C.ors[4] == nil, "la palette d'origine a bougé")
	assert(ns.InfobulleActive("wowdex") == true, "les lignes d'infobulle sont allumées au départ")
end)

Etape("habillages de l'addon : la palette change sur place et le kit se recolore", function()
	local ors, fond = C.ors, C.fond
	local carte = UI.Carte(Factice("Parent"), "Essai")
	local vuFond, vuTitre
	carte.SetBackdropColor = function(_, r, g, b, a) vuFond = { r, g, b, a } end
	carte.titre.SetTextColor = function(_, r, g, b) vuTitre = { r, g, b } end
	local rangee = UI.Rangee(Factice("Parent"), 40)
	rangee:Fort(true)
	local vuRangee
	rangee.SetBackdropColor = function(_, r, g, b) vuRangee = { r, g, b } end
	local puces = UI.Puces(Factice("Parent"), { "A", "B" }, function() end)
	puces:Choisir(2)
	local liste = GuildUpSMB.Habillages()
	assert(#liste >= 6 and liste[1].id == "smb" and liste[1].integre == true, "liste des habillages")
	assert(GuildUpSMB.ChoisirHabillage("nuit") == true, "habillage « nuit » refusé")
	assert(db.habillage == "nuit" and GuildUpSMB.Habillage() == "nuit", "le choix n'est pas gardé")
	assert(C.ors == ors and C.fond == fond, "les tables de couleur ont été remplacées : les modules les perdraient")
	assert(Proche(C.ors[1], 0.60) and C.ors[4] == nil, "accent de « nuit » : " .. tostring(C.ors[1]))
	assert(Proche(C.fond[4], 0.98), "opacité du fond : " .. tostring(C.fond[4]))
	assert(vuFond and Proche(vuFond[1], C.carte[1]), "la carte n'a pas été recolorée")
	assert(vuTitre and Proche(vuTitre[1], C.ors[1]), "le titre de la carte n'a pas été recoloré")
	assert(vuRangee and Proche(vuRangee[1], C.actif[1]), "la rangée choisie a perdu son état")
	assert(GuildUpSMB.ChoisirHabillage("inconnu") == false, "un habillage inconnu est accepté")
	for _, h in ipairs(liste) do assert(GuildUpSMB.ChoisirHabillage(h.id), "habillage " .. h.id) end
end)

Etape("habillage d'un autre addon : refus d'une définition fausse", function()
	local function Refuse(id, d, quoi)
		local ok, raison = GuildUpSMB.AjouterHabillage(id, d)
		assert(ok == nil and type(raison) == "string", quoi .. " : accepté")
	end
	Refuse("avec espace", {}, "identifiant avec une espace")
	Refuse("smb", { nom = "Faux" }, "identifiant réservé")
	Refuse("x", "pas une table", "définition qui n'est pas une table")
	Refuse("x", { couleurs = { ors = { 1, 2, 3 } } }, "couleur hors de 0 à 1")
	Refuse("x", { couleurs = { ors = { 1, 1 } } }, "couleur à deux nombres")
	Refuse("x", { roles = { tank = { plein = "rouge" } } }, "rôle qui n'est pas une couleur")
	Refuse("x", { cadre = { epaisseur = 500 } }, "bordure de 500 pixels")
	Refuse("x", { elements = { Bouton = true } }, "retouche qui n'est pas une fonction")
	Refuse("x", { appliquer = 3 }, "appliquer qui n'est pas une fonction")
	for _, h in ipairs(GuildUpSMB.Habillages()) do assert(h.id ~= "x", "un habillage refusé est dans la liste") end
	assert(GuildUpSMB.SurElement("Machin", function() end) == nil, "genre d'élément inconnu accepté")
end)

Etape("habillage d'un autre addon : couleurs, rôles, cadres, retouches", function()
	local applique, boutons, cartesVues, changements = 0, 0, 0, {}
	assert(GuildUpSMB.SurHabillage(function(id, couleurs) changements[#changements + 1] = id; assert(couleurs.ors) end))
	assert(GuildUpSMB.SurElement("Carte", function(carte) cartesVues = cartesVues + 1; assert(carte.titre) end))
	local definition = { nom = "Essai", auteur = "Banko",
		couleurs = { ors = { 0.5, 0.9, 1 }, fond = { 0.02, 0.05, 0.08, 0.9 }, inconnue = { 1, 1, 1 } },
		roles = { tank = { plein = { 0.1, 0.2, 0.3 } } },
		cadre = { fond = "Interface\\Essai\\fond", epaisseur = 2, marge = 1 },
		elements = { Bouton = function(bouton, parent, texte) boutons = boutons + 1; assert(bouton.texte and parent) end },
		appliquer = function(kit, couleurs) applique = applique + 1; assert(kit == UI and couleurs.fond) end }
	assert(GuildUpSMB.AjouterHabillage("essai", definition) == true, "habillage refusé")
	definition.couleurs.ors[1] = 0 -- (la définition a été recopiée : la modifier après coup ne change rien)
	local trouve
	for _, h in ipairs(GuildUpSMB.Habillages()) do if h.id == "essai" then trouve = h end end
	assert(trouve and trouve.nom == "Essai" and trouve.auteur == "Banko" and trouve.integre == false, "absent de la liste")
	assert(applique == 0, "appliqué sans avoir été choisi")
	assert(GuildUpSMB.ChoisirHabillage("essai"))
	assert(applique == 1 and changements[#changements] == "essai", "l'habillage n'a pas été prévenu")
	assert(Proche(C.ors[1], 0.5) and Proche(C.fond[4], 0.9), "couleurs de l'habillage")
	assert(Proche(C.carte[1], 0.118), "une couleur que l'habillage ne donne pas doit rester celle d'origine")
	assert(Proche(UI.ROLES.tank.plein[1], 0.1) and Proche(UI.ROLES.heal.plein[1], 0.17), "couleurs des rôles")
	assert(UI.CADRE.edgeSize == 2 and UI.CADRE.bgFile == "Interface\\Essai\\fond" and UI.CADRE.insets.left == 1, "textures des cadres")
	UI.Bouton(Factice("Parent"), "Bouton", "or")
	UI.Carte(Factice("Parent"), "Carte")
	assert(boutons == 1 and cartesVues == 1, ("retouches : %d bouton(s), %d carte(s)"):format(boutons, cartesVues))
	assert(GuildUpSMB.ChoisirHabillage("smb"))
	UI.Bouton(Factice("Parent"), "Bouton", "or")
	assert(boutons == 1, "la retouche d'un habillage qui n'est plus en vigueur est encore appelée")
	assert(UI.CADRE.edgeSize == 1 and UI.CADRE.insets == nil, "les cadres d'origine ne sont pas revenus")
	assert(Proche(UI.ROLES.tank.plein[1], 0.18), "les rôles d'origine ne sont pas revenus")
end)

Etape("l'addon d'exemple (exemples/GuildUpSMB_Glace) se charge et s'ajoute à la liste", function()
	local bloc = assert(loadfile("exemples/GuildUpSMB_Glace/Glace.lua"))
	bloc("GuildUpSMB_Glace", {})
	local trouve
	for _, h in ipairs(GuildUpSMB.Habillages()) do if h.id == "glace" then trouve = h end end
	assert(trouve and trouve.integre == false, "l'exemple n'est pas dans la liste")
	assert(GuildUpSMB.ChoisirHabillage("glace"))
	UI.Carte(Factice("Parent"), "Carte")
	UI.Bouton(Factice("Parent"), "Bouton", "or")
	assert(GuildUpSMB.ChoisirHabillage("smb"))
end)

Etape("couleur d'accent, opacité du fond, habillage choisi avant que son addon soit chargé", function()
	db.accent = { 0.2, 0.9, 0.4 }
	db.opaciteFenetre = 0.7
	ns.AppliquerHabillage()
	assert(Proche(C.orFonce[1], 0.2) and Proche(C.orFonce[2], 0.9), "couleur d'accent")
	assert(C.ors[1] > 0.2 and C.ors[4] == nil and C.orFonce[4] == nil, "accent clair")
	assert(Proche(C.fond[4], 0.7), "opacité du fond : " .. tostring(C.fond[4]))
	db.accent, db.opaciteFenetre = nil, nil
	db.habillage = "tard" -- (choisi à la session d'avant ; son addon se charge après celui-ci)
	ns.AppliquerHabillage()
	assert(GuildUpSMB.Habillage() == "smb", "habillage absent : celui d'origine en attendant")
	assert(GuildUpSMB.AjouterHabillage("tard", { nom = "Tard", couleurs = { ors = { 0.3, 0.3, 0.3 } } }))
	assert(GuildUpSMB.Habillage() == "tard" and Proche(C.ors[1], 0.3), "l'habillage choisi n'est pas appliqué à son arrivée")
	assert(GuildUpSMB.ChoisirHabillage("smb"))
	assert(Proche(C.fond[1], 0.078) and Proche(C.ors[1], 0.945) and Proche(C.bordMoyen[1], 0.31) and Proche(C.fond[4], 0.98),
		"la palette d'origine n'est pas revenue")
	local copie = GuildUpSMB.Couleurs()
	copie.ors[1] = 0
	assert(Proche(C.ors[1], 0.945), "GuildUpSMB.Couleurs() doit rendre une copie")
end)

--------------------------------------------------------------------------------
-- Repères
--------------------------------------------------------------------------------

local positions = {}
ns.PositionsMembres = function() return positions end
local function Membre(cle, x, y, classe, portrait)
	positions[cle] = { nom = cle, carte = CARTE, x = x, y = y, classe = classe, portrait = portrait, vu = GetTime() }
end
local function ReperesMontres()
	local t = {}
	for _, f in ipairs(cadres) do
		if f.__parent == GuildUpReperes and f.__genre == "Button" and f.__montre and rawget(f, "cle") then t[#t + 1] = f end
	end
	return t
end
local function Reperes(n, quoi)
	ns.MajReperes()
	local t = ReperesMontres()
	assert(#t == n, ("%s : %d repère(s) au lieu de %d"):format(quoi, #t, n))
	return t
end

Etape("repères : distance minimale, nombre, distance maximale", function()
	GuildUpReperes:SetSize(1600, 900)
	Membre("Brindille-Forever", 0.9, 0.6543, "MAGE", "portraits\\humain-mage-femme")   -- à 468 m
	Membre("Tarkh-Forever", 0.45, 0.66, "WARRIOR", "portraits\\orc-guerrier-homme")    -- à 19 m : visible en jeu
	Membre("Lune-Forever", 0.2, 0.3, "PRIEST", "portraits\\elfe-pretre-femme")         -- à 423 m
	Membre("Gromar-Forever", 0.6, 0.9, "SHAMAN", nil)                                  -- sans portrait
	local t = Reperes(2, "au départ")
	assert(t[1].taille == 40, "taille par défaut : " .. tostring(t[1].taille))
	db.reperesMax = 1
	t = Reperes(1, "un seul repère")
	assert(t[1].cle == "Lune-Forever", "le plus proche doit rester : " .. tostring(t[1].cle))
	db.reperesMax = 12
	db.reperesDistanceMax = 450
	Reperes(1, "pas plus loin que 450")
	db.reperesDistanceMax = 0
	db.distanceMinReperes = 0
	Reperes(3, "à partir de 0")
	db.distanceMinReperes = nil
	db.reperes = false
	Reperes(0, "repères coupés")
	db.reperes = true
end)

Etape("repères : conditions (combat, ville, vol, touche, groupe, champ de vision, layer)", function()
	InCombatLockdown = function() return true end
	Reperes(2, "en combat, case cochée")
	db.reperesCombat = false
	Reperes(0, "en combat, case décochée")
	InCombatLockdown = function() return false end
	Reperes(2, "hors combat")
	db.reperesCombat = true
	IsResting = function() return true end
	db.reperesRepos = false
	Reperes(0, "en ville")
	db.reperesRepos = true
	UnitOnTaxi = function() return true end
	db.reperesVol = false
	Reperes(0, "en vol")
	db.reperesVol = true
	local alt = false
	IsAltKeyDown = function() return alt end
	db.reperesTouche = "alt"
	Reperes(0, "Alt relâché")
	alt = true
	Reperes(2, "Alt tenu")
	db.reperesTouche = "toujours"
	db.reperesQui = "groupe"
	Reperes(0, "mon groupe seulement, sans groupe")
	GetNumGroupMembers = function() return 2 end
	unites.party1 = { id = 2, nom = "Brindille-Forever" }
	local t = Reperes(1, "mon groupe seulement")
	assert(t[1].cle == "Brindille-Forever", "membre du groupe attendu : " .. tostring(t[1].cle))
	db.reperesQui = "horsGroupe"
	t = Reperes(1, "hors de mon groupe")
	assert(t[1].cle == "Lune-Forever", "membre hors groupe attendu : " .. tostring(t[1].cle))
	db.reperesQui = "tous"
	db.reperesDerriere = false
	local devant = #Reperes(#ReperesMontres(), "relu") -- (compte seulement)
	ns.MajReperes()
	assert(#ReperesMontres() <= 2, "membres derrière moi : " .. devant)
	db.reperesDerriere = true
	ns.MemeLayer = function(cle) if cle == "Lune-Forever" then return false end return true end
	Reperes(2, "autre layer, case cochée")
	db.reperesAutreLayer = false
	Reperes(1, "autre layer, case décochée")
	db.reperesAutreLayer = true
	ns.MemeLayer = nil
end)

Etape("repères : apparence (taille, image, anneau, textes, opacité) et aperçu", function()
	db.reperesTaille, db.reperesTexte, db.reperesOpacite = 64, 1.4, 0.5
	local t = Reperes(2, "taille 64")
	assert(t[1].taille == 64 and t[1].__l == 64, "taille : " .. tostring(t[1].taille))
	assert(Proche(t[1].opacite, 0.5), "opacité")
	db.reperesImage = "classe"
	t = Reperes(3, "icône de classe : le membre sans portrait apparaît")
	assert(t[1].parClasse == true, "icône de classe")
	for _, cadre in ipairs({ "classe", "role", "accent", "aucun" }) do
		db.reperesCadre = cadre
		t = Reperes(3, "anneau " .. cadre)
		assert(t[1].anneau.__montre == (cadre ~= "aucun"), "anneau « " .. cadre .. " » : " .. tostring(t[1].anneau.__montre))
	end
	db.reperesImage = "portrait"
	db.reperesCadre = "classe"
	db.reperesNom, db.reperesDistance, db.reperesFleches = false, false, false
	t = Reperes(2, "sans nom ni distance")
	assert(t[1].nom.__montre == false and t[1].distance.__montre == false and t[1].bas == t[1], "textes cachés")
	db.reperesNom, db.reperesDistance, db.reperesFleches = true, true, true
	Reperes(2, "avec nom et distance")
	-- survol, clic et menu d'un repère
	t[1].__scripts.OnEnter(t[1]); t[1].__scripts.OnLeave(t[1])
	-- aperçu : quatre faux repères, même repères coupés et sans membre
	db.reperes = false
	ns.ApercuReperes(8)
	ns.MajReperes()
	assert(#ReperesMontres() == 4, "aperçu : " .. #ReperesMontres() .. " repère(s)")
	client.Avancer(9)
	Reperes(0, "aperçu fini")
	db.reperes = true
	db.reperesTaille, db.reperesTexte, db.reperesOpacite, db.reperesCadre = 40, 1, 1, "aucun"
	Reperes(2, "retour aux réglages de départ")
end)

--------------------------------------------------------------------------------
-- Souvenirs et carte du monde
--------------------------------------------------------------------------------

Etape("souvenirs : par genre et par ancienneté", function()
	local B36, maintenant = ns.Base36, ns.Maintenant()
	local function Souvenir(qui, age, genre, valeur)
		ecouteurSouvenirs("GuildUpSvn", ("S~%s~%s~%d~0.500~0.500~%s"):format(B36(maintenant - age * 86400), genre, CARTE, valeur), "GUILD", qui)
	end
	Souvenir("Brindille-Forever", 1, "N", "20")
	Souvenir("Tarkh-Forever", 40, "M", "Forge")
	Souvenir("Tarkh-Forever", 2, "P", "150 Forge")
	Souvenir("Lune-Forever", 3, "T", "Sac en lin")
	assert(#ns.SouvenirsCarte(CARTE) == 4, "souvenirs reçus : " .. #ns.SouvenirsCarte(CARTE))
	assert(#ns.SouvenirsCarte(1) == 0, "souvenirs d'une autre carte")
	db.souvenirsGenres = { M = false }
	assert(#ns.SouvenirsCarte(CARTE) == 2, "sans les métiers (ni leurs paliers) : " .. #ns.SouvenirsCarte(CARTE))
	db.souvenirsGenres = { N = false, T = false }
	assert(#ns.SouvenirsCarte(CARTE) == 2, "sans les niveaux ni les tirages")
	db.souvenirsGenres = nil
	db.souvenirsAge = 7
	assert(#ns.SouvenirsCarte(CARTE) == 3, "les 7 derniers jours : " .. #ns.SouvenirsCarte(CARTE))
	db.souvenirsAge = 0
	db.souvenirsCarte = false
	assert(ns.SouvenirsCarte(CARTE) == nil, "souvenirs cachés")
	db.souvenirsCarte = true
end)

Etape("carte du monde : membres affichés ou non, portrait ou point", function()
	local OnEvent = evenementsCarte.__scripts.OnEvent
	OnEvent(evenementsCarte, "PLAYER_ENTERING_WORLD")
	ns.CheminPortrait = function(code) return (code and code ~= "") and ("portraits\\" .. code) or nil end
	ecouteurCarte("GuildUpPos", "P~1429~0.3000~0.4000~MAGE~humain-mage-femme", "GUILD", "Brindille-Forever")
	ecouteurCarte("GuildUpPos", "P~1429~0.5000~0.6000~SHAMAN~", "GUILD", "Gromar-Forever")
	local suivi
	for _, f in ipairs(cadres) do if f.__parent == WorldMapFrame and f.__scripts.OnUpdate then suivi = f end end
	assert(suivi, "le suivi de la carte du monde n'est pas installé")
	local function Epingles()
		local n, portraits = 0, 0
		for _, f in ipairs(cadres) do
			local e = rawget(f, "ancre") and f
			if e and e.ancre.__montre and rawget(e, "p") then
				n = n + 1
				if e.portrait.__montre then portraits = portraits + 1 end
			end
		end
		return n, portraits
	end
	local function Dessiner()
		ns.RedessinerCarte()
		suivi.__scripts.OnUpdate(suivi, 0.3)
		return Epingles()
	end
	local n, portraits = Dessiner()
	assert(n == 2 and portraits == 1, ("au départ : %d membre(s), %d portrait(s)"):format(n, portraits))
	db.portraitsCarte = false
	n, portraits = Dessiner()
	assert(n == 2 and portraits == 0, ("points seulement : %d membre(s), %d portrait(s)"):format(n, portraits))
	db.portraitsCarte = true
	db.membresCarte = false
	n = Dessiner()
	assert(n == 0, "membres cachés : " .. n)
	db.membresCarte = true
	n, portraits = Dessiner()
	assert(n == 2 and portraits == 1, "retour des membres et des portraits")
end)

--------------------------------------------------------------------------------
-- Page Options
--------------------------------------------------------------------------------

local page
local ONGLETS = { "general", "plaques", "reperes", "carte", "bulles", "infobulles", "apparence", "debug" }
-- chaque infobulle posée par la page est notée : [cadre] = { titre, texte }
local infobulles = {}
do
	local Infobulle = UI.Infobulle
	UI.Infobulle = function(cadre, titre, texte)
		infobulles[cadre] = { titre, texte }
		return Infobulle(cadre, titre, texte)
	end
end

Etape("page Options : création, onglet Général", function()
	page = creerOptions(Factice("Parent"))
	page.IsVisible = function() return true end
	page.Maj()
	assert(Trouver("Afficher le médaillon SMB Forever"), "onglet Général")
	assert(Trouver("Debug").__montre == false, "l'onglet Debug doit être caché sans /smb debug")
end)

Etape("page Options : chaque onglet se monte, se recale, tout se clique et se survole", function()
	db.afficherDebug = true
	db.wowdex = { m = {}, pistes = {} }
	for _, style in ipairs({ "jeu", "addon" }) do
		for _, id in ipairs(ONGLETS) do
			local avant = #cadres
			page.Ouvrir(id)
			page.Maj()
			local apres = (style == "jeu") and #cadres or avant -- (deuxième passage : rien de nouveau à cliquer)
			-- (l'onglet Général est déjà monté : c'est celui qui s'ouvre à la création de la page)
			assert(style ~= "jeu" or id == "general" or apres > avant + 3, "onglet « " .. id .. " » : rien n'a été créé")
			db.infobullesStyle, db.infobullesAide = style, true
			for i = 1, #cadres do
				local f = cadres[i]
				if f.__scripts.OnEnter and f.__scripts.OnLeave and (i > avant or style == "addon") and f.__parent ~= GuildUpReperes then
					f.__scripts.OnEnter(f); f.__scripts.OnLeave(f)
				end
			end
			for i = avant + 1, apres do
				local f = cadres[i]
				if f.__scripts.OnClick then f.__scripts.OnClick(f, "LeftButton") end
				if f.__scripts.OnMouseWheel then f.__scripts.OnMouseWheel(f, 1) end
				if f.__scripts.OnMouseUp then f.__scripts.OnMouseUp(f) end
			end
			page.Maj()
		end
	end
	assert(rafraichis > 20, "les barres de nom ne sont pas rafraîchies après un réglage : " .. rafraichis)
	assert(GuildUpInfobulle and GuildUpInfobulle.titre.__texte, "l'infobulle de l'addon n'a pas servi")
end)

Etape("page Options : chaque réglage a son infobulle, écrite en phrases", function()
	-- un réglage de la page : une case, un curseur, une liste de choix ou une puce, dans une carte d'onglet
	local sans, n = {}, 0
	for _, f in ipairs(cadres) do
		local carte = f.__parent
		local puces = carte and rawget(carte, "boutons") and rawget(carte, "Choisir") and not rawget(carte, "Compte")
		local dansCarte = carte and rawget(carte, "titre") and rawget(carte, "vide")
		local dansPuces = puces and carte.__parent and rawget(carte.__parent, "titre") and rawget(carte.__parent, "vide")
		local reglage = (dansCarte and (rawget(f, "carre") or f.__genre == "Slider" or rawget(f, "options")
			or (f.__genre == "Button" and rawget(f, "texte") and rawget(f, "Ecrire")))) or dansPuces
		local apercu = dansCarte and carte.titre.__texte == "Aperçu" or (dansPuces and carte.__parent.titre.__texte == "Aperçu")
		if reglage and not apercu then
			n = n + 1
			if not infobulles[f] then
				local t = rawget(f, "texte")
				sans[#sans + 1] = (t and t.__texte) or (carte.titre and carte.titre.__texte) or f.__genre
			end
		end
	end
	assert(n > 90, "réglages trouvés dans la page : " .. n)
	assert(#sans == 0, "réglages sans infobulle : " .. table.concat(sans, " | "))
	-- le style : des phrases complètes, qui finissent par un point, sans tournure télégraphique
	local fautes = {}
	for _, i in pairs(infobulles) do
		local texte = i[2]
		if type(texte) ~= "string" or #texte < 30 or not texte:find("%.$") or texte:find("^%l")
			or texte:find("Décochée") or texte:find("Cochée") or texte:find(" vous ") or texte:find("^%(") then
			fautes[#fautes + 1] = tostring(i[1]) .. " → " .. tostring(texte)
		end
	end
	assert(#fautes == 0, "infobulles à réécrire : " .. table.concat(fautes, " | "))
end)

Etape("bulle : la déplacer à la souris, point d'ancrage, retour à côté du médaillon", function()
	ns.DeplacerBulle(false) -- (l'étape d'avant a cliqué sur tout, « Déplacer la bulle » compris)
	page.Ouvrir("bulles")
	assert(ns.BulleDeplacee() == false and ns.BulleEnDeplacement() == false, "au départ : à côté du médaillon (posée : "
		.. tostring(ns.BulleDeplacee()) .. ", en déplacement : " .. tostring(ns.BulleEnDeplacement()) .. ")")
	local points = {}
	Clic(Trouver("Déplacer la bulle"))
	assert(ns.BulleEnDeplacement() == true and GuildUpBulle.__montre, "la bulle modèle n'est pas affichée")
	assert(Trouver("Terminer le déplacement"), "le bouton ne dit pas comment finir")
	GuildUpBulle.SetPoint = function(_, point, relatif, pointRelatif, x, y) points[#points + 1] = { point, relatif, pointRelatif, x, y } end
	-- la bulle ne s'efface pas toute seule pendant le déplacement
	client.Avancer(60)
	GuildUpBulle.__scripts.OnUpdate(GuildUpBulle, 0.1)
	assert(GuildUpBulle.__montre, "la bulle modèle a disparu toute seule")
	-- on la glisse : ses bords à l'écran sont lus au lâcher
	GuildUpBulle.GetLeft = function() return 100 end
	GuildUpBulle.GetRight = function() return 300 end
	GuildUpBulle.GetTop = function() return 400 end
	GuildUpBulle.GetBottom = function() return 340 end
	db.bullesTaille = 1
	GuildUpBulle.__scripts.OnDragStart(GuildUpBulle)
	GuildUpBulle.__scripts.OnDragStop(GuildUpBulle)
	assert(ns.BulleDeplacee() and Proche(db.bullesPos[1], 200) and Proche(db.bullesPos[2], 370), "position notée (ancrage au centre)")
	local dernier = points[#points]
	assert(dernier[1] == "CENTER" and dernier[2] == UIParent and dernier[3] == "BOTTOMLEFT" and Proche(dernier[4], 200), "ancrage au centre")
	-- changer le point d'ancrage ne déplace pas la bulle : la position du nouveau point est notée
	ns.PoserAncreBulle("TOPLEFT")
	assert(db.bullesAncre == "TOPLEFT" and Proche(db.bullesPos[1], 100) and Proche(db.bullesPos[2], 400), "ancrage en haut à gauche")
	ns.PoserAncreBulle("BOTTOMRIGHT")
	assert(Proche(db.bullesPos[1], 300) and Proche(db.bullesPos[2], 340), "ancrage en bas à droite")
	ns.PoserAncreBulle("n'importe quoi")
	assert(db.bullesAncre == "BOTTOMRIGHT", "un point d'ancrage inconnu est accepté")
	-- la taille des bulles : les décalages se comptent dans l'échelle de la bulle
	db.bullesTaille = 2
	ns.DeplacerBulle(true)
	dernier = points[#points]
	assert(dernier[1] == "BOTTOMRIGHT" and Proche(dernier[4], 150) and Proche(dernier[5], 170), "décalage à l'échelle 2")
	db.bullesTaille = 1
	-- un clic sur la bulle termine
	Clic(GuildUpBulle)
	assert(ns.BulleEnDeplacement() == false and GuildUpBulle.__montre == false, "le clic ne termine pas le déplacement")
	assert(Trouver("Déplacer la bulle"))
	-- une vraie bulle s'affiche là où on l'a posée, et termine un déplacement en cours
	ns.DeplacerBulle(true)
	assert(ns.Notifier(nil, "Titre", "Texte") == true and ns.BulleEnDeplacement() == false, "une vraie bulle pendant le déplacement")
	dernier = points[#points]
	assert(dernier[1] == "BOTTOMRIGHT" and Proche(dernier[4], 300), "la bulle ne s'affiche pas là où elle a été posée")
	-- retour à côté du médaillon
	Clic(Trouver("Remettre la bulle à côté du médaillon"))
	assert(db.bullesPos == nil and ns.BulleDeplacee() == false, "la place n'est pas oubliée")
	-- les trois places fixes de la 7.11.0 deviennent une position
	UIParent.GetWidth = function() return 1600 end
	UIParent.GetHeight = function() return 900 end
	db.bullesPlace = "haut"
	assert(ns.Notifier(nil, "Titre", "Texte") == true)
	assert(db.bullesPlace == nil and db.bullesAncre == "TOP" and Proche(db.bullesPos[1], 800) and Proche(db.bullesPos[2], 790), "place de la 7.11.0")
	db.bullesPlace = "medaillon"
	db.bullesPos = nil
	assert(ns.Notifier(nil, "Titre", "Texte") == true)
	assert(db.bullesPlace == nil and db.bullesPos == nil, "« à côté du médaillon » reste à côté du médaillon")
	GuildUpBulle.SetPoint, GuildUpBulle.GetLeft, GuildUpBulle.GetRight, GuildUpBulle.GetTop, GuildUpBulle.GetBottom = nil, nil, nil, nil, nil
	db.bullesAncre = "CENTER"
end)

Etape("page Options : réinitialiser remet tout par défaut", function()
	db.reperesTaille, db.accent, db.infobulles, db.souvenirsGenres = 88, { 1, 0, 0 }, { wowdex = false }, { N = false }
	db.opaciteFenetre = 0.6
	db.habillage = "nuit"
	Clic(Trouver("Réinitialiser les réglages"))
	assert(db.reperesTaille == 40 and db.accent == nil and db.infobulles == nil and db.souvenirsGenres == nil, "réglages gardés")
	assert(db.opaciteFenetre == nil and Proche(C.fond[4], 0.98), "opacité du fond gardée : " .. tostring(C.fond[4]))
	assert(db.habillage == "smb" and GuildUpSMB.Habillage() == "smb" and Proche(C.ors[1], 0.945), "habillage gardé")
	assert(db.actif == true and db.reperes == true and db.sons == true and db.infobullesStyle == "jeu", "valeurs par défaut")
	assert(type(db.souvenirs) == "table", "les données (souvenirs) ne doivent pas être effacées")
	assert(type(db.wowdex) == "table" and db.wowdex.m and db.wowdex.alertes == nil, "WoWdex : réglages remis, captures gardées")
end)

Etape("page Options : des réglages précis", function()
	page.Ouvrir("plaques")
	Clic(Trouver("Activer l'affichage en jeu"))
	assert(db.actif == false, "affichage en jeu : " .. tostring(db.actif))
	Clic(Trouver("Activer l'affichage en jeu"))
	assert(db.actif == true)
	Clic(Trouver("Dégradé"))
	assert(db.style == "degrade", "style : " .. tostring(db.style))
	Clic(Trouver("Bannière"))
	page.Ouvrir("reperes")
	Clic(Trouver("Icône de classe"))
	assert(db.reperesImage == "classe")
	Clic(Trouver("Portrait"))
	Clic(Trouver("Rôle"))
	assert(db.reperesCadre == "role")
	Clic(Trouver("Aucun"))
	Clic(Trouver("Afficher en combat"))
	assert(db.reperesCombat == false)
	Clic(Trouver("Afficher en combat"))
	Clic(Trouver("Voir un aperçu"))
	ns.MajReperes()
	assert(#ReperesMontres() == 4, "le bouton Aperçu ne montre pas les faux repères")
	client.Avancer(9)
	page.Ouvrir("carte")
	Clic(Trouver("Afficher les souvenirs sur la carte du monde"))
	assert(db.souvenirsCarte == false and ns.SouvenirsCarte(CARTE) == nil, "souvenirs")
	Clic(Trouver("Afficher les souvenirs sur la carte du monde"))
	Clic(Trouver("Afficher les |cffff9933métiers appris|r"))
	assert(db.souvenirsGenres and db.souvenirsGenres.M == false, "genre de souvenirs « métiers » : " .. tostring(db.souvenirsGenres and db.souvenirsGenres.M))
	assert(#ns.SouvenirsCarte(CARTE) == 2, "souvenirs sans les métiers : " .. #ns.SouvenirsCarte(CARTE))
	Clic(Trouver("Afficher les |cffff9933métiers appris|r"))
	assert(db.souvenirsGenres.M == nil)
	page.Ouvrir("bulles")
	Clic(Trouver("Demandes"))
	assert(db.notifs.demandes == false)
	Clic(Trouver("Demandes"))
	assert(db.notifs.demandes == nil)
	Clic(Trouver("Rare en vue"))
	assert(db.wowdex.alertes == false, "alerte du WoWdex")
	Clic(Trouver("Rare en vue"))
	page.Ouvrir("infobulles")
	Clic(Trouver("Afficher le WoWdex sur les monstres"))
	assert(ns.InfobulleActive("wowdex") == false and ns.InfobulleActive("identite") == true, "ligne d'infobulle")
	Clic(Trouver("Afficher le WoWdex sur les monstres"))
	assert(ns.InfobulleActive("wowdex") == true)
	Clic(Trouver("Celui de l'habillage"))
	assert(db.infobullesStyle == "addon")
	Clic(Trouver("Celui du jeu"))
	page.Ouvrir("apparence")
	local choix
	for _, f in ipairs(cadres) do if rawget(f, "options") and rawget(f, "valeur") == "smb" then choix = f end end
	assert(choix and #choix.options >= 6, "liste des habillages de la page")
	Clic(choix)
	Clic(Trouver("Nuit (bleu)"))
	assert(db.habillage == "nuit" and Proche(C.ors[1], 0.60), "habillage choisi dans la page")
	Clic(Trouver("Reprendre celle de l'habillage"))
	assert(db.accent == nil)
	assert(GuildUpSMB.ChoisirHabillage("smb"))
end)

Etape("page Options : sélecteur de couleur (le nouveau et l'ancien), essayer puis annuler", function()
	local function Pastille(titreCarte)
		for _, f in ipairs(cadres) do
			local carte = f.__parent
			local titre = carte and rawget(carte, "titre")
			if titre and titre.__texte == titreCarte and f.__genre == "Button" and f.__scripts.OnClick
				and not rawget(f, "texte") and not rawget(f, "options") then return f end
		end
		error("pas de pastille de couleur dans la carte « " .. titreCarte .. " »")
	end
	-- le sélecteur récent : une table de réglages
	local recu
	ColorPickerFrame = Factice("ColorPicker")
	ColorPickerFrame.GetColorRGB = function() return 0.2, 0.4, 0.6 end
	ColorPickerFrame.SetupColorPickerAndShow = function(_, info) recu = info end
	page.Ouvrir("apparence")
	Clic(Pastille("Habillage"))
	assert(recu and Proche(recu.r, C.orFonce[1]) and recu.hasOpacity == false, "le sélecteur n'a pas reçu la couleur en vigueur")
	recu.swatchFunc()
	assert(db.accent and Proche(db.accent[1], 0.2) and Proche(C.orFonce[3], 0.6), "couleur d'accent essayée")
	recu.cancelFunc()
	assert(Proche(db.accent[1], recu.r) and Proche(C.orFonce[1], recu.r), "annuler doit remettre la couleur d'avant")
	Clic(Trouver("Reprendre celle de l'habillage"))
	assert(db.accent == nil and Proche(C.ors[1], 0.945), "retour à l'accent de l'habillage")
	-- l'ancien : les fonctions se posent sur le cadre
	ColorPickerFrame = Factice("ColorPicker")
	ColorPickerFrame.GetColorRGB = function() return 0.9, 0.1, 0.1 end
	rawset(ColorPickerFrame, "SetupColorPickerAndShow", false)
	page.Ouvrir("plaques")
	Clic(Pastille("Bannières de la guilde"))
	assert(type(ColorPickerFrame.func) == "function" and ColorPickerFrame.__montre, "l'ancien sélecteur n'est pas ouvert")
	local avant = db.r
	ColorPickerFrame.func()
	assert(Proche(db.r, 0.9) and Proche(db.g, 0.1), "couleur du dégradé essayée")
	ColorPickerFrame.cancelFunc()
	assert(db.r == avant, "annuler doit remettre la couleur du dégradé")
	ColorPickerFrame = nil
end)

Etape("bulles : durée, taille, son coupé, catégorie coupée", function()
	local sons = 0
	SOUNDKIT = { TELL_MESSAGE = 1 }
	PlaySound = function() sons = sons + 1 end
	db.bullesDuree, db.bullesTaille = 20, 1.5
	assert(ns.Notifier("demandes", "Titre", "Texte") == true, "bulle refusée")
	assert(sons == 1, "son de la bulle : " .. sons)
	db.bullesSon = false
	assert(ns.Notifier("demandes", "Titre", "Texte") == true)
	assert(sons == 1, "le son coupé a été joué")
	db.notifs = { demandes = false }
	assert(ns.Notifier("demandes", "Titre", "Texte") == false, "une catégorie coupée s'affiche")
	db.notifs = nil
	for _, place in ipairs({ "medaillon", "hautDroite", "bas", "inconnue" }) do
		db.bullesPlace = place -- (places de la 7.11.0)
		assert(ns.Notifier("absence", "Pendant ton absence", "Texte", "aucun") == true, "place " .. place)
		assert(db.bullesPlace == nil, "l'ancien réglage doit disparaître")
	end
	db.bullesSon, db.bullesPos, db.bullesAncre, db.bullesDuree, db.bullesTaille = true, nil, "CENTER", 10, 1.15
	db.sons = false
	ns.Son("IG_MAINMENU_OPEN")
	assert(sons == 1, "les sons de l'interface coupés ont été joués")
	db.sons = true
	SOUNDKIT, PlaySound = nil, nil
end)

Etape("médaillon : taille et place gardée", function()
	ns.BasculerBouton(true)
	db.bouton.x, db.bouton.y = 400, 300
	db.boutonTaille = 1.5
	ns.MajBouton()
	assert(Proche(GuildUpBouton.echelle, 1.5), "échelle du médaillon : " .. tostring(GuildUpBouton.echelle))
	db.boutonTaille = 1
	ns.MajBouton()
end)

Etape("commandes : /smb habillage, /smb options, interrupteurs", function()
	local ouvertures = {}
	ns.OuvrirInterface = function(id, onglet) ouvertures[#ouvertures + 1] = tostring(id) .. ":" .. tostring(onglet) end
	local smb = SlashCmdList.GUILDUP
	smb("habillage")
	assert(ouvertures[#ouvertures] == "options:apparence", "/smb habillage : " .. tostring(ouvertures[#ouvertures]))
	smb("habillage nuit")
	assert(db.habillage == "nuit", "/smb habillage nuit")
	smb("habillage Braise")
	assert(db.habillage == "braise", "/smb habillage Braise (par le nom)")
	smb("habillage nimportequoi")
	assert(db.habillage == "braise", "un habillage inconnu ne change rien")
	smb("habillage smb")
	smb("options")
	assert(ouvertures[#ouvertures] == "options:nil", "/smb options : " .. tostring(ouvertures[#ouvertures]))
	for _, c in ipairs({ "reperes", "lueur", "couleurs", "auras", "medaillons", "plaques", "cible", "noms", "annonces", "aide", "reset" }) do smb(c) end
	smb("")
end)

if not client.Bilan() then os.exit(1) end
