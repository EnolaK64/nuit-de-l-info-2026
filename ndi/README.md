# Musée des inventions 2026 – 2046

Nuit de l'Info 2026. Un musée en 3D, façon Doom, fait avec **Godot 4**. On s'y promène dans 16 salles thématiques qui exposent les inventions des vingt prochaines années : salle du temps, trous blancs, sphère de Dyson, chat-tartine, chaussettes jumelles… Il y a aussi un casino caché, un mode chrono « Nuit au musée » et un pistolet-scanner connecté.

Jeu : _à compléter_ — Serveur / version curl : _à compléter_

## Commandes
| Touche | Action |
|---|---|
| Souris | Regarder autour |
| Z Q S D / flèches | Se déplacer |
| E ou clic gauche | Scanner une œuvre (+1 jeton), utiliser un objet |
| T | Panneau du ChronoScan (jumeau numérique) |
| U / F | Atelier du pistolet (20 jetons) / tirer sur les murs fissurés |
| H | Aide de la Nuit au musée |
| P | Pause |
| M | Couper le son |
| Échap / F11 | Libérer la souris / plein écran |

## Défis
| Défi | Fichier |
|---|---|
| Sujet national : le musée | ce README |
| CGI : « All in sur l'expérience utilisateur » | [DEFI_CGI.md](DEFI_CGI.md) |
| Decathlon : fiche produit caméléon | [DEFI_DECATHLON.md](DEFI_DECATHLON.md) |
| Lasergame Evolution : portes, murs destructibles, scores | [DEFI_LASERGAME.md](DEFI_LASERGAME.md) |
| myDiL / EPSI : jumeau numérique IoT | [DEFI_IOT.md](DEFI_IOT.md) |
| Othila : « curl-moi ça » | [DEFI_CURL.md](DEFI_CURL.md) |

## Organisation du projet
- `musee.tscn` : la scène principale (salles, tableaux, casino, portails, salle du temps)
- `joueur.gd`, `visite.gd`, `fin.gd`, `pause.gd` : le joueur, les jetons, l'écran de fin, la pause
- `casino.gd` : le blackjack contre l'IA NOVA
- `fiche_produit.gd`, `produit_objet.gd`, `json/velo.json`, `json/chaussettes.json` : les fiches Decathlon
- `nuit.gd`, `pistolet.gd`, `mur_fragile.gd`, `sons.gd` : le mode Nuit au musée, le pistolet et le son
- `scanner/` : le scanner d'œuvres et le jumeau numérique ChronoScan-46
- `json/innovations.json` : les fiches des inventions
- `tableaux/`, `sons/` : les images en pixel art et les sons, créés par l'équipe (libres de droits)
- `serveur/` : classement en ligne et version terminal (Node.js, sans dépendance)

## Lancer
- **Jeu** : ouvrir le dossier dans Godot 4.7, puis F5.
- **Serveur** : `cd serveur && node server.js`, puis `curl -sL localhost:3000`.
- **Version Web** : Projet → Exporter → Web vers `serveur/public/`.

## Licence
Code et contenus sous licence libre (MIT pour le code, CC BY-SA pour les images et les sons).
