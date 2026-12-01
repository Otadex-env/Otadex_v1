#!/usr/bin/env node
/**
 * trends_resolve.js — relie les animés et personnages du catalogue à leurs
 * articles Wikipédia (anglais et français), pour mesurer les tendances.
 *
 * Entrée  : scripts/trends/works.json (œuvres Wikidata de chaque animé, choisies
 *           à la main).
 * Sortie  : scripts/trends/wiki_articles.json, relu dans le diff Git puis commité.
 *
 * Un personnage n'est retenu que si son nom correspond à UN SEUL personnage
 * Wikidata rattaché à l'œuvre (propriété P1441 « présent dans l'œuvre »).
 * Les personnages sans article Wikipédia ne sont simplement pas mesurés.
 *
 * Lectures : catalogue Firestore public (une lecture par personnage), Wikidata.
 * À relancer après l'ajout d'un animé :
 *   node scripts/trends_resolve.js
 */

'use strict';

const fs = require('fs');
const path = require('path');

const UA = 'OTADEX-trends/1.0 (https://github.com/Otadex-env/Otadex_v1)';
const FS_BASE =
  'https://firestore.googleapis.com/v1/projects/tilqui/databases/(default)/documents';
const DIR = path.join(__dirname, 'trends');
const LANGS = ['en', 'fr'];

/** Nom comparable : sans accents ni macrons, sans ponctuation, mots triés
 * (« Gojo Satoru » = « Satoru Gojo »). */
function nameKey(s) {
  return (s || '')
    .normalize('NFKD')
    .replace(/[̀-ͯ]/g, '')
    .toLowerCase()
    .replace(/\(.*?\)/g, ' ')
    .replace(/[^a-z0-9぀-ヿ一-鿿]+/g, ' ')
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .sort()
    .join(' ');
}

/** Nom japonais comparable : « アニ・レオンハート (Ani Reonhāto) » → « アニレオンハート ». */
function jaKey(s) {
  return (s || '').replace(/\(.*?\)|（.*?）/g, '').replace(/[\s・·=＝]/g, '');
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// Wikidata limite le débit (erreur 429) : une requête toutes les 1,5 s, et
// jusqu'à 4 nouvelles tentatives en respectant le délai demandé.
async function sparql(query) {
  for (let attempt = 0; ; attempt++) {
    await sleep(1500);
    const res = await fetch(
      'https://query.wikidata.org/sparql?format=json&query=' +
        encodeURIComponent(query),
      { headers: { 'User-Agent': UA, Accept: 'application/sparql-results+json' } },
    );
    if (res.ok) return (await res.json()).results.bindings;
    if (res.status === 429 && attempt < 4) {
      const wait = Number(res.headers.get('retry-after')) || 30;
      console.log(`  Wikidata demande d'attendre ${wait} s…`);
      await sleep(wait * 1000);
      continue;
    }
    throw new Error(`Wikidata ${res.status}: ${await res.text()}`);
  }
}

/** « https://en.wikipedia.org/wiki/Maki_Zen%27in » → « Maki_Zen'in ». */
const articleOf = (url) => decodeURIComponent(url.split('/wiki/')[1]);

async function loadCharacters() {
  const res = await fetch(`${FS_BASE}:runQuery`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      structuredQuery: {
        from: [{ collectionId: 'characters' }],
        select: {
          fields: ['nom', 'animeId', 'nomJaponais'].map((f) => ({ fieldPath: f })),
        },
      },
    }),
  });
  if (!res.ok) throw new Error(`Firestore ${res.status}: ${await res.text()}`);
  return (await res.json())
    .filter((r) => r.document)
    .map((r) => ({
      id: r.document.name.split('/').pop(),
      nom: r.document.fields?.nom?.stringValue ?? '',
      animeId: r.document.fields?.animeId?.stringValue ?? '',
      ja: r.document.fields?.nomJaponais?.stringValue ?? '',
    }));
}

async function main() {
  const works = JSON.parse(fs.readFileSync(path.join(DIR, 'works.json'), 'utf8'));
  delete works._note;
  const characters = await loadCharacters();
  console.log(`${characters.length} personnages dans le catalogue.`);

  const out = { animes: {}, characters: {} };
  let matched = 0;

  for (const [animeId, qids] of Object.entries(works)) {
    const values = qids.map((q) => `wd:${q}`).join(' ');

    // Article principal : dans chaque langue, la première œuvre de la liste
    // qui a un article.
    const links = await sparql(`SELECT ?w ?site ?a WHERE {
      VALUES ?w { ${values} }
      ?a schema:about ?w; schema:isPartOf ?site .
      FILTER(?site IN (<https://en.wikipedia.org/>, <https://fr.wikipedia.org/>))
    }`);
    const anime = {};
    for (const lang of LANGS) {
      for (const q of qids) {
        const hit = links.find(
          (b) =>
            b.w.value.endsWith(`/${q}`) &&
            b.site.value === `https://${lang}.wikipedia.org/`,
        );
        if (hit) {
          anime[lang] = articleOf(hit.a.value);
          break;
        }
      }
    }
    out.animes[animeId] = anime;

    // Personnages rattachés à l'une des œuvres, avec au moins un article.
    const rows = await sparql(`SELECT DISTINCT ?c ?label ?alias ?en ?fr WHERE {
      VALUES ?w { ${values} }
      ?c wdt:P1441 ?w .
      OPTIONAL { ?en schema:about ?c; schema:isPartOf <https://en.wikipedia.org/> }
      OPTIONAL { ?fr schema:about ?c; schema:isPartOf <https://fr.wikipedia.org/> }
      FILTER(BOUND(?en) || BOUND(?fr))
      OPTIONAL { ?c rdfs:label ?label FILTER(LANG(?label) IN ("en","fr","ja")) }
      OPTIONAL { ?c skos:altLabel ?alias FILTER(LANG(?alias) IN ("en","fr","ja")) }
    }`);
    // Noms principaux et noms alternatifs séparés : « Vegeta » est le nom
    // principal de Vegeta mais un alias du roi Vegeta.
    const wiki = new Map(); // qid → { labels:Set, aliases:Set, en, fr }
    for (const b of rows) {
      const q = b.c.value.split('/').pop();
      const e =
        wiki.get(q) ?? { labels: new Set(), aliases: new Set(), en: null, fr: null };
      const add = (set, n) => {
        if (!n) return;
        set.add(nameKey(n));
        set.add(jaKey(n));
      };
      add(e.labels, b.label?.value);
      add(e.aliases, b.alias?.value);
      if (b.en) e.en = articleOf(b.en.value);
      if (b.fr) e.fr = articleOf(b.fr.value);
      wiki.set(q, e);
    }

    const used = new Set();
    for (const c of characters.filter((x) => x.animeId === animeId)) {
      // « Manjiro Sano « Mikey » » : le surnom entre guillemets est retiré.
      const nom = c.nom.replace(/[«"“].*?[»"”]/g, ' ');
      const keys = [nameKey(nom), jaKey(c.ja)].filter((k) => k.length > 1);
      const find = (field) =>
        [...wiki.entries()].filter(([, e]) => keys.some((k) => e[field].has(k)));
      let hits = find('labels');
      if (hits.length === 0) {
        hits = find('aliases');
      }
      if (hits.length !== 1) {
        if (hits.length > 1) {
          console.log(`  ambigu, ignoré : ${c.nom} (${hits.map(([, e]) => e.en || e.fr).join(', ')})`);
        }
        continue; // aucun ou ambigu : non mesuré
      }
      const [q, e] = hits[0];
      used.add(q);
      const entry = { wikidata: q };
      if (e.en) entry.en = e.en;
      if (e.fr) entry.fr = e.fr;
      out.characters[c.id] = entry;
      matched++;
    }
    const missed = [...wiki.entries()]
      .filter(([q]) => !used.has(q))
      .map(([, e]) => e.en || e.fr);
    console.log(
      `${animeId}: ${anime.en ?? '—'} / ${anime.fr ?? '—'} ; ` +
        `${used.size} personnage(s) reliés` +
        (missed.length ? ` ; non reliés : ${missed.join(', ')}` : ''),
    );
  }

  // Ordre stable pour un diff Git lisible.
  const sorted = (o) =>
    Object.fromEntries(Object.keys(o).sort().map((k) => [k, o[k]]));
  fs.writeFileSync(
    path.join(DIR, 'wiki_articles.json'),
    JSON.stringify(
      { animes: sorted(out.animes), characters: sorted(out.characters) },
      null,
      2,
    ) + '\n',
  );
  console.log(`\n${matched} personnages reliés. Écrit : scripts/trends/wiki_articles.json`);
}

main().catch((e) => {
  console.error('Erreur :', e.message);
  process.exit(1);
});
