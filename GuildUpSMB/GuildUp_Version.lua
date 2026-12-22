-- GuildUpSMB : vérification de version.
-- Chaque GuildUpSMB annonce sa version à la guilde à la connexion ("V~1.3.0", préfixe "GuildUpVer").
-- Si un membre a une version plus récente, une bulle propose de mettre l'addon à jour avec le
-- programme SMB Forever Updater (outils/MiseAJour, voir le README).
-- Si un membre a une version plus ancienne, on lui renvoie la nôtre pour qu'il soit prévenu.
-- Présence : à chaque annonce « V » d'un membre qui arrive, les autres répondent « R~version » après
-- un petit délai au hasard (une seule réponse pour plusieurs arrivées rapprochées). Le nouveau venu
-- sait ainsi tout de suite qui a SMB Forever (en-tête de la fenêtre, page Guilde). « R » ne déclenche
-- aucune réponse ; les versions d'avant 2.13.1 l'ignorent.
-- Fenêtre « Nouveautés » (ns.MontrerNouveautes, /smb nouveautes) : notes de chaque version, au style
-- sombre et doré du kit ns.UI ; elle s'ouvre seule une fois après une mise à jour.

local NOM_ADDON, ns = ...

local PREFIXE = "GuildUpVer"

local function LireVersion()
	local f = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
	if not f then return "0" end
	local ok, v = pcall(f, NOM_ADDON, "Version")
	return (ok and v) or "0"
end

local MA_VERSION = LireVersion()
ns.Version = MA_VERSION

-- -1 si a < b, 0 si égales, 1 si a > b (compare 1.10.0 et 1.9.2 correctement)
local function Comparer(a, b)
	local ta, tb = {}, {}
	for n in tostring(a):gmatch("%d+") do ta[#ta + 1] = tonumber(n) end
	for n in tostring(b):gmatch("%d+") do tb[#tb + 1] = tonumber(n) end
	for i = 1, math.max(#ta, #tb) do
		local x, y = ta[i] or 0, tb[i] or 0
		if x ~= y then return x < y and -1 or 1 end
	end
	return 0
end
ns.ComparerVersions = Comparer -- (page Guilde : versions en retard)

local NomCourt = ns.NomCourt
local NomJoueur = ns.NomJoueur -- (affichage : « Pseudo (Prénom) »)

local versions = {}       -- [nom normalisé] = { nom, v } : annonces reçues pendant la session
-- Dernière version vue de chaque membre, gardée d'une session à l'autre (GuildUpDB.versionsVues[clé] =
-- { v = version, t = date }), oubliée après 60 jours sans nouvelle
local OUBLI_VERSION = 60 * 86400
local function VersionsVues()
	local db = ns.DB and ns.DB()
	if not db then return nil end
	if type(db.versionsVues) ~= "table" then db.versionsVues = {} end
	return db.versionsVues
end
-- version de l'addon d'un membre, pour la page Guilde (GuildUp_Membres.lua) :
--   version, date où on l'a vue (time()), true si annoncée pendant cette session
ns.VersionMembre = function(cle)
	if not cle then return nil end
	local e = versions[cle]
	local vues = VersionsVues()
	local g = vues and vues[cle]
	if e then return e.v, type(g) == "table" and g.t or time(), true end
	if type(g) == "table" and type(g.v) == "string" then
		if type(g.t) ~= "number" or time() - g.t > OUBLI_VERSION then vues[cle] = nil; return nil end
		return g.v, g.t, false
	end
	return nil
end
local plusRecenteVue      -- plus haute version déjà signalée (une seule bulle par version)
local dernierEnvoi = 0

-- version de développement (« 1.6.0-dev » dans le .toc) : on n'annonce rien à la guilde, pour ne pas
-- lui proposer une mise à jour qui n'est pas encore publiée (on reçoit toujours les leurs)
local DEV = MA_VERSION:find("dev", 1, true) ~= nil
local function Annoncer()
	if DEV then return end
	if ns.EnvoyerAddon then ns.EnvoyerAddon(PREFIXE, "V~" .. MA_VERSION, "GUILD") end
	dernierEnvoi = GetTime()
end

-- Réponse de présence à l'annonce d'un membre qui arrive : « R~version », 1 à 7 s plus tard (les
-- réponses de la guilde s'étalent) ; une seule pour plusieurs annonces pendant ce délai
local presencePrevue = false
local function RepondrePresence()
	if DEV or presencePrevue or not ns.EnvoyerAddon then return end
	presencePrevue = true
	C_Timer.After(1 + math.random() * 6, function()
		presencePrevue = false
		ns.EnvoyerAddon(PREFIXE, "R~" .. MA_VERSION, "GUILD")
	end)
end

local derniereAnnonceVue = 0 -- un membre a annoncé une version au moins égale à la mienne
local reponsePrevue = false

local function Recevoir(prefixe, msg, canal, expediteur)
	if prefixe ~= PREFIXE or canal ~= "GUILD" or not msg or not expediteur then return end
	local sorte, v = msg:match("^([VR])~([^~]+)$")
	if not v then return end
	local cle = ns.Normaliser and ns.Normaliser(expediteur) or expediteur
	local moi = ns.Normaliser and ns.Normaliser(UnitName("player")) or UnitName("player")
	if cle == moi then return end
	v = v:gsub("[^%w%.%-]", ""):sub(1, 16) -- texte venu du réseau : chiffres, points et tirets
	if v == "" then return end
	versions[cle] = { nom = expediteur, v = v }
	local vues = VersionsVues()
	if vues then vues[cle] = { v = v, t = time() } end
	if sorte == "V" then RepondrePresence() end
	local c = Comparer(v, MA_VERSION)
	if c >= 0 then derniereAnnonceVue = GetTime() end
	if c > 0 then
		if not plusRecenteVue or Comparer(v, plusRecenteVue) > 0 then
			plusRecenteVue = v
			if ns.Notifier then
				ns.Notifier("version", "Nouvelle version de SMB Forever",
					("%s a la %s (toi : %s) — mets à jour avec |cffffd100SMB Forever Updater|r"):format(NomJoueur(expediteur), v, MA_VERSION),
					nil, function() end)
			end
		end
	elseif sorte == "V" and c < 0 and GetTime() - dernierEnvoi > 60 and not reponsePrevue then
		-- il est en retard : on lui renvoie notre version (au plus une fois par minute), sauf si un
		-- autre membre à jour l'a fait pendant notre petit délai au hasard
		reponsePrevue = true
		dernierEnvoi = GetTime()
		local prevue = GetTime()
		C_Timer.After(2 + math.random() * 5, function()
			reponsePrevue = false
			if derniereAnnonceVue < prevue then Annoncer() end
		end)
	end
end

--------------------------------------------------------------------------------
-- Fenêtre « Nouveautés » : s'ouvre une fois à la première connexion après une mise à jour
-- (/smb nouveautes pour la rouvrir)
--------------------------------------------------------------------------------

local NOM_PUBLIC = (ns.Config and ns.Config.nomPublic) or "SMB Forever" -- GuildUp_Config.lua
-- De la plus récente à la plus ancienne
local ORDRE = { "7.23.1", "7.23.0", "7.22.1", "7.22.0", "7.21.0", "7.20.2", "7.20.1", "7.20.0", "7.19.0", "7.18.0", "7.17.1", "7.17.0", "7.16.0", "7.15.2", "7.15.1", "7.15.0", "7.14.0", "7.13.0", "7.12.1", "7.12.0", "7.11.0", "7.10.3", "7.10.2", "7.10.1", "7.10.0", "7.9.1", "7.9.0", "7.8.0", "7.7.4", "7.7.3", "7.7.2", "7.7.1", "7.7.0", "7.6.3", "7.6.2", "7.6.1", "7.6.0", "7.5.1", "7.5.0", "7.4.0", "7.3.0", "7.2.0", "7.1.1", "7.1.0", "7.0.0", "6.0.0", "5.5.0", "5.4.0", "5.3.1", "5.3.0", "5.2.0", "5.1.1", "5.1.0", "5.0.0", "4.3.2", "4.3.1", "4.3.0", "4.2.0", "4.1.0", "4.0.6", "4.0.5", "4.0.4", "4.0.3", "4.0.2", "4.0.1", "4.0.0", "3.14.2", "3.14.1", "3.14.0", "3.13.1", "3.13.0", "3.12.0", "3.11.0", "3.10.0", "3.9.0", "3.8.1", "3.8.0", "3.7.0", "3.6.0","3.5.2", "3.5.1", "3.5.0", "3.4.1", "3.4.0", "3.3.0", "3.2.1", "3.2.0", "3.1.2", "3.1.1", "3.1.0", "3.0.0", "2.15.0", "2.14.2", "2.14.1", "2.14.0", "2.13.1", "2.13.0", "2.12.0", "2.11.0", "2.10.0", "2.9.0", "2.8.0", "2.7.0", "2.6.2", "2.6.1", "2.6.0", "2.5.1", "2.5.0", "2.4.1", "2.4.0", "2.3.1", "2.3.0", "2.2.0", "2.1.1", "2.1.0", "2.0.1", "2.0.0", "1.6.0", "1.5.1", "1.5.0", "1.4.0", "1.3.0" }
local NOTES = {
	["7.23.1"] = {
		"|cffffd100Recettes manquantes|r : l'infobulle dit d'abord comment avoir la recette (à qui acheter le plan, sur quoi il tombe, quelle quête le donne), sans les caractéristiques de l'objet. La ligne l'annonce aussi : marchand, butin, quête, coffre ou entraîneur.",
		"Correction : un marchand qui vend un objet n'est plus proposé aussi comme monstre à tuer pour l'avoir, dans les recettes comme dans les demandes.",
		"Correction : une recette présente deux fois sous le même nom (Gants en écailles de tortue) n'a plus qu'une ligne.",
	},
	["7.23.0"] = {
		"|cffffd100Recettes manquantes|r : Artisanat, onglet Registre, clique sur un métier puis sur « Manquantes ». Tu y vois les recettes que personne ne connaît dans la guilde, avec où les apprendre (entraîneur ou plan) et qui a déjà le niveau. Choisis un artisan à gauche pour ne voir que ce qu'il peut apprendre.",
		"Survole une recette pour voir où trouver son plan ; clic : la première piste s'affiche sur la carte ; clic droit : le plan dans l'encyclopédie.",
		"Seules comptent les recettes partagées : chaque artisan doit avoir ouvert sa fenêtre de métier au moins une fois avec SMB Forever. Le niveau affiché est une estimation.",
		"Un nouveau fichier : |cffffd100relance le jeu|r, un /reload ne suffit pas.",
	},
	["7.22.1"] = {
		"Connexion plus légère : les demandes de la guilde ne sont renvoyées que si elles ont changé pendant ton absence, au lieu de toutes à chaque fois. L'effet est complet quand tout le monde a cette version.",
		"Moins de travail en jeu : la pastille du médaillon n'est recomptée que si tes sacs ou les demandes changent, et les noms et distances des repères sont réécrits cinq fois par seconde au lieu de chaque image.",
	},
	["7.22.0"] = {
		"|cffffd100Objectif de la semaine|r : un but commun à toute la guilde, du lundi au dimanche, avec sa barre sur l'accueil (|cffffd100/smb semaine|r). Il change chaque semaine : sorties en instance, demandes honorées, niveaux et métiers, rares, boss. Survole-le pour voir la part de chacun. Pour commencer : trois sorties en instance.",
		"|cffffd100Fiche par instance|r : page Instances, bouton « Instances » à gauche, puis un clic sur un donjon. Tu y vois le nombre de sorties, les boss déjà vaincus par la guilde, les records, et qui l'a finie, commencée ou jamais faite.",
		"Un nouveau fichier : |cffffd100relance le jeu|r, un /reload ne suffit pas.",
	},
	["7.21.0"] = {
		"|cffffd100Quelqu'un en a besoin|r : quand un objet demandé par un membre arrive dans tes sacs, une bulle te dit qui le veut et combien tu en as ; une seconde bulle quand tu as toute la quantité. Un clic ouvre les demandes. Elle se coupe avec la case « Demandes » des bulles.",
		"|cffffd100Où le trouver|r : survole une demande pour voir les meilleures pistes (métier, marchand, zones de récolte, monstres et leur taux). Clic : la première s'affiche sur la carte ; clic droit : la fiche complète de l'encyclopédie.",
	},
	["7.20.2"] = {
		"|cffffd100Records d'instances|r : un temps va maintenant du début de la sortie à la mort du boss final. Une sortie abandonnée après un boss ne peut plus être un record. Les ailes (Monastère écarlate, Stratholme…) ont chacune le leur.",
		"Les records ont leur liste, à gauche de la page Instances (bouton « Records ») : ils sont gardés pour toujours et partagés entre membres. Tes sorties encore en mémoire sont examinées à la première connexion.",
		"Correction : un boss dont l'heure est inconnue n'est plus annoncé comme tombé au début de la sortie.",
	},
	["7.20.1"] = {
		"Correction : après une longue absence, le |cffffd100fil d'activité|r, les |cffffd100souvenirs|r, les |cffffd100instances|r et le |cffffd100WoWdex|r te rattrapent vraiment jusqu'au bout, en une seule connexion. La 7.20.0 s'arrêtait après le premier paquet, et le reste n'était plus jamais demandé.",
		"Correction : il y a toujours quelqu'un pour te répondre à la connexion. Depuis la 7.20.0, il arrivait qu'aucun membre ne se croie chargé de le faire.",
		"À la première connexion, l'addon redemande une fois ce qui a pu manquer. Il faut que d'autres membres soient en 7.20.1 pour répondre. |cffffd100Relance le jeu|r après cette mise à jour : elle ajoute un fichier, un /reload ne suffit pas.",
	},
	["7.20.0"] = {
		"Après une absence, le |cffffd100fil d'activité|r et les |cffffd100souvenirs|r te rattrapent entièrement. Ils te renvoyaient les plus récents d'abord : tu repartais alors de la date du dernier reçu, et tout ce qu'il y avait avant restait perdu. La même panne que celle des Instances corrigée en 7.19.0, au même endroit.",
		"Le |cffffd100relais|r tourne : c'était toujours le même membre de la guilde qui renvoyait aux autres ce qu'ils avaient manqué. Il est maintenant choisi selon celui qui réclame, et la charge se répartit.",
		"|cffffd100/smb wowtus corriger|r renvoie tes totaux du WoWTUS à la guilde. Les totaux ne se comparaient que vers le haut : un chiffre parti trop grand, une fois, ne pouvait plus jamais redescendre chez les autres.",
	},
	["7.19.0"] = {
		"Les |cffffd100Instances|r te rattrapent enfin pour de bon. Après une absence, ou en arrivant dans la guilde, tu ne recevais que les dix sorties les plus récentes et les autres étaient perdues pour toujours : elles arrivent maintenant par paquets, des plus anciennes aux plus récentes, et chaque connexion comble la suite.",
		"Les |cffffd100boss|r sont rangés dans l'ordre où ils sont tombés, et non plus par ordre alphabétique — aux Mortemines, VanCleef ne passe plus en premier. Chaque objet du butin indique au passage le boss qui venait de tomber.",
		"Le |cffffd100meilleur temps de la guilde|r sur l'instance s'affiche sous la sortie choisie, et ta sortie le signale quand c'est elle qui le détient.",
		"Une sortie finie laisse une ligne dans le |cffffd100fil d'activité|r, et l'entrée « Instances » du menu porte une pastille quand les autres ont fait des sorties depuis ta dernière visite. Jusqu'ici tout cela se remplissait en silence.",
	},
	["7.18.0"] = {
		"Les |cffffd100Instances|r ont leur propre entrée dans le menu, au lieu d'un onglet caché dans la page Activité : un clic depuis le menu, et la liste prend toute la largeur. |cffffd100/smb instances|r y mène toujours. Rien n'est perdu, c'est le même historique.",
	},
	["7.17.1"] = {
		"Correction : en instance, cibler quelqu'un pouvait afficher une erreur Lua de la bannière du cadre de cible. Le jeu y cache la taille du nom ; l'addon prend maintenant une taille par défaut.",
	},
	["7.17.0"] = {
		"Onglet |cffffd100Instances|r de la page Activité : un tableau |cffffd100Butin par membre|r compte les objets |cff1eff00verts|r, |cff0070ddbleus|r et |cffa335eeépiques|r reçus par chaque personnage, sur toutes les sorties en guilde gardées.",
		"La qualité des objets du butin est mieux reconnue : un objet blanc ou gris n'entre plus dans l'historique par erreur.",
	},
	["7.16.0"] = {
		"Nouvel onglet |cffffd100Instances|r dans la page Activité : l'historique des donjons et des raids faits en guilde. Une sortie est notée dès que tu es dans une instance avec au moins un autre membre de la guilde dans ton groupe.",
		"Pour chaque sortie, tu retrouves la date, la durée, les membres présents, les boss vaincus et le |cffffd100butin|r tombé pour les membres de la guilde (objets verts et mieux). Tout est partagé : les membres absents la retrouvent à leur connexion, pendant 60 jours.",
	},
	["7.15.2"] = {
		"|cffffd100WoWTUS|r : les membres qui ont quitté la guilde disparaissent des classements de toujours et des records. Leurs points sont effacés au bout de 30 jours. S'ils reviennent avant, ils retrouvent tout.",
	},
	["7.15.1"] = {
		"L'addon envoie moins de messages à la guilde. Rouvrir l'onglet du |cffffd100WoWTUS|r ne redemande plus tous les scores à chaque fois, seulement toutes les 10 minutes. À la connexion, la demande part toujours.",
		"Quand tu te connectes, c'est maintenant un membre qui a la |cffffd100version la plus récente|r de l'addon qui te renvoie ce que tu as manqué (demandes, activité, souvenirs, WoWdex, statistiques, WoWTUS). Avant, ce pouvait être un membre resté sur une vieille version, qui ne connaissait pas tout.",
	},
	["7.15.0"] = {
		"|cffffd100WoWTUS|r : les |cffffd100séries|r. Trouve le mot plusieurs jours de suite et ta série s'affiche dans les classements du jour et de toujours, par exemple « série 5 ». Un jour sans mot trouvé la remet à zéro.",
		"Une bulle te prévient quand quelqu'un |cffffd100bat un record|r de vitesse : la première place des plus rapides, ou une place sur le podium. Clique dessus pour voir les records. Elle se coupe avec la case « WoWTUS » des bulles.",
	},
	["7.14.0"] = {
		"|cffffd100WoWTUS|r : un nouvel onglet |cffffd100Records|r dans les classements. En haut, les trois membres qui ont trouvé le mot le plus vite, avec leur meilleur temps.",
		"En dessous, la |cffffd100meilleure moyenne de points par partie|r. Les parties perdues comptent pour zéro, et il faut en avoir joué au moins 3 pour y entrer. Les défaites ne sont comptées qu'à partir de cette version.",
	},
	["7.13.0"] = {
		"|cffffd100WoWTUS|r : une partie commencée sur un griffon ne s'arrête plus à l'atterrissage. Tu peux la finir au sol, et le chrono continue tant que la page est ouverte. Il faut toujours être en vol pour commencer le mot du jour.",
		"|cffffd100WoWTUS|r : un troisième classement, |cffffd100Toujours|r, additionne tous les points de chacun depuis qu'il joue, avec le nombre de mots trouvés. Il ne repart jamais à zéro. Il démarre avec les points des deux dernières semaines.",
	},
	["7.12.1"] = {
		"|cffffd100WoWTUS|r : on ne peut plus jouer deux fois le mot du jour en changeant de PC. Ta partie suit ton personnage : les lignes jouées sur un PC se retrouvent sur l'autre, et un mot déjà trouvé ou perdu le reste. Il faut qu'un membre de la guilde ait été connecté entre-temps pour garder ta partie.",
	},
	["7.12.0"] = {
		"Tu peux maintenant |cffffd100déplacer la bulle|r à la souris. Ouvre les options, onglet Bulles, puis clique sur « Déplacer la bulle ». Glisse la bulle modèle où tu veux et clique dessus pour terminer.",
		"Tu peux aussi choisir son |cffffd100point d'ancrage|r. C'est le point de la bulle qui reste en place quand son texte est plus long ou plus court.",
		"Chaque réglage de la page Options a maintenant une |cffffd100infobulle|r qui explique ce qu'il fait. Passe la souris sur un réglage pour la lire.",
		"Les textes de la page Options ont été réécrits en phrases simples.",
	},
	["7.11.0"] = {
		"La page |cffffd100Options|r est refaite, en onglets : Général, Barres de nom, Repères, Carte, Bulles, Infobulles, Apparence. Tout ce qui ne se réglait qu'avec une commande |cffffd100/smb|r, ou pas du tout, y a maintenant sa case.",
		"|cffffd100Repères|r (les portraits des membres au bord de l'écran) : taille, portrait ou icône de classe, anneau à la couleur de la classe ou du rôle, nom, distance, flèches, taille du texte, opacité. Un bouton |cffffd100Aperçu|r montre le résultat sans attendre qu'un membre passe sur ta carte.",
		"Tu choisis aussi |cffffd100quand|r les repères s'affichent : en combat ou non, en ville, en vol, seulement en tenant Alt, Ctrl ou Maj, seulement ton groupe ou seulement les autres, membres derrière toi, membres sur un autre layer, distance maximale et nombre de repères.",
		"|cffffd100Carte du monde|r : tu peux cacher les membres ou leur portrait, et cacher les |cffffd100souvenirs|r de la guilde, en entier, par genre (niveaux, métiers, tirages) ou au-delà d'une certaine ancienneté. Rien n'est effacé.",
		"|cffffd100Apparence|r : six habillages (brun et or, nuit, forêt, braise, arcane, ardoise), une couleur d'accent au choix et l'opacité du fond. Aussi : |cffffd100/smb habillage|r.",
		"|cffffd100Bulles|r : durée, taille, place à l'écran et son. |cffffd100Infobulles|r : chaque ligne que l'addon ajoute aux infobulles du jeu se coupe à part, comme l'Alt + clic sur un objet. Les sons de l'interface, la taille du médaillon et l'ouverture des Nouveautés après une mise à jour se règlent aussi.",
		"Pour les bricoleurs : un autre addon peut maintenant |cffffd100rhabiller|r SMB Forever (couleurs, textures des cadres, retouches bouton par bouton). Le README l'explique et un exemple prêt à copier est fourni.",
	},
	["7.10.3"] = {
		"Une |cffffd100demande retirée revenait|r au bout de quelques jours, ou dès qu'un membre absent au moment du retrait se reconnectait et la prenait. Corrigé : une demande honorée ou retirée est maintenant définitive, plus rien ne la rouvre, et celui qui revient d'une absence apprend enfin ce qui a été retiré pendant ce temps.",
	},
	["7.10.2"] = {
		"Le Motus s'appelle maintenant |cffffd100WoWTUS|r. Rien d'autre ne change : ta partie du jour, tes points de la semaine et tes réglages sont gardés, et |cffffd100/smb motus|r continue de marcher à côté de |cffffd100/smb wowtus|r.",
		"|cffffd100/smb diag|r rend enfin la ligne du WoWTUS : elle manquait à la liste des diagnostics.",
	},
	["7.10.1"] = {
		"Le |cffffd100WoWTUS|r s'ouvrait sur un onglet vide : corrigé. Une infobulle accrochée au mauvais endroit faisait échouer la construction de la page, en silence.",
		"Un |cffffd100classement de la semaine|r s'ajoute à côté de celui du jour : les points de chaque jour joué depuis lundi, additionnés, et le compte des jours joués. Il repart à zéro le lundi. Les totaux circulent dans la guilde, donc ton classement se remplit même pour les jours où tu n'étais pas connecté.",
		"Le verrou du vol est plus strict : quand le client ne sait pas dire si tu es sur un griffon, l'addon exige maintenant que tu viennes de payer un trajet. Un charme ou une cinématique n'ouvre plus le jeu.",
	},
	["7.10.0"] = {
		"Un |cffffd100WoWTUS|r rejoint la page Jeux : un mot à trouver chaque jour, le même pour toute la guilde. Mais on n'y joue qu'|cffffd100en vol|r, sur un griffon : le mot t'attend pendant le trajet et la grille se ferme à l'atterrissage. Si tu atterris avant d'avoir trouvé, elle reprend où tu l'as laissée au vol suivant, chrono compris.",
		"La première lettre est donnée, six lignes sont offertes. Or : bonne lettre, bonne place. Bronze : bonne lettre, mauvaise place. Le clavier à l'écran se colore de ce que tu as déjà appris, et tu peux taper au clavier comme cliquer les touches.",
		"Les |cffffd100points du jour|r récompensent la vitesse : 100 de base, un point par seconde gagnée, 25 par ligne dont tu n'as pas eu besoin et 20 par lettre au-delà de cinq. Le |cffffd100classement du jour|r se remplit tout seul avec les scores de la guilde.",
		"Les 1 318 mots sortent des noms français du jeu : tu y retrouveras de l'étoffe, des écailles et quelques murlocs.",
	},
	["7.9.1"] = {
		"Le |cffffd100Bizkit|r est de retour dans la page Jeux : la 7.9.0 l'avait fait disparaître. Désolé pour la partie manquée !",
	},
	["7.9.0"] = {
		"L'appel du |cffffd100Bizkit|r a maintenant son propre son, chez tous les membres qui ne sont pas à table : impossible de le confondre avec une autre bulle.",
		"Tu as raté la bulle ? L'appel reste |cffffd1005 minutes|r : pastille et halo sur le médaillon et sur le menu Jeux. En combat, la bulle attend que tu en sortes.",
		"Pas tout de suite disponible ? Ouvre la table et clique sur |cffffd100« J'arrive ! »|r : celui qui a appelé est prévenu, et toute la table voit qui est en route.",
	},
	["7.8.0"] = {
		"Pas assez de monde autour de la table du |cffffd100Bizkit|r ? Assieds-toi et clique sur |cffffd100« Appeler la guilde »|r : tous les membres qui ne sont pas à table reçoivent une bulle qui dit combien vous êtes et combien de places restent. Un clic sur la bulle ouvre la table. Un appel toutes les 2 minutes au plus.",
		"Dans les options, la case des notifications « Tirages » s'appelle maintenant |cffffd100« Jeux »|r : elle coupe aussi ces appels.",
	},
	["7.7.4"] = {
		"Petit ménage dans la sauvegarde du |cffffd100WoWdex|r : les relevés de butin d'un membre dont plus rien n'est arrivé depuis |cffffd100un an|r sont oubliés à la connexion. Ils gonflaient la sauvegarde de tout le monde pour toujours. Tant qu'un membre joue, même sans rien fouiller, ses relevés restent comptés dans les taux de la guilde.",
	},
	["7.7.3"] = {
		"Le |cffffd100« ! »|r des quêtes ne se met plus sur presque tous les monstres. Quand une quête demande un objet qui tombe d'un peu partout — de la Terrestrine, de l'étoffe, du cuir — l'addon marquait chacune des espèces qui peut le lâcher : 94 monstres pour la seule Terrestrine. Ces butins communs sont désormais ignorés, et le « ! » redevient ce qu'il doit être : le signe d'une cible précise.",
	},
	["7.7.2"] = {
		"Le |cffffd100WoWdex|r compte enfin le butin quand tu ramasses vite : avec le ramassage automatique, la fenêtre de butin était déjà vide quand l'addon la lisait, et presque aucun corps fouillé n'était compté. Tes monstres passent maintenant bien à « dépouillé », et les taux de butin de la guilde vont pouvoir se remplir.",
		"En |cffffd100donjon|r, le jeu cache aux addons qui sont les monstres : aucun n'était capturé, par personne. Les |cffffd100boss|r le sont maintenant à la fin du combat, et les autres monstres quand ils te donnent de l'expérience ou que tu fouilles leur corps.",
		"Plus de message d'erreur « secret » en haut de l'écran quand tu ouvres un butin en donjon.",
	},
	["7.7.1"] = {
		"Le |cffffd100« ! »|r des objectifs de quête ne s'affiche plus sur tous les monstres : il ne marque à nouveau que ceux dont tu as vraiment besoin. L'infobulle du client range la ligne de niveau sous le même numéro que les objectifs de quête, et l'addon la prenait pour une quête à faire.",
	},
	["7.7.0"] = {
		"Le |cffffd100Registre|r de l'Artisanat se lit maintenant |cffffd100par métier|r : un panneau pour chacun, avec ses quatre meilleurs artisans, leur niveau et leur nombre de recettes. D'un coup d'œil, tu vois qui est le plus avancé, qui est en ligne, et quel métier manque à la guilde.",
		"Clique sur un métier : à gauche le |cffffd100classement complet|r, à droite toutes les recettes que la guilde connaît, avec |cffffd100qui sait les faire|r. Plus besoin d'ouvrir les fiches une par une pour savoir à qui demander. « Un seul artisan » fait ressortir les recettes qu'une seule personne détient.",
		"La recherche d'une recette allume les métiers concernés et y range ceux qui la connaissent. Si tu as un métier sans être dans les quatre premiers, ta ligne s'affiche quand même, avec ton rang.",
	},
	["7.6.3"] = {
		"La page |cffffd100Quêtes|r ne t'apparie plus seulement avec ceux qui ont exactement la même quête : elle te montre aussi les membres engagés dans la |cffffd100même suite|r, à une autre étape. Vous allez au même endroit à quelques minutes près — c'est le cas qu'on rate tout le temps.",
		"L'|cffffd100Encyclopédie|r en sait bien plus : elle connaît maintenant d'où viennent |cffffd10017 856 objets|r au lieu de 8 259, dont 1 504 qu'on ne savait pas où acheter. Marchands, butin, récolte, contenants et quêtes : rien de ce qu'elle savait n'a été perdu, tout a été complété.",
		"Quand un objet vient d'une |cffffd100quête|r, l'Encyclopédie dit maintenant ce qu'elle rapporte et s'il faudra le |cffffd100choisir|r parmi plusieurs récompenses. Le jeu ne te le dit qu'une fois la quête prise : là, tu le sais avant de partir.",
	},
	["7.6.2"] = {
		"Les |cffffd100taux de butin|r du WoWdex sont maintenant dans l'addon : rien à installer, rien à télécharger, ils arrivent avec la mise à jour comme le bestiaire. Ils viennent de la base ForeverDB, qui réunit QuestieDB, VMaNGOS, cMaNGOS et pfQuest.",
	},
	["7.6.1"] = {
		"Les |cffffd100taux de butin|r du WoWdex sont maintenant dans l'addon : rien à installer, rien à télécharger, ils arrivent avec la mise à jour comme le bestiaire. Ils viennent de la base ForeverDB, qui réunit QuestieDB, VMaNGOS, cMaNGOS et pfQuest.",
		"L'|cffffd100Encyclopédie|r en sait bien plus : elle connaît maintenant d'où viennent |cffffd10017 856 objets|r au lieu de 8 259, dont 1 504 qu'on ne savait pas où acheter. Marchands, butin, récolte, contenants et quêtes : rien de ce qu'elle savait n'a été perdu, tout a été complété.",
		"Quand un objet vient d'une |cffffd100quête|r, l'Encyclopédie dit maintenant ce qu'elle rapporte et s'il faudra le |cffffd100choisir|r parmi plusieurs récompenses. Le jeu ne te le dit qu'une fois la quête prise : là, tu le sais avant de partir.",
		"Le |cffffd100programme de mise à jour|r se renouvelle maintenant tout seul, comme l'addon : plus besoin de le retélécharger à la main quand il change. Sa nouvelle version prend la main au lancement suivant.",
	},
	["7.6.0"] = {
		"|cffffd100WoWdex|r : la fiche d'un monstre donne maintenant un |cffffd100taux de butin|r pour les objets que la guilde n'a pas encore vus tomber. Ils viennent de la base ForeverDB, qui réunit QuestieDB, VMaNGOS, cMaNGOS et pfQuest. Le taux mesuré par la guilde passe toujours avant.",
		"La base ajoute aussi les objets que le bestiaire ne listait pas, comme le butin commun. Quand la guilde fouille assez de corps, son propre taux prend la place de celui de la base.",
	},
	["7.5.1"] = {
		"Le |cffffd100« ! »|r des objectifs de quête ne s'affiche plus sur des monstres sans rapport avec tes quêtes. Les données décrivent parfois une quête avec plus d'objectifs que le jeu n'en montre : les monstres de ces objectifs en trop étaient marqués en permanence.",
	},
	["7.5.0"] = {
		"|cffffd100WoWdex|r : bouton |cffffd100« Y aller »|r sur la fiche d'un rare repéré depuis moins d'une heure. Il pose le repère du jeu à l'endroit du repérage et ouvre la carte.",
		"|cffffd100WoWdex|r : la fiche d'un rare dit quand un membre l'a |cffffd100tué|r pour la dernière fois, pour savoir s'il a eu le temps de réapparaître. Un rare tué depuis son repérage n'est plus signalé comme repéré.",
		"|cffffd100WoWdex|r : distances ! La fiche donne la distance de l'apparition la plus proche et celle du repérage ; le carnet de chasse, celle de chaque monstre pisté.",
		"|cffffd100WoWdex|r : passe la souris sur « Vu », « Capturé » ou « Dépouillé » dans une fiche pour lire ce que veut dire chaque palier.",
	},
	["7.4.0"] = {
		"|cffffd100Fenêtre SMB Forever|r plus grande, pour donner de la place à toutes les pages. L'accueil montre une ligne de plus dans chaque carte ; le WoWdex affiche 35 monstres à la fois, quatre rares par ligne, et un butin plus long dans la fiche.",
		"Elle tient toujours dans l'écran : si ton écran est petit ou si l'interface de ton jeu est agrandie, sa taille se réduit toute seule. Le réglage « Taille de la fenêtre » des options (ou /smb taille) reste là pour l'ajuster.",
	},
	["7.3.0"] = {
		"Le |cffffd100WoWdex|r est refait, et les |cffffd100rares|r en sont l'objectif ! Le compteur de l'entête compte tes rares, rares élites et boss capturés (400 au total). Ils te donnent un |cffffd100titre de chasseur|r, de Novice à Légende de Forever.",
		"|cffffd100WoWdex|r : cinq onglets. « Avis de recherche » montre les rares et boss en grandes cartes avec leur modèle 3D. « Bestiaire » range tous les monstres en cases numérotées. « Zones » donne ta progression zone par zone, avec « Tu es ici » et les rares qu'il te manque. « Carnet de chasse » : tes titres, ta progression, tes dernières captures. « Guilde » : le classement.",
		"|cffffd100Rare en vue !|r Quand un rare que tu n'as pas capturé apparaît près de toi, une alerte sonne. La guilde est prévenue : les membres à qui il manque reçoivent une bulle, et sa fiche dit qui l'a repéré et quand. Ta position n'est jointe que si tu la partages.",
		"|cffffd100WoWdex|r : bouton « Pister » sur la fiche d'un monstre (10 au plus) : une alerte te prévient quand il est en vue. Les rares à capturer et les monstres pistés portent un losange sur leur barre de nom. Alertes et losanges se règlent dans le carnet de chasse.",
		"|cffffd100WoWdex|r : le classement de la guilde se joue aux rares capturés, avec le titre de chacun et ses premières captures. Chaque rare capturé par un membre entre dans le fil d'activité. Un membre resté à une version plus ancienne apparaît sans nombre de rares.",
		"|cffffd100WoWdex|r : nouvelle fiche (paliers datés, guilde, butin toujours visible, « Sur la carte », « Lier » dans la discussion) et flèches pour passer au monstre suivant. Une bulle salue un nouveau titre et une zone terminée.",
	},
	["7.2.0"] = {
		"|cffffd100Fenêtre SMB Forever|r : un coup de frais sur toutes les pages. Moins de cadres et des bordures plus discrètes, pour mieux voir le contenu.",
		"Dans le menu, la section ouverte se repère à son fond clair, à son trait doré et à son icône en couleurs. Même chose pour une ligne choisie dans une liste.",
	},
	["7.1.1"] = {
		"|cffffd100WoWdex|r : fin de l'erreur d'addon « GuildUpSMB a tenté d'appeler une fonction protégée », qui s'affichait à chaque connexion ou /reload depuis la 7.0.0.",
	},
	["7.1.0"] = {
		"|cffffd100WoWdex|r : les taux de drop sont maintenant ceux de |cffffd100toute la guilde|r : chaque corps fouillé par un membre compte, même pendant ton absence (rattrapé à la connexion). La fiche dit combien de corps et combien de membres.",
		"|cffffd100WoWdex|r : cherche un |cffffd100objet|r ! Tape son nom dans la recherche : les monstres qui le lâchent s'affichent, ceux où la guilde l'a déjà trouvé en premier, avec le taux.",
		"|cffffd100Encyclopédie|r (Alt + clic sur un objet) : nouvelle section « Trouvé par la guilde » avec les monstres et leur taux ; un clic ouvre leur fiche dans le WoWdex.",
		"|cffffd100WoWdex|r : dépecer un corps (même vide) ne compte plus comme une dépouille, et le cuir n'entre plus dans le butin du monstre. Le vol à la tire ne compte plus comme une capture : le monstre est toujours vivant !",
	},
	["7.0.0"] = {
		"Nouveau : le |cffffd100WoWdex|r (menu WoWdex, ou /smb wowdex) ! Plus de 3 300 monstres de Forever à compléter, du plus faible au plus fort. Chacun se |cffffd100voit|r (barre de nom, cible), se |cffffd100capture|r (le vaincre, seul ou en groupe) et se |cffffd100dépouille|r. Un monstre jamais croisé reste « ??? ».",
		"|cffffd100WoWdex|r : chaque fiche montre le monstre en 3D, son niveau, ses zones (« Voir sur la carte »), et son butin avec les taux mesurés par toute la guilde à chaque corps fouillé. Un monstre absent de la liste mais croisé en jeu y entre aussi.",
		"|cffffd100WoWdex|r : en guilde, le premier à capturer un monstre l'inscrit pour tous ; capturer un rare ou un boss pour la première fois entre dans le fil d'activité. Bouton « Classement » : qui a capturé le plus de monstres. Infobulle des monstres : « à capturer » ou « capturé ×12 ».",
	},
	["6.0.0"] = {
		"|cffffd100Bizkit|r : de vraies parties ! Dès le premier lancer, chacun garde sa place, et qui quitte la table ne peut plus revenir avant la partie suivante. Pas d'évasion : un prisonnier ne peut pas quitter la table. Un nouveau joueur peut toujours s'asseoir.",
		"|cffffd100Bizkit|r : seul le joueur qui a créé la partie (le premier assis) peut lancer une nouvelle partie ; s'il a quitté la table, tout le monde le peut. Mettez tous l'addon à jour pour jouer ensemble.",
	},
	["5.5.0"] = {
		"|cffffd100Bizkit|r : quand un joueur distribue ses attaques après un double, toute la table voit en direct qui va les recevoir : « +2 » sur les portraits visés, au fil de ses clics.",
	},
	["5.4.0"] = {
		"|cffffd100Bizkit|r : fini les points qui descendent ! Chacun compte maintenant ses |cffffd100coups|r : 0 au départ, et le compteur ne fait que monter. Un coup pris s'affiche « +1 » sur le portrait. « Nouvelle partie » remet tout le monde à 0.",
	},
	["5.3.1"] = {
		"|cffffd100Bizkit|r : les effets d'un lancer (points perdus, prisons, vecteur) s'affichent maintenant 1,5 s après que les dés se sont posés, pour tous les lancers. Le temps de lire les dés : un 7 ne se devine plus à l'absence d'effet !",
	},
	["5.3.0"] = {
		"|cffffd100Bizkit|r : la table est plus lisible. Les deux prisons sont maintenant des |cffffd100cachots|r dans les coins de la table : on y voit le prisonnier, et pour la prison de 3, son cran.",
		"Sous la table, la case |cffffd100Ce lancer|r montre les dés, le lanceur et une ligne par effet : qui perd combien, et pourquoi. À droite, chaque lancer garde ses effets en dessous.",
		"À qui le tour, tes attaques ou ton cri s'affichent en haut de la table, avec le temps qui reste.",
		"Rien ne trahit plus un 7 : la somme du lancer en cours n'est plus affichée, et la page s'ouvre à chaque lancer (plus seulement sur un 7). À toi de compter !",
	},
	["5.2.0"] = {
		"|cffffd100Bizkit|r : plus de spoiler ! Le résultat d'un lancer (points perdus, prisons, derniers lancers) ne s'affiche qu'une fois les dés posés.",
		"Les points perdus restent affichés à côté de chaque joueur (« -2 ») jusqu'au lancer suivant : on voit bien qui a pris quoi.",
		"Quand un joueur clique sur |cffffd100Bizkit !|r, une bulle « Bizkit ! » apparaît au-dessus de son portrait.",
	},
	["5.1.1"] = {
		"|cffffd100Montée de niveau|r : l'anneau doré autour du portrait est plus grand, il entoure maintenant tout le dessin au lieu de passer dessus.",
	},
	["5.1.0"] = {
		"|cffffd100Bizkit|r : le bouton |cffffd100Bizkit !|r est maintenant toujours là, à côté de « Lancer les dés ». Sur un 7, tout le monde clique, le lanceur aussi, dans n'importe quel ordre : le dernier perd un point. Mais attention, cliquer quand les dés ne font pas 7 coûte un point !",
		"Plus de 7 attaques sur un même joueur : celles que personne d'autre ne peut plus recevoir, c'est pour toi. Et le vecteur ne touche un joueur seul que s'il arrive vraiment près de lui ; sinon, dégâts de zone.",
		"On voit mieux ce qui se passe : un « -1 » monte au-dessus du joueur qui perd des points, les prisons ont leurs barreaux de couleur (orange pour la prison de 3, bleus pour la prison de 5) et leur pastille, et la lueur du joueur dont c'est le tour ne clignote plus.",
		"Les règles ont changé : pour compter les mêmes points, tous les joueurs de la table doivent avoir cette version.",
	},
	["5.0.0"] = {
		"|cffffd100Bizkit|r : un nouveau jeu de dés dans la page Jeux (ou |cffffd100/smb bizkit|r). Une table pour toute la guilde, huit places autour : clique sur une place libre pour t'asseoir. Chacun commence avec 30 points et lance deux dés à son tour : toute la table les voit partir de ta place, rouler et se poser sur le tapis.",
		"Un 7 ? Le lanceur crie |cffffd100Bizkit !|r d'un clic, dans la discussion de guilde, et le bouton apparaît chez tous les joueurs de la table : crie à ton tour, le plus vite possible. Le dernier perd un point !",
		"Un 3 ? Direction la |cffffd100prison de 3|r, jusqu'à ce qu'un autre joueur y entre. Tant que tu y es, chaque dé qui montre un 3, chez n'importe quel joueur, te coûte un point. Un double 3 ? Deux points !",
		"Et si tu refais 3 en prison, c'est pire : La Prison (chaque 3 te coûte 2 points), la Prison du cuirassé (3 points), le Donjon de Fort-de-Durn (4 points), puis la Prison d'Alcaz (5 points). Seul un autre joueur qui fait 3 t'en sort.",
		"Un 5 ? |cffffd100Prison de 5|r, si personne n'y est déjà. Là, chaque 5 des autres joueurs te coûte un point, et la seule façon d'en sortir, c'est de refaire 5 toi-même.",
		"Un double ? Tu |cffffd100attaques|r : autant d'attaques que la valeur du dé (7 pour un double 1), à répartir d'un clic sur les joueurs de ton choix, et chacune leur coûte un point. Double 6 : 6 attaques, ou tu tentes ta chance en relançant, et la somme des dés donne tes attaques.",
		"Et gare au |cffffd1009|r (le joueur d'avant perd un point), au |cffffd10010|r (c'est toi qui le perds) et au |cffffd10011|r (le joueur d'après perd un point).",
		"Et quand les dés ne font rien de tout ça, le |cffffd100vecteur|r : une ligne part du plus petit dé vers le plus grand, et le joueur qu'elle vise perd un point. Si elle tombe entre deux joueurs : dégâts de zone, les deux trinquent !",
	},
	["4.3.2"] = {
		"Addon plus léger : 8 Mo d'anciennes copies d'images inutiles en moins. Le programme de mise à jour les retire tout seul de ton dossier.",
	},
	["4.3.1"] = {
		"|cffffd100Souvenirs de la guilde|r : sur la carte du monde, chaque souvenir est maintenant un anneau, vide au centre pour laisser voir la carte, au lieu d'un symbole de raid. La couleur dit de quoi il s'agit : jaune pour un niveau, orange pour un métier, violet pour un tirage gagné.",
	},
	["4.3.0"] = {
		"|cffffd100Page Aide|r : une nouvelle entrée dans le menu (ou |cffffd100/smb aide|r) qui liste les 44 commandes de l'addon, rangées par chapitre, avec une phrase expliquant ce que fait chacune, ses autres écritures, et son état quand c'est un interrupteur (activé ou désactivé). Une case de recherche filtre la liste, et un clic sur une ligne lance la commande.",
		"|cffffd100/smb gu|r s'appelle maintenant |cffffd100/smb biere|r (l'ancienne écriture marche toujours) : elle affiche ou non la chope qui descend de l'écran quand un membre crie, et ne lance pas le cri. Douze commandes qui n'étaient écrites nulle part sont enfin documentées.",
	},
	["4.2.0"] = {
		"|cffffd100Ne pas déranger|r : |cffffd100/smb calme|r (ou la case dans Options > Notifications) coupe toutes les bulles de l'addon quand tu veux être tranquille. |cffffd100/smb calme 30|r le fait pour 30 minutes. En sortant, l'addon te dit en une ligne ce qui est passé pendant ce temps.",
		"La guilde le voit : une lune apparaît devant ton nom dans la page Guilde, avec une ligne dans ton infobulle, pour que personne ne te chuchote pour rien. Le mode suit aussi le |cffffd100/dnd|r du jeu, ce qui se coupe dans les options.",
	},
	["4.1.0"] = {
		"|cffffd100Quêtes|r : un membre qui fait la même quête que toi et qui passe à côté est maintenant signalé par une bulle, avec sa distance et un clic pour ouvrir la page. C'est le cas qu'on rate tout le temps : deux membres sur le même camp sans le savoir. Au plus une bulle toutes les trois minutes, jamais en instance ni en vol, et coupable dans Options > Notifications > Quêtes.",
		"Sur la page Quêtes, les membres les plus proches passent en premier, avec leur distance, et les quêtes dont un membre est tout près remontent en haut de la liste. Rien n'est envoyé de plus sur le réseau : l'addon se sert des positions qu'il partage déjà.",
	},
	["4.0.6"] = {
		"|cffffd100Portraits|r : celui d'un membre reste affiché quand il est en instance (au lieu de l'icône de sa classe), et celui d'un membre de ton groupe est reconnu même s'il n'a pas encore partagé sa position.",
	},
	["4.0.5"] = {
		"Correction d'une image mal affichée (un anneau).",
	},
	["4.0.4"] = {
		"Petits réglages.",
	},
	["4.0.3"] = {
		"|cffffd100Cri de guilde|r : plus d'erreur Lua quand quelqu'un parle en combat ou en instance (le jeu y cache les messages aux addons)."
	},
	["4.0.2"] = {
		"Correction de bugs Lua.",
	},
	["4.0.1"] = {
		"|cffffd100Demandes|r : la page s'ouvre de nouveau en entier (elle s'arrêtait sur une erreur, sans formulaire ni liste).",
	},
	["4.0.0"] = {
		"|cffffd100SMB Forever se réorganise|r : un menu par fonction, dans cet ordre : Accueil, Demandes, Artisanat, Quêtes, Guilde, Jeux, Événements, Activité, Statistiques. Tout le monde doit passer à cette version : les dons, besoins, commandes et projets des anciennes versions ne passent plus.",
		"|cffffd100Demandes|r (nouveau) : publie ce qu'il te faut, une ressource (« 20 Étoffe de lin ») ou un objet à fabriquer. Toute la guilde voit la liste, même quand tu es hors ligne. Un membre clique « Je m'en occupe » : son nom s'affiche, tu es prévenu. Puis « C'est fait ! » (ou « Reçu ! » de ton côté). Ceux qui ont l'objet dans leurs sacs ou leur banque, ou qui savent le fabriquer, reçoivent une bulle. Tes anciens besoins deviennent des demandes.",
		"Les demandes remplacent les |cffffd100dons|r, les |cffffd100besoins|r, les |cffffd100commandes d'artisanat|r et les |cffffd100projets de guilde|r, qui disparaissent. Les demandes honorées comptent pour la générosité du podium.",
		"|cffffd100Artisanat|r simplifié : deux onglets, Registre et Crafts (l'ancien onglet Items). Le bouton « Demander » (Crafts, encyclopédie, clic sur une recette dans le Registre) prépare une demande d'artisanat.",
		"|cffffd100Jeux|r (nouveau) : le tirage au sort a sa page, avec le tirage en cours à gauche et la préparation du suivant à droite (lot, participants). D'autres jeux pourront s'y ajouter.",
		"La |cffffd100recherche de groupe|r de la guilde est retirée. Sur la page Quêtes, « Inviter » invite directement les membres en ligne qui ont la même quête.",
		"L'accueil montre les demandes que tu peux honorer, tes demandes en cours et les deux prochains événements.",
	},
	["3.14.2"] = {
		"Petits réglages.",
	},
	["3.14.1"] = {
		"Petits réglages.",
	},
	["3.14.0"] = {
		"|cffffd100Connexions plus fluides|r : quand tu te connectes, un membre te renvoie tout ce que tu as manqué (dons, projets, événements, fil d'activité, souvenirs, présence…), ce qui faisait des dizaines de messages à la suite. Pendant ce temps, un appel à l'aide ou un vote attendait son tour, parfois une quinzaine de secondes. Ces longs envois passent maintenant en arrière-plan : ce qui est urgent part tout de suite, le rattrapage suit tranquillement.",
		"Quand plusieurs membres se connectent coup sur coup, le même rattrapage n'est plus répété pour chacun : tout le monde le reçoit du premier envoi. |cffffd100/smb diag|r compte les messages de rattrapage et ceux évités.",
	},
	["3.13.1"] = {
		"|cffffd100Statistiques|r : le survol d'une case de la semaine type affiche enfin le nombre moyen de membres en ligne à cette heure-là.",
		"Les relevés de présence envoyés à un membre qui se connecte partent petit à petit : ils ne retardent plus les groupes, votes et appels à l'aide. La page Statistiques ne refait plus tous ses calculs à chaque rafraîchissement de la fenêtre.",
	},
	["3.13.0"] = {
		"|cffffd100Layers|r : SMB Forever repère sur quelle copie de la zone (layer) tu es, en lisant les PNJ que tu survoles ou cibles, et le partage avec la guilde. Autour de l'écran, un membre sur un autre layer porte « |cffff9f40autre layer|r » à côté de sa distance : tu ne le verras pas, même tout près. L'infobulle des repères et celle de la page Guilde le disent aussi.",
		"Clic droit sur son portrait, puis |cffffd100Demander à rejoindre son layer|r : il reçoit une bulle pour t'inviter dans son groupe, et le jeu te fait passer sur son layer. |cffffd100/smb layer|r montre ton layer et qui est avec toi. C'est une première version : dis-nous si l'indication se trompe.",
	},
	["3.12.0"] = {
		"|cffffd100Carte des souvenirs|r : les grands moments de la guilde sont épinglés sur la carte du monde, là où ils sont arrivés. Étoile : niveau 10, 20, 30… et niveau maximum ; rond : nouveau métier ou palier de métier ; losange : tirage au sort gagné. Survole un symbole pour voir qui, quoi et quand.",
		"Les souvenirs se gardent sans limite de durée et s'échangent à la connexion, même pour ceux qui étaient absents. Ils commencent avec cette version, et seulement pour les membres qui partagent leur position (pas en instance). |cffffd100/smb souvenirs|r les cache ou les montre sur la carte.",
	},
	["3.11.0"] = {
		"|cffffd100Fil d'Ariane|r : clic droit sur le portrait d'un membre autour de l'écran, puis |cffffd100Suivre sa trace|r. Un repère doré en forme d'empreintes montre l'étape suivante du chemin qu'il a pris ces 10 dernières minutes : suis-le d'étape en étape jusqu'à le rejoindre. Pratique pour retrouver une entrée de grotte, un PNJ caché ou un chemin de montagne.",
		"La trace suivie s'affiche aussi en pointillés dorés sur la carte du monde. Un clic sur le repère doré (ou « Arrêter de suivre sa trace » dans le menu) arrête le suivi ; il s'arrête tout seul quand tu as rejoint le membre.",
	},
	["3.10.0"] = {
		"|cffffd100Statistiques de présence|r : nouvelle page |cffffd100Statistiques|r du menu (ou |cffffd100/smb stats|r) pour savoir quand organiser les sorties. L'addon relève toutes les 10 minutes le nombre de membres en ligne (d'après la liste de guilde, addon ou pas) et garde 8 semaines.",
		"La page montre la |cffffd100semaine type|r (grille jours x heures, plus c'est clair, plus il y a de monde), les cinq meilleurs créneaux, les membres en ligne par jour sur 28 jours et la courbe d'aujourd'hui. Les relevés se partagent entre membres : au bout de quelques jours tout le monde a la même courbe. Rien n'existe avant cette version : il faut deux ou trois semaines pour que la semaine type soit parlante.",
	},
	["3.9.0"] = {
		"|cffffd100Sondages|r : |cffffd100/smb sondage|r (ou « Sondage » dans le menu du clic droit sur le médaillon) pose une question à la guilde, avec 2 à 5 choix et 1 à 10 minutes pour voter. Les membres connectés reçoivent une bulle et votent d'un clic ; les résultats s'affichent en direct et on peut changer d'avis jusqu'à la fin.",
		"Les votes sont publics : survole un choix pour voir qui l'a choisi. Le résultat arrive en bulle à la fin. Les bulles se coupent dans |cffffd100Options > Notifications > Sondages|r.",
	},
	["3.8.1"] = {
		"|cffffd100Repères à l'écran|r : un membre à moins de 100 m n'a plus de repère (tu le vois déjà en jeu). La distance se règle dans |cffffd100Options > Carte et repères|r (« Repères au-delà de », 0 pour toujours les voir).",
	},
	["3.8.0"] = {
		"|cffffd100Repères à l'écran|r : un clic droit sur le portrait d'un membre ouvre un menu pour le chuchoter, l'|cffffd100inviter dans le groupe|r ou le retrouver dans la page |cffffd100Guilde|r. Le clic gauche chuchote toujours.",
	},
	["3.7.0"] = {
		"Les pages |cffffd100Jouer ensemble|r et |cffffd100Mes carnets|r sont retirées pour alléger SMB Forever. Avec elles disparaissent le statut « Dispo pour grouper », les listes de courses et leur mini-liste à l'écran, ainsi que les commandes /smb ensemble, /smb dispo et /smb carnet.",
		"Pour grouper, il reste les pages |cffffd100Groupes|r et |cffffd100Quêtes en commun|r. Dans Artisanat > Items et dans l'encyclopédie, le bouton |cffffd100Ajouter|r met maintenant l'objet dans un projet de guilde.",
	},
	["3.6.0"] = {
		"|cffffd100Fil d'activité|r : la page |cffffd100Activité|r du menu (ou |cffffd100/smb activite|r) fonctionne enfin (en 3.5.2, elle n'était pas chargée et refermait la fenêtre). Elle garde ce qui se passe dans la guilde pendant 30 jours : montées de niveau, métiers, dons remerciés et tirages au sort gagnés. À ta connexion, une bulle résume ce que tu as manqué, et un point doré marque les nouveautés depuis ta dernière visite.",
		"|cffffd100Podium|r des 7 derniers jours sur la même page : les membres qui ont gagné le plus de niveaux, ceux dont les dons ont été le plus remerciés, et les plus chanceux aux tirages. Le fil commence avec cette version : rien de ce qui s'est passé avant n'y figure.",
		"|cffffd100Tirage au sort|r : avant d'ouvrir un tirage, tu choisis qui participe (une case par membre connecté, « Tout cocher » ou « Mon groupe »). Seuls les membres choisis reçoivent la bulle et lancent les dés ; tout coché, le tirage reste ouvert à toute la guilde.",
		"|cffffd100Options > Carte et repères|r : les trois curseurs sont bien plus larges, avec leur nom au-dessus.",
		"La « version 5.1.0 » annoncée ce matin était une erreur de numéro : c'était la 3.5.1.",
	},
	["3.5.2"] = {
		"Préparation du fil d'activité et du podium (page Activité), activés en 3.6.0.",
	},
	["3.5.1"] = {
		"|cffffd100Tirage au sort|r : avant d'ouvrir un tirage, tu choisis qui participe. La liste montre les membres connectés qui ont l'addon, avec une case par membre, « Tout cocher » et « Mon groupe » (ton groupe ou ton raid, pratique pour un butin de donjon). Tout coché, le tirage reste ouvert à toute la guilde.",
		"Seuls les membres choisis reçoivent la bulle et peuvent lancer les dés. Les autres peuvent suivre le tirage avec |cffffd100/smb roll|r.",
	},
	["3.5.0"] = {
		"|cffffd100Tirage au sort|r : |cffffd100/smb roll|r suivi d'un objet (Maj + clic) ou d'un mot ouvre un tirage pour toute la guilde. Chacun reçoit une bulle et lance les dés d'un clic : c'est le /roll du jeu, de 1 à 100. Le classement s'affiche en direct, et les égalités en tête sont départagées par un nouveau tour.",
		"|cffffd100/smb roll|r tout seul rouvre la fenêtre du dernier tirage. Les bulles se coupent dans Options > Notifications > Tirages.",
	},
	["3.4.1"] = {
		"Les nouvelles versions de SMB Forever sont maintenant annoncées toutes seules sur le Discord de la guilde, avec leurs nouveautés.",
	},
	["3.4.0"] = {
		"|cffffd100Options > Carte et repères|r : règle toi-même la taille des membres sur la carte du monde et la hauteur des repères du haut et du bas de l'écran. Tes réglages sont gardés d'une mise à jour à l'autre.",
		"|cffffd100Montée de niveau|r : tu vois aussi tes propres chopes quand tu montes de niveau, et la fête est plus grande aux paliers (10, 20, 30…) et au niveau maximum.",
	},
	["3.3.0"] = {
		"|cffffd100Montée de niveau|r : la bulle s'intitule « Nom a up ! », et quatre chopes tombent à l'écran pour fêter ça (sauf si tu as coupé l'emote du cri dans les notifications).",
	},
	["3.2.1"] = {
		"Documentation à jour : l'emote du cri de guilde est décrite comme la chope en bois animée, et les crédits des images sont corrigés.",
	},
	["3.2.0"] = {
		"Les membres qui ont choisi un |cffffd100pseudo|r apparaissent partout sous la forme « Pseudo (Prénom) » : listes, bulles, infobulles, HUD, Jouer ensemble… Le prénom en jeu reste visible pour ne pas confondre deux membres.",
	},
	["3.1.2"] = {
		"On peut de nouveau écrire le nom d'une nouvelle liste de courses ou d'un projet, la quantité d'une commande et le motif d'un appel à l'aide : ces fenêtres passent au style SMB Forever (Entrée valide, Échap ferme).",
	},
	["3.1.1"] = {
		"Le « ! » des ennemis de quête se place après la case du niveau au lieu de la recouvrir.",
	},
	["3.1.0"] = {
		"|cffffd100Jouer ensemble > Donjons|r : chaque donjon avec les quêtes à y faire (les tiennes et celles des membres), qui les a, les rôles qu'on pourrait réunir, « Monter le groupe » et « Créer l'annonce ». Filtres : à ton niveau, où il y a des quêtes, tous.",
		"Nouvelles suggestions : « Les Mortemines : il ne manque qu'un soigneur » pour les donjons à ton niveau, et « Pikkle en est au même point que toi » quand un membre fait la même suite de quêtes (même étape ou presque).",
	},
	["3.0.0"] = {
		"|cffffd100Jouer ensemble|r : nouvelle page, juste sous l'Accueil. Elle te propose ce que tu peux faire maintenant avec la guilde : tes quêtes en commun par zone avec les membres en ligne (« Former le groupe »), les membres dispo proches de ton niveau (« Inviter ») et les groupes de la guilde qui cherchent ton rôle (« Postuler »).",
		"|cffffd100Dispo pour grouper|r : coche-le dans la page, dans le menu rapide du médaillon ou avec /smb dispo ; la guilde te voit dans « Dispo maintenant » jusqu'à ta déconnexion.",
	},
	["2.15.0"] = {
		"|cffffd100Ennemis de quête|r : un « ! » à droite de la barre de nom des ennemis à tuer ou à dépouiller pour une quête : |cffffd100jaune|r pour toi, |cff66b3ffbleu|r pour un membre de ton groupe, |cff59f266vert|r pour les deux. Il disparaît quand l'objectif est terminé. Données de QuestieDB (merci à ses auteurs). /smb objectifs ou Options pour le couper.",
	},
	["2.14.2"] = {
		"|cffffd100Quêtes en commun|r : si tu es déjà groupé avec les membres qui ont la quête, le bouton indique « Déjà groupés » au lieu de « Créer un groupe ». S'il en manque, « Inviter » les ajoute directement à ton groupe. « (groupe) » marque ceux qui y sont déjà.",
	},
	["2.14.1"] = {
		"Les portraits disparaissent des barres de nom pendant le combat (le tien ou celui du membre) et reviennent à la sortie.",
	},
	["2.14.0"] = {
		"|cffffd100Guilde|r : la version de SMB Forever de chaque membre, en vert s'il est à jour, en bleu s'il est en retard, en or s'il est en avance. La dernière version vue reste affichée quand il est hors ligne (sa date est dans l'infobulle). Nouveau tri « Par version », et la recherche trouve une version (« 2.12 »).",
	},
	["2.13.1"] = {
		"Le nombre de membres « en ligne avec l'addon » est juste dès ta connexion : les membres présents se signalent à ton arrivée, et un membre silencieux n'est plus oublié au bout de 10 minutes.",
	},
	["2.13.0"] = {
		"|cffffd100Groupes programmés|r : « Mortemines à 21:00 » ; on s'inscrit à l'avance, rappel 10 min avant, « Inviter tous les inscrits » à l'heure. Ils apparaissent aussi sur l'accueil avec leur heure de départ.",
	},
	["2.12.0"] = {
		"|cffffd100Suivi des commandes|r : nouvel onglet Commandes dans Artisanat. Tes commandes reçues et passées y restent 30 jours, avec leur état. Accepte, refuse, marque « Fait » ou « Reçue », annule : l'autre est prévenu par une bulle.",
		"|cffffd100Encyclopédie|r : bouton « Voir dans Items » sur un objet fabricable, pour voir qui sait le fabriquer et le commander.",
	},
	["2.11.0"] = {
		"Nouvelle page |cffffd100Événements|r dans la fenêtre SMB Forever : les événements de la guilde et tes invitations des 30 prochains jours, groupés par jour, avec ton état d'inscription. Clique sur un événement pour voir sa description et la liste des inscrits, et réponds directement (S'inscrire, Peut-être, Se désinscrire). La bulle d'un nouvel événement ouvre cette page, et l'accueil rappelle le prochain événement.",
	},
	["2.10.0"] = {
		"|cffffd100Carte du monde|r : les membres de la guilde y apparaissent avec leur médaillon, entouré d'un anneau à la couleur de leur classe (un point s'ils n'ont pas de portrait). Le plus récent passe au-dessus quand ils se chevauchent.",
		"|cffffd100Guilde > À suivre|r : les inactifs depuis un mois, les membres sans SMB Forever et ceux qui ne sont pas à jour, avec une étiquette pour chacun. Le bouton |cffffd100Rappeler|r envoie un message privé poli aux membres en ligne pour qu'ils installent ou mettent à jour l'addon (une fois toutes les 10 min).",
	},
	["2.9.0"] = {
		"|cffffd100Dons × Besoins|r : une bulle quand un membre donne un objet de tes besoins ; marque « Dans tes besoins », tri en tête et filtre « Mes besoins » dans les Dons ; « donné par X » et bouton Demander dans tes besoins ; « tu en as N » sur les besoins de la guilde que tu peux donner.",
	},
	["2.8.0"] = {
		"|cffffd100Artisanat > Items|r : un clic sur un objet l'affiche à droite avec |cffffd100les membres de la guilde qui savent le fabriquer|r (en ligne d'abord, avec leur métier et leur niveau) : clic pour chuchoter, « Commander » pour lui demander. Les boutons Ajouter, Besoin et Encyclopédie sont dans ce panneau.",
	},
	["2.7.0"] = {
		"|cffffd100Page Guilde|r : tous les membres, en ligne et hors ligne, avec ce que l'addon sait d'eux (niveau, rang, zone ou dernière connexion, pseudo et personnage principal, rôle, métiers, version de l'addon, distance, note). Recherche, filtres, clic pour chuchoter, clic droit pour inviter.",
		"|cffffd100Ton profil|r : une fenêtre te propose de renseigner ton pseudo, ton personnage principal et ton rôle ; tant qu'il manque quelque chose, un panneau « Profil incomplet » dans le bandeau la rouvre.",
		"|cffffd100Artisanat > Items|r : niveau requis minimum et maximum, et « Fabricable par la guilde » (ce qu'un autre membre sait fabriquer).",
		"Registre : le conseil « ouvre ta fenêtre de métier » ne s'affiche plus que pour les métiers pas encore partagés.",
	},
	["2.6.2"] = {
		"Le programme de mise à jour s'appelle désormais |cffffd100SMB Forever Updater|r.",
	},
	["2.6.1"] = {
		"La bulle « Nouvelle version » indique de mettre à jour avec |cffffd100SMB Forever Updater|r.",
	},
	["2.6.0"] = {
		"|cffffd100Artisanat > Items|r : deux filtres, « Pour ma classe » (armes que tu sais manier, ton type d'armure, capes, bijoux, boucliers et reliques de ta classe) et « Jusqu'à mon niveau ». Ils sont gardés d'une session à l'autre.",
	},
	["2.5.1"] = {
		"Boutons dorés plus lisibles (texte net, sans ombre), croix de fermeture plates et dorées.",
		"L'addon s'appelle |cffffd100SMB Forever|r partout : fenêtres, bulles, messages et liste des addons du jeu.",
	},
	["2.5.0"] = {
		"|cffffd100Accueil|r au même style que les autres pages : portrait du chef et places par rôle dans les groupes ouverts, portrait de qui appelle à l'aide, noms à la couleur de leur classe.",
		"|cffffd100Bulles de notification|r et |cffffd100menus|r (menu rapide du médaillon, personnages…) aux couleurs de la fenêtre SMB Forever.",
		"Cette fenêtre |cffffd100Nouveautés|r a elle aussi fait peau neuve.",
	},
	["2.4.1"] = {
		"Les noms des membres (dons, besoins) sont à la couleur de leur classe, et les portraits montrent l'icône de leur classe, d'après la liste de guilde.",
	},
	["2.4.0"] = {
		"|cffffd100Artisanat|r dans la fenêtre SMB Forever, au nouveau style : Registre (qui sait fabriquer quoi, commandes), Items (catégories et sous-catégories, Besoin, Ajouter à une liste ou un projet) et Projets de guilde (tâches « Je m'en occupe »).",
		"|cffffd100Mes carnets|r dans la fenêtre : tes listes à gauche, la liste de courses à droite (matériaux, recettes, quantités). L'encyclopédie et la mini-liste passent aux nouvelles couleurs ; l'encyclopédie se colle à droite de la fenêtre.",
		"Toutes les fenêtres de SMB Forever sont maintenant réunies dans la fenêtre SMB Forever.",
	},
	["2.3.1"] = {
		"La fenêtre principale s'appelle désormais |cffffd100SMB Forever|r, suivi de la version de l'addon.",
	},
	["2.3.0"] = {
		"|cffffd100Dons|r dans la fenêtre SMB Forever, au nouveau style : Dons (catégories, recherche, Demander puis Merci !), Mes dons (glisser un objet pour le donner), Demandes reçues et Besoins (les tiens et ceux de la guilde, avec « tu sais le fabriquer »).",
		"Son de clic sur tous les boutons de la fenêtre SMB Forever.",
	},
	["2.2.0"] = {
		"|cffffd100Options|r dans la fenêtre SMB Forever, au nouveau style : Affichage (avec un curseur pour la taille de la fenêtre), Moi (pseudo, personnages, position, rôle), Notifications.",
	},
	["2.1.1"] = {
		"Fenêtre SMB Forever plus lisible : textes des boutons, filtres et champs plus grands, fenêtre un peu plus grande. |cffffd100/smb taille 1.2|r pour l'ajuster (de 0.7 à 1.6).",
	},
	["2.1.0"] = {
		"|cffffd100Groupes|r dans la fenêtre SMB Forever, au nouveau style : filtres (Donjons, Raids, Quêtes…) et recherche, portrait du chef, places par rôle, rôle recherché. « Mon groupe » : choix du contenu, places, commentaire et rappel sur un seul écran ; gestion des candidats et groupe public à côté de la composition.",
		"|cffffd100Quêtes en commun|r : leur propre page dans la fenêtre SMB Forever.",
	},
	["2.0.1"] = {
		"|cffffd100Repères à l'écran|r : toujours sur le tour de l'écran (les positions n'ont pas d'altitude) : en haut pour les membres devant toi, sur les côtés à gauche et à droite, en bas pour ceux qui sont derrière.",
	},
	["2.0.0"] = {
		"|cffffd100Nouvelle interface|r : le bouton de la mini-carte devient un médaillon à placer où tu veux (anneau à la couleur de ton rôle, pastille des nouveautés). Clic : la fenêtre SMB Forever et son accueil, qui résume la guilde (membres de ta zone, groupes ouverts, appels à l'aide, demandes de dons, besoins que tu sais fabriquer, projets). Clic droit : menu rapide (rôle, position, groupes, à l'aide).",
		"|cffffd100Repères à l'écran|r : les membres de la guilde sur ta carte apparaissent dans le HUD, avec leur portrait et leur distance, au-dessus de leur tête ou dans leur direction (/smb reperes).",
		"|cffffd100Portraits|r : le portrait de chaque membre (race, classe, sexe) s'affiche à côté de son nom ; les bannières horizontales disparaissent.",
		"Barres de nom : leur taille suit de nouveau le jeu, les noms des autres joueurs ne grossissent plus d'un coup.",
		"Carte : le point des membres est plus visible, et visible aussi hors groupe.",
		"Noms des objets en anglais sur un client anglais ; emote du cri de guilde : une chope en bois animée.",
		"Pseudo, personnages, partage de position et choix des notifications : dans les options (/smb options).",
	},
	["1.6.0"] = {
		"|cffffd100Carnet de craft|r : tes listes de courses. Choisis des objets, SMB Forever calcule tous les composants (sous-recettes comprises) et ce qu'il te manque d'après tes sacs et ta banque. Réduit, il ne laisse à l'écran que la liste des composants, mise à jour en direct.",
		"|cffffd100Encyclopédie|r : d'où vient chaque objet (marchands, butin classé par zone avec les élites, récolte, quêtes), zones et marchands sur la carte du monde, modèle 3D des monstres, formules et recettes, « Utilisé dans ». |cffffd100Alt + clic|r sur n'importe quel objet du jeu pour l'ouvrir.",
		"|cffffd100Items|r (Artisanat) : tous les objets fabricables, rangés comme à l'hôtel des ventes (catégories, sous-catégories, tri par niveau d'objet).",
		"|cffffd100Projets de guilde|r : des listes partagées avec toute la guilde ; chacun coche « Je m'en occupe » sur ce qu'il sait faire, et son nom s'affiche.",
		"|cffffd100Pseudo et personnages|r : un pseudo commun et ton personnage principal, visibles au survol de ton nom (le vrai nom reste partout ailleurs).",
		"|cffffd100À l'aide !|r (/smb sos), |cffffd100Merci !|r et les donateurs du mois, et un récapitulatif à la connexion de ce qui s'est passé pendant ton absence.",
		"Menu de la mini-carte réorganisé (Groupes, Artisanat, Mes carnets, Dons…) ; notifications repliables.",
	},
	["1.5.1"] = {
		"|cffffd100Besoins|r : cherche n'importe quel objet du jeu par son nom (les ingrédients en premier), même sans l'avoir sur toi.",
		"|cffffd100Demandes|r : nouvel onglet avec l'historique de qui t'a demandé un don (gardé 30 jours). On peut aussi demander un don à un joueur hors ligne : la demande lui est transmise dès que possible.",
		"|cffffd100Listes à jour|r : les dons et besoins des absents te sont renvoyés par les membres connectés.",
		"|cffffd100Nouveautés|r : cette fenêtre, à chaque mise à jour (/smb nouveautes pour la revoir).",
		"Échap ferme le menu de la mini-carte ; le Maj-clic sur un objet sert de nouveau à diviser une pile.",
		"Correctifs : icône du bouton de mini-carte quand le rôle est inconnu, compatibilité avec les addons de mini-carte.",
	},
	["1.5.0"] = {
		"|cffffd100Artisanat et dons|r : une seule fenêtre avec le Registre, les Dons (un hôtel des ventes gratuit), Mes dons, les Demandes et les Besoins.",
		"|cffffd100Besoins|r : liste les objets que tu cherches, visibles par la guilde même hors ligne ; option « sans limite ».",
		"|cffffd100Infobulles|r : les objets indiquent quels membres de la guilde en ont besoin.",
		"|cffffd100Recettes spéciales|r : filtre du registre pour ne voir que les recettes apprises avec un plan.",
		"|cffffd100Groupes et quêtes|r côte à côte ; « Rendre public » inscrit ton groupe dans la recherche du jeu ; rappel facultatif toutes les 5 min.",
		"|cffffd100Commandes|r : un message privé part automatiquement vers l'artisan.",
		"|cffffd100Mini-carte|r : halo doré = des groupes sont ouverts, anneau vert = tu es en attente. Sur la carte, les membres sont de petits points de couleur.",
	},
	["1.4.0"] = {
		"|cffffd100Recherche de groupe|r : chaque place a son cadre, un repère sur la carte montre l'entrée des donjons et raids (dont les 9 donjons de Forever), et seuls les contenus de ton niveau s'affichent (« Voir tous les niveaux » pour tout voir).",
		"|cffffd100Quêtes en commun|r : style parchemin, niveau des quêtes et bouton « Créer un groupe » ; les membres qui ont la quête sont prévenus.",
		"|cffffd100Métiers|r : style des métiers du jeu et onglet « Dons de plans » ; ceux qui ont le métier au bon niveau sont prévenus en premier.",
		"|cffffd100Événements|r : passent par le calendrier du jeu, avec une notification à chaque nouvel événement de guilde.",
		"Les notifications s'affichent toujours au-dessus des fenêtres ouvertes.",
	},
	["1.3.0"] = {
		"|cffffd100Bouton de mini-carte|r : choix du rôle, accès à toutes les fenêtres, partage de position, bannières et notifications.",
		"|cffffd100Recherche de groupe|r : places Tank / Heal / DPS, groupes perso jusqu'à 40 joueurs (passage en raid automatique).",
		"|cffffd100Carte de la guilde|r : les membres sur la carte du monde.",
		"|cffffd100Registre des métiers|r et |cffffd100commandes d'artisanat|r : qui sait fabriquer quoi, et commande en un clic.",
		"|cffffd100Quêtes en commun|r, |cffffd100annonces|r (montées de niveau avec sonnette) et |cffffd100vérification de version|r.",
		"Bannières allégées en groupe, lueur dorée sur ta cible, nom + guilde pour les autres joueurs, notifications en bulles au lieu du chat.",
	},
}

-- Apparence : kit ns.UI (GuildUp_Style.lua), comme la fenêtre SMB Forever. Cadre plat sombre à bordure
-- dorée ; bandeau (emblème, titre, sous-titre, fermeture) par lequel on la déplace ; liste défilante
-- (molette) d'un bloc par version, la version montrée mise en avant dans une carte ; bouton « Super ! ».
local MEDIA = "Interface\\AddOns\\" .. NOM_ADDON .. "\\media\\"
local LARGEUR, HAUTEUR, HAUTEUR_TETE = 500, 470, 58
local LARGEUR_BLOC = LARGEUR - 38             -- liste (marges 16 et 10), place de la barre de défilement
local LARGEUR_NOTE = LARGEUR_BLOC - 26 - 12   -- après la puce, marge droite du bloc

local fenNotes

-- Bloc d'une version (réutilisé d'un affichage à l'autre) : titre, marque « ta version », puces
local function Bloc(f, n)
	if f.blocs[n] then return f.blocs[n] end
	local UI, C = ns.UI, ns.UI.C
	local b = UI.Cadre(f.liste.contenu, { 0, 0, 0, 0 })
	b:SetWidth(LARGEUR_BLOC)
	b.titre = UI.Texte(b, "GameFontNormalLarge", C.ors)
	b.titre:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -10)
	b.marque = UI.Texte(b, "GameFontHighlightSmall", C.vert)
	b.marque:SetPoint("LEFT", b.titre, "RIGHT", 10, 0)
	b.puces = {}
	f.blocs[n] = b
	return b
end

-- Une note : puce dorée et texte à la ligne, aligné après la puce
local function Puce(b, i)
	if b.puces[i] then return b.puces[i] end
	local UI, C = ns.UI, ns.UI.C
	local p = {}
	p.point = UI.Texte(b, "GameFontHighlight", C.orFonce)
	p.point:SetText("•")
	p.texte = UI.Texte(b, "GameFontHighlight", C.texte)
	p.texte:SetWordWrap(true)
	p.texte:SetWidth(LARGEUR_NOTE)
	p.texte:SetSpacing(2)
	b.puces[i] = p
	return p
end

local function CreerFenetre()
	local UI = ns.UI
	local C = UI.C
	local f = CreateFrame("Frame", "GuildUpNouveautes", UIParent, "BackdropTemplate")
	UI.Habiller(f, C.fond, C.bordFort)
	f:SetSize(LARGEUR, HAUTEUR)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	f:SetFrameStrata("DIALOG") -- au-dessus de la fenêtre SMB Forever (HIGH)
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:Hide()
	tinsert(UISpecialFrames, "GuildUpNouveautes") -- Échap ferme

	-- bandeau : emblème, titre, sous-titre, fermeture ; on le glisse pour déplacer
	local tete = UI.Cadre(f, C.bandeau)
	tete:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	tete:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
	tete:SetHeight(HAUTEUR_TETE)
	tete:EnableMouse(true)
	tete:RegisterForDrag("LeftButton")
	tete:SetScript("OnDragStart", function() f:StartMoving() end)
	tete:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
	local filet = UI.Filet(tete)
	filet:SetPoint("BOTTOMLEFT", tete, "BOTTOMLEFT", 0, 0)
	filet:SetPoint("BOTTOMRIGHT", tete, "BOTTOMRIGHT", 0, 0)
	local embleme = tete:CreateTexture(nil, "ARTWORK")
	embleme:SetTexture(MEDIA .. "gu_emote")
	embleme:SetSize(36, 36)
	embleme:SetPoint("LEFT", tete, "LEFT", 12, 0)
	f.titre = UI.Texte(tete, "GameFontNormalLarge", C.ors)
	f.titre:SetPoint("TOPLEFT", embleme, "TOPRIGHT", 10, -2)
	f.sousTitre = UI.Texte(tete, "GameFontHighlightSmall", C.gris)
	f.sousTitre:SetPoint("TOPLEFT", f.titre, "BOTTOMLEFT", 0, -3)
	f.sousTitre:SetText("Ce qui a changé, de la plus récente à la plus ancienne")
	-- croix plate du kit, comme la fenêtre SMB Forever
	local fermer = UI.Fermer(tete, function() f:Hide() end, 26)
	fermer:SetPoint("RIGHT", tete, "RIGHT", -10, 0)
	f.CloseButton = fermer -- (pas de son de clic : la fenêtre joue le sien en se fermant)

	-- notes de toutes les versions, la plus récente en haut (molette)
	f.liste = UI.Liste(f)
	f.liste:SetPoint("TOPLEFT", tete, "BOTTOMLEFT", 15, -12)
	f.liste:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 54)
	f.blocs = {}

	-- pied : filet et bouton or
	local filetBas = UI.Filet(f)
	filetBas:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 46)
	filetBas:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 46)
	f.ok = UI.Bouton(f, "Super !", "or", 120, 26)
	f.ok:SetPoint("BOTTOM", f, "BOTTOM", 0, 10)
	f.ok:SetScript("OnClick", function() f:Hide() end)
	f.ok.sonGuildUpSMB = true -- le kit joue déjà le son de clic (pas de second son par AvecSons)
	if ns.AvecSons then ns.AvecSons(f, "fenetre") end
	return f
end

local function MontrerNouveautes(version)
	version = version or MA_VERSION
	if not NOTES[version] then version = ORDRE[1] end
	if not ns.UI then return end -- (GuildUp_Style.lua absent)
	if not fenNotes then fenNotes = CreerFenetre() end
	local f = fenNotes
	local C = ns.UI.C
	f.titre:SetText(("Nouveautés · %s %s"):format(NOM_PUBLIC, version))
	local y, n = 0, 0
	for _, v in ipairs(ORDRE) do
		if Comparer(v, version) <= 0 and NOTES[v] then
			n = n + 1
			local b = Bloc(f, n)
			-- la version montrée dans une carte bordée d'or, les anciennes plus discrètes
			local enAvant = (v == version)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", f.liste.contenu, "TOPLEFT", 0, -y)
			if b.SetBackdropColor then
				if enAvant then
					b:SetBackdropColor(unpack(C.carte))
					b:SetBackdropBorderColor(unpack(C.bordMoyen))
				else
					b:SetBackdropColor(0, 0, 0, 0)
					b:SetBackdropBorderColor(0, 0, 0, 0)
				end
			end
			b.titre:SetFontObject(enAvant and "GameFontNormalLarge" or "GameFontNormal")
			b.titre:SetTextColor(unpack(enAvant and C.ors or C.orFonce))
			b.titre:SetText("Version " .. v)
			b.marque:SetText(v == MA_VERSION and "ta version" or "")
			local h = 10 + b.titre:GetStringHeight() + 8
			for i, note in ipairs(NOTES[v]) do
				local p = Puce(b, i)
				p.point:ClearAllPoints()
				p.point:SetPoint("TOPLEFT", b, "TOPLEFT", 12, -h)
				p.texte:ClearAllPoints()
				p.texte:SetPoint("TOPLEFT", b, "TOPLEFT", 26, -h)
				p.texte:SetText(note) -- (les codes couleur |cff…|r des notes sont gardés)
				p.texte:SetAlpha(enAvant and 1 or 0.8)
				p.point:Show()
				p.texte:Show()
				h = h + p.texte:GetStringHeight() + 6
			end
			for i = #NOTES[v] + 1, #b.puces do b.puces[i].point:Hide(); b.puces[i].texte:Hide() end
			h = h + 6
			b:SetHeight(h)
			b:Show()
			y = y + h + 8
		end
	end
	for i = n + 1, #f.blocs do f.blocs[i]:Hide() end
	f.liste:Hauteur(y)
	f.liste:Haut()
	-- même taille que la fenêtre SMB Forever (/smb taille)
	if ns.EchelleInterface then f:SetScale(ns.EchelleInterface() or 1) end
	f:Show()
	f:Raise()
end
ns.MontrerNouveautes = MontrerNouveautes

-- Première connexion avec une nouvelle version : la fenêtre s'ouvre une fois
local function VerifierNouveautes()
	local db = ns.DB and ns.DB()
	if not db then return end
	if db.versionVue ~= MA_VERSION then
		local avant = db.versionVue
		db.versionVue = MA_VERSION
		-- (réglage « Ouvrir Nouveautés après une mise à jour » de la page Options)
		if db.nouveautesAuto ~= false and NOTES[MA_VERSION] and (not avant or Comparer(avant, MA_VERSION) < 0) then MontrerNouveautes(MA_VERSION) end
	end
end

-- Pour /smb diag
ns.DiagVersion = function(L)
	local n, plusAncienne, plusRecente = 0, 0, 0
	for _, e in pairs(versions) do
		n = n + 1
		local c = Comparer(e.v, MA_VERSION)
		if c < 0 then plusAncienne = plusAncienne + 1 elseif c > 0 then plusRecente = plusRecente + 1 end
	end
	L(("version : %s ; %d membre(s) avec SMB Forever vus (%d plus ancienne(s), %d plus récente(s))"):format(
		MA_VERSION, n, plusAncienne, plusRecente))
end

ns.Ecouter(PREFIXE, Recevoir)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local premiere = true
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
	if premiere then
		premiere = false
		C_Timer.After(12, Annoncer)
		C_Timer.After(6, VerifierNouveautes)
	end
end)
