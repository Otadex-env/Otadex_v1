#!/usr/bin/env node
/**
 * update_trends.js — tendances de la semaine, une fois par semaine.
 *
 * Mesure les consultations Wikipédia (anglais + français, lecteurs humains
 * seulement) des animés et personnages listés dans
 * scripts/trends/wiki_articles.json, puis écrit UN document Firestore :
 * trends/weekly. L'app le lit une fois par jour au plus.
 *
 * Classement : vues des 7 derniers jours × hausse par rapport à la moyenne des
 * 4 semaines précédentes (hausse bornée entre 0,5 et 3, pour qu'un petit
 * article ne passe pas devant un grand sur un simple pic).
 *
 * Données : API Wikimedia Pageviews, publiées sous licence CC0 (réutilisation
 * libre, y compris commerciale).
 *
 * Usage (racine du dépôt) :
 *   node scripts/update_trends.js            # essai : affiche, n'écrit rien
 *   node scripts/update_trends.js --apply    # écrit trends/weekly
 * Identifiants : variable FIREBASE_SERVICE_ACCOUNT (contenu JSON de la clé,
 * pour GitHub Actions) ou serviceAccountKey.json à la racine.
 * Sur ce PC, l'horloge avance : ajouter
 *   NODE_OPTIONS='--require ./scripts/google_time_offset.js'
 */

'use strict';

const fs = require('fs');
const path = require('path');

const APPLY = process.argv.includes('--apply');
const UA = 'OTADEX-trends/1.0 (https://github.com/Otadex-env/Otadex_v1)';
const LANGS = ['en', 'fr'];
const TOP_CHARACTERS = 20;
// En dessous, un personnage n'est pas classé : trop peu de vues pour qu'une
// hausse veuille dire quelque chose.
const MIN_WEEK_VIEWS = 300;

const day = (d) => d.toISOString().slice(0, 10).replace(/-/g, '');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/** 35 derniers jours complets, jusqu'à hier (UTC). */
function period(now = new Date()) {
  const end = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() - 1));
  const start = new Date(end);
  start.setUTCDate(end.getUTCDate() - 34);
  const weekStart = new Date(end);
  weekStart.setUTCDate(end.getUTCDate() - 6);
  return { start, end, weekStart };
}

/** Vues quotidiennes d'un article ; {} si l'article n'a aucune vue. */
async function dailyViews(lang, article, p) {
  const url =
    'https://wikimedia.org/api/rest_v1/metrics/pageviews/per-article/' +
    `${lang}.wikipedia/all-access/user/${encodeURIComponent(article)}` +
    `/daily/${day(p.start)}/${day(p.end)}`;
  for (let attempt = 0; ; attempt++) {
    const res = await fetch(url, { headers: { 'User-Agent': UA } });
    if (res.status === 404) return {};
    if (res.ok) {
      const out = {};
      for (const it of (await res.json()).items ?? []) {
        out[it.timestamp.slice(0, 8)] = it.views;
      }
      return out;
    }
    if ((res.status === 429 || res.status >= 500) && attempt < 3) {
      await sleep(5000 * (attempt + 1));
      continue;
    }
    throw new Error(`Pageviews ${res.status} pour ${lang}:${article}`);
  }
}

/** Vues de la semaine et hausse par rapport aux 4 semaines d'avant. */
async function measure(articles, p) {
  const weekFrom = day(p.weekStart);
  let week = 0;
  let before = 0;
  for (const lang of LANGS) {
    if (!articles[lang]) continue;
    const views = await dailyViews(lang, articles[lang], p);
    for (const [d, v] of Object.entries(views)) {
      if (d >= weekFrom) week += v;
      else before += v;
    }
    await sleep(100); // ~10 requêtes/s, bien sous la limite Wikimedia
  }
  const baseline = before / 4;
  const growth = baseline > 0 ? week / baseline : null;
  return { week, growth };
}

const score = ({ week, growth }) =>
  week * Math.min(3, Math.max(0.5, growth ?? 1));

const round2 = (x) => (x == null ? null : Math.round(x * 100) / 100);

async function main() {
  const map = JSON.parse(
    fs.readFileSync(path.join(__dirname, 'trends', 'wiki_articles.json'), 'utf8'),
  );
  const p = period();
  console.log(`Période : ${day(p.weekStart)} → ${day(p.end)} (comparée aux 28 jours d'avant)\n`);

  const animes = [];
  for (const [id, articles] of Object.entries(map.animes)) {
    animes.push({ id, ...(await measure(articles, p)) });
  }
  animes.sort((a, b) => score(b) - score(a));

  const characters = [];
  for (const [id, articles] of Object.entries(map.characters)) {
    const m = await measure(articles, p);
    if (m.week >= MIN_WEEK_VIEWS) characters.push({ id, ...m });
  }
  characters.sort((a, b) => score(b) - score(a));

  const fmt = (x) =>
    `${x.id.padEnd(34)} ${String(x.week).padStart(8)} vues  ` +
    (x.growth == null ? '' : `${x.growth >= 1 ? '+' : ''}${Math.round((x.growth - 1) * 100)} %`);
  console.log('Animés :');
  animes.forEach((a) => console.log('  ' + fmt(a)));
  console.log(`\nPersonnages (${TOP_CHARACTERS} premiers sur ${characters.length}) :`);
  characters.slice(0, TOP_CHARACTERS).forEach((c) => console.log('  ' + fmt(c)));

  if (!animes.some((a) => a.week > 0)) {
    throw new Error('aucune vue mesurée : Wikimedia injoignable ? Rien écrit.');
  }

  const doc = {
    periodStart: day(p.weekStart),
    periodEnd: day(p.end),
    source: 'Wikipédia (consultations, anglais et français)',
    animes: animes.map((a) => ({ id: a.id, views: a.week, growth: round2(a.growth) })),
    characters: characters
      .slice(0, TOP_CHARACTERS)
      .map((c) => ({ id: c.id, views: c.week, growth: round2(c.growth) })),
  };

  if (!APPLY) {
    console.log('\nEssai : rien écrit. Relancer avec --apply pour écrire trends/weekly.');
    return;
  }

  const admin = require('firebase-admin');
  const credential = process.env.FIREBASE_SERVICE_ACCOUNT
    ? JSON.parse(process.env.FIREBASE_SERVICE_ACCOUNT)
    : require(path.resolve(__dirname, '..', 'serviceAccountKey.json'));
  admin.initializeApp({ credential: admin.credential.cert(credential) });
  await admin
    .firestore()
    .collection('trends')
    .doc('weekly')
    .set({ ...doc, updatedAt: admin.firestore.FieldValue.serverTimestamp() });
  console.log('\nÉcrit : trends/weekly');
}

main()
  .then(() => process.exit(0))
  .catch((e) => {
    console.error('Erreur :', e.message);
    process.exit(1);
  });
