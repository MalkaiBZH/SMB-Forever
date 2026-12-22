-- GuildUpSMB : essai des repères des membres (GuildUp_Reperes.lua). Vise le travail fait à chaque image : la position
-- suit cinquante fois par seconde, mais les noms et les distances ne sont réécrits que cinq fois, sauf quand un repère
-- change de membre (il ne doit jamais montrer le nom d'un autre, même un instant).
-- Usage, depuis la racine du dépôt :  lua outils/essais/reperes.lua GuildUpSMB
local client = dofile((arg[0]:gsub("[^/\\]*$", "")) .. "faux_client.lua")
local ns, db, cadres = client.ns, client.db, client.cadres
local Etape = client.Etape

local horloge = 1000
GetTime = function() return horloge end
GetPlayerFacing = function() return 0 end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map = { GetWorldPosFromMapPos = function(_, v)
	local x, y = v.x * 1000, v.y * 1000
	return 1, { GetXY = function() return x, y end }
end }
local moiX = 0
ns.MaPosition = function() return 1, moiX, 0 end
local positions = {}
ns.PositionsMembres = function() return positions end
ns.CouleurClasse = function() return 1, 1, 1 end
db.actif = true
local function Membre(nom, x) positions[nom .. "-Forever"] = { nom = nom, carte = 1, x = x, y = 0, vu = horloge, classe = "MAGE", portrait = "p" } end
Membre("Ronan", 0.5)
Membre("Lena", 0.8)

client.Charger("GuildUp_Style.lua")
client.Charger("GuildUp_Reperes.lua")
local cadre
for _, f in ipairs(cadres) do if f.__scripts.OnUpdate then cadre = f end end
local function Image() horloge = horloge + 0.02; cadre.__scripts.OnUpdate(cadre, 0.02) end
local function Reperes()
	local l = {}
	for _, f in ipairs(cadres) do if rawget(f, "joueur") and f.__montre then l[#l + 1] = f end end
	return l
end

Etape("deux membres, deux repères, le bon nom et la bonne distance", function()
	Image()
	local l = Reperes()
	assert(#l == 2, #l .. " repères")
	for _, r in ipairs(l) do
		assert(r.nom.__texte:find(r.joueur), "nom : " .. tostring(r.nom.__texte))
		assert(r.distance.__texte:find(r.joueur == "Ronan" and "500" or "800"), r.distance.__texte)
	end
end)

Etape("une seconde : cinquante positions, cinq écritures par texte", function()
	local ecrits, poses = 0, 0
	local suivis = {}
	for _, r in ipairs(Reperes()) do
		local Vrai, VraiPoint = r.distance.SetText, r.SetPoint
		r.distance.SetText = function(...) ecrits = ecrits + 1; return Vrai(...) end
		r.SetPoint = function(...) poses = poses + 1; return VraiPoint(...) end
		suivis[#suivis + 1] = r
	end
	for _ = 1, 50 do moiX = moiX + 0.001; Image() end
	print(("      %d écritures et %d positions pour 2 repères"):format(ecrits, poses))
	assert(ecrits >= 8 and ecrits <= 12, "écritures : " .. ecrits)
	assert(poses >= 100, "la position ne suit plus : " .. poses)
	for _, r in ipairs(suivis) do r.distance.SetText, r.SetPoint = nil, nil end
end)

Etape("un repère qui change de membre change de nom tout de suite", function()
	Image()
	Membre("Lena", moiX + 0.2) -- (Lena passe devant Ronan : les repères s'échangent)
	Image()
	for _, r in ipairs(Reperes()) do assert(r.nom.__texte:find(r.joueur), r.joueur .. " porte le nom " .. r.nom.__texte) end
	positions["Lena-Forever"] = nil
	Image()
	assert(#Reperes() == 1 and Reperes()[1].nom.__texte:find("Ronan"), "un repère de trop, ou mal nommé")
end)

os.exit(client.Bilan() and 0 or 1)
