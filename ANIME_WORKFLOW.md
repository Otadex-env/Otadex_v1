# Workflow — Ajout d'un nouvel animé sur OTADEX

Guide complet : de la création des dossiers jusqu'à la mise en ligne Firebase.

---

## Vue d'ensemble des étapes

```
otadex-assets (GitHub)          Otadex_v1 (Flutter)             Firebase
─────────────────────           ──────────────────────          ────────
1. Créer dossiers images   →    3. app_assets.dart          →   5. Firestore : animés
2. Nommer / uploader images     4. firestore_character_service  6. Firestore : personnages
                                                             →   7. Vérification finale
```

---

## Étape 1 — Repo `otadex-assets` : structure des dossiers

**Dépôt** : `https://github.com/Otadex-env/otadex-assets`

### Arborescence à créer

```
Animé pictures/
└── [Nom complet de l'animé]/          ← ex: "My Hero Academia"
    ├── [Personnage 1]/                ← ex: "Izuku Midoriya"
    │   ├── [prefix]_[slug]1.jpeg
    │   ├── [prefix]_[slug]2.jpeg
    │   └── ...
    ├── [Personnage 2]/
    │   └── ...
    └── ...
```

### Convention de nommage

| Élément        | Règle                                          | Exemple                        |
| -------------- | ---------------------------------------------- | ------------------------------ |
| Dossier animé  | Nom officiel, espaces autorisés                | `My Hero Academia`             |
| Dossier perso  | Nom complet du personnage, casse mixte         | `Izuku Midoriya`               |
| Préfixe images | 2-3 lettres initiales de l'animé + `_`         | `mha_` (My Hero Academia)      |
| Fichier image  | `[prefix][slug][numéro].jpeg`                  | `mha_izuku1.jpeg`              |
| Format images  | JPEG uniquement, nommage séquentiel depuis `1` | `mha_izuku1.jpeg` ... `N.jpeg` |

### Préfixes existants (à ne pas réutiliser)

| Animé                  | Préfixe |
| ---------------------- | ------- |
| Jujutsu Kaisen         | `jj_`   |
| Naruto Shippuden       | `ns_`   |
| Classroom of the Elite | `clk_`  |
| One Piece              | `op_`   |
| Kuroko no Basket       | `knb_`  |
| Fullmetal Alchemist    | `fma_`  |
| Hunter x Hunter        | `hxh_`  |

### Upload

1. Cloner ou ouvrir le repo `otadex-assets` localement
2. Créer les dossiers `Animé pictures/[Nom animé]/[Nom personnage]/`
3. Déposer les images (minimum 4 par personnage, idéal 8-13)
4. `git add . && git commit -m "feat: add [Nom animé] images" && git push`
5. Attendre ~2 min que GitHub CDN indexe les fichiers raw

---

## Étape 2 — URL de base GitHub Raw

L'URL raw suit toujours ce pattern :

```
https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/Animé pictures/[Dossier animé]/[Dossier personnage]/[fichier].jpeg
```

⚠️ Les espaces dans les noms de dossiers sont **gardés tels quels** dans les constantes Dart — `Uri.encodeFull()` gère l'encodage au runtime (déjà fait dans `OtadexImage`).

---

## Étape 3 — `lib/core/constants/app_assets.dart`

### 3a. Ajouter la constante de base de l'animé

```dart
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MHA — My Hero Academia   prefix: mha_
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
static const String _mha =
    'https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/Animé pictures/My Hero Academia';
```

### 3b. Ajouter la liste d'images de chaque personnage

```dart
// ── Izuku Midoriya ─────────────────────────────────────────────────────────
static const List<String> izukuMidoriya = [
  '$_mha/Izuku Midoriya/mha_izuku1.jpeg',
  '$_mha/Izuku Midoriya/mha_izuku2.jpeg',
  // ... autant d'images que disponibles
];
```

Personnages sans images encore uploadées :

```dart
static const List<String> katsukyBakugo = [];  // dossier créé, images à venir
```

### 3c. Ajouter dans `getByCharacterId()`

La méthode `getByCharacterId()` en bas du fichier mappe `charId` → liste d'images.
L'ID Firestore du personnage doit être utilisé ici.

```dart
// MHA
case 'mha-izuku-midoriya':
  return izukuMidoriya;
case 'mha-katsuki-bakugo':
  return katsukyBakugo;
// ...
```

**Convention ID** : `[prefix animé sans underscore]-[prénom]-[nom]` en minuscules avec tirets.

- `jujutsu-kaisen` → `jjk-` : `jjk-gojo-satoru`
- `my-hero-academia` → `mha-` : `mha-izuku-midoriya`

---

## Étape 4 — `lib/core/services/firestore_character_service.dart`

### 4a. Ajouter les couleurs thème de l'animé

Dans `_cardColorForAnime()` et `_accentColorForAnime()` :

```dart
Color _cardColorForAnime(String animeId) => switch (animeId) {
  // ... existants ...
  'my-hero-academia' => AppColors.animeMhaCard,   // ← ajouter
  _ => AppColors.animeDefaultCard,
};

Color _accentColorForAnime(String animeId) => switch (animeId) {
  // ... existants ...
  'my-hero-academia' => AppColors.animeMhaAccent, // ← ajouter
  _ => AppColors.animeDefaultAccent,
};
```

### 4b. Ajouter la catégorie

```dart
String _categoryForAnime(String animeId) => switch (animeId) {
  // ... existants ...
  'my-hero-academia' => 'Shōnen',  // ← ajouter
  _ => 'Shōnen',
};
```

### 4c. Ajouter les couleurs dans `app_colors.dart`

Dans `lib/core/theme/app_colors.dart`, section `// ── Anime card colors ──` :

```dart
// My Hero Academia
static const Color animeMhaCard    = Color(0xFF1A2744);  // bleu nuit
static const Color animeMhaAccent  = Color(0xFF3B82F6);  // bleu primaire
```

⚠️ **RÈGLE ABSOLUE** : toujours ajouter dans `app_colors.dart`, jamais de `Color()` hardcodée ailleurs.

---

## Étape 5 — Firebase Firestore : document Animé

**Collection** : `animes`
**Document ID** : `my-hero-academia` (kebab-case, correspond à `animeId` des personnages)

### Structure du document

```json
{
  "titre": "My Hero Academia",
  "titreJaponais": "僕のヒーローアカデミア",
  "synopsis": "Dans un monde où 80% de la population possède un Super-Pouvoir...",
  "annee": 2016,
  "statut": "En cours",
  "studio": "Bones",
  "auteurId": "kohei-horikoshi",
  "genres": ["Shōnen", "Action", "Super-Héros"],
  "episodes": {
    "saison1": 13,
    "saison2": 25,
    "saison3": 25,
    "saison4": 25
  }
}
```

### Champs obligatoires

| Champ           | Type   | Description                              |
| --------------- | ------ | ---------------------------------------- |
| `titre`         | String | Nom français affiché dans l'app          |
| `titreJaponais` | String | Titre original japonais                  |
| `synopsis`      | String | Description courte (2-3 phrases)         |
| `annee`         | Number | Année de première diffusion              |
| `statut`        | String | `"En cours"` / `"Terminé"` / `"Annoncé"` |
| `studio`        | String | Studio de production                     |
| `genres`        | Array  | Premier élément = catégorie principale   |
| `auteurId`      | String | Référence doc dans `creators/`           |

### Vocabulaire des genres (obligatoire)

Les `genres` viennent d'une liste **fixe** : `scripts/anime_workflow/genres.js`
(miroir Dart : `lib/core/constants/genre_catalog.dart`).

- Démographie : Shōnen, Seinen, Shōjo, Josei, Isekai
- Genres : Action, Aventure, Arts martiaux, Comédie, Drame, Fantasy, Horreur,
  Philosophie, Psychologique, Romance, Sport, Stratégie, Surnaturel, Tranche de vie

`setup_anime.js` et les `import_*.js` passent le champ `GENRES` par
`normalizeGenresStrict()` : les alias sont résolus (Fantaisie → Fantasy,
Drama → Drame, Shonen → Shōnen, Dark Fantasy → Fantasy, Drame scolaire → Drame…)
et un genre **hors vocabulaire interrompt** l'import. Pour en introduire un :
l'ajouter aux DEUX fichiers ci-dessus, puis relancer.

Les puces de l'Accueil filtrent sur ces `genres[]` (les personnages n'ont pas de
champ genre) et n'affichent que les genres ayant au moins un personnage.

Vérifier / corriger la base existante :

```bash
env NODE_OPTIONS='--require ./scripts/google_time_offset.js' node scripts/normalize_genres.js --dry-run
env NODE_OPTIONS='--require ./scripts/google_time_offset.js' node scripts/normalize_genres.js --apply
```

---

## Étape 6 — Firebase Firestore : documents Personnage

**Collection** : `characters`
**Document ID** : `mha-izuku-midoriya` (même convention que `app_assets.dart`)

### Règle d'or : vérifié ou absent

Une fiche ne contient que des informations vérifiées. **Un champ inconnu n'est pas écrit** : jamais de « Non listée dans nos sources », « source unique », « Voir œuvre », « Vivant » par défaut. Un champ absent ne s'affiche pas ; une information fausse détruit la confiance dans tout le catalogue.

Le contrôle qualité refuse les fiches fausses ou trompeuses :

```bash
npm --prefix web run check              # résumé
npm --prefix web run check -- --detail  # chaque problème, fiche par fiche
```

`setup_anime.js` le lance avant tout import, et la construction du site échoue si une fiche est bloquée.

### Structure du document

```json
{
  "nom": "Izuku Midoriya",
  "animeName": "My Hero Academia",
  "animeId": "my-hero-academia",
  "rang": "Élève de la classe 1-A du lycée U.A.",
  "role": "principal",
  "affiliation": "Lycée U.A., classe 1-A",
  "popularityRank": 1,
  "imagePath": "https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/Animé pictures/My Hero Academia/Izuku Midoriya/mha_izuku1.jpeg",
  "images": [],
  "description": "Résumé sans révélation majeure, 300 caractères ou plus…",
  "sexe": "Masculin",
  "age": "16 ans",
  "voixJaponaise": "Daiki Yamashita",
  "pouvoirsDetail": [
    {
      "nom": "One For All",
      "description": "Ce que fait le pouvoir, en 2 ou 3 phrases claires.",
      "limite": "Son prix ou sa contrainte (ce qui rend le pouvoir intéressant).",
      "source": "Épisode 1"
    }
  ],
  "pouvoirs": ["One For All"],
  "repliques": [
    { "texte": "Texte exact de la réplique", "source": "Épisode 12" }
  ],
  "citations": [],
  "revelations": ["Fait qui dévoile l'histoire : affiché masqué, à toucher pour le lire."],
  "etat": "vivant",
  "trivia": ["Fait vérifiable et intéressant, pas une répétition d'un autre champ."],
  "relations": [{ "nomPersonnage": "All Might", "type": "mentor" }],
  "auteurId": "kohei-horikoshi",
  "likesCount": 0
}
```

### Les champs, un par un

| Champ | Obligatoire | Règle |
| --- | --- | --- |
| `nom`, `animeName`, `animeId` | ✅ | |
| `rang` | ✅ | Titre court affiché en badge (« Capitaine de la 6e division »). L'app en déduit le tier (voir plus bas). |
| `popularityRank`, `imagePath`, `likesCount` | ✅ | |
| `description` | ✅ | 300 caractères ou plus, **sans révélation majeure** (identité secrète, mort, trahison). |
| `role` | recommandé | Une valeur parmi : `principal`, `allié`, `rival`, `mentor`, `antagoniste`, `ambivalent` (change de camp), `secondaire`. À choisir à la main, en connaissant la série. |
| `affiliation` | facultatif | Groupe, école, organisation. |
| `pouvoirsDetail` | recommandé | Chaque capacité importante : `nom`, `description` (2-3 phrases), `limite`, `source` (épisode ou chapitre de première apparition). |
| `pouvoirs` | ✅ (array) | Ancien format, une ligne par pouvoir. Encore lu par l'app : garder les noms en attendant sa mise à jour. |
| `repliques` | facultatif | `{ texte, source }`. **Sans épisode ni chapitre, pas de réplique.** Pas de résumé ni de reformulation présentée comme une citation. |
| `citations` | `[]` | Ancien format sans source : toujours vide. Le nettoyage retire tout ce qui y est mis. |
| `revelations` | facultatif | Faits qui dévoilent l'histoire, affichés masqués. |
| `etat` | facultatif | `vivant`, `décédé`, `inconnu`. Toujours affiché comme révélation. À omettre si non vérifié. |
| `statut` | ne plus utiliser | Ancien champ qui mélangeait l'état, le rôle et le poste. Remplacé par `etat`, `role` et `rang`. |
| `sexe`, `age`, `dateNaissance`, `nationalite`, `voixJaponaise`, `voixAnglaise` | facultatifs | Vérifiés, sinon absents. |
| `trivia` | facultatif | Pas de remplissage (« très populaire ») ni de répétition du doubleur. |
| `images` | ✅ | Chaque image montre **ce** personnage : vérifier avec la planche (`npm --prefix web run images:sheet`). |
| `relations` | facultatif | Chaque relation : `{nomPersonnage, type}` |

### Sources à utiliser

1. L'œuvre elle-même (épisode, chapitre) : c'est la seule source pour une réplique.
2. Les sites officiels (studio, éditeur) et les guides officiels.
3. Les wikis de fans (Fandom…) pour **vérifier** des faits, jamais pour copier leur texte : il est sous licence CC BY-SA (citation de la source et même licence obligatoires). Réécrire avec ses propres mots.

En cas de doute, ne pas écrire l'information. Une fiche plus courte et juste vaut mieux qu'une fiche complète et fausse.

### Valeurs de `rang` et correspondance tier

| `rang` Firestore                | Tier Flutter |
| ------------------------------- | ------------ |
| `"Grade Spécial"` / `"Spécial"` | `ss`         |
| `"Grade 1"` / `"Héros Pro"`     | `s`          |
| `"Grade 2"` / `"Grade 3"`       | `a`          |
| Tout autre                      | `b`          |

### Valeurs de `type` dans `relations`

| Type Firestore                   | Couleur badge |
| -------------------------------- | ------------- |
| `"élève"`, `"ami"`, `"allié"`    | vert          |
| `"rival"`, `"mentor"`            | bleu          |
| `"ennemi"`, `"antagoniste"`      | rouge         |
| `"famille"`, `"frère"`, `"père"` | ambre         |

---

## Étape 7 — Créateur (optionnel mais recommandé)

**Collection** : `creators`
**Document ID** : `kohei-horikoshi`

```json
{
  "nom": "Kōhei Horikoshi",
  "occupation": "Mangaka",
  "nationalite": "Japonais",
  "bio": "Auteur du manga My Hero Academia, publié depuis 2014 dans Weekly Shōnen Jump.",
  "influences": ["Dragon Ball", "American Comics"],
  "oeuvres": [{ "titre": "My Hero Academia" }, { "titre": "Oumagadoki Zoo" }]
}
```

---

## Étape 8 — Vérification finale

### Checklist avant de considérer l'animé en ligne

- [ ] Dossiers créés dans `otadex-assets` et images pushées sur GitHub
- [ ] URLs GitHub raw testées manuellement dans le navigateur (une par personnage)
- [ ] `app_assets.dart` : constante `_[prefix]`, listes images, entrées dans `getByCharacterId()`
- [ ] `app_colors.dart` : couleurs `anime[Xxx]Card` et `anime[Xxx]Accent` ajoutées
- [ ] `firestore_character_service.dart` : 3 switch mis à jour (`_cardColor`, `_accentColor`, `_category`)
- [ ] Firestore `animes/` : document créé avec tous les champs obligatoires
- [ ] Firestore `characters/` : au moins 3 personnages créés avec IDs corrects
- [ ] Firestore `creators/` : document créé si auteur non existant
- [ ] Hot restart Flutter → personnages visibles en home (grille)
- [ ] Tap sur un personnage → fiche ouvre, images galerie chargent
- [ ] `npm --prefix web run check` : aucune fiche bloquée
- [ ] Planche des images (`npm --prefix web run images:sheet`) : chaque image montre le bon personnage
- [ ] Aucune réplique sans épisode ou chapitre, aucune révélation dans les descriptions

---

## Récapitulatif des fichiers à modifier

| Fichier                                              | Action                                               |
| ---------------------------------------------------- | ---------------------------------------------------- |
| `otadex-assets/Animé pictures/[Nom]/[Perso]/*.jpeg`  | Créer dossiers + uploader images                     |
| `lib/core/constants/app_assets.dart`                 | Constante URL, listes images, `getByCharacterId`     |
| `lib/core/theme/app_colors.dart`                     | 2 couleurs `anime[Xxx]Card` + `anime[Xxx]Accent`     |
| `lib/core/services/firestore_character_service.dart` | 3 switch : `_cardColor`, `_accentColor`, `_category` |
| Firebase Console → `animes/`                         | 1 document par animé                                 |
| Firebase Console → `characters/`                     | N documents, un par personnage                       |
| Firebase Console → `creators/`                       | 1 document par auteur (si nouveau)                   |

---

## Automatisation (scripts)

Les étapes 3-7 sont automatisées par deux scripts Node.js.

### `scripts/setup_anime.js` — Initialisation

Lit un fichier `.docx` structuré et :
- **Contrôle d'abord chaque fiche** : une fiche fausse ou trompeuse (note de travail, réplique sans source, rôle inconnu…) arrête tout, avant la moindre écriture
- Crée les tokens couleurs dans `app_colors.dart`
- Génère les listes vides dans `app_assets.dart`
- Ajoute les 3 switch dans `firestore_character_service.dart`
- Génère `scripts/import_[prefix].js`
- Crée les dossiers `temp_images/[Animé]/[Personnage]/` avec README de nommage
- Lance l'import Firestore (nécessite `serviceAccountKey.json`)

```bash
node scripts/setup_anime.js Mon\ Anime.docx
```

Champs du `.docx` pour chaque personnage (une ligne par champ ; détail dans l'en-tête de `setup_anime.js`) :

```
PERSONNAGE: Izuku Midoriya
RANG: Élève de la classe 1-A du lycée U.A.
ROLE: principal
AFFILIATION: Lycée U.A., classe 1-A
DESCRIPTION: … (sans révélation)
POUVOIR: One For All | Ce que ça fait | Limite ou prix | Épisode 1
REPLIQUE: Texte exact | Épisode 12
REVELATION: Fait qui dévoile l'histoire
ETAT: vivant
```

`CITATIONS:` (sans source) est ignoré. Un champ non vérifié ne s'écrit pas.

### `scripts/push_images.js` — Publication des images

À lancer après avoir déposé les images dans `temp_images/[Animé]/[Personnage]/` :
- Renomme + convertit les images en JPEG (`prefix_slug1.jpeg`)
- Copie vers le repo `otadex-assets`
- Met à jour les listes dans `app_assets.dart` avec les vraies URLs GitHub raw
- Git push vers GitHub
- Relance `import_[prefix].js` pour mettre à jour `images[]` dans Firestore

```bash
node scripts/push_images.js "Mon Anime"
```

#### Option `--dry-run`

Valide la détection des noms et IDs **sans aucune modification réelle**.
Effectue uniquement le renommage/conversion (étape B), puis affiche :
- Les copies qui seraient faites vers `otadex-assets`
- Les URLs GitHub raw qui seraient générées
- L'état de chaque variable `app_assets.dart` (vide → à remplir / déjà remplie / introuvable)
- Les commandes git push et import qui seraient lancées

```bash
node scripts/push_images.js "Mon Anime" --dry-run
```

À utiliser systématiquement avant le premier vrai push pour détecter les incohérences de nommage.

### Module partagé `scripts/anime_workflow/naming.js`

Contient la fonction `toVarName(name)` — source unique de vérité pour la conversion
`"Nom Prénom"` → `"nomPrénom"` (camelCase Dart).

Importé par `setup_anime.js` **et** `push_images.js` pour garantir que la variable générée
lors de l'initialisation (liste vide `[]`) correspond exactement à la variable recherchée
lors du remplissage des URLs.

**Ne jamais dupliquer cette logique dans un autre script.**
