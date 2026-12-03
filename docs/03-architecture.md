# 03 — Architecture

> **Statut : révisée le 2026-10-31** avec les décisions de l'équipe (voir §9).
> Les règles de comportement sont dans [02](02-regles-metier.md), pas ici.
> Points encore ouverts : [09](09-points-ouverts.md). Base de données : détail à venir (T01).

## 1. Vue d'ensemble

```
                    ┌──────────────┐
                    │ App Android  │
                    └───┬──────┬───┘
            compte/token │      │  Bearer token
                        ▼      ▼
              ┌────────────┐  ┌──────────────────────────────┐
              │   AUTH     │  │            CORE              │
              │ :3001      │  │ :3000                        │
              │ comptes,   │  │ catalog · collection · goals │
              │ sessions   │  │ history · import/export      │
              │            │  │ profils · amis · échanges    │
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
| **Auth** | `pokeledger-auth` | HTTP :3001 | Comptes, login, mot de passe oublié, crée et supprime les sessions (`auth.sessions`) |
| **Core** | `pokeledger-core-api` | HTTP :3000 | Tout le métier (voir §3), vérifie le token dans `auth.sessions` (lecture seule). **Ne parle jamais à Cardex.** |
| **catalog-sync** | `pokeledger-catalog-sync` | aucun | **Seul** à parler à Cardex : synchronisation en lots **et** vérifications unitaires |

## 2. Règles de l'architecture

1. L'app parle **seulement** à Auth et Core. Jamais à catalog-sync.
2. Auth possède **seul** le schéma `auth`. Core n'a que **deux droits**, en lecture : `SELECT` sur `auth.sessions` et, depuis P2A26E1-199, sur `auth.account_deletions` (jamais `auth.users`, jamais d'écriture).
3. Core vérifie le **token de session en base** (`auth.sessions`, lecture seule), sans appeler Auth ni lire `auth.users` (§6). `userId` = `user_id` de la session (UUID). **Pas de FK SQL** vers `auth.users`.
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
| `profiles`, `social`, `friends` | Profil du compte et avatar, recherche de comptes, demandes d'ami, amis, règle « qui voit quoi » | RM-SOC-01 à 04, RM-SEC-04/06 |
| `trade-offers` | Offres d'échange sur ses possessions, lecture selon la visibilité | RM-SOC-05 |
| `trade-proposals` | Propositions d'échange, acceptation, contact des participants | RM-SOC-06 à 08 |
| `import-export` | Aperçu/application d'import, export | RM-IMX |
| `auth-guard` | Guard de session (lit `auth.sessions`) + garde de rôle `admin` | RM-ACC-14/15 |

## 4. Base de données

Une base `pokeledger`, **un schéma par domaine**, **un rôle par service**
([`postgres/init/01-init.sh`](../postgres/init/01-init.sh)).

```
auth        ← Auth seul          : users (+ role), sessions, secrets de récupération
catalog     ← Core + catalog-sync: sets, cards, card_prices (prix par finition, écrits par catalog-sync), sync_runs, (extensions découvertes par compte)
collection  ← Core               : items, binders, binder_cards, profiles, friend_requests, friendships, trade_offers, trade_proposals, trade_proposal_cards
goals       ← Core               : goals, goal_targets
history     ← Core               : events, import_batches
```

| Rôle | auth | catalog | collection | goals | history |
|---|---|---|---|---|---|
| `auth_svc` | **propriétaire** | – | – | – | – |
| `core_svc` | – | **propriétaire du schéma** | **propriétaire** | **propriétaire** | **propriétaire** |
| `catalog_sync_svc` | – | crée ses tables, lit/écrit les tables Core | – | – | – |

Le schéma `catalog` appartient à `core_svc`, qui continue d'exécuter ses propres migrations.
`catalog_sync_svc` a `USAGE` et `CREATE` sur `catalog` ; les tables qu'il crée lui appartiennent.
Les privilèges par défaut accordent à Core `SELECT` seulement sur ces tables. Pour les tables
créées par Core, les privilèges par défaut accordent à catalog-sync lecture et écriture.

Marketplace (migrations de Core dans `collection`) : `profiles.id` est l'identifiant du compte Auth,
**sans clé étrangère** vers `auth.users` ; une amitié est **une ligne** par paire (`user_low_id < user_high_id`) ;
`trade_proposal_cards` garde un instantané des cartes proposées en retour. Aucune de ces tables ne modifie `items`.

### À modéliser (T01 / P2A26E1-135) — liste de besoins, détail à venir

| Besoin | Règle | Détail |
|---|---|---|
| Possession unique | RM-INV-01/02 | `UNIQUE("userId", "cardId", finish)` + `CHECK(quantity ≥ 1)` |
| Finitions | RM-INV-03 | enum `normal \| holo \| reverse` (**pas** `promo`) |
| Identités d'une carte | RM-CAT-03 | colonnes distinctes : `provider_id`, `collection_number`, `pokedex_numbers` (**tableau**), set, rareté, `is_secret` |
| Carte retirée de Cardex | RM-CAT-15 | `status` (actif/retiré) ; **jamais de suppression** |
| Cartes locales | RM-CAT-12 | carte avec `owner_id`, sans `provider_id`, sans set officiel |
| Extensions découvertes | RM-CAT-08 | table `(user_id, set_id)` |
| Journal de sync | RM-CAT-15 | `catalog.sync_runs` : mode, statut, début/fin, compteurs, erreur, **point de reprise** |
| Prix par finition | FA03 | `catalog.card_prices` (migration de catalog-sync, PR 18 du repo catalog-sync) : `(card_id, finish)` unique, `amount`, `currency`, `source`, `referenced_at`, `referenced_at_is_read_date` ; lue par Core |
| Rôle admin | RM-ACC-15 | `auth.users.role` (`user` \| `admin`) |
| Ordre des classeurs | RM-BND-05 | `position` dans `binder_cards` |
| Inventaire = classeur par défaut | RM-BND-09 | **virtuel** : pas de ligne dans `binders` ; l'API lit `collection.items` du compte |
| Quantité unique | RM-BND-10 | `quantity` **seulement** dans `items` (**une ligne par carte et par finition**, `UNIQUE("userId", "cardId", finish)`) ; `binder_cards` = lien + `position`, **sans** quantité ni état physique |
| Objectifs | RM-GOL-03 | `target_quantity ≥ 1`, `priority` enum `high \| medium \| low` |
| Import idempotent | RM-IMX-06 | `history.import_batches` : clé d'idempotence, statut, bilan |
| Mot de passe oublié | RM-ACC-09 | secrets hachés, expirants, usage unique |
| Index | RM-NFR-02/03 | pagination par curseur ; index `(user_id, …)` ; index recherche Pokédex, nom, set |

## 5. Workflows

### 5.1 Connexion
```
App ──login──► Auth ──crée une ligne dans auth.sessions──► token opaque ──► App
App ──Bearer token──► Core ──SELECT auth.sessions (hash du token)──► user_id + username + role
```

### 5.2 Synchronisation du catalogue
```
Cron (nuit) ─┐
Admin ───────┴─► Core ──job `sync`──► Redis ──► catalog-sync ──► Cardex
POST /admin/catalog/sync {mode}                      │
                                                     ▼ écrit
                                   catalog.sets / cards / sync_runs
Admin ──GET /admin/catalog/sync/:id──► Core ──lit──► catalog.sync_runs
```
- **Mode `full`** : première synchronisation, ou à la demande.
- **Mode `incremental`** (défaut ensuite) : seulement les sets **nouveaux** ou dont le **total de cartes a changé**.
- Pour chaque carte : la liste donne l'essentiel, mais **numéro Pokédex et `evolvesFrom` ne sont que dans le détail** (`/api/cards/{id}`) → un appel de plus par carte. Une synchronisation complète ≈ **21 280 cartes** (≈ 86 pages de 250 + ≈ 21 280 détails) : **limiter le débit et pouvoir reprendre** (point de reprise dans `sync_runs`).
- Upsert par identifiant Cardex (idempotent) ; **aucune suppression** ; une extension en erreur n'arrête pas les autres.
- Route `/admin/*` : session valide **et** `role = admin`.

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

### 5.7 Marketplace d'échange (Core)
```
Compte A ─► POST /trade-offers {itemId, quantity ≤ stock} ─► offre active (le stock ne bouge pas)
Compte B ─► GET /trade-offers ─► voit l'offre si le profil de A est public ou si B est ami de A
Compte B ─► POST /trade-proposals {offerId, quantity, offeredItems?} ─► proposition « en attente »
Compte A ─► accept | reject {expectedRevision} ─► Core relit l'offre et les stocks des deux comptes
A et B ─► GET /trade-proposals/:id/contact ─► messages de contact, seulement si « acceptée »
```
Core lit les profils dans `collection.profiles` (le pseudo vient de la session, jamais de `auth.users`) et ne
parle ni à catalog-sync ni à Cardex dans ce flux. Règles : RM-SOC-01 à 08.

## 6. Contrat de session (remplace le JWT)

Le token est une **chaîne aléatoire sans contenu** (≥ 32 octets). Auth le crée au login.
En base, on ne stocke que son **hash** (SHA-256), jamais le token lui-même.

Table `auth.sessions` (propriété d'Auth) :

| Colonne | Contenu |
|---|---|
| `token_hash` | SHA-256 du token (clé unique) |
| `user_id` | UUID de l'utilisateur (= `user_id` partout) |
| `username` | pseudo du compte (3 à 20 caractères), copie immuable de `auth.users.username` faite par Auth à la création de la session ; jamais le courriel |
| `role` | `user` \| `admin` (copie de `auth.users.role`) |
| `expires_at` | expiration (durée choisie et documentée par Auth) |

- **Core** : `SELECT user_id, username, role FROM auth.sessions WHERE token_hash = $1 AND expires_at > now()`. Rien trouvé ⇒ 401. Core obtient le pseudo par la session : il ne lit jamais `auth.users` ni le courriel.
- **Core n'écrit jamais** dans `auth.*` et ne lit **que** `auth.sessions` et `auth.account_deletions` (voir plus bas).
- **Droit SQL** : `01-init.sh` donne `USAGE` sur le schéma `auth` à `core_svc` ; la migration d'Auth doit ajouter `GRANT SELECT ON auth.sessions TO core_svc;` (le script d'init ne peut pas, la table n'existe pas encore).
- **Logout / suppression de compte / mot de passe réinitialisé** : Auth supprime la ou les lignes ⇒ accès coupé immédiatement.
- **Suppression de compte (P2A26E1-199, RM-ACC-11)** : `DELETE /auth/account` (session + mot de passe actuel). Auth, en une
  transaction, inscrit `user_id` dans `auth.account_deletions`, supprime toutes les sessions et `auth.users`. Core lit cette
  file (`GRANT SELECT ON auth.account_deletions TO core_svc`, dans la migration d'Auth) toutes les minutes, purge ses
  données par `user_id` (une transaction par compte) et note la purge dans `collection.account_purges`, sans jamais
  écrire dans `auth`. Un échec de purge est rejoué au passage suivant ; entre-temps, rien n'est lisible (plus de session).
- **Changement de rôle** (promotion admin manuelle) : supprimer aussi les sessions de l'utilisateur, car `role` est copié.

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
| Secrète | **Aucun drapeau.** `total` d'un set **inclut** les secrètes. Raretés vues : `Rare Secret` (SWSH), `Special Illustration Rare`, `Hyper Rare` (SV) | Classer par **rareté** : liste **fixe dans catalog-sync** (`rare secret`, `rare rainbow`, `illustration rare`, `special illustration rare`, `ultra rare`, `hyper rare`, `rare shining`), établie le 2026-11-09 sur les données Cardex comparées à la taille officielle des sets (TCGdex) ; ne jamais déduire « secrète » du mot « rare » ; raretés sans preuve suffisante (`mega hyper rare`, `shiny rare`…) à vérifier |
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
| Authentification = **session en base** (pas de JWT) | §6 ; remplace le JWT du brouillon |
| Admin = **rôle de la session** | `auth.users.role` copié dans `auth.sessions.role` |
| Carte locale seulement après verdict `absent` ; absences mémorisées ≈ 24 h | RM-CAT-12/14 |
| Limitation de débit du mot de passe oublié : décidée par le repo Auth | – |
| Courriel (fournisseur d'envoi) et hébergement : plus tard / non confirmé | [09](09-points-ouverts.md) |
