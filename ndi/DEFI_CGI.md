# Défi CGI : « All in sur l'expérience utilisateur »

Le défi mélange un **mécanisme de casino**, une **IA** et l'**accessibilité**. Dans le musée, tout ça se trouve dans une salle cachée.

## Le casino caché
- Le casino (salle D2) n'est sur aucun plan. On y entre en traversant un **portail ovale** qui ressemble à un tableau.
- C'est une salle futuriste : sol en grille néon, roulette holographique, NOVA (un robot qui flotte) et un écran JACKPOT.
- **On mise ses jetons** (1, 2 ou 3), qu'on gagne en scannant les œuvres du musée. La visite et le jeu sont donc liés : plus on découvre d'œuvres, plus on peut jouer. Si on fait sauter la banque de NOVA (15 jetons), c'est le **JACKPOT** (+5 jetons bonus).

## L'IA NOVA (blackjack)
- C'est un vrai blackjack : sabot de cartes, As = 1 ou 11, figures = 10, blackjack payé double.
- NOVA **compte les cartes restantes** dans le sabot. Avant chaque décision, elle calcule sa **probabilité exacte de dépasser 21**, puis elle tire ou reste. **Elle explique son choix** à l'écran.
- Le bouton **Conseil (C)** applique le même calcul au joueur : « avec 15, vous avez 38 % de risque de dépasser 21 en tirant ». L'IA est transparente et pédagogique : elle ne gagne pas grâce à une boîte noire.
- Une règle fixe complète le calcul : NOVA s'arrête obligatoirement quand elle atteint le seuil (réglable dans l'inspecteur : `seuil_arret`).
- On peut aussi jouer en terminal : `curl -sL URL/casino` (voir [DEFI_CURL.md](DEFI_CURL.md)).

## Accessibilité
- **Tout se joue au clavier au casino** : 1, 2, 3 pour miser, T pour tirer, R pour rester, C pour le conseil, Entrée pour rejouer, Échap pour quitter.
- **Interface lisible** : pendant une partie, l'affichage passe en haute résolution (1280×800), avec des cartes simples et un fort contraste.
- **Fiches produit** (voir [DEFI_DECATHLON.md](DEFI_DECATHLON.md)) : contraste élevé, lecture épurée, taille du texte A-/A+, **synthèse vocale** (« Écouter »), niveau débutant/expert avec glossaire.
- **Pause** (P) et **son coupable** (M) à tout moment. Le panneau du scanner libère la souris pour qu'on puisse cliquer.
- **Version terminal** sans couleurs (`?brut`), pratique avec un lecteur d'écran.

Lien du jeu : _à compléter_ — Code source : _à compléter_
