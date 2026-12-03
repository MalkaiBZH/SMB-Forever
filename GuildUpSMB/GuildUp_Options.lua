-- GuildUpSMB : page « Options » de la fenêtre GuildUpSMB, diagnostic (/smb diag), réinitialisation et
-- commandes /smb.
-- Page Options (ns.AjouterPage("options"), kit ns.UI de GuildUp_Style.lua), en onglets depuis la 7.11.0 :
--   Général        « Moi » (pseudo, persos, partage de position, mon rôle), fenêtre et médaillon (tailles, sons,
--                  fenêtre « Nouveautés »)
--   Barres de nom  bannières (barres de nom, cadre de cible, portraits, lueur, couleurs par rôle, style et
--                  dégradé), mise en page (nom à gauche, incantation, améliorations, noms alliés), marques sur
--                  les ennemis (« ! » de quête, losange du WoWdex)
--   Repères        portraits au bord de l'écran : apparence, conditions d'affichage, distances et place
--                  (GuildUp_Reperes.lua ; hauteurs et distance minimale : à défaut celles de GuildUp_Config.lua)
--   Carte          membres sur la carte du monde (affichés ou non, portrait ou point, taille), souvenirs de
--                  la guilde (affichés ou non, par genre, par ancienneté)
--   Bulles         une case par type de bulle, ne pas déranger, durée, taille, place et son des bulles
--   Infobulles     lignes ajoutées aux infobulles du jeu, Alt + clic, infobulles d'aide de l'addon
--   Apparence      habillage (GuildUp_Habillage.lua), couleur d'accent, opacité du fond, aperçu
--   Debug          seulement avec /smb debug
-- et le bouton « Réinitialiser les réglages ». Tous les réglages sont dans GuildUpDB ; leurs valeurs par
-- défaut dans DEFAUT (GuildUp.lua).
-- Fournit ns.OuvrirOptions(onglet), ns.BasculerOptions() (ferme la fenêtre si elle est déjà sur cette page)
-- et ns.MajOptions() (rafraîchit la page si elle est affichée). Aucun message réseau ici : le pseudo et le
-- rôle partent par ns.PoserPseudo (GuildUp_Identite.lua, validation commune avec la fenêtre « Complète
-- ton profil ») / ns.ChoisirRole.

local NOM_ADDON, ns = ...

-- GuildUpDB (réglages) : la table est chargée par GuildUp.lua (ADDON_LOADED) ; ce mandataire y donne
-- accès sous le même nom « db » (nil avant le chargement)
local db = setmetatable({}, {
	__index = function(_, k) local t = ns.DB(); return t and t[k] end,
	__newindex = function(_, k, v) local t = ns.DB(); if t then t[k] = v end end,
})
-- (fichiers chargés avant celui-ci)
local DEFAUT, rolesConnus, LireCVarJeu, Message, Erreur, NomComplet, EstDeMaGuilde, Etat, MonRole, RoleManuel, PoserRoleManuel, Annoncer = ns.Coeur.DEFAUT, ns.Coeur.rolesConnus, ns.Coeur.LireCVarJeu, ns.Coeur.Message, ns.Coeur.Erreur, ns.Coeur.NomComplet, ns.Coeur.EstDeMaGuilde, ns.Coeur.Etat, ns.Coeur.MonRole, ns.Coeur.RoleManuel, ns.Coeur.PoserRoleManuel, ns.Coeur.Annoncer
local ToutRafraichir, SurActivation, MajBarre, Bordures, DeplacerAuras, PlacerIncantation, fondsPlaques, misesEnPage, modifiees = ns.Plaques.ToutRafraichir, ns.Plaques.SurActivation, ns.Plaques.MajBarre, ns.Plaques.Bordures, ns.Plaques.DeplacerAuras, ns.Plaques.PlacerIncantation, ns.Plaques.fondsPlaques, ns.Plaques.misesEnPage, ns.Plaques.modifiees
-- Réglages hors DEFAUT, remis à zéro avec les autres (les données des modules : demandes, identité,
-- cvarsAvant… sont gardées)
local REGLAGES_HORS_DEFAUT = {
	"notifs", "bouton", "barre", "interface", "annoncesGuilde", "emoteGU", "voletNotifs", "coursesCompact",
	"afficherDebug", "tousNiveaux", "itemsClasse", "itemsNiveau", "itemsGuilde", "itemsNivMin", "itemsNivMax", "styleJeu", "rappelGroupe", "portee", "rolesPerso",
	"taillePointCarte", "hautReperes", "basReperes", "distanceMinReperes", -- (sans valeur ici : celles de GuildUp_Config.lua)
	"accent", "opaciteFenetre", "infobulles", "souvenirsGenres", "calmeSuitDnd", -- (7.11.0 : couleur d'accent et opacité du fond, à défaut celles de l'habillage ; lignes d'infobulles ; genres de souvenirs)
	-- (coursesCompact : mini-liste de « Mes carnets », retirée en 3.7.0 ; gardé ici pour effacer l'ancien réglage)
}

-- Bouton « Réinitialiser » et /smb reset : seulement les réglages
local function ReinitialiserReglages()
	for _, k in ipairs(REGLAGES_HORS_DEFAUT) do db[k] = nil end
	for k, v in pairs(DEFAUT) do db[k] = v end
	-- (les deux réglages du WoWdex que cette page montre aussi ; ses captures sont gardées)
	if type(db.wowdex) == "table" then db.wowdex.alertes, db.wowdex.plaques = nil, nil end
	SurActivation()
	if ns.EchelleInterface then ns.EchelleInterface() end -- taille de la fenêtre par défaut
	-- ce qui ne se relit pas tout seul : habillage, médaillon, repères, carte du monde
	if ns.AppliquerHabillage then ns.AppliquerHabillage() end
	if ns.MajBouton then ns.MajBouton() end
	if ns.MajReperes then ns.MajReperes() end
	if ns.RedessinerCarte then ns.RedessinerCarte() end
end



--------------------------------------------------------------------------------
-- Commandes /smb
--------------------------------------------------------------------------------

local function OuiNon(v) return v and "|cff00ff00oui|r" or "|cffff4444non|r" end

local function Aide()
	Message("/smb tout seul ouvre la fenêtre SMB Forever. Commandes :")
	print("  /smb aide — la page Aide : toutes les commandes, ce qu'elles font et leur état")
	print("  /smb options — réglages de l'addon")
	print("  /smb habillage [nom] — couleurs de l'interface (" .. tostring(ns.HabillageActif and ns.HabillageActif() or "smb") .. ")")
	print("  /smb taille 1.2 — taille de la fenêtre SMB Forever (de 0.7 à 1.6)")
	print("  /smb demandes — demandes de la guilde (ressources, artisanat)")
	print("  /smb metiers — registre des métiers de la guilde")
	print("  /smb crafts — tous les objets fabricables")
	print("  /smb quetes — quêtes en commun avec la guilde")
	print("  /smb wowdex — le WoWdex : les monstres vus, capturés et dépouillés, seul et en guilde")
	print("  /smb jeux — jeux de la guilde (tirage au sort, Bizkit)")
	print("  /smb bizkit — le Bizkit, jeu de dés de la guilde")
	print("  /smb evenements — ouvrir la page Événements (calendrier de la guilde)")
	print("  /smb encyclo — encyclopédie (ou Alt + clic sur un objet)")
	print("  /smb nouveautes — les nouveautés de cette version")
	print("  /smb sos — appeler la guilde à l'aide")
	print("  /smb roll [objet ou mot] — tirage au sort de la guilde")
	print("  /smb sondage — sondage de la guilde (en cours, ou en poser un)")
	print("  /smb biere — chope à l'écran quand un membre crie (" .. OuiNon(not (type(db.notifs) == "table" and db.notifs.gu == false)) .. ")")
	print("  /smb layer — ton layer et les membres sur le même layer ou un autre")
	print("  /smb activite — fil d'activité de la guilde et podium de la semaine")
	print("  /smb souvenirs — souvenirs de la guilde sur la carte du monde (" .. OuiNon(db.souvenirsCarte ~= false) .. ")")
	print("  /smb stats — statistiques de présence : quand la guilde est en ligne")
	print("  /smb on | off — bannières de la guilde (" .. OuiNon(db.actif) .. ")")
	print("  /smb bouton — afficher / cacher le médaillon SMB Forever")
	print("  /smb calme [minutes] — ne pas déranger : couper les bulles (" .. OuiNon(ns.NePasDeranger and ns.NePasDeranger()) .. ")")
	print("  /smb noms — nom et guilde des autres joueurs (" .. OuiNon(db.nomsAllies) .. ")")
	print("  /smb lueur — lueur derrière la bannière de ta cible (" .. OuiNon(db.lueur) .. ")")
	print("  /smb medaillons — portraits des joueurs sur les bannières (" .. OuiNon(db.medaillons ~= false) .. ")")
	print("  /smb reperes — membres de ta zone à l'écran (" .. OuiNon(db.reperes ~= false) .. ")")
	print("  /smb objectifs — « ! » sur les ennemis à tuer ou dépouiller pour une quête (" .. OuiNon(db.objectifsPlaques ~= false) .. ")")
	print("  /smb annonces — annonces de la guilde en bulle (" .. OuiNon(db.annoncesGuilde ~= false) .. ")")
	print("  /smb diag — informations techniques à copier (en cas de problème)")
	print("  /smb debug — afficher / cacher la partie Debug de la page Options")
	print("  /smb entree <mot> — noter ma position comme entrée de ce donjon (ex. /smb entree mortemines)")
	print("  /smb reset — réglages par défaut")
end

local page -- page Options, créée par la fenêtre GuildUpSMB (plus bas)
-- pour le médaillon et la fenêtre GuildUpSMB (rôle, position) : rafraîchit la page si elle est affichée
ns.MajOptions = function() if page and page:IsVisible() then page.Maj() end end

local function Rafraichir()
	ToutRafraichir()
	ns.MajOptions()
end

local function OuvrirSelecteur()
	if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then
		Message("sélecteur indisponible sur ce client, utilise /smb couleur R V B")
		return
	end
	local avant = { r = db.r, g = db.g, b = db.b, a = db.a }
	ColorPickerFrame:SetupColorPickerAndShow({
		r = db.r, g = db.g, b = db.b,
		hasOpacity = true, opacity = db.a,
		swatchFunc = function()
			db.r, db.g, db.b = ColorPickerFrame:GetColorRGB()
			Rafraichir()
		end,
		opacityFunc = function()
			if ColorPickerFrame.GetColorAlpha then db.a = ColorPickerFrame:GetColorAlpha() end
			Rafraichir()
		end,
		cancelFunc = function()
			db.r, db.g, db.b, db.a = avant.r, avant.g, avant.b, avant.a
			Rafraichir()
		end,
	})
end

local ETATS = { auto = true, tank = true, heal = true, dps = true, horscombat = true }

-- /smb diag : décrit la barre de nom de ta cible, pour comprendre pourquoi rien ne s'affiche
local function DiagCollecte(L)
	do
		local lire = LireCVarJeu
		local t = {}
		for _, nom in ipairs({ "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowFriendlyNPCs", "nameplateShowAll", "UnitNameFriendlyPlayerName", "UnitNamePlayerGuild",
			"WorldTextMinSize", "nameplateMinScale", "nameplateMaxScale", "nameplateSelectedScale", "nameplateMaxDistance" }) do
			local ok, v = pcall(lire, nom)
			t[#t + 1] = nom .. "=" .. (ok and tostring(v) or "?")
		end
		L("barres de nom alliées (Maj+V) : " .. table.concat(t, ", "))
		for nom, txt in pairs(ns.essaisCVars or {}) do L("  essai " .. nom .. " : " .. txt) end
		local n = 0
		for _, plaque in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local uf = plaque.UnitFrame
			local unit = uf and uf.unit
			if unit and UnitIsPlayer(unit) and n < 8 then
				n = n + 1
				local okA, a = pcall(uf.GetAlpha, uf)
				local okC, cr, cg, cb = pcall(UnitSelectionColor, unit, true)
				local couleur = "?"
				if okC then
					local okT, txt = pcall(function() return ("%d,%d,%d"):format(cr * 255, cg * 255, cb * 255) end)
					couleur = okT and txt or "secrète"
				end
				L(("  joueur %s : couleur du jeu=%s, guilde=%s, allié=%s, groupe=%s, opacité=%s"):format(
					tostring(UnitName(unit)), couleur, tostring(EstDeMaGuilde(unit)), tostring(UnitIsFriend("player", unit)),
					tostring(UnitInParty(unit) or UnitInRaid(unit) ~= nil),
					okA and tostring(a) or "?"))
			end
		end
	end
	local p = C_NamePlate.GetNamePlateForUnit("target")
	if not p then L("diag : ta cible n'a pas de barre de nom visible"); return end
	local interdit = p.IsForbidden and p:IsForbidden()
	L("diag — plaque : " .. (p:GetName() or "sans nom") .. ", interdite=" .. tostring(interdit))
	if interdit then return end
	local uf = p.UnitFrame
	L("  UnitFrame=" .. tostring(uf and (uf:GetName() or "sans nom")) .. " unit=" .. tostring(uf and uf.unit)
		.. " visible=" .. tostring(uf and uf:IsVisible()))
	L("  name=" .. tostring(uf and uf.name and uf.name:GetObjectType()) .. " healthBar="
		.. tostring(uf and uf.healthBar and uf.healthBar:GetObjectType()) .. " guilde=" .. tostring(EstDeMaGuilde("target")))
	do
		local hb = uf and uf.healthBar
		local f = fondsPlaques[uf]
		local l = f and f.lueur
		local okC, cible = pcall(UnitIsUnit, uf.unit, "target")
		L(("  lueur de cible : option=%s, barre modifiée=%s, ciblé=%s, lueur derrière la bannière affichée=%s"):format(
			tostring(db.lueur), tostring(modifiees[uf] == true), okC and tostring(cible) or "ERREUR",
			tostring(l and l[2] and l[2]:IsShown())))
		local sb = hb and hb.selectedBorder
		if sb then L("  lueur Blizzard (selectedBorder) : affichée=" .. tostring(sb:IsShown()) .. ", visible=" .. tostring(sb:IsVisible())) end
	end
	local cles = {}
	for k, v in pairs(uf or {}) do
		if type(v) == "table" and type(k) == "string" then cles[#cles + 1] = k end
	end
	table.sort(cles)
	L("  clés UnitFrame : " .. table.concat(cles, ", "))
	local enfants = {}
	for _, e in ipairs({ p:GetChildren() }) do
		enfants[#enfants + 1] = (e:GetName() or e:GetObjectType()) .. (e:IsShown() and "" or "(caché)")
	end
	L("  enfants de la plaque : " .. table.concat(enfants, ", "))
	-- contenu de la barre de vie et de son conteneur (pour trouver la bordure)
	local function Decrire(titre, obj)
		if type(obj) ~= "table" or not obj.GetRegions then return end
		local morceaux = {}
		for k, v in pairs(obj) do
			if type(k) == "string" and type(v) == "table" and v.GetObjectType then
				morceaux[#morceaux + 1] = k .. "(" .. v:GetObjectType() .. (v:IsShown() and "" or ",caché") .. ")"
			end
		end
		table.sort(morceaux)
		L("  " .. titre .. " clés : " .. table.concat(morceaux, ", "))
		local regions = {}
		for _, r in ipairs({ obj:GetRegions() }) do
			if r:GetObjectType() == "Texture" and r:IsShown() then
				regions[#regions + 1] = tostring(r:GetAtlas() or r:GetTexture() or "?")
			end
		end
		L("  " .. titre .. " textures visibles : " .. table.concat(regions, ", "))
	end
	if uf then
		Decrire("healthBar", uf.healthBar)
		Decrire("HealthBarsContainer", uf.HealthBarsContainer)
		L("  bordures trouvées : " .. #Bordures(uf))
		local af = uf.AurasFrame
		if af then
			Decrire("AurasFrame", af)
			Decrire("BuffListFrame", af.BuffListFrame)
			Decrire("DebuffListFrame", af.DebuffListFrame)
		else
			L("  AurasFrame : absent")
		end
		-- fonctions de mise en page de Blizzard (pour remettre une barre de nom dans son état d'origine)
		local function Fonctions(titre, obj)
			if type(obj) ~= "table" then return end
			local noms = {}
			for k, v in pairs(obj) do
				if type(v) == "function" and type(k) == "string"
					and (k:find("Layout") or k:find("Anchor") or k:find("Setup") or k:find("Position")
						or k:find("Apply") or k:find("Refresh") or k:find("Update")) then
					noms[#noms + 1] = k
				end
			end
			table.sort(noms)
			L("  " .. titre .. " fonctions : " .. (#noms > 0 and table.concat(noms, ", ") or "aucune"))
		end
		Fonctions("UnitFrame", uf)
		Fonctions("plaque", p)
		Fonctions("AurasFrame", uf.AurasFrame)
		Fonctions("CastBarsContainer", uf.CastBarsContainer)
		Fonctions("castBar", uf.CastBarsContainer and uf.CastBarsContainer.castBar)
		Decrire("CastBarsContainer", uf.CastBarsContainer)
		-- on ne déplace rien sur une barre de nom hors guilde (la mise en page ne s'applique qu'à la guilde)
		local function Tenter(fn)
			if not misesEnPage[uf] then return "non appliqué (pas de la guilde)" end
			local ok, e = pcall(fn, uf)
			return ok and "ok" or ("ERREUR " .. tostring(e))
		end
		L("  mise en page SMB Forever appliquée : " .. tostring(misesEnPage[uf] == true))
		L("  placement de l'incantation : " .. Tenter(PlacerIncantation))
		Decrire("LevelFrame", uf.LevelFrame)
		Decrire("PlayerLevelDiffFrame", uf.PlayerLevelDiffFrame)
		L("  déplacement des auras : " .. Tenter(DeplacerAuras))
		local ok, err = pcall(MajBarre, uf)
		L("  MajBarre : " .. (ok and "ok" or ("ERREUR " .. tostring(err))))
		local f = fondsPlaques[uf]
		if f then
			L("  fond : visible=" .. tostring(f.o:IsVisible()) .. " texture=" .. tostring(f.o:GetTexture()))
		else
			L("  fond : jamais créé")
		end
	end
	L("  hook CompactUnitFrame_UpdateName : " .. tostring(CompactUnitFrame_UpdateName ~= nil))
	local n = 0
	for _ in pairs(rolesConnus) do n = n + 1 end
	L(("  rôles : le mien=%s, cible=%s (%s), rôles reçus de la guilde=%d, spécialisation lisible=%s"):format(
		tostring(MonRole()), tostring(Etat("target")), tostring(NomComplet("target")), n,
		tostring(GetSpecialization ~= nil and GetSpecializationRole ~= nil)))
end

-- Fenêtre avec le texte du diagnostic, déjà sélectionné : Ctrl+C pour copier
local fenetreCopie

local function AfficherCopie(texte)
	if not fenetreCopie then
		-- cadre plat aux couleurs du kit, déplaçable, fermé par Échap
		local UI = ns.UI
		local f = CreateFrame("Frame", "GuildUpCopie", UIParent, "BackdropTemplate")
		UI.Habiller(f, UI.C.fond, UI.C.bordFort)
		f:SetSize(520, 380)
		f:SetPoint("CENTER")
		f:SetFrameStrata("DIALOG")
		f:SetMovable(true)
		f:EnableMouse(true)
		f:SetClampedToScreen(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		tinsert(UISpecialFrames, "GuildUpCopie")
		local titre = UI.Texte(f, "GameFontNormal", UI.C.ors)
		titre:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -12)
		titre:SetText("SMB Forever — diag (Ctrl+C pour copier)")
		local fermer = UI.Fermer(f, function() f:Hide() end, 24)
		fermer:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
		local fond = UI.Cadre(f, UI.C.champ, UI.C.bord)
		fond:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -36)
		fond:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)

		local defile = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
		defile:SetPoint("TOPLEFT", fond, "TOPLEFT", 6, -6)
		defile:SetPoint("BOTTOMRIGHT", fond, "BOTTOMRIGHT", -26, 6)

		local edit = CreateFrame("EditBox", nil, defile)
		edit:SetMultiLine(true)
		edit:SetAutoFocus(false)
		edit:SetFontObject("ChatFontNormal")
		edit:SetTextColor(unpack(UI.C.texte))
		edit:SetWidth(460)
		edit:SetScript("OnEscapePressed", function() f:Hide() end)
		-- le texte ne doit pas être modifié : on le remet si on tape dedans
		edit:SetScript("OnTextChanged", function(self, parUtilisateur)
			if parUtilisateur then self:SetText(f.texte or ""); self:HighlightText() end
		end)
		defile:SetScrollChild(edit)
		f.edit = edit
		fenetreCopie = f
	end
	fenetreCopie.texte = texte
	fenetreCopie:Show()
	fenetreCopie.edit:SetText(texte)
	fenetreCopie.edit:SetFocus()
	fenetreCopie.edit:HighlightText()
end

-- Test pour la future carte de la guilde : la position du joueur est-elle lisible par un addon ?
local function DiagPosition(L)
	L("position (test pour la carte) :")
	if not (C_Map and C_Map.GetBestMapForUnit) then
		L("  C_Map.GetBestMapForUnit : absent")
		return
	end
	local okM, carte = pcall(C_Map.GetBestMapForUnit, "player")
	L("  carte : " .. (okM and tostring(carte) or ("ERREUR " .. tostring(carte))))
	if okM and carte then
		local okI, info = pcall(C_Map.GetMapInfo, carte)
		L("  nom de la carte : " .. tostring(okI and info and info.name))
		local okP, pos = pcall(C_Map.GetPlayerMapPosition, carte, "player")
		if okP and pos then
			local okX, x, y = pcall(pos.GetXY, pos)
			L("  coordonnées : " .. (okX and ("%.4f, %.4f"):format(x or -1, y or -1) or ("ERREUR " .. tostring(x))))
		else
			L("  coordonnées : " .. (okP and "aucune (nil)" or ("ERREUR " .. tostring(pos))))
		end
	end
	local okU, ux, uy, uz, instance = pcall(UnitPosition, "player")
	L("  UnitPosition : " .. (okU and ("%s, %s, instance %s"):format(tostring(ux), tostring(uy), tostring(instance))
		or ("ERREUR " .. tostring(ux))))
	L("  en instance : " .. tostring(IsInInstance and IsInInstance()))
end

local function Diag()
	local lignes = {}
	local function L(s) lignes[#lignes + 1] = s end
	DiagCollecte(L)
	pcall(DiagPosition, L)
	if ns.DiagCarte then
		local ok, err = pcall(ns.DiagCarte, L)
		if not ok then L("carte : ERREUR " .. tostring(err)) end
	end
	for _, d in ipairs({ { "métiers", ns.DiagMetiers }, { "version", ns.DiagVersion }, { "quêtes", ns.DiagQuetes }, { "objectifs", ns.DiagObjectifs },
		{ "événements", ns.DiagEvenements }, { "demandes", ns.DiagDemandes }, { "discord", ns.DiagDiscord }, { "carnet", ns.DiagCarnet }, { "carnet2", ns.DiagCarnet2 }, { "identité", ns.DiagIdentite }, { "habillage", ns.DiagHabillage }, { "gu", ns.DiagGU }, { "layers", ns.DiagLayers }, { "wowdex", ns.DiagWowdex }, { "wowtus", ns.DiagWowtus } }) do
		if d[2] then
			local ok, err = pcall(d[2], L)
			if not ok then L(d[1] .. " : ERREUR " .. tostring(err)) end
		end
	end
	AfficherCopie(table.concat(lignes, "\n"))
end

--------------------------------------------------------------------------------
-- Page Options de la fenêtre GuildUpSMB (/smb options)
--------------------------------------------------------------------------------
-- Des onglets (ONGLETS), chacun fait de cartes, chacune faite de lignes décrites par une table :
--   { genre = "case" | "cases" | "curseur" | "choix" | "puces" | "couleur" | "bouton" | "note" | "libre", texte,
--     aide (infobulle), cle (réglage simple de GuildUpDB) ou lire() / ecrire(valeur), apres(), si() }
-- Ligne[genre] pose les éléments de la ligne et renvoie sa hauteur. Un onglet est monté à sa première
-- ouverture ; p.Maj recale les éléments de l'onglet affiché sur les réglages.

local UI = ns.UI
local C = UI.C
local MARGE, ECART = 16, 12
local HAUT_ONGLETS = 34

-- types de bulles du médaillon (db.notifs[cat] == false : coupées)
local NOTIFS = {
	{ "demandes", "Demandes" }, { "aide", "Aide" }, { "niveaux", "Niveaux" }, { "metiers", "Métiers" },
	{ "evenements", "Événements" }, { "quetes", "Quêtes" }, { "tirages", "Jeux" }, { "sondages", "Sondages" },
	{ "version", "Version" }, { "wowdex", "WoWdex" }, { "cena", "Surprise" }, -- (explosion des montées de niveau, GuildUp_Cena.lua : surprise)
	{ "motus", "WoWTUS" }, -- (le mot du jour proposé au décollage, GuildUp_Wowtus.lua ; clé restée « motus »)
	{ "gu", (ns.Config and ns.Config.cri) and (tostring(ns.Config.cri):upper() .. "!") or "Cri" },
	{ "absence", "Résumé d'absence" }, -- (« Pendant ton absence », GuildUp_Journal.lua)
}
local MES_ROLES = { "auto", "tank", "heal", "dps" }                  -- puces « Mon rôle »
local ROLES_DEBUG = { "auto", "tank", "heal", "dps", "horscombat" }  -- puces « Rôle affiché » (db.role)

-- réglage simple de GuildUpDB (absent : sa valeur par défaut)
local function Lire(cle)
	local v = db[cle]
	if v == nil then v = DEFAUT[cle] end
	return v
end

-- Case d'un réglage rangé dans une table où « false » veut dire coupé et l'absence allumé
-- (db.notifs.demandes, db.infobulles.wowdex, db.souvenirsGenres.N…)
local function CaseCoupable(texte, nomTable, cle, aide, apres)
	return { genre = "case", texte = texte, aide = aide,
		lire = function()
			local t = db[nomTable]
			return not (type(t) == "table" and t[cle] == false)
		end,
		ecrire = function(v)
			if type(db[nomTable]) ~= "table" then db[nomTable] = {} end
			if v then db[nomTable][cle] = nil else db[nomTable][cle] = false end
			if apres then apres() end
		end }
end

-- Case d'un réglage du WoWdex (GuildUpDB.wowdex.alertes / .plaques, que sa page règle aussi)
local function CaseWowdex(texte, cle, aide, apres)
	return { genre = "case", texte = texte, aide = aide,
		lire = function()
			local w = db.wowdex
			return not (type(w) == "table" and w[cle] == false)
		end,
		ecrire = function(v)
			local w = db.wowdex
			if type(w) ~= "table" then return end -- (le WoWdex n'a encore rien noté : rien à régler)
			w[cle] = v and true or false
			if apres then apres() end
		end }
end

local function Pourcent(v) return ("%d %%"):format(math.floor(v * 100 + 0.5)) end
local function Pixels(v) return ("%d px"):format(math.floor(v + 0.5)) end

-- Sélecteur de couleur du jeu : changer(r, v, b) à chaque couleur essayée, et la couleur d'avant si on annule
local function ChoisirCouleur(r, g, b, changer)
	local cp = ColorPickerFrame
	if not cp then
		Message("sélecteur de couleur indisponible sur ce client")
		return
	end
	local function Essayer() changer(cp:GetColorRGB()) end
	local function Annuler() changer(r, g, b) end
	if cp.SetupColorPickerAndShow then
		cp:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false, swatchFunc = Essayer, cancelFunc = Annuler })
	else
		-- (ancien sélecteur : les fonctions se posent sur le cadre)
		cp.func, cp.cancelFunc, cp.opacityFunc, cp.hasOpacity = Essayer, Annuler, nil, false
		if cp.SetColorRGB then cp:SetColorRGB(r, g, b) end
		cp:Hide()
		cp:Show()
	end
end

--------------------------------------------------------------------------------
-- Lignes d'une carte
--------------------------------------------------------------------------------

local Ligne = {}

local function Libelle(carte, x, y, texte)
	local t = UI.Texte(carte, "GameFontHighlight", C.texte)
	t:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y)
	t:SetText(texte)
	return t
end

Ligne.case = function(carte, x, y, largeur, d, o)
	local c = UI.Case(carte, d.texte, function(oui) d.ecrire(oui); o.Appliquer() end)
	c:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y)
	if d.aide then UI.Infobulle(c, d.texte, d.aide) end
	o.Suivre(c, d, function() c:Poser(d.lire() and true or false) end)
	return 26
end

-- plusieurs cases sur d.colonnes colonnes
Ligne.cases = function(carte, x, y, largeur, d, o)
	local n = d.colonnes or 2
	local pas = largeur / n
	for i, e in ipairs(d.cases) do
		o.Preparer(e)
		Ligne.case(carte, x + ((i - 1) % n) * pas, y - math.floor((i - 1) / n) * 26, pas, e, o)
	end
	return math.ceil(#d.cases / n) * 26
end

Ligne.curseur = function(carte, x, y, largeur, d, o)
	local lTexte = d.libelle or 190
	Libelle(carte, x, y - 4, d.texte)
	local c = UI.Curseur(carte, math.max(60, largeur - lTexte - 64), d.min, d.max, d.pas, function(v) d.ecrire(v); o.Appliquer() end)
	c:SetPoint("TOPLEFT", carte, "TOPLEFT", x + lTexte, y - 4)
	if d.format then c.Format = d.format end
	if d.aide then UI.Infobulle(c, d.texte, d.aide) end
	o.Suivre(c, d, function() c:Poser(tonumber(d.lire()) or d.min) end)
	return 30
end

-- liste de choix : d.options = { { valeur, texte }, … } ou une fonction qui la renvoie (relue à chaque Maj)
Ligne.choix = function(carte, x, y, largeur, d, o)
	local lTexte = d.libelle or 150
	Libelle(carte, x, y - 7, d.texte)
	local dynamique = type(d.options) == "function"
	local c = UI.Choix(carte, math.min(280, largeur - lTexte), dynamique and d.options() or d.options,
		function(v) d.ecrire(v); o.Appliquer() end)
	c:SetPoint("TOPLEFT", carte, "TOPLEFT", x + lTexte, y)
	if d.aide then UI.Infobulle(c, d.texte, d.aide) end
	o.Suivre(c, d, function()
		if dynamique then c.options = d.options() end
		c:Poser(d.lire())
	end)
	return 34
end

Ligne.puces = function(carte, x, y, largeur, d, o)
	local lTexte = d.libelle or 100
	Libelle(carte, x, y - 6, d.texte)
	local valeurs, noms = {}, {}
	for i, opt in ipairs(d.options) do valeurs[i], noms[i] = opt[1], opt[2] end
	local p = UI.Puces(carte, noms, function(i) d.ecrire(valeurs[i]); o.Appliquer() end)
	p:SetPoint("TOPLEFT", carte, "TOPLEFT", x + lTexte, y)
	o.Suivre(p, d, function()
		local v, choisi = d.lire(), 1
		for i, valeur in ipairs(valeurs) do if valeur == v then choisi = i end end
		p:Choisir(choisi)
	end)
	return 34
end

-- pastille de couleur (clic : le sélecteur du jeu) ; d.lire() → r, v, b ; d.ecrire(r, v, b) ; d.defaut() facultatif
Ligne.couleur = function(carte, x, y, largeur, d, o)
	local lTexte = d.libelle or 190
	Libelle(carte, x, y - 5, d.texte)
	local b = CreateFrame("Button", nil, carte, "BackdropTemplate")
	UI.Habiller(b, { 1, 1, 1, 1 }, C.bordFort)
	b:SetSize(44, 22)
	b:SetPoint("TOPLEFT", carte, "TOPLEFT", x + lTexte, y - 1)
	b:SetScript("OnClick", function()
		local r, g, bl = d.lire()
		ChoisirCouleur(r, g, bl, function(nr, ng, nb)
			if not (nr and ng and nb) then return end
			d.ecrire(nr, ng, nb)
			o.Appliquer()
		end)
	end)
	if d.aide then UI.Infobulle(b, d.texte, d.aide) end
	if d.defaut then
		local retour = UI.Bouton(carte, d.texteDefaut or "Par défaut", "fantome", 130, 22)
		retour:SetPoint("LEFT", b, "RIGHT", 8, 0)
		retour:SetScript("OnClick", function() d.defaut(); o.Appliquer() end)
	end
	o.Suivre(b, d, function()
		local r, g, bl = d.lire()
		b:SetBackdropColor(r or 1, g or 1, bl or 1, 1)
	end)
	return 30
end

Ligne.bouton = function(carte, x, y, largeur, d, o)
	local b = UI.Bouton(carte, d.texte, d.style or "fantome", d.largeur or 190, 26)
	b:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 2)
	b:SetScript("OnClick", function() d.clic(); o.Appliquer() end)
	if d.aide then UI.Infobulle(b, d.texte, d.aide) end
	return 34
end

-- texte gris sur plusieurs lignes ; d.maj() : texte recalculé à chaque Maj
Ligne.note = function(carte, x, y, largeur, d, o)
	local t = UI.Texte(carte, "GameFontHighlightSmall", C.gris)
	t:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 2)
	t:SetWidth(largeur)
	t:SetWordWrap(true)
	if t.SetJustifyV then t:SetJustifyV("TOP") end
	t:SetText(d.texte or "")
	if d.maj then o.Suivre(t, d, function() t:SetText(d.maj() or "") end) end
	return (d.lignes or 2) * 13 + 8
end

-- bloc fait à la main : d.creer(carte, x, y, largeur, o) renvoie sa hauteur
Ligne.libre = function(carte, x, y, largeur, d, o) return d.creer(carte, x, y, largeur, o) end

-- Une carte : son titre, puis ses lignes empilées ; renvoie la carte et sa hauteur
local function MonterCarte(parent, largeur, def, o)
	local carte = UI.Carte(parent, def.titre)
	if def.compte then carte.compte:SetText(def.compte) end
	local y = -38
	for _, d in ipairs(def.lignes) do
		o.Preparer(d)
		y = y - Ligne[d.genre](carte, 14, y, largeur - 28, d, o)
	end
	local hauteur = -y + 10
	carte:SetSize(largeur, hauteur)
	return carte, hauteur
end

-- Un onglet : ses cartes sur deux colonnes (ou sur toute la largeur : large = true), dans une zone qui
-- défile si jamais elles dépassent. Renvoie { liste, majs, hauteur }.
local function MonterOnglet(p, def)
	local o = { majs = {} }
	o.Appliquer = function()
		ToutRafraichir()
		p.Maj()
	end
	-- recaler() remet l'élément sur son réglage à chaque p.Maj ; d.si() faux : l'élément est grisé
	o.Suivre = function(element, d, recaler)
		o.majs[#o.majs + 1] = function()
			recaler()
			if d and d.si and element then element:SetAlpha(d.si() and 1 or 0.4) end
		end
	end
	-- ligne d'un réglage simple (d.cle) : lecture et écriture toutes faites
	o.Preparer = function(d)
		if d.cle and not d.lire then
			local cle, apres = d.cle, d.apres
			d.lire = function() return Lire(cle) end
			d.ecrire = function(v)
				db[cle] = v
				if apres then apres(v) end
			end
		end
	end
	local liste = UI.Liste(p)
	liste:SetPoint("TOPLEFT", p, "TOPLEFT", MARGE, -(8 + HAUT_ONGLETS + 10))
	liste:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -MARGE + 8, MARGE)
	local largeur = (ns.TAILLE_PAGE and ns.TAILLE_PAGE[1] or 794) - 2 * MARGE
	local demi = (largeur - ECART) / 2
	local yGauche, yDroite = 0, 0
	for _, carteDef in ipairs(def.cartes(o)) do
		if carteDef.large then
			local y = math.max(yGauche, yDroite)
			local carte, h = MonterCarte(liste.contenu, largeur, carteDef, o)
			carte:SetPoint("TOPLEFT", liste.contenu, "TOPLEFT", 0, -y)
			yGauche, yDroite = y + h + ECART, y + h + ECART
		elseif yGauche <= yDroite then
			local carte, h = MonterCarte(liste.contenu, demi, carteDef, o)
			carte:SetPoint("TOPLEFT", liste.contenu, "TOPLEFT", 0, -yGauche)
			yGauche = yGauche + h + ECART
		else
			local carte, h = MonterCarte(liste.contenu, demi, carteDef, o)
			carte:SetPoint("TOPLEFT", liste.contenu, "TOPLEFT", demi + ECART, -yDroite)
			yDroite = yDroite + h + ECART
		end
	end
	return { liste = liste, majs = o.majs, hauteur = math.max(yGauche, yDroite) }
end

--------------------------------------------------------------------------------
-- Blocs faits à la main
--------------------------------------------------------------------------------

-- Moi : pseudo commun à mes personnages (visible seulement au survol), persos, position, rôle
local function BlocMoi(carte, x, y, largeur, o)
	Libelle(carte, x, y - 8, "Pseudo")
	local persos = UI.Bouton(carte, "Persos", "fantome", 70, 28)
	persos:SetPoint("TOPLEFT", carte, "TOPLEFT", x + largeur - 70, y)
	persos:SetScript("OnClick", function(self) if ns.MenuPersos then ns.MenuPersos(self) end end)
	UI.Infobulle(persos, "Mes personnages", "Choisir ton personnage principal parmi tes personnages.")
	local pseudo = UI.Champ(carte, largeur - 64 - 70 - 8, "Nom commun à tes persos")
	pseudo:SetPoint("TOPLEFT", carte, "TOPLEFT", x + 64, y)
	pseudo.saisie:SetMaxLetters(ns.LETTRES_PSEUDO or 16)
	pseudo.saisie:SetScript("OnEscapePressed", function(self) self:SetText(db.pseudo or ""); self:ClearFocus() end)
	-- validé à la perte du focus (Entrée, clic ailleurs) par ns.PoserPseudo (GuildUp_Identite.lua, même
	-- validation que la fenêtre « Complète ton profil ») ; annoncé à la guilde s'il change
	pseudo.SurValider = function(texte)
		if not ns.PoserPseudo then return end
		local nouveau = ns.PoserPseudo(texte)
		pseudo:Ecrire(nouveau or "")
	end
	pseudo.saisie:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Pseudo")
		GameTooltip:AddLine("Un nom commun à tous tes personnages (par exemple « Miko »).", 1, 1, 1, true)
		GameTooltip:AddLine("La guilde le voit seulement au survol de ton nom : partout ailleurs, ton vrai nom reste affiché (pour le courrier et les messages, qui partent toujours au bon personnage).", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	pseudo.saisie:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local note = UI.Texte(carte, "GameFontHighlightSmall", C.gris)
	note:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 36)
	note:SetText("Visible seulement au survol de ton nom.")
	Ligne.case(carte, x, y - 54, largeur, { texte = "Partager ma position avec la guilde",
		lire = function() return db.partagePosition end,
		ecrire = function(v)
			if (db.partagePosition and true or false) ~= v and ns.BasculerPartagePosition then ns.BasculerPartagePosition() end
		end }, o)
	Libelle(carte, x, y - 92, "Mon rôle")
	local roles = UI.Puces(carte, { "Auto", "Tank", "Heal", "DPS" }, function(i)
		local cle = MES_ROLES[i]
		if RoleManuel() ~= cle then
			if ns.ChoisirRole then ns.ChoisirRole(cle) else PoserRoleManuel(cle); Annoncer(true) end
		end
		o.Appliquer()
	end)
	roles:SetPoint("TOPLEFT", carte, "TOPLEFT", x + 78, y - 86)
	local annonce = UI.Texte(carte, "GameFontHighlightSmall", C.gris)
	annonce:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 122)
	o.Suivre(nil, nil, function()
		if not pseudo.saisie:HasFocus() then pseudo:Ecrire(db.pseudo or "") end
		local manuel = RoleManuel() or "auto"
		for i, cle in ipairs(MES_ROLES) do if cle == manuel then roles:Choisir(i) end end
		local r = MonRole()
		annonce:SetText("Annoncé : " .. (r and r:upper() or "inconnu (bannière neutre)")
			.. ((r and manuel == "auto") and " (groupe ou spécialisation)" or ""))
	end)
	return 140
end

-- Aperçu de l'habillage : quelques éléments du kit, recolorés avec lui
local function BlocApercu(carte, x, y, largeur, o)
	local principal = UI.Bouton(carte, "Action", "or", 90, 24)
	principal:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y)
	local second = UI.Bouton(carte, "Secondaire", "fantome", 100, 24)
	second:SetPoint("LEFT", principal, "RIGHT", 8, 0)
	local alerte = UI.Bouton(carte, "À l'aide !", "aide", 90, 24)
	alerte:SetPoint("LEFT", second, "RIGHT", 8, 0)
	local puces = UI.Puces(carte, { "Tout", "Choisi", "Autre" }, function() end)
	puces:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 34)
	puces:Choisir(2)
	local case = UI.Case(carte, "Une case cochée")
	case:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 70)
	case:Poser(true)
	local curseur = UI.Curseur(carte, 110, 0, 10, 1)
	curseur:SetPoint("TOPLEFT", carte, "TOPLEFT", x + 190, y - 72)
	curseur:Poser(6)
	local rangee = UI.Rangee(carte, 40)
	rangee:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 100)
	rangee:SetWidth(largeur)
	rangee:Fort(true)
	local titre = UI.Texte(rangee, "GameFontNormal", C.ors)
	titre:SetPoint("TOPLEFT", rangee, "TOPLEFT", 12, -6)
	titre:SetText("Un élément choisi")
	local sous = UI.Texte(rangee, "GameFontHighlightSmall", C.gris)
	sous:SetPoint("TOPLEFT", titre, "BOTTOMLEFT", 0, -3)
	sous:SetText("avec son texte secondaire")
	return 146
end

-- Debug : essais de l'addon (seulement avec /smb debug)
local function BlocDebug(carte, x, y, largeur, o)
	local h = Ligne.case(carte, x, y, largeur, { texte = "Debug (tous les joueurs = guilde)",
		lire = function() return db.test end, ecrire = function(v) db.test = v end }, o)
	h = h + Ligne.case(carte, x + 20, y - h, largeur, { texte = "Me voir comme un autre membre (test seul)",
		lire = function() return db.testSolo end,
		ecrire = function(v)
			db.testSolo = v
			if v and not db.test then Erreur("Coche aussi « Debug » pour activer le test seul") end
		end }, o)
	h = h + Ligne.case(carte, x + 20, y - h, largeur, { texte = "Bannières de groupe sur tout le monde",
		lire = function() return db.testGroupe end,
		ecrire = function(v)
			db.testGroupe = v
			if v and not db.test then Erreur("Coche aussi « Debug » pour voir les bannières de groupe") end
		end }, o)
	-- forcer la bannière d'un rôle sur tout le monde (remis en Auto à chaque connexion)
	h = h + Ligne.puces(carte, x, y - h - 6, largeur, { texte = "Rôle affiché", libelle = 110,
		options = { { "auto", "Auto" }, { "tank", "Tank" }, { "heal", "Heal" }, { "dps", "DPS" }, { "horscombat", "Neutre" } },
		lire = function()
			for _, cle in ipairs(ROLES_DEBUG) do if db.role == cle then return cle end end
			return "auto"
		end,
		ecrire = function(cle)
			db.role = cle
			if cle ~= "auto" and not db.test then Erreur("Coche aussi « Debug » pour le voir sur tout le monde") end
		end }, o)
	local note = UI.Texte(carte, "GameFontHighlightSmall", C.gris)
	note:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - h - 10)
	note:SetText("Le rôle affiché est remis en Auto à chaque connexion.")
	return h + 28
end

--------------------------------------------------------------------------------
-- Onglets
--------------------------------------------------------------------------------

local function MajReperes() if ns.MajReperes then ns.MajReperes() end end
local function MajCarteMonde() if ns.RedessinerCarte then ns.RedessinerCarte() end end
local function MajHabillage() if ns.AppliquerHabillage then ns.AppliquerHabillage() end end
local function ReperesActifs() return db.reperes ~= false end

local ONGLETS = {}

ONGLETS[1] = { id = "general", nom = "Général", cartes = function()
	return {
		{ titre = "Moi", lignes = { { genre = "libre", creer = BlocMoi } } },
		{ titre = "Fenêtre et médaillon", lignes = {
			{ genre = "case", texte = "Afficher le médaillon SMB Forever",
				aide = "Le bouton rond déplaçable : clic pour ouvrir la fenêtre, clic droit pour le menu rapide. Les bulles s'affichent à côté de lui.",
				lire = function() return ns.BoutonVisible and ns.BoutonVisible() end,
				ecrire = function(v) if ns.BasculerBouton then ns.BasculerBouton(v) end end },
			{ genre = "curseur", texte = "Taille du médaillon", cle = "boutonTaille", min = 0.6, max = 1.8, pas = 0.05,
				apres = function() if ns.MajBouton then ns.MajBouton() end end },
			{ genre = "curseur", texte = "Taille de la fenêtre", min = 0.7, max = 1.6, pas = 0.05,
				aide = "De 0,7 à 1,6 (aussi : /smb taille 1.2). Elle est réduite toute seule si la fenêtre ne tient pas dans l'écran.",
				lire = function() return ns.EchelleInterface and ns.EchelleInterface() or 1.1 end,
				ecrire = function(v) if ns.EchelleInterface then ns.EchelleInterface(v) end end },
			{ genre = "case", texte = "Sons de l'interface (clics, ouverture des fenêtres)", cle = "sons" },
			{ genre = "case", texte = "Ouvrir « Nouveautés » après une mise à jour", cle = "nouveautesAuto",
				aide = "Décochée : la fenêtre ne s'ouvre plus toute seule. /smb nouveautes la montre quand tu veux." },
		} },
	}
end }

ONGLETS[2] = { id = "plaques", nom = "Barres de nom", cartes = function()
	return {
		{ titre = "Bannières de la guilde", compte = "sur les membres de la guilde", lignes = {
			{ genre = "case", texte = "Activer les bannières", cle = "actif", apres = SurActivation,
				aide = "L'interrupteur général de l'affichage en jeu : bannières, repères à l'écran et partage de position." },
			{ genre = "case", texte = "Sur les barres de nom, au-dessus des têtes", cle = "plaques" },
			{ genre = "case", texte = "Sur le cadre de ma cible", cle = "cible" },
			{ genre = "case", texte = "Portraits des joueurs sur les bannières", cle = "medaillons" },
			{ genre = "case", texte = "Lueur derrière la bannière de ma cible", cle = "lueur" },
			{ genre = "case", texte = "Barre de vie colorée selon le rôle", cle = "couleurs" },
			{ genre = "puces", texte = "Style", cle = "style", options = { { "banniere", "Bannière" }, { "degrade", "Dégradé" } } },
			{ genre = "couleur", texte = "Couleur du dégradé", si = function() return db.style == "degrade" end,
				lire = function() return db.r, db.g, db.b end,
				ecrire = function(r, g, b) db.r, db.g, db.b = r, g, b end },
			{ genre = "curseur", texte = "Opacité du dégradé", cle = "a", min = 0.1, max = 1, pas = 0.05, format = Pourcent,
				si = function() return db.style == "degrade" end },
		} },
		{ titre = "Mise en page des barres de nom", compte = "membres de la guilde", lignes = {
			{ genre = "case", texte = "Nom à gauche, au-dessus de la barre de vie", cle = "nomGauche" },
			{ genre = "case", texte = "Barre d'incantation au-dessus du nom", cle = "incantationHaut",
				aide = "Décochée : /reload pour la remettre à sa place d'origine." },
			{ genre = "case", texte = "Améliorations sous la barre de vie", cle = "aurasSous" },
			{ genre = "case", texte = "Nom et guilde des joueurs alliés toujours affichés", cle = "nomsAllies", apres = SurActivation,
				aide = "Affiche les barres de nom alliées en permanence ; hors guilde et hors groupe : le nom et la guilde seulement." },
		} },
		{ titre = "Marques sur les ennemis", lignes = {
			{ genre = "case", texte = "« ! » sur les ennemis de quête", cle = "objectifsPlaques",
				aide = "Jaune : pour moi ; bleu : pour un membre de mon groupe ; vert : pour les deux.",
				apres = function() if ns.MajObjectifsPlaques then ns.MajObjectifsPlaques() end end },
			CaseWowdex("Losange sur les rares à capturer et les monstres pistés", "plaques", nil,
				function() if ns.MajPlaquesWowdex then ns.MajPlaquesWowdex() end end),
		} },
	}
end }

ONGLETS[3] = { id = "reperes", nom = "Repères", cartes = function()
	local CFG = ns.Config or {}
	local UNITE = (GetLocale() == "enUS" or GetLocale() == "enGB") and "yd" or "m"
	local function Distance(v) return ("%d %s"):format(math.floor(v + 0.5), UNITE) end
	-- (réglages sans valeur par défaut ici : celle de GuildUp_Config.lua, que chacun peut changer pour lui)
	local function Guilde(cle, texte, min, max, pas, guilde, format, aide)
		return { genre = "curseur", texte = texte, min = min, max = max, pas = pas, format = format, aide = aide,
			lire = function() return tonumber(db[cle]) or guilde end,
			ecrire = function(v) db[cle] = v; MajReperes() end }
	end
	return {
		{ titre = "Portraits au bord de l'écran", compte = "membres de ma carte", lignes = {
			{ genre = "case", texte = "Afficher les membres de ma zone sur le tour de l'écran", cle = "reperes", apres = MajReperes },
			{ genre = "curseur", texte = "Taille des portraits", cle = "reperesTaille", min = 24, max = 96, pas = 2, format = Pixels,
				apres = MajReperes, si = ReperesActifs },
			{ genre = "puces", texte = "Image", cle = "reperesImage", apres = MajReperes, si = ReperesActifs,
				options = { { "portrait", "Portrait" }, { "classe", "Icône de classe" } } },
			{ genre = "puces", texte = "Anneau", cle = "reperesCadre", apres = MajReperes, si = ReperesActifs,
				options = { { "aucun", "Aucun" }, { "classe", "Classe" }, { "role", "Rôle" }, { "accent", "Habillage" } } },
			{ genre = "cases", colonnes = 2, cases = {
				{ texte = "Nom", cle = "reperesNom", apres = MajReperes, si = ReperesActifs },
				{ texte = "Distance", cle = "reperesDistance", apres = MajReperes, si = ReperesActifs },
				{ texte = "Flèches hors du champ de vision", cle = "reperesFleches", apres = MajReperes, si = ReperesActifs },
			} },
			{ genre = "curseur", texte = "Taille du texte", cle = "reperesTexte", min = 0.7, max = 1.6, pas = 0.05, format = Pourcent,
				apres = MajReperes, si = ReperesActifs },
			{ genre = "curseur", texte = "Opacité", cle = "reperesOpacite", min = 0.3, max = 1, pas = 0.05, format = Pourcent,
				apres = MajReperes, si = ReperesActifs },
			{ genre = "bouton", texte = "Aperçu (8 secondes)", largeur = 170,
				aide = "Montre quatre faux repères à ton image (en haut, sur les côtés, en bas) pour régler l'apparence sans attendre qu'un membre passe sur ta carte.",
				clic = function() if ns.ApercuReperes then ns.ApercuReperes(8) end end },
		} },
		{ titre = "Quand les afficher", lignes = {
			{ genre = "choix", texte = "Qui", cle = "reperesQui", apres = MajReperes, si = ReperesActifs,
				options = { { "tous", "Tous les membres de ma carte" }, { "groupe", "Mon groupe seulement" }, { "horsGroupe", "Hors de mon groupe" } } },
			{ genre = "choix", texte = "Touche", cle = "reperesTouche", apres = MajReperes, si = ReperesActifs,
				aide = "Les repères peuvent ne s'afficher que tant que tu tiens une touche.",
				options = { { "toujours", "Toujours affichés" }, { "alt", "En tenant Alt" }, { "ctrl", "En tenant Ctrl" }, { "maj", "En tenant Maj" } } },
			{ genre = "cases", colonnes = 2, cases = {
				{ texte = "En combat", cle = "reperesCombat", apres = MajReperes, si = ReperesActifs },
				{ texte = "En ville (zone de repos)", cle = "reperesRepos", apres = MajReperes, si = ReperesActifs },
				{ texte = "En vol (griffon)", cle = "reperesVol", apres = MajReperes, si = ReperesActifs },
				{ texte = "Membres derrière moi", cle = "reperesDerriere", apres = MajReperes, si = ReperesActifs },
				{ texte = "Membres sur un autre layer", cle = "reperesAutreLayer", apres = MajReperes, si = ReperesActifs },
			} },
			{ genre = "note", lignes = 2, texte = "Une case décochée cache les repères dans cette situation. Le fil d'Ariane (« Suivre sa trace ») reste toujours affiché." },
		} },
		{ titre = "Distances et place", lignes = {
			Guilde("distanceMinReperes", "À partir de", 0, 500, 10, tonumber(CFG.distanceMinReperes) or 100, Distance,
				"Un membre plus proche que cette distance n'a pas de repère : tu le vois déjà en jeu. 0 : toujours un repère."),
			{ genre = "curseur", texte = "Jusqu'à", cle = "reperesDistanceMax", min = 0, max = 3000, pas = 50, apres = MajReperes,
				format = function(v) return v <= 0 and "illimité" or Distance(v) end,
				aide = "Un membre plus loin que cette distance n'a pas de repère. Tout à gauche : sans limite." },
			{ genre = "curseur", texte = "Nombre de repères au plus", cle = "reperesMax", min = 1, max = 25, pas = 1, apres = MajReperes,
				format = function(v) return ("%d"):format(math.floor(v + 0.5)) end,
				aide = "Quand il y a plus de membres que ça sur ta carte, seuls les plus proches ont un repère." },
			Guilde("hautReperes", "Repères du haut", 10, 200, 2, tonumber(CFG.hautReperes) or 34, Pixels,
				"Distance entre le haut de l'écran et les repères des membres qui sont devant toi."),
			Guilde("basReperes", "Repères du bas", 60, 400, 5, tonumber(CFG.basReperes) or 150, Pixels,
				"Distance entre le bas de l'écran et les repères des membres qui sont derrière toi (au-dessus de tes barres d'action)."),
		} },
	}
end }

ONGLETS[4] = { id = "carte", nom = "Carte", cartes = function()
	local CFG = ns.Config or {}
	local function SouvenirsAffiches() return db.souvenirsCarte ~= false end
	local function Genre(texte, cle)
		local d = CaseCoupable(texte, "souvenirsGenres", cle, nil, MajCarteMonde)
		d.si = SouvenirsAffiches
		return d
	end
	return {
		{ titre = "Membres de la guilde", compte = "carte du monde", lignes = {
			{ genre = "case", texte = "Afficher les membres sur la carte du monde", cle = "membresCarte", apres = MajCarteMonde,
				aide = "Les membres qui partagent leur position. Décochée : ils n'apparaissent plus sur ta carte (tu continues de partager la tienne, si tu l'as choisi)." },
			{ genre = "case", texte = "Leur portrait (sinon un point de la couleur de la classe)", cle = "portraitsCarte", apres = MajCarteMonde,
				si = function() return db.membresCarte ~= false end },
			{ genre = "curseur", texte = "Taille", min = 8, max = 40, pas = 1, format = Pixels,
				aide = "Taille du point des membres sur la carte du monde (leur portrait est un peu plus grand).",
				si = function() return db.membresCarte ~= false end,
				lire = function() return ns.TaillePointCarte and ns.TaillePointCarte() or (tonumber(CFG.taillePointCarte) or 16) end,
				ecrire = function(v) db.taillePointCarte = v; MajCarteMonde() end },
		} },
		{ titre = "Souvenirs de la guilde", compte = "les grands moments, là où ils sont arrivés", lignes = {
			{ genre = "case", texte = "Afficher les souvenirs sur la carte du monde", cle = "souvenirsCarte", apres = MajCarteMonde,
				aide = "Un anneau de couleur à l'endroit où un membre a atteint un niveau rond, appris un métier, passé un palier ou gagné un tirage. Aussi : /smb souvenirs." },
			{ genre = "cases", colonnes = 3, cases = {
				Genre("|cffffd100Niveaux|r", "N"), Genre("|cffff9933Métiers|r", "M"), Genre("|cffb070ffTirages|r", "T"),
			} },
			{ genre = "choix", texte = "Ancienneté", cle = "souvenirsAge", apres = MajCarteMonde, si = SouvenirsAffiches,
				options = { { 0, "Tous les souvenirs" }, { 7, "Les 7 derniers jours" }, { 30, "Les 30 derniers jours" }, { 90, "Les 90 derniers jours" } } },
			{ genre = "note", lignes = 2, texte = "Les souvenirs cachés ne sont pas effacés : ils reviennent dès que tu recoches la case." },
		} },
	}
end }

ONGLETS[5] = { id = "bulles", nom = "Bulles", cartes = function()
	local cases = {}
	for _, n in ipairs(NOTIFS) do cases[#cases + 1] = CaseCoupable(n[2], "notifs", n[1]) end
	cases[#cases + 1] = CaseWowdex("Rare en vue", "alertes", "L'alerte du WoWdex quand un rare que tu n'as pas capturé, ou un monstre que tu pistes, est en vue.")
	cases[#cases + 1] = { genre = "case", texte = "Annonces de guilde",
		aide = "Les bulles d'annonce de la guilde (montées de niveau, métiers, paliers) et le résumé d'absence. Aussi : /smb annonces.",
		lire = function() return db.annoncesGuilde ~= false end,
		ecrire = function(v) if v then db.annoncesGuilde = nil else db.annoncesGuilde = false end end }
	return {
		{ titre = "Types de bulles", compte = "bulles du médaillon", large = true, lignes = {
			{ genre = "cases", colonnes = 5, cases = cases },
		} },
		{ titre = "Ne pas déranger", lignes = {
			{ genre = "case", texte = "Ne pas déranger (coupe toutes les bulles)",
				aide = "La guilde voit une lune devant ton nom. À la sortie du mode, un message te dit ce qui est passé. Aussi : /smb calme 30 (pour 30 minutes).",
				lire = function() return ns.NePasDeranger and ns.NePasDeranger() end,
				ecrire = function(v) if ns.BasculerCalme then ns.BasculerCalme(v and true or false) end end },
			{ genre = "case", texte = "Suivre le /dnd du jeu",
				lire = function() return db.calmeSuitDnd ~= false end,
				ecrire = function(v) if v then db.calmeSuitDnd = nil else db.calmeSuitDnd = false end end },
		} },
		{ titre = "Apparence des bulles", lignes = {
			{ genre = "curseur", texte = "Durée d'affichage", cle = "bullesDuree", min = 4, max = 30, pas = 1,
				format = function(v) return ("%d s"):format(math.floor(v + 0.5)) end },
			{ genre = "curseur", texte = "Taille", cle = "bullesTaille", min = 0.8, max = 1.8, pas = 0.05 },
			{ genre = "choix", texte = "Place", cle = "bullesPlace",
				options = { { "medaillon", "À côté du médaillon" }, { "hautDroite", "En haut à droite de l'écran" },
					{ "haut", "En haut, au centre" }, { "bas", "En bas, au centre" } } },
			{ genre = "case", texte = "Son à l'arrivée d'une bulle", cle = "bullesSon" },
			{ genre = "bouton", texte = "Essayer une bulle", largeur = 170,
				clic = function()
					if ns.Notifier then ns.Notifier(nil, "SMB Forever", "Voici une bulle d'essai. Clic : la fermer.", nil, function() end) end
				end },
		} },
	}
end }

ONGLETS[6] = { id = "infobulles", nom = "Infobulles", cartes = function()
	return {
		{ titre = "Dans les infobulles du jeu", compte = "ce que l'addon y ajoute", lignes = {
			CaseCoupable("Pseudo et personnages des membres survolés", "infobulles", "identite"),
			CaseCoupable("WoWdex sur les monstres (numéro, capturé, à capturer)", "infobulles", "wowdex"),
			CaseCoupable("« Untel demande cet objet » sur les objets", "infobulles", "demandes"),
			CaseCoupable("Rappel « Alt + clic : encyclopédie » sur les objets", "infobulles", "encyclo"),
			{ genre = "case", texte = "Alt + clic sur un objet ouvre l'encyclopédie", cle = "altClic",
				aide = "Décochée : Alt + clic ne fait plus rien, et le rappel disparaît des infobulles. /smb encyclo ouvre toujours l'encyclopédie." },
		} },
		{ titre = "Infobulles de l'addon", lignes = {
			{ genre = "case", texte = "Infobulles d'aide sur les boutons et les réglages", cle = "infobullesAide" },
			{ genre = "puces", texte = "Style", cle = "infobullesStyle", si = function() return db.infobullesAide ~= false end,
				options = { { "jeu", "Celui du jeu" }, { "addon", "Celui de l'habillage" } } },
			{ genre = "note", lignes = 3, texte = "Le style ne concerne que les infobulles d'aide (un titre et un texte). Celles des objets, des membres et des monstres restent les infobulles du jeu." },
		} },
	}
end }

ONGLETS[7] = { id = "apparence", nom = "Apparence", cartes = function()
	return {
		{ titre = "Habillage", lignes = {
			{ genre = "choix", texte = "Habillage", libelle = 120,
				options = function()
					local t = {}
					for _, h in ipairs(ns.Habillages and ns.Habillages() or {}) do
						t[#t + 1] = { h.id, h.nom .. ((not h.integre) and (" |cff9c9380(" .. (h.auteur and ("par " .. h.auteur) or "autre addon") .. ")|r") or "") }
					end
					return t
				end,
				lire = function() return ns.HabillageActif and ns.HabillageActif() or "smb" end,
				ecrire = function(v) if ns.ChoisirHabillage then ns.ChoisirHabillage(v) end end },
			{ genre = "couleur", texte = "Couleur d'accent", libelle = 120, texteDefaut = "Celle de l'habillage",
				aide = "La couleur des titres, des boutons et des éléments choisis. Elle remplace celle de l'habillage, quel qu'il soit.",
				lire = function() return C.orFonce[1], C.orFonce[2], C.orFonce[3] end,
				ecrire = function(r, g, b) db.accent = { r, g, b }; MajHabillage() end,
				defaut = function() db.accent = nil; MajHabillage() end },
			{ genre = "curseur", texte = "Opacité du fond", libelle = 120, min = 0.5, max = 1, pas = 0.02, format = Pourcent,
				aide = "L'opacité du fond de la fenêtre. Elle remplace celle de l'habillage, quel qu'il soit.",
				lire = function() return C.fond[4] end,
				ecrire = function(v) db.opaciteFenetre = v; MajHabillage() end },
			{ genre = "note", lignes = 3, texte = "Le changement se voit tout de suite, mais quelques éléments déjà affichés gardent leurs anciennes couleurs jusqu'au rechargement de l'interface." },
			{ genre = "bouton", texte = "Recharger l'interface", largeur = 170,
				clic = function()
					local recharger = (C_UI and C_UI.Reload) or ReloadUI
					if recharger then recharger() end
				end },
		} },
		{ titre = "Aperçu", lignes = { { genre = "libre", creer = BlocApercu } } },
		{ titre = "Habillages d'autres addons", large = true, lignes = {
			{ genre = "note", lignes = 3,
				maj = function()
					local autres = {}
					for _, h in ipairs(ns.Habillages and ns.Habillages() or {}) do
						if not h.integre then autres[#autres + 1] = h.nom end
					end
					return "Un autre addon peut ajouter son habillage à la liste (couleurs, textures des cadres, retouches élément par élément) avec GuildUpSMB.AjouterHabillage : le README l'explique, avec un exemple prêt à copier dans exemples/. "
						.. (#autres > 0 and ("Installés : " .. table.concat(autres, ", ") .. ".") or "Aucun n'est installé pour l'instant.")
				end },
		} },
	}
end }

ONGLETS[8] = { id = "debug", nom = "Debug", cartes = function()
	return {
		{ titre = "Debug", compte = "/smb debug pour cacher", large = true, lignes = { { genre = "libre", creer = BlocDebug } } },
	}
end }

local function CreerPage(parent)
	local p = CreateFrame("Frame", nil, parent)
	p:SetAllPoints()
	local noms = {}
	for i, def in ipairs(ONGLETS) do noms[i] = def.nom end
	local montes = {} -- [i] = { liste, majs, hauteur } : un onglet est monté à sa première ouverture
	local actif = 1
	local barre

	p.Maj = function()
		if not ns.DB() then return end
		-- l'onglet Debug : seulement avec /smb debug
		local avecDebug = db.afficherDebug and true or false
		barre.boutons[#ONGLETS]:SetShown(avecDebug)
		if not avecDebug and actif == #ONGLETS then
			p.Ouvrir(1)
			return
		end
		local m = montes[actif]
		if not m then return end
		for _, recaler in ipairs(m.majs) do recaler() end
		m.liste:Hauteur(m.hauteur)
	end
	-- p.Ouvrir(onglet) : son identifiant (« apparence », « reperes »…) ou son rang
	p.Ouvrir = function(onglet)
		for i, def in ipairs(ONGLETS) do
			if def.id == onglet or i == onglet then
				actif = i
				if not montes[i] then montes[i] = MonterOnglet(p, def) end
				for j, m in pairs(montes) do m.liste:SetShown(j == i) end
				barre:Choisir(i)
				p.Maj()
				return
			end
		end
	end
	barre = UI.Onglets(p, noms, p.Ouvrir)
	barre:SetPoint("TOPLEFT", p, "TOPLEFT", MARGE, -8)
	barre:SetPoint("TOPRIGHT", p, "TOPRIGHT", -MARGE, -8)
	-- Réinitialiser : seulement les réglages, quel que soit l'onglet
	local reset = UI.Bouton(p, "Réinitialiser les réglages", "fantome", 190, 24)
	reset:SetPoint("TOPRIGHT", p, "TOPRIGHT", -MARGE, -12)
	reset:SetScript("OnClick", function()
		ReinitialiserReglages()
		ToutRafraichir()
		p.Maj()
	end)
	UI.Infobulle(reset, "Réinitialiser les réglages", "Remet tous les réglages de cette page par défaut. Tes demandes, ton profil et tes données sont gardés.")
	page = p
	p.Ouvrir(1)
	return p
end
if ns.AjouterPage then ns.AjouterPage("options", CreerPage) end

-- ns.OuvrirOptions(onglet) : onglet = "general", "plaques", "reperes", "carte", "bulles", "infobulles", "apparence"
ns.OuvrirOptions = function(onglet)
	if not ns.OuvrirInterface then return end
	if onglet then ns.OuvrirInterface("options", onglet) else ns.OuvrirInterface("options") end
end
-- (menu de la fenêtre GuildUpSMB, menu rapide du médaillon, /smb options) : ferme la fenêtre si elle
-- est déjà sur la page Options
ns.BasculerOptions = function()
	if ns.PageInterface and ns.PageInterface() == "options" then
		if ns.BasculerInterface then ns.BasculerInterface() end
	else
		ns.OuvrirOptions()
	end
end


SLASH_GUILDUP1 = "/smb"
SLASH_GUILDUP2 = "/guildup"
SlashCmdList.GUILDUP = function(msg)
	local cmd, reste = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if cmd == "on" then
		db.actif = true; Message("activé"); SurActivation()
	elseif cmd == "off" then
		db.actif = false; Message("désactivé"); SurActivation()
	elseif cmd == "plaques" then
		db.plaques = not db.plaques; Message("barres de nom : " .. OuiNon(db.plaques))
	elseif cmd == "cible" then
		db.cible = not db.cible; Message("cadre de cible : " .. OuiNon(db.cible))
	elseif cmd == "cast" then
		db.incantationHaut = not db.incantationHaut
		Message("barre d'incantation au-dessus du nom : " .. OuiNon(db.incantationHaut)
			.. (db.incantationHaut and "" or " (/reload pour la remettre à sa place)"))
	elseif cmd == "metiers" or cmd == "métiers" or cmd == "metier" then
		if ns.BasculerMetiers then ns.BasculerMetiers() end
		return
	elseif cmd == "encyclo" or cmd == "encyclopedie" or cmd == "encyclopédie" then
		local fi = ns.FicheCadre and ns.FicheCadre()
		if fi and fi:IsShown() then fi:Hide() elseif ns.OuvrirFiche then ns.OuvrirFiche(nil) end
		return
	elseif cmd == "biere" or cmd == "bière" or cmd == "gu" then
		-- même réglage que la case du cri de guilde dans les notifications du volet
		if type(db.notifs) ~= "table" then db.notifs = {} end
		db.notifs.gu = (db.notifs.gu == false) and nil or false
		db.emoteGU = nil
		Message(db.notifs.gu == false and "chope du cri de guilde coupée." or "chope du cri de guilde activée.")
		return
	elseif cmd == "items" or cmd == "crafts" or cmd == "craft" then
		if ns.BasculerArtisanat then ns.BasculerArtisanat(2) end
		return
	elseif cmd == "sos" then
		if ns.DemanderAide then ns.DemanderAide() end
		return
	elseif cmd == "habillage" or cmd == "apparence" or cmd == "skin" or cmd == "theme" or cmd == "thème" then
		-- sans rien : l'onglet Apparence ; avec un nom (identifiant ou début du nom affiché) : cet habillage
		if reste == "" then ns.OuvrirOptions("apparence"); return end
		local liste, trouve = ns.Habillages and ns.Habillages() or {}, nil
		for _, h in ipairs(liste) do
			if h.id:lower() == reste then trouve = h end
		end
		for _, h in ipairs(liste) do
			if not trouve and ns.Simplifier(h.nom):find(ns.Simplifier(reste), 1, true) == 1 then trouve = h end
		end
		if trouve and ns.ChoisirHabillage and ns.ChoisirHabillage(trouve.id) then
			Message("habillage : " .. trouve.nom .. " (/reload pour que tout suive)")
		else
			local noms = {}
			for _, h in ipairs(liste) do noms[#noms + 1] = h.id end
			Message("habillages : " .. table.concat(noms, ", ") .. " (ex. /smb habillage nuit)")
		end
		return
	elseif cmd == "wowdex" or cmd == "dex" or cmd == "bestiaire" then
		if ns.OuvrirInterface then ns.OuvrirInterface("wowdex") end
		return
	elseif cmd == "stats" or cmd == "statistiques" or cmd == "presence" or cmd == "présence" then
		if ns.OuvrirInterface then ns.OuvrirInterface("stats") end
		return
	elseif cmd == "activite" or cmd == "activité" or cmd == "fil" or cmd == "podium" then
		if ns.OuvrirInterface then ns.OuvrirInterface("activite") end
		return
	elseif cmd == "roll" or cmd == "tirage" then
		-- (la saisie d'origine : « reste » est en minuscules, ce qui abîmerait un lien d'objet)
		if ns.Tirage then ns.Tirage(((msg or ""):match("^%s*%S+%s*(.-)%s*$"))) end
		return
	elseif cmd == "cena" or cmd == "explosion" then
		if ns.EssaiExplosion then ns.EssaiExplosion(((msg or ""):match("^%s*%S+%s*(.-)%s*$"))) end
		return
	elseif cmd == "aide" or cmd == "commandes" or cmd == "help" then
		if ns.OuvrirInterface then ns.OuvrirInterface("aide") end
		return
	elseif cmd == "calme" or cmd == "dnd" or cmd == "npd" then
		if ns.BasculerCalme then ns.BasculerCalme(nil, tonumber(reste)) end
		return
	elseif cmd == "layer" or cmd == "layers" then
		if ns.MontrerLayer then ns.MontrerLayer() end
		return
	elseif cmd == "souvenirs" or cmd == "souvenir" then
		if ns.BasculerSouvenirs then ns.BasculerSouvenirs() end
		return
	elseif cmd == "sondage" or cmd == "sondages" or cmd == "vote" then
		if ns.Sondage then ns.Sondage() end
		return
	elseif cmd == "nouveautes" or cmd == "nouveautés" or cmd == "notes" then
		if ns.MontrerNouveautes then ns.MontrerNouveautes() end
		return
	elseif cmd == "demandes" or cmd == "demande" or cmd == "dons" or cmd == "besoins" then
		if ns.OuvrirDemandes then ns.OuvrirDemandes() end
		return
	elseif cmd == "bizkit" or cmd == "des" or cmd == "dés" then
		if ns.MontrerBizkit then ns.MontrerBizkit() end
		return
	elseif cmd == "wowtus" or cmd == "motus" or cmd == "mot" then
		if ns.MontrerWowtus then ns.MontrerWowtus() end
		return
	elseif cmd == "jeux" or cmd == "jeu" then
		if ns.OuvrirInterface then ns.OuvrirInterface("jeux") end
		return
	elseif cmd == "quetes" or cmd == "quêtes" then
		if ns.BasculerQuetes then ns.BasculerQuetes() end
		return
	elseif cmd == "evenements" or cmd == "événements" or cmd == "events" then
		if ns.BasculerEvenements then ns.BasculerEvenements() end
		return
	elseif cmd == "annonces" then
		db.annoncesGuilde = (db.annoncesGuilde == false)
		Message("annonces de la guilde en bulle (niveaux, métiers) : " .. OuiNon(db.annoncesGuilde))
	elseif cmd == "bouton" or cmd == "barre" then
		local visible = ns.BasculerBouton and ns.BasculerBouton()
		Message("médaillon SMB Forever : " .. OuiNon(visible))
	elseif cmd == "diag" then
		Diag(); return
	elseif cmd == "debug" then
		db.afficherDebug = not db.afficherDebug or nil
		if not db.afficherDebug then db.test, db.testSolo, db.testGroupe = false, false, false end
		Message("partie Debug de la page Options : " .. OuiNon(db.afficherDebug))
		ns.MajOptions()
		return
	elseif cmd == "entree" or cmd == "entrée" then
		if not ns.EnregistrerEntree then return end
		local ok, err = ns.EnregistrerEntree(reste)
		Message(ok and ("entrée notée : " .. ok) or (err or "?"))
		return
	elseif cmd == "couleurs" then
		db.couleurs = not db.couleurs; Message("couleurs selon le rôle : " .. OuiNon(db.couleurs))
	elseif cmd == "noms" then
		db.nomsAllies = not db.nomsAllies
		Message("noms et guilde des joueurs alliés toujours affichés : " .. OuiNon(db.nomsAllies))
		SurActivation()
	elseif cmd == "auras" then
		db.aurasSous = not db.aurasSous; Message("améliorations sous la barre : " .. OuiNon(db.aurasSous))
	elseif cmd == "objectifs" or cmd == "quetes!" then
		db.objectifsPlaques = (db.objectifsPlaques == false)
		Message("« ! » sur les ennemis de quête : " .. OuiNon(db.objectifsPlaques))
		if ns.MajObjectifsPlaques then ns.MajObjectifsPlaques() end
	elseif cmd == "medaillons" or cmd == "médaillons" or cmd == "portraits" then
		db.medaillons = (db.medaillons == false)
		Message("portraits des joueurs sur les bannières : " .. OuiNon(db.medaillons))
	elseif cmd == "taille" then
		local e = tonumber((((reste or ""):gsub(",", "."))))
		if e and ns.EchelleInterface then
			e = ns.EchelleInterface(e)
		elseif ns.EchelleInterface then
			Message("ex. /smb taille 1.2 (de 0.7 à 1.6)")
			e = ns.EchelleInterface()
		end
		Message(("taille de la fenêtre SMB Forever : %.2f"):format(e or 1.1))
		ns.MajOptions()
		return
	elseif cmd == "reperes" or cmd == "repères" or cmd == "hud" then
		db.reperes = (db.reperes == false)
		Message("membres de ta zone à l'écran : " .. OuiNon(db.reperes))
	elseif cmd == "lueur" then
		db.lueur = not db.lueur; Message("lueur jaune de sélection : " .. OuiNon(db.lueur))
	elseif cmd == "style" then
		if reste ~= "banniere" and reste ~= "degrade" then Message("ex. /smb style banniere"); return end
		db.style = reste; Message("style : " .. reste)
	elseif cmd == "role" then
		if not ETATS[reste] then Message("ex. /smb role tank (ou auto)"); return end
		db.role = reste; Message("rôle : " .. reste)
	elseif cmd == "couleur" then
		local r, g, b = reste:match("^([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)$")
		r, g, b = tonumber(r), tonumber(g), tonumber(b)
		if not (r and g and b) then
			OuvrirSelecteur(); return
		end
		if r > 1 or g > 1 or b > 1 then r, g, b = r / 255, g / 255, b / 255 end
		db.r, db.g, db.b = math.min(r, 1), math.min(g, 1), math.min(b, 1)
		Message(("couleur : %.2f %.2f %.2f"):format(db.r, db.g, db.b))
	elseif cmd == "opacite" or cmd == "opacité" then
		local a = tonumber(reste)
		if not a then Message("ex. /smb opacite 0.8"); return end
		db.a = math.max(0, math.min(a, 1)); Message(("opacité : %.2f"):format(db.a))
	elseif cmd == "reset" then
		ReinitialiserReglages()
		Message("réglages par défaut (tes demandes et ton profil sont gardés)")
	else
		if cmd == "" then
			if ns.BasculerInterface then ns.BasculerInterface() else ns.BasculerOptions() end
		elseif cmd == "options" or cmd == "reglages" or cmd == "réglages" then
			ns.BasculerOptions()
		else
			Aide()
		end
		return
	end
	ToutRafraichir()
	ns.MajOptions()
end
