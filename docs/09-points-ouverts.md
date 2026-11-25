# 09 — Points ouverts et incohérences

Deux listes : **A** décisions à prendre, **B** contradictions entre documents sources.
Quand un point est tranché : le retirer d'ici, l'écrire dans [02](02-regles-metier.md)
(et [05](05-decisions-client.md) si c'est le client), le tout **dans le même changement**.

> Décisions déjà prises le 2026-10-31 (Cardex, finitions, multi-repos, import/export dans Core,
> modes de sync, rôle admin, vérification unitaire) : voir [03 §9](03-architecture.md#9-décisions-prises-2026-10-31).

> Règle pour agents : sur un sujet listé ici, **ne choisis pas en silence**.
> Propose une option, signale-la, demande confirmation.

## A. Décisions à prendre

| # | Point | Qui décide | Règles | Recommandation (non actée) |
|---|---|---|---|---|
| A1 | Complétion d'un set : **toutes les finitions** ou **une** par carte ? | Client | RM-GOL-11 | **Règle provisoire appliquée** dans Core (PR n°26) et le frontend : **toutes les finitions additionnées** (PO, 2026-11-13). Le calcul est isolé (`goal-view.ts`) : si le client choisit une finition par carte, seul le calcul de « atteinte » change, pas le format — à valider avec le client |
| A2 | Visibilité des extensions : seulement après scan, ou tout le catalogue ? Délai pour un nouveau set ? | Client | RM-CAT-08/10 | Suivre la note client (découverte par scan) pour la vue collection ; catalogue global consultable |
| A3 | Format d'échange + preuve de compatibilité avec une app externe | Équipe (RU15/16) | RM-IMX-02 | **Recherche faite le 2026-10-31** (sources ci-dessous) : aucun standard universel. Proposition : « PokeLedger CSV v1 » UTF-8 avec clés lisibles (set, numéro de collection, nom, finition, quantité) + `cardex_id`. À **prouver** en important/exportant un vrai fichier d'une app de référence |
| A4 | Politique de **modifications simultanées** (multi-appareils) | Équipe/architecture | RM-ACC-13 | Incréments atomiques pour les quantités ; versionnage optimiste ailleurs |
| A5 | **Suppression de compte** : oui/non, cascade, délai | Équipe | RM-ACC-11 | 🟡 Implémentée par P2A26E1-199 selon la proposition du ticket, **à confirmer par la PO** : immédiate, mot de passe exigé, tout est supprimé ; Auth inscrit la purge dans `auth.account_deletions`, Core purge par `user_id` (job, pas de FK cross-schéma). Reste ouvert : garder ou non une trace « compte supprimé » chez l'autre participant d'un échange accepté (aujourd'hui supprimé). |
| A6 | Connexion par courriel, username ou les deux ; règles de normalisation | Équipe | RM-ACC-02/07 | Les deux acceptés ; courriel en minuscules ; username insensible à la casse |
| A7 | Canal/fournisseur d'envoi du **mot de passe oublié**, durée de validité, sort des sessions | Équipe | RM-ACC-09/10 | Courriel transactionnel ; 15–60 min ; révoquer les refresh tokens |
| A8 | Rate limiting du mot de passe oublié alors qu'**Auth n'utilise pas Redis** | Architecture | RM-ACC-09 | **Proposé** : garder Auth sans Redis. Limite par IP via `@nestjs/throttler` (mémoire, suffisant pour 1 instance et 100–200 comptes) + limite **par compte en base** (nb de secrets de récupération créés/heure, tentatives max par secret). Si Auth passe à plusieurs instances : stockage du throttler → Redis et amender la règle n°10 |
| A9 | Consentement/visibilité sociale (amis) : **tranché en partie** (visibilité `public`/`private`, privé par défaut, contact réservé aux participants d'une proposition acceptée : [02](02-regles-metier.md) RM-SOC-02 et RM-SOC-08, décisions de la PO du 13 novembre 2026 du `trades-contract.md` du frontend, appliquées par `SocialGraphService` de Core). **Reste ouvert** : le consentement explicite et révocable pour **consulter la collection ou les classeurs d'un autre compte** (RM-SEC-05) ; le `social-contract.md` du frontend propose `GET /profiles/{profileId}/binders` mais Core ne l'a pas | Client (si retenu) | RM-SEC-05 | Demande d'ami acceptée + visibilité par défaut « privée » (non actée pour la consultation) |
| A10 | **Hébergement** du serveur et de la base (livrable) | Équipe | – | À confirmer rapidement ; impacte HTTPS, secrets, sauvegardes |
| A11 | Quotas/conditions/licences de **Cardex** (données et images) | Backend (S. Bouchard) | RM-CAT-02 | Spec lue le 2026-10-31 : API communautaire gratuite, clé reçue par courriel, `GET /api/cards|sets|sets/{id}/cards` paginés ; **schéma des cartes, limites/quotas, en-tête de la clé : non documentés** → **prototype fait le 2026-10-31** ([03 §8](03-architecture.md)) ; **constaté le 2026-11-11** : sans clé, **100 requêtes par jour et par IP** (réponse `429`, message « Limite de 100 requêtes/jour atteinte pour cette IP ») ; la clé gratuite (`POST /api/keys/register`, courriel de confirmation) se passe dans l'en-tête **`X-Api-Key`** et lève cette limite ; catalog-sync l'envoie quand `CARDEX_API_KEY` est remplie (`.env` de ce repo, puis `docker compose up -d --force-recreate catalog-sync`). Une synchro complète sans clé échoue donc en `partial` ; reste : valider les raretés « secrètes » sur plus de sets |
| A12 | Le numéro Pokédex est-il **imprimé et lisible** sur les cartes ? | Frontend (A. De Guise) | RM-SCN-12 | Prototype OCR sur cartes réelles |
| A13 | Outil de **CI** Bitbucket (Pipelines ?) | Équipe | EN05 | Bitbucket Pipelines (même plateforme) |
| A14 | Migrations Prisma et **multi-schémas** (schéma de `_prisma_migrations`, `public` révoqué) | Backend | [04](04-infra.md) | Valider tôt avec un spike |
| A15 | minSdk / targetSdk / compileSdk | Frontend | RM-NFR-05 | SDK stables récents ; pas de legacy |
| A16 | Simultanéité de charge cible | Équipe | RM-NFR-02 | Définir un protocole (k utilisateurs concurrents) |
| A17 | Validation formelle du compte rendu par M. Leduc | Équipe → Client | – | À obtenir et consigner |
| A18 | **Finitions disponibles par carte** : Cardex ne les fournit pas de façon fiable | Équipe (+ client si besoin) | RM-INV-03 | Déduire des clés de prix ; sinon proposer les 3 finitions |
| A19 | **Cartes secrètes** : pas de drapeau Cardex (classification par rareté) | Équipe / client | RM-CAT-05 | Liste de raretés configurable, validée sur plusieurs sets (SWSH, SV, anciens) |
| A20 | **Coût de la synchronisation complète** (~21 280 détails) et quotas Cardex | Backend | RM-CAT-15 | Limiter le débit, point de reprise, clé gratuite ; mesurer la durée réelle |
| A21 | Limitation de débit du mot de passe oublié | **Repo Auth** | RM-ACC-09 | (décision déléguée au repo Auth) |
| A22 | Fournisseur d'envoi de courriels | Plus tard | RM-ACC-09 | – |
| A23 | ✅ **Tranché** : sessions en base à la place du JWT ([03 §6](03-architecture.md)). Reste à fixer par Auth : durée de session, nettoyage des sessions expirées | Auth | RM-ACC-14/15 | – |
| A24 | **RM-INV-08, `PATCH` finition + quantité** quand la finition visée existe : la quantité saisie remplace celle de la source **avant** la fusion (2 holo + 4 reverse, saisie 3 → 7 reverse). Avant, Core refusait (`400`) | Équipe / client | RM-INV-08 | Règle proposée par le frontend (l'écran d'édition envoie toujours les deux champs), **implémentée dans la PR 25 de Core, à valider en revue** |
| A25 | **Classement des raretés** pour `sort=rarity` (« les plus rares d'abord ») : liste fixe dans `src/cards/rarity-rank.ts`, bâtie sur les raretés réelles de `catalog.cards` ; inconnue ou absente = à la fin | Client | RM-INV-12 | Faire confirmer l'ordre par le client ; il faudra l'étendre quand la synchro complète apportera d'autres raretés |
| A26 | **Routes qu'Android appelle et que Core n'a pas** : `GET /sets`, `GET /pokemon`, `GET /collection/sets`, `GET /collection/summary`, `POST /collection/local-cards` (flux `verificationId` ; Core a `POST /collection/items/local` avec un autre corps), photo et couverture d'un exemplaire, tri du nom par pertinence, normalisation du numéro de collection (`133`, `0133`, `133/165`), extension « non prise en charge » (`403`, RM-CAT-09) | Backend | RM-CAT-09/13, RM-SCN | Tâches à part (Jira P2A26E1-151 pour le suivi), une PR par fonction |
| A27 | **Identifiants texte** : Android lit l'`id` d'une possession comme un texte ; Core l'envoie en texte pour l'inventaire (PR 25) mais les **classeurs** gardent des entiers (`binderId`, `itemId`) et d'autres écarts avec `binders-contract.md` | Backend | RM-BND | Même traitement que l'inventaire dans une PR dédiée aux classeurs |
| A28 | **Prix de la collection (FA03, P2A26E1-49)** : fournisseur, devise et fraîcheur non validés par le client. Proposition livrée : prix `market` TCGplayer (Cardex, même clé que le reste), par finition, en **USD** (Cardex n'indique pas la devise ; supposée), conservés par catalog-sync à chaque lecture de détail ; les extensions tcgdex n'ont pas de prix ; aucun prix pour les cartes personnelles. **Finitions** : `normal` = `normal`, `holo` = `holofoil`, `reverse` = `reverseHolofoil` ; les autres variantes TCGplayer sont ignorées et une variante absente donne `unknown`. **Fraîcheur** : aucune limite d'âge n'est fixée ; une carte jamais relue garde son prix, daté par `referencedAt` (limite à choisir avec le client). **Coût** : pas de tarif connu pour la clé Cardex ; sans clé, 100 requêtes par jour et par IP (voir `routes.md`) | Équipe / client | FA03 | Décisions à prendre avec le client **et le frontend** (le contrat Android actuel a une devise ISO et un seul motif `unknown`) : devise supposée à signaler ou non (`currency` nul, ou champ de confirmation), motifs distincts (carte personnelle, source sans prix, pas encore synchronisée), fournisseur, âge maximal d'un prix. Si des motifs distincts ou une pagination sont retenus, **le contrat Android devra évoluer** (changement de rupture à planifier). Règles : RM-PRI-01 à 05 ; l'app lit `GET /collection/valuation` (une seule devise par réponse) |
| A29 | **Marketplace d'échange, points que le contrat du frontend laisse à trancher avec le backend** (`trades-contract.md`, « Reste à trancher ») : offres concurrentes et réservations, contre-offres ou troc carte contre carte, confirmation de l'échange physique (N3.10), durée de conservation des demandes refusées. Aucune décision de la PO ; Core n'a pas de réservation ; **la confirmation (N3.10) est implémentée selon une règle proposée (RM-SOC-09, P2A26E1-198) à valider : un seul participant confirme, sans effet sur les stocks, contact fermé après `completed`** | PO / client | RM-SOC-05 à 09 | Aucune : à proposer et confirmer avant tout développement |
| A30 | **Catalogue Cardex à la demande (P2A26E1-203)** : proposition de job `hydrate` (catalog-sync seul appelle Cardex, Core lit la base) et champ additif `coverage` (`complete`/`partial`/`refreshing`/`unavailable`) sur les listes du catalogue. Rien n'est implémenté ni validé ; 7 capacités Cardex non vérifiées faute de clé | Équipe / PO / Android | RM-CAT-02/07/13/14/15 | Valider TTL 24 h, budget de requêtes, plafond 1 000 cartes, champ `coverage` : [proposition](proposition-catalogue-a-la-demande.md) |

## B. Contradictions entre sources

| # | Brouillon d'architecture | Dossier de démarrage / Jira / client | Traitement retenu dans la doc |
|---|---|---|---|
| B1 | Catalogue = **TCGdex** ; ID carte = ID TCGdex (`swsh3-136`) | Catalogue = **Cardex** (TCGdex = alternative) | ✅ **TRANCHÉ 2026-10-31 : Cardex.** Ne pas figer d'ID au format TCGdex ; `provider_id` opaque |
| B2 | Finitions `normal\|holo\|reverse\|promo` | Client : **normale, holo, reverse** seulement | ✅ **TRANCHÉ 2026-10-31 : suivre le client** — enum `normal/holo/reverse`, `promo` retiré |
| B3 | Export **CSV `card_id,finish,quantity`** déjà fixé | Format **à rechercher**, compatibilité externe démontrée ; CSV = piste | Format ouvert (A3) |
| B4 | **Monorepo** `apps/*` + `packages/shared` | **Multi-repos** Bitbucket assemblés ici | ✅ **TRANCHÉ 2026-10-31 : multi-repos** (comme ce repo) |
| B5 | Schéma minimal (items, binders, goals…) | Règles métier plus riches (cartes locales, découverte, position, priorité, idempotence…) | Voir « Manques » dans [03](03-architecture.md) |
| B6 | Auth sans Redis | Mot de passe oublié exige un rate limit | A8 |
| B7 | `POST /match` décrit dans Core | Recherche < 5 s, candidats distincts (shiny, impressions), numéro Pokédex ≠ ID | Contrat de match défini par RM-SCN ; implémentation Core |
| B8 | « Graphique d'évolution : **oui** si possible » (Q23) | Dossier : **facultatif** | Facultatif, selon capacité |
| B9 | Q26 « seulement cartes et quantités » | Dossier : + **finitions** | Cartes + quantités + finitions |
| B10 | Plan Jira dit 44/41/40/43 h, capacité 40 h | Dépassements de 4, 1, 3 h | À rééquilibrer ([06](06-backlog-et-livraison.md)) |
| B11 | Repos `core-api` cloné depuis `feature/docker` | Workflow : `develop` / `main` | Basculer sur `develop` quand mergé |
| B12 | Schéma `PlanBdv2` (PDF) : quantité dans `CartableCarte`, `EtatCarte` (état physique), table `Utilisateur` (mot de passe, courriel), `Wishlist` séparée d'`Objectif` | Doc : quantité **unique** dans `items` (RM-BND-10), **pas d'état physique** (RM-INV-04), comptes dans **Auth** seul, wishlist = objectifs (RM-GOL-01) | ✅ **TRANCHÉ 2026-11-08 : suivre la doc** (inventaire = classeur par défaut virtuel, RM-BND-09). **À corriger : le PDF** |
| B13 | Branche `feature/ajout-carte-cartable` (core-api, PR n°19) : 4 finitions (`normal`, `holographique`, `reverse-holo`, `full-holo`), quantité dans `BinderCard`, états dans `CardState`, `userId` dans l'URL, routes de cartes sans contrôle du propriétaire | Doc : **3 finitions** `normal/holo/reverse` (B2, RM-INV-03), quantité dans `items`, `user_id` venu de la session (RM-SEC-02) | ✅ **TRANCHÉ 2026-11-08 : suivre la doc.** ✅ **Corrigé** dans la PR finale de Core (remplace la n°19 : 3 finitions, quantité dans `items`, pas d'état physique, `user_id` pris dans la session, routes `/collection/items` et `/binders/:binderId/items`), `AGENTS.md` de Core compris |
| B14 | Revue Claude : un ajout sans `scanned` pouvait repasser une carte de « scannée » à « non scannée » ; la doc ne disait rien | Règles métier muettes sur `scanned` | ✅ **TRANCHÉ 2026-11-09 (équipe) : `scanned` ne se perd jamais** — un ajout non scanné ne change pas la valeur ; la fusion de finition garde `true`. Corrigé dans Core. ⚠ **Limite connue, à revoir par l'équipe** : `scanned` est une seule marque par ligne (carte + finition), pas par copie. 10 copies dont 1 scannée = « scannée » ; on ne sait pas combien l'ont été. Si le client veut le détail (ex. « 1 scannée sur 10 »), il faudra compter les copies (changement de base et de règles). À confirmer avec le client |
| B15 | Core : `GET /cards` → `[{ id }]`, inventaire `{ data }`, `doubles`, `id` numérique, `order`, `pokedex`, `NOT_FOUND` partout | Android (code Kotlin et `docs/api/inventory.md`) : `GET /catalog/cards` → `{ items, page, pageSize, total }`, `items`, `duplicates`, `id` texte, `sort` à sens fixe, `nationalPokedexNumber`, `CARD_NOT_FOUND` / `ITEM_NOT_FOUND` / `QUANTITY_OVERFLOW`, `errors` par champ | ✅ **TRANCHÉ 2026-11-11 (équipe) : Android est la référence, Core s'aligne** (PR 24 et 25 de Core, en revue) ; reste A24 à A27 |

Légende : B1–B3 et B5 ont un impact direct sur le **modèle de données (T01)** —
à trancher **avant** les migrations.

## P2A26E1-206 — portail d’administration

Le responsable de la tâche demande un sixième dépôt : `pokeledger-admin`.
Implémentation proposée : TypeScript/Fastify, HTML côté serveur, service Docker séparé.
Le ticket exige de protéger aussi la documentation et les fichiers bruts : cette
règle reste appliquée en développement local, sans exception anonyme.
Aucune action admin supplémentaire n’est ajoutée au-delà de la synchronisation.
Choix technique à relire avec l’équipe dans la PR ; aucun changement de règle métier.
Les contrats OpenAPI des API restent à enrichir (schémas métier et génération CI).
