// Nettoyage des fiches personnages (itération 0 du plan qualité).
//
// Une seule logique, utilisée à deux endroits :
//   - `npm run clean` (et `npm run sync`) : nettoie web/data/characters.json ;
//   - `scripts/clean_firestore.js` : applique les mêmes corrections dans Firestore,
//     ce qui corrige aussi l'application.
//
// Règles (prudentes : on retire ce qui est faux ou non vérifié, on n'invente rien) :
//   1. Notes de travail visibles : « Non listée dans nos sources », « source
//      unique », « Statut : Voir œuvre »… La valeur est retirée, ou seule la note
//      entre parenthèses est retirée quand le reste est une vraie information.
//   2. Citations : aucune n'a de source (épisode ou chapitre). Toutes sont
//      retirées et gardées dans data/citations-retirees.json pour être remises
//      une fois sourcées.
//   3. Images d'un autre personnage, repérées à la main (liste WRONG_IMAGES).
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

/** Fichiers qui montrent un autre personnage que celui de la fiche. */
export const WRONG_IMAGES = {
  "mha-dabi": ["mha_dabi3.jpeg", "mha_dabi4.jpeg"], // All Might
  "mha-shoto-todoroki": ["mha_shot5.jpeg"], // Tenya Ida en costume
};

// Valeur entière à retirer : il n'y a pas d'information derrière la note.
// (Pas de \b après « é » : en JavaScript, « é » n'est pas une lettre pour \b.)
export const EMPTY = /^(non (listée?s?|précisée?|confirmée?|vérifiée?)(?=$|[\s(,.—-])|n\/a(?=$|[\s—-]))|nos sources|source unique|non recoupée|selon une source|selon certaines sources|non officiel/i;
// Note entre parenthèses à retirer, la valeur reste.
export const NOTE = /\s*\((?:source ?:[^)]*|[^)]*certaines sources[^)]*|détails ?: non listés? dans nos sources|[^)]*selon (?:Epicstream|MacMyths|TVmaze|Attack of the Fanboy)[^)]*)\)/gi;
// Anecdote qui parle des sources au lieu du personnage.
export const SOURCE_TALK = /nos sources|une seule source|selon une source|une autre source|les sources (divergent|donnent)|la source consultée|selon les sources|dans les sources/i;
// Mention de site en fin de phrase : « … selon Epicstream ».
export const SITE_NOTE = /\s+selon (Epicstream|MacMyths|TVmaze|Attack of the Fanboy|Fandom|MyAnimeList|MAL)\s*$/i;
export const PLACEHOLDER = /\s*—\s*Statut\s*:\s*Voir œuvre/gi;

const TEXT_FIELDS = ["age", "dateNaissance", "voixAnglaise", "voixJaponaise", "voixFrancaise", "nationalite", "sexe", "taille", "groupeSanguin"];

const fileOf = (url) => decodeURIComponent(url.split("/").pop() ?? "");

/** Renvoie la fiche corrigée, la liste des changements et les champs à supprimer. */
export function cleanCharacter(c) {
  const out = structuredClone(c);
  const changes = [];
  const removed = [];

  for (const k of ["rang", "statut"]) {
    if (typeof out[k] !== "string") continue;
    const v = out[k].replace(PLACEHOLDER, "").trim();
    if (v !== out[k]) {
      changes.push(`${k} : « ${out[k]} » → « ${v} »`);
      out[k] = v;
    }
  }

  for (const k of TEXT_FIELDS) {
    if (typeof out[k] !== "string") continue;
    const v = out[k].replace(NOTE, "").replace(SITE_NOTE, "").replace(/\s+selon les sources/gi, "").trim();
    // Testé après le retrait des notes entre parenthèses : « 15 ans (16 ans selon
    // certaines sources) » garde « 15 ans », « 31 ans selon certaines sources » part.
    if (EMPTY.test(v) || /\bnon précisée?$/i.test(v)) {
      changes.push(`${k} retiré : « ${out[k]} »`);
      delete out[k];
      removed.push(k);
      continue;
    }
    if (v !== out[k]) {
      changes.push(`${k} : « ${out[k]} » → « ${v} »`);
      out[k] = v;
    }
  }

  if (Array.isArray(out.trivia)) {
    const kept = [];
    for (const t of out.trivia) {
      if (typeof t !== "string") { kept.push(t); continue; }
      if (SOURCE_TALK.test(t)) { changes.push(`anecdote retirée : « ${t} »`); continue; }
      const v = t.replace(NOTE, "").replace(SITE_NOTE, "").trim();
      if (v !== t) changes.push(`anecdote : « ${t} » → « ${v} »`);
      kept.push(v);
    }
    out.trivia = kept;
  }

  if (Array.isArray(out.pouvoirs)) {
    out.pouvoirs = out.pouvoirs.map((p) => {
      const v = typeof p === "string" ? p.replace(NOTE, "").trim() : p;
      if (v !== p) changes.push(`pouvoir : « ${p} » → « ${v} »`);
      return v;
    });
  }

  const citations = Array.isArray(out.citations) ? out.citations : [];
  if (citations.length) {
    changes.push(`${citations.length} citation(s) sans source retirée(s)`);
    out.citations = [];
  }

  const wrong = WRONG_IMAGES[out.id];
  if (wrong && Array.isArray(out.images)) {
    const kept = out.images.filter((u) => !wrong.includes(fileOf(u)));
    if (kept.length !== out.images.length) {
      changes.push(`${out.images.length - kept.length} image(s) d'un autre personnage retirée(s)`);
      out.images = kept;
      if (out.imagePath && wrong.includes(fileOf(out.imagePath))) out.imagePath = kept[0] ?? "";
    }
  }

  // 4. Statut « Vivant » : valeur mise par défaut par l'ancien import
  //    (setup_anime.js), fausse pour plusieurs personnages qui meurent dans
  //    leur série, et qui dévoile l'histoire quand elle est juste. Retirée.
  if (/^vivante?$/i.test((out.statut ?? "").trim())) {
    changes.push(`statut retiré : « ${out.statut} » (valeur par défaut)`);
    delete out.statut;
    removed.push("statut");
  }

  return { clean: out, changes, removed, citations };
}

/** Rôles possibles d'un personnage (champ « role », saisi à la main). */
export const ROLES = ["principal", "allié", "rival", "mentor", "antagoniste", "ambivalent", "secondaire"];
/** États possibles (champ « etat », toujours affiché comme révélation). */
export const ETATS = ["vivant", "décédé", "inconnu"];

// Utilisation en ligne de commande : nettoie web/data/characters.json.
if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  const DATA = join(dirname(fileURLToPath(import.meta.url)), "..", "data");
  const file = join(DATA, "characters.json");
  const all = JSON.parse(readFileSync(file, "utf8"));
  const archive = join(DATA, "citations-retirees.json");
  let kept = {};
  try { kept = JSON.parse(readFileSync(archive, "utf8")); } catch {}
  let touched = 0;
  const cleaned = all.map((c) => {
    const r = cleanCharacter(c);
    if (r.changes.length) touched++;
    if (r.citations.length) kept[c.id] = { nom: c.nom, citations: r.citations };
    return r.clean;
  });
  writeFileSync(file, JSON.stringify(cleaned));
  writeFileSync(archive, JSON.stringify(kept, null, 2) + "\n");
  console.log(`clean: ${touched} fiche(s) corrigée(s) sur ${all.length}`);
}
