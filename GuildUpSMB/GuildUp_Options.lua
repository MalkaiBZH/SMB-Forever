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
--   Bulles         une case par type de bulle, ne pas déranger, durée, taille et son des bulles, bulle à
--                  déplacer à la souris et son point d'ancrage (GuildUp_Bouton.lua)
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
	"accent", "opaciteFenetre", "infobulles", "souvenirsGenres", "calmeSuitDnd", "bullesPos", "bullesPlace", -- (7.11.0 : couleur d'accent et opacité du fond, à défaut celles de l'habillage ; lignes d'infobulles ; genres de souvenirs ; 7.11.1 : place de la bulle)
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
	print("  /smb semaine — l'objectif de la semaine de la guilde, et où on en est")
	print("  /smb instances — historique des donjons et raids faits en guilde, avec leur butin")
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
		{ "événements", ns.DiagEvenements }, { "demandes", ns.DiagDemandes }, { "discord", ns.DiagDiscord }, { "carnet", ns.DiagCarnet }, { "carnet2", ns.DiagCarnet2 }, { "identité", ns.DiagIdentite }, { "habillage", ns.DiagHabillage }, { "gu", ns.DiagGU }, { "layers", ns.DiagLayers }, { "wowdex", ns.DiagWowdex }, { "wowtus", ns.DiagWowtus }, { "instances", ns.DiagInstances }, { "semaine", ns.DiagSemaine } }) do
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
-- Chaque réglage a son infobulle (aide), en phrases complètes : voir la règle au-dessus de ONGLETS.

local UI = ns.UI
local C = UI.C
local MARGE, ECART = 16, 12
local HAUT_ONGLETS = 34

-- types de bulles du médaillon (db.notifs[cat] == false : coupées)
local NOTIFS = {
	{ "demandes", "Demandes" }, { "aide", "Aide" }, { "niveaux", "Niveaux" }, { "metiers", "Métiers" },
	{ "evenements", "Événements" }, { "quetes", "Quêtes" }, { "tirages", "Jeux" }, { "sondages", "Sondages" },
	{ "version", "Version" }, { "wowdex", "WoWdex" }, { "cena", "Fête des niveaux" }, -- (explosion des montées de niveau, GuildUp_Cena.lua)
	{ "motus", "WoWTUS" }, -- (le mot du jour proposé au décollage, GuildUp_Wowtus.lua ; clé restée « motus »)
	{ "gu", (ns.Config and ns.Config.cri) and (tostring(ns.Config.cri):upper() .. "!") or "Cri" },
	{ "absence", "Résumé d'absence" }, -- (« Pendant ton absence », GuildUp_Journal.lua)
	{ "semaine", "Objectif de la semaine" }, -- (GuildUp_Semaine.lua)
	{ "reperes", "Fil d'Ariane" }, -- (« Suivre sa trace », GuildUp_Reperes.lua)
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

-- Zone invisible posée sur le libellé d'une ligne : elle porte son infobulle (un texte ne capte pas la souris)
local function ZoneAide(carte, x, y, largeur, hauteur, d)
	if not d.aide then return end
	local z = CreateFrame("Frame", nil, carte)
	z:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y)
	z:SetSize(largeur, hauteur)
	z:EnableMouse(true)
	UI.Infobulle(z, d.texte, d.aide)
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
	ZoneAide(carte, x, y, lTexte - 8, 24, d)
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
	ZoneAide(carte, x, y, lTexte - 8, 28, d)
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
	ZoneAide(carte, x, y, lTexte - 8, 28, d)
	local valeurs, noms = {}, {}
	for i, opt in ipairs(d.options) do valeurs[i], noms[i] = opt[1], opt[2] end
	local p = UI.Puces(carte, noms, function(i) d.ecrire(valeurs[i]); o.Appliquer() end)
	p:SetPoint("TOPLEFT", carte, "TOPLEFT", x + lTexte, y)
	if d.aide then
		for _, b in ipairs(p.boutons) do UI.Infobulle(b, d.texte, d.aide) end
	end
	o.Suivre(p, d, function()
		local v, choisi = d.lire(), 1
		for i, valeur in ipairs(valeurs) do if valeur == v then choisi = i end end
		p:Choisir(choisi)
	end)
	return 34
end

-- pastille de couleur (clic : le sélecteur du jeu) ; d.lire() → r, v, b ; d.ecrire(r, v, b) ;
-- d.defaut() facultatif : un bouton à côté (d.texteDefaut, d.aideDefaut) qui rend la couleur d'origine
Ligne.couleur = function(carte, x, y, largeur, d, o)
	local lTexte = d.libelle or 190
	Libelle(carte, x, y - 5, d.texte)
	ZoneAide(carte, x, y, lTexte - 8, 24, d)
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
		local retour = UI.Bouton(carte, d.texteDefaut, "fantome", d.largeurDefaut or 200, 22)
		retour:SetPoint("LEFT", b, "RIGHT", 8, 0)
		retour:SetScript("OnClick", function() d.defaut(); o.Appliquer() end)
		if d.aideDefaut then UI.Infobulle(retour, d.texteDefaut, d.aideDefaut) end
	end
	o.Suivre(b, d, function()
		local r, g, bl = d.lire()
		b:SetBackdropColor(r or 1, g or 1, bl or 1, 1)
	end)
	return 30
end

-- d.texteVif() facultatif : le texte du bouton, relu à chaque Maj (« Déplacer… » / « Terminer… »)
Ligne.bouton = function(carte, x, y, largeur, d, o)
	local b = UI.Bouton(carte, d.texte, d.style or "fantome", d.largeur or 190, 26)
	b:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 2)
	b:SetScript("OnClick", function() d.clic(); o.Appliquer() end)
	if d.aide then UI.Infobulle(b, d.texte, d.aide) end
	if d.texteVif or d.si then
		o.Suivre(b, d, function() if d.texteVif then b:Ecrire(d.texteVif()) end end)
	end
	return 34
end

-- phrase d'explication sur plusieurs lignes ; d.maj() : texte recalculé à chaque Maj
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

-- Moi : pseudo commun à mes personnages, persos, position, rôle
local function BlocMoi(carte, x, y, largeur, o)
	local AIDE_PSEUDO = "Le pseudo est un nom commun à tous tes personnages, par exemple « Miko ». L'addon t'affiche alors sous la forme « Miko (Prénom) » chez tous les membres de la guilde. Ton nom en jeu reste utilisé pour le courrier et les messages privés."
	Libelle(carte, x, y - 8, "Pseudo")
	ZoneAide(carte, x, y, 56, 28, { texte = "Pseudo", aide = AIDE_PSEUDO })
	local persos = UI.Bouton(carte, "Persos", "fantome", 70, 28)
	persos:SetPoint("TOPLEFT", carte, "TOPLEFT", x + largeur - 70, y)
	persos:SetScript("OnClick", function(self) if ns.MenuPersos then ns.MenuPersos(self) end end)
	UI.Infobulle(persos, "Mes personnages", "Ce bouton ouvre la liste de tes personnages. Tu y choisis ton personnage principal.")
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
	UI.Infobulle(pseudo.saisie, "Pseudo", AIDE_PSEUDO)
	Ligne.case(carte, x, y - 38, largeur, { texte = "Partager ma position avec la guilde",
		aide = "Ta position est envoyée aux membres de la guilde. Ils te voient alors sur leur carte du monde et au bord de leur écran. Si tu décoches cette case, plus personne ne voit où tu es.",
		lire = function() return db.partagePosition end,
		ecrire = function(v)
			if (db.partagePosition and true or false) ~= v and ns.BasculerPartagePosition then ns.BasculerPartagePosition() end
		end }, o)
	local AIDE_ROLE = "Ton rôle décide de la couleur de ta bannière chez les autres membres. Avec « Auto », l'addon le déduit de ton groupe ou de ta spécialisation."
	Libelle(carte, x, y - 76, "Mon rôle")
	ZoneAide(carte, x, y - 70, 70, 28, { texte = "Mon rôle", aide = AIDE_ROLE })
	local roles = UI.Puces(carte, { "Auto", "Tank", "Heal", "DPS" }, function(i)
		local cle = MES_ROLES[i]
		if RoleManuel() ~= cle then
			if ns.ChoisirRole then ns.ChoisirRole(cle) else PoserRoleManuel(cle); Annoncer(true) end
		end
		o.Appliquer()
	end)
	roles:SetPoint("TOPLEFT", carte, "TOPLEFT", x + 78, y - 70)
	for _, b in ipairs(roles.boutons) do UI.Infobulle(b, "Mon rôle", AIDE_ROLE) end
	local annonce = UI.Texte(carte, "GameFontHighlightSmall", C.gris)
	annonce:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y - 106)
	o.Suivre(nil, nil, function()
		if not pseudo.saisie:HasFocus() then pseudo:Ecrire(db.pseudo or "") end
		local manuel = RoleManuel() or "auto"
		for i, cle in ipairs(MES_ROLES) do if cle == manuel then roles:Choisir(i) end end
		local r = MonRole()
		if not r then
			annonce:SetText("La guilde ne connaît pas ton rôle et ta bannière reste neutre.")
		elseif manuel == "auto" then
			annonce:SetText("La guilde te voit comme " .. r:upper() .. ", d'après ton groupe ou ta spécialisation.")
		else
			annonce:SetText("La guilde te voit comme " .. r:upper() .. ".")
		end
	end)
	return 124
end

-- Aperçu de l'habillage : quelques éléments du kit, recolorés avec lui
local function BlocApercu(carte, x, y, largeur, o)
	local principal = UI.Bouton(carte, "Valider", "or", 90, 24)
	principal:SetPoint("TOPLEFT", carte, "TOPLEFT", x, y)
	local second = UI.Bouton(carte, "Annuler", "fantome", 100, 24)
	second:SetPoint("LEFT", principal, "RIGHT", 8, 0)
	local alerte = UI.Bouton(carte, "À l'aide !", "aide", 90, 24)
	alerte:SetPoint("LEFT", second, "RIGHT", 8, 0)
	local puces = UI.Puces(carte, { "Tous", "En ligne", "Avec l'addon" }, function() end)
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
	titre:SetText("Élément choisi")
	local sous = UI.Texte(rangee, "GameFontHighlightSmall", C.gris)
	sous:SetPoint("TOPLEFT", titre, "BOTTOMLEFT", 0, -3)
	sous:SetText("Ce texte montre la couleur des précisions.")
	return 146
end

-- Debug : essais de l'addon (seulement avec /smb debug)
local function BlocDebug(carte, x, y, largeur, o)
	local h = Ligne.case(carte, x, y, largeur, { texte = "Traiter tous les joueurs comme des membres de la guilde",
		aide = "Ce mode d'essai applique les bannières à tous les joueurs, comme s'ils étaient dans ta guilde. Il sert à essayer l'addon sans membre à côté de toi.",
		lire = function() return db.test end, ecrire = function(v) db.test = v end }, o)
	h = h + Ligne.case(carte, x + 20, y - h, largeur, { texte = "Traiter mes messages comme ceux d'un autre membre",
		aide = "L'addon reçoit tes propres messages comme s'ils venaient d'un autre membre. Tu peux ainsi essayer seul les demandes, les bulles et les jeux. Ce mode a besoin de la première case.",
		lire = function() return db.testSolo end,
		ecrire = function(v)
			db.testSolo = v
			if v and not db.test then Erreur("Coche aussi la première case pour activer ce mode.") end
		end }, o)
	h = h + Ligne.case(carte, x + 20, y - h, largeur, { texte = "Afficher les bannières de groupe sur tout le monde",
		aide = "Tous les joueurs portent une bannière de groupe. Ce mode a besoin de la première case.",
		lire = function() return db.testGroupe end,
		ecrire = function(v)
			db.testGroupe = v
			if v and not db.test then Erreur("Coche aussi la première case pour activer ce mode.") end
		end }, o)
	-- forcer la bannière d'un rôle sur tout le monde (remis en Auto à chaque connexion)
	h = h + Ligne.puces(carte, x, y - h - 6, largeur, { texte = "Rôle affiché", libelle = 110,
		aide = "Tu forces la bannière d'un rôle sur tout le monde. Ce réglage revient à « Auto » à chaque connexion et il a besoin de la première case.",
		options = { { "auto", "Auto" }, { "tank", "Tank" }, { "heal", "Heal" }, { "dps", "DPS" }, { "horscombat", "Neutre" } },
		lire = function()
			for _, cle in ipairs(ROLES_DEBUG) do if db.role == cle then return cle end end
			return "auto"
		end,
		ecrire = function(cle)
			db.role = cle
			if cle ~= "auto" and not db.test then Erreur("Coche aussi la première case pour activer ce mode.") end
		end }, o)
	return h + 10
end

--------------------------------------------------------------------------------
-- Onglets
--------------------------------------------------------------------------------
-- Les textes : un libellé de case ou de bouton commence par un verbe à l'infinitif ; chaque réglage a une
-- infobulle (aide) qui dit en phrases simples, au « tu », ce qu'il fait et ce qui se passe sans lui.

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
				aide = "Le médaillon est le bouton rond que tu peux glisser où tu veux sur l'écran. Un clic dessus ouvre la fenêtre de l'addon et un clic droit ouvre le menu rapide. Les bulles s'affichent à côté de lui tant que tu ne les as pas déplacées.",
				lire = function() return ns.BoutonVisible and ns.BoutonVisible() end,
				ecrire = function(v) if ns.BasculerBouton then ns.BasculerBouton(v) end end },
			{ genre = "curseur", texte = "Taille du médaillon", cle = "boutonTaille", min = 0.6, max = 1.8, pas = 0.05,
				aide = "Ce curseur agrandit ou réduit le médaillon.",
				apres = function() if ns.MajBouton then ns.MajBouton() end end },
			{ genre = "curseur", texte = "Taille de la fenêtre", min = 0.7, max = 1.6, pas = 0.05,
				aide = "Ce curseur agrandit ou réduit la fenêtre de l'addon. L'addon la réduit de lui-même si elle ne tient pas dans ton écran.",
				lire = function() return ns.EchelleInterface and ns.EchelleInterface() or 1.1 end,
				ecrire = function(v) if ns.EchelleInterface then ns.EchelleInterface(v) end end },
			{ genre = "case", texte = "Jouer les sons de l'interface", cle = "sons",
				aide = "L'addon joue un petit son quand tu cliques sur un bouton, quand tu coches une case et quand tu ouvres sa fenêtre. Si tu décoches cette case, son interface devient silencieuse. Le son des bulles se règle dans l'onglet Bulles." },
			{ genre = "case", texte = "Ouvrir les nouveautés après une mise à jour", cle = "nouveautesAuto",
				aide = "Après chaque mise à jour, l'addon ouvre une fenêtre qui liste ce qui a changé. Si tu décoches cette case, tu peux toujours la lire en tapant /smb nouveautes." },
		} },
	}
end }

ONGLETS[2] = { id = "plaques", nom = "Barres de nom", cartes = function()
	local function Degrade() return db.style == "degrade" end
	return {
		{ titre = "Bannières de la guilde", lignes = {
			{ genre = "case", texte = "Activer l'affichage en jeu", cle = "actif", apres = SurActivation,
				aide = "Cette case allume tout ce que l'addon affiche en jeu : les bannières sur les barres de nom, les repères au bord de l'écran et le partage de ta position. Si tu la décoches, tout cela s'éteint d'un coup. La fenêtre de l'addon et les bulles continuent de fonctionner." },
			{ genre = "case", texte = "Décorer la barre de nom des membres", cle = "plaques",
				aide = "L'addon décore la barre de nom des membres de la guilde, au-dessus de leur tête. Si tu décoches cette case, leurs barres de nom redeviennent celles du jeu." },
			{ genre = "case", texte = "Décorer le cadre de ma cible", cle = "cible",
				aide = "Quand tu cibles un membre de la guilde, l'addon décore aussi son cadre de cible." },
			{ genre = "case", texte = "Afficher le portrait des membres", cle = "medaillons",
				aide = "Un portrait apparaît à gauche du nom de chaque membre de la guilde. Il correspond à sa race, à sa classe et à son sexe. Il disparaît pendant les combats." },
			{ genre = "case", texte = "Entourer ma cible d'une lueur", cle = "lueur",
				aide = "Une lueur jaune apparaît derrière la bannière du membre que tu cibles. Elle t'aide à le repérer d'un coup d'œil." },
			{ genre = "case", texte = "Colorer la barre de vie selon le rôle", cle = "couleurs",
				aide = "La barre de vie d'un membre de la guilde prend la couleur de son rôle : tank, soigneur ou dégâts. Si tu décoches cette case, elle garde la couleur du jeu." },
			{ genre = "puces", texte = "Style", cle = "style", options = { { "banniere", "Bannière" }, { "degrade", "Dégradé" } },
				aide = "Tu choisis l'aspect des bannières. « Bannière » utilise l'image gravée de l'addon. « Dégradé » utilise un simple dégradé de couleur." },
			{ genre = "couleur", texte = "Couleur du dégradé", si = Degrade,
				aide = "Ce bouton ouvre le sélecteur de couleur. La couleur que tu choisis sert au style « Dégradé ».",
				lire = function() return db.r, db.g, db.b end,
				ecrire = function(r, g, b) db.r, db.g, db.b = r, g, b end },
			{ genre = "curseur", texte = "Opacité du dégradé", cle = "a", min = 0.1, max = 1, pas = 0.05, format = Pourcent, si = Degrade,
				aide = "Ce curseur rend le dégradé plus ou moins transparent. À 100 %, il est opaque." },
		} },
		{ titre = "Mise en page des barres de nom", lignes = {
			{ genre = "case", texte = "Placer le nom à gauche, au-dessus de la barre de vie", cle = "nomGauche",
				aide = "Le nom des membres de la guilde se place à gauche, juste au-dessus de leur barre de vie. Si tu décoches cette case, tu dois recharger l'interface pour que le nom revienne au centre." },
			{ genre = "case", texte = "Placer la barre d'incantation au-dessus du nom", cle = "incantationHaut",
				aide = "La barre d'incantation des membres de la guilde s'affiche au-dessus de leur nom plutôt qu'en dessous. Si tu décoches cette case, tu dois recharger l'interface pour qu'elle retrouve sa place d'origine." },
			{ genre = "case", texte = "Ranger les améliorations sous la barre de vie", cle = "aurasSous",
				aide = "Les icônes d'améliorations et d'affaiblissements des membres de la guilde se rangent sous leur barre de vie. Elles ne cachent plus leur nom." },
			{ genre = "case", texte = "Toujours afficher le nom des joueurs alliés", cle = "nomsAllies", apres = SurActivation,
				aide = "Le jeu affiche en permanence la barre de nom des joueurs alliés. Pour ceux qui ne sont ni dans ta guilde ni dans ton groupe, tu vois seulement leur nom et leur guilde." },
		} },
		{ titre = "Marques sur les ennemis", lignes = {
			{ genre = "case", texte = "Marquer les ennemis de quête d'un « ! »", cle = "objectifsPlaques",
				aide = "Un « ! » apparaît à droite de la barre de nom des ennemis à tuer ou à dépouiller pour une quête en cours. Il est jaune pour tes quêtes, bleu pour celles d'un membre de ton groupe et vert pour les deux.",
				apres = function() if ns.MajObjectifsPlaques then ns.MajObjectifsPlaques() end end },
			CaseWowdex("Marquer les monstres du WoWdex d'un losange", "plaques",
				"Un losange apparaît sur la barre de nom des rares que tu n'as pas encore capturés et des monstres que tu pistes dans le WoWdex.",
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
	local function Case(texte, cle, aide)
		return { texte = texte, cle = cle, aide = aide, apres = MajReperes, si = ReperesActifs }
	end
	return {
		{ titre = "Apparence des repères", lignes = {
			{ genre = "case", texte = "Afficher les repères au bord de l'écran", cle = "reperes", apres = MajReperes,
				aide = "Un repère est le portrait d'un membre de la guilde, posé au bord de ton écran dans la direction où il se trouve. Tu vois ainsi où sont les membres présents sur ta carte. Seuls les membres qui partagent leur position ont un repère." },
			{ genre = "curseur", texte = "Taille des portraits", cle = "reperesTaille", min = 24, max = 96, pas = 2, format = Pixels,
				aide = "Ce curseur agrandit ou réduit le portrait de chaque repère.",
				apres = MajReperes, si = ReperesActifs },
			{ genre = "puces", texte = "Image", cle = "reperesImage", apres = MajReperes, si = ReperesActifs,
				aide = "Tu choisis ce que montre chaque repère : le portrait du personnage ou l'icône de sa classe. Avec « Portrait », un membre qui n'a pas de portrait n'a pas de repère.",
				options = { { "portrait", "Portrait" }, { "classe", "Icône de classe" } } },
			{ genre = "puces", texte = "Anneau", cle = "reperesCadre", apres = MajReperes, si = ReperesActifs,
				aide = "Tu peux entourer chaque repère d'un anneau de couleur. La couleur vient de la classe du membre, de son rôle ou de ton habillage.",
				options = { { "aucun", "Aucun" }, { "classe", "Classe" }, { "role", "Rôle" }, { "accent", "Habillage" } } },
			{ genre = "cases", colonnes = 2, cases = {
				Case("Afficher le nom", "reperesNom", "Le nom du membre s'écrit sous son repère, à la couleur de sa classe."),
				Case("Afficher la distance", "reperesDistance", "La distance qui te sépare du membre s'écrit sous son repère."),
				Case("Afficher une flèche vers les membres hors de vue", "reperesFleches",
					"Une flèche t'indique de quel côté tourner quand le membre est sur ta gauche, sur ta droite ou derrière toi."),
			} },
			{ genre = "curseur", texte = "Taille du texte", cle = "reperesTexte", min = 0.7, max = 1.6, pas = 0.05, format = Pourcent,
				aide = "Ce curseur agrandit ou réduit le nom et la distance écrits sous les repères.",
				apres = MajReperes, si = ReperesActifs },
			{ genre = "curseur", texte = "Opacité", cle = "reperesOpacite", min = 0.3, max = 1, pas = 0.05, format = Pourcent,
				aide = "Ce curseur rend les repères plus ou moins transparents. À 100 %, ils sont opaques.",
				apres = MajReperes, si = ReperesActifs },
			{ genre = "bouton", texte = "Voir un aperçu", largeur = 170,
				aide = "Ce bouton affiche quatre faux repères pendant 8 secondes. Tu peux ainsi régler leur apparence sans attendre qu'un membre arrive sur ta carte.",
				clic = function() if ns.ApercuReperes then ns.ApercuReperes(8) end end },
		} },
		{ titre = "Conditions d'affichage", lignes = {
			{ genre = "choix", texte = "Membres", cle = "reperesQui", apres = MajReperes, si = ReperesActifs,
				aide = "Tu choisis quels membres ont un repère : tous ceux de ta carte, seulement ceux de ton groupe, ou seulement ceux qui n'en font pas partie.",
				options = { { "tous", "Tous les membres de ma carte" }, { "groupe", "Seulement mon groupe" }, { "horsGroupe", "Seulement hors de mon groupe" } } },
			{ genre = "choix", texte = "Touche", cle = "reperesTouche", apres = MajReperes, si = ReperesActifs,
				aide = "Tu peux demander à l'addon de n'afficher les repères que pendant que tu tiens une touche. Avec « Toujours affichés », ils restent à l'écran.",
				options = { { "toujours", "Toujours affichés" }, { "alt", "En tenant Alt" }, { "ctrl", "En tenant Ctrl" }, { "maj", "En tenant Maj" } } },
			{ genre = "cases", colonnes = 1, cases = {
				Case("Afficher en combat", "reperesCombat", "Les repères restent affichés pendant que tu combats. Si tu décoches cette case, ils disparaissent le temps du combat."),
				Case("Afficher en ville", "reperesRepos", "Les repères restent affichés dans les zones de repos, comme les capitales et les auberges."),
				Case("Afficher en vol", "reperesVol", "Les repères restent affichés pendant un trajet en griffon."),
				Case("Afficher les membres hors de mon champ de vision", "reperesDerriere",
					"Les membres qui sont sur tes côtés ou derrière toi ont un repère sur les bords ou en bas de l'écran. Si tu décoches cette case, seuls les membres qui sont devant toi ont un repère."),
				Case("Afficher les membres d'un autre layer", "reperesAutreLayer",
					"Un layer est une copie de la zone. Un membre qui est sur un autre layer que toi reste invisible en jeu, même tout près. Si tu décoches cette case, il n'a plus de repère."),
			} },
			{ genre = "note", lignes = 2, texte = "Le repère doré de « Suivre sa trace » reste toujours affiché, quelles que soient ces conditions." },
		} },
		{ titre = "Distances et emplacement", lignes = {
			Guilde("distanceMinReperes", "Distance minimale", 0, 500, 10, tonumber(CFG.distanceMinReperes) or 100, Distance,
				"Un membre plus proche que cette distance n'a pas de repère, car tu le vois déjà en jeu. À 0, tous les membres ont un repère."),
			{ genre = "curseur", texte = "Distance maximale", cle = "reperesDistanceMax", min = 0, max = 3000, pas = 50, apres = MajReperes,
				format = function(v) return v <= 0 and "illimitée" or Distance(v) end,
				aide = "Un membre plus éloigné que cette distance n'a pas de repère. Place le curseur tout à gauche pour ne fixer aucune limite." },
			{ genre = "curseur", texte = "Nombre maximum de repères", cle = "reperesMax", min = 1, max = 25, pas = 1, apres = MajReperes,
				format = function(v) return ("%d"):format(math.floor(v + 0.5)) end,
				aide = "L'addon n'affiche jamais plus de repères que ce nombre. Quand il y a plus de membres sur ta carte, il garde les plus proches." },
			Guilde("hautReperes", "Écart avec le haut de l'écran", 10, 200, 2, tonumber(CFG.hautReperes) or 34, Pixels,
				"Ce curseur règle l'écart entre le haut de l'écran et les repères des membres qui sont devant toi."),
			Guilde("basReperes", "Écart avec le bas de l'écran", 60, 400, 5, tonumber(CFG.basReperes) or 150, Pixels,
				"Ce curseur règle l'écart entre le bas de l'écran et les repères des membres qui sont derrière toi. Augmente-le si ces repères passent sous tes barres d'action."),
		} },
	}
end }

ONGLETS[4] = { id = "carte", nom = "Carte", cartes = function()
	local CFG = ns.Config or {}
	local function MembresAffiches() return db.membresCarte ~= false end
	local function SouvenirsAffiches() return db.souvenirsCarte ~= false end
	local function Genre(texte, cle, aide)
		local d = CaseCoupable(texte, "souvenirsGenres", cle, aide, MajCarteMonde)
		d.si = SouvenirsAffiches
		return d
	end
	return {
		{ titre = "Membres de la guilde", lignes = {
			{ genre = "case", texte = "Afficher les membres sur la carte du monde", cle = "membresCarte", apres = MajCarteMonde,
				aide = "Les membres qui partagent leur position apparaissent sur ta carte du monde. Si tu décoches cette case, tu ne les vois plus. Eux continuent de te voir tant que tu partages ta position." },
			{ genre = "case", texte = "Afficher leur portrait", cle = "portraitsCarte", apres = MajCarteMonde, si = MembresAffiches,
				aide = "Chaque membre est représenté par son portrait. Si tu décoches cette case, il est représenté par un point à la couleur de sa classe." },
			{ genre = "curseur", texte = "Taille des membres", min = 8, max = 40, pas = 1, format = Pixels, si = MembresAffiches,
				aide = "Ce curseur agrandit ou réduit les membres sur la carte du monde.",
				lire = function() return ns.TaillePointCarte and ns.TaillePointCarte() or (tonumber(CFG.taillePointCarte) or 16) end,
				ecrire = function(v) db.taillePointCarte = v; MajCarteMonde() end },
		} },
		{ titre = "Souvenirs de la guilde", lignes = {
			{ genre = "case", texte = "Afficher les souvenirs sur la carte du monde", cle = "souvenirsCarte", apres = MajCarteMonde,
				aide = "Un souvenir est un anneau de couleur posé à l'endroit où un membre a atteint un niveau rond, appris un métier ou gagné un tirage au sort. Passe la souris dessus pour lire qui, quoi et quand. Si tu décoches cette case, les souvenirs sont cachés mais aucun n'est effacé." },
			{ genre = "cases", colonnes = 1, cases = {
				Genre("Afficher les |cffffd100niveaux atteints|r", "N", "Les anneaux jaunes marquent les niveaux ronds atteints par les membres : 10, 20, 30 et ainsi de suite."),
				Genre("Afficher les |cffff9933métiers appris|r", "M", "Les anneaux orange marquent les métiers appris par les membres et leurs paliers de métier."),
				Genre("Afficher les |cffb070fftirages gagnés|r", "T", "Les anneaux violets marquent les tirages au sort gagnés par les membres."),
			} },
			{ genre = "choix", texte = "Ancienneté", cle = "souvenirsAge", apres = MajCarteMonde, si = SouvenirsAffiches,
				aide = "Tu peux cacher les souvenirs trop anciens. L'addon les garde, et ils reviennent quand tu choisis « Tous les souvenirs ».",
				options = { { 0, "Tous les souvenirs" }, { 7, "Ceux des 7 derniers jours" }, { 30, "Ceux des 30 derniers jours" }, { 90, "Ceux des 90 derniers jours" } } },
		} },
	}
end }

-- ce qu'annonce chaque type de bulle (infobulle de sa case)
local AIDES_NOTIFS = {
	demandes = "Une bulle te prévient quand une demande de la guilde te concerne : une nouvelle demande que tu peux honorer, un objet demandé qui arrive dans tes sacs, ou une des tiennes dont un membre s'occupe.",
	aide = "Une bulle te prévient quand un membre appelle la guilde à l'aide, ou quand il te demande de l'inviter pour rejoindre ton layer.",
	niveaux = "Une bulle t'annonce les montées de niveau des membres.",
	metiers = "Une bulle t'annonce qu'un membre a appris un métier ou franchi un palier de métier.",
	evenements = "Une bulle te prévient quand un nouvel événement de guilde est créé.",
	quetes = "Une bulle te prévient quand un membre fait la même quête que toi, ou quand il est tout près de toi.",
	tirages = "Une bulle te prévient d'un tirage au sort ou d'un appel au Bizkit.",
	sondages = "Une bulle t'annonce un nouveau sondage, puis son résultat.",
	version = "Une bulle te prévient quand une nouvelle version de l'addon est sortie.",
	wowdex = "Une bulle t'annonce les nouvelles du WoWdex de la guilde.",
	cena = "La montée de niveau d'un membre déclenche une fête à l'écran, avec de la musique et des confettis. Tu peux la revoir en tapant /smb cena.",
	motus = "Une bulle te propose le mot du jour du WoWTUS quand tu décolles en griffon.",
	gu = "Une chope descend à l'écran quand un membre écrit le cri de guilde.",
	absence = "À ta connexion, une bulle résume ce qui s'est passé dans la guilde pendant ton absence.",
	semaine = "Une bulle te prévient quand la guilde atteint son objectif de la semaine.",
	reperes = "Une bulle te tient au courant quand tu suis la trace d'un membre.",
}

ONGLETS[5] = { id = "bulles", nom = "Bulles", cartes = function()
	local cases = {}
	for _, n in ipairs(NOTIFS) do cases[#cases + 1] = CaseCoupable(n[2], "notifs", n[1], AIDES_NOTIFS[n[1]]) end
	cases[#cases + 1] = CaseWowdex("Rare en vue", "alertes", "Une alerte te prévient quand un rare que tu n'as pas capturé, ou un monstre que tu pistes, est en vue.")
	cases[#cases + 1] = { genre = "case", texte = "Annonces de guilde",
		aide = "Cette case commande d'un coup toutes les annonces de la guilde : les montées de niveau, les métiers et le résumé d'absence. Si tu la décoches, aucune de ces bulles ne s'affiche.",
		lire = function() return db.annoncesGuilde ~= false end,
		ecrire = function(v) if v then db.annoncesGuilde = nil else db.annoncesGuilde = false end end }
	local function Deplacee() return ns.BulleDeplacee and ns.BulleDeplacee() or false end
	return {
		{ titre = "Bulles à afficher", large = true, lignes = {
			{ genre = "cases", colonnes = 5, cases = cases },
		} },
		{ titre = "Ne pas déranger", lignes = {
			{ genre = "case", texte = "Couper toutes les bulles (ne pas déranger)",
				aide = "Ce mode coupe toutes les bulles de l'addon. La guilde voit une lune devant ton nom. Quand tu le quittes, un message te dit combien de bulles ont été coupées.",
				lire = function() return ns.NePasDeranger and ns.NePasDeranger() end,
				ecrire = function(v) if ns.BasculerCalme then ns.BasculerCalme(v and true or false) end end },
			{ genre = "case", texte = "Suivre le /dnd du jeu",
				aide = "Le mode « Ne pas déranger » de l'addon s'allume et s'éteint en même temps que le /dnd du jeu.",
				lire = function() return db.calmeSuitDnd ~= false end,
				ecrire = function(v) if v then db.calmeSuitDnd = nil else db.calmeSuitDnd = false end end },
		} },
		{ titre = "Affichage des bulles", lignes = {
			{ genre = "curseur", texte = "Durée d'affichage", cle = "bullesDuree", min = 4, max = 30, pas = 1,
				aide = "Ce curseur règle le temps pendant lequel une bulle reste à l'écran avant de disparaître.",
				format = function(v) return ("%d s"):format(math.floor(v + 0.5)) end },
			{ genre = "curseur", texte = "Taille", cle = "bullesTaille", min = 0.8, max = 1.8, pas = 0.05,
				aide = "Ce curseur agrandit ou réduit les bulles." },
			{ genre = "case", texte = "Jouer un son à l'arrivée d'une bulle", cle = "bullesSon",
				aide = "Un son t'avertit quand une bulle apparaît. Si tu décoches cette case, les bulles arrivent en silence." },
			{ genre = "bouton", texte = "Déplacer la bulle", largeur = 220,
				aide = "Ce bouton affiche une bulle modèle. Glisse-la à la souris là où tu veux voir les bulles, puis clique dessus pour terminer. Tant que tu ne l'as pas déplacée, la bulle s'affiche à côté du médaillon.",
				texteVif = function() return (ns.BulleEnDeplacement and ns.BulleEnDeplacement()) and "Terminer le déplacement" or "Déplacer la bulle" end,
				clic = function() if ns.DeplacerBulle then ns.DeplacerBulle() end end },
			{ genre = "choix", texte = "Point d'ancrage", si = Deplacee,
				aide = "Une bulle est plus ou moins grande selon son texte. Le point d'ancrage est le point de la bulle qui reste à l'endroit que tu as choisi : la bulle grandit à partir de lui. Avec « En haut à gauche », par exemple, elle s'étend vers la droite et vers le bas. Ce réglage sert une fois la bulle déplacée.",
				options = { { "TOPLEFT", "En haut à gauche" }, { "TOP", "En haut" }, { "TOPRIGHT", "En haut à droite" },
					{ "LEFT", "À gauche" }, { "CENTER", "Au centre" }, { "RIGHT", "À droite" },
					{ "BOTTOMLEFT", "En bas à gauche" }, { "BOTTOM", "En bas" }, { "BOTTOMRIGHT", "En bas à droite" } },
				lire = function() return Lire("bullesAncre") end,
				ecrire = function(v) if ns.PoserAncreBulle then ns.PoserAncreBulle(v) else db.bullesAncre = v end end },
			{ genre = "bouton", texte = "Remettre la bulle à côté du médaillon", largeur = 290, si = Deplacee,
				aide = "Ce bouton oublie l'endroit que tu as choisi. Les bulles s'affichent de nouveau à côté du médaillon.",
				clic = function() if ns.ReplacerBulle then ns.ReplacerBulle() end end },
			{ genre = "bouton", texte = "Essayer une bulle", largeur = 220,
				aide = "Ce bouton affiche une bulle d'essai. Tu vois ainsi le résultat de tes réglages. La bulle ne s'affiche pas tant que le mode « Ne pas déranger » est allumé.",
				clic = function()
					if ns.Notifier then ns.Notifier(nil, "SMB Forever", "Voici une bulle d'essai. Clique dessus pour la fermer.", nil, function() end) end
				end },
		} },
	}
end }

ONGLETS[6] = { id = "infobulles", nom = "Infobulles", cartes = function()
	return {
		{ titre = "Infobulles du jeu", lignes = {
			CaseCoupable("Afficher le pseudo des membres", "infobulles", "identite",
				"Quand tu survoles un membre de la guilde, son infobulle indique son pseudo et son personnage principal."),
			CaseCoupable("Afficher le WoWdex sur les monstres", "infobulles", "wowdex",
				"Quand tu survoles un monstre, son infobulle indique son numéro dans le WoWdex et si tu l'as déjà capturé."),
			CaseCoupable("Afficher les demandes sur les objets", "infobulles", "demandes",
				"Quand tu survoles un objet qu'un membre a demandé, son infobulle indique qui le demande."),
			CaseCoupable("Afficher le rappel de l'encyclopédie", "infobulles", "encyclo",
				"L'infobulle des objets te rappelle qu'un Alt + clic ouvre l'encyclopédie."),
			{ genre = "case", texte = "Ouvrir l'encyclopédie avec Alt + clic", cle = "altClic",
				aide = "Un Alt + clic sur un objet ouvre sa page dans l'encyclopédie. Tu y lis où il tombe, qui le vend et qui sait le fabriquer. Si tu décoches cette case, tu peux toujours l'ouvrir en tapant /smb encyclo." },
		} },
		{ titre = "Infobulles de l'addon", lignes = {
			{ genre = "case", texte = "Afficher les infobulles d'aide", cle = "infobullesAide",
				aide = "Les infobulles d'aide sont les explications qui apparaissent quand tu survoles un bouton ou un réglage de l'addon, comme celle que tu lis en ce moment. Si tu décoches cette case, elles n'apparaissent plus." },
			{ genre = "puces", texte = "Style", cle = "infobullesStyle", si = function() return db.infobullesAide ~= false end,
				aide = "Tu choisis l'aspect des infobulles d'aide : celui des infobulles du jeu ou celui de ton habillage. Les infobulles des objets, des membres et des monstres gardent toujours l'aspect du jeu.",
				options = { { "jeu", "Celui du jeu" }, { "addon", "Celui de l'habillage" } } },
		} },
	}
end }

ONGLETS[7] = { id = "apparence", nom = "Apparence", cartes = function()
	return {
		{ titre = "Habillage", lignes = {
			{ genre = "choix", texte = "Habillage", libelle = 120,
				aide = "Un habillage change les couleurs de toute l'interface de l'addon. Tu peux en changer quand tu veux.",
				options = function()
					local t = {}
					for _, h in ipairs(ns.Habillages and ns.Habillages() or {}) do
						t[#t + 1] = { h.id, h.nom .. ((not h.integre) and (" |cff9c9380(" .. (h.auteur and ("par " .. h.auteur) or "autre addon") .. ")|r") or "") }
					end
					return t
				end,
				lire = function() return ns.HabillageActif and ns.HabillageActif() or "smb" end,
				ecrire = function(v) if ns.ChoisirHabillage then ns.ChoisirHabillage(v) end end },
			{ genre = "couleur", texte = "Couleur d'accent", libelle = 120,
				aide = "La couleur d'accent est celle des titres, des boutons et des éléments choisis. Ce bouton ouvre le sélecteur de couleur. La couleur que tu choisis remplace celle de l'habillage.",
				texteDefaut = "Reprendre celle de l'habillage", largeurDefaut = 210,
				aideDefaut = "Ce bouton oublie ta couleur d'accent. L'addon reprend celle de l'habillage.",
				lire = function() return C.orFonce[1], C.orFonce[2], C.orFonce[3] end,
				ecrire = function(r, g, b) db.accent = { r, g, b }; MajHabillage() end,
				defaut = function() db.accent = nil; MajHabillage() end },
			{ genre = "curseur", texte = "Opacité du fond", libelle = 120, min = 0.5, max = 1, pas = 0.02, format = Pourcent,
				aide = "Ce curseur rend le fond de la fenêtre plus ou moins transparent. À 100 %, il est opaque. Ta valeur remplace celle de l'habillage.",
				lire = function() return C.fond[4] end,
				ecrire = function(v) db.opaciteFenetre = v; MajHabillage() end },
			{ genre = "bouton", texte = "Recharger l'interface", largeur = 190,
				aide = "Après un changement d'habillage, certains éléments déjà affichés gardent leurs anciennes couleurs. Ce bouton recharge l'interface du jeu pour que tout prenne les nouvelles couleurs. Le rechargement dure quelques secondes.",
				clic = function()
					local recharger = (C_UI and C_UI.Reload) or ReloadUI
					if recharger then recharger() end
				end },
		} },
		{ titre = "Aperçu", lignes = { { genre = "libre", creer = BlocApercu } } },
		{ titre = "Habillages d'autres addons", large = true, lignes = {
			{ genre = "note", lignes = 2,
				maj = function()
					local autres = {}
					for _, h in ipairs(ns.Habillages and ns.Habillages() or {}) do
						if not h.integre then autres[#autres + 1] = h.nom end
					end
					return "Un autre addon peut ajouter son habillage à cette liste. Le fichier README de SMB Forever explique comment en créer un. "
						.. (#autres > 0 and ("Tu as installé : " .. table.concat(autres, ", ") .. ".") or "Tu n'en as installé aucun pour l'instant.")
				end },
		} },
	}
end }

ONGLETS[8] = { id = "debug", nom = "Debug", cartes = function()
	return {
		{ titre = "Debug", large = true, lignes = { { genre = "libre", creer = BlocDebug } } },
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
	UI.Infobulle(reset, "Réinitialiser les réglages", "Ce bouton remet tous les réglages de cette page à leur valeur d'origine. Tes demandes, ton profil et tes données sont gardés.")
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
	elseif cmd == "semaine" or cmd == "hebdo" then
		if ns.MontrerSemaine then ns.MontrerSemaine() end
	elseif cmd == "instances" or cmd == "donjons" then
		if ns.OuvrirInterface then ns.OuvrirInterface("instances") end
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
		if (reste or ""):lower():find("corrig") or (reste or ""):lower():find("répar")
			or (reste or ""):lower():find("repar") then
			if ns.CorrigerMesTotaux then ns.CorrigerMesTotaux() end
		elseif ns.MontrerWowtus then
			ns.MontrerWowtus()
		end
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
