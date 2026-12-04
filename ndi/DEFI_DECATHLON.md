# Défi Decathlon — La fiche produit caméléon

Dans notre musée des inventions 2026–2046 (jeu Godot), deux objets ne sont pas des œuvres mais de vrais
**produits Decathlon** : le **vélo gravel Van Rysel GRVL AF** (salle d'entrée, contre le mur) et le
**tas de chaussettes de sport RS 100** (coin gauche de l'entrée). Visez-les et appuyez sur **E** (ou clic) :
leur **fiche produit** s'ouvre.

## Comment ça marche

- `fiche_produit.gd` : **une seule fiche pour tous les produits**. Elle lit le JSON Decathlon du produit
  (`json/velo.json`, `json/chaussettes.json`, ou tout autre JSON au même format) et **détecte toute seule
  son profil** à partir des données : prix, nombre de composants décrits, niveau de pratique, présence d'une notice.
- `produit_objet.gd` : script à mettre sur n'importe quel objet 3D. On choisit son JSON dans l'Inspecteur,
  et l'objet ouvre la fiche. Ajouter un produit = poser un objet + lui donner un JSON.

## Niveau 1 — Interface à géométrie variable
| | Chaussettes (produit du quotidien) | Vélo (équipement technique) |
|---|---|---|
| Style | clair, bleu Decathlon, coins très arrondis, gros texte | sombre, orange, coins droits, dense |
| Contenu | couleurs, lots (1 à 3, prix total et prix à la paire), bénéfices, entretien | prix barré et remise, composants, fiche technique, garantie |
| Fonctions | guide des tailles par pointure, choix du lot | guide des tailles par taille en cm, réservation d'un créneau atelier |

## Niveau 2 — Créativité UX & écosystème
- Guide des tailles intelligent (pointure → 35/38, 39/42, 43/46 ; taille en cm → XS à XXL), avec le stock de la couleur choisie.
- Accessoires recommandés selon les sports du produit (tennis/badminton ou gravel/cyclotourisme).
- Seconde vie : empreinte carbone détaillée en barres (production, lavages, transport, fin de vie), conseils
  d'entretien, garantie à vie du cadre, pièces détachées, revente.
- Disponibilité atelier : créneaux calculés à partir de la date du jour, réservation et annulation.

## Niveau 3 — Accessibilité augmentée
- Navigation complète au clavier (Tab / Entrée / Échap), contour de focus jaune épais.
- **Contraste élevé**, **lecture épurée** (anti-surcharge : seulement l'essentiel, texte plus grand et aéré),
  **taille du texte** A- / A+.
- **Synthèse vocale** (bouton « Écouter ») : résumé du produit lu en français, avec la taille conseillée.
- Les couleurs ne portent jamais seules l'information (stock et tailles écrits en toutes lettres).

## Niveau 4 — Personnalisation & moteur intelligent
- Bouton **Débutant / Expert** : le moteur d'adaptation change l'ordre des sections et le discours.
  - Débutant : « En bref, sans jargon », première phrase de chaque texte, et un **glossaire automatique**
    qui détecte les mots techniques (1x12, hydraulique, carbone, bouclette, élasthanne...) et les explique.
  - Expert : fiche technique complète, textes intégraux, tests en laboratoire, repères de taille.
- Le profil du produit est déduit des données, et la fiche explique pourquoi (« Le caméléon a reconnu : ... »).
- Les JSON ne contiennent que la note moyenne et le nombre d'avis (pas le texte des avis) : le tri intelligent
  des avis n'est donc pas réalisé.

## Lancer le projet
1. Ouvrir le dossier `ndi` avec Godot 4.7, lancer avec F5.
2. Pour l'export Web : *Projet → Exporter → Web*, et dans *Ressources*, ajouter `*.json` aux
   « fichiers non-ressources à exporter » (sinon les fiches ne trouvent pas leurs données).

## Choix techniques, usage de l'IA, difficultés
- Godot 4 / GDScript, interface construite en code à partir des données : aucune donnée produit n'est écrite
  en dur dans l'interface.
- Le code a été écrit avec l'aide d'un assistant IA (Claude), puis intégré et testé par l'équipe.
- Difficulté : faire tenir une vraie fiche produit lisible dans un jeu en 3D (on passe l'interface en haute
  définition pendant la consultation, puis on revient au jeu).

Lien du site : _à compléter_ — Code source : _à compléter_
