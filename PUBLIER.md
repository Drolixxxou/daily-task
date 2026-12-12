# Publier une nouvelle version de Daily Task

À partir de la 2.0, les applis installées (Windows et Mac) et la version web se mettent à jour toutes seules.

## Les 3 étapes

1. **Change le numéro de version** dans `fichiers/app/index.html` :
   ```js
   const APP_VERSION = '2.0.1';   // 2.0.0 → 2.0.1 (correctif) ou 2.1.0 (nouveautés)
   ```
   Le numéro doit toujours **augmenter**, sinon les applis ne verront pas la mise à jour.
2. **Écris les nouveautés** :
   - `NOTES-VERSION.md` : le texte de la release GitHub ;
   - `NOUVEAUTES` dans `index.html` : la fenêtre « Quoi de neuf » affichée après la mise à jour.
3. **Pousse sur `main`** :
   ```powershell
   git add -A
   git commit -m "Version 2.0.1"
   git push
   ```

## Ce qui se passe ensuite (tout seul)

| Quoi | Où | Délai |
|---|---|---|
| Site web + `version.json` + fichiers de mise à jour | GitHub Pages (workflow « Version web ») | 1 à 2 min |
| Installateurs `.exe` et `.dmg`, release `vX.Y.Z` marquée « Latest » | GitHub Releases (workflow « Installateurs ») | 5 à 10 min |
| Les applis installées voient la nouvelle version | au lancement, puis toutes les 3 h | — |

- **Windows** : l'appli télécharge `version.json`, puis chaque fichier, vérifie l'empreinte SHA-256 et remplace les fichiers dans `%LOCALAPPDATA%\DailyTask\app`. La page se recharge.
- **Mac** : l'appli télécharge la nouvelle page dans `~/Library/Application Support/Daily Task/` (empreinte vérifiée) et l'utilise à la place de celle du `.app` si elle est plus récente.
- **Web / iPhone** : un bandeau propose de recharger.

Option « Installer automatiquement » dans Réglages › Mises à jour (activée par défaut).

## Quand faut-il quand même réinstaller ?

Seulement si tu modifies l'installateur ou l'appli Mac elle-même (`installeurs/windows/Installation.cs`, `installeurs/mac/main.swift`). Tout ce qui est dans `fichiers/app/` (page, serveur, rappels) passe par la mise à jour automatique sur Windows. Sur Mac, seule `index.html` est mise à jour automatiquement.

## Liens permanents (toujours la dernière version)

- Windows : https://github.com/Drolixxxou/daily-task/releases/latest/download/Daily-Task-Setup.exe
- Mac : https://github.com/Drolixxxou/daily-task/releases/latest/download/Daily-Task.dmg
- Web : https://drolixxxou.github.io/daily-task/

## Signature

- Windows : l'installateur n'est pas signé, SmartScreen peut afficher « Informations complémentaires → Exécuter quand même ». Une signature de code payante enlèverait cet avertissement.
- Mac : signature ad hoc, non notarisée. Premier lancement : clic droit → Ouvrir. Une notarisation demande un compte Apple Developer (99 $/an).
