#!/usr/bin/env node
/**
 * apply_fiches_firestore.js — envoie dans Firestore les fiches réécrites à la
 * main (catalogue/fiches/<id>.json, itération 2 du plan qualité).
 *
 * Chaque fiche remplace seulement les champs qu'elle contient ; les autres
 * (images, likes, collections…) restent. Les champs « _… » (notes de travail,
 * sources) ne sont jamais envoyés. Une fiche refusée par le contrôle qualité
 * (web/scripts/check-catalogue.mjs) arrête tout avant la moindre écriture.
 *
 * Usage (racine du dépôt, serviceAccountKey.json à la racine) :
 *   node scripts/apply_fiches_firestore.js           # essai : n'écrit rien
 *   node scripts/apply_fiches_firestore.js --apply
 *
 * Avant d'écrire, une copie des fiches concernées est enregistrée dans
 * scripts/backups/.
 */

'use strict';

const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');
const { pathToFileURL } = require('url');

const APPLY = process.argv.includes('--apply');
const KEY = path.resolve(__dirname, '..', 'serviceAccountKey.json');
if (!fs.existsSync(KEY)) {
  console.error('serviceAccountKey.json introuvable à la racine du dépôt.');
  process.exit(1);
}

const load = (f) => import(pathToFileURL(path.join(__dirname, '..', 'web', 'scripts', f)).href);

(async () => {
  const { readFiches } = await load('apply-fiches.mjs');
  const { checkCharacter } = await load('check-catalogue.mjs');
  const fiches = readFiches();
  const ids = Object.keys(fiches);
  if (!ids.length) {
    console.log('Aucune fiche dans catalogue/fiches/.');
    return process.exit(0);
  }

  admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
  const db = admin.firestore();

  const current = {};
  for (const id of ids) {
    const snap = await db.collection('characters').doc(id).get();
    if (!snap.exists) throw new Error(`${id} : personnage absent de Firestore`);
    current[id] = { id, ...snap.data() };
  }

  // Contrôle de toutes les fiches avant toute écriture.
  let refused = 0;
  for (const id of ids) {
    const { bloquant, enrichir } = checkCharacter({ ...current[id], ...fiches[id] });
    if (bloquant.length) {
      refused++;
      console.error(`✖ ${id}\n  - ${bloquant.join('\n  - ')}`);
    } else {
      const changed = Object.keys(fiches[id]).filter((k) => JSON.stringify(current[id][k]) !== JSON.stringify(fiches[id][k]));
      console.log(`${id} : ${changed.length ? changed.join(', ') : 'déjà à jour'}${enrichir.length ? `  (à enrichir : ${enrichir.join(' ; ')})` : ''}`);
    }
  }
  if (refused) {
    console.error(`\n${refused} fiche(s) refusée(s) : rien n'a été écrit.`);
    return process.exit(1);
  }
  if (!APPLY) {
    console.log(`\nEssai : ${ids.length} fiche(s) prête(s), rien n'a été écrit. Ajoute --apply.`);
    return process.exit(0);
  }

  const dir = path.join(__dirname, 'backups');
  fs.mkdirSync(dir, { recursive: true });
  const backup = path.join(dir, `fiches-avant-${new Date().toISOString().replace(/[:.]/g, '-')}.json`);
  fs.writeFileSync(backup, JSON.stringify(ids.map((id) => current[id]), null, 1));
  console.log(`\nCopie de sauvegarde : ${backup}`);

  const batch = db.batch();
  for (const id of ids) batch.update(db.collection('characters').doc(id), fiches[id]);
  await batch.commit();
  console.log(`${ids.length} fiche(s) écrite(s) dans Firestore.`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
