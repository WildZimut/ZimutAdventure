# Sauvegarde des parties

Menu de démarrage → « Sauvegarde ».

- **Fichier** : export / import d'un fichier JSON (toutes les parties).
- **Google Drive** : fichier `zimutadventure_backup.json` dans « Mon Drive » (ne pas le renommer).
  Envoi automatique au retour au menu, toutes les 5 minutes en jeu et à la mise en arrière-plan,
  une fois le compte relié. Il n'écrase jamais une version inconnue de l'appareil.
- Avant une restauration, les parties locales sont copiées dans `user://before_restore.json`.

## Configuration (une seule fois)

Même méthode que Zimut ; le même projet Google Cloud et le même client OAuth peuvent servir.

1. Google Drive API activée, portée `https://www.googleapis.com/auth/drive.file`.
2. Client OAuth de type « TV et appareils à saisie limitée ».
3. Dans ce dépôt : Settings → Secrets and variables → Actions → `ZIMUT_GDRIVE_CLIENT_ID` et
   `ZIMUT_GDRIVE_CLIENT_SECRET`.
4. Écran de consentement : en mode « Test », la connexion expire au bout de 7 jours et seuls les
   utilisateurs test peuvent se connecter ; « En production » lève ces limites.

Le fichier d'identifiants est embarqué dans l'APK : il peut en être extrait.
