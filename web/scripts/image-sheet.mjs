// Planche de contrôle des images : une page à ouvrir dans le navigateur, qui
// montre toutes les images de chaque personnage côte à côte.
//
//   npm run images:sheet   →  web/review/planche-images.html (non publiée)
//
// Dans la page : toucher une image la marque « mauvaise » (autre personnage,
// image floue, hors sujet…). Cocher « Fiche vérifiée » quand tout est bon.
// Les choix restent enregistrés dans le navigateur. Le bouton « Copier la
// liste » donne le texte à recopier dans WRONG_IMAGES (clean-catalogue.mjs).
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const characters = JSON.parse(readFileSync(join(root, "data", "characters.json"), "utf8"));
const data = characters
  .map((c) => ({ id: c.id, nom: c.nom, anime: c.animeName, images: [...new Set([c.imagePath, ...(c.images ?? [])].filter(Boolean))] }))
  .sort((a, b) => a.anime.localeCompare(b.anime) || a.nom.localeCompare(b.nom));

const html = `<!doctype html>
<html lang="fr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Contrôle des images · OTADEX</title>
<style>
body{margin:0;background:#0d0d14;color:#f0f0f8;font:15px/1.5 system-ui,sans-serif}
header{position:sticky;top:0;z-index:2;background:#151521;border-bottom:1px solid #2a2a40;padding:12px 16px;display:flex;flex-wrap:wrap;gap:10px;align-items:center}
h1{font-size:18px;margin:0 12px 0 0}
select,button{font:inherit;color:inherit;background:#22223a;border:1px solid #2a2a40;border-radius:10px;padding:8px 12px}
button.primary{background:#ff6500;border-color:#ff6500;color:#fff;font-weight:700}
#stats{color:#a0a0bc}
.help{color:#a0a0bc;padding:12px 16px;margin:0}
.char{border-bottom:1px solid #2a2a40;padding:14px 16px}
.char.done{opacity:.55}
.char h2{font-size:16px;margin:0 0 8px;display:flex;gap:12px;align-items:center;flex-wrap:wrap}
.char h2 small{color:#a0a0bc;font-weight:400}
.char label{font-size:13px;color:#a0a0bc;margin-left:auto}
.row{display:flex;gap:8px;overflow-x:auto;padding-bottom:4px}
.row figure{margin:0;flex:none;position:relative;cursor:pointer}
.row img{display:block;height:200px;width:150px;object-fit:contain;border-radius:8px;border:3px solid transparent;background:#22223a}
.row figure.bad img{border-color:#ff3b3b;filter:grayscale(.6)}
.row figure.bad::after{content:"✖ mauvaise";position:absolute;left:6px;top:6px;background:#ff3b3b;color:#fff;font-size:12px;font-weight:700;padding:2px 6px;border-radius:6px}
.row figcaption{font-size:11px;color:#a0a0bc;max-width:180px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
textarea{width:calc(100% - 32px);margin:12px 16px;height:140px;background:#151521;color:#f0f0f8;border:1px solid #2a2a40;border-radius:10px;font:13px monospace}
</style>
</head>
<body>
<header>
  <h1>Contrôle des images</h1>
  <select id="anime"><option value="">Tous les animés</option></select>
  <span id="stats"></span>
  <button id="copy" class="primary" type="button">Copier la liste des mauvaises images</button>
</header>
<p class="help">Touche une image qui ne montre pas le bon personnage (ou qui est floue, recadrée de travers, hors sujet) : elle passe en rouge. Coche « Fiche vérifiée » quand toutes les images d'un personnage sont bonnes. Tes choix restent enregistrés dans ce navigateur.</p>
<main id="list"></main>
<textarea id="out" readonly placeholder="La liste apparaîtra ici après « Copier »."></textarea>
<script>
const DATA = ${JSON.stringify(data)};
const KEY = "otadex_controle_images";
const state = JSON.parse(localStorage.getItem(KEY) || '{"bad":{},"done":{}}');
const save = () => { localStorage.setItem(KEY, JSON.stringify(state)); stats(); };
const file = (u) => decodeURIComponent(u.split("/").pop());
const list = document.getElementById("list");
const pick = document.getElementById("anime");
[...new Set(DATA.map((c) => c.anime))].forEach((a) => pick.add(new Option(a, a)));

function render() {
  list.textContent = "";
  for (const c of DATA.filter((c) => !pick.value || c.anime === pick.value)) {
    const box = document.createElement("section");
    box.className = "char" + (state.done[c.id] ? " done" : "");
    const h = document.createElement("h2");
    h.innerHTML = "<span></span><small></small><label><input type=checkbox> Fiche vérifiée</label>";
    h.children[0].textContent = c.nom;
    h.children[1].textContent = c.anime + " · " + c.images.length + " image(s)";
    const check = h.querySelector("input");
    check.checked = !!state.done[c.id];
    check.onchange = () => { state.done[c.id] = check.checked || undefined; box.classList.toggle("done", check.checked); save(); };
    const row = document.createElement("div");
    row.className = "row";
    for (const u of c.images) {
      const f = document.createElement("figure");
      const bad = state.bad[c.id] || [];
      if (bad.includes(file(u))) f.classList.add("bad");
      f.innerHTML = "<img loading=lazy alt=''><figcaption></figcaption>";
      f.querySelector("img").src = u;
      f.querySelector("figcaption").textContent = file(u);
      f.onclick = () => {
        const set = new Set(state.bad[c.id] || []);
        set.has(file(u)) ? set.delete(file(u)) : set.add(file(u));
        state.bad[c.id] = set.size ? [...set] : undefined;
        f.classList.toggle("bad");
        save();
      };
      row.append(f);
    }
    box.append(h, row);
    list.append(box);
  }
}
function stats() {
  const done = Object.values(state.done).filter(Boolean).length;
  const bad = Object.values(state.bad).filter(Boolean).reduce((n, l) => n + l.length, 0);
  document.getElementById("stats").textContent = done + " / " + DATA.length + " fiches vérifiées · " + bad + " mauvaise(s) image(s)";
}
document.getElementById("copy").onclick = async () => {
  const out = Object.fromEntries(Object.entries(state.bad).filter(([, l]) => l && l.length));
  const text = JSON.stringify(out, null, 2);
  document.getElementById("out").value = text;
  try { await navigator.clipboard.writeText(text); } catch {}
};
pick.onchange = render;
render();
stats();
</script>
</body>
</html>
`;

mkdirSync(join(root, "review"), { recursive: true });
const out = join(root, "review", "planche-images.html");
writeFileSync(out, html);
console.log(`Planche : ${out} (${data.length} personnages, ${data.reduce((n, c) => n + c.images.length, 0)} images)`);
