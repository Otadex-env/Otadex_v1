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

// Accroches courtes, sans révélation, pour l'entrée de l'accueil (fr, en).
const ACCROCHES = {
  "attack-on-titan": [
    "L'humanité survit derrière d'immenses murs. Le jour où un Titan les franchit, Eren jure de tous les exterminer.",
    "Humanity survives behind giant walls. When a Titan breaks through, Eren vows to wipe them all out."
  ],
  "beastars": [
    "Dans une école où carnivores et herbivores étudient ensemble, Legoshi, un loup timide, lutte contre son instinct.",
    "In a school where carnivores and herbivores study side by side, Legoshi, a shy wolf, fights his own instincts."
  ],
  "bleach": [
    "Ichigo voit les esprits. Le jour où il reçoit les pouvoirs d'une Shinigami, il devient leur protecteur.",
    "Ichigo can see ghosts. When he inherits a Soul Reaper's powers, he becomes their protector."
  ],
  "classroom-of-elite": [
    "Dans un lycée d'élite où tout se paie en points, Ayanokoji cache son jeu au fond de la pire classe.",
    "In an elite school where everything costs points, Ayanokoji hides his true skills in the worst class."
  ],
  "dragon-ball": [
    "Goku, un garçon à queue de singe, part avec Bulma à la recherche des sept boules de cristal.",
    "Goku, a boy with a monkey tail, sets off with Bulma to find the seven Dragon Balls."
  ],
  "fairy-tail": [
    "Lucy rêve d'entrer à Fairy Tail, la guilde de mages la plus bruyante du royaume. Natsu lui ouvre la porte.",
    "Lucy dreams of joining Fairy Tail, the rowdiest wizard guild in the kingdom. Natsu opens the door."
  ],
  "fullmetal-alchemist": [
    "Deux frères alchimistes ont payé cher une erreur. Ils cherchent la pierre philosophale pour tout réparer.",
    "Two alchemist brothers paid dearly for one mistake. They seek the Philosopher's Stone to set things right."
  ],
  "hunter-x-hunter": [
    "Gon, 12 ans, veut devenir Hunter pour retrouver son père. Il faudra d'abord survivre à l'examen.",
    "Gon, 12, wants to become a Hunter to find his father. First, he has to survive the exam."
  ],
  "jujutsu-kaisen": [
    "Des fléaux nés des émotions humaines menacent le monde. Les exorcistes de Tokyo leur font face.",
    "Curses born from human emotions threaten the world. Tokyo's sorcerers stand against them."
  ],
  "kuroko-no-basket": [
    "Kuroko, le joueur que personne ne voit, rejoint Seirin avec Kagami pour défier la Génération des Miracles.",
    "Kuroko, the player nobody sees, joins Seirin with Kagami to take on the Generation of Miracles."
  ],
  "mushoku-tensei": [
    "Réincarné dans un monde de magie, Rudeus se jure de vivre pleinement cette seconde vie.",
    "Reborn in a world of magic, Rudeus swears to live his second life to the fullest."
  ],
  "my-hero-academia": [
    "Dans un monde où presque tout le monde a un super-pouvoir, Izuku, né sans Alter, rêve de devenir un héros.",
    "In a world where almost everyone has a superpower, Izuku, born without one, dreams of being a hero."
  ],
  "naruto-shippuden": [
    "Après deux ans et demi d'entraînement, Naruto revient au village, plus déterminé que jamais.",
    "After two and a half years of training, Naruto returns to his village, more determined than ever."
  ],
  "one-piece": [
    "Luffy, au corps élastique, prend la mer pour trouver le One Piece et devenir le roi des pirates.",
    "Rubber-bodied Luffy sets sail to find the One Piece and become King of the Pirates."
  ],
  "re-zero": [
    "Transporté dans un monde fantastique, Subaru découvre un pouvoir étrange : revenir en arrière quand il meurt.",
    "Thrown into a fantasy world, Subaru finds a strange power: returning to the past whenever he dies."
  ],
  "the-promised-neverland": [
    "Emma, Norman et Ray grandissent heureux dans un orphelinat… jusqu'à ce qu'ils en découvrent le secret.",
    "Emma, Norman and Ray grow up happy in an orphanage… until they uncover its secret."
  ],
  "tokyo-ghoul": [
    "À Tokyo, des goules se cachent parmi les humains. Kaneki, simple étudiant, se retrouve entre les deux mondes.",
    "In Tokyo, ghouls hide among humans. Kaneki, an ordinary student, ends up caught between both worlds."
  ],
  "tokyo-revengers": [
    "Takemichi remonte douze ans en arrière pour sauver Hinata, son amour de lycée.",
    "Takemichi travels twelve years back in time to save Hinata, his high-school sweetheart."
  ]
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
      accroche: ACCROCHES[a.id] ? { fr: ACCROCHES[a.id][0], en: ACCROCHES[a.id][1] } : { fr: court(a.synopsis, 150), en: "" },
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
