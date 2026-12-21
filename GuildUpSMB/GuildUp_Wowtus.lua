-- GuildUpSMB : le WoWTUS de la guilde (onglet « WoWTUS » de la page Jeux, /smb wowtus, préfixe "GuildUpMot").
-- Le jeu s'appelait « Motus » jusqu'en 7.10.1 : le nom affiché et les noms ns.* ont changé, mais les
-- identifiants rangés gardent l'ancien (préfixe "GuildUpMot", catégorie de bulle « motus », GuildUpDB.motus,
-- identifiant d'onglet "motus"), sinon les parties en cours, les scores de la semaine et les cases décochées
-- des joueurs partiraient avec le renommage.
-- Un seul mot par jour, le même pour toute la guilde : il est tiré de la date (heure du serveur) et de
-- ns.MOTS_WOWTUS (GuildUp_Mots.lua), donc tout le monde a le même sans que rien ne circule. Sa longueur
-- change avec le jour, de 5 à 8 lettres ; la première lettre est donnée et six lignes sont offertes.
-- Les couleurs d'une proposition : or = bonne lettre bien placée, bronze = bonne lettre mal placée,
-- sombre = lettre absente. Les lettres en double sont comptées en deux passes, comme au Motus de la télé
-- (ABIME contre AMBRE : le M bien placé d'abord, ce qui reste ensuite). Le clavier de l'écran se colore
-- de la même façon, avec ce qu'on sait de chaque lettre.
-- N'importe quelle suite de lettres est acceptée comme proposition : l'addon ne connaît que 1 300 mots et
-- refuser tout le reste rendrait le jeu pénible.
--
-- La partie se commence en vol, sur un griffon ou un hippogriffe : au sol, une partie pas encore commencée
-- reste fermée. Tout passe par Ouvert(), et une seule ligne du fichier ajoute une proposition à la partie
-- (dans Valider) : elle est derrière ce test, comme la frappe des lettres. Le vol est lu par SurLeVol(), par
-- UnitOnTaxi (appel protégé : rien ne dit que le client Forever l'ait) ; à défaut, PLAYER_CONTROL_LOST ne
-- suffit pas — il part aussi sur un charme, une cinématique ou certains étourdissements — et le repli exige
-- en plus qu'une carte des vols ait été ouverte ou fermée dans les DELAI_TAXI secondes d'avant, donc qu'on
-- vienne de payer un trajet.
-- Une partie est commencée (partie.commencee) dès que son chrono a tourné en vol, l'onglet ouvert, ou
-- qu'elle a une ligne jouée. Depuis la 7.13.0, elle reste alors ouverte après l'atterrissage, jusqu'au mot
-- trouvé ou perdu (ou jusqu'au lendemain) : le chrono continue, l'onglet ouvert, même au sol. Une bulle
-- (catégorie « motus », affichée « WoWTUS » dans les options) propose le mot du jour au décollage, une fois
-- par vol, et seulement s'il reste à trouver.
--
-- Les points du jour : 100 de base, plus une seconde gagnée = un point (180 au plus), plus 25 par ligne
-- laissée, plus 20 par lettre au-delà de cinq. Rien du tout si le mot n'est pas trouvé. Trois classements :
-- celui du jour ; celui de la semaine, qui additionne les points de chaque jour joué depuis lundi et
-- repart à zéro le lundi suivant (le jour 0, 1er janvier 1970, était un jeudi : d'où le décalage de 3 dans
-- Lundi()) ; et celui de toujours (7.13.0), le total de chacun depuis qu'il joue, jamais oublié
-- (GuildUpDB.motus.toujours[clé] = { p = points, n = mots trouvés, d = dernier jour compté }). Ce total
-- démarre avec les JOURS_GARDES jours déjà dans l'historique ; un jour n'y est compté qu'une fois (d).
-- Les records (7.14.0), dans la même fiche : parties jouées, défaites comprises (j, et dj le dernier jour
-- compté), et meilleur temps pour trouver le mot (r secondes, le jour rj). L'onglet Records montre les
-- RAPIDES meilleurs temps, puis la meilleure moyenne de points par partie (MIN_PARTIES parties au moins).
-- Une défaite n'est connue que par la partie du jour (G) : celles d'avant la 7.14.0 ne comptent pas.
-- Une bulle (BulleRecord) part quand un temps joué en direct entre sur ce podium ou y monte, s'il déloge
-- quelqu'un ; jamais pour un record ancien reçu du relais.
-- La série (7.15.0), dans la même fiche : s jours de suite avec un mot trouvé, le dernier étant sj. Elle
-- part de l'historique, avance d'un jour à chaque mot trouvé le lendemain, et s'éteint si sj est plus vieux
-- qu'hier. Affichée dans les classements du jour et de toujours dès deux jours.
-- Les anciens membres (7.15.2) : dès que la liste de guilde montre qu'un membre est parti (parti dans sa
-- fiche de toujours : l'heure où on l'a vu absent), il quitte les classements de toujours et les records, ne circule plus, et
-- ce qu'on reçoit encore de lui est ignoré ; sa fiche est effacée après OUBLI_ANCIENS (30 jours). S'il
-- revient avant, il retrouve tout.
--
-- Réseau (canal GUILD, préfixe "GuildUpMot") :
--   S~jour~points~secondes~lignes   mon score du jour (nombres en base 36)
--   H~lundi~points…                 mes points de la semaine, un nombre par jour depuis lundi (0 = pas
--                                   joué) : le classement de la semaine se remplit même chez ceux qui
--                                   n'étaient pas connectés les jours d'avant
--   G~clé~jour~secondes~ESSAI1,ESSAI2…  la partie du jour d'un personnage, lignes jouées comprises (7.12.1)
--   T~clé:points:mots:jour,…        totaux de toujours (7.13.0), plusieurs membres par message ; on garde
--                                   le plus grand total reçu pour chacun
--   M~clé:parties:jour:secondes:jour du record,…  parties jouées (défaites comprises) et meilleur temps
--                                   (7.14.0), plusieurs membres par message ; le plus grand nombre de
--                                   parties et le temps le plus court l'emportent
--   D~clé:jours de suite:dernier jour,…  séries encore vivantes (7.15.0), plusieurs membres par message ; la
--                                   plus récente l'emporte, puis la plus longue
--   C~points:mots:jour:parties:dernier jour:record:jour du record:série:dernier jour de série  « ma fiche de
--                                   toujours est exactement celle-là » (7.20.0, /smb wowtus corriger) : chez les
--                                   autres elle REMPLACE ce qu'ils avaient de moi, à la hausse comme à la
--                                   baisse. C'est le seul chemin de réparation : T, M et D fusionnent par
--                                   maximum, donc un total parti faux une fois se propageait et devenait
--                                   définitif. Seul l'expéditeur fait autorité, et seulement sur sa propre
--                                   fiche : un C reçu pour la clé de quelqu'un d'autre est ignoré. À noter que
--                                   si c'est la fiche de l'intéressé qui est fausse, rien ne peut la
--                                   recalculer : l'historique ne garde que JOURS_GARDES jours, la fiche est le
--                                   seul cumul de longue durée.
--   Q                               « renvoyez-moi vos scores », à la connexion, et en ouvrant l'onglet au plus
--                                   une fois toutes les DELAI_DEMANDE secondes ; on répond S, H, G, T, M et D
--                                   (les miens), et le relais (ns.EstLeRelais) renvoie en plus la partie de
--                                   celui qui demande, et tous les totaux, records et séries qu'il connaît
-- Ma partie : GuildUpDB.motus.partie, commune aux personnages du compte (comme le WoWdex). Les scores du
-- jour : GuildUpDB.motus.guilde, oubliés dès que le jour change. Les points jour par jour de chacun :
-- GuildUpDB.motus.histo[clé][jour], oubliés au bout de JOURS_GARDES jours.
-- Une partie par jour, même sur deux PC : GuildUpDB n'existe que sur le PC où il est rangé, donc avant la
-- 7.12.1 le même personnage retrouvait une grille neuve sur un autre PC. Depuis, chaque ligne jouée part à la
-- guilde (G), chacun garde les parties du jour (GuildUpDB.motus.parties), et à la connexion le relais
-- renvoie au joueur la sienne : s'il en a joué plus ailleurs, sa grille la reprend (Rattraper), victoire ou
-- défaite comprise. Il faut qu'un membre ait été connecté entre-temps pour la garder.

local NOM_ADDON, ns = ...

local PREFIXE = "GuildUpMot"
local MINI, MAXI = 5, 8        -- longueurs possibles du mot du jour
local ESSAIS = 6               -- lignes offertes
local BASE_POINTS = 100
local BONUS_TEMPS = 180        -- une seconde gagnée = un point, jusqu'à ce plafond
local BONUS_LIGNE = 25         -- par ligne laissée
local BONUS_LETTRE = 20        -- par lettre au-delà de MINI
local CASE, ECART = 42, 6      -- taille d'une case de la grille et espace entre deux
local TOUCHE = 26              -- taille d'une touche du clavier de l'écran
local CLASSEMENT_MAX = 12
local RAPIDES = 3              -- les records : les trois meilleurs temps
local MIN_PARTIES = 3          -- parties jouées pour entrer au classement de la moyenne
local OUBLI_ANCIENS = 30 * 86400 -- un membre parti de la guilde est effacé des classements de toujours après 30 jours
local PAS_RANG = 35            -- hauteur d'une ligne du classement
local JOURS_GARDES = 14        -- au-delà, les scores passés sont oubliés
local DELAI_TAXI = 20          -- secondes entre la carte des vols fermée et le décollage (repli sans UnitOnTaxi)
local DELAI_DEMANDE = 600      -- secondes entre deux « Q » envoyés en ouvrant l'onglet (la connexion en envoie toujours un)

local Maintenant = ns.Maintenant
local Normaliser = ns.Normaliser
local MaCle = ns.MaCle
local NomJoueur = ns.NomJoueur
local Base36 = ns.Base36
local Simplifier = ns.Simplifier

local JUSTE, AILLEURS, ABSENT, VIDE = 1, 2, 3, 4

local vue           -- le cadre de l'onglet, créé à la première ouverture de la page Jeux
local partie        -- ma partie du jour (table rangée dans GuildUpDB)
local controlePerdu = false
local dernierTaxi = 0   -- quand la carte des vols a été fermée pour la dernière fois
local bulleFaite = false
local MajFenetre

--------------------------------------------------------------------------------
-- Données : les mots, le mot du jour
--------------------------------------------------------------------------------

local MOTS
local function Mots()
	if MOTS then return MOTS end
	MOTS = {}
	for n, bloc in (ns.MOTS_WOWTUS or ""):gmatch("(%d+)|([^\r\n]*)") do
		local taille = tonumber(n)
		if taille and taille >= MINI and taille <= MAXI and #bloc >= taille then
			local liste = {}
			for i = 1, #bloc - taille + 1, taille do liste[#liste + 1] = bloc:sub(i, i + taille - 1) end
			MOTS[taille] = liste
		end
	end
	ns.MOTS_WOWTUS = nil -- le texte brut n'est plus utile
	return MOTS
end

local function Jour(quand)
	return math.floor((quand or Maintenant()) / 86400)
end

local function Secondes(n)
	n = math.floor(n or 0)
	if n < 60 then return ("%d s"):format(n) end
	return ("%d min %02d s"):format(math.floor(n / 60), n % 60)
end

-- Le mot du jour. Rien de hasardeux : math.random dépendrait de la graine du client et chacun aurait son
-- mot. La longueur tourne (5, 6, 7, 8, 5…) ; dans la liste de cette longueur, on avance d'un pas premier à
-- chaque fois que cette longueur revient. Le pas étant premier et plus grand que n'importe quelle liste, il
-- n'a aucun diviseur commun avec elle : tous les mots d'une longueur passent avant qu'un seul revienne,
-- soit plus de trois ans. (Compter en jours au lieu de compter les tours ne marcherait pas : un pas de
-- quatre jours et une liste de longueur paire ont 2 en commun, et la moitié des mots ne sortirait jamais.)
local PAS = 7919

local function MotDuJour(jour)
	local m = Mots()
	local tailles = {}
	for t = MINI, MAXI do
		if m[t] and #m[t] > 0 then tailles[#tailles + 1] = t end
	end
	if #tailles == 0 then return nil end
	jour = jour or 0
	local liste = m[tailles[1 + (jour % #tailles)]]
	local tour = math.floor(jour / #tailles) -- combien de fois cette longueur est déjà venue
	return liste[1 + ((tour * PAS) % #liste)]
end

--------------------------------------------------------------------------------
-- Ma partie et les scores de la guilde, gardés dans GuildUpDB
--------------------------------------------------------------------------------

local function Coffre()
	local db = ns.DB and ns.DB()
	if not db then return nil end
	if type(db.motus) ~= "table" then db.motus = {} end
	return db.motus
end

local function Neuve(jour)
	local mot = MotDuJour(jour)
	return { jour = jour, mot = mot, lignes = {}, secondes = 0, fini = (mot == nil) }
end

-- Ma partie du jour. Tant que GuildUpDB n'est pas chargé (au tout début), elle est jetable et rien
-- n'est gardé : partie reste nil, donc le chrono ne tourne pas et aucun score n'est noté.
local function Charger()
	local jour = Jour()
	if partie and partie.jour == jour then return partie end
	local coffre = Coffre()
	if not coffre then return Neuve(jour) end
	local gardee = coffre.partie
	if type(gardee) == "table" and gardee.jour == jour and type(gardee.mot) == "string" then
		partie = gardee
		if type(partie.lignes) ~= "table" then partie.lignes = {} end
		partie.secondes = tonumber(partie.secondes) or 0
	else
		partie = Neuve(jour)
		coffre.partie = partie
	end
	return partie
end

local function Scores()
	local coffre = Coffre()
	if not coffre then return {} end
	local jour = Jour()
	if type(coffre.guilde) ~= "table" or coffre.guilde.jour ~= jour then
		coffre.guilde = { jour = jour }
	end
	return coffre.guilde
end

-- Les parties du jour de chacun (lignes jouées et secondes), pour les rendre au joueur qui change de PC
local function Parties()
	local coffre = Coffre()
	if not coffre then return {} end
	local jour = Jour()
	if type(coffre.parties) ~= "table" or coffre.parties.jour ~= jour then
		coffre.parties = { jour = jour }
	end
	return coffre.parties
end

-- Le lundi de la semaine d'un jour. Le jour 0 (1er janvier 1970) était un jeudi, d'où le décalage de 3.
local function Lundi(jour)
	return jour - ((jour + 3) % 7)
end

-- Les points de chacun, jour par jour : GuildUpDB.motus.histo[clé][jour] = points. C'est ce qui permet le
-- classement de la semaine ; au-delà de JOURS_GARDES, tout est oublié pour que la table ne grossisse pas.
local function Histo()
	local coffre = Coffre()
	if not coffre then return {} end
	if type(coffre.histo) ~= "table" then coffre.histo = {} end
	local limite = Jour() - JOURS_GARDES
	for cle, jours in pairs(coffre.histo) do
		if type(jours) ~= "table" then
			coffre.histo[cle] = nil
		else
			local reste = false
			for j in pairs(jours) do
				if type(j) ~= "number" or j < limite then jours[j] = nil else reste = true end
			end
			if not reste then coffre.histo[cle] = nil end
		end
	end
	return coffre.histo
end

local Compter -- (plus bas) le total de toujours

-- Tout score noté, le mien comme ceux reçus, compte aussi pour le total de toujours
local function Noter(cle, jour, points)
	if not (cle and jour and points) or points <= 0 then return end
	local h = Histo()
	h[cle] = h[cle] or {}
	if not h[cle][jour] or points > h[cle][jour] then h[cle][jour] = points end
	Compter(cle, jour, points)
end

-- Le total de toujours de chacun : GuildUpDB.motus.toujours[clé] = { p = points, n = mots trouvés, d = dernier
-- jour compté }. À sa création (7.13.0), il part de ce que l'historique garde encore (JOURS_GARDES jours).
local function Toujours()
	local coffre = Coffre()
	if not coffre then return {} end
	if type(coffre.toujours) ~= "table" then
		coffre.toujours = {}
		for cle, jours in pairs(Histo()) do
			local t = { p = 0, n = 0, d = 0 }
			for j, p in pairs(jours) do
				if type(p) == "number" and p > 0 then
					t.p, t.n = t.p + p, t.n + 1
					if j > t.d then t.d = j end
				end
			end
			t.j, t.dj = t.n, t.d -- les défaites d'avant la 7.14.0 ne sont connues de personne
			if t.p > 0 then coffre.toujours[cle] = t end
		end
	end
	return coffre.toujours
end

-- La fiche de toujours d'un membre, créée vide au besoin
local function Fiche(cle)
	local tous = Toujours()
	local t = tous[cle]
	if type(t) ~= "table" then t = { p = 0, n = 0, d = 0 } ; tous[cle] = t end
	return t
end

-- Parties jouées : au moins autant que de mots trouvés (un total reçu par T peut avoir pris de l'avance)
local function NombreParties(t)
	return math.max(t.j or 0, t.n or 0)
end

-- Une partie finie, gagnée ou perdue, comptée une seule fois par jour (dj = dernier jour compté). Si ce
-- jour est déjà dans les mots trouvés (d), la partie y est déjà : on ne l'ajoute pas une deuxième fois.
local function Jouee(cle, jour)
	if not (cle and jour) then return end
	local t = Fiche(cle)
	if jour <= (t.dj or 0) then return end
	t.j = NombreParties(t) + ((jour <= (t.d or 0)) and 0 or 1)
	t.dj = jour
end

-- Un ancien membre, parti de la guilde ? Seule la liste de guilde le dit (ns.MembreGuilde : nil tant qu'elle
-- n'est pas lue). Le jour où on le voit absent de la liste est noté (parti) : il quitte aussitôt les
-- classements de toujours et les records, ne circule plus, et sa fiche est effacée OUBLI_ANCIENS secondes
-- plus tard (s'il revient d'ici là, rien n'est perdu). Tant que la liste n'est pas lue, on garde ce qu'on
-- savait.
local function Parti(cle, t)
	local membre = ns.MembreGuilde and ns.MembreGuilde(cle)
	if membre == nil then return t.parti ~= nil end
	if membre then
		t.parti = nil
		return false
	end
	t.parti = t.parti or Maintenant()
	return true
end

-- Un nom qu'on sait hors de la guilde : on n'en reçoit plus rien (un relais resté sur une vieille version
-- le renverrait sinon après qu'on l'a oublié)
local function HorsGuilde(cle)
	return ns.MembreGuilde ~= nil and ns.MembreGuilde(cle) == false
end

-- Les fiches de toujours encore à montrer : les membres de la guilde (et ceux dont on ne sait rien encore).
-- Efface au passage les anciens partis depuis plus de OUBLI_ANCIENS secondes.
local function Membres()
	local tous, liste = Toujours(), {}
	local maintenant = Maintenant()
	for cle, t in pairs(tous) do
		if type(t) ~= "table" then
			tous[cle] = nil
		elseif not Parti(cle, t) then
			liste[cle] = t
		elseif maintenant - t.parti > OUBLI_ANCIENS then
			tous[cle] = nil
		end
	end
	return liste
end

-- Les meilleurs temps de la guilde, du plus rapide au plus lent (un par membre ; à temps égal, le premier à
-- l'avoir fait passe devant)
local function ListeRapides()
	local liste = {}
	for cle, t in pairs(Membres()) do
		if t.r then liste[#liste + 1] = { cle = cle, r = t.r, rj = t.rj or 0 } end
	end
	table.sort(liste, function(a, b)
		if a.r ~= b.r then return a.r < b.r end
		if a.rj ~= b.rj then return a.rj < b.rj end
		return a.cle < b.cle
	end)
	return liste
end

local function RangRapide(liste, cle)
	for i, e in ipairs(liste) do
		if e.cle == cle then return i end
	end
	return nil
end

local function Ordinal(n)
	return n == 1 and "1re" or ("%de"):format(n)
end

-- Une bulle quand un temps entre sur le podium des plus rapides ou y monte. Seulement s'il déloge
-- quelqu'un : un podium pas encore plein (les premiers jours) ne fait rien sonner, sauf pour la 1re place
-- prise à un autre.
local function BulleRecord(cle, avant, apres, secondes)
	local rang = RangRapide(apres, cle)
	if not rang or rang > RAPIDES then return end
	local ancien = RangRapide(avant, cle)
	if ancien and ancien <= rang then return end
	local chef = avant[1] and avant[1].cle
	if #avant < RAPIDES and not (rang == 1 and chef and chef ~= cle) then return end
	if not ns.Notifier then return end
	local texte
	if cle == MaCle() then
		texte = rang == 1
			and ("Nouveau record : |cffffd100%s|r, tu es le plus rapide de la guilde !"):format(Secondes(secondes))
			or ("Tu montes à la |cffffd100%s place|r des plus rapides, en %s."):format(Ordinal(rang), Secondes(secondes))
	else
		texte = rang == 1
			and ("%s bat le record : |cffffd100%s|r, le temps le plus rapide de la guilde !")
				:format(NomJoueur(cle), Secondes(secondes))
			or ("%s monte à la |cffffd100%s place|r des plus rapides, en %s.")
				:format(NomJoueur(cle), Ordinal(rang), Secondes(secondes))
	end
	ns.Notifier("motus", "WoWTUS", texte, nil, function()
		if vue then vue.mode = "records" end
		if ns.MontrerWowtus then ns.MontrerWowtus() end
	end)
end

-- Le meilleur temps d'un membre pour trouver le mot (r, en secondes, et le jour rj). « direct » : une partie
-- qui vient de se jouer (pas un record ancien relayé à la connexion), qui peut faire sonner une bulle.
local function Chrono(cle, jour, secondes, direct)
	secondes = tonumber(secondes)
	if not (cle and jour and secondes) or secondes < 0 then return end
	secondes = math.floor(secondes)
	local t = Fiche(cle)
	if t.r and secondes >= t.r then return end
	local avant = direct and ListeRapides()
	t.r, t.rj = secondes, jour
	if direct then BulleRecord(cle, avant, ListeRapides(), secondes) end
end

-- La série : jours de suite avec un mot trouvé (s jours, le dernier sj). Elle part de l'historique la
-- première fois (JOURS_GARDES jours au plus), puis avance d'un jour à chaque mot trouvé le lendemain du
-- précédent ; un jour sans mot trouvé la remet à 1 au mot suivant.
local function Enchainer(cle, jour)
	local t = Fiche(cle)
	if not t.sj then
		local jours = Histo()[cle] or {}
		local dernier = 0
		for j, p in pairs(jours) do
			if type(p) == "number" and p > 0 and j > dernier then dernier = j end
		end
		if dernier == 0 then dernier = jour end
		local s = 0
		while (jours[dernier - s] or 0) > 0 do s = s + 1 end
		t.s, t.sj = math.max(1, s), dernier
	end
	if jour <= t.sj then return end
	t.s = (jour == t.sj + 1) and ((t.s or 0) + 1) or 1
	t.sj = jour
end

-- La série affichée : encore vivante si le dernier mot trouvé date d'aujourd'hui ou d'hier
local function SerieDe(t)
	if type(t) ~= "table" or not t.sj or t.sj < Jour() - 1 then return 0 end
	return t.s or 0
end

-- Un mot trouvé, ajouté au total de toujours, une seule fois par jour (on ne remonte jamais avant le
-- dernier jour compté : un total plus complet arrive de toute façon par le message T)
Compter = function(cle, jour, points)
	if not (cle and jour and points) or points <= 0 then return end
	Jouee(cle, jour) -- avant le total : Jouee regarde si ce jour y est déjà
	Enchainer(cle, jour)
	local t = Fiche(cle)
	if jour <= (t.d or 0) then return end
	t.p, t.n, t.d = (t.p or 0) + points, (t.n or 0) + 1, jour
end

-- Total de la semaine en cours (lundi → aujourd'hui) pour chaque membre, avec le nombre de jours joués
local function TotauxSemaine()
	local h, lundi, jour = Histo(), Lundi(Jour()), Jour()
	local liste = {}
	for cle, jours in pairs(h) do
		local total, joues = 0, 0
		for j, p in pairs(jours) do
			if j >= lundi and j <= jour then
				total = total + p
				joues = joues + 1
			end
		end
		if joues > 0 then liste[#liste + 1] = { cle = cle, p = total, n = joues } end
	end
	return liste
end

--------------------------------------------------------------------------------
-- Les règles du jeu
--------------------------------------------------------------------------------

-- Couleur de chaque lettre d'une proposition, en deux passes (les bien placées d'abord, pour que les
-- lettres en double soient comptées juste)
local function Comparer(essai, mot)
	local etats, reste = {}, {}
	for i = 1, #mot do
		local attendue = mot:sub(i, i)
		if essai:sub(i, i) == attendue then
			etats[i] = JUSTE
		else
			reste[attendue] = (reste[attendue] or 0) + 1
		end
	end
	for i = 1, #mot do
		if not etats[i] then
			local lettre = essai:sub(i, i)
			if (reste[lettre] or 0) > 0 then
				etats[i] = AILLEURS
				reste[lettre] = reste[lettre] - 1
			else
				etats[i] = ABSENT
			end
		end
	end
	return etats
end

local function Points(taille, secondes, lignes)
	local p = BASE_POINTS
	p = p + math.max(0, BONUS_TEMPS - math.floor(secondes or 0))
	p = p + BONUS_LIGNE * math.max(0, ESSAIS - (lignes or ESSAIS))
	p = p + BONUS_LETTRE * math.max(0, (taille or MINI) - MINI)
	return p
end

-- Ce qu'on sait de chaque lettre, d'après les lignes déjà jouées (pour colorer le clavier)
local function SavoirLettres(p)
	local su = {}
	if not (p and p.mot) then return su end
	for _, essai in ipairs(p.lignes) do
		local etats = Comparer(essai, p.mot)
		for i = 1, #essai do
			local lettre, etat = essai:sub(i, i), etats[i]
			if not su[lettre] or etat < su[lettre] then su[lettre] = etat end
		end
	end
	return su
end

--------------------------------------------------------------------------------
-- Le vol : la seule porte d'entrée du jeu
--------------------------------------------------------------------------------

-- Vrai seulement pendant un vol en griffon. UnitOnTaxi est la bonne réponse quand le client l'a ; sinon, le
-- repli ne se contente pas de PLAYER_CONTROL_LOST, qui part aussi sur un charme, une cinématique ou certains
-- étourdissements : il exige qu'une carte des vols ait été fermée juste avant, c'est-à-dire qu'on vienne de
-- payer un trajet. Hors de ces deux cas, le jeu reste fermé.
local function SurLeVol()
	if UnitOnTaxi then
		local ok, dessus = pcall(UnitOnTaxi, "player")
		if ok then return dessus == true or dessus == 1 end
	end
	return controlePerdu and (Maintenant() - dernierTaxi) <= DELAI_TAXI
end

local function AJouer()
	local p = Charger()
	return p.mot ~= nil and not p.fini
end

-- La grille s'ouvre en vol, et reste ouverte au sol pour une partie commencée en vol
local function Ouvert(p)
	p = p or Charger()
	if SurLeVol() then return true end
	return (p and (p.commencee or (type(p.lignes) == "table" and #p.lignes > 0))) and true or false
end

-- Pour la pastille de la page Jeux (GuildUp_Interface.lua)
ns.WowtusEnAttente = function()
	return (Ouvert() and AJouer()) and 1 or 0
end

--------------------------------------------------------------------------------
-- Réseau
--------------------------------------------------------------------------------

local function AnnoncerMonScore()
	local p = partie
	if not (p and p.fini and p.gagne and p.points) then return end
	if not ns.EnvoyerAddon then return end
	ns.EnvoyerAddon(PREFIXE, ("S~%s~%s~%s~%s"):format(Base36(p.jour), Base36(p.points),
		Base36(math.floor(p.secondes or 0)), Base36(#p.lignes)), "GUILD")
end

-- Ma semaine : un nombre par jour depuis lundi (0 = pas joué), pour que le classement de la semaine se
-- remplisse même chez ceux qui n'étaient pas connectés les jours d'avant. Une quarantaine d'octets.
local function AnnoncerMaSemaine()
	if not ns.EnvoyerAddon then return end
	local mien = Histo()[MaCle()]
	if not mien then return end
	local lundi, jour = Lundi(Jour()), Jour()
	local bouts, rien = { "H", Base36(lundi) }, true
	for j = lundi, jour do
		local p = mien[j] or 0
		if p > 0 then rien = false end
		bouts[#bouts + 1] = Base36(p)
	end
	if rien then return end
	ns.EnvoyerAddon(PREFIXE, table.concat(bouts, "~"), "GUILD")
end

-- Les totaux de toujours : « clé:points:mots:dernier jour », plusieurs par message
local function EntreeTotal(cle, t)
	return ("%s:%s:%s:%s"):format(cle, Base36(t.p or 0), Base36(t.n or 0), Base36(t.d or 0))
end

local function EnvoyerTotaux(entrees)
	if #entrees == 0 or not ns.EnvoyerAddon then return end
	local morceaux = ns.Morceaux and ns.Morceaux(entrees, 200) or { table.concat(entrees, ",") }
	for _, m in ipairs(morceaux) do ns.EnvoyerAddon(PREFIXE, "T~" .. m, "GUILD") end
end

local function AnnoncerMonTotal()
	local t = Toujours()[MaCle()]
	if type(t) == "table" and (t.p or 0) > 0 then EnvoyerTotaux({ EntreeTotal(MaCle(), t) }) end
end

-- Le relais, à la connexion d'un membre : tous les totaux qu'il connaît, pour que le classement de
-- toujours se remplisse aussi des membres qui ne sont pas connectés
local function AnnoncerTousLesTotaux(sauf)
	local entrees = {}
	for cle, t in pairs(Membres()) do
		if cle ~= sauf and type(t) == "table" and (t.p or 0) > 0 then entrees[#entrees + 1] = EntreeTotal(cle, t) end
	end
	table.sort(entrees)
	EnvoyerTotaux(entrees)
end

-- Pour chacun, le plus grand total reçu l'emporte : c'est le plus complet (y compris le mien, joué sur un
-- autre PC)
local function RecevoirTotaux(msg)
	local tous = Toujours()
	for entree in msg:sub(3):gmatch("[^,]+") do
		local cle, p, n, d = entree:match("^([^:~]+):(%w+):(%w+):(%w+)$")
		p, n, d = tonumber(p or "", 36), tonumber(n or "", 36), tonumber(d or "", 36)
		if cle and p and n and d and p > 0 and not HorsGuilde(cle) then
			local t = tous[cle]
			if type(t) ~= "table" then
				tous[cle] = { p = p, n = n, d = d }
			elseif p > (t.p or 0) then
				t.p, t.n, t.d = p, n, d -- en place : les parties jouées et le record restent
			end
		end
	end
	if MajFenetre then MajFenetre() end
end

-- Ma fiche de toujours, telle qu'elle est chez moi, pour remplacer celle que les autres ont de moi. Réparation
-- manuelle (/smb wowtus corriger) : T, M et D fusionnant par maximum, un chiffre gonflé chez un membre ne
-- pouvait plus jamais redescendre.
local function MorceauCorrection(t)
	local function N(x) return x and Base36(math.floor(x)) or "" end
	return ("%s:%s:%s:%s:%s:%s:%s:%s:%s"):format(N(t.p or 0), N(t.n or 0), N(t.d or 0),
		N(NombreParties(t)), N(t.dj or 0), N(t.r), N(t.r and (t.rj or 0)), N(t.s), N(t.s and (t.sj or 0)))
end

ns.CorrigerMesTotaux = function()
	local moi = MaCle()
	local t = moi and Toujours()[moi]
	if not t or not ns.EnvoyerAddon then
		if ns.Erreur then ns.Erreur("WoWTUS : aucun total à envoyer pour l'instant.") end
		return
	end
	ns.EnvoyerAddon(PREFIXE, "C~" .. MorceauCorrection(t), "GUILD")
	print(("|cff3399ffSMB Forever|r : WoWTUS, tes totaux (%d points, %d mot(s) trouvé(s)) sont renvoyés à la "
		.. "guilde ; ils remplaceront ce que les autres avaient de toi."):format(t.p or 0, t.n or 0))
end

-- Une correction reçue : elle ne vaut que pour la fiche de celui qui l'envoie, et elle remplace la nôtre
local function RecevoirCorrection(msg, qui)
	if not qui or HorsGuilde(qui) then return end
	local p, n, d, j, dj, r, rj, s, sj = msg:sub(3):match("^(%w*):(%w*):(%w*):(%w*):(%w*):(%w*):(%w*):(%w*):(%w*)$")
	if not p then return end
	local function N(x) return (x ~= "" and tonumber(x, 36)) or nil end
	local points = N(p)
	if not points or points < 0 then return end
	local tous = Toujours()
	local ancienne = tous[qui]
	tous[qui] = { p = points, n = N(n) or 0, d = N(d) or 0, j = N(j) or 0, dj = N(dj) or 0,
		r = N(r), rj = N(rj), s = N(s), sj = N(sj),
		parti = ancienne and ancienne.parti or nil }
	if MajFenetre then MajFenetre() end
end

-- Parties jouées et meilleur temps (7.14.0) : « clé:parties:jour compté:secondes:jour du record », plusieurs
-- par message ; les deux derniers champs sont vides sans mot trouvé. Un genre à part (M), pour que les
-- versions qui lisent T ne voient rien changer.
local function EntreeRecord(cle, t)
	return ("%s:%s:%s:%s:%s"):format(cle, Base36(NombreParties(t)), Base36(t.dj or 0),
		t.r and Base36(t.r) or "", t.r and Base36(t.rj or 0) or "")
end

local function EnvoyerRecords(entrees)
	if #entrees == 0 or not ns.EnvoyerAddon then return end
	local morceaux = ns.Morceaux and ns.Morceaux(entrees, 200) or { table.concat(entrees, ",") }
	for _, m in ipairs(morceaux) do ns.EnvoyerAddon(PREFIXE, "M~" .. m, "GUILD") end
end

local function AnnoncerMesRecords()
	local t = Toujours()[MaCle()]
	if type(t) == "table" and NombreParties(t) > 0 then EnvoyerRecords({ EntreeRecord(MaCle(), t) }) end
end

local function AnnoncerTousLesRecords(sauf)
	local entrees = {}
	for cle, t in pairs(Membres()) do
		if cle ~= sauf and type(t) == "table" and NombreParties(t) > 0 then
			entrees[#entrees + 1] = EntreeRecord(cle, t)
		end
	end
	table.sort(entrees)
	EnvoyerRecords(entrees)
end

-- Le plus grand nombre de parties l'emporte (avec son jour), et le meilleur temps le plus court
local function RecevoirRecords(msg)
	for entree in msg:sub(3):gmatch("[^,]+") do
		local cle, j, dj, r, rj = entree:match("^([^:~]+):(%w+):(%w+):(%w*):(%w*)$")
		j, dj = tonumber(j or "", 36), tonumber(dj or "", 36)
		if cle and j and dj and not HorsGuilde(cle) then
			local t = Fiche(cle)
			if j > NombreParties(t) then t.j, t.dj = j, math.max(dj, t.dj or 0) end
			r, rj = tonumber(r or "", 36), tonumber(rj or "", 36)
			if r and rj then Chrono(cle, rj, r) end
		end
	end
	if MajFenetre then MajFenetre() end
end

-- Les séries (7.15.0) : « clé:jours de suite:dernier jour », plusieurs par message. Seules les séries encore
-- vivantes circulent (dernier mot trouvé hier ou aujourd'hui).
local function EntreeSerie(cle, t)
	return ("%s:%s:%s"):format(cle, Base36(t.s or 0), Base36(t.sj or 0))
end

local function EnvoyerSeries(entrees)
	if #entrees == 0 or not ns.EnvoyerAddon then return end
	local morceaux = ns.Morceaux and ns.Morceaux(entrees, 200) or { table.concat(entrees, ",") }
	for _, m in ipairs(morceaux) do ns.EnvoyerAddon(PREFIXE, "D~" .. m, "GUILD") end
end

local function AnnoncerMaSerie()
	local t = Toujours()[MaCle()]
	if SerieDe(t) > 0 then EnvoyerSeries({ EntreeSerie(MaCle(), t) }) end
end

local function AnnoncerToutesLesSeries(sauf)
	local entrees = {}
	for cle, t in pairs(Membres()) do
		if cle ~= sauf and SerieDe(t) > 0 then entrees[#entrees + 1] = EntreeSerie(cle, t) end
	end
	table.sort(entrees)
	EnvoyerSeries(entrees)
end

-- « Renvoyez-moi vos scores » : toujours à la connexion (force), et à l'ouverture de l'onglet au plus une fois
-- toutes les DELAI_DEMANDE secondes. Chaque Q fait répondre tous les membres connectés (S, H, G, T, M, D) et
-- le relais renvoie en plus tout ce qu'il connaît : rouvrir l'onglet ne doit pas relancer tout ça.
local derniereDemande
local function Demander(force)
	if not ns.EnvoyerAddon then return end
	local maintenant = Maintenant()
	if not force and derniereDemande and maintenant - derniereDemande < DELAI_DEMANDE then return end
	derniereDemande = maintenant
	ns.EnvoyerAddon(PREFIXE, "Q", "GUILD")
end

-- La série la plus récente l'emporte ; au même dernier jour, la plus longue
local function RecevoirSeries(msg)
	for entree in msg:sub(3):gmatch("[^,]+") do
		local cle, s, sj = entree:match("^([^:~]+):(%w+):(%w+)$")
		s, sj = tonumber(s or "", 36), tonumber(sj or "", 36)
		if cle and s and sj and s > 0 and sj <= Jour() and not HorsGuilde(cle) then
			local t = Fiche(cle)
			if not t.sj or sj > t.sj or (sj == t.sj and s > (t.s or 0)) then t.s, t.sj = s, sj end
		end
	end
	if MajFenetre then MajFenetre() end
end

-- La partie du jour d'un personnage : ses lignes, séparées par des virgules (6 × 8 lettres au plus)
local function MessagePartie(cle, jour, secondes, lignes)
	return ("G~%s~%s~%s~%s"):format(cle, Base36(jour), Base36(math.floor(secondes or 0)), table.concat(lignes, ","))
end

local function AnnoncerMaPartie()
	local p = partie
	if not (p and p.mot and #p.lignes > 0) or not ns.EnvoyerAddon then return end
	local cle = MaCle()
	Parties()[cle] = { s = math.floor(p.secondes or 0), l = { unpack(p.lignes) } }
	ns.EnvoyerAddon(PREFIXE, MessagePartie(cle, p.jour, p.secondes, p.lignes), "GUILD")
end

-- Les lignes reçues, vérifiées contre le mot du jour : bonne longueur, première lettre donnée, rien après
-- la ligne gagnante ni au-delà de six. nil si quoi que ce soit cloche.
local function LignesValides(texte, mot)
	if not (texte and mot) then return nil end
	local lignes = {}
	for l in texte:gmatch("[^,]+") do
		if #l ~= #mot or not l:find("^[A-Z]+$") or l:sub(1, 1) ~= mot:sub(1, 1) then return nil end
		if #lignes >= ESSAIS or lignes[#lignes] == mot then return nil end
		lignes[#lignes + 1] = l
	end
	if #lignes == 0 then return nil end
	return lignes
end

-- Ma partie jouée sur un autre PC : si elle va plus loin que celle d'ici, ma grille la reprend
local function Rattraper(lignes, secondes)
	local p = Charger()
	if not (p and p.mot) or partie ~= p or p.fini or #lignes <= #p.lignes then return end
	p.lignes = { unpack(lignes) }
	if vue and vue.champ then vue.champ:SetText("") end
	if lignes[#lignes] == p.mot then
		p.secondes = secondes -- le chrono de là-bas : les points sont les mêmes que ceux annoncés là-bas
		p.fini, p.gagne = true, true
		p.points = Points(#p.mot, p.secondes, #lignes)
		Scores()[MaCle()] = { p = p.points, s = math.floor(p.secondes), l = #lignes }
		Noter(MaCle(), p.jour, p.points)
		Chrono(MaCle(), p.jour, p.secondes)
	else
		p.secondes = math.max(p.secondes or 0, secondes)
		if #lignes >= ESSAIS then
			p.fini, p.gagne, p.points = true, false, 0
			Jouee(MaCle(), p.jour)
		end
	end
end

local function RecevoirPartie(msg, qui, moi, solo)
	local cle, jour, secondes, texte = msg:match("^G~([^~]+)~(%w+)~(%w+)~([%u,]+)$")
	if not cle then return end
	jour, secondes = tonumber(jour, 36), tonumber(secondes, 36)
	if jour ~= Jour() or not secondes then return end
	if qui == moi and not solo then return end -- ma propre annonce, déjà rangée
	local mot = MotDuJour(jour)
	local lignes = LignesValides(texte, mot)
	if not lignes then return end
	local parties = Parties()
	local connue = parties[cle]
	if not (type(connue) == "table" and type(connue.l) == "table" and #connue.l >= #lignes) then
		parties[cle] = { s = secondes, l = lignes }
	end
	if cle == moi then
		Rattraper(lignes, secondes)
	elseif lignes[#lignes] == mot then
		-- gagnée : le classement du jour se remplit même si son « S » nous a échappé
		local points = Points(#mot, secondes, #lignes)
		local s = Scores()
		if not s[cle] then s[cle] = { p = points, s = secondes, l = #lignes } end
		Noter(cle, jour, points)
		Chrono(cle, jour, secondes, true)
	elseif #lignes >= ESSAIS then
		Jouee(cle, jour) -- perdue : elle compte dans sa moyenne
	end
	if MajFenetre then MajFenetre() end
end

local function Recevoir(prefixe, msg, canal, expediteur)
	if prefixe ~= PREFIXE or canal ~= "GUILD" or not msg or not expediteur then return end
	local qui = Normaliser(expediteur)
	if not qui then return end
	local moi = MaCle()
	local solo = ns.TestSolo and ns.TestSolo()
	if msg == "Q" then
		if qui ~= moi or solo then
			AnnoncerMonScore()
			AnnoncerMaSemaine()
			AnnoncerMaPartie()
			AnnoncerMonTotal()
			AnnoncerMesRecords()
			AnnoncerMaSerie()
			if qui ~= moi and (not ns.EstLeRelais or ns.EstLeRelais(qui)) then
				-- celui qui demande a peut-être joué sur un autre PC : le relais lui rend sa partie
				local sienne = Parties()[qui]
				if type(sienne) == "table" and type(sienne.l) == "table" and #sienne.l > 0 and ns.EnvoyerAddon then
					ns.EnvoyerAddon(PREFIXE, MessagePartie(qui, Jour(), sienne.s, sienne.l), "GUILD")
				end
				AnnoncerTousLesTotaux(moi)
				AnnoncerTousLesRecords(moi)
				AnnoncerToutesLesSeries(moi)
			end
		end
		return
	end
	if msg:find("^D~") then
		if qui == moi and not solo then return end
		RecevoirSeries(msg)
		return
	end
	if msg:find("^C~") then
		if qui == moi and not solo then return end -- ma propre correction, déjà appliquée chez moi
		RecevoirCorrection(msg, qui)
		return
	end
	if msg:find("^T~") then
		if qui == moi and not solo then return end -- mes propres totaux, déjà rangés
		RecevoirTotaux(msg)
		return
	end
	if msg:find("^M~") then
		if qui == moi and not solo then return end
		RecevoirRecords(msg)
		return
	end
	if msg:find("^G~") then
		RecevoirPartie(msg, qui, moi, solo)
		return
	end
	if msg:find("^H~") then
		if qui == moi and not solo then return end
		local nombres = {}
		for n in msg:gmatch("~(%w+)") do nombres[#nombres + 1] = tonumber(n, 36) end
		local lundi = table.remove(nombres, 1)
		if lundi ~= Lundi(Jour()) then return end -- une autre semaine : plus rien à en faire
		for i, p in ipairs(nombres) do
			if p and p > 0 then Noter(qui, lundi + i - 1, p) end
		end
		if MajFenetre then MajFenetre() end
		return
	end
	local jour, points, secondes, lignes = msg:match("^S~(%w+)~(%w+)~(%w+)~(%w+)$")
	if not jour then return end
	jour, points = tonumber(jour, 36), tonumber(points, 36)
	secondes, lignes = tonumber(secondes, 36), tonumber(lignes, 36)
	if not points or jour ~= Jour() then return end
	if qui == moi and not solo then return end -- mon propre score, déjà noté
	Noter(qui, jour, points)
	Chrono(qui, jour, secondes, true)
	local s = Scores()
	s[qui] = { p = points, s = secondes or 0, l = lignes or ESSAIS }
	if MajFenetre then MajFenetre() end
end

--------------------------------------------------------------------------------
-- La grille
--------------------------------------------------------------------------------

local C
local function Couleurs()
	C = C or (ns.UI and ns.UI.C)
	return C
end

local function Peindre(case, etat)
	local c = Couleurs()
	if not c then return end
	if etat == JUSTE then
		case:SetBackdropColor(c.orFonce[1], c.orFonce[2], c.orFonce[3], 1)
		case:SetBackdropBorderColor(c.ors[1], c.ors[2], c.ors[3], 1)
		case.lettre:SetTextColor(0.07, 0.05, 0.02)
		case.lettre:SetShadowColor(0, 0, 0, 0)
	elseif etat == AILLEURS then
		case:SetBackdropColor(0.33, 0.25, 0.09, 1)
		case:SetBackdropBorderColor(c.bordFort[1], c.bordFort[2], c.bordFort[3], 1)
		case.lettre:SetTextColor(c.ors[1], c.ors[2], c.ors[3])
		case.lettre:SetShadowColor(0, 0, 0, 1)
	elseif etat == ABSENT then
		case:SetBackdropColor(0.085, 0.075, 0.065, 1)
		case:SetBackdropBorderColor(c.bord[1], c.bord[2], c.bord[3], 1)
		case.lettre:SetTextColor(c.gris[1], c.gris[2], c.gris[3])
		case.lettre:SetShadowColor(0, 0, 0, 1)
	else
		case:SetBackdropColor(c.champ[1], c.champ[2], c.champ[3], 1)
		case:SetBackdropBorderColor(c.bordMoyen[1], c.bordMoyen[2], c.bordMoyen[3], 1)
		case.lettre:SetTextColor(c.texte[1], c.texte[2], c.texte[3])
		case.lettre:SetShadowColor(0, 0, 0, 1)
	end
end

local function CreerGrille(parent)
	local UI = ns.UI
	local g = CreateFrame("Frame", nil, parent)
	g:SetSize(MAXI * CASE + (MAXI - 1) * ECART, ESSAIS * CASE + (ESSAIS - 1) * ECART)
	g.cases = {}
	for ligne = 1, ESSAIS do
		g.cases[ligne] = {}
		for colonne = 1, MAXI do
			local case = UI.Cadre(g, UI.C.champ, UI.C.bord)
			case:SetSize(CASE, CASE)
			case:SetPoint("TOPLEFT", g, "TOPLEFT", (colonne - 1) * (CASE + ECART), -(ligne - 1) * (CASE + ECART))
			case.lettre = UI.Texte(case, "GameFontNormalLarge", UI.C.texte)
			case.lettre:SetPoint("CENTER")
			case.lettre:SetJustifyH("CENTER")
			g.cases[ligne][colonne] = case
		end
	end
	return g
end

--------------------------------------------------------------------------------
-- Le clavier de l'écran (et le champ invisible qui capte les touches)
--------------------------------------------------------------------------------

local RANGEES = { "AZERTYUIOP", "QSDFGHJKLM", "WXCVBN" }

local function CreerClavier(parent, taper, effacer, valider)
	local UI = ns.UI
	local k = CreateFrame("Frame", nil, parent)
	k:SetSize(10 * TOUCHE + 9 * 3, 3 * TOUCHE + 2 * 3)
	k.touches = {}
	for r, rangee in ipairs(RANGEES) do
		for i = 1, #rangee do
			local lettre = rangee:sub(i, i)
			local b = UI.Bouton(k, lettre, nil, TOUCHE, TOUCHE)
			b:SetPoint("TOPLEFT", k, "TOPLEFT", (i - 1) * (TOUCHE + 3), -(r - 1) * (TOUCHE + 3))
			b:SetScript("OnClick", function() taper(lettre) end)
			k.touches[lettre] = b
		end
	end
	k.retour = UI.Bouton(k, "<", nil, TOUCHE + 14, TOUCHE)
	k.retour:SetPoint("TOPLEFT", k, "TOPLEFT", 6 * (TOUCHE + 3), -2 * (TOUCHE + 3))
	k.retour:SetScript("OnClick", effacer)
	UI.Infobulle(k.retour, "Effacer la dernière lettre")
	k.valider = UI.Bouton(k, "Entrée", "or", 2 * TOUCHE + 24, TOUCHE)
	k.valider:SetPoint("TOPLEFT", k.retour, "TOPRIGHT", 3, 0)
	k.valider:SetScript("OnClick", valider)
	return k
end

--------------------------------------------------------------------------------
-- L'onglet
--------------------------------------------------------------------------------


local function Taille()
	local p = Charger()
	return (p and p.mot) and #p.mot or MINI
end

-- La proposition en cours : la première lettre donnée, puis ce que le joueur a tapé
local function EnCours(p)
	p = p or Charger()
	if not (p and p.mot) then return "" end
	return p.mot:sub(1, 1) .. ((vue and vue.champ:GetText()) or ""):upper()
end

local function Valider()
	local p = Charger()
	if not (p and p.mot) or p.fini or not Ouvert(p) then return end
	local essai = EnCours(p)
	if #essai ~= #p.mot then
		if ns.Erreur then ns.Erreur(("Il faut %d lettres."):format(#p.mot)) end
		return
	end
	p.lignes[#p.lignes + 1] = essai
	vue.champ:SetText("")
	AnnoncerMaPartie()
	if essai == p.mot then
		p.fini, p.gagne = true, true
		p.points = Points(#p.mot, p.secondes, #p.lignes)
		local s = Scores()
		s[MaCle()] = { p = p.points, s = math.floor(p.secondes or 0), l = #p.lignes }
		Noter(MaCle(), p.jour, p.points)
		Chrono(MaCle(), p.jour, p.secondes, true)
		AnnoncerMonScore()
		AnnoncerMaSemaine()
		AnnoncerMonTotal()
		AnnoncerMesRecords()
		AnnoncerMaSerie()
		if ns.Notifier then
			ns.Notifier("motus", "WoWTUS", ("Trouvé : |cffffd100%s|r · %d points"):format(p.mot, p.points), nil,
				function() if ns.MontrerWowtus then ns.MontrerWowtus() end end)
		end
	elseif #p.lignes >= ESSAIS then
		p.fini, p.gagne, p.points = true, false, 0
		Jouee(MaCle(), p.jour)
		AnnoncerMesRecords()
	end
	MajFenetre()
end

local function Taper(lettre)
	local p = Charger()
	if not (p and p.mot) or p.fini or not Ouvert(p) then return end
	local champ = vue and vue.champ
	if not champ then return end
	local texte = champ:GetText() or ""
	if #texte >= #p.mot - 1 then return end -- la première lettre est donnée : une de moins à taper
	champ:SetText(texte .. lettre)
end

local function Effacer()
	local champ = vue and vue.champ
	if not champ then return end
	local texte = champ:GetText() or ""
	if #texte > 0 then champ:SetText(texte:sub(1, #texte - 1)) end
end

-- « · série 5 » au bout d'une ligne du classement, à partir de deux jours de suite
local function TexteSerie(cle)
	local s = SerieDe(Toujours()[cle])
	if s < 2 then return "" end
	return (" · |cffffd100série %d|r"):format(s)
end

-- Les rangées du classement : une seule liste, ou, pour les records, deux blocs chacun sous son sous-titre
-- (les RAPIDES premières pour les plus rapides, les suivantes pour la moyenne)
local HAUT_RAPIDES, HAUT_MOYENNE = -76, -205 -- haut de la première rangée de chaque bloc
local function PlacerRangs(records)
	local cl = vue.carteClassement
	if vue.rangsRecords == records then return end
	vue.rangsRecords = records
	for i, r in ipairs(vue.rangs) do
		local y = -58 - (i - 1) * PAS_RANG
		if records then
			y = (i <= RAPIDES) and (HAUT_RAPIDES - (i - 1) * PAS_RANG)
				or (HAUT_MOYENNE - (i - RAPIDES - 1) * PAS_RANG)
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", cl, "TOPLEFT", 10, y)
		r:SetPoint("RIGHT", cl, "RIGHT", -10, 0)
	end
	for _, sous in ipairs({ cl.sousRapides, cl.sousMoyenne }) do
		if records then sous:Show() else sous:Hide() end
	end
end

-- Les records : les RAPIDES meilleurs temps de la guilde (un par membre), puis la meilleure moyenne de points
-- par partie jouée, défaites comprises, pour qui a joué au moins MIN_PARTIES parties
local function RemplirRecords(cl)
	local rapides, moyennes = ListeRapides(), {}
	for cle, t in pairs(Membres()) do
		if type(t) == "table" then
			local n = NombreParties(t)
			if n >= MIN_PARTIES then moyennes[#moyennes + 1] = { cle = cle, m = (t.p or 0) / n, n = n } end
		end
	end
	table.sort(moyennes, function(a, b)
		if a.m ~= b.m then return a.m > b.m end
		if a.n ~= b.n then return a.n > b.n end
		return a.cle < b.cle
	end)
	local moi = MaCle()
	for i = 1, CLASSEMENT_MAX do
		local r, e = vue.rangs[i], nil
		if i <= RAPIDES then
			e = rapides[i]
			if e then
				r.nom:SetText(("%d. %s"):format(i, NomJoueur(e.cle)))
				r.detail:SetText(Secondes(e.r))
			end
		elseif i < CLASSEMENT_MAX then -- la dernière rangée déborderait sous les deux sous-titres
			local rang = i - RAPIDES
			e = moyennes[rang]
			if e then
				r.nom:SetText(("%d. %s"):format(rang, NomJoueur(e.cle)))
				r.detail:SetText(("%d pts par partie · %d parties"):format(math.floor(e.m + 0.5), e.n))
			end
		end
		r:SetShown(e ~= nil)
		if e then r:Fort(e.cle == moi) end
	end
	cl.titre:SetText("Records de toujours")
	cl.sousRapides:SetText(#rapides > 0 and "Les plus rapides à trouver le mot"
		or "Les plus rapides : personne n'a encore trouvé de mot.")
	cl.sousMoyenne:SetText(#moyennes > 0
		and ("Meilleure moyenne par partie (%d parties au moins)"):format(MIN_PARTIES)
		or ("Meilleure moyenne par partie : personne n'a encore joué %d parties."):format(MIN_PARTIES))
	cl.aucun:SetText("")
	cl.compte:SetText("")
end

MajFenetre = function()
	if not vue then return end
	local UI, c = ns.UI, Couleurs()
	local p = Charger()
	local taille = (p.mot and #p.mot) or MINI
	local ouvert, aJouer = Ouvert(p), AJouer()
	local jouable = ouvert and aJouer

	-- la grille : les lignes jouées, la ligne en cours, le reste vide
	local encours = jouable and EnCours(p) or ""
	for ligne = 1, ESSAIS do
		local essai = p.lignes[ligne]
		local etats = (essai and p.mot) and Comparer(essai, p.mot) or nil
		for colonne = 1, MAXI do
			local case = vue.grille.cases[ligne][colonne]
			case:SetShown(colonne <= taille)
			if colonne <= taille then
				if essai then
					case.lettre:SetText(essai:sub(colonne, colonne))
					Peindre(case, etats[colonne])
				elseif ligne == #p.lignes + 1 then
					case.lettre:SetText(encours:sub(colonne, colonne))
					Peindre(case, VIDE)
				else
					case.lettre:SetText("")
					Peindre(case, ABSENT)
				end
			end
		end
	end
	vue.grille:SetWidth(taille * CASE + (taille - 1) * ECART)

	-- le clavier : coloré avec ce qu'on sait, caché si on ne peut pas jouer
	local su = SavoirLettres(p)
	for lettre, b in pairs(vue.clavier.touches) do
		local etat = su[lettre]
		if etat == JUSTE then
			b.texte:SetTextColor(c.ors[1], c.ors[2], c.ors[3])
			b:SetAlpha(1)
		elseif etat == AILLEURS then
			b.texte:SetTextColor(c.orFonce[1], c.orFonce[2], c.orFonce[3])
			b:SetAlpha(1)
		elseif etat == ABSENT then
			b.texte:SetTextColor(c.gris[1], c.gris[2], c.gris[3])
			b:SetAlpha(0.4)
		else
			b.texte:SetTextColor(c.texte[1], c.texte[2], c.texte[3])
			b:SetAlpha(1)
		end
	end
	vue.clavier:SetShown(jouable)
	vue.grille:SetShown((ouvert or p.fini) and true or false)

	-- le bandeau du haut : la consigne, le chrono
	if p.mot == nil then
		vue.consigne:SetText("|cffff7f7fLa liste de mots n'a pas pu être lue.|r")
	elseif p.fini and p.gagne then
		vue.consigne:SetText(("Mot du jour trouvé : |cffffd100%s|r en %d ligne%s et %s · |cffffd100%d points|r")
			:format(p.mot, #p.lignes, #p.lignes > 1 and "s" or "", Secondes(p.secondes), p.points or 0)
			.. TexteSerie(MaCle()))
	elseif p.fini then
		vue.consigne:SetText(("Le mot du jour était |cffffd100%s|r. Rien marqué aujourd'hui, à demain."):format(p.mot))
	elseif not ouvert then
		vue.consigne:SetText("|cfff1cf6bLe WoWTUS se commence en vol.|r Prends un griffon : le mot du jour t'attend pendant le trajet, et ta partie continue après l'atterrissage.")
	else
		vue.consigne:SetText(("%s%d lettres, %d ligne%s · la première lettre est donnée · |cffffd100%s|r")
			:format(SurLeVol() and "" or "Tu as commencé en vol, ta partie continue au sol. ",
				taille, ESSAIS - #p.lignes, (ESSAIS - #p.lignes) > 1 and "s restantes" or " restante",
				Secondes(p.secondes)))
	end
	vue.aide:SetShown(jouable and not vue.champ:HasFocus())

	-- le classement, du jour, de la semaine ou de toujours, ou les records
	local cl, mode = vue.carteClassement, vue.mode
	local semaine, toujours, records = mode == "semaine", mode == "toujours", mode == "records"
	local choisi = records and cl.ongletRecords or toujours and cl.ongletToujours or semaine and cl.ongletSemaine
		or cl.ongletJour
	for _, b in ipairs({ cl.ongletJour, cl.ongletSemaine, cl.ongletToujours, cl.ongletRecords }) do
		local actif = (b == choisi)
		b.texte:SetTextColor(actif and c.ors[1] or c.gris[1], actif and c.ors[2] or c.gris[2],
			actif and c.ors[3] or c.gris[3])
		b:SetAlpha(actif and 1 or 0.65)
	end
	PlacerRangs(records)
	if records then
		RemplirRecords(cl)
		return
	end
	local liste = {}
	if semaine or toujours then
		if semaine then
			liste = TotauxSemaine()
		else
			for cle, t in pairs(Membres()) do
				if type(t) == "table" and (t.p or 0) > 0 then
					liste[#liste + 1] = { cle = cle, p = t.p, n = t.n or 0 }
				end
			end
		end
		table.sort(liste, function(a, b)
			if a.p ~= b.p then return a.p > b.p end
			if (a.n or 0) ~= (b.n or 0) then return (a.n or 0) > (b.n or 0) end
			return a.cle < b.cle
		end)
	else
		for cle, s in pairs(Scores()) do
			if cle ~= "jour" and type(s) == "table" and s.p then
				liste[#liste + 1] = { cle = cle, p = s.p, s = s.s, l = s.l }
			end
		end
		table.sort(liste, function(a, b)
			if a.p ~= b.p then return a.p > b.p end
			return (a.s or 0) < (b.s or 0)
		end)
	end
	cl.titre:SetText(toujours and "Classement de toujours" or semaine and "Classement de la semaine"
		or "Classement du jour")
	local moi = MaCle()
	for i = 1, CLASSEMENT_MAX do
		local r, e = vue.rangs[i], liste[i]
		r:SetShown(e ~= nil)
		if e then
			r.nom:SetText(("%d. %s"):format(i, NomJoueur(e.cle)))
			if semaine then
				r.detail:SetText(("%d pts · %d jour%s"):format(e.p, e.n, e.n > 1 and "s" or ""))
			elseif toujours then
				r.detail:SetText(("%d pts · %d mot%s%s"):format(e.p, e.n, e.n > 1 and "s" or "", TexteSerie(e.cle)))
			else
				r.detail:SetText(("%d pts · %s · %d l.%s"):format(e.p, Secondes(e.s), e.l or ESSAIS, TexteSerie(e.cle)))
			end
			r:Fort(e.cle == moi)
		end
	end
	cl.aucun:SetText(#liste > 0 and "" or
		(toujours and "Personne n'a encore marqué de points." or semaine and "Aucun point marqué cette semaine."
			or "Personne n'a encore trouvé le mot du jour."))
	cl.compte:SetText(#liste > 0 and ("%d"):format(#liste) or "")
end

local function CreerOnglet(parent)
	local UI = ns.UI
	C = UI.C
	local largeur = parent:GetWidth()
	if not largeur or largeur < 100 then largeur = (ns.TAILLE_PAGE and ns.TAILLE_PAGE[1] or 794) - 32 end

	local f = CreateFrame("Frame", nil, parent)
	f:SetAllPoints()
	vue = f

	local carte = UI.Carte(f, "Le mot du jour")
	carte:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	carte:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	carte:SetWidth(math.max(430, math.floor((largeur - 12) * 0.62)))
	-- L'infobulle des règles se pose sur un cadre invisible calé sur le titre : carte.titre est un FontString,
	-- et UI.Infobulle accroche un OnEnter, ce qu'un FontString ne sait pas faire.
	local survolTitre = CreateFrame("Frame", nil, carte)
	survolTitre:SetSize(170, 20)
	survolTitre:SetPoint("TOPLEFT", carte, "TOPLEFT", 12, -10)
	UI.Infobulle(survolTitre, "WoWTUS de la guilde",
		"Un mot par jour, le même pour toute la guilde. La partie se commence en vol, puis continue après "
		.. "l'atterrissage. Or : bonne lettre bien placée. "
		.. "Bronze : bonne lettre, mauvaise place. Les points montent quand tu trouves vite et en peu de lignes.")

	f.consigne = UI.Texte(carte, "GameFontHighlight", UI.C.gris)
	f.consigne:SetPoint("TOPLEFT", carte, "TOPLEFT", 14, -38)
	f.consigne:SetPoint("RIGHT", carte, "RIGHT", -14, 0)
	f.consigne:SetWordWrap(true)

	f.grille = CreerGrille(carte)
	f.grille:SetPoint("TOP", carte, "TOP", 0, -74)

	-- champ invisible : il ne sert qu'à capter les touches du clavier (le jeu gère retour arrière et
	-- Entrée tout seul). La grille affiche son contenu ; lui reste à un pixel, transparent.
	local champ = CreateFrame("EditBox", nil, carte)
	champ:SetSize(1, 1)
	champ:SetPoint("TOPLEFT", carte, "TOPLEFT", 2, -2)
	champ:SetAlpha(0)
	champ:SetAutoFocus(false)
	pcall(champ.SetFontObject, champ, "GameFontHighlight")
	champ:SetMaxLetters(MAXI - 1)
	champ:SetScript("OnTextChanged", function(self)
		local brut = self:GetText() or ""
		local propre = (Simplifier(brut):upper():gsub("[^A-Z]", ""))
		local maxi = math.max(0, Taille() - 1)
		if #propre > maxi then propre = propre:sub(1, maxi) end
		if propre ~= brut then self:SetText(propre) return end
		MajFenetre()
	end)
	champ:SetScript("OnEnterPressed", Valider)
	champ:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	champ:SetScript("OnEditFocusGained", MajFenetre)
	champ:SetScript("OnEditFocusLost", MajFenetre)
	f.champ = champ

	f.aide = UI.Bouton(carte, "Clic ici pour taper au clavier", nil, 230, 22)
	f.aide:SetPoint("TOP", f.grille, "BOTTOM", 0, -10)
	f.aide:SetScript("OnClick", function() champ:SetFocus() end)

	f.clavier = CreerClavier(carte, Taper, Effacer, Valider)
	f.clavier:SetPoint("BOTTOM", carte, "BOTTOM", 0, 16)

	-- le classement, à droite : quatre onglets, le jour, la semaine, toujours et les records
	local cl = UI.Carte(f, "Classement du jour")
	cl:SetPoint("TOPLEFT", carte, "TOPRIGHT", 12, 0)
	cl:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	f.carteClassement = cl
	f.mode = "jour"
	cl.ongletJour = UI.Bouton(cl, "Jour", nil, 56, 20)
	cl.ongletJour:SetPoint("TOPLEFT", cl, "TOPLEFT", 10, -32)
	cl.ongletJour:SetScript("OnClick", function() f.mode = "jour" ; MajFenetre() end)
	UI.Infobulle(cl.ongletJour, "Les points du mot du jour",
		"Ceux qui ont trouvé le mot aujourd'hui, du meilleur score au moins bon. « Série 5 » veut dire que ce "
		.. "membre a trouvé le mot cinq jours de suite.")
	cl.ongletSemaine = UI.Bouton(cl, "Semaine", nil, 72, 20)
	cl.ongletSemaine:SetPoint("TOPLEFT", cl.ongletJour, "TOPRIGHT", 4, 0)
	cl.ongletSemaine:SetScript("OnClick", function() f.mode = "semaine" ; MajFenetre() end)
	UI.Infobulle(cl.ongletSemaine, "Le total depuis lundi",
		"Les points de chaque jour joué depuis lundi, additionnés. La semaine repart à zéro le lundi.")
	cl.ongletToujours = UI.Bouton(cl, "Toujours", nil, 72, 20)
	cl.ongletToujours:SetPoint("TOPLEFT", cl.ongletSemaine, "TOPRIGHT", 4, 0)
	cl.ongletToujours:SetScript("OnClick", function() f.mode = "toujours" ; MajFenetre() end)
	UI.Infobulle(cl.ongletToujours, "Le total depuis toujours",
		"Tous les points marqués par chacun depuis qu'il joue au WoWTUS, et le nombre de mots trouvés. "
		.. "Ce total ne repart jamais à zéro.")
	cl.ongletRecords = UI.Bouton(cl, "Records", nil, 72, 20)
	cl.ongletRecords:SetPoint("TOPLEFT", cl.ongletToujours, "TOPRIGHT", 4, 0)
	cl.ongletRecords:SetScript("OnClick", function() f.mode = "records" ; MajFenetre() end)
	UI.Infobulle(cl.ongletRecords, "Les records de la guilde",
		"En haut, les trois membres qui ont trouvé le mot le plus vite, avec leur meilleur temps. En dessous, "
		.. ("la meilleure moyenne de points par partie. Les parties perdues comptent pour zéro, et il faut en avoir joué au moins %d pour y entrer.")
			:format(MIN_PARTIES))
	cl.sousRapides = UI.Texte(cl, "GameFontNormalSmall", UI.C.ors)
	cl.sousRapides:SetPoint("TOPLEFT", cl, "TOPLEFT", 14, -60)
	cl.sousRapides:SetPoint("RIGHT", cl, "RIGHT", -14, 0)
	cl.sousRapides:SetJustifyH("LEFT")
	cl.sousRapides:Hide()
	cl.sousMoyenne = UI.Texte(cl, "GameFontNormalSmall", UI.C.ors)
	cl.sousMoyenne:SetPoint("TOPLEFT", cl, "TOPLEFT", 14, HAUT_MOYENNE + 18)
	cl.sousMoyenne:SetPoint("RIGHT", cl, "RIGHT", -14, 0)
	cl.sousMoyenne:SetJustifyH("LEFT")
	cl.sousMoyenne:Hide()
	cl.aucun = UI.Texte(cl, "GameFontHighlight", UI.C.gris)
	cl.aucun:SetPoint("TOPLEFT", cl, "TOPLEFT", 14, -62)
	cl.aucun:SetPoint("RIGHT", cl, "RIGHT", -14, 0)
	cl.aucun:SetWordWrap(true)
	f.rangs = {}
	for i = 1, CLASSEMENT_MAX do
		local r = UI.Rangee(cl, 32)
		r:SetPoint("TOPLEFT", cl, "TOPLEFT", 10, -58 - (i - 1) * PAS_RANG)
		r:SetPoint("RIGHT", cl, "RIGHT", -10, 0)
		r.nom = UI.Texte(r, "GameFontNormal", UI.C.texte)
		r.nom:SetPoint("LEFT", r, "LEFT", 10, 0)
		r.detail = UI.Texte(r, "GameFontHighlightSmall", UI.C.gris)
		r.detail:SetPoint("RIGHT", r, "RIGHT", -10, 0)
		r.detail:SetJustifyH("RIGHT")
		f.rangs[i] = r
	end

	f:SetScript("OnShow", function()
		Charger()
		Demander(false)
		if Ouvert() and AJouer() then champ:SetFocus() end
		MajFenetre()
	end)
	f:SetScript("OnHide", function() champ:ClearFocus() end)
	f.Maj = MajFenetre
	f.Ouvrir = function() MajFenetre() end
	return f
end

ns.MontrerWowtus = function()
	if ns.OuvrirInterface then ns.OuvrirInterface("jeux", "motus") end
end

if ns.AjouterJeu then ns.AjouterJeu("WoWTUS", CreerOnglet, "motus") end

--------------------------------------------------------------------------------
-- Le chrono et le vol
--------------------------------------------------------------------------------

local ev = CreateFrame("Frame")

local function Decoller()
	local p = Charger()
	if bulleFaite or not AJouer() or not ns.Notifier then return end
	bulleFaite = true
	ns.Notifier("motus", "WoWTUS", ("Le mot du jour t'attend : %d lettres, %d ligne%s. Clic : jouer.")
		:format(#p.mot, ESSAIS - #p.lignes, (ESSAIS - #p.lignes) > 1 and "s" or ""), nil,
		function() if ns.MontrerWowtus then ns.MontrerWowtus() end end)
end

local function Atterrir()
	bulleFaite = false
	-- une partie commencée en vol continue au sol : on garde la frappe au clavier
	if vue and vue.champ and not (AJouer() and Ouvert()) then vue.champ:ClearFocus() end
end

-- Le décollage et l'atterrissage sont guettés ici et pas seulement par les évènements : rien ne garantit
-- que PLAYER_CONTROL_LOST parte au griffon sur ce client, alors qu'UnitOnTaxi, lui, se relit quand on veut.
-- Le chrono tourne l'onglet ouvert, en vol, ou au sol pour une partie commencée en vol ; une partie est
-- commencée dès que son chrono a tourné une fois en vol.
local volAvant, tic = false, 0
ev:SetScript("OnUpdate", function(_, ecoule)
	ecoule = ecoule or 0
	local p = partie
	if p and p.mot and not p.fini and vue and vue:IsVisible() then
		local enVol = SurLeVol()
		if enVol or p.commencee or #p.lignes > 0 then
			if enVol then p.commencee = true end
			p.secondes = (p.secondes or 0) + ecoule
		end
	end
	tic = tic + ecoule
	if tic < 1 then return end
	tic = 0
	local enVol = SurLeVol()
	if enVol ~= volAvant then
		volAvant = enVol
		if enVol then Decoller() else Atterrir() end
		if MajFenetre then MajFenetre() end
	elseif p and p.mot and not p.fini and Ouvert(p) and vue and vue:IsVisible() then
		MajFenetre() -- une seconde de plus au chrono affiché
	end
end)

for _, nom in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED",
	"TAXIMAP_OPENED", "TAXIMAP_CLOSED" }) do
	pcall(ev.RegisterEvent, ev, nom)
end

ev:SetScript("OnEvent", function(_, evenement)
	if evenement == "PLAYER_CONTROL_LOST" then
		controlePerdu = true
	elseif evenement == "PLAYER_CONTROL_GAINED" then
		controlePerdu = false
	elseif evenement == "TAXIMAP_OPENED" or evenement == "TAXIMAP_CLOSED" then
		dernierTaxi = Maintenant() -- un trajet vient d'être payé : le repli sans UnitOnTaxi s'appuie là-dessus
	end
	Charger()
	if evenement == "PLAYER_LOGIN" then
		Demander(true)
	end
	if MajFenetre then MajFenetre() end
end)

ns.Ecouter(PREFIXE, Recevoir)

--------------------------------------------------------------------------------
-- Diagnostic (/smb diag)
--------------------------------------------------------------------------------

ns.DiagWowtus = function(L)
	local m = Mots()
	local compte = 0
	for t = MINI, MAXI do compte = compte + (m[t] and #m[t] or 0) end
	local p = partie
	L(("wowtus : %d mots, UnitOnTaxi %s, en vol %s, mot du jour %s"):format(compte,
		UnitOnTaxi and "oui" or "non", SurLeVol() and "oui" or "non",
		(p and p.mot) and ("%d lettres"):format(#p.mot) or "aucun"))
	if p then
		L(("wowtus, ma partie : %d ligne(s), %s, %s%s"):format(#p.lignes, Secondes(p.secondes),
			p.fini and (p.gagne and "trouvé" or "perdu") or "en cours",
			p.points and (", %d points"):format(p.points) or ""))
	end
	local mienne, membres = 0, 0
	for _, e in ipairs(TotauxSemaine()) do
		membres = membres + 1
		if e.cle == MaCle() then mienne = e.p end
	end
	L(("wowtus, semaine du lundi %d : %d membre(s) classé(s), %d points pour moi"):format(Lundi(Jour()),
		membres, mienne))
	local classes, fiches, moi = 0, 0, Toujours()[MaCle()]
	for _ in pairs(Membres()) do classes = classes + 1 end
	for _ in pairs(Toujours()) do fiches = fiches + 1 end
	L(("wowtus, depuis toujours : %d membre(s) classé(s), %d ancien(s) en attente d'oubli, %d points et %d mot(s) pour moi")
		:format(classes, fiches - classes, type(moi) == "table" and moi.p or 0, type(moi) == "table" and moi.n or 0))
	if type(moi) == "table" then
		L(("wowtus, mes records : %d partie(s) jouée(s), meilleur temps %s, série de %d jour(s)"):format(
			NombreParties(moi), moi.r and Secondes(moi.r) or "aucun", SerieDe(moi)))
	end
end
