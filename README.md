# ZimutAdventure

Jeu d'aventure et de découverte dans les grands espaces sauvages (Ouest américain, outback australien, Grand Nord canadien). Voir le [Game Design Document](docs/GDD.md).

Moteur : **Godot 4** (GDScript) · Cibles : PC (Windows / macOS / Linux) + **Android**

## Lancer le projet

1. Télécharger [Godot 4.x](https://godotengine.org/download) (édition standard, pas la version .NET).
2. Ouvrir le dossier du projet dans l'éditeur Godot, ou lancer la scène principale :
   `scenes/world/canyon_playground.tscn` (terrain de test du canyon, région Ouest américain).
3. Jouer avec **F5** (ou ▶). Contrôles : ZQSD pour se déplacer, Maj pour courir, souris pour la caméra, Échap pour libérer la souris.

### Contrôles

| Action | Clavier / souris | Tactile (Android) |
|---|---|---|
| Se déplacer | ZQSD / flèches | Stick gauche (vitesse proportionnelle à l'inclinaison) |
| Courir | Maj | Stick à fond (course automatique), ou bouton course |
| Regarder | Souris | Glisser sur l'écran, ou stick droit (paysage) |
| Sauter | Espace | Bouton saut |
| Interagir | E | Bouton interaction (s'allume face à un objet) |
| Viser à l'arc | Clic droit maintenu | Visée automatique quand l'arc est équipé |
| Sac / journal | C | Bouton Journal |
| Vue 1re / 3e personne | V | Bouton 1P/3P |

La course consomme de l'endurance (barre discrète en bas) ; la boussole en haut suit le cap du joueur (Nord = -Z). Option `sprint_at_full_tilt` sur le joueur pour désactiver la course automatique.

### Objets et environnement

- **Ramasser** : des pierres et des bûches de bois jonchent le canyon (E ou bouton interaction). Le sac (bouton Journal / touche C) liste l'inventaire, sauvegardé automatiquement.
- **Poids du sac** : chaque objet pèse (pierre 2 kg, bois 1 kg…) ; au-delà de 60 % de la capacité (30 kg, 50 kg avec le sac à dos), la marche ralentit, et à plus de 100 % la course est bloquée et la fatigue monte plus vite. Le poids s'affiche sous les jauges quand il dépasse 45 %.
- **Feu de camp** : près du départ, alimentez-le avec 4 bûches pour l'allumer (la lumière grandit à chaque bûche). Une fois allumé, « Se reposer » restaure l'endurance.
- **Pancarte** : lisez le panneau au départ pour un message d'ambiance (affiché en toast, traduit FR/EN).
- **Rochers cassables** : environ 25 petits rochers dans le canyon ont une vraie collision (impossible de les traverser) et se cassent à l'interaction en lâchant 2 à 4 pierres ramassables, avec éclats animés.
- **Premiers pas** : au premier lancement, six consignes guident le joueur (marcher, regarder, ramasser, ouvrir le journal puis la carte, suivre la boussole), avec des textes tactiles ou clavier. « Passer » les arrête ; Journal → Réglages → « Revoir le tutoriel ».
- **PNJ** : un trappeur attend près du départ — « Parler » ouvre un dialogue avec quête offerte (3 peaux → flèches et baies), acceptée dans le dialogue puis suivie dans le journal comme les autres quêtes.
- **Contrôles tactiles** : stick de déplacement flottant dans toute la moitié gauche, glisser caméra partout ailleurs (plus de zone morte), pouce gauche et droit simultanés ; Journal → Réglages → « Sensibilité de la caméra ».
- **Deux modes selon la position du téléphone** (aucun verrou d'orientation, l'APK suit le capteur) : en **paysage** le jeu se joue à deux mains (stick de déplacement en bas à gauche, stick caméra en bas à droite, boutons d'action au-dessus) ; en **portrait** il se joue à une main (stick fixe en bas à gauche, colonne d'actions ancrée en bas à droite avec Interagir tout en bas, caméra au glisser sur le reste de l'écran, barre de menus remontée en haut à droite, FOV élargi). Le HUD se réorganise automatiquement à chaque rotation.
- **Orientation mobile** : par défaut le jeu suit la position du téléphone (paysage = deux mains, portrait = une main) ; Journal → Réglages → « Orientation de l'écran » pour verrouiller paysage ou portrait.
- **Dépeçage** : un gibier ou un prédateur abattu laisse sa dépouille 2 minutes ; « Dépecer » donne la viande (et la peau du cerf, du loup, du coyote). Rien n’arrive plus automatiquement dans le sac.
- **Événements aléatoires** : toutes les ~2-3 minutes selon les conditions — meute de loups la nuit (sauf près d'un feu de camp allumé), tempête soudaine (~2 h de jeu, neige en hiver), source d'eau inconnue révélée sur la carte avec son cap et sa distance.
- **Sons** : pas selon le sol (sable, herbe, neige, eau ; sabots à cheval), vent qui forcit la nuit, par mauvais temps et en hauteur, pluie, rivière qu'on entend en s'approchant, oiseaux le jour, grillons et hurlements lointains la nuit, cris des animaux placés dans l'espace (et de temps en temps spontanés), coups de hache. Enregistrements CC0 (Kenney, Ninja Adventure, Freesound, OpenGameArt) ; voix synthétisées pour les animaux sans enregistrement libre. Crédits : `assets/audio/CREDITS.md`.
- **Animaux animés** : cerfs, loups, coyotes, vaches, moutons, chevaux et chiens sont de vrais modèles 3D animés (Quaternius, CC0) — repos, broutage, marche, galop, morsure, chute. Le lièvre, la chèvre et la poule gardent leur modèle simple.
- **Froid et chaleur** : la température ressentie (affichée à côté de l'heure) dépend de la saison, de l'heure, de la météo, de l'altitude et d'être mouillé. Sous 6 °C la jauge de Chaleur baisse — surtout les nuits d'automne et d'hiver ; vide, elle coûte de la santé. Un feu allumé (moins de 7 m), un abri et la cape de fourrure réchauffent ; la rivière et la pluie mouillent. Au-delà de 32 °C (après-midi d'été) on a plus soif.
- **Dégâts de chute** : au-delà d'une dizaine de mètres, l'atterrissage coûte de la santé (jusqu'à la moitié, la cape de fourrure en atténue une part) ; à cheval, c'est la monture qui encaisse.
- **Bandage de fortune** : 2 laines + 1 baies (Fabrication, catégorie « Soins ») ; le bouton « Soigner » du Sac en consomme un et rend 35 % de santé.
- **Zones et rivière** : le canyon se partage en quatre zones — Plaine aux Cactus (départ), Pinède des Geais (collines boisées au nord-ouest), Mesas Rouges (plateaux et hoodoos au sud-est) et Rivière du Vieux Gué, qui serpente d'un lac à l'autre. Le décor suit les zones (pins en pinède, cactus en plaine, herbe et fleurs sur les berges), le nom de la zone s'affiche en y entrant et sur la carte. La rivière se traverse à gué (on y marche plus lentement) et on peut y boire partout (E au bord de l'eau).
- **Carte** (bouton Carte / touche M) : vue plein écran du canyon avec topographie coloriée par altitude, position du joueur (point bleu + cap) et ressources (pierres, bois, rochers cassables).
- **Compétences** (Journal → Quêtes, carte « Compétences ») : 4 compétences sur 5 niveaux, montées par la pratique — orientation (carte révélée plus largement), survie (faim/soif ralenties), chasse (arc plus précis), équitation (monture plus rapide ; XP gagnée à cheval).
- **Carnet d'observation** (Journal → Carnet) : 24 entrées de faune, flore et paysages. Regardez de près un animal, une plante ou une formation rocheuse et elle se note toute seule ; un poisson pêché ou un lieu atteint aussi. Les entrées inconnues donnent un indice ; chaque observation rapporte de l'expérience et des paliers (6, 12, 18, 24) offrent des récompenses. Quête « Carnet de naturaliste » (8 observations).
- **Repères et orientation** : sur la carte, touchez un endroit puis « Poser un repère » (8 au plus ; touchez un repère pour le retirer). La carte donne son azimut et sa distance, et un fanion jaune glisse sur la boussole pour indiquer son cap. Cinq quêtes d'exploration s'appuient dessus (rivière, repère, pinède, plateau des mesas, source), avec des consignes à l'azimut depuis le panneau de départ. Réglages → « Mini-carte » : la désactiver donne un mode explorateur (boussole et carte seulement).
- **Journal de quêtes** (bouton Journal / touche C) : onglets Quêtes (objectifs de collecte avec progression automatique), Fabrication et Sac. Cinq quêtes enchaînées (pierres, feu, hache, arc, abri) avec barres de progression et récompenses en ressources ; la progression est cumulative et sauvegardée, et l'objectif en cours s'affiche sous le cap.
- **Fabrication / construction** : recettes (hache en pierre, arc de chasse, lit de camp, abri) consommant les ressources du sac ; base du futur mode de construction d'habitation.
- **Constructions** : le lit de camp et l'abri fabriqués se posent depuis le Sac (bouton Poser, devant le joueur, terrain plat uniquement). Le lit rétablit l'endurance, l'abri permet de dormir la nuit jusqu'à 7 h. Elles sont sauvegardées (`user://structures.cfg`) et apparaissent sur la carte, avec le feu de camp.
- **Coffre de rangement** : « Ouvrir le coffre » ouvre un panneau à deux colonnes (sac / coffre, empilées en portrait) pour déposer ou reprendre **objet par objet** — ou tout d'un coup (« Tout déposer » / « Tout reprendre »). Outils, flèches et vêtements équipés restent toujours sur soi ; le contenu est sauvegardé.
- **Animaux inoffensifs** : 6 animaux (cerfs et lièvres) errent dans le canyon, broutent et fuient le joueur s'il s'approche trop.
- **Faim et soif** : deux jauges (barres discrètes sous l'endurance) décroissent avec le temps — plus vite en courant. Vides, elles ralentissent la récupération d'endurance ; les deux vides bloquent la course. Buvez aux sources du canyon (E, avec remplissage), mangez la viande cuite depuis le Sac (bouton Manger). Sauvegarde automatique.
- **Chasse et cuisson** : fabriquez l'arc de chasse et des flèches (x4 avec 1 bois + 1 pierre), visez avec le clic droit maintenu (zoom + tir tendu, moins de dispersion) ou le bouton « Viser » (tactile) : en visée, déplacer le viseur ne fait plus tourner le personnage ; tirez avec clic gauche / bouton « Tirer » (appui bref = tir rapide correct, appui long = tir tendu). Une proie touchée fuit puis lâche de la viande crue ; cuisez-la sur un feu de camp plein (« Cuire la viande »). Chaîne de quêtes : première chasse → repas chaud.
- **Corrections tactile** : le bouton « Frapper » (hache équipée) abat l'arbre devant soi (et se distingue d'« Action »), le panneau Déplacer/Tourner/Poser/Annuler se place au-dessus de la barre Journal / 1P-3P, et un appui sur la mini-carte ne la referme plus aussitôt (appui doublé toucher + souris).
- **Sifflet, couteau, palissades** : un bouton « Siffler » (touche H) apparaît dans la barre du bas dès qu'un cheval ou un chien est apprivoisé : ils accourent vers vous. Le couteau (2 pierres + 1 bois, niveau 1) se fabrique et donne un morceau de viande de plus au dépeçage. Les tronçons de palissade se visent et se déplacent comme les meubles.
- **Parties et menu de démarrage** : 3 parties au maximum (`scripts/player/save_slots.gd`, un dossier `user://saves/slotN/` par partie). Au lancement (`scenes/main_menu.tscn`) : jouer ou supprimer une partie, ou « Nouvelle partie » sur un emplacement libre (choix homme / femme, nom, apparence, puis l'aventure démarre). Le nom et l'apparence restent modifiables en cours de partie (journal > réglages). L'ancienne sauvegarde devient la partie 1. Le journal (réglages) propose « Retour au menu principal » : la partie est sauvegardée puis on peut en choisir une autre.
- **Ranch et abri évolutif** : l'enclos est interactif (« Rassembler le bétail » : vaches, moutons, chèvres et poules apprivoisés des environs rejoignent l'enclos en marchant, dans la limite des places ; « Libérer le bétail » les fait ressortir). Il s'améliore en 3 niveaux (6 / 10 / 16 places, abreuvoir, foin et appentis) et la production du bétail y est de plus en plus rapide (×0,6 / ×0,5 / ×0,4 du délai) et on peut en construire plusieurs. L'abri s'agrandit aussi à chaque niveau (intérieur 3,0×2,8 → 4,6×4,0 → 6,2×5,4 m, avec foyer, table et tabourets au niveau 3) ; l'agrandissement est refusé si une construction gêne.
- **Animaux apprivoisés** : le Journal a un onglet « Animaux » (compteur par espèce, bêtes en enclos, chien qui suit ou reste) et trois succès d'élevage (3, 8 puis 15 animaux apprivoisés). Le chien se rappelle au sifflet même à cheval ; le cavalier est assis derrière le garrot, le bassin posé sur le dos du cheval (hauteur adaptée à la taille du personnage) et les jambes de part et d'autre du flanc ; en pente, les pieds ne s'enfoncent plus dans le sol et l'invite d'action s'affiche au-dessus du réticule, sans masquer le personnage. L'enclos se déplace comme les autres constructions (ses bêtes le suivent), et les animaux, cheval compris, n'entrent pas dans l'abri ; celui-ci devient transparent quand la caméra s'en approche, pour ne jamais boucher la vue.
- **Collecte en un clic** : quand des bêtes de l'enclos ont leur produit prêt, l'invite de l'enclos devient « Tout collecter (n) » : lait, œufs et laine (faucille en main) sont récoltés d'un coup, et chaque produit compte pour les succès.
- **Chien de garde** : un clic sur le chien enchaîne les ordres suivre → rester → garder les lieux. Posté à l'enclos le plus proche (ou sur place), il fonce sur les prédateurs à moins de 16 m de son poste et les mord ; le sifflet met fin à la garde. L'ordre est sauvegardé.
- **Rentrée du bétail** : à la tombée de la nuit (18 h 30), le bétail apprivoisé laissé dehors rentre tout seul à l'enclos le plus proche (à l'abri des prédateurs) ; à l'aube (5 h 30) il ressort. Les bêtes que vous avez mises en enclos à la main y restent.
- **Palissades raccordées** : une palissade posée (ou déplacée) près du bout d'une autre s'y colle automatiquement, alignée ou en angle droit, pour former une clôture continue.
- **Fenêtre Personnage** (bouton « Personnage » ou touche C), façon poupée : l'aperçu 3D du héros au centre, entouré de ses 7 emplacements avec l'icône du vêtement porté (chapeau en haut, bottes en bas, chemise / gants / pantalon à gauche, cape / sac à dos à droite). Toucher un emplacement affiche les vêtements possédés (Porter / Retirer), leur effet ou la recette s'il n'y en a pas. Vêtements : chapeau de paille (soif −20 %), chemise et pantalon de laine (+2 °C chacun), gants de cuir (+1,5 °C), cape de fourrure (+7 °C, dégâts −35 %), bottes de peau (vitesse +8 %), sac à dos ; les effets ne jouent que si le vêtement est porté.
- **Fenêtre Ranch** (bouton « Ranch », visible dès qu'un enclos existe) : liste des enclos ; on renomme un enclos, on lui affecte jusqu'à deux chiens de garde, on choisit quelles bêtes apprivoisées y vivent (« Mettre ici » : elles sortent de leur enclos actuel et s'y rendent à pied ; « Sortir »), et on rassemble, libère ou collecte tout d'un bouton. Noms et affectations sont sauvegardés.
- **Animaux à apprivoiser** : quand il ne reste plus assez d'animaux sauvages d'une espèce (poules, moutons, vaches, chèvres, chien, cheval), un nouveau groupe arrive au loin toutes les deux minutes, avec un message indiquant la direction.
- **Onglet Bâtiments** (Journal) : liste des abris et enclos avec leur niveau, la distance, le coût du niveau suivant (vert / rouge) et le niveau de joueur requis (3 pour le niveau 2, 5 pour le niveau 3). Le bouton Améliorer n'agit qu'à moins de 8 m du bâtiment.
- **Poids du sac et vêtements améliorables** : poids des ressources allégés (bois 0,5 kg, pierre 0,8 kg…), vêtements portés hors du sac, capacité de 40 kg + 1 kg par niveau de joueur (jusqu'à +30) + sac à dos (+25 / +45 / +70 kg). Dans la fenêtre Personnage, chaque vêtement s'améliore en 3 niveaux (coût affiché en vert / rouge, niveau de joueur 4 puis 8) et ses effets grandissent : cape jusqu'à +10 °C et −55 % de dégâts, chapeau jusqu'à −40 % de soif, bottes jusqu'à +16 % de vitesse, laine et gants plus chauds.
- **Version du jeu** : affichée en bas à droite du menu de démarrage ; c'est le même numéro que l'APK (`v0.001-<n° de PR>`), écrit par la CI dans `project.godot` avant l'export.
- **Chevaux en enclos et sifflet** : la fenêtre Ranch permet aussi de mettre les chevaux dans un enclos (« Rassembler » ne prend que le bétail), et un filtre « Seulement les animaux hors enclos » épure la liste. Un cheval en enclos ou un chien de garde ne répondent plus au sifflet : il faut d'abord les libérer (un message le rappelle). Monter un cheval de l'enclos le fait sortir.
- **Carte du monde** : un appui sur la mini-carte ouvre la carte du monde entier ; le brouillard des zones inexplorées est plus léger (relief et rivière restent lisibles). Boutons + / − (zoom ×1, ×2, ×3) et ◎ (centrer sur soi), on se déplace en faisant glisser ; un toucher bref pose toujours un repère ou choisit un site.
- **Fer** : 22 filons de fer (rochers sombres aux éclats rouille, surtout au pied des mesas, repérés sur la carte) ne se cassent qu'à la pioche (3 bois + 5 pierres, niveau 3) et donnent 2 à 3 minerais. Le four (14 pierres + 4 bois, niveau 4) fond tout ce que le sac permet : 2 minerais + 1 bois = 1 lingot. Deux quêtes guident : « Le filon » puis « Le feu de la forge ».
- **Objets en fer** (niveau 6+) : dans la fiche personnage, chaque outil peut être forgé en fer avec des lingots (hache 2, pioche 3, couteau, faucille, houe) : +1 bois, +1 minerai, +1 peau, +1 laine ou +1 récolte selon l'outil, et la hache de fer frappe plus fort. Flèches de fer (2 bois + 1 lingot → 8, plus de dégâts). Niveau 10 : **carabine à levier** western (5 lingots, 3 bois, 1 peau) et cartouches (1 lingot + 1 pierre → 6), tir à 90 m, quête « La carabine ».
- **Ruines restaurées** (niveaux 8 à 10) : près de chaque ruine, un panneau de chantier permet de relever une aile en trois étapes — murs (20 pierres + 6 bois, niv. 8), charpente (16 bois + 2 peaux, niv. 9), toit et ferrures (6 lingots + 10 bois, niv. 10). Le refuge offre un lit de laine, un coffre (contenu sauvegardé), un âtre toujours allumé (abri contre le froid, les prédateurs restent à distance) et un voyage rapide gratuit depuis la carte. Quête « Un toit dans l'Ouest ».
- **Personnage low-poly** : homme ou femme, modèles GLB modulaires V5 (`assets/characters/zimut_*.glb`, chargés par `scripts/player/glb_hero.gd`, squelette Mixamo commun, matériaux recolorés par le profil) ; le personnage construit en code (`scripts/player/lowpoly_hero.gd`) sert de secours. Animations posées os par os (marche, course, saut, hache, arc, cheval) et ses outils en main. Écran de création au premier lancement (teint, coiffure, couleurs de cheveux, tunique et pantalon), modifiable ensuite dans le journal > réglages. Les vêtements fabriqués (chapeau de paille, bottes de peau, sac à dos, cape de fourrure) apparaissent sur le personnage. Profil dans `user://character.cfg` ; l'ancien modèle Mixamo reste en secours.

Régénérer les images du HUD : `python3 tools/generate_ui_assets.py` puis `godot --headless --path . -s tools/make_hud_theme.gd`. Icônes d'items/outils (sac, hotbar) : `python3 tools/generate_item_icons.py` (Pillow). Atmosphère (nuages du ciel, vignette, grain film) : `python3 tools/generate_atmosphere_assets.py` (Pillow). Empreinte de pas (traces au sol) : `python3 tools/generate_footprint.py` (Pillow). Note : Godot 4.7 possède une classe native `VirtualJoystick`, notre stick s'appelle donc `TouchStick`.

Régénérer les props GLB (Kenney CC0 + ruines composées) : `python3 tools/make_glb_props.py all --kenney-root <checkout du miroir github.com/shorepine/kenney>` — voir [assets/props/README.md](assets/props/README.md).
Régénérer les cactus saguaro : `python3 tools/make_cactus_glb.py all` (stdlib pur, aucune dépendance).

## Direction artistique et immersion

Voir [l'audit et la feuille de route d'immersion](docs/GRAPHICS_IMMERSION_ROADMAP.md), complémentaires au diagnostic graphique historique.

## Structure du projet

```
assets/
  landscapes/
    models/        # photos de référence (modèles pour le world design)
    shaders/       # shader du terrain (strates rocheuses)
    materials/     # matériaux Godot
  props/           # meshes GLB externes (Kenney CC0) + ruines composées — voir assets/props/README.md
  vfx/             # textures de particules (Kenney Particle Pack CC0) — voir assets/vfx/README.md
scenes/
  player/          # scène du joueur (CharacterBody3D + caméra FPS)
  world/           # canyon_playground.tscn : scène de test jouable
scripts/
  autoload/        # InputManager, LocalizationLoader
  player/          # contrôleur du joueur
  world/           # LandscapeManager, RockGenerator, VegetationGenerator
locales/           # traductions FR/EN (CSV source)
tests/             # tests headless (SceneTree)
docs/              # GDD
```

## Build Android (APK)

Un workflow GitHub Actions (`.github/workflows/build-apk.yml`) produit un APK
**debug** et un APK **release signé** à chaque push sur `main`, sur les tags `v*`
et manuellement (Actions → Build APK).

Pour le build release signé, 3 secrets sont requis (voir
[docs/ANDROID_SIGNING.md](docs/ANDROID_SIGNING.md)) :
`RELEASE_KEYSTORE_BASE64`, `RELEASE_KEYSTORE_PASSWORD`.

En local :

```bash
sh tools/android/setup_android_sdk.sh   # installe le SDK Android (une fois)
sh tools/android/export_apk.sh debug    # APK debug
sh tools/android/export_apk.sh release  # APK release signé (voir docs/ANDROID_SIGNING.md)
```

## Tests (headless)

```bash
godot --headless --path . -s tests/test_landscape_generation.gd
godot --headless --path . -s tests/test_localization.gd
godot --headless --path . -s tests/test_scene_loading.gd
```

## Licence

Code : MIT. Les photos de référence dans `assets/landscapes/models/` appartiennent à leur auteur.
