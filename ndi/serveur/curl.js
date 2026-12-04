// Version terminal du musée : tout se joue avec curl, sans navigateur.
//   visite salle par salle (plan ASCII), casino contre l'IA NOVA, fiches produit
//   Decathlon, télémétrie du ChronoScan en direct (curl -N).
// Aucune dépendance. Utilisé par server.js.

const fs = require("fs");
const path = require("path");

const A = { r: "\x1b[0m", g: "\x1b[1m", d: "\x1b[2m", vi: "\x1b[35m", cy: "\x1b[36m", ja: "\x1b[33m", ve: "\x1b[32m", ro: "\x1b[31m", bl: "\x1b[34m" };
const L = 80;
const longueur = (t) => [...String(t).replace(/\x1b\[[0-9;]*[A-Za-z]/g, "")].length;
const ligne = (c = "─") => A.d + c.repeat(L) + A.r + "\n";
const centre = (t, couleur = "") => " ".repeat(Math.max(0, Math.floor((L - longueur(t)) / 2))) + couleur + t + A.r + "\n";
const pad = (t, n) => { const s = String(t); const k = longueur(s); return k >= n ? [...s].slice(0, n).join("") : s + " ".repeat(n - k); };
const padCentre = (t, n) => { const k = longueur(t); if (k >= n) return [...String(t)].slice(0, n).join(""); const g = Math.floor((n - k) / 2); return " ".repeat(g) + t + " ".repeat(n - k - g); };
function couper(texte, largeur = 76, retrait = "  ") {
  const mots = String(texte).replace(/<[^>]+>/g, " ").split(/\s+/).filter(Boolean); const out = []; let l = "";
  for (const m of mots) { if (longueur(l + " " + m) > largeur && l) { out.push(l); l = m; } else l = (l + " " + m).trim(); }
  if (l) out.push(l);
  return out.map((x) => retrait + x).join("\n") + (out.length ? "\n" : "");
}
const cmd = (c, d) => "  " + A.cy + c + A.r + (d ? "\n      " + A.d + d + A.r : "") + "\n";
const lireJson = (...noms) => {
  for (const n of noms) { try { return JSON.parse(fs.readFileSync(n, "utf8")); } catch { /* suivant */ } }
  return null;
};
const DOSSIER_JSON = [path.join(__dirname, "json"), path.join(__dirname, "..", "json")];
const json = (nom) => lireJson(...DOSSIER_JSON.map((d) => path.join(d, nom)));
const oeuvre = (id) => ((json("innovations.json") || {}).innovations || []).find((o) => o.id === id);

// ================================================================== le plan du musée
// Grille 4 x 4 de salles de 10 m. Colonnes A–D (ouest → est), rangées 1–4 (nord → sud).
// Données relevées dans musee.tscn (positions des tableaux et des portes).

const SALLES = {
  A1: { nom: "Nature maîtrisée", court: "Nature", oeuvres: ["meteo", "antigravite"],
    intro: "Ici, on ne subit plus le temps qu'il fait : on le commande. Et la gravité devient un réglage." },
  B1: { nom: "Espace lointain", court: "Espace", oeuvres: ["voyage_interstellaire", "vie_extraterrestre"],
    intro: "Les premiers voyages vers d'autres étoiles, et le jour où quelqu'un a répondu." },
  C1: { nom: "Loisirs du futur", court: "Loisirs", oeuvres: ["concert_holographique", "realite_virtuelle_totale"],
    intro: "Concerts d'artistes en hologramme et mondes virtuels plus vrais que nature." },
  D1: { nom: "Robotique", court: "Robots", oeuvres: ["robot_domestique", "exosquelette"],
    intro: "Les machines qui portent nos courses, et celles qui nous portent." },
  A2: { nom: "Maison connectée", court: "Maison", oeuvres: ["chaussettes_jumelles", "frigo_negociateur"],
    intro: "Le quotidien réinventé : plus jamais de chaussette orpheline, et un frigo qui négocie." },
  B2: { nom: "Intelligence artificielle", court: "IA", oeuvres: ["singularite_ia", "traducteur_universel"],
    intro: "Le moment où les machines ont commencé à penser, et à parler toutes les langues." },
  C2: { nom: "Salle de la roue", court: "La roue", oeuvres: ["la_roue"],
    intro: "Une salle entière pour une seule invention. Elle le mérite." },
  D2: { nom: "Casino de NOVA", court: "Casino", oeuvres: [], secret: true,
    intro: "Néons, grille lumineuse et une table holographique. NOVA, l'IA croupière, vous attend pour un blackjack." },
  A3: { nom: "Salle du temps (2029)", court: "Temps", oeuvres: ["salle_du_temps", "trou_blanc", "portail_interspatial"],
    intro: "2029 : la première salle où le temps s'écoule plus vite. Trous blancs et portail interspatial au programme." },
  B3: { nom: "Humain augmenté", court: "Augmenté", oeuvres: ["puce_intracranienne", "implant_oeil"],
    intro: "Une puce dans le cerveau, un zoom dans l'œil : l'humain version 2.0." },
  C3: { nom: "Mégastructures", court: "Méga", oeuvres: ["sphere_dyson", "ascenseur_spatial"],
    intro: "Des chantiers à l'échelle de la planète, et même du Soleil." },
  D3: { nom: "Médecine", court: "Médecine", oeuvres: ["organes_imprimes", "pansement_reparateur"],
    intro: "Des organes imprimés sur mesure et des pansements qui réparent tout seuls." },
  A4: { nom: "Hall d'entrée", court: "Entrée", oeuvres: ["chat_tartine"], produits: ["velo", "chaussettes"],
    intro: "Bienvenue ! Un vélo gravel contre le mur, un tas de chaussettes dans le coin, et le mouvement perpétuel du chat-tartine." },
  B4: { nom: "Climat", court: "Climat", oeuvres: ["bacterie_anti_plastique", "aspirateur_co2"],
    intro: "Les inventions qui ont commencé à réparer la planète. C'est aussi la salle de la sortie." },
  C4: { nom: "Villes du futur", court: "Villes", oeuvres: ["route_solaire", "ville_sous_marine"],
    intro: "Des routes qui produisent de l'électricité et des quartiers entiers sous la mer." },
  D4: { nom: "Alimentation", court: "Repas", oeuvres: ["ferme_verticale", "imprimante_repas"],
    intro: "Des fermes en hauteur et une imprimante qui sort votre dîner." },
};

// Portes (relevées dans musee.tscn). Les 3 portes du casino sont des portails ovales camouflés.
const PORTES = ["A1-A2", "A1-B1", "A3-A4", "A3-B3", "B1-B2", "B2-C2", "B3-C3", "B4-C4", "C1-D1",
  "C2-C3", "C2-D2", "C4-D4", "D1-D2", "D2-D3", "D3-D4"];
// Murs fissurés : destructibles au pistolet dans le jeu (touche F). Ici, on passe à travers.
const FISSURES = new Set(["A4-B4", "C3-D3", "B1-C1", "A2-B2", "B2-B3"]);
const PORTAILS = new Set(["C2-D2", "D1-D2", "D2-D3"]);

const col = (code) => code.charCodeAt(0) - 65;
const rang = (code) => Number(code[1]) - 1;
const code = (c, r) => String.fromCharCode(65 + c) + (r + 1);
const porte = (a, b) => PORTES.includes(a + "-" + b) || PORTES.includes(b + "-" + a) || estFissure(a, b);
const estFissure = (a, b) => FISSURES.has(a + "-" + b) || FISSURES.has(b + "-" + a);
const estPortail = (a, b) => PORTAILS.has(a + "-" + b) || PORTAILS.has(b + "-" + a);

function voisins(c) {
  const out = [];
  for (const [dir, dc, dr] of [["Nord", 0, -1], ["Sud", 0, 1], ["Ouest", -1, 0], ["Est", 1, 0]]) {
    const n = col(c) + dc, m = rang(c) + dr;
    if (n < 0 || n > 3 || m < 0 || m > 3) continue;
    const v = code(n, m);
    if (porte(c, v)) out.push({ dir, salle: v, portail: estPortail(c, v), fissure: estFissure(c, v) });
  }
  return out;
}

const W = 16; // largeur intérieure d'une case
function plan(ici, vues = new Set()) {
  const coin = (r, c) => {
    const h = r === 0 ? 0 : r === 4 ? 2 : 1, v = c === 0 ? 0 : c === 4 ? 2 : 1;
    return [["┌", "┬", "┐"], ["├", "┼", "┤"], ["└", "┴", "┘"]][h][v];
  };
  const marge = " ".repeat(Math.floor((L - (4 * (W + 1) + 1)) / 2));
  let t = "";
  for (let r = 0; r <= 4; r++) {
    // mur horizontal
    let l = marge;
    for (let c = 0; c < 4; c++) {
      l += A.d + coin(r, c) + A.r;
      const ouvert = r > 0 && r < 4 && porte(code(c, r - 1), code(c, r));
      const gauche = Math.floor((W - 4) / 2);
      if (ouvert && estFissure(code(c, r - 1), code(c, r))) l += A.d + "─".repeat(gauche) + A.r + A.ja + "╌╌╌╌" + A.r + A.d + "─".repeat(W - 4 - gauche) + A.r;
      else if (ouvert) l += A.d + "─".repeat(gauche) + A.r + "    " + A.d + "─".repeat(W - 4 - gauche) + A.r;
      else if (r === 4 && (c === 0 || c === 1)) l += A.d + "─".repeat(gauche) + A.r + (c === 0 ? A.ve + " ▲▲ " : A.ro + " ▼▼ ") + A.r + A.d + "─".repeat(W - 4 - gauche) + A.r;
      else l += A.d + "─".repeat(W) + A.r;
    }
    t += l + A.d + coin(r, 4) + A.r + "\n";
    if (r === 4) break;
    // 3 lignes de contenu
    for (let k = 0; k < 3; k++) {
      let l2 = marge;
      for (let c = 0; c <= 4; c++) {
        const ouvert = k === 1 && c > 0 && c < 4 && porte(code(c - 1, r), code(c, r));
        l2 += !ouvert ? A.d + "│" + A.r : estFissure(code(c - 1, r), code(c, r)) ? A.ja + "╎" + A.r : " ";
        if (c === 4) break;
        const cs = code(c, r), s = SALLES[cs];
        const cache = s.secret && cs !== ici && !vues.has(cs);
        let txt = "", coul = "";
        if (k === 0) { txt = cs; coul = A.d; }
        if (k === 1) { txt = cache ? "? ? ?" : s.court; coul = cs === ici ? A.ja + A.g : cache ? A.vi : ""; }
        if (k === 2 && cs === ici) { txt = "◉ vous"; coul = A.ja + A.g; }
        l2 += coul + padCentre(txt, W) + A.r;
      }
      t += l2 + "\n";
    }
  }
  t += marge + " " + A.ve + "▲▲ entrée" + A.r + "   " + A.ro + "▼▼ sortie" + A.r + "   " + A.ja + "╌ ╎" + A.r + " mur fissuré\n";
  return t;
}

function txtVisite() {
  let t = "\n" + centre("VISITE DU MUSÉE EN TERMINAL", A.ja + A.g) + ligne();
  t += couper("16 salles, 29 œuvres, un casino caché. Chaque salle a sa propre adresse : on se déplace de salle en salle en changeant l'adresse de la commande curl.");
  t += "\n" + plan("A4");
  t += ligne() + cmd("curl -sL URL/salle/A4", "entrer dans le hall (A4), puis suivre les portes") + cmd("curl -sL URL/aide", "toutes les commandes");
  return t;
}

function txtSalle(c) {
  c = String(c || "").toUpperCase();
  const s = SALLES[c];
  if (!s) return `\n  ${A.ro}Salle inconnue : ${c}${A.r}  (de A1 à D4)\n  Plan : curl -sL URL/visite\n\n`;
  let t = "\n" + ligne("═") + centre(`${c} · ${s.nom.toUpperCase()}`, A.ja + A.g) + ligne("═");
  t += couper(s.intro) + "\n";
  t += plan(c);
  t += ligne();
  if (s.oeuvres.length) {
    t += A.g + "  ŒUVRES EXPOSÉES\n" + A.r;
    for (const id of s.oeuvres) {
      const o = oeuvre(id) || { nom: id, periode: "" };
      const desc = String(o.description || "").replace(/\s+/g, " ");
      t += "  " + A.cy + "■ " + A.r + A.g + pad(o.nom, 40) + A.r + A.d + pad(o.periode || "", 20) + A.r + "\n";
      if (desc) t += A.d + couper(desc.length > 140 ? desc.slice(0, 137) + "..." : desc, 72, "    ") + A.r;
      t += "    " + A.cy + `curl -sL URL/oeuvre/${id}` + A.r + "\n";
    }
  }
  if (s.produits) {
    t += A.g + "  PRODUITS DECATHLON (fiches « caméléon »)\n" + A.r;
    t += cmd("curl -sL URL/produit/velo", "le vélo gravel, fiche technique pour sportif");
    t += cmd("curl -sL URL/produit/chaussettes", "le tas de chaussettes, fiche simple du quotidien");
  }
  if (c === "D2") {
    t += A.vi + A.g + "  TABLE DE BLACKJACK\n" + A.r;
    t += cmd("curl -sL URL/casino", "jouer contre NOVA, l'IA croupière");
  }
  if (c === "B4") t += A.ro + "  ▼ La porte de sortie est au sud." + A.r + "  " + A.cy + "curl -sL URL/sortie" + A.r + "\n";
  t += ligne() + A.g + "  PORTES\n" + A.r;
  for (const v of voisins(c)) {
    const cible = SALLES[v.salle];
    let nom = cible.secret && c !== "D2" ? "???" : cible.nom;
    if (v.portail && c !== "D2") nom = "un tableau ovale... on dirait qu'on peut passer à travers";
    else if (v.portail) nom = "portail ovale → " + cible.nom;
    if (v.fissure) nom = A.ja + "mur fissuré" + A.r + " → " + nom + A.d + " (au pistolet, touche F)" + A.r;
    t += "  " + pad(v.dir, 6) + A.d + "→ " + A.r + nom + "\n      " + A.cy + `curl -sL URL/salle/${v.salle}` + A.r + "\n";
  }
  return t + ligne() + "  " + A.d + "Plan : " + A.r + A.cy + "curl -sL URL/visite" + A.r + "\n  " + A.d + "Aide : " + A.r + A.cy + "curl -sL URL/aide" + A.r + "\n";
}

function txtSortie() {
  let t = "\n" + ligne("═") + centre("FIN DE LA VISITE", A.ja + A.g) + ligne("═");
  t += couper("Merci d'avoir visité le Musée des inventions 2026 – 2046 ! Dans le jeu en 3D, l'écran de fin affiche le pourcentage d'œuvres scannées et vos jetons.");
  t += couper("Envie d'un défi ? La « Nuit au musée » vous laisse 3 minutes pour traverser un maximum de portes piégées.");
  return t + ligne() + cmd("curl -sL URL/classement", "le classement en ligne") + cmd("curl -sL URL/salle/A4", "recommencer la visite");
}

// ================================================================== casino : blackjack contre NOVA
// Partie sans état côté serveur : la graine du paquet et vos coups sont dans l'adresse.
//   /casino?partie=1234&coups=tr   t = tirer, r = rester

const COULEURS = ["♠", "♥", "♦", "♣"];
const VALEURS = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "V", "D", "R"];
function hasard(graine) { // mulberry32
  let a = graine >>> 0;
  return () => { a = (a + 0x6d2b79f5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
function paquet(graine) {
  const p = []; for (const c of COULEURS) for (const v of VALEURS) p.push({ v, c });
  const h = hasard(graine);
  for (let i = p.length - 1; i > 0; i--) { const j = Math.floor(h() * (i + 1)); [p[i], p[j]] = [p[j], p[i]]; }
  return p;
}
const pts = (v) => (v === "A" ? 11 : ["V", "D", "R"].includes(v) ? 10 : Number(v));
function total(main) {
  let s = 0, as = 0;
  for (const k of main) { s += pts(k.v); if (k.v === "A") as++; }
  while (s > 21 && as) { s -= 10; as--; }
  return s;
}
// Probabilité de dépasser 21 en tirant une carte, parmi les cartes encore inconnues.
function risque(main, connues) {
  const restantes = [];
  for (const c of COULEURS) for (const v of VALEURS) if (!connues.some((k) => k.v === v && k.c === c)) restantes.push({ v, c });
  if (!restantes.length) return 0;
  return restantes.filter((k) => total([...main, k]) > 21).length / restantes.length;
}
function cartes(main, cachees = 0) {
  const l = ["", "", ""];
  main.forEach((k, i) => {
    if (i >= main.length - cachees) { l[0] += A.vi + "┌───┐ " + A.r; l[1] += A.vi + "│▒▒▒│ " + A.r; l[2] += A.vi + "└───┘ " + A.r; return; }
    const rouge = k.c === "♥" || k.c === "♦";
    l[0] += "┌───┐ "; l[1] += "│" + (rouge ? A.ro : A.g) + pad(k.v + k.c, 3) + A.r + "│ "; l[2] += "└───┘ ";
  });
  return l.map((x) => "    " + x).join("\n") + "\n";
}
const pct = (x) => Math.round(x * 100) + " %";

function txtCasino(q) {
  const MISE = 2;
  let jetons = Math.max(0, Math.min(999, parseInt(q.get("jetons") ?? "10", 10) || 0));
  const graine = parseInt(q.get("partie") || "", 10) || Math.floor(Math.random() * 1e9);
  const coups = String(q.get("coups") || "").toLowerCase().replace(/[^tr]/g, "");
  const p = paquet(graine);
  let i = 0;
  const joueur = [p[i++], p[i++]], nova = [p[i++], p[i++]];
  let fini = false, journal = [];
  const lien = (c, j = jetons, g = graine) => `curl -sL "URL/casino?partie=${g}&jetons=${j}&coups=${c}"`;

  let t = "\n" + ligne("═") + centre("♠ ♥  CASINO DE NOVA — BLACKJACK  ♦ ♣", A.vi + A.g) + ligne("═");
  if (jetons < MISE && !coups) {
    return t + couper("NOVA : « Vous n'avez plus assez de jetons. Dans le musée, scannez des œuvres pour en gagner ! »") + "\n" + cmd(lien("", 10, graine), "rejouer avec 10 jetons") ;
  }
  if (total(joueur) === 21) { fini = true; journal.push("BLACKJACK d'entrée !"); }
  let joues = "";
  for (const ch of coups) {
    if (fini) break;
    joues += ch;
    if (ch === "t") {
      const r = risque(joueur, [...joueur, nova[0]]);
      joueur.push(p[i++]);
      journal.push(`Vous tirez ${joueur.at(-1).v}${joueur.at(-1).c} (risque annoncé : ${pct(r)}) → ${total(joueur)}`);
      if (total(joueur) > 21) fini = true;
      if (total(joueur) === 21) { fini = true; journal.push("21 ! Vous restez automatiquement."); }
    } else { fini = true; }
  }
  // Tour de NOVA : elle connaît vos cartes et calcule son risque avant chaque tirage.
  const tj = total(joueur);
  if (fini && tj <= 21) {
    while (true) {
      const tn = total(nova);
      const r = risque(nova, [...nova, ...joueur]);
      let tire = false, raison = "";
      if (tn > tj) raison = `je mène ${tn} à ${tj}, je reste.`;
      else if (tn >= 21) raison = "21, je reste.";
      else if (tn < tj) { tire = true; raison = `je suis derrière (${tn} contre ${tj}), risque ${pct(r)} : je dois tirer.`; }
      else if (r < 0.3) { tire = true; raison = `égalité à ${tn}, risque de seulement ${pct(r)} : je tente.`; }
      else raison = `égalité à ${tn}, risque de ${pct(r)} : trop dangereux, je reste.`;
      journal.push("NOVA : " + raison);
      if (!tire) break;
      nova.push(p[i++]);
      journal.push(`NOVA tire ${nova.at(-1).v}${nova.at(-1).c} → ${total(nova)}`);
      if (total(nova) > 21) break;
    }
  }

  t += A.g + "  NOVA" + A.r + A.d + (fini ? `  (${total(nova)})` : "  (une carte cachée)") + A.r + "\n" + cartes(nova, fini ? 0 : 1);
  t += A.g + "  VOUS" + A.r + `  (${tj})` + "\n" + cartes(joueur);
  t += A.d + `  Mise : ${MISE} jetons · Vos jetons : ${jetons} · Partie n° ${graine}` + A.r + "\n";
  if (journal.length) t += ligne("·") + journal.map((j) => "  " + (j.startsWith("NOVA") ? A.vi : "") + j + A.r).join("\n") + "\n";
  t += ligne();

  if (!fini) {
    const r = risque(joueur, [...joueur, nova[0]]);
    const conseil = r < 0.35 ? "tirer" : r > 0.6 ? "rester" : "c'est risqué, à vous de voir";
    t += `  ${A.vi}Conseil de NOVA :${A.r} si vous tirez, ${A.g}${pct(r)}${A.r} de risque de dépasser 21 → ${conseil}.\n`;
    t += A.d + "  (calcul exact sur les cartes que vous ne voyez pas encore)" + A.r + "\n\n";
    t += cmd(lien(joues + "t"), "TIRER une carte") + cmd(lien(joues + "r"), "RESTER, NOVA joue");
    return t;
  }
  const tn = total(nova);
  let gain = 0, msg;
  if (tj > 21) { gain = -MISE; msg = A.ro + "Vous dépassez 21. NOVA gagne." + A.r; }
  else if (tj === 21 && joueur.length === 2) { gain = MISE * 2; msg = A.ja + A.g + "BLACKJACK ! Vous gagnez " + MISE * 2 + " jetons." + A.r; }
  else if (tn > 21) { gain = MISE; msg = A.ve + "NOVA dépasse 21. Vous gagnez !" + A.r; }
  else if (tj > tn) { gain = MISE; msg = A.ve + `Vous gagnez ${tj} à ${tn} !` + A.r; }
  else if (tj < tn) { gain = -MISE; msg = A.ro + `NOVA gagne ${tn} à ${tj}.` + A.r; }
  else msg = A.ja + "Égalité, mise rendue." + A.r;
  jetons = Math.max(0, jetons + gain);
  t += "  " + msg + `   Jetons : ${jetons}\n`;
  if (jetons >= 25) t += "\n" + centre("★ ★ ★  JACKPOT : VOUS AVEZ FAIT SAUTER LA BANQUE DE NOVA  ★ ★ ★", A.ja + A.g);
  t += "\n" + cmd(lien("", jetons, Math.floor(Math.random() * 1e9)), "nouvelle donne") + cmd("curl -sL URL/salle/D2", "retour au casino");
  return t;
}

// ================================================================== fiches produit Decathlon (caméléon)
// Même idée que dans le jeu : la fiche change de forme selon le produit.
//   technique (vélo) : caractéristiques détaillées, garantie, entretien
//   quotidien (chaussettes) : l'essentiel en 3 points, couleurs, impact CO₂

function txtProduit(nom, q) {
  const d = json(nom === "velo" ? "velo.json" : nom === "chaussettes" ? "chaussettes.json" : "__aucun__");
  if (!d) return `\n  ${A.ro}Produit inconnu : ${nom}${A.r}  (velo ou chaussettes)\n\n`;
  const technique = /gravel|vélo|velo|cycl/i.test(JSON.stringify(d.commercialProductNature || "") + (d.webLabel || ""));
  const niveau = q.get("niveau") || (technique ? "expert" : "debutant");
  const propre = (s) => String(s || "").replace(/<[^>]+>/g, " ").replace(/\s+/g, " ").trim();
  let t = "\n" + ligne("═") + centre(propre(d.webLabel).toUpperCase(), A.ja + A.g);
  t += centre(`${d.brandLabel || ""} · ${(d.commercialProductNature || {}).label || ""} · fiche ${technique ? "TECHNIQUE" : "QUOTIDIEN"} · niveau ${niveau}`, A.d) + ligne("═");
  if (d.catchline) t += couper(propre(d.catchline)) + "\n";
  const fonctions = (d.functionalities || []).map((f) => [propre(f.functionalityTitle), propre(f.functionalityValue)]);
  const couleurs = (d.availableColors || []).flatMap((c) => (c.values || []).map((v) => v.label)).filter(Boolean);
  const co2 = d.climateImpactKgCO2e;

  if (technique) {
    t += A.g + "  CARACTÉRISTIQUES\n" + A.r;
    if (d.communicationWeight) t += "  " + A.cy + pad("Poids", 22) + A.r + d.communicationWeight + "\n";
    if (couleurs.length) t += "  " + A.cy + pad("Coloris", 22) + A.r + couleurs.join(", ") + "\n";
    if (d.guarantee) t += "  " + A.cy + pad("Garantie", 22) + A.r + propre(d.guarantee).slice(0, 54) + "\n";
    t += ligne("·");
    const n = niveau === "expert" ? 8 : 3;
    for (const [titre, val] of fonctions.slice(0, n)) {
      t += "  " + A.cy + "▸ " + A.r + A.g + titre + A.r + "\n" + couper(niveau === "expert" ? val : val.slice(0, 120) + (val.length > 120 ? "..." : ""), 72, "    ");
    }
  } else {
    t += A.g + "  L'ESSENTIEL\n" + A.r;
    if (d.designedFor) t += couper("Pour qui ? " + propre(d.designedFor), 74);
    for (const [titre, val] of fonctions.slice(0, 3)) t += "  " + A.ve + "✓ " + A.r + A.g + titre + A.r + "\n" + couper(val.length > 150 ? val.slice(0, 147) + "..." : val, 72, "    ");
    if (couleurs.length) t += "  " + A.cy + "Couleurs : " + A.r + couleurs.join(" · ") + "\n";
    if (d.communicationWeight) t += "  " + A.cy + "Poids : " + A.r + d.communicationWeight + "\n";
  }
  if (co2 && co2.total) {
    t += ligne("·") + A.g + "  IMPACT CLIMAT  " + A.r + Number(co2.total).toFixed(2) + " kg CO₂e\n";
    const parts = [["Production", co2.production], ["Transport", co2.transport], ["Usage", co2.use], ["Fin de vie", co2.endOfLife]];
    const max = Math.max(...parts.map((x) => Number(x[1]) || 0), 0.0001);
    for (const [k, v] of parts) t += "  " + pad(k, 12) + A.ve + "█".repeat(Math.round(((Number(v) || 0) / max) * 40)) + A.r + " " + (Number(v) || 0).toFixed(2) + "\n";
  }
  t += ligne();
  t += cmd(`curl -sL "URL/produit/${nom}?niveau=${niveau === "expert" ? "debutant" : "expert"}"`, `passer en niveau ${niveau === "expert" ? "débutant" : "expert"}`);
  t += cmd("curl -sL URL/salle/A4", "retour au hall d'entrée");
  return t;
}

// ================================================================== ChronoScan-46 (jumeau numérique IoT)

const SPARK = "▁▂▃▄▅▆▇█";
const spark = (h, min, max, seuil) => h.map((v) => {
  const i = Math.max(0, Math.min(7, Math.round(((v - min) / (max - min)) * 7)));
  return (v >= seuil ? A.ro : "") + SPARK[i] + (v >= seuil ? A.r : "");
}).join("");

function nouveauCapteur(alerte = false) {
  const c = { temp: 23, rad: 0.5, bat: 100, ventilo: 0, hum: 50, sig: -52, rafale: 0, etat: "VEILLE", ht: [], hr: [], journal: [], scans: 0, t: 0 };
  if (alerte) { c.temp = 48.5; c.rad = 135; c.etat = "ALERTE"; c.journal.push("Dépassement simulé"); }
  for (let k = 0; k < 30; k++) pasCapteur(c, !alerte && Math.random() < 0.08);
  if (alerte) { c.temp = 48.5; c.rad = 135; c.etat = "ALERTE"; c.ht.push(c.temp); c.hr.push(c.rad); }
  return c;
}
function pasCapteur(c, scan) {
  c.t += 0.5;
  const bruit = (a) => (Math.random() * 2 - 1) * a;
  if (scan && c.etat !== "ALERTE") { c.rafale = 2.5; c.scans++; c.bat -= 3; c.journal.push(`Scan d'une œuvre (n° ${c.scans})`); }
  c.rafale = Math.max(0, c.rafale - 0.5);
  if (c.etat === "ALERTE") {
    c.temp += (23 - c.temp) * 0.14 + bruit(0.12); c.rad += (0.5 - c.rad) * 0.14 + bruit(0.35); c.bat -= 0.5;
    if (c.temp <= 36 && c.rad <= 65) { c.etat = "VEILLE"; c.journal.push("Retour en zone sûre"); }
  } else if (c.rafale > 0) {
    c.temp += (40.5 - c.temp) * 0.42 + bruit(0.12); c.rad += (78 - c.rad) * 0.46 + bruit(0.35); c.etat = "SCAN"; c.bat -= 0.9;
  } else {
    c.temp += (23 - c.temp) * 0.06 + bruit(0.12); c.rad += (0.5 - c.rad) * 0.075 + bruit(0.35);
    if (c.etat === "SCAN") c.etat = "VEILLE";
    c.bat += c.temp < 30 ? 0.25 : -0.02;
  }
  c.temp = Math.max(18, Math.min(55, c.temp)); c.rad = Math.max(0.2, Math.min(150, c.rad)); c.bat = Math.max(0, Math.min(100, c.bat));
  if (c.etat !== "ALERTE" && (c.temp >= 43 || c.rad >= 100)) { c.etat = "ALERTE"; c.journal.push("Alerte seuil : refroidissement et blindage EM"); }
  const cv = c.etat === "ALERTE" ? 7200 : c.temp > 28 ? 1200 + ((Math.min(c.temp, 43) - 28) / 15) * 4800 : 0;
  c.ventilo = Math.max(0, c.ventilo + (cv - c.ventilo) * 0.35); if (cv === 0 && c.ventilo < 60) c.ventilo = 0;
  c.hum += (50 + 4 * Math.sin(c.t / 25) - c.hum) * 0.08 + bruit(0.2);
  c.sig += (-52 - c.sig) * 0.3 + bruit(1.5) - (c.etat === "ALERTE" ? 2 : 0);
  c.ht.push(c.temp); c.hr.push(c.rad);
  if (c.ht.length > 30) { c.ht.shift(); c.hr.shift(); }
  if (c.journal.length > 5) c.journal.splice(0, c.journal.length - 5);
}
function txtCapteur(c, titre = true) {
  const coulEtat = c.etat === "ALERTE" ? A.ro + A.g : c.etat === "SCAN" ? A.ja + A.g : A.ve;
  let t = "";
  if (titre) t += "\n" + ligne("═") + centre("CHRONOSCAN-46 — JUMEAU NUMÉRIQUE DU PISTOLET-SCANNER", A.cy + A.g) + ligne("═");
  t += "  État : " + coulEtat + pad(c.etat, 8) + A.r + A.d + `   ${new Date().toLocaleTimeString("fr-FR", { timeZone: "Europe/Paris" })} · 1 mesure / 0,5 s` + A.r + "\n" + ligne("·");
  const val = (v, s, u, dec = 1) => (v >= s ? A.ro + A.g : A.g) + v.toFixed(dec).padStart(6) + " " + u + A.r;
  t += "  " + pad("Température", 14) + val(c.temp, 43, "°C ") + "  " + spark(c.ht, 15, 55, 43) + A.d + "  seuil 43 °C" + A.r + "\n";
  t += "  " + pad("Rayonnement", 14) + val(c.rad, 100, "µT ") + "  " + spark(c.hr, 0, 150, 100) + A.d + "  seuil 100 µT" + A.r + "\n";
  t += ligne("·");
  const barre = (x) => (x <= 20 ? A.ro : A.ve) + "█".repeat(Math.round(x / 5)) + A.r + A.d + "░".repeat(20 - Math.round(x / 5)) + A.r;
  t += "  " + pad("Batterie", 14) + barre(c.bat) + " " + Math.round(c.bat) + " %\n";
  t += "  " + pad("Ventilateur", 14) + (c.ventilo <= 0 ? "arrêt" : Math.round(c.ventilo) + " tr/min") + "\n";
  t += "  " + pad("Humidité", 14) + c.hum.toFixed(0) + " %HR" + A.d + "  (conservation : 40–60 %)" + A.r + "\n";
  t += "  " + pad("Liaison radio", 14) + Math.round(c.sig) + " dBm\n";
  t += "  " + pad("Scans", 14) + c.scans + "\n";
  if (c.etat === "ALERTE") t += "\n" + centre(" ⚠  SEUIL CRITIQUE DÉPASSÉ — REFROIDISSEMENT ET BLINDAGE EM ACTIFS  ⚠ ", A.ro + A.g);
  t += ligne("·") + A.g + "  Journal\n" + A.r + (c.journal.length ? c.journal.map((j) => A.d + "  · " + j + A.r).join("\n") : A.d + "  ·" + A.r) + "\n";
  t += A.d + "  Seuils : 43 °C (IEC 60601-2-37) · 100 µT (ICNIRP)" + A.r + "\n";
  return t;
}
function txtScanner(q) {
  const c = nouveauCapteur(q.has("depassement"));
  return txtCapteur(c) + ligne() + cmd("curl -sN URL/scanner/direct", "mesures en direct pendant 20 s (-N : sans mémoire tampon)")
    + cmd("curl -sL \"URL/scanner?depassement\"", "simuler un dépassement de seuil") + cmd("curl -sL URL/api/capteur", "les mêmes mesures en JSON");
}
function jsonCapteur(q) {
  const c = nouveauCapteur(q.has("depassement"));
  return { appareil: "ChronoScan-46", etat: c.etat, temperature_c: +c.temp.toFixed(1), rayonnement_ut: +c.rad.toFixed(1), batterie_pct: Math.round(c.bat),
    ventilateur_trmin: Math.round(c.ventilo), humidite_pct: +c.hum.toFixed(1), signal_dbm: Math.round(c.sig), scans: c.scans,
    historique_temperature: c.ht.map((v) => +v.toFixed(1)), historique_rayonnement: c.hr.map((v) => +v.toFixed(1)), journal: c.journal,
    seuils: { temperature_c: 43, rayonnement_ut: 100 } };
}
// Flux : une image par 0,5 s pendant 20 s (curl -N). En mode brut, pas d'effacement d'écran.
function scannerDirect(res, finir, brut) {
  const c = nouveauCapteur();
  let n = 0;
  const image = () => {
    pasCapteur(c, n === 4 || n === 14 || n === 22 || (n > 24 && Math.random() < 0.12));
    if (n === 30) { c.temp = 48.5; c.rad = 135; c.etat = "ALERTE"; c.journal.push("Dépassement simulé (démonstration)"); }
    const t = (brut ? "\n" : "\x1b[2J\x1b[H") + txtCapteur(c) + A.d + `  Image ${n + 1}/40 — Ctrl+C pour arrêter` + A.r + "\n";
    res.write(finir(t));
    if (++n >= 40) { clearInterval(minuterie); res.end(finir("\n  Fin du direct.  Rejouer : curl -sN URL/scanner/direct\n\n")); }
  };
  const minuterie = setInterval(image, 500);
  res.on("close", () => clearInterval(minuterie));
  image();
}

// ================================================================== aide

function txtAide() {
  let t = "\n" + centre("AIDE — LE MUSÉE EN LIGNE DE COMMANDE", A.ja + A.g) + ligne();
  const groupes = [
    ["VISITE", [["curl -sL URL/visite", "le plan du musée"], ["curl -sL URL/salle/A4", "entrer dans une salle (A1 à D4), puis suivre les portes"],
      ["curl -sL URL/oeuvres", "toutes les inventions, par année"], ["curl -sL URL/oeuvre/chat_tartine", "la fiche d'une œuvre"]]],
    ["JOUER", [["curl -sL URL/casino", "blackjack contre NOVA, l'IA qui explique ses choix"],
      ["curl -sL URL/classement", "classements de la Nuit au musée"], ["curl -sL -d \"pseudo=Moi&score=42\" URL/api/scores", "inscrire un score"]]],
    ["DÉFIS", [["curl -sL URL/produit/velo", "fiche produit caméléon (Decathlon)"], ["curl -sN URL/scanner/direct", "jumeau numérique IoT en direct"]]],
  ];
  for (const [g, l] of groupes) { t += A.g + "  " + g + "\n" + A.r; for (const [c, d] of l) t += cmd(c, d); }
  t += ligne() + A.g + "  ACCESSIBILITÉ\n" + A.r;
  t += couper("Ajoutez ?brut à n'importe quelle adresse pour enlever les couleurs (lecteurs d'écran, terminaux sans couleurs, copier-coller, fichiers). Toutes les pages tiennent dans 80 colonnes.");
  t += cmd("curl -sL \"URL/salle/A4?brut\"");
  return t + ligne();
}

// ================================================================== routeur

function routeCurl(p, q) {
  const morceaux = p.split("/").filter(Boolean);
  switch (morceaux[0]) {
    case "aide": return txtAide();
    case "visite": case "plan": return txtVisite();
    case "salle": return txtSalle(morceaux[1]);
    case "sortie": return txtSortie();
    case "casino": return txtCasino(q);
    case "produit": return txtProduit(morceaux[1], q);
    case "scanner": return morceaux[1] ? null : txtScanner(q);
    default: return null;
  }
}

module.exports = { routeCurl, scannerDirect, jsonCapteur };
