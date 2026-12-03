-- GuildUpSMB : kit d'interface de la fenêtre GuildUpSMB (style sombre et doré des maquettes).
-- Depuis la 7.2.0, des surfaces plutôt que des cadres : les bordures sont à peine visibles, un élément choisi
-- se reconnaît à son fond plus clair et à un trait doré à gauche, l'or est gardé pour les accents.
-- Tous les éléments graphiques des pages viennent d'ici (ns.UI) : couleurs, cadres plats, textes,
-- boutons (or, fantôme, aide, alerte avec icône), pastilles, cartes, rangées, onglets soulignés, puces de filtre, liste
-- défilante, champ de saisie, case à cocher, liste de choix, curseur, places par rôle, portrait de joueur.
-- Les pages ne créent pas de modèle du jeu (UIPanelButtonTemplate…) : elles passent par ces fonctions,
-- pour garder une seule apparence. Aucun message réseau.
-- Habillage (GuildUp_Habillage.lua) : les couleurs de UI.C sont changées sur place (les tables restent les
-- mêmes), puis UI.Reappliquer() repasse sur ce que le kit a déjà créé. Le kit retient donc, pour chaque cadre,
-- texte ou texture, la table de couleur reçue (et non ses valeurs) : UI.Habiller, UI.Texte, UI.Teinter ;
-- UI.SuivreEtat pour un élément dont la couleur dépend de son état (choisi, fort). UI.CADRE : textures des
-- cadres. Infobulles d'aide (UI.Infobulle) : celles du jeu, ou un cadre du kit (réglage infobullesStyle),
-- coupées par le réglage infobullesAide.

local NOM_ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. NOM_ADDON .. "\\media\\"

local UI = {}
ns.UI = UI

local BLANC = "Interface\\Buttons\\WHITE8X8"
local ROND = MEDIA .. "point"     -- disque blanc de l'addon, teinté
local ANNEAU = MEDIA .. "anneau"  -- anneau blanc (Miko), teinté
UI.ROND, UI.ANNEAU = ROND, ANNEAU

UI.C = {
	fond      = { 0.078, 0.068, 0.055, 0.98 },
	bandeau   = { 0.055, 0.047, 0.039, 1 },
	menu      = { 0.059, 0.051, 0.042, 1 },
	carte     = { 0.118, 0.103, 0.084, 1 },  -- surface posée sur le fond
	champ     = { 0.051, 0.044, 0.036, 1 },
	bord      = { 0.168, 0.147, 0.118, 1 },  -- à peine visible : contour des surfaces, filets
	bordMoyen = { 0.31, 0.26, 0.165, 1 },    -- boutons secondaires, éléments choisis
	bordFort  = { 0.42, 0.33, 0.19, 1 },
	actif     = { 0.185, 0.157, 0.112, 1 },  -- fond d'un élément choisi
	voile     = { 1, 1, 1, 0.035 },          -- fond d'un élément cliquable au repos (puce, bouton secondaire)
	ors       = { 0.945, 0.81, 0.42 },
	orFonce   = { 0.85, 0.66, 0.25 },
	texte     = { 0.91, 0.886, 0.83 },
	gris      = { 0.61, 0.576, 0.5 },
	rouge     = { 0.75, 0.2, 0.15 },
	vert      = { 0.44, 0.82, 0.55 },
	aide      = { 1, 0.7, 0.62 },
	fondAide  = { 0.227, 0.098, 0.071, 1 },
	bordAide  = { 0.66, 0.27, 0.18, 1 },
}
local C = UI.C

-- Ce que le kit a créé, pour le recolorer quand l'habillage change (clés faibles : rien n'est retenu en vie)
local FAIBLE = { __mode = "k" }
local habilles = setmetatable({}, FAIBLE) -- [cadre] = { fond, bord ou false }
local textes = setmetatable({}, FAIBLE)   -- [texte] = couleur
local teintes = setmetatable({}, FAIBLE)  -- [texture] = { couleur, alpha, sommet }
local etats = setmetatable({}, FAIBLE)    -- [élément] = fonction(élément) : remet la couleur de son état
-- textures des cadres (fond et bordure) : un habillage peut les changer (GuildUp_Habillage.lua)
UI.CADRE = { bgFile = BLANC, edgeFile = BLANC, edgeSize = 1 }

-- couleurs des rôles : pleine (place prise, bouton actif) et claire (texte)
UI.ROLES = {
	tank = { nom = "Tank", plein = { 0.18, 0.44, 0.7 }, clair = { 0.42, 0.65, 0.9 } },
	heal = { nom = "Heal", plein = { 0.17, 0.48, 0.25 }, clair = { 0.44, 0.82, 0.55 } },
	dps  = { nom = "DPS",  plein = { 0.64, 0.23, 0.19 }, clair = { 0.93, 0.5, 0.46 } },
}
UI.ORDRE_ROLES = { "tank", "heal", "dps" }
function UI.TexteRole(role)
	local r = UI.ROLES[role]
	if not r then return "" end
	return ("|cff%02x%02x%02x%s|r"):format(math.floor(r.clair[1] * 255), math.floor(r.clair[2] * 255),
		math.floor(r.clair[3] * 255), r.nom)
end

--------------------------------------------------------------------------------
-- Éléments de base
--------------------------------------------------------------------------------

-- fond plat et bordure d'un pixel (cadre créé avec "BackdropTemplate")
function UI.Habiller(f, fond, bord)
	if not f.SetBackdrop then return end
	f:SetBackdrop(UI.CADRE)
	f:SetBackdropColor(unpack(fond))
	if bord then f:SetBackdropBorderColor(unpack(bord)) else f:SetBackdropBorderColor(0, 0, 0, 0) end
	habilles[f] = { fond, bord or false, UI.CADRE }
end

-- Texture à une couleur de la palette : unie, ou image teintée (sommet = vrai) ; alpha : celui de la
-- couleur, sinon 1
function UI.Teinter(t, couleur, alpha, sommet)
	local a = alpha or couleur[4] or 1
	if sommet then t:SetVertexColor(couleur[1], couleur[2], couleur[3], a)
	else t:SetColorTexture(couleur[1], couleur[2], couleur[3], a) end
	teintes[t] = { couleur, alpha or false, sommet or false }
end

-- Élément dont la couleur dépend de son état : remettre(élément) est rappelée après un changement d'habillage
function UI.SuivreEtat(element, remettre) etats[element] = remettre end

-- Après un changement de palette (UI.C modifiée sur place) : recolore tout ce que le kit a créé. Ce qu'un
-- module a coloré lui-même (SetTextColor, SetBackdropColor…) le sera à sa prochaine mise à jour, ou au
-- rechargement de l'interface.
function UI.Reappliquer()
	for f, h in pairs(habilles) do
		-- (les textures ne sont reposées que si l'habillage les a changées : UI.CADRE est alors une autre table)
		if h[3] ~= UI.CADRE then f:SetBackdrop(UI.CADRE); h[3] = UI.CADRE end
		f:SetBackdropColor(unpack(h[1]))
		if h[2] then f:SetBackdropBorderColor(unpack(h[2])) else f:SetBackdropBorderColor(0, 0, 0, 0) end
	end
	for t, c in pairs(textes) do t:SetTextColor(unpack(c)) end
	for t, x in pairs(teintes) do
		local c = x[1]
		local a = x[2] or c[4] or 1
		if x[3] then t:SetVertexColor(c[1], c[2], c[3], a) else t:SetColorTexture(c[1], c[2], c[3], a) end
	end
	for e, remettre in pairs(etats) do remettre(e) end
end

function UI.Cadre(parent, fond, bord)
	local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	UI.Habiller(f, fond, bord)
	return f
end

function UI.Texte(parent, modele, couleur)
	local t = parent:CreateFontString(nil, "OVERLAY", modele or "GameFontHighlight")
	if couleur then t:SetTextColor(unpack(couleur)); textes[t] = couleur end
	t:SetJustifyH("LEFT")
	t:SetWordWrap(false)
	return t
end

-- filet horizontal (séparation)
function UI.Filet(parent, couleur)
	local t = parent:CreateTexture(nil, "ARTWORK")
	UI.Teinter(t, couleur or C.bord)
	t:SetHeight(1)
	return t
end

-- Infobulle d'aide (titre, texte) : celle du jeu, ou un cadre du kit aux couleurs de l'habillage (réglage
-- infobullesStyle = "addon") ; rien du tout si le joueur a coupé les infobulles d'aide (infobullesAide)
local bulleAide
local LARGEUR_AIDE = 260
function UI.MontrerInfobulle(proprio, titre, texte)
	local db = ns.DB and ns.DB()
	if db and db.infobullesAide == false then return end
	if not (db and db.infobullesStyle == "addon") then
		GameTooltip:SetOwner(proprio, "ANCHOR_RIGHT")
		GameTooltip:SetText(titre)
		if texte then GameTooltip:AddLine(texte, 1, 1, 1, true) end
		GameTooltip:Show()
		return
	end
	if not bulleAide then
		local f = CreateFrame("Frame", "GuildUpInfobulle", UIParent, "BackdropTemplate")
		UI.Habiller(f, C.bandeau, C.bordFort)
		f:SetFrameStrata("TOOLTIP")
		f:SetClampedToScreen(true)
		f.titre = UI.Texte(f, "GameFontNormal", C.ors)
		f.titre:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -9)
		f.texte = UI.Texte(f, "GameFontHighlight", C.texte)
		f.texte:SetPoint("TOPLEFT", f.titre, "BOTTOMLEFT", 0, -5)
		f.texte:SetWidth(LARGEUR_AIDE)
		f.texte:SetWordWrap(true)
		if f.texte.SetJustifyV then f.texte:SetJustifyV("TOP") end
		bulleAide = f
		if UI.Emettre then UI.Emettre("Infobulle", f) end
	end
	local f = bulleAide
	f.titre:SetText(titre or "")
	f.texte:SetText(texte or "")
	local avecTexte = texte ~= nil and texte ~= ""
	f.texte:SetShown(avecTexte)
	local largeur = math.max(tonumber(f.titre:GetStringWidth()) or 0, avecTexte and (tonumber(f.texte:GetStringWidth()) or 0) or 0)
	local hauteur = (tonumber(f.titre:GetStringHeight()) or 12) + (avecTexte and ((tonumber(f.texte:GetStringHeight()) or 12) + 5) or 0)
	f:SetSize(largeur + 20, hauteur + 18)
	f:ClearAllPoints()
	f:SetPoint("BOTTOMLEFT", proprio, "TOPRIGHT", 0, 0) -- (comme ANCHOR_RIGHT)
	f:Show()
end
function UI.CacherInfobulle()
	GameTooltip:Hide()
	if bulleAide then bulleAide:Hide() end
end
function UI.Infobulle(cadre, titre, texte)
	cadre:SetScript("OnEnter", function(self) UI.MontrerInfobulle(self, titre, texte) end)
	cadre:SetScript("OnLeave", UI.CacherInfobulle)
end

local function Survol(cadre, alpha)
	local s = cadre:CreateTexture(nil, "HIGHLIGHT")
	s:SetAllPoints()
	s:SetColorTexture(1, 1, 1, alpha or 0.08)
	return s
end
UI.Survol = Survol

-- Son de clic des éléments du kit, sur PostClick : les pages posent leur propre OnClick avec
-- SetScript, ce qui effacerait une accroche sur OnClick. case = vrai : son de case cochée / décochée.
function UI.SonClic(b, case)
	b:SetScript("PostClick", function(self)
		if not ns.Son then return end
		if case then
			ns.Son(self.oui and "IG_MAINMENU_OPTION_CHECKBOX_ON" or "IG_MAINMENU_OPTION_CHECKBOX_OFF")
		else
			ns.Son("U_CHAT_SCROLL_BUTTON")
		end
	end)
end

-- Bouton plat : "or" (action principale), "fantome" (secondaire), "aide" (appel à l'aide)
function UI.Bouton(parent, texte, style, largeur, hauteur)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(largeur or 84, hauteur or 24)
	b.texte = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	b.texte:SetPoint("CENTER")
	b.texte:SetText(texte or "")
	if style == "or" then
		UI.Habiller(b, C.orFonce, C.ors)
		-- texte sombre sur l'or : sans l'ombre noire de la police du jeu, qui le rendait baveux
		b.texte:SetTextColor(0.07, 0.05, 0.02)
		b.texte:SetShadowOffset(0, 0)
		b.texte:SetShadowColor(0, 0, 0, 0)
	elseif style == "aide" then
		UI.Habiller(b, C.fondAide, C.bordAide)
		b.texte:SetFontObject("GameFontNormal")
		b.texte:SetTextColor(unpack(C.aide))
	else
		UI.Habiller(b, C.voile, C.bordMoyen)
		b.texte:SetTextColor(unpack(C.ors))
	end
	Survol(b)
	UI.SonClic(b)
	b.Ecrire = function(self, t) self.texte:SetText(t) end
	b.Activer = function(self, oui)
		self:SetEnabled(oui and true or false)
		self:SetAlpha(oui and 1 or 0.45)
	end
	return b
end

-- Bouton d'alerte (style « aide » : fond rouge sombre, bordure) avec l'icône d'alerte du jeu à gauche du
-- texte ; l'icône pulse doucement tant que le bouton est affiché (repli : un « ! » si l'icône manque)
function UI.BoutonAlerte(parent, texte, largeur, hauteur)
	local b = UI.Bouton(parent, texte, "aide", largeur or 150, hauteur or 30)
	b.icone = b:CreateTexture(nil, "OVERLAY")
	b.icone:SetSize(22, 22)
	b.icone:SetPoint("LEFT", b, "LEFT", 8, 0)
	local ok, pose = pcall(b.icone.SetTexture, b.icone, "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
	if not ok or pose == false then
		-- (SetTexture renvoie false si le fichier n'existe pas sur ce client)
		b.icone:SetTexture(nil)
		local point = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
		point:SetPoint("CENTER", b.icone, "CENTER", 0, 0)
		point:SetText("!")
		point:SetTextColor(unpack(C.aide))
	end
	b.texte:ClearAllPoints()
	b.texte:SetPoint("LEFT", b.icone, "RIGHT", 6, 0)
	b.texte:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	b.texte:SetJustifyH("LEFT")
	local t = 0
	b:SetScript("OnUpdate", function(self, ecoule)
		t = (t + (ecoule or 0)) % 2
		self.icone:SetAlpha(0.55 + 0.45 * math.abs(1 - t))
	end)
	return b
end

-- pastille ronde (compteur) : rouge, ou discrète (neutre)
-- Croix de fermeture plate : carré bordé, deux traits dorés en croix (texte « X » si le client ne
-- sait pas tourner une texture) ; fermer() au clic. Pas de son de clic : la fenêtre joue le sien.
function UI.Fermer(parent, fermer, taille)
	taille = taille or 28
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	UI.Habiller(b, { 0, 0, 0, 0 }) -- (pas de cadre : la croix seule, éclairée au survol)
	b:SetSize(taille, taille)
	local tourne = true
	for _, angle in ipairs({ 45, -45 }) do
		local t = b:CreateTexture(nil, "ARTWORK")
		UI.Teinter(t, C.ors)
		t:SetSize(taille * 0.55, 2)
		t:SetPoint("CENTER")
		if not (t.SetRotation and pcall(t.SetRotation, t, math.rad(angle))) then
			tourne = false
			t:Hide()
		end
	end
	if not tourne then
		local x = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		x:SetPoint("CENTER", 0, 0)
		x:SetText("X")
		x:SetTextColor(unpack(C.ors))
	end
	Survol(b, 0.1)
	b:SetScript("OnClick", function() if fermer then fermer() end end)
	return b
end

function UI.Pastille(parent, neutre)
	local p = CreateFrame("Frame", nil, parent)
	p:SetSize(20, 20)
	p.rond = p:CreateTexture(nil, "ARTWORK")
	p.rond:SetTexture(ROND)
	p.rond:SetAllPoints()
	UI.Teinter(p.rond, neutre and C.bord or C.rouge, 1, true)
	p.n = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	p.n:SetPoint("CENTER", 0, 0)
	if neutre then p.n:SetTextColor(unpack(C.ors)) end
	p.Ecrire = function(self, n)
		n = tonumber(n) or 0
		self.n:SetText(n > 9 and "9+" or tostring(n))
		self:SetShown(n > 0)
	end
	return p
end

-- carte (bloc) avec un titre doré et un compteur à droite ; c.vide = message quand elle est vide
function UI.Carte(parent, titre)
	local c = UI.Cadre(parent, C.carte, C.bord)
	c.titre = UI.Texte(c, "GameFontNormal", C.ors)
	c.titre:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -12)
	c.titre:SetText(titre or "")
	c.compte = UI.Texte(c, "GameFontHighlight", C.gris)
	c.compte:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -13)
	c.compte:SetJustifyH("RIGHT")
	c.vide = UI.Texte(c, "GameFontHighlight", C.gris)
	c.vide:SetPoint("TOPLEFT", c, "TOPLEFT", 14, -40)
	c.vide:SetPoint("RIGHT", c, "RIGHT", -14, 0)
	c.vide:SetWordWrap(true)
	return c
end

-- trait doré à gauche d'un élément choisi (caché au départ)
function UI.Accent(cadre, largeur)
	local t = cadre:CreateTexture(nil, "OVERLAY")
	UI.Teinter(t, C.orFonce)
	t:SetWidth(largeur or 2)
	t:SetPoint("TOPLEFT", cadre, "TOPLEFT", 0, 0)
	t:SetPoint("BOTTOMLEFT", cadre, "BOTTOMLEFT", 0, 0)
	t:Hide()
	return t
end

-- rangée cliquable façon carte (une ligne de liste) ; forte = choisie ou mise en avant : fond plus clair et
-- trait doré à gauche
function UI.Rangee(parent, hauteur)
	local r = CreateFrame("Button", nil, parent, "BackdropTemplate")
	UI.Habiller(r, C.carte, C.bord)
	r:SetHeight(hauteur or 64)
	Survol(r, 0.04)
	r.accent = UI.Accent(r)
	r.Fort = function(self, oui)
		self.fort = oui and true or false
		self:SetBackdropColor(unpack(oui and C.actif or C.carte))
		self.accent:SetShown(oui and true or false)
	end
	UI.SuivreEtat(r, function(self) if self.fort then self:Fort(true) end end)
	return r
end

--------------------------------------------------------------------------------
-- Portraits et rôles
--------------------------------------------------------------------------------

-- Portrait rond d'un joueur : son médaillon s'il est connu (ns.PortraitMembre de la carte : dernier reçu,
-- même en instance, ou lu dans mon groupe), sinon l'icône de sa classe dans un disque sombre
function UI.Portrait(parent, taille)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(taille, taille)
	f.fond = f:CreateTexture(nil, "BACKGROUND")
	f.fond:SetTexture(ROND)
	f.fond:SetAllPoints()
	f.fond:SetVertexColor(0.16, 0.13, 0.09, 1)
	f.image = f:CreateTexture(nil, "ARTWORK")
	f.image:SetAllPoints()
	f.Poser = function(self, cle, classe)
		local portrait = cle and ns.PortraitMembre and ns.PortraitMembre(cle)
		if portrait then
			self.image:SetTexture(portrait)
			self.image:SetTexCoord(0, 1, 0, 1)
			self.image:ClearAllPoints()
			self.image:SetAllPoints()
			self.fond:Hide()
			return
		end
		self.fond:Show()
		classe = classe or (ns.ClasseMembre and ns.ClasseMembre(cle))
		local coords = classe and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classe]
		self.image:ClearAllPoints()
		self.image:SetPoint("CENTER")
		self.image:SetSize(self:GetWidth() * 0.62, self:GetHeight() * 0.62)
		if coords then
			self.image:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
			self.image:SetTexCoord(unpack(coords))
		else
			self.image:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			self.image:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end
	return f
end

-- Places d'un groupe : un rond par place, plein à la couleur du rôle quand elle est prise, anneau
-- quand elle est libre (couleur du rôle recherché, ou doré si tous les rôles conviennent)
function UI.Places(parent, nombreMax)
	local f = CreateFrame("Frame", nil, parent)
	f.ronds = {}
	local TAILLE, ECART = 18, 4
	for i = 1, nombreMax do
		local r = f:CreateTexture(nil, "ARTWORK")
		r:SetSize(TAILLE, TAILLE)
		r:SetPoint("LEFT", f, "LEFT", (i - 1) * (TAILLE + ECART), 0)
		f.ronds[i] = r
	end
	f:SetSize(nombreMax * (TAILLE + ECART) - ECART, TAILLE)
	-- places = liste de { role = "tank"|"heal"|"dps"|nil, pris = vrai/faux }
	f.Poser = function(self, places)
		for i, r in ipairs(self.ronds) do
			local p = places[i]
			if p then
				local c = (p.role and UI.ROLES[p.role]) and (p.pris and UI.ROLES[p.role].plein or UI.ROLES[p.role].clair) or C.orFonce
				r:SetTexture(p.pris and ROND or ANNEAU)
				r:SetVertexColor(c[1], c[2], c[3], p.pris and 1 or 0.85)
				r:Show()
			else
				r:Hide()
			end
		end
	end
	return f
end

--------------------------------------------------------------------------------
-- Onglets, puces de filtre
--------------------------------------------------------------------------------

-- Onglets soulignés (comme « Parcourir | Mon groupe ») : choisir(i) est appelé au clic ;
-- o.Choisir(i) met à jour l'apparence ; o.Compte(i, n) ajoute un compteur
function UI.Onglets(parent, noms, choisir)
	local o = CreateFrame("Frame", nil, parent)
	o:SetHeight(34)
	o.boutons = {}
	local x = 0
	for i, nom in ipairs(noms) do
		local b = CreateFrame("Button", nil, o)
		b.texte = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		b.texte:SetPoint("CENTER", 0, 1)
		b.texte:SetText(nom)
		b.nom = nom
		local l = math.max(70, b.texte:GetStringWidth() + 26)
		b:SetSize(l, 34)
		b:SetPoint("BOTTOMLEFT", o, "BOTTOMLEFT", x, 0)
		x = x + l + 2
		b.trait = b:CreateTexture(nil, "OVERLAY")
		UI.Teinter(b.trait, C.orFonce)
		b.trait:SetHeight(2)
		b.trait:SetPoint("BOTTOMLEFT")
		b.trait:SetPoint("BOTTOMRIGHT")
		Survol(b, 0.05)
		b:SetScript("OnClick", function() choisir(i) end)
		UI.SonClic(b)
		o.boutons[i] = b
	end
	local filet = UI.Filet(o)
	filet:SetPoint("BOTTOMLEFT")
	filet:SetPoint("BOTTOMRIGHT")
	o.Choisir = function(self, i)
		self.choisi = i
		for j, b in ipairs(self.boutons) do
			b.trait:SetShown(j == i)
			b.texte:SetTextColor(unpack(j == i and C.ors or C.gris))
		end
	end
	UI.SuivreEtat(o, function(self) if self.choisi then self:Choisir(self.choisi) end end)
	o.Compte = function(self, i, n)
		local b = self.boutons[i]
		if b then b.texte:SetText(b.nom .. ((n and n > 0) and ("  |cff6fd08c(" .. n .. ")|r") or "")) end
	end
	return o
end

-- Puces de filtre (« Tout », « Donjons »…) : une seule choisie ; choisir(i) au clic
function UI.Puces(parent, noms, choisir)
	local p = CreateFrame("Frame", nil, parent)
	p:SetHeight(28)
	p.boutons = {}
	local x = 0
	for i, nom in ipairs(noms) do
		local b = CreateFrame("Button", nil, p, "BackdropTemplate")
		UI.Habiller(b, C.voile)
		b.texte = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		b.texte:SetPoint("CENTER")
		b.texte:SetText(nom)
		local l = b.texte:GetStringWidth() + 24
		b:SetSize(l, 26)
		b:SetPoint("LEFT", p, "LEFT", x, 0)
		x = x + l + 6
		Survol(b)
		b:SetScript("OnClick", function() choisir(i) end)
		UI.SonClic(b)
		p.boutons[i] = b
	end
	p:SetWidth(math.max(1, x - 6))
	p.Choisir = function(self, i)
		self.choisi = i
		for j, b in ipairs(self.boutons) do
			local oui = (j == i)
			b:SetBackdropColor(unpack(oui and C.actif or C.voile))
			b:SetBackdropBorderColor(unpack(oui and C.bordMoyen or { 0, 0, 0, 0 }))
			b.texte:SetTextColor(unpack(oui and C.ors or C.texte))
		end
	end
	UI.SuivreEtat(p, function(self) if self.choisi then self:Choisir(self.choisi) end end)
	return p
end

--------------------------------------------------------------------------------
-- Liste défilante
--------------------------------------------------------------------------------

-- Zone qui défile à la molette, avec une fine barre dorée à droite quand le contenu dépasse.
-- l.contenu : le cadre où poser les éléments ; l.Hauteur(h) : hauteur totale du contenu.
function UI.Liste(parent)
	local l = CreateFrame("ScrollFrame", nil, parent)
	local contenu = CreateFrame("Frame", nil, l)
	contenu:SetSize(1, 1)
	l:SetScrollChild(contenu)
	l.contenu = contenu
	local barre = l:CreateTexture(nil, "OVERLAY")
	UI.Teinter(barre, C.orFonce, 0.55)
	barre:SetWidth(3)
	barre:Hide()
	local function MajBarre()
		local h, total = l:GetHeight(), contenu:GetHeight()
		if not h or h <= 0 or total <= h + 1 then barre:Hide(); return end
		local hb = math.max(20, h * h / total)
		local y = (l:GetVerticalScroll() / (total - h)) * (h - hb)
		barre:ClearAllPoints()
		barre:SetPoint("TOPRIGHT", l, "TOPRIGHT", 0, -y)
		barre:SetHeight(hb)
		barre:Show()
	end
	l:EnableMouseWheel(true)
	l:SetScript("OnMouseWheel", function(self, sens)
		local max = math.max(0, contenu:GetHeight() - self:GetHeight())
		local v = math.min(max, math.max(0, self:GetVerticalScroll() - sens * 40))
		self:SetVerticalScroll(v)
		MajBarre()
	end)
	l:SetScript("OnSizeChanged", function(self, w)
		contenu:SetWidth(math.max(1, (w or self:GetWidth()) - 8))
		MajBarre()
	end)
	l.Hauteur = function(self, h)
		contenu:SetHeight(math.max(1, h))
		local max = math.max(0, h - self:GetHeight())
		if self:GetVerticalScroll() > max then self:SetVerticalScroll(max) end
		MajBarre()
	end
	l.Haut = function(self) self:SetVerticalScroll(0); MajBarre() end
	return l
end

--------------------------------------------------------------------------------
-- Saisie
--------------------------------------------------------------------------------

-- Champ de saisie sombre (bordure dorée quand il a le focus) ; indice = texte grisé quand il est vide
function UI.Champ(parent, largeur, indice, hauteur)
	local cadre = UI.Cadre(parent, C.champ, C.bord)
	cadre:SetSize(largeur, hauteur or 28)
	local e = CreateFrame("EditBox", nil, cadre)
	e:SetPoint("TOPLEFT", cadre, "TOPLEFT", 8, 0)
	e:SetPoint("BOTTOMRIGHT", cadre, "BOTTOMRIGHT", -8, 0)
	e:SetFontObject("GameFontHighlight")
	e:SetAutoFocus(false)
	e:SetTextColor(unpack(C.texte))
	local ind = UI.Texte(cadre, "GameFontHighlight", C.gris)
	ind:SetPoint("LEFT", e, "LEFT", 0, 0)
	ind:SetText(indice or "")
	local function MajIndice() ind:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
	e:SetScript("OnEditFocusGained", function() cadre:SetBackdropBorderColor(unpack(C.bordFort)); MajIndice() end)
	e:SetScript("OnEditFocusLost", function()
		cadre:SetBackdropBorderColor(unpack(C.bord)); MajIndice()
		if cadre.SurValider then cadre.SurValider(e:GetText() or "") end
	end)
	e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnTextChanged", function(self, parUtilisateur)
		MajIndice()
		if parUtilisateur and cadre.SurTexte then cadre.SurTexte(self:GetText() or "") end
	end)
	cadre.saisie = e
	cadre.Lire = function() return e:GetText() or "" end
	cadre.Ecrire = function(_, t) e:SetText(t or ""); MajIndice() end
	cadre:EnableMouse(true)
	cadre:SetScript("OnMouseDown", function() e:SetFocus() end)
	MajIndice()
	return cadre
end

-- Petite fenêtre de saisie au style du kit, à la place des fenêtres du jeu avec zone de texte
-- (StaticPopup + hasEditBox), où l'on ne pouvait pas toujours écrire sur Forever. Le champ prend le
-- focus à l'ouverture ; Entrée valide, Échap ferme.
--   o = { titre, texte, defaut, maxLettres (60), numerique, bouton ("Valider"), vide (accepter un texte
--         vide), valider = function(texte) }
local demande
function UI.DemanderTexte(o)
	if not demande then
		local f = CreateFrame("Frame", "GuildUpDemande", UIParent, "BackdropTemplate")
		UI.Habiller(f, C.fond, C.bordFort)
		f:SetSize(380, 150)
		f:SetPoint("CENTER", UIParent, "CENTER", 0, 140)
		f:SetFrameStrata("FULLSCREEN_DIALOG")
		f:SetToplevel(true)
		f:SetClampedToScreen(true)
		f:EnableMouse(true)
		f:SetMovable(true)
		f:RegisterForDrag("LeftButton")
		f:SetScript("OnDragStart", f.StartMoving)
		f:SetScript("OnDragStop", f.StopMovingOrSizing)
		f.titre = UI.Texte(f, "GameFontNormal", C.ors)
		f.titre:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -14)
		f.titre:SetPoint("RIGHT", f, "RIGHT", -40, 0)
		local x = UI.Fermer(f, function() f:Hide() end, 22)
		x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -10)
		f.texte = UI.Texte(f, "GameFontHighlight", C.texte)
		f.texte:SetPoint("TOPLEFT", f.titre, "BOTTOMLEFT", 0, -10)
		f.texte:SetWidth(348)
		f.texte:SetWordWrap(true)
		f.champ = UI.Champ(f, 348, "", 30)
		f.champ:SetPoint("TOPLEFT", f.texte, "BOTTOMLEFT", 0, -10)
		f.ok = UI.Bouton(f, "Valider", "or", 110, 28)
		f.ok:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
		f.annuler = UI.Bouton(f, "Annuler", "fantome", 90, 28)
		f.annuler:SetPoint("RIGHT", f.ok, "LEFT", -8, 0)
		local function Valider()
			local t = strtrim(f.champ.Lire() or "")
			if t == "" and not (f.o and f.o.vide) then f.champ.saisie:SetFocus(); return end
			local valider = f.o and f.o.valider
			f:Hide()
			if valider then valider(t) end
		end
		f.ok:SetScript("OnClick", Valider)
		f.annuler:SetScript("OnClick", function() f:Hide() end)
		f.champ.saisie:SetScript("OnEnterPressed", Valider)
		f.champ.saisie:SetScript("OnEscapePressed", function() f:Hide() end)
		f:SetScript("OnHide", function(self) self.champ.saisie:ClearFocus() end)
		tinsert(UISpecialFrames, "GuildUpDemande") -- Échap ferme
		demande = f
	end
	local f = demande
	f.o = o or {}
	f.titre:SetText(f.o.titre or "")
	f.texte:SetText(f.o.texte or "")
	f.ok:Ecrire(f.o.bouton or "Valider")
	f.champ.saisie:SetMaxLetters(f.o.maxLettres or 60)
	f.champ.saisie:SetNumeric(f.o.numerique and true or false)
	f.champ:Ecrire(f.o.defaut or "")
	local hTexte = (f.o.texte and f.o.texte ~= "") and (tonumber(f.texte:GetStringHeight()) or 14) or 0
	f:SetHeight(14 + 16 + 10 + hTexte + 10 + 30 + 16 + 28 + 14)
	f:Show()
	f:Raise()
	f.champ.saisie:SetFocus()
	f.champ.saisie:HighlightText()
end

-- Case à cocher : petit carré bordé, coche dorée ; changer(oui) au clic
function UI.Case(parent, texte, changer)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(22)
	b.carre = UI.Cadre(b, C.champ, C.bordMoyen)
	b.carre:SetSize(16, 16)
	b.carre:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.coche = b.carre:CreateTexture(nil, "OVERLAY")
	b.coche:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	UI.Teinter(b.coche, C.ors, 1, true)
	b.coche:SetPoint("CENTER")
	b.coche:SetSize(20, 20)
	b.texte = UI.Texte(b, "GameFontHighlight", C.texte)
	b.texte:SetPoint("LEFT", b.carre, "RIGHT", 8, 0)
	b.texte:SetText(texte or "")
	b:SetWidth(24 + b.texte:GetStringWidth())
	b.oui = false
	b.Poser = function(self, oui) self.oui = oui and true or false; self.coche:SetShown(self.oui) end
	b:SetScript("OnClick", function(self)
		self:Poser(not self.oui)
		if changer then changer(self.oui) end
	end)
	b:Poser(false)
	UI.SonClic(b, true)
	return b
end

-- Liste de choix : bouton qui montre la valeur et ouvre un menu sombre.
-- options = { { valeur, texte }, … } ; choisir(valeur) au choix ; c.Poser(valeur)
local menuChoix
function UI.Choix(parent, largeur, options, choisir)
	local c = CreateFrame("Button", nil, parent, "BackdropTemplate")
	UI.Habiller(c, C.champ, C.bord)
	c:SetSize(largeur, 28)
	c.texte = UI.Texte(c, "GameFontHighlight", C.texte)
	c.texte:SetPoint("LEFT", c, "LEFT", 8, 0)
	c.texte:SetPoint("RIGHT", c, "RIGHT", -20, 0)
	local fl = c:CreateTexture(nil, "OVERLAY")
	fl:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
	fl:SetSize(16, 16)
	fl:SetPoint("RIGHT", c, "RIGHT", -4, 0)
	Survol(c, 0.05)
	c.options = options
	c.Poser = function(self, valeur)
		self.valeur = valeur
		for _, o in ipairs(self.options) do if o[1] == valeur then self.texte:SetText(o[2]) end end
	end
	c:SetScript("OnClick", function(self)
		if not menuChoix then
			menuChoix = CreateFrame("Frame", "GuildUpMenuChoix", UIParent, "BackdropTemplate")
			UI.Habiller(menuChoix, { 0.05, 0.043, 0.035, 0.98 }, C.bordFort)
			menuChoix:SetFrameStrata("FULLSCREEN_DIALOG")
			menuChoix:SetClampedToScreen(true)
			menuChoix.lignes = {}
			menuChoix:SetScript("OnUpdate", function(m)
				if not m:IsMouseOver(20, -20, -20, 20) and not (m.ancre and m.ancre:IsMouseOver()) then m:Hide() end
			end)
			tinsert(UISpecialFrames, "GuildUpMenuChoix")
		end
		local m = menuChoix
		m.ancre = self
		for i, o in ipairs(self.options) do
			local l = m.lignes[i]
			if not l then
				l = CreateFrame("Button", nil, m)
				l:SetHeight(22)
				l.texte = UI.Texte(l, "GameFontHighlight", C.texte)
				l.texte:SetPoint("LEFT", l, "LEFT", 8, 0)
				Survol(l)
				m.lignes[i] = l
			end
			l:ClearAllPoints()
			l:SetPoint("TOPLEFT", m, "TOPLEFT", 2, -2 - (i - 1) * 22)
			l:SetPoint("RIGHT", m, "RIGHT", -2, 0)
			l.texte:SetText(o[2])
			l.texte:SetTextColor(unpack(o[1] == self.valeur and C.ors or C.texte))
			l:SetScript("OnClick", function()
				m:Hide()
				self:Poser(o[1])
				if choisir then choisir(o[1]) end
			end)
			l:Show()
		end
		for i = #self.options + 1, #m.lignes do m.lignes[i]:Hide() end
		m:SetSize(math.max(self:GetWidth(), 120), #self.options * 22 + 4)
		m:ClearAllPoints()
		m:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
		m:Show()
	end)
	return c
end

-- Curseur : piste fine, partie remplie dorée, poignée ronde, valeur écrite à droite (c.valeur).
-- changer(valeur) quand on relâche la poignée, qu'on clique sur la piste ou à la molette (pas pendant le
-- glissement : la valeur peut changer la taille de la fenêtre qui contient le curseur) ;
-- c:Poser(valeur) sans appeler changer (ignoré pendant un glissement) ; c.Format(valeur) → texte affiché
-- (deux décimales au plus, virgule)
function UI.Curseur(parent, largeur, min, max, pas, changer)
	local c = CreateFrame("Slider", nil, parent)
	c:SetSize(largeur, 16)
	if c.SetOrientation then c:SetOrientation("HORIZONTAL") end
	c:SetMinMaxValues(min, max)
	c:SetValueStep(pas)
	if c.SetObeyStepOnDrag then c:SetObeyStepOnDrag(true) end
	c:EnableMouse(true)
	c:EnableMouseWheel(true)
	local piste = c:CreateTexture(nil, "BACKGROUND")
	piste:SetColorTexture(0.165, 0.137, 0.094, 1)
	piste:SetHeight(4)
	piste:SetPoint("LEFT", c, "LEFT", 0, 0)
	piste:SetPoint("RIGHT", c, "RIGHT", 0, 0)
	local plein = c:CreateTexture(nil, "ARTWORK")
	UI.Teinter(plein, C.orFonce)
	plein:SetHeight(4)
	plein:SetPoint("LEFT", piste, "LEFT", 0, 0)
	-- poignée : un objet texture si le client l'accepte, sinon un chemin de fichier
	local poignee = c:CreateTexture(nil, "OVERLAY")
	poignee:SetTexture(ROND)
	poignee:SetSize(14, 14)
	if not pcall(c.SetThumbTexture, c, poignee) then
		c:SetThumbTexture(ROND)
		poignee = c.GetThumbTexture and c:GetThumbTexture() or poignee
		poignee:SetSize(14, 14)
	end
	UI.Teinter(poignee, C.ors, 1, true)
	c.valeur = UI.Texte(c, "GameFontHighlight", C.gris)
	c.valeur:SetPoint("LEFT", c, "RIGHT", 10, 0)
	c.Format = function(v)
		local t = ("%.2f"):format(v):gsub("0$", "")
		return (t:gsub("%.", ","))
	end
	local function Arrondi(v) return math.max(min, math.min(max, math.floor(v / pas + 0.5) * pas)) end
	local pose = false
	c:SetScript("OnValueChanged", function(self, v)
		v = Arrondi(v)
		local part = (max > min) and (v - min) / (max - min) or 0
		plein:SetWidth(math.max(1, part * (largeur - 14) + 7))
		self.valeur:SetText(self.Format(v))
	end)
	local function Valider(self)
		if changer and not pose then changer(Arrondi(self:GetValue())) end
	end
	c:SetScript("OnMouseUp", Valider)
	c:SetScript("OnMouseWheel", function(self, sens)
		self:SetValue(Arrondi(self:GetValue() + sens * pas))
		Valider(self)
	end)
	c.Poser = function(self, v)
		if self.IsDraggingThumb and self:IsDraggingThumb() then return end -- (rafraîchissement pendant un glissement)
		pose = true
		self:SetValue(Arrondi(v))
		pose = false
	end
	return c
end

--------------------------------------------------------------------------------
-- Divers
--------------------------------------------------------------------------------

function UI.IlYa(quand)
	local s = math.max(0, time() - (quand or time()))
	if s < 60 then return "à l'instant" end
	if s < 3600 then return "il y a " .. math.floor(s / 60) .. " min" end
	if s < 86400 then return "il y a " .. math.floor(s / 3600) .. " h" end
	return "il y a " .. math.floor(s / 86400) .. " j"
end

-- Chuchoter à un membre (clé normalisée, nom affiché en secours)
function UI.Chuchoter(cle, nom)
	local n = (cle and ns.NomListeGuilde and ns.NomListeGuilde(cle)) or ns.NomCourt(nom or "")
	if cle and cle:find("#test", 1, true) then n = UnitName("player") end
	if ChatFrame_SendTell then ChatFrame_SendTell(n)
	elseif ChatFrame_OpenChat then ChatFrame_OpenChat("/w " .. n .. " ") end
end
