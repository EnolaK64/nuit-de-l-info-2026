# Spécification Technique : ChronoScan-46 (Jumeau Numérique IoT)

> **Contexte :** Nuit de l'Info 2026 — Musée des innovations techniques de 2006 à 2046.
>
> **Défi :** Hub EPSI Lille (*myDiL*) — Créer le jumeau numérique autonome d'un objet connecté utile au sujet national, sans matériel physique.
>
> **Périmètre :** Composant **autonome** (ne dépend pas encore de l'implémentation des œuvres du musée).

## 1. Identité de l'objet connecté

* **Nom :** `ChronoScan-46`
* **Type :** Boîtier scanner portable connecté (utilisé par le visiteur dans le musée).
* **Emplacement :** Porté par le visiteur lors de sa déambulation devant les vitrines (2006–2046).
* **Rôle dans le musée :**
  1. Détecter la proximité d'une vitrine/œuvre pour déclencher son analyse.
  2. Mesurer en continu **3 grandeurs physiques** (distance, température, rayonnement électromagnétique) afin d'observer la signature technologique des innovations exposées et de protéger le matériel sensible contre la surchauffe ou les interférences.

## 2. Les 3 mesures simulées en temps réel

Les données doivent évoluer de manière **crédible et continue** dans le temps (inertie, léger bruit aléatoire, variations progressives et cycles). **Interdiction** d'utiliser de simples nombres aléatoires qui sautent brusquement.

| Mesure | Unité | Plage normale | Comportement simulé | Seuil critique |
| :--- | :--- | :--- | :--- | :--- |
| **Distance** | `m` | `0.5 m` à `3.0 m` | Variation douce simulant l'approche et l'éloignement d'une vitrine (cycle lent). Passe en mode `SCAN` sous `1.5 m`. | `< 0.4 m` (trop proche) |
| **Température** | `°C` | `22.0 °C` à `55.0 °C` | Stable autour de `24 °C` au repos ; monte progressivement lors d'un scan (chauffe du capteur + proximité) puis redescend doucement. | `≥ 65.0 °C` (surchauffe) |
| **Rayonnement EM** | `µT` | `1.5 µT` à `65.0 µT` | Bruit de fond faible au repos (`~2 µT`) ; augmente proportionnellement quand la distance diminue. | `≥ 80.0 µT` (interférence) |

## 3. Algorithme de simulation autonome

Mettre en place une boucle de télémétrie (`setInterval` toutes les `500 ms` ou `1000 ms`) :

1. **Cycle naturel (sans dépendance externe) :** Utiliser une onde lente (`Math.sin(t)`) + léger bruit pour faire varier la **distance** de façon réaliste, ce qui influence naturellement la **température** et le **rayonnement**.
2. **Inertie / Lissage :** Rapprocher chaque mesure de sa valeur cible progressivement :
   `valeur += (cible - valeur) * 0.15 + (Math.random() - 0.5) * 0.6`
3. **Historique glissant :** Stocker les `30` dernières valeurs de chaque capteur pour tracer des courbes fluides en temps réel.
4. **Retour à la normale après alerte :** Tant que le mode protection est actif, faire redescendre progressivement les valeurs sous les seuils critiques pour démontrer l'efficacité de l'action automatique.

*(Note d'évolutivité : prévoir simplement une fonction vide ou optionnelle `setCibleScan(nom, tempCible, rayCible)` pour pouvoir brancher les vraies œuvres du musée plus tard sans casser le scanner.)*

## 4. Interface Utilisateur (Tableau de bord / HUD)

Créer une interface claire, lisible en un coup d'œil, qui se met à jour toute seule sans rechargement :

* **En-tête & Identité :**
  * Nom `ChronoScan-46` + badge d'état dynamique (`VEILLE` vert, `SCAN EN COURS` bleu/cyan, `ALERTE SEUIL` rouge).
  * Encart ou bouton `?` affichant clairement l'identité du capteur (ce qu'il mesure, où il est utilisé, son utilité pour le musée 2006–2046).
* **Affichage en direct des 3 mesures :**
  * **Distance (`m`)** : valeur numérique + barre/jauge de proximité.
  * **Température (`°C`)** et **Rayonnement (`µT`)** : valeurs numériques + **courbe(s) en temps réel** (SVG ou Chart.js) avec ligne de seuil critique visible.
* **Journal d'événements (Logs) :** Les 3 à 5 derniers événements horodatés (ex. `23:24:10 — Passage en mode SCAN`, `23:24:45 — Alerte seuil : refroidissement activé`).
* **Bouton obligatoire :** Un bouton bien visible intitulé **« Simuler un dépassement »**.

## 5. Réaction au dépassement de seuil & Bouton de démo

* **Déclenchement :** Dès qu'un seuil est franchi naturellement **ou** au clic sur le bouton **« Simuler un dépassement »** (qui injecte immédiatement un pic, ex. `température = 72.5 °C` et `rayonnement = 89.0 µT`).
* **Réactions obligatoires :**
  1. **Changement visuel :** Passage du panneau en état d'alerte (rouge, indicateur clignotant).
  2. **Message clair :** *« Seuil critique dépassé — Activation automatique du refroidissement et du blindage EM »*.
  3. **Action automatique :** Mise en pause temporaire du scan + baisse progressive des valeurs jusqu'au retour en zone sûre.
  4. **Traçabilité :** Ajout immédiat d'une ligne horodatée dans les logs.

## 6. Checklist de validation (Barème EPSI Lille)

* [ ] **Identité claire :** nom, mesures, emplacement et utilité par rapport au musée 2006–2046 visibles sur la page.
* [ ] **Données crédibles :** évolution fluide dans le temps (inertie, cycles, léger bruit).
* [ ] **Affichage en direct :** mise à jour automatique et lisible (jauges, courbes, logs).
* [ ] **Réaction au seuil :** alerte visuelle + message + action automatique simulée.
* [ ] **Bouton « Simuler un dépassement » :** présent et déclenche immédiatement la réaction.
