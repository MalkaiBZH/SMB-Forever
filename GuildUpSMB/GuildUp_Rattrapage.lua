-- GuildUpSMB : rattrapage à la connexion, commun au fil d'activité, aux souvenirs, aux instances et aux
-- découvertes du WoWdex (chargé juste après GuildUp_Reseau.lua, voir le .toc).
--
-- Celui qui revient demande ce qu'il a manqué (« Q~depuis »), un seul membre lui répond (ns.EstLeRelais), par
-- pages, du plus ancien au plus récent. Tout tient dans le « depuis » :
--   * jusqu'en 7.20.0, c'était la date de la dernière entrée connue, ou de la dernière présence en jeu. Une
--     seule nouvelle reçue en direct le faisait sauter par-dessus les pages qu'on n'avait pas encore reçues,
--     et elles n'étaient plus jamais réclamées ;
--   * depuis la 7.20.1, c'est un curseur gardé dans les données du module, que seul le relais fait avancer :
--     il termine chaque page par un message qui dit jusqu'où elle va. Tant qu'il en reste, la page suivante est
--     demandée dans la foulée : une longue absence est comblée en une seule connexion.
-- Message de fin de page, sous le préfixe du module (« F », ou une autre lettre si elle est déjà prise) :
--   "F~demandeur~t~reste"   le demandeur a tout reçu jusqu'à t (base 36) ; reste = 1 : il y a une suite
-- Les versions d'avant la 7.20.1 l'ignorent. Un relais resté sur l'une d'elles ne l'envoie pas : le curseur
-- n'avance pas, et la même page est redemandée à la connexion suivante (rien n'est perdu).

local NOM_ADDON, ns = ...

local PAGES_MAX = 15        -- pages demandées par connexion et par module, au plus
local ENTRE_PAGES = 5       -- secondes entre la fin d'une page et la demande de la suivante

-- La tranche à renvoyer : les éléments de « liste » (rangée du plus ancien au plus récent) plus récents que
-- « depuis », au plus « max », en partant du plus ancien. Rend premier, dernier (0, -1 s'il n'y a rien à
-- envoyer). Quand(e) donne la date d'un élément ; e.t par défaut. Des éléments de même date ne sont jamais
-- séparés (la tranche dépasse alors un peu « max ») : la page suivante repart après cette date.
ns.ARenvoyer = function(liste, depuis, max, Quand)
	Quand = Quand or function(e) return e.t end
	depuis = tonumber(depuis) or 0
	max = tonumber(max) or 0
	if type(liste) ~= "table" or max < 1 then return 0, -1 end
	local premier = 1
	while premier <= #liste and (tonumber(Quand(liste[premier])) or 0) <= depuis do premier = premier + 1 end
	if premier > #liste then return 0, -1 end
	local dernier = math.min(#liste, premier + max - 1)
	while dernier < #liste and Quand(liste[dernier + 1]) == Quand(liste[dernier]) do dernier = dernier + 1 end
	return premier, dernier
end

-- Le curseur d'un module : local r = ns.Rattrapage({ … })
--   envoyer(msg)    l'envoi du module, sur la guilde
--   coffre()        la table de la guilde où garder le curseur (champ « curseur ») ; nil hors guilde
--   plancher()      facultatif : on ne redemande jamais plus loin que cette date
--   lettre          genre du message de fin de page, « F » par défaut
-- r.Demander()                        envoie « Q~depuis »
-- r.Clore(demandeur, t, reste)        le relais a envoyé une page : tout est parti jusqu'à t
-- r.Recevoir(suite)                   une fin de page reçue (le message sans sa lettre et son « ~ »)
ns.Rattrapage = function(o)
	local lettre = o.lettre or "F"
	local r, pages, prevue = {}, 0, false

	r.Demander = function()
		local c = o.coffre()
		if not c then return end
		local depuis = tonumber(c.curseur) or 0
		if o.plancher then depuis = math.max(depuis, o.plancher()) end
		pages = pages + 1
		o.envoyer("Q~" .. ns.Base36(depuis))
	end

	r.Clore = function(demandeur, t, reste)
		o.envoyer(("%s~%s~%s~%d"):format(lettre, demandeur, ns.Base36(t), reste and 1 or 0))
	end

	r.Recevoir = function(suite)
		local demandeur, t, reste = tostring(suite or ""):match("^([^~]+)~(%w+)~(%d)$")
		t = t and tonumber(t, 36)
		local c = o.coffre()
		-- (deux relais ont pu répondre : la seconde fin de page n'avance plus rien)
		if not t or demandeur ~= ns.MaCle() or not c or t <= (tonumber(c.curseur) or 0) then return end
		c.curseur = t
		if reste ~= "1" or prevue or pages >= PAGES_MAX then return end
		prevue = true
		C_Timer.After(ENTRE_PAGES, function()
			prevue = false
			r.Demander()
		end)
	end

	return r
end
