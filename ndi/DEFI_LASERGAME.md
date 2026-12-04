# Défi Lasergame Evolution — Nuit au musée

## Lancer une partie
1. Au lancement du jeu, le menu **NUIT AU MUSÉE** s'affiche.
2. Tapez votre **pseudo**, puis **Entrée** (ou « Jouer »). « Visite libre » permet de visiter sans chrono.
3. **H** à tout moment : écran d'aide.

Commandes : souris pour regarder, ZQSD ou flèches pour bouger, E ou clic pour scanner/utiliser, U pour améliorer le pistolet, F pour tirer,
H pour l'aide, M pour couper le son, Échap pour libérer la souris, F11 pour le plein écran.

## Règles
- Vous avez **3 minutes** pour franchir un maximum de portes et sortir par la **porte de sortie** (dernière salle, « Réparer la planète »).
- **+10 points par porte**, multipliés par le **combo** (portes enchaînées en moins de 4 s, jusqu'à x5).
- **+5 points** la première fois qu'on franchit une porte.
- **Bonus de temps** à la sortie : 2 points par seconde restante.

## Les portes (15 portes intérieures, portails compris)
Chaque porte reçoit un effet tiré au sort, et **tout est re-mélangé toutes les 30 secondes**.
Les portes se ressemblent toutes : rien ne révèle leur effet.

| Effet (invention) | Ce qui se passe |
|---|---|
| Salle du temps | le chrono s'arrête 10 s |
| Salle du temps déréglée | le chrono défile 2 fois plus vite pendant 10 s |
| Trou blanc | téléportation dans une salle au hasard |
| Singularité de l'IA | commandes inversées pendant 12 s |
| Exosquelette | vitesse x2 pendant 10 s |
| Télécommande météo | brouillard épais pendant 12 s |
| Réalité virtuelle | couleurs de l'écran inversées pendant 10 s |
| Chat-tartine | points inversés pendant 15 s (les portes font perdre des points !) |
| Frigo négociateur | jackpot +50 points |
| Bactérie | malus -30 points |
| (aucun) | une porte normale |

## Le pistolet et les murs fragiles
- Les jetons se gagnent en **scannant les œuvres** (E, +1 par œuvre) ou en **misant au blackjack** de NOVA (casino).
- **U** : atelier du ChronoScan. Pour **20 jetons**, le pistolet devient un **laser destructeur**.
- **F** : tirer. Les **murs fragiles** (fines fissures, difficiles à repérer) volent en éclats
  et ouvrent un **raccourci** (+20 points). Une fois cassé, le trou compte aussi comme une porte !
- Tirer sur un **mur porteur** : le tir ricoche, **-5 secondes** au chrono.
- Les 5 murs fragiles : entre l'entrée et la salle de sortie (le raccourci ultime), entre la salle 9 et la salle 6,
  entre les salles 3 et 6, entre la salle 4 et la salle Santé (évite le casino), entre les salles 7 et Loisirs.
- Les murs se réparent au début de chaque partie.

## Classements
Écran de fin : score, portes franchies, portes différentes, meilleur combo, effets subis, temps,
nombre de clics, œuvres scannées, murs détruits. Classement top 10 enregistré sur la machine.

## Séquences cachées (6 secrets, +30 points chacun, une fois par partie)
| Secret | Comment le déclencher | Effet |
|---|---|---|
| **Vision de NOVA** | taper les lettres **N O V A** pendant la partie | l'effet de chaque porte s'affiche au-dessus d'elle pendant 10 s |
| **On a réinventé la roue** | code Konami : **↑ ↑ ↓ ↓ ← → ← →** | vitesse x1,5 jusqu'à la fin de la partie |
| **Boucle du chat-tartine** | passer **3 fois de suite par la même porte**, à moins de 8 s d'écart | points x2 pendant 20 s |
| **Paradoxe temporel** | entrer **3 fois dans la salle du temps** (salle 2) en moins de 60 s | +20 secondes au chrono |
| **Tour du musée** | visiter les **4 salles d'angle** (entrée, salle 8, robotique, alimentation) dans la même partie | +100 points |
| **Conservateur éclair** | **scanner 3 œuvres** en moins de 30 s | +50 points |

Le nombre de secrets trouvés s'affiche sur l'écran de fin et a son propre classement en ligne.

## Son
Musique d'ambiance en boucle (elle accélère pendant la dernière minute) et un son pour chaque événement :
porte, téléportation, miaulement du chat-tartine, jackpot, malus, brouillard, tic-tac de la salle du temps,
laser, explosion des murs, ricochet, jeton, secret, départ, victoire, temps écoulé.
**Tous les sons ont été créés par l'équipe par synthèse (script Python) : aucun problème de droits.** Touche M : couper le son.

## Classement en ligne
- Le dossier `serveur/` contient un serveur Node.js sans dépendance (voir `serveur/LISEZMOI.md`).
- À la fin de chaque partie, le jeu envoie le score ; l'écran de fin affiche alors le **top 10 en ligne**
  (sinon le classement local).
- Page web des classements : `URL/classement` (score, portes, sortie la plus rapide, moins de clics, secrets),
  mise à jour toutes les 10 s : parfait comme **vue visiteur** pour suivre les parties.
- Même chose dans un terminal : `curl -sL URL/classement`.

Lien du jeu : _à compléter_ — Code source : _à compléter_
