#!/usr/bin/env node
/**
 * clean_firestore.js — applique dans Firestore le nettoyage des fiches
 * (notes de travail visibles, citations sans source, images d'un autre
 * personnage). Même logique que le site : web/scripts/clean-catalogue.mjs.
 *
 * Corriger Firestore corrige aussi l'application, sans nouvelle version.
 *
 * Usage (depuis la racine du dépôt, avec serviceAccountKey.json à la racine) :
 *   npm install                       # une fois, installe firebase-admin
 *   node scripts/clean_firestore.js   # essai : n'écrit rien, affiche les changements
 *   node scripts/clean_firestore.js --apply
 *
 * Coût : ≈ 334 lectures et, avec --apply, une écriture par fiche corrigée
 * (≈ 244). Le plan gratuit permet 50 000 lectures et 20 000 écritures par jour.
 * Avant d'écrire, une copie complète est enregistrée dans scripts/backups/.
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

(async () => {
  const { cleanCharacter } = await import(
    pathToFileURL(path.join(__dirname, '..', 'web', 'scripts', 'clean-catalogue.mjs')).href
  );

  admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
  const db = admin.firestore();
  const { FieldValue } = admin.firestore;

  const snap = await db.collection('characters').get();
  const docs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));

  const dir = path.join(__dirname, 'backups');
  fs.mkdirSync(dir, { recursive: true });
  const stamp = new Date().toISOString().replace(/[:.]/g, '-');
  const backup = path.join(dir, `characters-${stamp}.json`);
  fs.writeFileSync(backup, JSON.stringify(docs, null, 1));
  console.log(`Copie de sauvegarde : ${backup}`);

  let batch = db.batch();
  let pending = 0;
  let touched = 0;
  for (const doc of docs) {
    const { clean, changes, removed } = cleanCharacter(doc);
    if (!changes.length) continue;
    touched++;
    console.log(`\n${doc.id}`);
    for (const c of changes) console.log(`  - ${c}`);
    if (!APPLY) continue;

    const update = {};
    for (const k of ['rang', 'statut', 'age', 'dateNaissance', 'voixAnglaise', 'voixJaponaise', 'voixFrancaise', 'nationalite', 'sexe', 'taille', 'groupeSanguin', 'trivia', 'pouvoirs', 'citations', 'images', 'imagePath']) {
      if (removed.includes(k)) update[k] = FieldValue.delete();
      else if (k in clean && JSON.stringify(clean[k]) !== JSON.stringify(doc[k])) update[k] = clean[k];
    }
    batch.update(db.collection('characters').doc(doc.id), update);
    if (++pending === 400) {
      await batch.commit();
      batch = db.batch();
      pending = 0;
    }
  }
  if (APPLY && pending) await batch.commit();

  console.log(`\n${touched} fiche(s) sur ${docs.length} ${APPLY ? 'corrigée(s) dans Firestore' : 'à corriger (essai : rien n’a été écrit, ajoute --apply)'}.`);
  process.exit(0);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
