# CLAUDE.md

Addon World of Warcraft **GuildUpSMB** (Lua), pour le client **WoW Forever** (`## Interface: 16001`,
client 1.60.1, style Vanilla). Tout le code est dans `GuildUpSMB/`. Voir `README.md` pour les fonctionnalités.

## Conventions

- **Tout est en français** : identifiants (`Normaliser`, `Envoyer`, `MajFenetre`…), commentaires,
  textes affichés. Garder ce style, avec les accents dans les commentaires et les textes.
- **Textes montrés au joueur** (libellés, infobulles, bulles, notes de version) : de vraies phrases, simples, au
  « tu ». Le libellé d'une case ou d'un bouton commence par un verbe à l'infinitif (« Afficher… », « Jouer un
  son… ») ; à défaut, une phrase sujet-verbe. Chaque réglage a une infobulle qui explique ce qu'il fait comme à
  quelqu'un qui découvre l'addon, puis ce qui se passe si on le coupe (« La barre d'incantation des membres de la
  guilde s'affiche au-dessus de leur nom. Si tu décoches cette case, tu dois recharger l'interface… »). Pas de
  style télégraphique (« Décochée : /reload… »), pas de sous-titre décoratif, pas de tournure pompeuse.
- Indentation par **tabulations**.
- Chaque fichier commence par un commentaire d'en-tête qui décrit le module et son protocole réseau :
  le mettre à jour quand le comportement change.
- Chaque fichier commence par `local NOM_ADDON, ns = ...`. **`ns` est la seule communication entre
  fichiers** : un module expose ses fonctions via `ns.Xxx = function…`, les autres les appellent de façon
  défensive (`if ns.Xxx then ns.Xxx() end`) car l'ordre de chargement compte.
- **Ordre de chargement** = ordre des fichiers dans `GuildUpSMB/GuildUpSMB.toc`. Tout nouveau fichier doit y être ajouté.
- **Outils communs** : `GuildUp_Outils.lua` (chargé juste après `GuildUp.lua`) contient la seule version de chaque
  petite fonction : `ns.NomCourt`, `ns.NomJoueur` (nom à afficher : « Pseudo (Prénom) » ; jamais pour chuchoter,
  inviter ou comparer), `ns.MaCle`, `ns.Secrete` (valeur cachée par le jeu, à vérifier avant de lire un texte reçu d'un évènement), `ns.Maintenant` (heure du serveur), `ns.Simplifier` (recherche sans
  accents), `ns.Depuis`, `ns.Base36`, `ns.CouleurClasse` / `ns.CouleurClasseTexte`, `ns.NOMS_ROLES`, `ns.InfoObjet`,
  `ns.Precharger`, `ns.AtlasExiste`, `ns.PoserAtlas`, `ns.CadreMenu` / `ns.BoutonMenu`, `ns.BrancherDepot`,
  `ns.FenetreDeplacable`. Le cœur fournit `ns.Normaliser`, `ns.TestSolo`, `ns.Erreur`, `ns.CouperUTF8`.
  Un module les reprend en tête de fichier (`local NomCourt = ns.NomCourt`) : ne pas en recopier de version locale.
- Appels d'API défensifs : `(C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage`,
  `pcall(CreateFrame, …, "Template")` avec un modèle de repli. Le client Forever n'a pas toutes les API
  ni tous les modèles : ne pas supposer qu'une API retail existe.

## Architecture

- `GuildUp.lua` : cœur.
  - Contenu : `DEFAUT` (réglages par défaut), base `GuildUpDB`, sons, identité des joueurs et rôles (choix, annonce à la guilde), initialisation.
  - Fournit `ns.DB()`, `ns.Normaliser`, `ns.Erreur`, `ns.TestSolo`, et `ns.Coeur` (fonctions partagées avec les fichiers suivants).
- `GuildUp_Plaques.lua` : bannières derrière le nom et la barre de vie (barres de nom et cadre de cible), modèles de bannière (passés en paramètre), mise en page des barres de nom, réglages du jeu imposés (CVars), événements des barres de nom. Exporte `ns.Plaques`.
- `GuildUp_Bouton.lua` : médaillon flottant (`ns.MajBouton`), menu rapide, `ns.ChoisirRole`, bulles
  `ns.Notifier(catégorie, titre, texte, son, action)`. La bulle s'affiche à côté du médaillon, ou là où le joueur
  l'a posée (`ns.DeplacerBulle` : une bulle modèle à glisser ; `GuildUpDB.bullesPos` = position de son point
  d'ancrage `bullesAncre`, celui qui ne bouge pas quand le texte change de longueur).
- `GuildUp_Style.lua` : **kit d'interface** `ns.UI` (couleurs `UI.C`, `Bouton`, `BoutonAlerte`, `Carte`, `Rangee`,
  `Onglets`, `Puces`, `Liste`, `Champ`, `Case`, `Choix`, `Places`, `Portrait`…). Toute nouvelle interface passe par lui (style sombre et
  doré des maquettes) : pas de modèle du jeu (`UIPanelButtonTemplate`, parchemins…) dans les pages. Depuis la 7.2.0, des
  surfaces plutôt que des cadres : `C.bord` est à peine visible, un élément choisi a le fond `C.actif` et le trait doré
  `UI.Accent` à gauche (menu, `Rangee:Fort`), un élément cliquable au repos le fond `C.voile` ; l'or reste aux accents.
- `GuildUp_Interface.lua` : fenêtre principale (style sombre et doré : `Habiller`, `Bouton`, `CarteAccueil`… ; 1120 × 700
  depuis la 7.4.0, échelle 1,1 par défaut, réduite toute seule si la fenêtre ne tient pas dans l'écran ; une page se
  dimensionne par ancrages ou avec `ns.TAILLE_PAGE`, jamais avec une largeur ou une hauteur de page écrite en dur),
  menu des sections et page Accueil ; `ns.OuvrirInterface(page)`, `ns.MajInterface()`, `ns.NouveautesGuilde()`.
  Un module fournit sa page avec `ns.AjouterPage(id, creer)` (`creer(parent)` renvoie un cadre avec `Maj()` et
  `Ouvrir(...)`). Les sections pas encore refaites ouvrent leur ancienne fenêtre (`ouvrir` dans `SECTIONS`).
  Dans le bandeau, l'alerte « Profil incomplet » (tant que `ns.ProfilComplet()` est faux) ouvre `ns.OuvrirProfil()`.
- `GuildUp_Identite.lua` : pseudo, personnage principal et personnages (préfixe `GuildUpId`), et **profil** :
  `ns.PoserPseudo(texte, differer)` (seule validation du pseudo, aussi pour la page Options), `ns.PoserPrincipal`,
  `ns.ProfilComplet()` / `ns.ManquesProfil()` (pseudo, principal et rôle choisi à la main), fenêtre « Complète ton
  profil » `ns.OuvrirProfil()` (ouverte seule à la première ouverture de la fenêtre de la session si incomplet).
- `GuildUp_Membres.lua` : page **Guilde** (`ns.AjouterPage("guilde")`) : tous les membres de la liste de guilde
  (`ns.RosterGuilde()` et `ns.FicheMetiers(cle)` de `GuildUp_Metiers.lua`) avec ce que l'addon sait d'eux (identité,
  rôle, version `ns.VersionMembre` si fournie, métiers, distance `ns.DistanceMembre` de `GuildUp_Interface.lua`, note) ;
  liste virtuelle (seules les rangées visibles existent). `ns.MajMembres()` la rafraîchit. Vue « À suivre » (inactifs,
  sans l'addon, versions en retard) ; seul envoi : le chuchotement « Rappeler » (pas de message d'addon).
- `GuildUp_Habillage.lua` (chargé juste après `GuildUp_Style.lua`, 7.11.0) : **habillages** du kit (palette, couleurs
  des rôles, textures des cadres) et **interface publique** pour les autres addons : la table globale `GuildUpSMB`
  (`AjouterHabillage`, `SurElement`, `SurHabillage`… ; c'est la seule globale que l'addon expose, la garder
  compatible : `GuildUpSMB.API` monte si elle casse). `ns.AppliquerHabillage()` écrit la palette **sur place** dans
  `UI.C` (les modules gardent leurs références : ne jamais remplacer une table de `UI.C`), puis `UI.Reappliquer()`
  recolore ce que le kit a créé (registres à clés faibles de `UI.Habiller`, `UI.Texte`, `UI.Teinter`,
  `UI.SuivreEtat`). Une couleur posée à la main par un module (`SetTextColor(unpack(C.ors))`) ne suit qu'à sa
  prochaine mise à jour ou au `/reload` : préférer `UI.Texte(parent, modèle, couleur)` et `UI.Teinter`.
  Exemple d'addon d'habillage dans `exemples/GuildUpSMB_Glace/` (chargé par l'essai `outils/essais/options.lua`).
- `GuildUp_Options.lua` : page Options en **onglets** (Général, Barres de nom, Repères, Carte, Bulles, Infobulles,
  Apparence, Debug), `/smb diag`, réinitialisation, commandes `/smb`. Un réglage = une ligne décrite par une table
  (`genre`, `texte`, `aide`, `cle` ou `lire` / `ecrire`, `apres`, `si`) dans la carte de son onglet : **tout nouvel
  interrupteur d'un module y trouve sa case, avec son infobulle `aide`** (l'essai `outils/essais/options.lua`
  échoue si un réglage n'en a pas, ou si elle n'est pas écrite en phrases), avec sa valeur par défaut dans `DEFAUT` (`GuildUp.lua`) ou, s'il n'en a
  pas, son nom dans `REGLAGES_HORS_DEFAUT` pour que « Réinitialiser » le remette. Piège de Lua : `(not v) and false or
  nil` vaut toujours `nil` ; pour un réglage « coupé = false, sinon absent », écrire un `if`.
- Les fichiers découpés accèdent à `GuildUpDB` par un mandataire `db` (même nom qu'avant) et reprennent les fonctions partagées en tête de fichier (`local Message = ns.Coeur.Message`).
- Pages de la fenêtre GuildUpSMB (chacune enregistrée par son module avec `ns.AjouterPage`), **un menu par fonction**,
  dans cet ordre (4.0.0) : Accueil (`GuildUp_Interface.lua`), Demandes (`GuildUp_Demandes.lua`), Artisanat
  (`GuildUp_Carnet.lua` : onglets Registre dans `GuildUp_Metiers.lua` et Crafts dans `GuildUp_Carnet.lua`), Quêtes
  (`GuildUp_Quetes.lua`), WoWdex (`GuildUp_Wowdex.lua`, 7.0.0), Guilde (`GuildUp_Membres.lua`), Jeux (`GuildUp_Tirage.lua` : onglet Tirage au sort ; un jeu de
  plus = un onglet de plus, déclaré avec `ns.AjouterJeu(nom, creer, id)` par un fichier chargé après `GuildUp_Tirage.lua` :
  Bizkit dans `GuildUp_Bizkit.lua`, WoWTUS dans `GuildUp_Wowtus.lua`), Événements (`GuildUp_Evenements.lua`), Activité (`GuildUp_Journal.lua`), Statistiques
  (`GuildUp_Stats.lua`) ; Options (`GuildUp_Options.lua`) en bas du menu. Les anciennes fonctions `ns.Ouvrir*` /
  `ns.Basculer*` ouvrent ces pages (`ns.OuvrirInterface(page, ...)`). L'encyclopédie et l'aperçu 3D restent des
  fenêtres à part. Ne pas éparpiller : une nouvelle fonction trouve sa place dans une section existante (onglet) avant
  d'en créer une.
  Retirés : « Jouer ensemble » et « Mes carnets » en 3.7.0 (anciennes listes dans `GuildUpDB.carnets`, sans être lues) ;
  en 4.0.0, la recherche de groupe (`GuildUp_Catalogue`, `GuildUp_Groupes`, `GuildUp_GroupesFenetre`, `GuildUp_Recherche`),
  les dons et besoins (`GuildUp_Echanges`, `GuildUp_Besoins`), les projets de guilde (`GuildUp_Projets`) et les commandes
  d'artisanat (dans `GuildUp_Metiers`) : les demandes les remplacent. Leurs données sont effacées à la connexion
  (`Migrer` dans `GuildUp_Demandes.lua` ; mes anciens besoins y deviennent des demandes de ressources).
- `GuildUp_Demandes.lua` : demandes de la guilde (ressource ou artisanat), qu'un membre prend puis honore. Fournit
  aussi les outils d'objets communs (`ns.IconeObjet`, `ns.InfobulleObjet`, `ns.EcrireNomObjet`, `ns.NomMembreColore`,
  `ns.ChercherObjets`, `ns.IndexObjets`, `ns.NomObjetListe`) et la lecture des sacs et de la banque (`ns.LireConteneur`,
  `ns.SacsDeBanque`, `ns.Jai`). `ns.OuvrirDemandes(objet, genre, qte)` ouvre la page, formulaire rempli.
- `GuildUp_Reperes.lua` : repères des membres de la même carte à l'écran (HUD : au-dessus de la tête, en haut, ou au bord), calculés à partir des
  positions de `GuildUp_Carte.lua` (`ns.PositionsMembres`, `ns.MaPosition`, portrait dans le message `P`) ; pas de préfixe propre.
  La position suit chaque image, les textes cinq fois par seconde (`PERIODE_TEXTES`). Essai : `outils/essais/reperes.lua`.
- `GuildUp_Cena.lua` : « Et son nom est… », musique et fête à l'écran (portrait, nom arc-en-ciel, compteur de niveau,
  confettis, feux d'artifice, bords dorés ; 4 s après le boum) à chaque montée de niveau d'un membre ; version calme
  chez le joueur en combat (musique, portrait, nom et niveau en petit en haut, sans effets plein écran)
  (`ns.ExplosionNiveau`, appelé par `GuildUp_Annonces.lua` ; pas de préfixe propre). Ce fut une surprise pour la guilde
  (case des bulles « Fête des niveaux », appelée « Surprise » jusqu'en 7.11.0) ; elle ne l'est plus : `/smb cena` figure dans la page Aide (4.3.0) et peut
  être cité dans le `README.md` et les notes de version. Musique : `media/levelup.mp3` (sample de 5 s) ; un joueur peut la
  remplacer par `Interface\AddOns\GuildUpSMB_Sons\levelup.mp3`, hors du dossier de l'addon.
- `GuildUp_Objectifs.lua` : « ! » sur les barres de nom des ennemis de quête (jaune moi, bleu groupe, vert les deux).
  Croise `ns.OBJECTIFS_QUETES` (données générées) avec le journal de quêtes, par numéro de PNJ (GUID) ; complété par
  l'infobulle du jeu (`C_TooltipInfo.GetUnit`) ; listes des coéquipiers reçues sur `PARTY` / `RAID` (`GuildUpObj`).
- `GuildUp_Wowdex.lua` : page **WoWdex** (`ns.AjouterPage("wowdex")`, `/smb wowdex`) : le bestiaire de
  `GuildUp_Bestiaire.lua` à compléter (vu, capturé = vaincu, dépouillé), détection sur les barres de nom, la cible, le
  survol, `LOOT_READY` puis `LOOT_OPENED` (`GetLootSourceInfo` ; avec le ramassage automatique, la fenêtre est déjà vide à
  `LOOT_OPENED`) ; en instance, où le jeu cache GUID et noms des monstres (valeurs secrètes), par le nom lu dans la ligne
  d'expérience et dans `ENCOUNTER_END` / `BOSS_KILL` ; relevé `GuildUpDB.wowdex.diag` (ce que le jeu a caché, dernière
  erreur avalée par `pcall`) montré par `/smb diag` ; pas de journal de combat (`COMBAT_LOG_EVENT_UNFILTERED` est interdit
  aux addons sur ce client : l'enregistrer, même sous `pcall`, affiche une erreur) ; monstres hors bestiaire appris
  sur l'unité ; butin des récoltes (dépeçage, vol à la tire…) ignoré ; recherche par monstre, zone ou objet ; ligne dans
  l'infobulle des monstres ; `ns.NomWowdex(pnj)` (fil d'activité, genres `W` et `R`), `ns.SourcesWowdex(objet)` (Encyclopédie).
  Depuis la 7.3.0, **les rares sont l'objectif** : rares, rares élites et boss (`RARES`) font le compteur de l'entête, le
  titre de chasseur (`TITRES`) et le classement ; un rare du monde vu vivant déclenche une alerte et son repérage part à
  la guilde. Cinq onglets : Avis de recherche et Bestiaire (même grille, à lignes entières car un modèle 3D ne se
  découpe pas dans une zone qui défile, et même fiche), Zones, Carnet de chasse, Guilde. Monstres pistés
  (`GuildUpDB.wowdex.pistes`), losange sur les barres de nom (`ns.MajPlaquesWowdex`).
- `GuildUp_Objectifs.lua` (le « ! » sur les ennemis de quête) : un objectif « butin » dont l'objet est lâché
  par plus de `MAX_SOURCES_BUTIN` espèces (25) est **ignoré**. Ce sont les butins génériques — herbe, étoffe,
  cuir — et les marquer mettait un « ! » sur presque tout l'écran : la médiane des objectifs est à 4 espèces,
  mais 10 % dépassent 40 et le record est à 1491. Deux autres pièges du même fichier : le marquage a trois
  sources (données, infobulle, secours par le nom), et sur ce client `Enum.TooltipDataLineType.QuestObjective`
  vaut 8, numéro que porte aussi la ligne de niveau — d'où l'obligation d'avoir vu un titre de quête avant
  d'accepter une ligne d'objectif.
- `GuildUp_Quetes.lua` lit aussi `ns.SUITES_QUETES` (`GuildUp_ObjectifsQuetes.lua`, chargé **après** lui :
  la lecture est donc différée au premier besoin, puis le texte brut est libéré). Elle sert à apparier deux
  membres sur la **même suite de quêtes à des étapes différentes**, et pas seulement sur une quête identique.
  **Attention** : 104 des 689 racines portent un éventail de quêtes sœurs et non une chaîne (jusqu'à 73 quêtes
  pour 2 étapes) ; leur numéro d'étape ne veut rien dire, donc seules les suites linéaires (autant de quêtes
  que d'étapes, ou moins) sont gardées — 1 979 quêtes sur 2 959.
- `GuildUp_Butin.lua` : **taux de butin** des monstres, lus dans `GuildUp_Taux.lua` (généré) et montrés dans la
  fiche du WoWdex. Aucune dépendance ni réseau : les taux arrivent avec l'addon, comme le bestiaire. La ligne
  est en base 36 (`pnj|objet:chance,…`, chance en dix-millièmes, `0` = lâché mais taux inconnu, 20 objets au
  plus) ; elle est repérée à la première demande, puis le texte brut est libéré (`ns.TAUX_BUTIN = nil`).
  Expose `ns.ButinBase(pnj)` et `ns.TauxBase(pnj, objet)`. **Le taux mesuré par la guilde passe toujours
  avant celui de la base** : celle-ci ne sert qu'aux objets que personne n'a encore vu tomber, et à ceux que
  le bestiaire écarte (butin commun).
- `GuildUp_Config.lua` : **réglages propres à la guilde** (`ns.Config` : nom public, cri de guilde, emote animée,
  membre vedette). Chargé en premier, sans dépendance ; les autres modules le lisent via `ns.Config`.
- `GuildUp_Commandes.lua` : page « Aide », la liste de toutes les commandes de `/smb`. Elles y sont déclarées à la
  main (table `CHAPITRES`) : **toute nouvelle commande ajoutée à `GuildUp_Options.lua` doit y être ajoutée aussi**.
- `GuildUp_Reseau.lua` : **tout le réseau passe par lui**.
  - `ns.EnvoyerAddon(préfixe, msg, canal, cible, { jetable = true })` : file unique, un message toutes les 0,3 s, nouvel essai si le jeu refuse, refus au-delà de 255 octets.
  - Deux voies d'envoi : les messages courants d'abord, les longs envois de rattrapage (relais à la connexion d'un membre) derrière, un toutes les 1,2 s. Un module qui met plus de trois messages du même préfixe dans la file en dix secondes est reconnu comme relais : **rien à déclarer**. `{ fond = true }` ou `{ fond = false }` force le choix ; un chuchotement d'addon n'est jamais mis en fond. Un message de fond identique envoyé il y a moins de 15 s, ou qui attend encore dans la file, n'est pas renvoyé (tout part sur la guilde : les autres le reçoivent). Ce délai doit rester plus court que le temps entre la connexion d'un membre et sa première demande (18 s). File de fond pleine (200) : les nouveaux messages sont refusés, jamais les anciens.
  - `ns.Ecouter(préfixe, fonction, canaux)` : réception unique, canal `GUILD` par défaut.
  - `ns.Morceaux(mots, taille)` découpe une longue liste, `ns.Reassembleur(max)` la recompose.
  - `ns.StatsReseau()` donne les compteurs pour `/smb diag`.
  - `ns.EstLeRelais(arrivant)` : un seul membre renvoie à l'arrivant ce qu'il a manqué. C'est un membre actif à la
    version la plus récente (`ns.VersionMembre`, une version inconnue compte comme la plus vieille) ; parmi ceux-là,
    celui dont la note, tirée de sa clé et de celle de l'arrivant, est la plus haute (7.20.1). Chacun décide pour
    lui-même, et deux membres ne voient jamais les mêmes actifs : **la note ne doit dépendre que des deux clés, jamais
    de la liste ni de sa longueur**, sinon personne ne répond (panne de la 7.20.0). Ne pas y ajouter de critère que
    les autres membres ne connaissent pas. Couvert par `outils/essais/reseau.lua`.
  - Ne jamais appeler `SendAddonMessage` ni écouter `CHAT_MSG_ADDON` ailleurs.
- `GuildUp_Rattrapage.lua` : le rattrapage à la connexion (fil d'activité, souvenirs, instances, découvertes du WoWdex).
  - `ns.Rattrapage({ envoyer, coffre, plancher, lettre })` → `Demander()`, `Clore(demandeur, t, reste)`,
    `Recevoir(suite)`. Le « depuis » d'une demande est un **curseur** gardé dans les données du module (`curseur`), que
    seule la fin de page du relais (`F~demandeur~t~reste`) fait avancer. **Ne jamais le déduire de la dernière entrée
    connue ni de la dernière présence** : une nouvelle reçue en direct le ferait sauter par-dessus ce qui manque.
  - `ns.ARenvoyer(liste, depuis, max, Quand)` → `premier, dernier` : une page, du plus ancien au plus récent, sans
    jamais séparer deux entrées de même date (`0, -1` quand il n'y a rien). La liste doit être rangée par date croissante.
  - Couvert par `outils/essais/rattrapage.lua` : deux joueurs, les vrais modules, et du direct pendant le rattrapage.
    Tout nouveau rattrapage passe par là et y ajoute son étape.
- Records d'instances (`GuildUp_Instances.lua`, 7.20.2) : le jeu ne dit pas quel est le boss final, c'est la table `FINALS`
  (par numéro d'instance, par aile, morceaux de nom en français et en anglais). Une instance qui n'y est pas suit une autre
  règle (le plus de boss, puis le plus court) : **y ajouter tout nouveau donjon de Forever**. Le champ `a` d'une aile
  passe sur le réseau : ne pas le renommer.
- Fiches d'instances (`GuildUp_Instances.lua`, 7.22.0, table `fi`) : gardées sans limite, faites d'ensembles datés (on
  réunit, la date la plus ancienne gagne). **Ne pas y mettre de compteur** : deux membres qui s'échangent des compteurs
  finissent par compter deux fois la même sortie.
- `GuildUp_Semaine.lua` (7.22.0) : objectif de la semaine, déduit du numéro de la semaine et compté sur le fil et les
  sorties, **sans aucun message réseau**. Cibles dans `GuildUp_Config.lua` (`objectifsSemaine`). Changer l'ordre ou le nombre
  de `THEMES` change l'objectif en cours : le faire entre deux semaines. Essai : `outils/essais/semaine.lua`.
- `ns.OuTrouver(objet, max)` (`GuildUp_Carnet.lua`, 7.21.0) : les meilleures pistes pour un objet, tirées de
  `GuildUp_Sources.lua`, des taux de la guilde et de `ns.MonstresBase` (`GuildUp_Butin.lua`). Les coffres sont écartés sur
  leur nom (`CONTENANTS`) : sans ça l'étoffe de lin se « récolte ».
- `GuildUp_Manquantes.lua` (7.23.0) : `ns.RecettesManquantes(métier, connues)`, les recettes que personne ne connaît (puce
  « Manquantes » du Registre), **sans aucun message réseau**. Aucune donnée ne relie une recette à son plan : il est retrouvé
  par son nom. Une recette à plan sans plan trouvé est comptée, pas listée (le client contient des recettes d'autres
  versions du jeu). Le niveau est une estimation. `ns.OuTrouver` est coûteux : au survol et au clic seulement.
- Un fichier par fonctionnalité, chacun avec **son préfixe de message d'addon** sur le canal `GUILD` :
  `GuildUpPos` (carte), `GuildUpQst` (quêtes), `GuildUpMet` (métiers), `GuildUpDem` (demandes,
  `GuildUp_Demandes.lua` : une demande entière par message, la date la plus récente gagne, sauf qu'une
  demande honorée (`H`) ou retirée (`X`) est définitive — plus rien ne la rouvre, quelle que soit la date,
  et la trace est gardée aussi longtemps qu'une demande en cours, sinon un membre absent au moment du
  retrait la ressuscitait en la prenant ; à la connexion, 7.22.1, on compare des empreintes : `Q~`, `G~`, `S~`, et
  seules les demandes différentes partent. **Changer `Coder` ou `PAQUETS` change les empreintes** : deux versions se
  renverraient alors tout), `GuildUpId` (identité),
  `GuildUpAnn` (annonces), `GuildUpAid` (aide), `GuildUpVer` (version), `GuildUpGU` (emote du cri de guilde),
  `GuildUpTir` (tirage au sort, `/smb roll`), `GuildUpSdg` (sondage, `/smb sondage`, `GuildUp_Sondage.lua`),
  `GuildUpBzk` (Bizkit, jeu de dés, `/smb bizkit`, `GuildUp_Bizkit.lua` : places autour d'une table, deux `/roll` 1-6 lus par
  `ns.LireMonJet` de `GuildUp_Tirage.lua`, chacun son tour ; sur un 7, cris « Bizkit ! » (message `B` et discussion de
  guilde), le dernier perd un point ; sur un 3, prison de 3 (chaque 3 sorti
  coûte au prisonnier le numéro de son cran, de 1 à 5, table `PRISONS`), sur un 5, prison de 5 ; sur un double, attaques à
  distribuer (`R` relance du double 6, `T` attaques) ; 9, 10, 11 : un point pour le joueur d'avant, le lanceur, celui d'après ;
  sinon (4, 6, 8 sans double), le vecteur : `Vecteur(l)`, calculé par chacun sur les positions des dés reçues ; tout est appliqué à la réception, mes messages compris ;
  appel à la guilde `J` (bulle sonore, pastilles via `ns.BizkitEnAttente` pendant 5 min) et réponse « J'arrive ! » `I`),
  `GuildUpMot` (WoWTUS, `/smb wowtus`, `GuildUp_Wowtus.lua`, appelé « Motus » jusqu'en 7.10.1 : le préfixe, la
  catégorie de bulle « motus », l'identifiant d'onglet et `GuildUpDB.motus` gardent l'ancien nom pour ne pas
  perdre les parties, les scores et les réglages des joueurs. `S~jour~points~secondes~lignes` pour le score du jour
  et `H~lundi~points…` pour la semaine, un nombre par jour depuis lundi, tout en base 36, `G~clé~jour~secondes~lignes`
  pour la partie du jour (elle suit le personnage d'un PC à l'autre, 7.12.1), `T~clé:points:mots:jour,…` pour les
  totaux de toujours (le plus grand gagne, 7.13.0), `M~clé:parties:jour:secondes:jour,…` pour les records (parties
  jouées défaites comprises, meilleur temps ; onglet Records, 7.14.0), `D~clé:jours:dernier jour,…` pour les séries
  vivantes (7.15.0), plus `Q` à la connexion à quoi on répond `S`, `H`, `G`, `T`, `M` et `D`, le relais renvoyant en
  plus la partie du demandeur et tous les totaux, records et séries ; une bulle de record ne part que pour une partie
  jouée en direct (`Chrono(..., direct)`), jamais pour un record relayé ; un membre absent de la liste de guilde
  (`ns.MembreGuilde` faux) quitte les classements de toujours, ne circule plus et est effacé après 30 jours (7.15.2) ; le mot du jour ne circule jamais, chacun le
  calcule de la date. Une partie commencée en vol (`partie.commencee`) reste ouverte au sol jusqu'au bout.
  Les points jour par jour de chacun sont gardés dans `GuildUpDB.motus.histo[clé][jour]`, oubliés au bout de
  `JOURS_GARDES` jours, et c'est de là que sort le classement de la semaine),
  `GuildUpJrn` (fil d'activité et podium, `GuildUp_Journal.lua` : les autres modules y notent leurs nouvelles avec
  `ns.NoterActivite(genre, clé, valeur)` ; la page a des onglets, un module en ajoute un avec
  `ns.AjouterVueActivite(nom, creer, id)`), `GuildUpIns` (historique des instances faites en guilde,
  `GuildUp_Instances.lua`, 7.16.0, section « Instances » du menu depuis la 7.18.0 (onglet de la page Activité
  avant ; sa pastille compte les sorties des autres depuis la dernière visite, `ns.NouveautesInstances`) : une sortie dès que deux membres de la
  guilde sont dans le même groupe en donjon ou en raid ; `S` sortie, `M` membres, `B` boss, `L` butin d'un membre lu
  dans `CHAT_MSG_LOOT` (vert et mieux, envoyé par le membre lui-même, ou par les autres s'il n'a pas l'addon), `Q`
  à la connexion ; deux sorties de la même instance qui se chevauchent sont fusionnées, la seconde devient un alias), `GuildUpNpd` (mode calme « ne pas déranger », `GuildUp_Calme.lua` : `ns.NePasDeranger()` coupe les bulles dans
  `ns.Notifier`, `ns.CalmeDe` / `ns.IconeCalme` pour l'afficher sur les autres membres),
  `GuildUpSta` (statistiques de présence, `GuildUp_Stats.lua` : un relevé
  toutes les 10 min, partagé par le relais à la connexion), `GuildUpSvn` (carte des souvenirs, `GuildUp_Souvenirs.lua` :
  les grands moments de chacun, à sa position, gardés sans limite de durée, dessinés par `GuildUp_Carte.lua`),
  `GuildUpLay` (layers, `GuildUp_Layers.lua` : signature des GUID des PNJ observés, comparée entre membres de la
  même carte ; demande d'invitation en chuchotement d'addon), `GuildUpDex` (WoWdex, `GuildUp_Wowdex.lua` : captures
  `N`, relevés de butin `B` (totaux de chaque membre, fusionnés au plus grand : le taux de la guilde est leur somme),
  scores `S`, rares et boss capturés `C`, rare en vue `V`, rare tué `K`, rattrapage des premières captures `Q`/`E`, des scores `T`/`U`
  et des relevés `P`/`R`/`F` par le relais à la connexion ; un champ de plus ne s'ajoute jamais à un message existant,
  que les anciennes versions ne liraient plus : il part dans un nouveau genre, qu'elles ignorent).
  Exception : `GuildUpObj` (`GuildUp_Objectifs.lua`, « ! » des ennemis de quête) passe par `PARTY` / `RAID`.
- Protocoles texte : champs séparés par `~`, identifiants en base 36, **255 caractères maximum par
  message** (découpage en morceaux de 200 si besoin). Nettoyer `~` et `|` dans les textes saisis.
- Message `Q` = « renvoyez-moi vos données » à la connexion. Les listes des absents sont gardées en
  `SavedVariables` et relayées par les membres connectés ; oubli après 30 jours (`OUBLI`).

## Données générées (ne pas éditer à la main)

- `GuildUp_Mots.lua` (les mots du WoWTUS) : généré par `python outils/generer_mots.py` depuis les fichiers de
  données déjà présents (`GuildUp_Objets.lua`, `GuildUp_Bestiaire.lua`, `GuildUp_Sources.lua`), sans aucune
  liste extérieure. Le tri repose sur une particularité des noms français du client : seul le premier mot porte
  une majuscule (« Épée longue de fer »), donc **un mot vu en minuscule est un nom commun français**, alors que
  l'anglais resté dans les données est en Title Case et les noms propres toujours capitalisés. Deux apparitions
  en minuscule exigées ; le script écarte en plus, à la main, une poignée de noms propres restés en minuscule
  (`NOMS_PROPRES`) et les mots de grammaire (`MOTS_OUTILS`). `--verifier` compare sans écrire.

- `GuildUp_Craft.lua` (recettes : métier, niveau requis, niveau « jaune », objet, rendement, composants) :
  généré par `python outils/generer_craft.py <build>` depuis les tables du client publiées par wago.tools
  (SkillLineAbility, SpellEffect, SpellReagents ; CSV gardés dans `outils/cache/`, ignoré par git).
  `--verifier` compare au fichier actuel sans rien écrire. Le niveau requis vaut 1 pour presque toutes
  les recettes (le client ne le renseigne pas) : l'interface affiche alors le niveau « jaune ».
- `GuildUp_Objets.lua` (noms français) et `GuildUp_Objets_enUS.lua` (noms anglais) : objets échangeables
  (`ns.DONNEES_OBJETS`) et objets liés fabricables (`ns.DONNEES_OBJETS_LIES`), même sélection dans les deux.
  Générés par `python outils/generer_objets.py <build>` depuis wago.tools (ItemSparse en `frFR` et `enUS`
  via `&locale=`, Item pour la classe ; même cache, même `--verifier`). Chaque fichier ne remplit
  `ns.DONNEES_OBJETS*` que si `GetLocale()` lui correspond (`enUS`/`enGB` → anglais, sinon français) :
  les modules consommateurs n'ont rien à savoir. Après une régénération des recettes, relancer
  `generer_objets.py` (les objets liés ne gardent que ceux fabriqués par une recette de `GuildUp_Craft.lua`).
- `GuildUp_Recettes.lua` (recettes apprises avec un plan) : généré par l'outil d'export de l'auteur d'origine
  (`ns.Exporter`, `/gup export`), absent de ce dépôt. **C'est le dernier fichier qu'on ne sait pas
  régénérer** : le garder tel quel.
- `GuildUp_Sources.lua` (`ns.SOURCES_OBJETS`, `_PNJ`, `_RECOLTE`, `_ZONES`, `_QUETES` : d'où viennent les
  objets) : généré par `python outils/generer_sources.py`. Les relations viennent de **ForeverDB** (GPL-3.0,
  tables `vend`, `drop`, `odrop`, `idrop`, `rew` — attention, `rew` est rangée **par objet** et donne les
  quêtes), les noms français, zones et positions de **QuestieDB** version Forever. Le script **relit le
  fichier existant et fusionne** : l'export d'origine (11 novembre) connaît des sources que ForeverDB n'a
  pas, et les noms de zones ne sont traduits par aucune des deux bases. Ne jamais partir d'un fichier vide.
  Une zone nouvelle sort sans nom français et est signalée : l'ajouter à `ZONES_FR` en tête du script.
  `--verifier` compare sans rien écrire. `ns.SOURCES_RECOMPENSES` (`quête|argent en cuivre|XP|nombre
  d'objets au choix`) vient de la table `qrw`, dont les valeurs contiennent elles-mêmes des accolades :
  `table_db(..., imbrique=True)` va jusqu'au bout de la ligne, sinon les objets au choix sont perdus.
- `GuildUp_ObjectifsQuetes.lua` (`ns.OBJECTIFS_QUETES` : pour chaque quête, monstres à tuer et monstres qui
  lâchent les objets demandés, dans l'ordre des objectifs du jeu) : généré par `python outils/generer_objectifs.py`
  depuis QuestieDB (`data/Forever` du dépôt Questie/QuestieDB, GPL-3.0 ; `--ref` pour une version précise,
  cache dans `outils/cache/questiedb/`, même `--verifier`). Lu par `GuildUp_Objectifs.lua`. Le même fichier contient
  `ns.SUITES_QUETES` (suites de quêtes : première quête, étape, nombre d'étapes), lue par `GuildUp_Quetes.lua`
  depuis la 7.6.3. `ns.DONJONS_QUETES` (quêtes de chaque donjon), lue par personne, a été retirée en 7.7.4.
- `GuildUp_Taux.lua` (`ns.TAUX_BUTIN` : taux de butin des monstres du bestiaire) : généré par
  `python outils/generer_butin.py` depuis la base **ForeverDB** (GPL-3.0,
  <https://github.com/foreverfraddons/forever-db>), qui réunit et recoupe elle-même QuestieDB (GPL-3.0),
  VMaNGOS (GPL-2.0-or-later), cMaNGOS classic-db (GPL) et pfQuest (MIT), plus des relevés en jeu. Sa table
  `drop` est rangée par objet : le script l'inverse et ne garde que les monstres du bestiaire. Refaire cette
  fusion nous-mêmes n'aurait aucun intérêt : on prend son résultat. `--verifier` compare sans rien écrire.
  À relancer après une régénération du bestiaire.
- `GuildUp_Bestiaire.lua` (`ns.BESTIAIRE` : monstres hostiles, ou neutres avec du butin, placés dans le monde ;
  numéro du WoWdex = ordre du fichier, du plus faible au plus fort ; niveau, rang, deux zones et 8 apparitions au plus,
  butin particulier ; `ns.BESTIAIRE_ZONES`) : généré par `python outils/generer_bestiaire.py` depuis QuestieDB
  (`data/Forever` et `l10n/Forever/lookupNpcs/frFR.lua` ; noms des zones lus dans `GuildUp_Sources.lua` ; même cache,
  `--ref` et `--verifier` que `generer_objectifs.py`). Lu par `GuildUp_Wowdex.lua`.
- Ces fichiers font plusieurs milliers de lignes : **ne pas les lire en entier**, utiliser Grep.

## Particularités de Forever

- Les noms arrivent sous la forme « Prénom Famille » ou « Prénom-Famille » : le nom de famille est à la
  place du royaume. Toujours comparer les joueurs via `ns.Normaliser` (→ `Nom-Royaume`).
- Les régions des barres de nom sont « restreintes » : impossible de mesurer (`GetTop`,
  `GetStringWidth`…). Placer uniquement par points d'ancrage.

## Tester

Le vrai test se fait **en jeu**, après `/reload`. Avant de pousser, les essais automatiques attrapent les erreurs de
script (fonction appelée avant d'être définie, nom mal écrit, texte ou nombre absent, « %s » qui reçoit nil), pas
les défauts d'affichage :
- `lua outils/essais/wowdex.lua GuildUpSMB` (depuis la racine) : le WoWdex dans un faux client WoW
  (`outils/essais/faux_client.lua` : cadres factices où presque toute méthode existe — mais `SetScript` sur un
  FontString ou une Texture lève une erreur, comme le jeu —, unités, messages, bulles). Code de
  sortie 1 au moindre échec. Un essai par page : un fichier de plus dans `outils/essais/`, sur le même modèle
  (`outils/essais/registre.lua` : l'onglet Registre de l'Artisanat, avec des fiches de membres reçues par messages).
- GitHub (`.github/workflows/essais.yml`) relance à chaque push qui touche l'addon la syntaxe de chaque fichier avec
  Lua 5.1 (celui du jeu) et tous les essais. Quand une page change, son essai change avec elle.
- Mode Debug : mettre `afficherDebug = true` dans `GuildUpDB`
  (`WTF/Account/<compte>/SavedVariables/GuildUpSMB.lua`, jeu fermé). Les cases Debug apparaissent alors
  dans `/smb` : `test` (tout le monde compte comme membre de la guilde), `testSolo` (ses propres
  messages sont traités comme ceux d'un autre membre), `testGroupe` (bannières de groupe partout).
- `/smb diag` : diagnostic de la barre de nom de la cible.

## Version (semver) : toujours la mettre à jour

**Chaque modification poussée sur `main` monte la version**, selon le semver `MAJEUR.MINEUR.CORRECTIF` :
- **correctif** (`2.0.0` → `2.0.1`) : correction de bug, petit réglage sans nouvelle fonctionnalité ;
- **mineur** (`2.0.1` → `2.1.0`) : nouvelle fonctionnalité ou amélioration visible, compatible avec les
  versions précédentes (les autres membres de la guilde peuvent garder l'ancienne) ;
- **majeur** (`2.1.0` → `3.0.0`) : refonte importante, ou changement de protocole réseau incompatible avec
  les anciennes versions.

À chaque fois :
1. Monter `## Version` dans `GuildUpSMB/GuildUpSMB.toc`. Un suffixe `-dev` (ex. `2.0.1-dev`) empêche
   d'annoncer la version à la guilde.
2. Ajouter les nouveautés dans `GuildUp_Version.lua` (tables `ORDRE` et `NOTES`, la plus récente en premier),
   en français, du point de vue du joueur.
3. Si le changement touche les commandes ou les fonctionnalités, mettre à jour le `README.md` dans le même
   commit.

**Avant de pousser** : `python outils/annoncer_version.py --verifier`. Il vérifie que la version du `.toc` est la
première de `ORDRE` et a ses `NOTES`, que `ORDRE` ne monte que d'un cran à la fois (jamais 3.5.0 → 5.1.0), que la
version ne redescend pas, et que chaque fichier `.lua` de `GuildUpSMB/` est dans le `.toc`. GitHub refait cette
vérification à chaque push sur `main` qui touche l'addon : en cas d'échec, rien n'est annoncé et la tâche échoue.
Une version déjà poussée ne se renumérote pas : on corrige dans la suivante.

**Messages de commit** : [Conventional Commits](COMMITS.md) depuis la 7.15.2, titre en français
(`fix(wowtus): oublier les anciens membres…`), pied `Version: x.y.z` quand le `.toc` monte. Le type dit le cran :
`feat` → mineur, `fix` / `perf` / `refactor` → correctif, `!` et `BREAKING CHANGE:` → majeur. Un commit qui ne
touche pas `GuildUpSMB/` (documentation, essais, workflows seuls) ne monte pas la version. Détails, portées et
exemples dans `COMMITS.md`.

**Annonce Discord** : dès qu'un push sur `main` change la version du `.toc`, GitHub
(`.github/workflows/annonce-discord.yml`) lance `python outils/annoncer_version.py`, qui poste dans le salon
de la guilde un message par nouvelle version, avec ses lignes de `NOTES` (les passages colorés deviennent du
gras). Les notes sont donc lues telles quelles par toute la guilde : les écrire pour elle. Rien n'est envoyé
pour une version `-dev`. L'adresse du webhook est le secret `DISCORD_WEBHOOK` du dépôt : ne jamais l'écrire
dans un fichier. `python outils/annoncer_version.py --depuis 3.3.0 --essai` montre les messages sans rien envoyer.

## Programme de mise à jour (`outils/MiseAJour/`)

- Windows : `MiseAJour.cs` → `GuildUpSMB-MiseAJour.exe` (`construire.bat`), publié dans une release `miseajour-<version>`.
- Linux : `GuildUpSMB-MiseAJour.py` (Python 3.6+, bibliothèque standard seulement, minuteur systemd de l'utilisateur).
- **L'exécutable Windows se remplace lui-même** depuis la 7.6.1, exactement comme la version Linux : il est
  **versionné dans le dépôt** (`outils/MiseAJour/GuildUpSMB-MiseAJour.exe`, retiré du `.gitignore`) et voyage
  dans l'archive déjà téléchargée pour l'addon, donc rien de plus à demander à GitHub et les deux avancent
  toujours ensemble. **Après `construire.bat`, commiter l'`.exe`** : sans ça les membres gardent l'ancien.
  Comparaison par empreinte, vérification de l'en-tête `MZ` et de la taille, `autoprogramme=0` pour couper.
  Windows interdit d'écraser un programme en cours mais autorise à le renommer : l'ancien devient
  `.exe.vieux`, effacé au démarrage suivant. Pas de redémarrage automatique (le mutex d'instance unique
  rendrait la course perdue d'avance) : la nouvelle version prend la main au prochain lancement.
  Les joueurs l'ont tiré de `main` et il se remplace lui-même quand ce fichier change : **tout commit sur `main`
  qui le touche part chez eux**, le garder exécutable (`compile` vérifié avant remplacement) et en fins de ligne LF.
- Les deux suivent la même logique (empreinte du commit de `main` dans `GuildUpSMB/.miseajour`, synchronisation,
  conseil `/reload` ou relancer le jeu) : un changement de l'une se reporte dans l'autre.
