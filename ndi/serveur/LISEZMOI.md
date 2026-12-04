# Serveur du musée (classement en ligne + version curl)

Aucune dépendance : il faut seulement Node.js 18 ou plus.

```
cd serveur
node server.js          # http://localhost:3000
```

## Ce qu'il fait
- `POST /api/scores` : le jeu y envoie le score de fin de partie (JSON). Aussi possible avec curl :
  `curl -sL -d "pseudo=Moi&score=42" URL/api/scores`
- `GET /api/scores?tri=score&limite=10` : le top 10 (tri : score, portes, temps, clics, secrets).
- `GET /classement` : page web des classements (navigateur) ou tableau ANSI 80 colonnes (curl).
- `GET /` : le jeu (si l'export Web est dans `serveur/public/`) pour un navigateur, accueil texte pour curl.
- `GET /oeuvres` et `GET /oeuvre/<id>` : les inventions du musée en texte, lues dans `../json/innovations.json`.

- Version terminal complète (fichier `curl.js`) : `/aide`, `/visite`, `/salle/A4`, `/casino`, `/produit/velo`, `/scanner/direct` (avec `curl -N`), `/api/capteur`. Ajouter `?brut` pour retirer les couleurs. Détails dans `../DEFI_CURL.md`.

Les scores sont gardés dans `scores.json` (créé automatiquement).

## Mettre en ligne
1. Exporter le jeu : Godot → Projet → Exporter → Web, et exporter dans `serveur/public/` (fichier `index.html`).
2. Héberger ce dossier sur un service qui fait tourner Node.js en continu (Railway, Fly.io, un VPS...).
   Commande de démarrage : `node serveur/server.js`. Le port est lu dans la variable `PORT`.
   Attention : les offres gratuites qui « s'endorment » (Render) mettent 30 s à se réveiller.
3. Dans Godot, sur le nœud **NuitAuMusee**, renseigner **Url Serveur** avec l'adresse du site
   (ex. `https://mon-musee.up.railway.app`), puis réexporter le jeu.
