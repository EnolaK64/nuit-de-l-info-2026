# Défi myDiL / EPSI : jumeau numérique IoT

Le pistolet-scanner du joueur, le **ChronoScan-46**, est un objet connecté simulé. Son **jumeau numérique** affiche ses mesures en direct, réagit aux actions du joueur et déclenche des alertes selon des seuils inspirés de normes réelles.

## Où le voir
- **En jeu** : bouton **« ChronoScan (T) »** en haut à gauche, ou touche T. Le panneau s'ouvre et la souris est libérée pour cliquer.
- **En terminal** : `curl -sN URL/scanner/direct` (direct pendant 20 s), `curl -sL URL/scanner` et `URL/api/capteur` (JSON).

## Mesures (une toutes les 0,5 s)
| Mesure | Comportement | Seuil |
|---|---|---|
| Distance à l'œuvre visée (m) | Mesurée par un rayon, affichée seulement quand on vise une œuvre | — |
| Température (°C) | Monte pendant un scan, puis redescend lentement | 43 °C (IEC 60601-2-37) |
| Rayonnement EM (µT) | Monte pendant un scan | 100 µT (ICNIRP) |
| Batterie (%) | Chaque scan la consomme, l'alerte aussi. Elle se recharge par induction au repos | alerte à 20 %, puis 5 % |
| Ventilateur (tr/min) | Suit la température : arrêté sous 28 °C, au maximum en alerte | — |
| Humidité ambiante (%HR) | Suit le cycle de la climatisation et monte fort dans la salle du temps | conservation 40–60 % |
| Éclairement de l'œuvre (lx) | Dépend de la distance et des néons du casino | conservation ≤ 200 lx (ICOM) |
| Liaison radio (dBm) | Faiblit loin de la borne centrale, au casino et quand le blindage est actif | — |
| Dérive d'horloge (ms) | Monte dans la salle du temps, puis l'horloge se resynchronise | 50 ms |

Les deux mesures principales ont chacune un **graphique** de leur historique (30 points) avec la ligne du seuil. Les autres sont dans la section **« Capteurs avancés »**. Une valeur qui dépasse son seuil passe en rouge.

## États et alertes
- **VEILLE → SCAN → ALERTE**. En alerte, le panneau clignote en rouge, le scan est verrouillé et le refroidissement et le blindage EM s'activent jusqu'au retour en zone sûre.
- **« Simuler un dépassement »** provoque un pic à 48,5 °C et 135 µT pour démontrer l'alerte.
- Un **journal** horodaté garde les derniers événements (scans, alertes, batterie faible, humidité, dérive d'horloge…).
- **« Exporter les mesures (JSON) »** enregistre un instantané complet (mesures, historiques, journal) dans `user://chronoscan_telemetrie.json`.

## Code
`scanner/chrono_scan_sensor.gd` (simulation et seuils), `scanner/chrono_scan_hud.gd` / `.tscn` (affichage), `scanner/metric_graph.gd` (courbes), `serveur/curl.js` (version terminal).

Lien du jeu : _à compléter_ — Code source : _à compléter_
