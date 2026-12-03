# 🏛️ Musée 3D : Le Labyrinthe des Œuvres

Un jeu d'exploration et d'aventure en 3D développé avec **Godot Engine** et jouable directement dans le navigateur (Export Web / HTML5). Incarnez un visiteur piégé dans un immense musée labyrinthique, explorez les galeries, scannez des œuvres d'art et relevez des mini-jeux pour déverrouiller la sortie.

---

## 🎮 Concept du Jeu

Le joueur contrôle un personnage en 3D (vue à la troisième ou première personne) au cœur d'un musée aux couloirs sinueux.
- **Exploration :** Parcourez différentes ailes thématiques (Renaissance, Art Moderne, Antiquité, etc.) dans un labyrinthe complexe.
- **Scan d'œuvres :** Approchez-vous des tableaux et sculptures, puis activez votre scanner pour analyser leur authenticité, afficher leur fiche historique et débloquer des mécanismes.
- **Mini-jeux intégrés :** Certaines œuvres sont corrompues ou verrouillées ! Scannez-les pour lancer des mini-jeux en 2D/UI (puzzles, jeu des erreurs, mémoire visuelle, restauration de toile) afin de valider l'œuvre et ouvrir de nouveaux passages.

---

## ✨ Fonctionnalités Principales

- **Rendu 3D immersif :** Gestion de l'éclairage dynamique, des ombres, des matériaux PBR et de l'ambiance sonore spatialisée sous Godot.
- **Contrôleur de personnage fluide :** Déplacements basés sur `CharacterBody3D`, gestion des collisions et caméra dynamique (`SpringArm3D`).
- **Système de Scan :** Détection par `RayCast3D` ou `Area3D`, accompagnée d'un shader de balayage et d'une interface dédiée (HUD).
- **Collection de Mini-jeux (scènes 2D superposées) :**
  - 🧩 *Restauration :* Reconstituez un tableau fragmenté.
  - 🔍 *Jeu des erreurs :* Repérez les anomalies sur une œuvre falsifiée.
  - 🧠 *Mémoire visuelle :* Reproduisez la palette de couleurs ou les motifs d'une toile.
- **Catalogue / Inventaire :** Suivez votre progression et consultez les fiches des œuvres déjà scannées.

---

## 🛠️ Technologies Utilisées

* **Moteur de jeu :** [Godot Engine 4.x](https://godotengine.org/) (Renderer *Compatibility* optimisé pour le Web)
* **Langage :** GDScript
* **Modélisation 3D :** Blender (importation au format `.glb` / `.gltf`)
* **Cible de déploiement :** Web (HTML5 / WebAssembly / WebGL 2.0)

---

## 🚀 Installation et Lancement

### Prérequis
- [Godot Engine 4.x](https://godotengine.org/download) (Version Standard)
- Les **Export Templates** de Godot installés (si vous souhaitez compiler la version Web)

### Lancer le projet en local (Éditeur)
1. **Cloner le dépôt :**
   ```bash
   git clone [https://github.com/votre-utilisateur/musee-3d-labyrinthe.git](https://github.com/votre-utilisateur/musee-3d-labyrinthe.git)
