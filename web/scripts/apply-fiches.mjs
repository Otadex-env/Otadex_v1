// Fiches réécrites à la main (itération 2) : catalogue/fiches/<id>.json.
//
// Chaque fichier remplace les champs qu'il contient dans la fiche existante
// (les autres champs, comme les images ou les likes, restent). Les champs qui
// commencent par « _ » (ex. « _sources ») sont des notes de travail : jamais
// publiés.
//
// Exportée pour scripts/apply_fiches_firestore.js ; en ligne de commande,
// applique les fiches à web/data/characters.json.
import { existsSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import { checkCharacter } from "./check-catalogue.mjs";

export const FICHES_DIR = join(dirname(fileURLToPath(import.meta.url)), "..", "..", "catalogue", "fiches");

/** Lit toutes les fiches réécrites : { id → champs à écrire }. */
export function readFiches(dir = FICHES_DIR) {
  if (!existsSync(dir)) return {};
  const out = {};
  for (const f of readdirSync(dir).filter((x) => x.endsWith(".json"))) {
    const raw = JSON.parse(readFileSync(join(dir, f), "utf8"));
    if (!raw.id) throw new Error(`${f} : champ « id » manquant`);
    out[raw.id] = Object.fromEntries(Object.entries(raw).filter(([k]) => k !== "id" && !k.startsWith("_")));
  }
  return out;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === resolve(process.argv[1])) {
  const file = join(dirname(fileURLToPath(import.meta.url)), "..", "data", "characters.json");
  const all = JSON.parse(readFileSync(file, "utf8"));
  const fiches = readFiches();
  let applied = 0;
  for (const [id, fields] of Object.entries(fiches)) {
    const c = all.find((x) => x.id === id);
    if (!c) throw new Error(`fiche « ${id} » : personnage introuvable`);
    Object.assign(c, fields);
    const { bloquant, enrichir } = checkCharacter(c);
    if (bloquant.length) throw new Error(`fiche « ${id} » refusée :\n  - ${bloquant.join("\n  - ")}`);
    console.log(`fiche ${id} appliquée${enrichir.length ? ` (à enrichir : ${enrichir.join(" ; ")})` : " (complète)"}`);
    applied++;
  }
  writeFileSync(file, JSON.stringify(all));
  console.log(`fiches : ${applied} appliquée(s)`);
}
