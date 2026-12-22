-- GuildUpSMB : essai des demandes dans le faux client (outils/essais/faux_client.lua).
-- Vise la panne vue en jeu : une demande retirée réapparaissait. Deux chemins la ressuscitaient, et les deux
-- sont couverts ici — un vieux message qui la rouvre, et surtout un membre absent au moment du retrait qui
-- revient, la voit encore ouverte et la prend avec une date du jour. On vérifie aussi que le relais renvoie
-- désormais les demandes finies (sans quoi celui qui revient n'apprend jamais le retrait), que la trace d'une
-- demande retirée vit aussi longtemps qu'une demande en cours, et que les transitions légitimes passent encore.
--
-- Attention en lisant : dans un message « D », le champ auteur est celui de la demande et ne change jamais ;
-- c'est l'expéditeur du message qui change. Les confondre fabrique une autre demande, et l'essai passe pour
-- rien. Les messages venus de mon propre personnage sont ignorés par Recevoir, à raison : l'essai fait donc
-- prendre et honorer par un autre membre.
-- Usage, depuis la racine du dépôt :  lua outils/essais/demandes.lua GuildUpSMB
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, db, cadres, envoyes = client.ns, client.db, client.cadres, client.envoyes
local Charger, Etape = client.Charger, client.Etape

local GUILDE = GetGuildInfo()
local AUTEUR = "Ronan-Forever"   -- l'auteur de toutes les demandes de l'essai
local PRENEUR = "Autre-Forever"  -- celui qui s'en occupe
local ABSENT = "Vieux-Forever"   -- absent au moment du retrait, il revient avec une vieille copie
local ETOFFE = 2589

Charger("GuildUp_Style.lua")

-- des demandes déjà rangées avant la connexion : c'est l'oubli (Purger) qui est en jeu au premier essai
local maintenant = ns.Maintenant()
db.demandes = { [GUILDE] = {} }
local rangees = db.demandes[GUILDE]
local function Ranger(id, etat, jours)
	rangees[AUTEUR .. ":" .. id] = { id = id, auteur = AUTEUR, genre = "R", objet = ETOFFE, qte = 5,
		etat = etat, maj = maintenant - jours * 86400 }
end
Ranger("vieuxX", "X", 40)
Ranger("recentX", "X", 10)
Ranger("vieuxO", "O", 40)

Charger("GuildUp_Demandes.lua")

local ev
for _, f in ipairs(cadres) do if f.__scripts.OnEvent then ev = f end end
local ecouteur = client.Ecouteur()
local CreerPage = client.CreerPage()

ev.__scripts.OnEvent(ev, "PLAYER_ENTERING_WORLD") -- c'est là que l'oubli passe, et que « Q » part

Etape("la trace d'une demande retirée vit aussi longtemps qu'une demande en cours", function()
	assert(rangees[AUTEUR .. ":vieuxO"] == nil, "une demande en cours de 40 jours traîne encore")
	assert(rangees[AUTEUR .. ":vieuxX"] == nil, "une demande retirée de 40 jours traîne encore")
	assert(rangees[AUTEUR .. ":recentX"], "la trace d'un retrait de 10 jours a été oubliée : "
		.. "elle doit vivre aussi longtemps que la copie qu'elle éteint")
end)

-- un message « D » tel qu'il arrive sur le canal de guilde, envoyé par « de »
local function Recevoir(id, maj, etat, preneur, de)
	local msg = ("D~%s~%d~%s~R~%s~%d~%s~%s"):format(id, maj, AUTEUR, ns.Base36(ETOFFE), 5, preneur or "", etat)
	ecouteur("GuildUpDem", msg, "GUILD", de)
end
local function Demande(id) return rangees[AUTEUR .. ":" .. id] end
local function Etat(id)
	local d = Demande(id)
	return d and d.etat
end

Etape("une demande publiée puis retirée par son auteur finit retirée", function()
	Recevoir("a1", maintenant - 1000, "O", nil, AUTEUR)
	assert(Etat("a1") == "O", "la demande n'est pas arrivée")
	Recevoir("a1", maintenant - 500, "X", nil, AUTEUR)
	assert(Etat("a1") == "X", "le retrait n'a pas été pris")
end)

Etape("un membre absent au retrait ne la ressuscite pas en la prenant", function()
	-- le cœur de la panne : la date de sa prise est plus récente que celle du retrait
	Recevoir("a1", maintenant - 10, "P", ABSENT, ABSENT)
	assert(Etat("a1") == "X", "la demande retirée est revenue, prise par un absent")
	assert(Demande("a1").preneur == nil, "un preneur s'est accroché à une demande retirée")
	-- ni en la rouvrant, avec une date du jour comme avec une vieille date
	Recevoir("a1", maintenant - 5, "O", nil, ABSENT)
	assert(Etat("a1") == "X", "la demande retirée est revenue, rouverte par un absent")
	Recevoir("a1", maintenant - 2000, "O", nil, ABSENT)
	assert(Etat("a1") == "X", "un vieux message a rouvert la demande retirée")
end)

Etape("une demande honorée ne repart pas en arrière", function()
	Recevoir("a2", maintenant - 900, "O", nil, AUTEUR)
	Recevoir("a2", maintenant - 800, "P", PRENEUR, PRENEUR)
	assert(Etat("a2") == "P", "la prise n'est pas passée")
	Recevoir("a2", maintenant - 700, "H", PRENEUR, PRENEUR)
	assert(Etat("a2") == "H", "la demande n'est pas honorée")
	Recevoir("a2", maintenant - 10, "P", ABSENT, ABSENT)
	assert(Etat("a2") == "H", "une demande honorée a été reprise")
	Recevoir("a2", maintenant - 5, "O", nil, ABSENT)
	assert(Etat("a2") == "H", "une demande honorée a été rouverte")
end)

Etape("l'auteur peut encore retirer une demande honorée, jamais l'inverse", function()
	Recevoir("a2", maintenant - 4, "X", nil, AUTEUR)
	assert(Etat("a2") == "X", "l'auteur n'a pas pu retirer une demande honorée")
	Recevoir("a2", maintenant - 3, "H", PRENEUR, PRENEUR)
	assert(Etat("a2") == "X", "une demande retirée est repassée à honorée")
end)

Etape("les changements légitimes passent toujours", function()
	Recevoir("a3", maintenant - 600, "O", nil, AUTEUR)
	assert(Etat("a3") == "O", "demande non reçue")
	Recevoir("a3", maintenant - 500, "P", PRENEUR, PRENEUR)
	assert(Etat("a3") == "P", "une prise légitime a été refusée")
	assert(Demande("a3").preneur == PRENEUR, "le preneur n'a pas été gardé")
	Recevoir("a3", maintenant - 400, "O", nil, PRENEUR)
	assert(Etat("a3") == "O", "une libération légitime a été refusée")
	Recevoir("a3", maintenant - 300, "P", PRENEUR, PRENEUR)
	Recevoir("a3", maintenant - 200, "H", PRENEUR, PRENEUR)
	assert(Etat("a3") == "H", "une demande honorée légitimement a été refusée")
	-- un message plus vieux ne défait pas un changement plus récent
	Recevoir("a3", maintenant - 250, "P", PRENEUR, PRENEUR)
	assert(Etat("a3") == "H" and Demande("a3").maj == maintenant - 200,
		"un vieux message a défait un changement récent")
end)

Etape("le relais renvoie aussi les demandes finies, pour celui qui revient", function()
	local avant = #envoyes
	ecouteur("GuildUpDem", "Q", "GUILD", ABSENT)
	local vus = {}
	for i = avant + 1, #envoyes do
		local id, etat = envoyes[i]:match("^D~(%w+)~%d+~[^~]+~%a~%w+~%d+~[^~]*~(%a)$")
		if id then vus[id .. etat] = true end
		assert(#envoyes[i] <= 255, "message de relais trop long : " .. #envoyes[i])
	end
	assert(vus["a3H"], "une demande honorée n'est pas relayée : celui qui revient la croira encore ouverte")
	assert(vus["a1X"], "une demande retirée n'est pas relayée : c'est ce qui la faisait réapparaître")
	assert(vus["recentXX"], "la trace gardée d'un ancien retrait n'est pas relayée")
end)

-- ce que l'essai a fait partir depuis « avant » : nombre de messages de chaque genre, et le dernier « S »
local function Partis(avant)
	local n, s = { D = 0, G = 0, S = 0 }, nil
	for i = avant + 1, #envoyes do
		assert(#envoyes[i] <= 255, "message trop long : " .. #envoyes[i])
		local genre = envoyes[i]:sub(1, 1)
		n[genre] = (n[genre] or 0) + 1
		if genre == "S" then s = envoyes[i] end
	end
	return n, s
end
local empreinte -- celle de mes demandes, telle que le relais l'annonce

Etape("à la connexion, rien ne repart quand tout le monde a déjà la même chose", function()
	local avant = #envoyes
	ecouteur("GuildUpDem", "Q~" .. ("0,"):rep(15) .. "0", "GUILD", ABSENT)
	local n, s = Partis(avant)
	assert(n.D == 0 and n.G >= 1 and n.S == 1, ("vide : %d D, %d G, %d S"):format(n.D, n.G, n.S))
	empreinte = s:match("^S~Vieux%-Forever~(.+)$")
	avant = #envoyes
	ecouteur("GuildUpDem", "Q~" .. empreinte, "GUILD", ABSENT)
	n = Partis(avant)
	assert(n.D == 0 and n.G == 0 and n.S == 1, ("même empreinte : %d D, %d G"):format(n.D, n.G))
end)

Etape("cent demandes de plus : seules les différentes partent, groupées", function()
	for i = 1, 100 do Recevoir("m" .. i, maintenant - 5000 - i, "O", nil, AUTEUR) end
	local avant = #envoyes
	ecouteur("GuildUpDem", "Q~" .. empreinte, "GUILD", ABSENT)
	local n, s = Partis(avant)
	print("      " .. n.G .. " messages pour 100 demandes")
	assert(n.G > 20 and n.G < 50, "messages groupés : " .. n.G)
	-- il lui en manque une seule : un paquet sur seize
	local complete = s:match("~(%w+,.+)$")
	rangees[AUTEUR .. ":m7"] = nil
	avant = #envoyes
	ecouteur("GuildUpDem", "Q~" .. complete, "GUILD", ABSENT)
	n = Partis(avant)
	assert(n.G >= 1 and n.G <= 6, "une demande de différence renvoie " .. n.G .. " messages")
	-- et une demande groupée est bien apprise
	ecouteur("GuildUpDem", ("G~m7~%d~%s~R~%s~5~~O;m8~%d~%s~R~%s~5~~X"):format(maintenant - 5007, AUTEUR, ns.Base36(ETOFFE),
		maintenant - 100, AUTEUR, ns.Base36(ETOFFE)), "GUILD", PRENEUR)
	assert(Etat("m7") == "O" and Etat("m8") == "X", "le message groupé n'est pas lu")
end)

Etape("le relais n'a pas tout : le demandeur complète, même la demande d'un autre", function()
	local avant = #envoyes
	ecouteur("GuildUpDem", "S~Miko-Forever~" .. empreinte, "GUILD", PRENEUR)
	assert(Partis(avant).D >= 100, "je n'envoie pas ce qui lui manque")
	avant = #envoyes
	ecouteur("GuildUpDem", "S~Quelquun-Forever~" .. empreinte, "GUILD", PRENEUR)
	assert(#envoyes == avant, "je réponds à la place d'un autre")
	for i = 1, 100 do rangees[AUTEUR .. ":m" .. i] = nil end
end)

-- mes sacs, pilotés par l'essai : { [objet] = nombre } ; et ma banque, lue quand elle est ouverte
local mesSacs, maBanque = {}, {}
local function Cases(sac) return sac == 0 and mesSacs or sac == -1 and maBanque or {} end
C_Container = {
	GetContainerNumSlots = function(sac) local n = 0 for _ in pairs(Cases(sac)) do n = n + 1 end return n end,
	GetContainerItemInfo = function(sac, c)
		local l = {}
		for o, n in pairs(Cases(sac)) do l[#l + 1] = { itemID = o, stackCount = n, isBound = false } end
		return l[c]
	end,
}
local bulles = client.bulles
local function Sacs(objet, n)
	mesSacs[objet] = n
	for i = #bulles, 1, -1 do bulles[i] = nil end
	ev.__scripts.OnEvent(ev, "BAG_UPDATE_DELAYED")
	return bulles[1]
end

Etape("un objet demandé arrive dans mes sacs : une bulle, puis une autre quand j'ai tout", function()
	assert(not Sacs(ETOFFE, nil), "une bulle pour rien")
	Recevoir("b1", maintenant - 100, "O", nil, AUTEUR)
	local b = Sacs(ETOFFE, 2)
	assert(b and b.titre == "Quelqu'un en a besoin" and b.texte:find("Ronan") and b.texte:find("tu en as 2"), "pas de bulle à l'arrivée")
	assert(not Sacs(ETOFFE, 3), "la même bulle à chaque objet ramassé")
	b = Sacs(ETOFFE, 5)
	assert(b and b.texte:find("tu as tout"), "pas de bulle quand la quantité y est")
	assert(not Sacs(ETOFFE, 9), "une bulle de trop")
end)

Etape("médaillon : compté une fois, recompté seulement quand quelque chose change", function()
	local lectures, vrai = 0, ns.JeSaisFabriquer
	ns.JeSaisFabriquer = function() lectures = lectures + 1; return true end
	Recevoir("c1", maintenant - 95, "O", nil, AUTEUR)
	Recevoir("b1", maintenant - 94, "X", nil, AUTEUR)
	lectures = 0
	local n = ns.NombreDemandesAider()
	Sacs(ETOFFE, nil)
	n = ns.NombreDemandesAider()
	local apres = lectures
	assert(n >= 1 and apres > 0, "rien de compté")
	for _ = 1, 50 do assert(ns.NombreDemandesAider() == n) end
	assert(lectures == apres, "recompté sans raison : " .. lectures - apres)
	Recevoir("c1", maintenant - 90, "X", nil, AUTEUR)
	assert(ns.NombreDemandesAider() == n - 1, "le retrait d'une demande ne se voit pas")
	ns.JeSaisFabriquer = vrai
end)

Etape("ni la banque, ni une demande prise par un autre, ne font de bulle ; la mienne, quand j'ai tout", function()
	Sacs(ETOFFE, nil)
	Recevoir("b1", maintenant - 90, "X", nil, AUTEUR)
	Recevoir("b2", maintenant - 80, "O", nil, AUTEUR)
	maBanque[ETOFFE] = 20
	for i = #bulles, 1, -1 do bulles[i] = nil end
	ev.__scripts.OnEvent(ev, "BANKFRAME_OPENED")
	assert(#bulles == 0, "ouvrir la banque fait une bulle")
	maBanque[ETOFFE] = 10
	assert(not Sacs(ETOFFE, 10), "un retrait à la banque fait une bulle")
	maBanque[ETOFFE], mesSacs[ETOFFE] = nil, nil
	Sacs(ETOFFE, nil)
	ev.__scripts.OnEvent(ev, "BANKFRAME_CLOSED")
	Recevoir("b2", maintenant - 70, "P", PRENEUR, PRENEUR)
	assert(not Sacs(ETOFFE, 6), "une bulle pour une demande qu'un autre a prise")
	Sacs(ETOFFE, nil)
	Recevoir("b2", maintenant - 60, "P", "Miko-Forever", PRENEUR)
	assert(not Sacs(ETOFFE, 1), "une bulle avant d'avoir tout pour une demande que j'ai prise")
	assert(Sacs(ETOFFE, 5), "pas de bulle quand j'ai tout pour la demande que j'ai prise")
end)

Etape("où le trouver : les vraies données, sur la page et au clic", function()
	UnitFactionGroup = function() return "Alliance" end
	for _, f in ipairs({ "GuildUp_Sources.lua", "GuildUp_Taux.lua", "GuildUp_Butin.lua", "GuildUp_Craft.lua", "GuildUp_Carnet.lua" }) do Charger(f) end
	ns.TexteTaux = function(t) return ("%d %%"):format(t) end
	ns.SourcesWowdex = function(o) return o == ETOFFE and { { id = 38, nom = "Monstre de la guilde", n = 9, k = 10 }, { id = 40, nom = "Trop peu", n = 1, k = 1 } } or {} end
	local montre
	ns.AfficherSurCarte = function(titre, g) montre = titre; assert(g[1].carte and #g[1].points > 0, "carte vide") end
	local pistes, total = ns.OuTrouver(ETOFFE, 4)
	assert(#pistes == 4 and total > 4, #pistes .. " pistes sur " .. total)
	assert(pistes[1].nom:find("humanoïdes") and pistes[2].genre == "Butin" and pistes[2].taux == "90 %",
		"le taux de la guilde ne passe pas en premier : " .. pistes[2].nom)
	for _, p in ipairs(pistes) do print("      " .. p.genre .. " : " .. p.nom .. " · " .. tostring(p.zone) .. " · " .. tostring(p.taux)) end
	local cuivre = ns.OuTrouver(2770, 4)
	assert(cuivre[1].genre == "Récolte" and cuivre[1].zone, "le minerai de cuivre se récolte")
	for _, p in ipairs(cuivre) do print("      " .. p.genre .. " : " .. p.nom .. " · " .. tostring(p.zone)) end
	-- un cuir (Artisanat, Cuir) : à dépecer, pas dans les coffres
	C_Item = { GetItemInfoInstant = function(o) return o, "", "", "", 1, 7, 6 end }
	local cuir = ns.OuTrouver(2318, 4)
	assert(cuir[1].nom:find("Dépeçage"), "le cuir : " .. cuir[1].nom)
	for _, p in ipairs(cuir) do assert(p.genre ~= "Récolte", "le cuir se « récolte » : " .. p.nom) end
	C_Item = nil
	local barre = ns.OuTrouver(2840, 4)
	assert(barre[1] and barre[1].genre == "Fabriqué", "la barre de cuivre se fond")
	assert(#ns.OuTrouver(99999999, 4) == 0, "des pistes pour un objet inconnu")
	-- la page : survol et clics d'une demande
	Recevoir("b3", maintenant - 50, "O", nil, AUTEUR)
	ns.BrancherDepot = function() end
	local page = CreerPage(UIParent)
	page.Maj()
	local r
	for _, l in ipairs(page.guilde.lignes) do if rawget(l, "x") and l.x.d.id == "b3" then r = l end end
	assert(r, "la demande n'est pas sur la page")
	local dit = {}
	GameTooltip.AddLine = function(_, t) dit[#dit + 1] = t end
	r.__scripts.OnEnter(r)
	assert(table.concat(dit, "\n"):find("Où le trouver"), "le survol ne dit pas où le trouver")
	r.__scripts.OnClick(r, "LeftButton")
	assert(montre, "le clic ne montre rien sur la carte")
	local fiche
	ns.OuvrirFiche = function(o, n) fiche = o .. "x" .. n end
	r.__scripts.OnClick(r, "RightButton")
	assert(fiche == "2589x5", "le clic droit n'ouvre pas l'encyclopédie")
end)

Etape("le diagnostic parle", function()
	local lignes = {}
	ns.DiagDemandes(function(s) lignes[#lignes + 1] = s end)
	assert(#lignes >= 1, "diagnostic muet")
end)

os.exit(client.Bilan() and 0 or 1)
