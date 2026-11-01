# 03 — Architecture

> **Statut : révisée le 2026-10-31** avec les décisions de l'équipe (voir §9).
> Les règles de comportement sont dans [02](02-regles-metier.md), pas ici.
> Points encore ouverts : [09](09-points-ouverts.md). Base de données : détail à venir (T01).

## 1. Vue d'ensemble

```
                    ┌──────────────┐
                    │ App Android  │
                    └───┬──────┬───┘
            compte/JWT  │      │  Bearer JWT
                        ▼      ▼
              ┌────────────┐  ┌──────────────────────────────┐
              │   AUTH     │  │            CORE              │
              │ :3001      │  │ :3000                        │
              │ comptes,   │  │ catalog · collection · goals │
              │ JWT, reset │  │ history · import/export      │
              └─────┬──────┘  │ routes /admin (rôle admin)   │
                    │         └───────┬─────────────┬────────┘
                    │                 │ jobs        │ lit / écrit
                    │                 ▼             │
                    │             ┌───────┐         │
                    │             │ Redis │         │
                    │             └───┬───┘         │
                    │                 ▼             │
                    │          ┌──────────────┐     │
                    │          │ catalog-sync │─────┼──► CARDEX (API externe)
                    │          │ (sans port)  │     │    SEUL à lui parler
                    │          └──────┬───────┘     │
                    ▼                 ▼             ▼
              ┌─────────────────────────────────────────┐
              │               PostgreSQL                │
              │ auth │ catalog │ collection │ goals │ history │
              └─────────────────────────────────────────┘
```

**3 services applicatifs** + Postgres + Redis :

| Service | Repo | Expose | Rôle |
|---|---|---|---|
| **Auth** | `pokeledger-auth` | HTTP :3001 | Comptes, login, refresh, mot de passe oublié, émet le JWT |
| **Core** | `pokeledger-core-api` | HTTP :3000 | Tout le métier (voir §3), valide le JWT. **Ne parle jamais à Cardex.** |
| **catalog-sync** | `pokeledger-catalog-sync` | aucun | **Seul** à parler à Cardex : synchronisation en lots **et** vérifications unitaires |

## 2. Règles de l'architecture

1. L'app parle **seulement** à Auth et Core. Jamais à catalog-sync.
2. Auth possède **seul** le schéma `auth`. Core ne le lit ni ne l'écrit.
3. Core valide le **JWT en local** (secret partagé `JWT_SECRET`), sans appeler Auth (**risque accepté pour le MVP** : Core détient le secret de signature ; clés asymétriques à l'étude, point [A23](09-points-ouverts.md)). `userId` = claim `sub` (UUID). **Pas de FK SQL** vers `auth.users`.
4. **Cardex : seul catalog-sync lui parle** (lots *et* vérifications unitaires). **Core ne fait jamais de requête à Cardex**, même pour une carte introuvable : il demande à catalog-sync via Redis (§5.4).
5. **Redis** : files de jobs entre Core et catalog-sync (`sync`, `verify`) **+** mémoire courte des absences confirmées. Auth n'utilise pas Redis.
6. **Import/export** = **module de Core** (requêtes synchrones). Pas de worker, pas de repo séparé.
7. **Multi-repos** : chaque service a son repo ; ce repo d'orchestration les assemble.
8. Statut des opérations longues (sync) : **polling** `GET …/:id`. Pas de push.

## 3. Contenu de Core (modules)

| Module | Fait | Règles |
|---|---|---|
| `catalog` | Lecture sets/cartes (base locale), recherche/filtres, `/match` (scan), `verify`, routes admin de sync | RM-CAT, RM-SCN |
| `collection` | Inventaire, doubles, classeurs | RM-INV, RM-BND |
| `goals` | Objectifs/wishlist, progression | RM-GOL |
| `history` | Journal, statistiques | RM-HIS, RM-STA |
| `import-export` | Aperçu/application d'import, export | RM-IMX |
| `auth-guard` | Guard JWT commun + garde de rôle `admin` | RM-ACC-14/15 |

## 4. Base de données

Une base `pokeledger`, **un schéma par domaine**, **un rôle par service**
([`postgres/init/01-init.sh`](../postgres/init/01-init.sh)).

```
auth        ← Auth seul          : users (+ role), refresh tokens, secrets de récupération
catalog     ← Core + catalog-sync: sets, cards, sync_runs, (extensions découvertes par compte)
collection  ← Core               : items, binders, binder_cards
goals       ← Core               : goals, goal_targets
history     ← Core               : events, import_batches
```

| Rôle | auth | catalog | collection | goals | history |
|---|---|---|---|---|---|
| `auth_svc` | **propriétaire** | – | – | – | – |
| `core_svc` | – | **propriétaire** | **propriétaire** | **propriétaire** | **propriétaire** |
| `catalog_sync_svc` | – | lecture + écriture | – | – | – |

> ⚠ Les droits de `catalog_sync_svc` passent par `ALTER DEFAULT PRIVILEGES FOR ROLE core_svc` :
> ils ne s'appliquent qu'aux tables **créées par `core_svc`**. Les migrations Core
> s'exécutent donc **avec `core_svc`**.

### À modéliser (T01 / P2A26E1-135) — liste de besoins, détail à venir

| Besoin | Règle | Détail |
|---|---|---|
| Possession unique | RM-INV-01/02 | `UNIQUE(user_id, card_id, finish)` + `CHECK(quantity ≥ 1)` |
| Finitions | RM-INV-03 | enum `normal \| holo \| reverse` (**pas** `promo`) |
| Identités d'une carte | RM-CAT-03 | colonnes distinctes : `provider_id`, `collection_number`, `pokedex_numbers` (**tableau**), set, rareté, `is_secret` |
| Carte retirée de Cardex | RM-CAT-15 | `status` (actif/retiré) ; **jamais de suppression** |
| Cartes locales | RM-CAT-12 | carte avec `owner_id`, sans `provider_id`, sans set officiel |
| Extensions découvertes | RM-CAT-08 | table `(user_id, set_id)` |
| Journal de sync | RM-CAT-15 | `catalog.sync_runs` : mode, statut, début/fin, compteurs, erreur, **point de reprise** |
| Rôle admin | RM-ACC-15 | `auth.users.role` (`user` \| `admin`) |
| Ordre des classeurs | RM-BND-05 | `position` dans `binder_cards` |
| Objectifs | RM-GOL-03 | `target_quantity ≥ 1`, `priority` enum `high \| medium \| low` |
| Import idempotent | RM-IMX-06 | `history.import_batches` : clé d'idempotence, statut, bilan |
| Mot de passe oublié | RM-ACC-09 | secrets hachés, expirants, usage unique |
| Index | RM-NFR-02/03 | pagination par curseur ; index `(user_id, …)` ; index recherche Pokédex, nom, set |

## 5. Workflows

### 5.1 Connexion
```
App ──login──► Auth ──JWT (sub, role)──► App ──Bearer JWT──► Core (vérifie la signature)
```

### 5.2 Synchronisation du catalogue
```
Cron (nuit) ─┐
Admin ───────┴─► Core ──job `sync`──► Redis ──► catalog-sync ──► Cardex
POST /admin/catalog/sync?mode=…                      │
                                                     ▼ écrit
                                   catalog.sets / cards / sync_runs
Admin ──GET /admin/catalog/sync/:id──► Core ──lit──► catalog.sync_runs
```
- **Mode `full`** : première synchronisation, ou à la demande.
- **Mode `incremental`** (défaut ensuite) : seulement les sets **nouveaux** ou dont le **total de cartes a changé**.
- Pour chaque carte : la liste donne l'essentiel, mais **numéro Pokédex et `evolvesFrom` ne sont que dans le détail** (`/api/cards/{id}`) → un appel de plus par carte. Une synchronisation complète ≈ **21 280 cartes** (≈ 86 pages de 250 + ≈ 21 280 détails) : **limiter le débit et pouvoir reprendre** (point de reprise dans `sync_runs`).
- Upsert par identifiant Cardex (idempotent) ; **aucune suppression** ; une extension en erreur n'arrête pas les autres.
- Route `/admin/*` : JWT valide **et** `role = admin`.

### 5.3 Scan puis ajout
```
Téléphone : caméra + OCR
   └─► Core POST /catalog/match ──► cherche dans catalog (local) ──► ≤ 10 candidats
        └─ introuvable ? ──► §5.4
Utilisateur choisit carte + finition + quantité ─► confirme
   └─► Core ajoute (collection) + événement (history)   [même transaction]
```
Le scan et la recherche **ne créent jamais** de possession.

### 5.4 Vérification d'une carte absente de la base locale
```
Core /match ─► introuvable en local
   └─► Core ajoute un job `verify` (Redis) et attend le résultat (≈ 3 s max)
          catalog-sync ─► Cardex (1 requête)
              ├─ trouvée ─────────► l'écrit dans catalog ─► verdict `found`
              ├─ 404 / liste vide ─► verdict `absent`
              └─ erreur / quota ───► verdict `unavailable`
   Aucun résultat à temps ─► Core répond `unavailable`
```
- Route explicite : `POST /catalog/verify` `{ type: card|set, critères }` → `found | absent | unavailable`.
- « Non répertoriée » **uniquement** sur `absent`. Une panne n'est jamais « absente ».
- Créer une **carte locale** exige un verdict `absent` récent.
- Les **absences confirmées** sont mémorisées ≈ 24 h (Redis) pour ménager le quota.
- Recherche côté Cardex : `GET /api/cards?setId=…&name=…` (puis comparer le numéro) ou `GET /api/cards/{id}` (404 = absente). Cardex n'a **pas** de filtre par numéro de collection ni par Pokédex.

### 5.5 Import (fusion) et export — tout dans Core
```
Import : fichier ─► Core /import/preview ─► aperçu (reconnu / non reconnu, existant + ajout = résultat)
         confirmation ─► Core /import/apply (idempotent par lot)
                          └─► collection + UN événement « Import » (history)
Export : App ─► Core /export ─► fichier (cartes, finitions, quantités)
```
Limite de taille de fichier documentée (RM-IMX-09).

### 5.6 Mot de passe oublié (Auth)
```
App ─► Auth /forgot (réponse neutre) ─► courriel avec secret (expirant, usage unique)
App ─► Auth /reset (secret + nouveau mot de passe) ─► ancien mot de passe invalide
```
Limitation de débit : à définir par le repo Auth (proposition : par IP en mémoire + par compte en base).

## 6. Contrat JWT

| Claim | Contenu |
|---|---|
| `sub` | UUID de l'utilisateur (= `user_id` partout) |
| `role` | `user` \| `admin` |
| `exp` | expiration courte (access) ; refresh token long, géré par Auth |

Signature : secret partagé `JWT_SECRET`. JWKS / rotation avancée : hors MVP.

## 7. Contrats d'API

À produire **avant** l'intégration : routes, JSON, types, pagination, codes HTTP,
**format d'erreur commun**, exemples (pour les mocks Android). Swagger/OpenAPI dans
chaque repo. Responsables : Logan Archambault Vallée et Galilée Wandji.

## 8. Choix techniques

| Couche | Choix | Alternative |
|---|---|---|
| Mobile | Kotlin + Jetpack Compose | React Native |
| Caméra/OCR | CameraX + ML Kit (latin) | Camera2 / Tesseract |
| Serveur | NestJS / TypeScript, REST | Laravel |
| Données | PostgreSQL + Prisma (migrations versionnées) | TypeORM |
| Catalogue | **Cardex** (décidé) | TCGdex (repli) |
| Jobs | BullMQ sur Redis | – |
| Tests | Jest, Supertest, ESLint / JUnit, tests Compose, Android Lint | Vitest, detekt |
| CI | Bitbucket (outil exact à confirmer) | – |

### Cardex — résultat du prototype (2026-10-31, appels réels)

**Verdict : Cardex est retenu — viable, avec 3 ajustements.**

| Sujet | Constaté | Conséquence |
|---|---|---|
| Accès | Les `GET` répondent **sans clé** (jusqu'à preuve du contraire) ; quotas inconnus | Obtenir une clé gratuite par prudence |
| Volume | **198 sets**, **21 280 cartes** ; page max **250** | Synchronisation paginée |
| ID carte | `swsh3-136`, `base2-51` (set + numéro) | Utiliser comme `provider_id` (texte opaque) |
| Numéro Pokédex | `nationalPokedexNumbers` : **tableau** (`[133]`, `[]` pour Dresseur) — **détail seulement** | Stocker un tableau ; 1 appel détail/carte à la sync |
| Lignée | `evolvesFrom` (nom, ex. `"Sentret"`) — détail seulement | Tri par lignée possible quand présent (RM-BND-06) |
| Secrète | **Aucun drapeau.** `total` d'un set **inclut** les secrètes. Raretés vues : `Rare Secret` (SWSH), `Special Illustration Rare`, `Hyper Rare` (SV) | Classer par **rareté** (liste configurable) — **à valider** |
| Finitions | `hasHolo / hasNormal / hasReverse` = **null** dans nos échantillons ; les clés de `tcgplayerPricingDetail` (`normal`, `reverseHolofoil`, `1stEdition`) donnent un indice | **Déduire** des clés de prix si présentes, sinon proposer les 3 |
| Carte absente | `GET /api/cards/{id}` → **404** | Verdict `absent` clair |
| Filtres liste | `name, setId, rarity, supertype, type` seulement | Recherche Pokédex/numéro **sur notre base locale** |
| Sources | Mélange `pokemontcgio` et `tcgdex` selon le set | Données hétérogènes : tolérer les champs nuls |

## 9. Décisions prises (2026-10-31)

| Décision | Effet |
|---|---|
| Catalogue = **Cardex** (prototype fait) | Remplace TCGdex du brouillon |
| Finitions = normal / holo / reverse | `promo` retiré |
| **Multi-repos** | Remplace le monorepo du brouillon |
| Import/export = module de Core | Worker `import-export` supprimé |
| **Core ne parle jamais à Cardex** ; catalog-sync fait lots *et* vérifications | §5.2, §5.4 |
| Sync : `full` au début, puis `incremental` ; admin manuel via Core | §5.2 |
| Admin = **rôle dans le JWT** | `auth.users.role`, claim `role` |
| Carte locale seulement après verdict `absent` ; absences mémorisées ≈ 24 h | RM-CAT-12/14 |
| Limitation de débit du mot de passe oublié : décidée par le repo Auth | – |
| Courriel (fournisseur d'envoi) et hébergement : plus tard / non confirmé | [09](09-points-ouverts.md) |
