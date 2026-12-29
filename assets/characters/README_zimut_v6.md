# ZimutAdventure — personnages modulaires V6

Les deux scènes GLB contiennent les variantes d’équipement et de coiffure. Dans un
visualiseur glTF générique, les pièces peuvent se superposer. Pour voir la tenue
sélectionnée et les poses du jeu, utiliser GlbHero et son profil dans Godot.

Les têtes, oreilles, cous, bustes, manches et jupes sont reconstruits en géométrie
pondérée sur le rig à 22 os. Les sections successives définissent la coupe, les plis,
le col et les poignets. Les couleurs de sommet modulent les teintes du profil.
Le chargement conserve le regard animé, les mains, les chaussures et la retouche
du menton de la version précédente. Les autres pièces modulaires sont reprises
des fichiers V5. Aucune animation autonome n’est ajoutée aux fichiers.

## Reproduire les deux fichiers

Depuis la racine du dépôt, avec Python 3, NumPy et la révision source disponible :

    mkdir -p /tmp/zimut-v5
    for g in male female; do
        git show 9bfa98111472649ec5364ce32e711181cb77c7cc:assets/characters/zimut_${g}.glb > /tmp/zimut-v5/zimut_${g}.glb
    done
    python3 tools/art/build_v6.py /tmp/zimut-v5 assets/characters
    godot --headless --import
    godot --headless -s tests/test_visual_character_fauna.gd

Le générateur cible les noms et indices de joints V5. Ne pas utiliser les sorties
V6 comme entrées. Contrôler aussi les épaules pendant la visée, la cape, la jupe
en selle et la flexion des bras sur appareil Android.
