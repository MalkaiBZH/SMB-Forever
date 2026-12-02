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

Etape("le diagnostic parle", function()
	local lignes = {}
	ns.DiagDemandes(function(s) lignes[#lignes + 1] = s end)
	assert(#lignes >= 1, "diagnostic muet")
end)

os.exit(client.Bilan() and 0 or 1)
