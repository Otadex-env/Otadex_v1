// Génère lib/core/constants/anime_cover_faces.dart : pour chaque animé, les
// images des 3 personnages les plus populaires (popularityRank 1 à 3), utilisées
// comme mosaïque de couverture dans l'app SANS lecture Firestore à l'exécution.
//
// Lecture publique via l'API REST Firestore (environ 3 lectures par animé).
// À relancer après l'ajout d'un animé ou le changement d'une image principale :
//   node scripts/gen_anime_covers.js
const fs = require('fs');
const path = require('path');

const BASE =
  'https://firestore.googleapis.com/v1/projects/tilqui/databases/(default)/documents';

async function main() {
  const res = await fetch(`${BASE}:runQuery`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'characters' }],
        where: {
          fieldFilter: {
            field: { fieldPath: 'popularityRank' },
            op: 'LESS_THAN_OR_EQUAL',
            value: { integerValue: '3' },
          },
        },
        select: {
          fields: ['animeId', 'popularityRank', 'imagePath'].map((f) => ({
            fieldPath: f,
          })),
        },
      },
    }),
  });
  if (!res.ok) throw new Error(`Firestore ${res.status}: ${await res.text()}`);
  const rows = await res.json();

  const byAnime = {};
  for (const r of rows) {
    const f = r.document?.fields;
    if (!f) continue;
    const animeId = f.animeId?.stringValue;
    const img = f.imagePath?.stringValue;
    const rank = Number(f.popularityRank?.integerValue ?? 99);
    if (!animeId || !img) continue;
    (byAnime[animeId] ??= []).push({ rank, img });
  }

  const ids = Object.keys(byAnime).sort();
  const lines = ids.map((id) => {
    const imgs = byAnime[id]
      .sort((a, b) => a.rank - b.rank)
      .slice(0, 3)
      .map((x) => `    ${JSON.stringify(x.img)},`)
      .join('\n');
    return `  ${JSON.stringify(id)}: [\n${imgs}\n  ],`;
  });

  const out = `// GÉNÉRÉ par scripts/gen_anime_covers.js — ne pas modifier à la main.
// Images des 3 personnages les plus populaires de chaque animé (mosaïque de
// couverture, sans lecture Firestore).

const Map<String, List<String>> kAnimeCoverFaces = {
${lines.join('\n')}
};
`;
  const dest = path.join(
    __dirname, '..', 'lib', 'core', 'constants', 'anime_cover_faces.dart');
  fs.writeFileSync(dest, out);
  console.log(`${ids.length} animés écrits dans ${dest}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
