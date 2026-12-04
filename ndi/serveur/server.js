// Serveur du Musée des inventions 2026–2046
// - Classement en ligne du mode « Nuit au musée » (API JSON pour le jeu Godot)
// - Page web des classements
// - Version terminal pour curl (texte sur 80 colonnes, couleurs ANSI)
// - Sert aussi le jeu exporté pour le Web (dossier ./public) s'il est présent
//
// Lancer : node server.js        (aucune dépendance à installer)
// Port   : variable d'environnement PORT (3000 par défaut)

const http = require("http");
const fs = require("fs");
const path = require("path");
const { routeCurl, scannerDirect, jsonCapteur } = require("./curl.js");

const PORT = process.env.PORT || 3010;
const FICHIER_SCORES = process.env.FICHIER_SCORES || path.join(__dirname, "scores.json");
const DOSSIER_JEU = path.join(__dirname, "public");
const FICHIER_OEUVRES = [path.join(__dirname, "innovations.json"), path.join(__dirname, "..", "json", "innovations.json")]
  .find((f) => fs.existsSync(f));

// ------------------------------------------------------------------ données

let scores = [];
try { scores = JSON.parse(fs.readFileSync(FICHIER_SCORES, "utf8")); } catch { scores = []; }
function sauver() { fs.writeFile(FICHIER_SCORES, JSON.stringify(scores), () => {}); }

function oeuvres() {
  try { return JSON.parse(fs.readFileSync(FICHIER_OEUVRES, "utf8")).innovations || []; } catch { return []; }
}

const entier = (v, min, max) => Math.max(min, Math.min(max, Math.round(Number(v) || 0)));

function nettoyer(d) {
  const pseudo = String(d.pseudo || "Visiteur").replace(/[^\p{L}\p{N} _.-]/gu, "").trim().slice(0, 16) || "Visiteur";
  return {
    pseudo,
    score: entier(d.score, -9999, 99999),
    portes: entier(d.portes, 0, 9999),
    differentes: entier(d.differentes, 0, 999),
    temps: entier(d.temps, 0, 3600),
    clics: entier(d.clics, 0, 99999),
    oeuvres: entier(d.oeuvres, 0, 999),
    combo: entier(d.combo, 1, 99),
    murs: entier(d.murs, 0, 99),
    secrets: entier(d.secrets, 0, 99),
    sortie: d.sortie === true || d.sortie === "true" || d.sortie === "1",
    date: new Date().toISOString(),
  };
}

const CLASSEMENTS = {
  score: { titre: "Meilleur score", tri: (a, b) => b.score - a.score, filtre: () => true, val: (s) => `${s.score} pts` },
  portes: { titre: "Le plus de portes", tri: (a, b) => b.portes - a.portes, filtre: () => true, val: (s) => `${s.portes} portes` },
  temps: { titre: "Sortie la plus rapide", tri: (a, b) => a.temps - b.temps, filtre: (s) => s.sortie, val: (s) => mmss(s.temps) },
  clics: { titre: "Sortie avec le moins de clics", tri: (a, b) => a.clics - b.clics, filtre: (s) => s.sortie, val: (s) => `${s.clics} clics` },
  secrets: { titre: "Chasseurs de secrets", tri: (a, b) => b.secrets - a.secrets || b.score - a.score, filtre: (s) => s.secrets > 0, val: (s) => `${s.secrets}/6 secrets` },
};

function classement(tri = "score", limite = 10) {
  const c = CLASSEMENTS[tri] || CLASSEMENTS.score;
  return scores.filter(c.filtre).sort(c.tri).slice(0, limite);
}

function mmss(t) { return `${String(Math.floor(t / 60)).padStart(2, "0")}:${String(t % 60).padStart(2, "0")}`; }

// ------------------------------------------------------------------ version terminal (curl)

const A = { r: "\x1b[0m", g: "\x1b[1m", d: "\x1b[2m", vi: "\x1b[35m", cy: "\x1b[36m", ja: "\x1b[33m", ve: "\x1b[32m", ro: "\x1b[31m" };
const L = 80;
const ligne = (c = "─") => A.d + c.repeat(L) + A.r + "\n";
const centre = (t, couleur = "") => {
  const n = [...t].length;
  return " ".repeat(Math.max(0, Math.floor((L - n) / 2))) + couleur + t + A.r + "\n";
};
const pad = (t, n) => { const s = String(t); const k = [...s].length; return k >= n ? [...s].slice(0, n).join("") : s + " ".repeat(n - k); };
function couper(texte, largeur = 76, retrait = "  ") {
  const mots = String(texte).split(/\s+/); const out = []; let l = "";
  for (const m of mots) { if ((l + " " + m).trim().length > largeur) { out.push(l); l = m; } else l = (l + " " + m).trim(); }
  if (l) out.push(l);
  return out.map((x) => retrait + x).join("\n") + "\n";
}

const LOGO = [
  "  __  __ _   _ ___ ___ ___   ___ ___  ___ ___     ___ ___  _ _   __  ",
  " |  \\/  | | | / __| __| __| |_  )  \\|_  ) __|___|_  )  \\| | | / /  ",
  " | |\\/| | |_| \\__ \\ _|| _|   / / () |/ // _ \\___|/ / () |_  _/ _ \\ ",
  " |_|  |_|\\___/|___/___|___| /___\\__//___\\___/   /___\\__/  |_|\\___/ ",
];

function txtAccueil() {
  let t = "\n";
  LOGO.forEach((l, i) => { t += centre(l, [A.vi, A.cy, A.vi, A.cy][i] + A.g); });
  t += "\n" + centre("LE MUSÉE DES INVENTIONS 2026 – 2046", A.ja + A.g);
  t += ligne();
  t += couper("Un musée en 3D où chaque salle présente les inventions des vingt prochaines années : salle du temps, trous blancs, sphère de Dyson, chaussettes jumelles...");
  t += couper("La nuit, les inventions se dérèglent : le mode « Nuit au musée » vous donne 3 minutes pour franchir un maximum de portes piégées.");
  t += couper("Ici, tout le musée se visite depuis votre terminal : les salles, les œuvres, le casino, les produits et le scanner connecté.");
  t += ligne();
  t += A.g + "  COMMANDES\n" + A.r;
  const cmd = [
    ["curl -sL URL/visite", "visiter le musée salle par salle (plan ASCII)"],
    ["curl -sL URL/casino", "blackjack contre NOVA, l'IA croupière"],
    ["curl -sN URL/scanner/direct", "le ChronoScan-46 (jumeau numérique) en direct"],
    ["curl -sL URL/aide", "toutes les commandes (et le mode ?brut sans couleurs)"],
    ["curl -sL URL/oeuvres", "toutes les inventions, par année"],
    ["curl -sL URL/classement", "les classements de la Nuit au musée"],
  ];
  for (const [c, d] of cmd) t += "  " + A.cy + c + A.r + "\n      " + A.d + d + A.r + "\n";
  t += ligne();
  return t;
}

function txtOeuvres() {
  const annee = (o) => Number((String(o.periode || "").match(/20[2-4]\d/) || ["0"])[0]);
  const liste = oeuvres().filter((o) => annee(o) >= 2026 && annee(o) <= 2046).sort((a, b) => annee(a) - annee(b));
  let t = "\n" + centre("LES INVENTIONS DU MUSÉE", A.ja + A.g) + ligne();
  t += A.g + "  " + pad("ANNÉE", 8) + pad("INVENTION", 42) + pad("ID (pour /oeuvre/...)", 28) + A.r + "\n" + ligne("·");
  for (const o of liste) t += "  " + A.cy + pad(annee(o), 8) + A.r + pad(o.nom, 42) + A.d + pad(o.id, 28) + A.r + "\n";
  t += ligne() + `  ${liste.length} inventions.  Détail : curl -sL URL/oeuvre/<id>\n`;
  return t;
}

function txtOeuvre(id) {
  const o = oeuvres().find((x) => x.id === id);
  if (!o) return `\n  ${A.ro}Œuvre inconnue : ${id}${A.r}\n  Liste : curl -sL URL/oeuvres\n`;
  let t = "\n" + ligne("═") + centre(String(o.nom).toUpperCase(), A.ja + A.g) + ligne("═");
  for (const [k, v] of [["Période", o.periode], ["Statut", o.statut], ["Catégorie", o.categorie], ["Inventeur", o.inventeur]]) {
    if (v) t += "  " + A.cy + pad(k, 12) + A.r + v + "\n";
  }
  t += ligne("·") + couper(o.description || "") + ligne();
  return t;
}

function txtClassement(tri) {
  const tris = tri ? [tri] : Object.keys(CLASSEMENTS);
  let t = "\n" + centre("NUIT AU MUSÉE — CLASSEMENTS", A.vi + A.g) + centre(`${scores.length} parties enregistrées`, A.d);
  for (const k of tris) {
    const c = CLASSEMENTS[k]; if (!c) continue;
    const top = classement(k, tri ? 10 : 5);
    t += ligne() + A.g + "  " + c.titre.toUpperCase() + A.r + A.d + `   /classement/${k}` + A.r + "\n";
    if (!top.length) { t += A.d + "  Personne pour l'instant. À vous de jouer !\n" + A.r; continue; }
    const max = Math.max(...top.map((s) => Math.abs(k === "temps" ? 180 - s.temps : k === "clics" ? 200 - s.clics : s[k] ?? s.score)), 1);
    top.forEach((s, i) => {
      const brut = k === "temps" ? 180 - s.temps : k === "clics" ? 200 - s.clics : (s[k] ?? s.score);
      const barre = "█".repeat(Math.max(1, Math.round((Math.max(brut, 0) / max) * 24)));
      const coul = i === 0 ? A.ja : i === 1 ? A.cy : i === 2 ? A.vi : "";
      t += `  ${coul}${pad(i + 1 + ".", 4)}${pad(s.pseudo, 17)}${A.r}${pad(c.val(s), 16)}${coul}${barre}${A.r}\n`;
    });
  }
  return t + ligne() + A.d + "  Un seul classement : /classement/score, portes, temps, clics ou secrets\n" + A.r;
}

// ------------------------------------------------------------------ version web

function htmlClassement() {
  const blocs = Object.entries(CLASSEMENTS).map(([k, c]) => {
    const lignes = classement(k, 10).map((s, i) => `<tr><td>${i + 1}</td><td>${echap(s.pseudo)}</td><td>${c.val(s)}</td><td>${s.portes}</td><td>${mmss(s.temps)}</td></tr>`).join("") ||
      `<tr><td colspan="5">Personne pour l'instant.</td></tr>`;
    return `<section><h2>${c.titre}</h2><table><tr><th>#</th><th>Pseudo</th><th>Valeur</th><th>Portes</th><th>Temps</th></tr>${lignes}</table></section>`;
  }).join("");
  return `<!doctype html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="10"><title>Nuit au musée — classements</title>
<style>body{background:#0d0718;color:#eee;font-family:system-ui,sans-serif;margin:0;padding:24px}h1{color:#c9a7ff;text-align:center}
main{display:grid;grid-template-columns:repeat(auto-fit,minmax(320px,1fr));gap:18px;max-width:1200px;margin:auto}
section{background:#1b1030;border:2px solid #7b55d6;border-radius:12px;padding:14px}h2{color:#ffd166;margin-top:0;font-size:1.1em}
table{width:100%;border-collapse:collapse}td,th{padding:4px 6px;text-align:left}tr:nth-child(2){color:#ffd166;font-weight:bold}
th{color:#9fe7ff;border-bottom:1px solid #444}p{text-align:center;color:#aaa}a{color:#9fe7ff}</style></head>
<body><h1>NUIT AU MUSÉE — CLASSEMENTS</h1><p>${scores.length} parties enregistrées · mise à jour toutes les 10 s · <a href="/">jouer</a></p><main>${blocs}</main></body></html>`;
}
const echap = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

// ------------------------------------------------------------------ HTTP

const MIME = { ".html": "text/html; charset=utf-8", ".js": "text/javascript", ".wasm": "application/wasm", ".pck": "application/octet-stream",
  ".png": "image/png", ".svg": "image/svg+xml", ".ico": "image/x-icon", ".json": "application/json", ".css": "text/css" };

function estTerminal(req) {
  const ua = String(req.headers["user-agent"] || "").toLowerCase();
  const accept = String(req.headers.accept || "");
  return /curl|wget|httpie|powershell/.test(ua) || !accept.includes("text/html");
}

function envoyer(res, code, corps, type) {
  res.writeHead(code, { "Content-Type": type, "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "Content-Type",
    "Access-Control-Allow-Methods": "GET,POST,OPTIONS", "Cache-Control": "no-store" });
  res.end(corps);
}
// ?brut : sans couleurs ANSI (accessibilité, terminaux sans couleurs, redirection vers un fichier)
const finition = (t, url, brut) => { t = t.replaceAll("URL", url); return brut ? t.replace(/\x1b\[[0-9;]*[A-Za-z]/g, "") : t; };
const texte = (res, t, url) => envoyer(res, 200, finition(t, url, res.brut), "text/plain; charset=utf-8");
const json = (res, o, code = 200) => envoyer(res, code, JSON.stringify(o), "application/json; charset=utf-8");

function lireCorps(req) {
  return new Promise((ok) => {
    let b = ""; req.on("data", (c) => { b += c; if (b.length > 10000) req.destroy(); });
    req.on("end", () => {
      try { ok(JSON.parse(b)); } catch { ok(Object.fromEntries(new URLSearchParams(b))); }
    });
  });
}

function fichierStatique(res, chemin) {
  const f = path.normalize(path.join(DOSSIER_JEU, chemin));
  if (!f.startsWith(DOSSIER_JEU) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) return false;
  res.writeHead(200, { "Content-Type": MIME[path.extname(f)] || "application/octet-stream",
    "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp" });
  fs.createReadStream(f).pipe(res);
  return true;
}

http.createServer(async (req, res) => {
  const u = new URL(req.url, "http://x");
  const base = `${req.headers["x-forwarded-proto"] || "http"}://${req.headers.host}`;
  const p = decodeURIComponent(u.pathname);
  res.brut = u.searchParams.has("brut");
  try {
    if (req.method === "OPTIONS") return envoyer(res, 204, "", "text/plain");
    // ---- API du jeu
    if (p === "/api/scores" && req.method === "POST") {
      const s = nettoyer(await lireCorps(req));
      scores.push(s); sauver();
      const rang = classement("score", 1e9).indexOf(s) + 1;
      return estTerminal(req) && !String(req.headers["content-type"] || "").includes("json")
        ? texte(res, `\n  ${A.ve}Score enregistré !${A.r} ${s.pseudo} : ${s.score} pts — ${rang}e sur ${scores.length}.\n  Voir : curl -sL URL/classement\n\n`, base)
        : json(res, { ok: true, rang, total: scores.length });
    }
    if (p === "/api/scores") return json(res, { scores: classement(u.searchParams.get("tri") || "score", entier(u.searchParams.get("limite") || 10, 1, 100)) });
    // ---- classements
    if (p === "/classement" || p.startsWith("/classement/")) {
      const tri = p.split("/")[2];
      return estTerminal(req) ? texte(res, txtClassement(tri), base) : envoyer(res, 200, htmlClassement(), "text/html; charset=utf-8");
    }
    // ---- œuvres (terminal)
    if (p === "/oeuvres") return estTerminal(req) ? texte(res, txtOeuvres(), base) : json(res, oeuvres());
    if (p.startsWith("/oeuvre/")) return texte(res, txtOeuvre(p.split("/")[2]), base);
    // ---- version terminal : visite, casino, produits, ChronoScan
    if (p === "/api/capteur") return json(res, jsonCapteur(u.searchParams));
    if (p === "/scanner/direct") {
      res.writeHead(200, { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store", "X-Accel-Buffering": "no", "Access-Control-Allow-Origin": "*" });
      return scannerDirect(res, (t) => finition(t, base, res.brut), res.brut);
    }
    const page = routeCurl(p, u.searchParams);
    if (page !== null) return texte(res, page, base);
    // ---- accueil
    if (p === "/" && estTerminal(req)) return texte(res, txtAccueil(), base);
    if (p === "/" ? (fichierStatique(res, "index.html") || fichierStatique(res, "project.html")) : fichierStatique(res, p)) return;
    if (p === "/") return envoyer(res, 200, `<!doctype html><meta charset="utf-8"><title>Musée 2026–2046</title><body style="background:#0d0718;color:#eee;font-family:sans-serif;text-align:center;padding:60px"><h1>Musée des inventions 2026–2046</h1><p>Le jeu n'est pas encore déposé dans <code>serveur/public</code>.</p><p><a style="color:#9fe7ff" href="/classement">Voir les classements</a></p>`, "text/html; charset=utf-8");
    return estTerminal(req) ? envoyer(res, 404, `\n  Page inconnue. Essayez : curl -sL ${base}/\n\n`, "text/plain; charset=utf-8") : envoyer(res, 404, "Page inconnue", "text/plain; charset=utf-8");
  } catch (e) {
    console.error(e);
    envoyer(res, 500, "Erreur du serveur", "text/plain; charset=utf-8");
  }
}).listen(PORT, () => console.log(`Musée : http://localhost:${PORT}  (classement : /classement)`));
