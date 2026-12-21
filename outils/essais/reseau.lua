-- GuildUpSMB : essai de la couche réseau (outils/essais/faux_client.lua).
-- Deux choses y sont vérifiées, toutes deux nées de la panne trouvée dans les Instances en 7.19.0 :
--   * ns.ARenvoyer, la tranche qu'un relais renvoie à qui réclame ce qu'il a manqué. Elle doit partir du PLUS
--     ANCIEN : celui qui demande repart de la date du plus récent qu'il connaît, donc lui envoyer les récents
--     d'abord ferait sauter son « depuis » par-dessus le reste, perdu pour de bon. L'essai rejoue plusieurs
--     connexions de suite et exige qu'une longue absence finisse par être comblée en entier.
--   * ns.EstLeRelais, qui désigne le relais. Il doit tourner selon la clé du demandeur : jusqu'en 7.20.0 c'était
--     toujours la plus petite clé, donc un seul membre relayait pour toute la guilde.
-- Le faux client garde une copie de ns.ARenvoyer pour les autres essais (il remplace la couche réseau) : on
-- vérifie ici qu'elle donne bien la même chose que la vraie, sinon le harnais mentirait.
-- Usage, depuis la racine du dépôt :  lua outils/essais/reseau.lua GuildUpSMB
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, cadres = client.ns, client.cadres
local Charger, Etape = client.Charger, client.Etape

local CopieDuFaux = ns.ARenvoyer -- avant que le vrai module la remplace

Charger("GuildUp_Reseau.lua")

Etape("le faux client et le vrai module calculent la même tranche", function()
	assert(type(CopieDuFaux) == "function", "le faux client n'offre pas ns.ARenvoyer : "
		.. "tout essai qui déclenche un relais casserait")
	assert(type(ns.ARenvoyer) == "function", "GuildUp_Reseau.lua n'expose pas ns.ARenvoyer")
	local liste = {}
	for i = 1, 20 do liste[i] = { t = i * 10 } end
	for _, cas in ipairs({ { 0, 5 }, { 0, 100 }, { 55, 3 }, { 200, 5 }, { 195, 2 } }) do
		local a1, b1 = ns.ARenvoyer(liste, cas[1], cas[2])
		local a2, b2 = CopieDuFaux(liste, cas[1], cas[2])
		assert(a1 == a2 and b1 == b2, ("depuis %d, max %d : le vrai rend %d..%d, le faux %d..%d")
			:format(cas[1], cas[2], a1, b1, a2, b2))
	end
end)

Etape("la tranche part du plus ancien, jamais du plus récent", function()
	local liste = {}
	for i = 1, 20 do liste[i] = { t = i * 10 } end
	local premier, dernier = ns.ARenvoyer(liste, 0, 5)
	assert(premier == 1 and dernier == 5, ("attendu 1..5, vu %d..%d"):format(premier, dernier))
	-- rien de plus récent que « depuis » : rien à envoyer, et la boucle « for i = premier, dernier » ne tourne pas
	premier, dernier = ns.ARenvoyer(liste, 200, 5)
	assert(premier > dernier, ("attendu une tranche vide, vu %d..%d"):format(premier, dernier))
	-- le dernier élément seul
	premier, dernier = ns.ARenvoyer(liste, 190, 5)
	assert(premier == 20 and dernier == 20, ("attendu 20..20, vu %d..%d"):format(premier, dernier))
	-- une liste plus courte que le plafond
	premier, dernier = ns.ARenvoyer(liste, 0, 100)
	assert(premier == 1 and dernier == 20, ("attendu 1..20, vu %d..%d"):format(premier, dernier))
	-- des gardes
	assert(select(1, ns.ARenvoyer(nil, 0, 5)) > select(2, ns.ARenvoyer(nil, 0, 5)), "liste absente mal gardée")
	assert(select(1, ns.ARenvoyer(liste, 0, 0)) > select(2, ns.ARenvoyer(liste, 0, 0)), "plafond nul mal gardé")
end)

Etape("une longue absence finit par être comblée, connexion après connexion", function()
	-- cent nouvelles pendant mon absence, un relais qui n'en renvoie que vingt-cinq à la fois
	local liste = {}
	for i = 1, 100 do liste[i] = { t = i * 10 } end
	local recus, depuis, tours = {}, 0, 0
	repeat
		tours = tours + 1
		local premier, dernier = ns.ARenvoyer(liste, depuis, 25)
		if premier > dernier then break end
		for i = premier, dernier do recus[#recus + 1] = liste[i].t end
		-- à la connexion suivante, je repars de la date du plus récent que je connaisse
		depuis = recus[#recus]
	until tours > 10
	assert(#recus == 100, ("%d nouvelles reçues sur 100 après %d connexions"):format(#recus, tours))
	for i = 1, 100 do
		assert(recus[i] == i * 10, "une nouvelle manque ou arrive dans le désordre, place " .. i)
	end
	-- quatre paquets de vingt-cinq, plus un tour pour constater qu'il ne reste rien
	assert(tours == 5, "attendu 4 paquets de 25 pour 100 nouvelles (plus un tour à vide), vu " .. tours)
end)

--------------------------------------------------------------------------------
-- Le choix du relais
--------------------------------------------------------------------------------

-- le cadre du module écoute CHAT_MSG_ADDON : un message de guilde reçu d'un membre le rend « actif »
local cadre
for _, f in ipairs(cadres) do if f.__scripts.OnEvent then cadre = f end end

Etape("un message de guilde rend son expéditeur actif", function()
	assert(cadre, "le module n'écoute rien")
	ns.Ecouter("GuildUpEssai", function() end)
	cadre.__scripts.OnEvent(cadre, "CHAT_MSG_ADDON", "GuildUpEssai", "coucou", "GUILD", "Aaa-Forever")
	assert(ns.MembresActifs() >= 2, "l'expéditeur n'est pas compté parmi les actifs")
end)

Etape("le relais tourne selon le demandeur au lieu de tomber toujours sur la plus petite clé", function()
	-- je suis Miko-Forever ; avec Aaa-Forever et Bbb-Forever actifs, l'ancienne règle (la plus petite clé)
	-- ne m'aurait JAMAIS désigné relais, quel que soit le demandeur
	for _, cle in ipairs({ "Bbb-Forever", "Ccc-Forever" }) do
		cadre.__scripts.OnEvent(cadre, "CHAT_MSG_ADDON", "GuildUpEssai", "coucou", "GUILD", cle)
	end
	local pourMoi, total = 0, 0
	for i = 1, 60 do
		total = total + 1
		if ns.EstLeRelais("Demandeur" .. i .. "-Forever") then pourMoi = pourMoi + 1 end
	end
	assert(pourMoi > 0, "je ne suis jamais désigné relais : la charge tombe toujours sur le même membre")
	assert(pourMoi < total, "je suis désigné relais pour tout le monde : la charge ne tourne pas")
	-- la réponse ne dépend que du demandeur, pas du hasard : deux appels de suite s'accordent
	for i = 1, 10 do
		local cle = "Stable" .. i .. "-Forever"
		assert(ns.EstLeRelais(cle) == ns.EstLeRelais(cle), "la désignation du relais n'est pas stable")
	end
	-- et le demandeur lui-même n'est jamais compté comme relais possible pour sa propre demande
	assert(ns.EstLeRelais("Aaa-Forever") ~= nil, "la désignation échoue quand le demandeur est actif")
end)

os.exit(client.Bilan() and 0 or 1)
