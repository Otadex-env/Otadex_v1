// Prépare public/vedettes.json : la liste des animés mis « à l'affiche » sur la
// page d'accueil, qui en change toutes les 4 heures.
//
// Tout vient des fichiers locaux (data/characters.json, data/animes.json,
// data/scenes.json) : la page d'accueil ne lit jamais Firestore.
//
// data/scenes.json associe un animé à ses images de scène (fond d'écran large) :
//   { "attack-on-titan": [{ "image": "https://…/scene.jpg", "position": "center 30%" }] }
// Sans scène, le fond est le portrait du personnage, flouté.
import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const read = (f, dflt) => (existsSync(join(root, f)) ? JSON.parse(readFileSync(join(root, f), "utf8")) : dflt);

// Coupe un texte à la fin d'une phrase, sans dépasser max caractères.
export function court(texte, max = 260) {
  const t = (texte || "").replace(/\s+/g, " ").trim();
  if (t.length <= max) return t;
  const coupe = t.slice(0, max);
  const fin = Math.max(coupe.lastIndexOf(". "), coupe.lastIndexOf("! "), coupe.lastIndexOf("? "));
  if (fin > max * 0.45) return coupe.slice(0, fin + 1);
  return coupe.slice(0, coupe.lastIndexOf(" ")) + "…";
}

// Héros à mettre en avant quand le rôle « principal » n'est pas encore renseigné.
const HEROS = {
  "naruto-shippuden": "ns-naruto-uzumaki",
  "hunter-x-hunter": "hxh-gon-freecss",
  "kuroko-no-basket": "knb-kuroko-tetsuya",
};

const rangDe = (c) => (Number.isFinite(c.popularityRank) ? c.popularityRank : 999);
const image = (c) => c.imagePath || (c.images || [])[0] || "";

export function vedettes(characters, animes, scenes = {}) {
  const liste = [];
  for (const a of animes) {
    const persos = characters
      .filter((c) => c.animeId === a.id && image(c))
      .sort((x, y) => rangDe(x) - rangDe(y) || x.nom.localeCompare(y.nom));
    if (persos.length < 4 || !a.synopsis) continue;
    // Le personnage mis en avant : le principal le plus populaire.
    const vedette =
      persos.find((c) => c.id === HEROS[a.id]) || persos.find((c) => c.role === "principal") || persos[0];
    liste.push({
      id: a.id,
      titre: a.titre,
      titreJaponais: a.titreJaponais || "",
      annee: a.annee || null,
      studio: a.studio || "",
      genres: (a.genres || []).filter((g) => g !== a.type).slice(0, 3),
      synopsis: court(a.synopsis),
      nbPersonnages: characters.filter((c) => c.animeId === a.id).length,
      vedette: { id: vedette.id, nom: vedette.nom, image: image(vedette) },
      personnages: persos
        .filter((c) => c.id !== vedette.id)
        .slice(0, 6)
        .map((c) => ({ id: c.id, nom: c.nom, image: image(c) })),
      scenes: (scenes[a.id] || []).filter((s) => s && s.image),
    });
  }
  return liste.sort((x, y) => x.id.localeCompare(y.id));
}

if (resolve(process.argv[1] || "") === fileURLToPath(import.meta.url)) {
  const liste = vedettes(read("data/characters.json", []), read("data/animes.json", []), read("data/scenes.json", {}));
  writeFileSync(join(root, "public/vedettes.json"), JSON.stringify(liste));
  const avecScene = liste.filter((v) => v.scenes.length).length;
  console.log(`vedettes : ${liste.length} animé(s) à l'affiche, ${avecScene} avec une image de scène`);
}
