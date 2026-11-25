# Proposition — chargement du catalogue Cardex à la demande (P2A26E1-203)

Statut : **proposition de conception, non validée** (aucun code, aucune requête à Cardex). Validation requise par l'équipe, la PO et Android (§8).
Versions lues : core-api `7510ef7`, catalog-sync `7725ce8`, infra `bf8eee9` (`develop`, 2026-11-24).
Règles liées : RM-CAT-02, 07, 13, 14, 15 ([02](02-regles-metier.md)) ; flux actuels : [03 §5.2 et §5.4](03-architecture.md).

## 1. Constat actuel

- `GET /catalog/cards` et `/catalog/sets` (Core) paginent **uniquement** `catalog.*` ; une carte absente de la base n'apparaît pas, sans autre signal.
- Core n'appelle catalog-sync que pour deux choses : le job `sync` (admin, mode `full`/`incremental`, cron 24 h) et le job `verify` (`POST /catalog/verify`, ajout d'une possession, carte locale). `verify` attend 3 s (`VERIFY_TIMEOUT_MS`), rend `found | absent | unavailable`, et mémorise les absences 24 h dans Redis.
- catalog-sync est le seul client Cardex (`CardexCatalogClient`) : `pageSize` 1 à 250, timeout 10 s, `CARDEX_MIN_INTERVAL_MS` entre requêtes, 3 relances (429, 5xx, réseau, délai) avec attente 500 ms à 30 s et `Retry-After` respecté.
- `iteratePages` **prouve** la complétude d'une liste (somme des éléments = `totalCount`, pages pleines, pas de doublon, pagination stable) ; sinon erreur (`truncated_pagination`, etc.) : jamais de résultat partiel pris pour complet.
- ID : `catalog.cards.id` est l'ID interne, `provider_id` (unique) l'ID Cardex (`swsh3-136`). Upsert par `provider_id` ; un `sync` complet d'extension marque `retired` les cartes absentes du lot.
- Le détail d'une carte (`/api/cards/{id}`) est nécessaire pour numéro Pokédex, `evolvesFrom` et prix : 1 requête par carte.

## 2. Capacités de Cardex

| Capacité | État | Source |
|---|---|---|
| `GET /api/sets`, `/api/sets/{id}`, `/api/sets/{id}/cards`, `/api/cards`, `/api/cards/{id}` | Vérifié | cardex-api.dev ; `cardex.client.ts` |
| Filtres de liste : `name`, `setId`, `rarity`, `supertype`, `type` ; pas de filtre numéro ni Pokédex | Vérifié (prototype 2026-10-31) | [03 §8](03-architecture.md) |
| Pagination `page`/`pageSize`, réponse avec `totalCount`, `totalPages`, `pageSize` ; max 250 | Vérifié **dans le code** (validation stricte) et au prototype | `cardex.validation.ts` |
| Complétude d'une liste prouvable par `totalCount` | Vérifié dans le code | `iteratePages` |
| Carte absente : `404` sur `/api/cards/{id}` | Vérifié (prototype) | doc 03 |
| Sans clé : 100 requêtes/jour/IP ; clé gratuite lève la limite | Vérifié (doc publique + README catalog-sync) | cardex-api.dev |
| Cartes « pas encore enrichies » (`enrichedAt`) : données de jeu et prix absents tant qu'elles ne le sont pas ; l'enrichissement continue par blocs | Vérifié (doc publique) ; **impact non mesuré** | cardex-api.dev |
| Page Swagger (`/swagger`) | Illisible par extraction de page (rendu JavaScript) | – |

**Non vérifié** (aucune clé n'existe ici ; essais à faire avec la clé de dev, **depuis catalog-sync, jamais Core**, sur un petit échantillon) :

1. `name` : « contient » ou « égal » ? Sensible à la casse et aux accents ? (essai : `name=pika`, `name=Pikachu`, `name=PIKACHU`). Le code compare de toute façon lui-même ensuite.
2. Ordre des résultats stable entre deux appels et entre pages ? (essai : même requête deux fois, comparer l'ordre des IDs).
3. `pageSize` > 250 : rejeté ou tronqué ? (le client ne l'envoie jamais).
4. En-têtes de débit (`X-RateLimit-*`, `Retry-After` sur 429) et quota **avec clé** : inconnus, aucun tarif connu.
5. Recherche `name` seul (sans `setId`) : `totalCount` fiable, sans plafond de pages ?
6. Part de cartes non enrichies et délai d'enrichissement d'un nouveau set (RM-CAT-10).
7. Fréquence des `totalCount` incohérents avec `sets.total` (P2A26E1-197).

## 3. Flux proposé

```
App ─GET /catalog/cards?...─► Core ─SELECT─► catalog.* (toujours)
                               │ réponse immédiate : items + coverage
                               └─ couverture absente/expirée : job `hydrate` (Redis, BullMQ)
                                        catalog-sync ─► Cardex (pages de liste)
                                              └─► upsert catalog.cards + catalog.fetch_coverage
App ─même requête, plus tard─► Core ─SELECT─► résultats complétés
```

- Core **ne lit que la base** et ne fait que **poster** un job ; il n'attend pas. `verify` reste inchangé pour les cartes uniques.
- Seul catalog-sync appelle Cardex ; l'app ne parle ni à catalog-sync ni à Cardex.
- Demandes hydratables, limitées à ce que Cardex sait filtrer : `{ setId }` (toute l'extension) et `{ setId?, name }` (recherche). Les filtres Pokédex, numéro, secrète restent locaux et ne déclenchent rien.

## 4. Règles

- **Clé de couverture** : `setId` + `name` normalisé (minuscules, espaces réduits) → table `catalog.fetch_coverage(key unique, set_id, name, complete bool, total_count, fetched_at, expires_at, last_error_code, last_error_at)` (migration catalog-sync, `SELECT` pour Core).
- **Fraîcheur** (proposée) : une couverture `complete` vaut **24 h** (cadence du `sync` incrémental, des prix et des absences). Ensuite la réponse reste servie depuis la base et un `hydrate` est relancé en arrière-plan. `hydrate` ne supprime ni ne retire jamais de carte (seul le `sync` d'extension complet marque `retired`).
- **Cache** : la base **est** le cache ; pas de second cache de résultats. Redis ne sert qu'au verrou et à l'absence 24 h déjà en place.
- **Déduplication** : (1) `jobId` BullMQ déterministe (hash de la clé de couverture) : un seul job en attente par clé ; (2) verrou Redis `NX` d'exécution par clé ; (3) upsert par `provider_id` unique, jamais d'insertion brute ; (4) pas d'`hydrate` pendant un `sync` complet de la même extension (verrou `acquireSyncLock` existant ; sinon report).
- **Quotas** : file `hydrate` à débit borné (limiteur BullMQ + `CARDEX_MIN_INTERVAL_MS`), **budget quotidien** de requêtes compté dans Redis (proposé : 50 requêtes/jour sans clé, 50 % du quota connu avec clé). Budget épuisé : aucun appel, `coverage = unavailable`, reprise le lendemain. Priorité : `verify` > `hydrate` > `sync`. Maximum **4 pages de liste (1 000 cartes)** par `hydrate` ; au-delà `complete = false` et synchro de fond (§6). `hydrate` ne lit que les **résumés** de liste ; les détails (Pokédex, prix) restent au `sync` et au `verify`.
- **Pannes** : après les relances existantes, `last_error_*` est écrit et `complete` reste inchangé. **Jamais de faux « absent »** : un résultat n'est « vide » que si Cardex a répondu `totalCount = 0` (alors `complete = true`) ; timeout, 429, 5xx, `invalid_response`, budget épuisé ⇒ `unavailable`.
- **Pagination** : Core pagine la base (tri par `id`, comme aujourd'hui) ; l'app ne voit jamais les pages Cardex. Le contenu ne change que par **ajout** de cartes (jamais de retrait) : l'app tolère un `total` qui augmente entre deux pages.
- **Préservation des IDs** : upsert par `provider_id` ; `catalog.cards.id` n'est jamais modifié ni réutilisé ; possessions, classeurs et objectifs gardent leurs références. Les cartes locales (RM-CAT-12, `owner_id`) ne sont jamais touchées ni fusionnées.

## 5. Contrat (changement additif de Core)

Une seule évolution, **optionnelle et rétrocompatible** : `GET /catalog/cards` et `GET /catalog/sets` ajoutent à la réponse `{ items, page, pageSize, total }` le champ :

```json
"coverage": "complete" | "partial" | "refreshing" | "unavailable"
```

- `complete` : couverture valide et complète ; `refreshing` : `hydrate` demandé ou en cours, résultats = contenu actuel de la base ; `partial` : complétude non prouvée (§4 plafond, §6) ; `unavailable` : dernière tentative en panne ou budget épuisé.
- Aucune valeur ne signifie « absent » : l'absence d'une carte n'est un verdict que via `POST /catalog/verify` (inchangé, RM-CAT-14).
- Aucun nouveau paramètre ni route ; sans lire le champ, Android actuel reste valide. À reporter dans `routes.md` et RM-CAT si accepté.

## 6. Limites et besoins de synchro de fond

- Complétude **prouvée seulement** pour `{ setId }` et pour une recherche dont `totalCount` ≤ 1 000 et cohérent ; sinon `partial`.
- Extension nouvelle absente de `catalog.sets` : il faut un `sync` (liste des sets) ; `hydrate` ne découvre pas d'extensions.
- Recherches par Pokédex, numéro, rareté, secrète : locales, **donc incomplètes tant que la base l'est** → `sync` full nécessaire (≈ 21 280 cartes, ≈ 86 pages + détails ; impossible sans clé).
- Prix, Pokédex, `evolvesFrom` : détail seulement (sync de fond ou `verify`).
- Cartes retirées de Cardex : détectées uniquement par la synchro d'extension complète.
- Cartes non enrichies côté Cardex : champs absents signalés (RM-CAT-04), jamais inventés.

## 7. Plan d'implémentation et critères mesurables

1. **Vérifier les 7 points non vérifiés du §2** (clé de dev, depuis catalog-sync) et consigner les résultats ici. Critère : tous tranchés ou marqués bloquants.
2. **catalog-sync** : migration `fetch_coverage`, job `hydrate`, `jobId` déterministe, verrou, budget quotidien ; tests avec `fetch` simulé.
3. **Core** : lecture de `fetch_coverage`, calcul de `coverage`, envoi du job sans attente (erreur Redis ignorée) ; tests Supertest.
4. **Doc** : `routes.md`, RM-CAT, 03 §5.2/§5.4, retrait de A30 de [09](09-points-ouverts.md).
5. **Android** : afficher `coverage` (non bloquant), relancer la liste si `refreshing`.

Les étapes 2 et 3 sont indépendantes (champ optionnel). Critères (tests automatisés, Cardex simulé) :

| Scénario | Critère mesurable |
|---|---|
| Cache vide | 1re requête : `200` en < 500 ms depuis la base, `coverage = refreshing`, **exactement 1** job `hydrate` créé. Après le job : même requête → `complete`, au moins `totalCount` cartes, IDs identiques à ceux d'un `sync` full |
| Cache partiel (liste incomplète) | `coverage = partial` ou `refreshing` ; aucune carte déjà en base perdue ni dupliquée (`provider_id` unique) ; `total` ne diminue jamais ; l'`hydrate` suivant atteint `complete` |
| Panne Cardex (timeout, 429, 5xx, budget épuisé) | `200`, `coverage = unavailable`, items de la base intacts, **0** verdict « absent », `last_error_code` écrit, relances ≤ `CARDEX_MAX_RETRIES`, 0 requête au-delà du budget |
| 2e requête servie du cache | Dans les 24 h : **0** requête Cardex, **0** job créé, `coverage = complete`, résultat identique à la 1re (mêmes IDs, même ordre) |
| Concurrence | 10 requêtes simultanées sur la même clé : 1 seul job, au plus 1 appel Cardex par page |
| IDs | Après `hydrate` puis `sync` : aucun `catalog.cards.id` modifié ; possessions existantes toujours résolues |

## 8. À faire valider

- **Équipe backend** : TTL 24 h, budget quotidien, plafond 4 pages/1 000 cartes, priorités de file, table `fetch_coverage`, ordre avec `sync`.
- **PO** : le chargement à la demande reste-t-il voulu vu le quota (100/jour/IP sans clé) ? Une clé Cardex pour chaque environnement ? (voir A28)
- **Android** : champ `coverage` additif, 4 valeurs, comportement de l'écran et relance.
- **Client** : RM-CAT-10 (délai de publication d'un nouveau set).

Cette proposition n'a **pas** été validée. CI et requêtes API : non applicables (ticket de conception, document seul, aucun code modifié).
