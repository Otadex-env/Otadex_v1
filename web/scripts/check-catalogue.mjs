// Contrôle qualité des fiches personnages (itération 1 du plan qualité).
//
// Deux niveaux :
//   - BLOQUANT : ce qui est faux ou trompeur. Une fiche bloquée ne doit pas
//     être publiée (setup_anime.js refuse l'import).
//   - À ENRICHIR : la fiche est juste mais trop pauvre. C'est la liste de
//     travail de l'itération 2, pas une erreur.
//
// Usage : npm run check            (résumé)
//         npm run check -- --detail (chaque problème, fiche par fiche)
// Le format complet d'une fiche est décrit dans ANIME_WORKFLOW.md.
import { readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { EMPTY, ETATS, PLACEHOLDER, ROLES, SITE_NOTE, SOURCE_TALK, WRONG_IMAGES } from "./clean-catalogue.mjs";

const MIN_DESCRIPTION = 300; // caractères
const MIN_POUVOIR = 60; // un pouvoir en une ligne sèche n'explique rien
const FILLER = /figure dans les sondages|est très populaire|est populaire parmi|personnage (très )?apprécié|l'un des personnages les plus/i;

const text = (v) => (typeof v === "string" ? v : "");
const fileOf = (url) => decodeURIComponent(String(url).split("/").pop() ?? "");

/** Renvoie { bloquant: string[], enrichir: string[] } pour une fiche. */
export function checkCharacter(c) {
  const bloquant = [];
  const enrichir = [];

  // ── Bloquant ──────────────────────────────────────────────────────────
  for (const k of ["id", "nom", "animeId", "animeName"]) if (!text(c[k]).trim()) bloquant.push(`champ « ${k} » manquant`);
  if (Array.isArray(c.images) && new Set(c.images).size !== c.images.length) bloquant.push("la même image apparaît deux fois");
  for (const f of WRONG_IMAGES[c.id] ?? []) if ((c.images ?? []).some((u) => fileOf(u) === f)) bloquant.push(`image d'un autre personnage : ${f}`);

  // Notes de travail : jamais visibles du public.
  const fields = Object.entries(c).filter(([k]) => !["id", "nom", "images", "imagePath", "relations"].includes(k));
  for (const [k, v] of fields) {
    const values = Array.isArray(v) ? v.map((x) => (typeof x === "string" ? x : JSON.stringify(x))) : [text(v)];
    for (const s of values) {
      if (EMPTY.test(s) || SOURCE_TALK.test(s) || SITE_NOTE.test(s) || new RegExp(PLACEHOLDER.source, "i").test(s) || /\(source ?:/i.test(s))
        bloquant.push(`note de travail visible dans « ${k} » : « ${s.slice(0, 70)} »`);
    }
  }

  // Citations : uniquement au nouveau format, avec leur source.
  if (Array.isArray(c.citations) && c.citations.length) bloquant.push("citations sans source (utiliser « repliques » : texte + épisode ou chapitre)");
  for (const r of c.repliques ?? []) {
    if (!text(r?.texte).trim()) bloquant.push("réplique vide");
    if (!/(épisode|chapitre|ep\.?|ch\.?|film|tome|volume|ova)\s*\d|\b(film|ova)\b/i.test(text(r?.source))) bloquant.push(`réplique sans source précise : « ${text(r?.texte).slice(0, 50)} » (indiquer l'épisode ou le chapitre)`);
  }
  for (const p of c.pouvoirsDetail ?? []) if (!text(p?.nom).trim() || !text(p?.description).trim()) bloquant.push("pouvoir détaillé sans nom ou sans description");

  if (c.role && !ROLES.includes(c.role)) bloquant.push(`rôle inconnu « ${c.role} » (valeurs : ${ROLES.join(", ")})`);
  if (c.etat && !ETATS.includes(c.etat)) bloquant.push(`état inconnu « ${c.etat} » (valeurs : ${ETATS.join(", ")})`);
  if (/^vivante?$/i.test(text(c.statut).trim())) bloquant.push("statut « Vivant » par défaut : utiliser « etat », vérifié, ou rien");

  // ── À enrichir ────────────────────────────────────────────────────────
  if (text(c.description).length < MIN_DESCRIPTION) enrichir.push(`description courte (${text(c.description).length} car., viser ${MIN_DESCRIPTION}+)`);
  if (!c.role) enrichir.push("rôle à renseigner");
  const detailed = c.pouvoirsDetail?.length > 0;
  if (!detailed) {
    const short = (c.pouvoirs ?? []).filter((p) => text(p).length < MIN_POUVOIR).length;
    if (!(c.pouvoirs ?? []).length) enrichir.push("aucun pouvoir ni capacité");
    else if (short) enrichir.push(`${short} pouvoir(s) en une ligne sèche (passer au format détaillé)`);
  }
  const filler = (c.trivia ?? []).filter((t) => FILLER.test(text(t)));
  if (filler.length) enrichir.push(`${filler.length} anecdote(s) de remplissage`);
  const voice = (c.trivia ?? []).filter((t) => /le double|la double|doublé/i.test(text(t)));
  if (voice.length) enrichir.push(`${voice.length} anecdote(s) qui répètent le doubleur`);
  if (/—/.test(text(c.nomJaponais))) enrichir.push("nom japonais avec un ajout (risque de révélation, à vérifier)");
  if (!(c.repliques ?? []).length) enrichir.push("aucune réplique sourcée");
  if (!(c.images ?? []).length) enrichir.push("aucune image");
  else if ((c.images ?? []).length < 3) enrichir.push(`seulement ${(c.images ?? []).length} image(s)`);

  return { bloquant, enrichir };
}

/** Vérifie une liste de fiches ; renvoie le nombre de fiches bloquées. */
export function report(characters, { detail = false, log = console.log } = {}) {
  const byAnime = {};
  let blocked = 0;
  const reasons = {};
  for (const c of characters) {
    const r = checkCharacter(c);
    const a = (byAnime[c.animeName ?? c.animeId ?? "?"] ??= { n: 0, ok: 0, blocked: 0 });
    a.n++;
    if (r.bloquant.length) { a.blocked++; blocked++; }
    else if (!r.enrichir.length) a.ok++;
    for (const x of [...r.bloquant.map((s) => "BLOQUANT " + s), ...r.enrichir]) {
      const key = x.replace(/\d+/g, "n").replace(/« .* »/, "« … »");
      reasons[key] = (reasons[key] ?? 0) + 1;
    }
    if (detail && (r.bloquant.length || r.enrichir.length)) {
      log(`\n${c.id}`);
      for (const b of r.bloquant) log(`  ✖ ${b}`);
      for (const e of r.enrichir) log(`  · ${e}`);
    }
  }
  log(`\n${characters.length} fiches — ${blocked} bloquée(s)\n`);
  log("Animé | fiches | complètes | bloquées");
  for (const [k, a] of Object.entries(byAnime).sort((x, y) => x[0].localeCompare(y[0]))) log(`${k} | ${a.n} | ${a.ok} | ${a.blocked}`);
  log("\nProblèmes les plus fréquents :");
  for (const [k, n] of Object.entries(reasons).sort((x, y) => y[1] - x[1]).slice(0, 15)) log(`  ${String(n).padStart(4)} × ${k}`);
  return blocked;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  const file = join(dirname(fileURLToPath(import.meta.url)), "..", "data", "characters.json");
  const blocked = report(JSON.parse(readFileSync(file, "utf8")), { detail: process.argv.includes("--detail") });
  process.exitCode = blocked ? 1 : 0;
}
