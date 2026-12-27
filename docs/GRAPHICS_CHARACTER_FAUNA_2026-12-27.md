# ZimutAdventure — Finition des personnages et de la faune (27/12/2026)

Point de départ : main `a072e39` (après les six lots d'immersion et la correction CI #119).

## Intention artistique et livrable

L'objectif est une aventure stylisée et illustrée, avec des silhouettes lisibles, des matières
mate / peintes et des regards expressifs, sans reproduire les assets de jeux de référence.
Le héros V5, ses pièces modulaires, profils, animations et fichiers GLB restent les sources.

- Les deux visages bénéficient d'un nouveau regard (cinq surfaces partagées entre les deux yeux :
  blanc chaud, iris personnalisable, pupille, reflet, sourcils), conformé au triangle de peau ;
  les poids d'animation sont interpolés et normalisés. Le nez et les lèvres sont amincis.
- Les normales des modèles sont adoucies avec un seuil angulaire ; les arêtes nettes restent
  lisibles. Les couleurs de sommet donnent un lavis discret, et quatre textures neutres de
  grain (tissu, cuir, paille, pelage) sont générées avec mipmaps. Le profil de couleurs reste
  utilisé, les matériaux restent des StandardMaterial3D (pas de shader complexe).
- Les huit modèles animaux existants gardent leurs géométries, clips et squelettes. Une
  variante fauve du rig de coyote devient le dingo animé ; elle reste une approximation stylisée.
  La cadence d'une même allure s'amortit et le test de distance ne relance plus involontairement
  une animation suspendue.
- Lièvre, kangourou, orignal et ours possèdent désormais des anatomies originales, construites
  avec des sections elliptiques sculptées et primitives par pivot puis fusionnées. Oreilles, bois palmés, queue de
  contrepoids, museaux, proportions et appuis spécifiques sont immédiatement différenciables.
  Les bonds lièvre/kangourou synchronisent les deux appuis arrière. Aucun changement de
  collision, déplacement, IA, loot, équipement ou sauvegarde.

## Budget et validation

- Traitement au chargement, cache par ressource importée. Pas de calcul de matière ou de
  projection du visage à chaque frame. Les meshes déjà skinnés gardent leurs index et
  leurs poids (sauf nouvelles couches du regard, plafonnées à 1 100 triangles).
- Les textures sont partagées, répétables, 128×128 avec mipmaps ; aucun nouvel asset
  externe volumineux. Les animaux procéduraux restent limités à 16 maillages après fusion
  par pivot, ombre simplifiée au sol.
- `tests/test_visual_character_fauna.gd` couvre les deux profils, normalisation des poids,
  cache des meshes, matériaux, équipements, cadence, pause à distance, collision et pivots.
- Les tests headless ne constituent pas une mesure de FPS, ni un rendu GPU Android.
  Des exports statiques des maillages effectivement créés par Godot sont inspectés dans Blender.
  Ils ne constituent pas des captures en jeu ; les couleurs peuvent différer par l'éclairage.
- À tester sur appareil : gros plan de création de personnage, marche/course/arc/équitation,
  coiffures sous chapeau et cape ; observer une meute, une harde et un orignal en mouvement.
  Les poses du visage, le clipping et la chauffe doivent être vérifiés.
- Prochaines étapes : retopologie et silhouette plus élancée si souhaité, vêtements sculptés,
  rig véritable pour les modèles régionaux procéduraux, animations de mâchoire / clignement,
  variantes de robes/pelages. Le présent lot n'est pas une refonte complète façon AAA.
