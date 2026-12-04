# Défi « curl-moi ça » : le musée dans un terminal

Tout le musée se visite **sans navigateur**, avec des commandes `curl`. Le serveur (`serveur/server.js`, Node.js sans dépendance) reconnaît curl grâce au User-Agent et renvoie du texte ANSI de 80 colonnes au maximum. Les navigateurs reçoivent le jeu ou du HTML.

Lien du serveur : **à compléter** (remplacez `URL` ci-dessous par cette adresse)

```
curl -sL URL/              # accueil
curl -sL URL/aide          # toutes les commandes
```

## Ce qu'on peut faire

| Commande | Contenu |
|---|---|
| `curl -sL URL/visite` | Plan ASCII du musée : 16 salles, portes, murs fissurés, entrée et sortie |
| `curl -sL URL/salle/A4` | Une salle : plan avec « vous êtes ici », œuvres, portes vers les salles voisines (avec la commande curl de chacune) |
| `curl -sL URL/oeuvres` · `URL/oeuvre/<id>` | Les inventions 2026–2046 et leur fiche |
| `curl -sL URL/casino` | Blackjack contre **NOVA**, l'IA croupière. Elle donne le risque exact de dépasser 21 et explique chaque décision |
| `curl -sL URL/produit/velo` · `URL/produit/chaussettes` | Fiches produit Decathlon « caméléon » : fiche technique pour le vélo, fiche simple pour les chaussettes, niveaux débutant/expert, impact CO₂ en barres |
| `curl -sN URL/scanner/direct` | Le jumeau numérique ChronoScan-46 **en direct** : 40 images en 20 s, courbes en sparklines, alerte rouge |
| `curl -sL URL/scanner?depassement` · `URL/api/capteur` | Simulation de dépassement, et mêmes mesures en JSON |
| `curl -sL URL/classement` · `-d "pseudo=Moi&score=42" URL/api/scores` | Classement en ligne de la Nuit au musée, et inscription d'un score |

## Choix techniques
- **Jeu sans état côté serveur** : la position dans le musée est dans l'adresse (`/salle/C3`), et la partie de blackjack aussi (`?partie=<graine>&coups=tr`). Le paquet est mélangé à partir de la graine, donc on peut rejouer ou partager une partie. Chaque écran affiche les commandes suivantes, prêtes à copier.
- **Secret** : le casino (D2) n'apparaît pas sur le plan (« ? ? ? »). On y entre par un « tableau ovale » qu'on peut traverser, comme dans le jeu en 3D.
- **Accessibilité** : ajoutez `?brut` à n'importe quelle adresse pour avoir le texte sans couleurs (lecteurs d'écran, terminaux sans couleurs, redirection vers un fichier). Chaque ligne tient dans 80 colonnes.
- **Flux** : `/scanner/direct` envoie la réponse par morceaux toutes les 0,5 s. L'option `-N` de curl l'affiche au fur et à mesure.

## Lancer en local
```
cd serveur
node server.js
curl -sL localhost:3000/visite
```
