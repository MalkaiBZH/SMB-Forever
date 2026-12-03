-- Exemple d'habillage pour SMB Forever (GuildUpSMB) : un autre addon change son apparence.
--
-- Pour l'essayer : copier le dossier GuildUpSMB_Glace dans Interface\AddOns, relancer le jeu, puis
-- /smb options, onglet Apparence, habillage « Glace » (ou /smb habillage glace).
-- Pour faire le tien : copier ce dossier sous un autre nom, changer l'identifiant "glace" et les couleurs.
-- Le .toc doit dépendre de GuildUpSMB (## Dependencies: GuildUpSMB) : il est alors chargé après lui.
--
-- Tout est facultatif dans la définition : ce que tu ne donnes pas reste comme dans l'habillage d'origine.

local NOM_ADDON = ...

-- (SMB Forever absent, ou trop ancien pour les habillages : rien à faire)
if not (GuildUpSMB and GuildUpSMB.AjouterHabillage) then return end

local ok, raison = GuildUpSMB.AjouterHabillage("glace", {
	nom = "Glace",          -- le nom montré dans la liste
	auteur = "l'exemple",   -- montré après le nom : « Glace (par l'exemple) »

	-- Couleurs : { rouge, vert, bleu } entre 0 et 1, plus l'opacité pour les fonds.
	couleurs = {
		fond      = { 0.045, 0.070, 0.095, 0.97 }, -- la fenêtre
		bandeau   = { 0.030, 0.050, 0.070, 1 },    -- son bandeau du haut
		menu      = { 0.034, 0.055, 0.076, 1 },    -- le menu de gauche
		carte     = { 0.070, 0.105, 0.140, 1 },    -- une surface posée sur le fond
		champ     = { 0.028, 0.045, 0.062, 1 },    -- champ de saisie, case à cocher
		bord      = { 0.100, 0.150, 0.200, 1 },    -- contour à peine visible, filets
		bordMoyen = { 0.180, 0.330, 0.430, 1 },    -- boutons secondaires, éléments choisis
		bordFort  = { 0.240, 0.460, 0.580, 1 },    -- fenêtres, champ qui a le focus
		actif     = { 0.110, 0.170, 0.225, 1 },    -- fond d'un élément choisi
		ors       = { 0.640, 0.930, 1.000 },       -- l'accent clair : titres, texte des boutons
		orFonce   = { 0.300, 0.740, 0.900 },       -- l'accent plein : bouton principal, traits
		texte     = { 0.880, 0.930, 0.960 },
		gris      = { 0.520, 0.620, 0.680 },       -- texte secondaire
		-- (non donnés ici, donc inchangés : voile, rouge, vert, aide, fondAide, bordAide)
	},

	-- Couleurs des rôles : « plein » (place prise, bouton actif) et « clair » (texte).
	roles = {
		tank = { plein = { 0.16, 0.42, 0.78 }, clair = { 0.50, 0.74, 1.00 } },
	},

	-- Textures des cadres. Par défaut : un fond uni et une bordure d'un pixel. On peut donner ses propres
	-- images (fond, bord : chemins de textures), l'épaisseur de la bordure, une marge, une mosaïque.
	cadre = { epaisseur = 1 },

	-- Retouches : une fonction par genre d'élément, appelée à chaque élément créé tant que cet habillage est
	-- en vigueur, avec l'élément puis les arguments de sa création. Genres : Cadre, Bouton, BoutonAlerte,
	-- Fermer, Pastille, Carte, Rangee, Portrait, Places, Onglets, Puces, Liste, Champ, Case, Choix, Curseur,
	-- et Fenetre, Bulle, Medaillon, Infobulle. Les éléments créés avant le choix de l'habillage ne sont pas
	-- retouchés : d'où le bouton « Recharger l'interface » de l'onglet Apparence.
	elements = {
		-- un liseré clair en haut de chaque carte
		Carte = function(carte)
			local lisere = carte:CreateTexture(nil, "OVERLAY")
			lisere:SetColorTexture(0.64, 0.93, 1, 0.35)
			lisere:SetHeight(1)
			lisere:SetPoint("TOPLEFT", carte, "TOPLEFT", 1, -1)
			lisere:SetPoint("TOPRIGHT", carte, "TOPRIGHT", -1, -1)
		end,
	},

	-- Appelée à chaque fois que l'habillage est appliqué (choix du joueur, connexion), avec le kit
	-- d'interface et une copie de la palette en vigueur.
	appliquer = function(kit, couleurs) end,
})
if not ok then print(NOM_ADDON .. " : habillage refusé par SMB Forever (" .. tostring(raison) .. ")") end

-- Autres portes d'entrée, sans habillage :
--   GuildUpSMB.SurElement("Bouton", function(bouton, parent, texte, style) … end)   chaque bouton créé
--   GuildUpSMB.SurHabillage(function(id, couleurs) … end)                           chaque changement d'habillage
--   GuildUpSMB.Couleurs()   la palette en vigueur        GuildUpSMB.Habillages()   la liste
