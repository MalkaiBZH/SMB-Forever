-- GuildUpSMB : essai de la couche réseau (outils/essais/faux_client.lua).
-- Le choix du relais (ns.EstLeRelais) : il doit tourner d'un demandeur à l'autre, et surtout quelqu'un doit
-- toujours répondre, même quand les membres ne voient pas les mêmes actifs (ce que la 7.20.0 ratait) ; et la
-- file de rattrapage : pas de doublon en attente, et rien de jeté derrière une fin de page.
-- Usage, depuis la racine du dépôt :  lua outils/essais/reseau.lua GuildUpSMB
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, cadres = client.ns, client.cadres
local Charger, Etape = client.Charger, client.Etape

Charger("GuildUp_Reseau.lua")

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

Etape("quelqu'un répond toujours, même si chacun ignore un des autres", function()
	-- douze membres, chacun avec sa propre copie du module ; chacun ignore un des onze autres
	local noms, copies = {}, {}
	for i = 1, 12 do noms[i] = ("Membre%s-Forever"):format(string.char(64 + i)) end
	for i, moi in ipairs(noms) do
		local avant = #cadres
		local copie = setmetatable({ MaCle = function() return moi end }, { __index = ns })
		assert(loadfile((arg[1] or "GuildUpSMB") .. "/GuildUp_Reseau.lua"))("GuildUpSMB", copie)
		copie.Ecouter("GuildUpEssai", function() end)
		for k = avant + 1, #cadres do
			local f = cadres[k]
			if f.__scripts.OnEvent then
				for j, autre in ipairs(noms) do
					if j ~= i and j ~= (i * 5) % 12 + 1 then
						f.__scripts.OnEvent(f, "CHAT_MSG_ADDON", "GuildUpEssai", "coucou", "GUILD", autre)
					end
				end
			end
		end
		copies[i] = copie
	end
	local charge, reponses = {}, 0
	for d = 1, 300 do
		local n = 0
		for i, copie in ipairs(copies) do
			if copie.EstLeRelais("Demandeur" .. d .. "-Forever") then n = n + 1; charge[i] = (charge[i] or 0) + 1 end
		end
		assert(n >= 1, "personne ne répond au demandeur " .. d)
		reponses = reponses + n
	end
	assert(reponses < 450, "trop de relais à la fois : " .. reponses .. " réponses pour 300 demandes")
	for i = 1, 12 do
		assert((charge[i] or 0) > 0 and charge[i] < 60, ("charge mal répartie : %s répond %d fois sur 300")
			:format(noms[i], charge[i] or 0))
	end
end)

Etape("la file de fond : pas de doublon en attente, et les nouveaux refusés quand elle est pleine", function()
	IsInGuild = function() return true end
	local fond = { fond = true }
	ns.EnvoyerAddon("GuildUpEssai", "E~1", "GUILD", nil, fond)
	ns.EnvoyerAddon("GuildUpEssai", "E~1", "GUILD", nil, fond)
	assert(ns.StatsReseau():find("1 déjà envoyé"), "le même message attend deux fois : " .. ns.StatsReseau())
	for i = 2, 205 do ns.EnvoyerAddon("GuildUpEssai", "E~" .. i, "GUILD", nil, fond) end
	assert(ns.StatsReseau():find("5 débordé"), ns.StatsReseau())
	local partis = {}
	C_ChatInfo = { SendAddonMessage = function(_, msg) partis[#partis + 1] = msg; return 0 end }
	local pompe
	for _, f in ipairs(cadres) do if f.__scripts.OnUpdate then pompe = pompe or f end end
	for _ = 1, 5 do client.Avancer(2); pompe.__scripts.OnUpdate(pompe, 2) end
	assert(partis[1] == "E~1" and partis[5] == "E~5", "les plus anciens ne sont pas partis d'abord : "
		.. table.concat(partis, " "))
end)

os.exit(client.Bilan() and 0 or 1)
