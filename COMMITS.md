# Messages de commit

Depuis la 7.15.2, les commits de ce dépôt suivent [Conventional Commits](https://www.conventionalcommits.org/fr/v1.0.0/).
Les mots-clés (`feat`, `fix`…) restent en anglais, comme le veut la convention ; tout le reste s'écrit en
français, comme le code.

Aucun outil ne lit ces messages : l'annonce Discord lit la version du `.toc` et les `NOTES` de
`GuildUp_Version.lua`. La convention sert à ceux qui lisent l'historique (`git log --oneline`), à retrouver un
changement par module, et à vérifier d'un coup d'œil que la version monte du bon cran.

## Forme

```
type(portée): résumé en minuscules, sans point final

Corps : ce qui change et pourquoi, en phrases. Lignes de 72 caractères au plus.
Pour un changement de protocole, les nouveaux messages et ce que font les
anciennes versions en les recevant.

Version: 7.15.2
Co-Authored-By: …
```

- **Titre** : 72 caractères au plus, à l'infinitif (« oublier les anciens membres… », pas « oublie » ni
  « oubli des »). Il dit ce que fait le commit, pas comment.
- **Corps** : facultatif pour un petit changement, attendu dès que le pourquoi ne se lit pas dans le titre.
  Séparé du titre par une ligne vide.
- **Pied** : `Version: x.y.z` quand le commit monte la version du `.toc` (presque toujours sur `main`, voir
  `CLAUDE.md`). Puis les lignes `Co-Authored-By:` s'il y en a.

## Types, et le cran de version qui va avec

| Type | Pour | Version |
| --- | --- | --- |
| `feat` | une fonctionnalité nouvelle ou visible pour le joueur | mineure (`7.15.0` → `7.16.0`) |
| `fix` | une correction, ou un petit réglage sans nouvelle fonctionnalité | correctif (`7.15.1` → `7.15.2`) |
| `perf` | moins de messages, moins de mémoire, moins de calcul, sans rien changer pour le joueur | correctif |
| `refactor` | du code réorganisé sans changement de comportement | correctif |
| `docs` | `README.md`, `CLAUDE.md`, ce fichier, les commentaires seuls | aucune si rien d'autre ne change |
| `test` | les essais de `outils/essais/` seuls | aucune |
| `build` | les données générées et leurs scripts (`outils/generer_*.py`) | correctif ou mineure selon l'effet en jeu |
| `ci` | `.github/workflows/`, `outils/annoncer_version.py` | aucune |
| `chore` | le reste (`.gitignore`, rangement) | aucune |

Un changement **incompatible** avec les anciennes versions de l'addon (protocole réseau qu'elles ne liraient
plus, données rangées qu'elles perdraient) prend un `!` après la portée et un pied `BREAKING CHANGE:` qui dit
ce qui casse. La version monte alors d'un cran **majeur** (`7.15.2` → `8.0.0`).

Un commit qui touche l'addon monte la version (règle de `CLAUDE.md`), même un `refactor` : chaque push sur
`main` part chez les joueurs par le programme de mise à jour.

## Portées

Le nom du module, sans `GuildUp_` ni `.lua`, en minuscules et sans accent :

- pages et jeux : `accueil`, `demandes`, `artisanat` (Registre, Crafts, métiers), `quetes`, `wowdex`, `guilde`,
  `jeux` (onglets communs), `tirage`, `bizkit`, `wowtus`, `sondage`, `evenements`, `activite`, `stats`, `options`,
  `aide` ;
- le reste de l'addon : `coeur` (`GuildUp.lua`), `outils` (`GuildUp_Outils.lua`), `reseau`, `style`, `habillage`,
  `interface`, `bouton` (médaillon et bulles), `plaques`, `reperes`, `carte`, `souvenirs`, `layers`, `objectifs`,
  `identite`, `calme`, `cena`, `version` ;
- hors de l'addon : `donnees` (fichiers générés), `essais`, `miseajour` (programme de mise à jour), `annonce`.

Un commit qui touche plusieurs modules prend la portée de celui qui porte le changement. Si aucun ne domine,
pas de portée : `fix: …`.

## Exemples

```
fix(wowtus): oublier les anciens membres dans les classements de toujours

Un membre absent de la liste de guilde quitte aussitôt les classements de
toujours et les records, ne circule plus et ce qu'on reçoit encore de lui
est ignoré ; sa fiche est effacée après 30 jours.

Version: 7.15.2
```

```
feat(wowtus): ajouter les séries de jours et une bulle de record

Version: 7.15.0
```

```
perf(reseau): choisir un relais à la version la plus récente

Version: 7.15.1
```

```
feat(demandes)!: refondre le message des demandes

BREAKING CHANGE: le message D change de forme ; les versions d'avant 8.0.0
ne voient plus les nouvelles demandes.

Version: 8.0.0
```

## Avant 7.15.2

Les commits plus anciens commencent par la version (`7.15.1 : moins de demandes de scores, relais à jour`).
Ils ne sont pas réécrits : l'historique de `main` est partagé avec tous les joueurs.
