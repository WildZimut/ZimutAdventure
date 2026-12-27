# ZimutAdventure — audit d'immersion et feuille de route
**27 décembre 2026 — audit de main à ae4ea98f (premier état avant le chantier).**

## Intention artistique

Une aventure originale d'explorateur de la fin du XIXe siècle, contemplative mais rude.
S'inspirer des qualités générales des grandes aventures 3D : envie d'aller voir derrière
une crête, silhouette immédiatement reconnaissable, composition lisible, contrastes chaud/froid,
matières illustrées et nature réactive. Ne reproduire ni personnages, ni niveaux, ni éléments
visuels propres à Zelda, Mario ou Genshin Impact. L'identité de ZimutAdventure reste celle
du voyage, de l'orientation et de la survie légère, sans magie imposée.

| Région | Direction | Points de repère |
|---|---|---|
| Ouest américain | Ocre, grès stratifié, vert sauge, ciel bleu | Mesas, arches, rivière, pinèdes |
| Outback | Terre rouge, ocre doré et verts secs, lumière dure | Massifs arrondis, longues crêtes, bush, points d'eau |
| Canada | Gris bleuté, verts boréaux, neige et ciel froid | Arêtes alpines, lacs, forêts, aurores |

## Diagnostic technique du dépôt

Le socle est déjà conséquent : Godot 4.7 / GL Compatibility (PC et Android), trois scènes
jouables, terrain, eau, cycle jour/nuit, météo, animaux, héros GLB modulaire et contrôles
1P/3P. Les protections de performances, MultiMesh par blocs, distant culler et tests
existants sont à conserver. Le diagnostic historique `GRAPHICS_DIAGNOSTIC.md` décrit les
effets antérieurs ; ceci est un nouveau chantier, et non leur remplacement.

| Point audité | Situation observée dans le code avant chantier | Impact / décision |
|---|---|---|
| Composition du monde | Terrain 512 × 512 m, 256 subdivisions par axe, relief et rivière déterministes (`landscape_manager.gd`), scènes régionales partageant presque tous les paramètres | Les régions changent de palette/météo plus que de silhouette. Premier lot : horizon distinct, carte jouable intacte ; à terme paysages authored. |
| Horizon | Un anneau commun de mesas ; flancs/sommets avec orientation de triangles inversée | Définir profils et deux lignes de profondeur, corriger winding, garder un maillage sans ombres ≤ 5 000 triangles. |
| Sol | Normale par facette systématique, variations de cellules très fortes, creux assombris dans le repère caméra ; différences finies traversant le bord de ligne | Adoucir les prairies, garder falaises facettées, calculer teinte selon normale monde, corriger normales de bord. |
| Flore | Quelques centaines de décors sur 26 ha, placement aléatoire selon affinité ; peu de masse végétale au sol | Introduire touffes groupées, non interactives et réglables. À terme espèces et écosystèmes authentiquement distincts. |
| Cohérence des modèles | Mélange GLB Kenney, maillages générés, héros V5, animaux Quaternius ; matériaux de props largement désertiques (`glb_prop_library.gd`) | Préserver le rig et les mouvements. Travailler ensuite formes/palettes et matériaux à partir d'une charte commune, pas de remplacement arbitraire. |
| Eau | Fresnel et glint déjà présents ; rivière/lacs même géométrie régionale | Conserver. Étape suivante : teintes par biome, écume localisée et berges, variations de courant, transitions rives. |
| Atmosphère | Ciel custom, particules, brume, lueurs déjà présents ; glow forcé chaque frame même en mode bas | Corriger autorité du PerformanceGuard, budget particules, visibilité de l'horizon. |
| Caméra | 1P/3P, collision, FOV, sprint et head bob déjà implémentés | Plus tard : caméra contemplation, transitions amorties, cadrage du héros, option de réduction des mouvements. |
| Points d'intérêt | Camps, ruines, spawners et sites ; architecture de contenu encore principalement procédurale | Concevoir cadrages, réseaux de sentiers, scènes naturelles mémorables, racines et sous-bois. |
| Performance | MultiMesh par cellules 64 m, culling, qualité adaptative ; taux FPS moyen, pas de profil GPU sur téléphone dans le dépôt | Ne pas confondre réglages activés et effets effectivement supportés par le renderer. Mesurer temps CPU/GPU, FPS et draw calls sur Android. |

## Lot I — profondeur des paysages (cette PR)

- Horizons propres aux trois régions : mesas et crêtes de l'Ouest, massifs et crêtes bas
  arrondis de l'Outback, chaînes alpines et neige d'altitude au Canada. Deux lignes de relief,
  un maillage, aucun collider ajouté, hors du terrain jouable.
- Végétation de prairie et de berge en touffes opaques, 144 groupes candidats × 28 touffes
  maximum, six brins en triangles par touffe ; exclusion de l'eau, des pentes raides et du
  camp de départ. RNG séparé, donc pas de changement dans les placements historiques.
  MultiMesh par blocs de 48 m, sans ombres ni textures alpha, éloignement progressif ;
  vent, réaction au passage, teintes météo/saison et palette du biome ; hauteur calculée sur le triangle rendu, sans faire flotter les brins.
- Normales de bord et facettes du terrain corrigées, éclaircissement de la brume par
  beau temps, teintes de props déterministes dans le repère monde.
- Qualité 0/1/2 : densité des touffes 100/65/32 %, distance 105/80/55 m, particules
  allégées ; qualité réappliquée après chargement d'un monde et glow non réactivé par l'horloge.
- Ressources/collisions/sauvegardes historiques non modifiées.

Ce lot ne transforme pas encore la topographie jouable propre à chaque région et
ne remplace pas les héros. Les touffes restent purement décoratives (pas de collecte) ;
leur intégration aux zones construites mérite une vérification visuelle de terrain.

## Feuille de route priorisée

| Lot | Objectif | Critères de validation |
|---|---|---|
| I – paysages | Profondeur, végétation, silhouette et lumière | Horizons distincts, pas de chevauchement de la zone jouable, ≤ 5 000 triangles d'horizon, aucune modification des ressources |
| II – direction artistique régionale | Palette contrôlée, flore géographique (eucalyptus, conifères, sauges), eau, matériaux pierre/bois/habitats | Un aperçu sans HUD permet de reconnaître chaque biome ; palettes jour/nuit cohérentes ; aperçu testable sur mobile |
| III – world design | Composer des vistas et points d'intérêt, camps crédibles, chemins, rives, reliefs accessibles ; vraie géographie de chaque région | Parcours authored et lisibles, route entre lieux, pas de props flottants, collisions testées ; plan de migration des saves avant tout changement géométrique |
| IV – personnages et caméra | Animation locomotion, appuis sol, transitions galop/arrêt, vêtements, caméra d'exploration, interaction avec environnement | Pas de clipping bloquant, caméra stable en 1P/3P, animations naturelles, confort tactile |
| V – monde vivant | Herbes/arbres au vent selon météo, oiseaux, poussière, traces, faune réactive, éclairage des camps et variation des saisons | Les effets répondent au contexte, restent subtils, ne gênent pas orientation ou lecture des ressources |
| VI – finitions | HUD contemplation, carte illustrée, cohésion UI, accessibilité et profils qualité Android/PC | Capture de jour/crépuscule/nuit dans chaque région + portrait/paysage ; test navigation/collecte ; objectifs de performance ci-dessous |

## Validation et budget

- Automatique : lancer `godot --headless --path . --import` et `sh tests/run_all.sh godot`.
  `test_scenic_immersion.gd` vérifie les profils, les budgets de géométrie, l'exclusion de
  l'eau/camp, la stabilité des placements historiques et les transitions de qualité.
- Visuelle : capturer le même point à 10 h, 18 h, 23 h dans chaque région, en vue 1P/3P,
  météo dégagée/pluvieuse/neige, faible et haute qualité. Contrôler le pied des herbes,
  leur réaction, les arêtes de montagnes et le contre-jour ; ne pas se contenter de headless.
- Performance : objectifs, non mesures : 30 FPS stables minimum en qualité basse sur
  téléphone Android milieu de gamme (budget 33,3 ms/image), 45–60 FPS en auto/haut selon
  matériel. Relever FPS médian et 1 % bas, durée de génération, appels de dessin, mémoire,
  température après 10 min. Comparer les mêmes scènes et même sauvegarde avant/après.
- Aucune référence visuelle propriétaire n'est copiée. L'objectif est une impression
  de grandeur et de qualité, pas la promesse de la parité graphique AAA sur mobile.
