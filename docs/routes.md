# Routes API

Core et Auth sont deux services distincts : les routes d'inscription et de
connexion relèvent d'Auth, pas de Core. Les routes Core disponibles ci-dessous
correspondent au code présent dans le dépôt `pokeledger-core-api` local ; elles
ne présument pas de leur présence sur une autre branche ou dans un déploiement.

États utilisés : **disponible** (implémentée), **temporaire** (développement
uniquement), **proposition** ou **prévue** (non implémentée, contrat à confirmer).

L'authentification des routes métier de Core (cartes, inventaire, classeurs) utilise un
jeton de session opaque fourni par Auth dans l'en-tête
`Authorization: Bearer <jeton>`, et non un JWT. En production, Core vérifie cette
session en lecture seule dans `auth.sessions` ; sans jeton valide, la réponse est
`401 UNAUTHORIZED`. Hors production, un faux fournisseur de sessions sert au
développement pour les cartes, extensions, possessions et classeurs. En revanche,
`POST /catalog/verify` et les routes `/admin/catalog/sync` utilisent une garde
distincte qui consulte `auth.sessions` même hors production ; les jetons fictifs
ne suffisent pas sans session correspondante en base.

Les exemples utilisent les ports locaux par défaut de Core (`3000`) et d'Auth
(`3001`). Remplacez les valeurs entre `<...>` par vos propres données de
développement. Pour les exemples avec `$SESSION_TOKEN`, utilisez le jeton
obtenu à la connexion, sans le consigner dans un fichier ou un journal.

## Routes Core — disponibles

### `GET /`

Route initiale du projet, accessible sans authentification.

- Réponse `200` : `Hello World!`

```sh
curl 'http://localhost:3000/'
```

### `GET /health/live`

Vérifie que le processus répond, sans vérifier la disponibilité de PostgreSQL.
Cette route est accessible sans authentification.

- Réponse `200` : `{"status":"ok"}`

```sh
curl 'http://localhost:3000/health/live'
```

## Routes Core — catalogue

Ces routes exigent `Authorization: Bearer <jeton>` (`401` sinon) et lisent le catalogue **local**
(`catalog.cards`), jamais Cardex. Elles donnent accès aux cartes officielles et aux cartes locales du
compte ; une carte absente ou d'un autre compte répond `404`.

Les chemins `/catalogue/cards`, `/catalogue/cards/match` et `/catalogue/cards/:id`
sont des alias de leurs équivalents `/catalog/cards`. L'ancien chemin `GET /cards`
n'est pas enregistré.

### `GET /catalog/cards`

Liste paginée du catalogue, triée par identifiant de carte.

| Paramètre | Règle |
| --- | --- |
| `name` | Contenu dans le nom, sans casse, 100 caractères au plus. Les `%`, `_` et `\` sont des caractères ordinaires |
| `setId` | Égal, sans casse ; `personal` : les cartes personnelles (sans extension) |
| `supertype`, `rarity` | Égal, sans casse |
| `number` | Numéro de collection, égal, sans casse |
| `nationalPokedexNumber` | Entier de 1 à 2 147 483 647 : les cartes dont le tableau des numéros nationaux le contient |
| `secret` | `true` ou `false` (une valeur inconnue n'est pas « secrète ») |
| `type` | Un élément du tableau `types`, sans casse (propre au catalogue ; filtré en mémoire) |
| `page`, `pageSize` | Entiers ≥ 1 ; `pageSize` 100 au plus (défaut 20) |

Un paramètre inconnu, répété ou **vide** (`name=`) donne `400`. Les filtres de possession (`finish`,
`quantity`, `minQuantity`, `doublesOnly`) n'existent que sur l'inventaire. Ce sont les mêmes critères et la même
condition SQL que `GET /collection/items` (un seul code, `src/cards/card-criteria.ts`).
La liste accepte aussi `collectorNumber` et `pokedexNumber` pour compatibilité
avec la recherche de scan décrite ci-dessous : seuls `name`, `page` et `pageSize`
peuvent alors les accompagner.

Réponse `200` (forme lue par l'application Android) :

```json
{
  "items": [
    {
      "id": "swsh3-136",
      "name": "Eevee",
      "setId": "swsh3",
      "setName": "Darkness Ablaze",
      "number": "136",
      "printedTotal": 189,
      "rarity": "Rare",
      "supertype": "Pokémon",
      "types": ["Colorless"],
      "nationalPokedexNumbers": [133],
      "imageSmall": null,
      "evolvesFrom": null,
      "availableFinishes": ["normal", "holo", "reverse"],
      "isLocal": false
    }
  ],
  "page": 1,
  "pageSize": 20,
  "total": 1
}
```

`number` vient de `collection_number`, `nationalPokedexNumbers` de `pokedex_numbers`, `setName` et
`printedTotal` de `catalog.sets` (`name`, `total`), `isLocal` vaut `true` quand la carte a un propriétaire.
`availableFinishes` liste les finitions dont le fournisseur n'a pas dit `false` ; quand il ne dit rien, les
trois sont proposées (RM-INV-03). Aucun résultat donne `items: []` et `total: 0`.

```sh
curl 'http://localhost:3000/catalog/cards?name=pika&pageSize=10' \
  -H "Authorization: Bearer $SESSION_TOKEN"
```

### `GET /catalog/cards/match`

Recherche les correspondances d'un scan dans le catalogue local et renvoie une
page `{ items, page, pageSize, total }`. Paramètres acceptés : `name`,
`collectorNumber` au format `numéro/total`, `pokedexNumber` (entier de 1 à
1500), `page` et `pageSize`. Sans critère, la page est vide. Le numéro de
collection et le numéro Pokédex sont distincts.

### `GET /sets`

Liste les extensions du catalogue local, y compris celles sans carte, sans
pagination : `{ items: [{ id, name, printedTotal, supported }] }`. `supported`
vaut actuellement toujours `true` et ne garantit pas que toutes les cartes de
l'extension sont disponibles.

### `GET /catalog/cards/:cardId`

Une carte par son identifiant fournisseur opaque (par exemple `swsh3-136`), même forme qu'un élément de la
liste. `404` avec le code `CARD_NOT_FOUND` si elle est inconnue ou appartient à un autre compte ; `400` pour
un identifiant vide, `.` ou `..`.

```sh
curl 'http://localhost:3000/catalog/cards/swsh3-136' -H "Authorization: Bearer $SESSION_TOKEN"
```

### Pas encore dans Core (utilisé par Android)

Chemins et formes décrits par `docs/api/inventory.md` du frontend, **sans route dans Core** :
`GET /pokemon` (filtre Pokémon), `GET /collection/sets` (vue « Par
extension »), `GET /collection/summary` (totaux), `POST /collection/local-cards` (flux `verificationId`,
voir `POST /catalog/verify` plus bas), `PUT /collection/items/:id/photo` et
`PUT /collection/items/:id/cover`. Suivi : points A24 à A27 de [09](09-points-ouverts.md) et tâche Jira
P2A26E1-151.

## Routes Core — inventaire et classeurs (disponibles)

Toutes ces routes exigent `Authorization: Bearer <jeton>` (`401` sinon). L'utilisateur
n'apparaît jamais dans l'URL ni dans le corps : Core le prend dans la session. La
ressource d'un autre utilisateur répond `404`. Le contrat complet (corps, filtres,
exemples) est dans `docs/api-inventaire.md` du dépôt Core ; il fait foi.

L'**inventaire** est le classeur par défaut, virtuel (RM-BND-09) : il n'a aucune ligne
dans `binders`. La quantité n'existe que dans `items`, une ligne par carte **et** par
finition (RM-BND-10) ; un classeur ne fait que pointer vers une possession et fixer sa
position, sans quantité.

| Route | Rôle |
| --- | --- |
| `POST /collection/items` | Ajouter une carte à l'inventaire (`cardId`, `finish`, `quantity`, `scanned` facultatif) ; la quantité s'additionne si la carte et la finition existent déjà. `201` pour une nouvelle possession, `200` pour un cumul, même corps (le **total**) |
| `POST /collection/items/local` | Créer ou réutiliser une carte locale et l'ajouter (`name`, `number`, `setId`, `finish`, `quantity`, `scanned` facultatif) ; une nouvelle carte est refusée (`409`) si catalog-sync la trouve |
| `GET /collection/items` | Inventaire paginé `{ items, page, pageSize, total }`, avec `duplicates` (`quantité - 1`, par carte et finition) ; filtres `name`, `setId`, `supertype`, `rarity`, `number`, `nationalPokedexNumber`, `secret`, `cardId`, `finish`, `quantity`, `minQuantity`, `doublesOnly` ; tri `sort` = `name` (défaut), `set`, `rarity`, `quantity`, `quantity_asc` ; `page`/`pageSize` |
| `PATCH /collection/items/:id` | Modifier au moins un de `quantity`, `finish`, `scanned` ; une finition déjà présente est fusionnée (la quantité saisie remplace celle de la source avant la fusion) |
| `PUT /collection/items/:id` | Remplacer la photo personnelle : `multipart/form-data`, fichier `photo` JPEG ou PNG, 5 Mio maximum ; répond `{ "updated": true }` |
| `GET /collection/items/:id/photo` | Récupérer les octets de la photo personnelle ; `404` si absente ou inaccessible |
| `DELETE /collection/items/:id/photo` | Supprimer la photo personnelle ; répond `{ "deleted": true }` |
| `DELETE /collection/items/:id` | Retirer la possession et ses liens aux classeurs ; répond `{ "id" }` |
| `GET /binders` | Lister les classeurs de l'utilisateur (filtre `name`) |
| `POST /binders` | Créer un classeur (`name`, `complete`) |
| `GET /binders/:binderId` | Détail d'un classeur |
| `PUT /binders/:binderId` | Modifier un classeur |
| `DELETE /binders/:binderId` | Supprimer le classeur et ses liens, jamais les possessions (RM-BND-02) |
| `GET /binders/:binderId/items` | Possessions du classeur, dans l'ordre manuel |
| `POST /binders/:binderId/items` | Lier une possession (`itemId`) à la fin du classeur, sans doublon |
| `PUT /binders/:binderId/items/:itemId` | Changer la position (`position`) |
| `DELETE /binders/:binderId/items/:itemId` | Retirer le lien, sans toucher à la quantité |

L'envoi de photo utilise `PUT /collection/items/:id`, et non
`PUT /collection/items/:id/photo`.

Finitions : `normal`, `holo`, `reverse` seulement (RM-INV-03). Quantité : entier de 1 à
2 147 483 647 (RM-INV-13 : aucun plafond arbitraire, seulement la limite d'un entier 32 bits).

**Forme d'une possession** (celle qu'Android lit) : `{ "id": "12", "card": { … }, "finish": "holo",
"quantity": 5, "duplicates": 4, "scanned": false }`. L'`id` est un **texte** (même s'il s'écrit avec des
chiffres) ; `card` a la forme de [`GET /catalog/cards`](#get-catalogcards). Les identifiants de **classeur** et
de lien (`binderId`, `itemId`) restent des entiers pour l'instant (écart avec Android, point A27).

**Ordres de `sort`** (le sens est fixe, pas de paramètre `order`) : `name` (nom sans casse, puis identifiant
de carte, puis finition `normal`, `holo`, `reverse`), `set` (nom de l'extension, cartes personnelles à la fin,
puis premiers chiffres du numéro de collection : `25` avant `133`), `rarity` (les plus rares d'abord, selon une
liste fixe à valider avec le client, point A25), `quantity` et `quantity_asc` (total de la carte, toutes
finitions additionnées). Les possessions d'une même carte restent ensemble.

**Erreurs.** Format commun : `{ "statusCode", "code", "message" }` ; un `400` ajoute
`errors: [{ "field", "code" }]` (`quantity` : `REQUIRED`, `NOT_INTEGER`, `NOT_POSITIVE`, `TOO_LARGE` ;
`finish` : `INVALID`, `NOT_AVAILABLE` ; `cardId` : `REQUIRED`, `INVALID`). Codes lus par Android :
`CARD_NOT_FOUND` (`404`, carte inconnue ou locale d'un autre compte), `ITEM_NOT_FOUND` (`404`, possession
absente ou d'un autre compte), `QUANTITY_OVERFLOW` (`409`, le total dépasserait 2 147 483 647). Une carte
retirée du catalogue répond `409 CONFLICT` ; une carte absente de la base locale est vérifiée auprès de
catalog-sync (`absent` donne `404 CARD_NOT_FOUND`, `unavailable` donne `503`).

**`PATCH` finition + quantité.** `quantity` est le **total souhaité**, pas un incrément. Si la finition visée
existe déjà, la quantité saisie remplace celle de la source **avant** la fusion, puis les quantités
s'additionnent (2 holo + 4 reverse, on passe le holo en reverse avec 3 → 7 reverse) ; sans `quantity`, la
source garde toute sa quantité ; l'`id` renvoyé est celui de la possession conservée. Règle proposée par le
frontend (RM-INV-08), **à valider** (point A24).

Il n'y a **pas** d'état physique de carte, ni de routes `/binders/:binderId/cards`
(décision B13 : le schéma de la doc fait foi).

Exemple (inventaire de l'utilisateur de la session) :

```sh
curl 'http://localhost:3000/collection/items'   -H "Authorization: Bearer $SESSION_TOKEN"
```

### `GET /collection/valuation` — disponible (devise supposée, voir A28)

Estimation de toute la collection de l'utilisateur (contrat : `docs/api/valuation-contract.md` du frontend).
Sans session valide : `401`. Réponse `200` : `{ currency, estimatedAt, total, items }`.

- `currency` vaut toujours `USD`. Cardex n'indique pas la devise : elle est **supposée**, pas confirmée (A28). Le
  contrat de l'app exige un code ISO 4217 : renvoyer `null` ou un champ en plus changerait ce contrat. Le choix est posé au client dans A28.
- `estimatedAt` est l'heure de la requête. L'âge de chaque prix est dans `referencedAt` de sa ligne : les dates
  peuvent différer d'une ligne à l'autre ; le plus ancien est le plus petit `referencedAt` (RM-PRI-04).
- Chaque ligne (une carte et une finition) porte soit `price { amount, source, referencedAt, referencedAtIsReadDate }` (`true` : date de lecture, RM-PRI-04 ; prix `market`
  TCGplayer de la finition possédée), soit `missingReason: "unknown"`. Ce motif unique couvre une carte personnelle,
  une extension tcgdex (sans prix) et une carte jamais synchronisée avec un prix : le contrat de l'app n'en connaît
  pas d'autre. Trois motifs sont envisagés (carte personnelle, source sans prix, pas encore synchronisée) ; les ajouter n'est pas bloquant pour la validation client. Cela changerait le contrat de l'app : à décider avec le client et le frontend (A28).
- Pas de pagination : le contrat de l'app lit la réponse en une fois, une ligne par carte et finition possédées (même volume que l'inventaire). Core fait le calcul en une requête sur la base. Si la taille pose problème, une pagination serait un changement de contrat à décider avec le frontend (A28).
- `total` = somme de `amount × quantity` des seules lignes avec prix, calculée sans arrondi intermédiaire ; `null`
  s'il n'y en a aucune. Un prix inconnu n'est jamais zéro.

Panne de la source : Core ne lit que `catalog.card_prices` dans notre base. Il n'appelle ni Cardex ni Redis, donc une
panne de Cardex ou de catalog-sync ne fait pas échouer la route : elle renvoie les derniers prix connus (leur
`referencedAt` montre leur âge) ou `unknown`. `GET /collection/items` reste disponible dans tous les cas.
Voir A28 dans [09](09-points-ouverts.md).

## Routes Core — profils, amis et échanges (disponibles)

Marketplace d'échange (règles : [02](02-regles-metier.md) RM-SOC). Le détail (paramètres, filtres, erreurs) est
tenu dans [`routes.md` de Core](https://bitbucket.org/cstjean/pokeledger-core-api/src/develop/routes.md), qui fait foi. Toutes
exigent une session.

| Route | Rôle |
|---|---|
| `GET /profiles/me`, `PATCH /profiles/me` | Profil du compte (créé privé au premier accès), modification avec `expectedRevision` |
| `PUT /profiles/me/avatar`, `DELETE /profiles/me/avatar`, `GET /profiles/avatars/:avatarId` | Avatar du profil |
| `GET /profiles/:profileId`, `GET /profiles?username=` | Profil d'un autre compte (`404` si refusé), recherche par pseudo |
| `POST /friend-requests`, `GET /friend-requests`, `POST /friend-requests/:id/accept`, `/reject` | Demandes d'ami |
| `GET /friends`, `DELETE /friends/:profileId` | Amis |
| `POST /trade-offers`, `GET /trade-offers`, `GET /trade-offers/:id`, `PATCH /trade-offers/:id`, `DELETE /trade-offers/:id` | Offres d'échange (le stock ne bouge jamais) |
| `POST /trade-proposals`, `GET /trade-proposals`, `GET /trade-proposals/:id`, `POST /trade-proposals/:id/accept`, `/reject`, `/cancel`, `/complete`, `GET /trade-proposals/:id/contact` | Propositions d'échange, confirmation de l'échange terminé (P2A26E1-198) et contact après acceptation |

Pas dans Core : `GET /profiles/:profileId/binders` et `/binders/:binderId` (classeurs d'un autre compte),.

## Routes Core — vérification et synchronisation (disponibles)

Ces routes exigent une session en base ; les routes administrateur exigent aussi
le rôle `admin` (`403` sinon). Core communique avec catalog-sync par Redis et
ne contacte jamais Cardex directement.

| Route | Corps ou réponse |
| --- | --- |
| `POST /catalog/verify` | Corps : `{ "type": "card", "id": "swsh3-136" }`, `{ "type": "set", "id": "swsh3" }` ou `{ "type": "card", "criteria": { "setId": "swsh3", "name": "Eevee", "number": "136" } }`. Réponse `201` : `{ "status": "found", "id": "..." }`, `{ "status": "absent" }` ou `{ "status": "unavailable" }` |
| `POST /admin/catalog/sync` | Corps JSON `{ "mode": "full" }` ou `{ "mode": "incremental" }` ; réponse `202` : `{ "runId": "..." }` |
| `GET /admin/catalog/sync/:id` | Réponse `200` : état et bilan du travail identifié par `runId` ; `404` si inconnu |

Les champs de vérification sont des textes non vides d'au plus 200 caractères,
sans espaces en bordure ; les identifiants ne peuvent être `.` ni `..`.
`unavailable` ne signifie pas que la carte ou l'extension est absente. La lecture
d'un travail retourne `id`, `mode`, `status`, `created_at`, `started_at`,
`finished_at`, `counters`, `error` et `checkpoint`.

## Routes Core — prévues par l'architecture (proposition)

Chemins issus de `docs/03-architecture.md` et `docs/02-regles-metier.md`, non
implémentés dans le Core local. Les contrats restent à définir.

### `POST /catalog/match` — proposition

Cette proposition n'est pas enregistrée ; la recherche de scan disponible est
`GET /catalog/cards/match`, décrite plus haut.

### `POST /import/preview` — proposition

Reçoit un fichier d'inventaire et renvoie un aperçu sans rien écrire (lignes
reconnues, ajout prévu, lignes non reconnues avec motif). L'import est une
fusion : `final = existant + importé` par carte et finition.

### `POST /import/apply` — proposition

Applique l'aperçu confirmé, de façon atomique et idempotente par lot. Un
fichier invalide n'écrit rien. Crée un seul événement d'historique `Import`.

### `/export` — proposition

Exporte l'inventaire du compte connecté (identité de carte, finition,
quantité), sans classeurs, objectifs ni secrets. Méthode HTTP (`GET` ou
`POST`) et format de fichier encore à fixer (RM-IMX-02).

## Routes Auth

Le service Auth est distinct de Core. Dans la stack d'infrastructure, il est
accessible sur le port hôte `3001` par défaut (configurable avec `AUTH_PORT`).
Le contrat détaillé (corps, réponses, erreurs, règles de validation) est
maintenu dans `docs/api/auth.md` du dépôt Auth ; il fait foi.

| Route | Rôle | État |
| --- | --- | --- |
| `GET /health/live`, `GET /health/ready` | Santé du service | disponible |
| `POST /auth/register` | Créer un compte | disponible (`develop` d'Auth) |
| `POST /auth/login` | Ouvrir une session et obtenir un jeton opaque | disponible (`develop` d'Auth) |
| `POST /auth/refresh` | Repousser l'expiration de la session (le jeton ne change pas) | disponible |
| `POST /auth/logout` | Fermer la session | disponible |
| `DELETE /auth/account` | Supprimer son compte (RM-ACC-11, P2A26E1-199) : en-tête Bearer, corps `{ "password": "<mot de passe actuel>" }`. `204` : compte et **toutes** ses sessions supprimés, données de Core purgées dans la minute. `400 VALIDATION_FAILED` (`password` absent) ; `401 INVALID_CREDENTIALS` (mauvais mot de passe, rien n'est supprimé, la session reste valide) ; `401 UNAUTHORIZED` (session absente ou expirée, **et tout second appel après une suppression réussie**) ; `429`. Contrat Android : `pokeledger-frontend/docs/api/auth.md` | PR, à confirmer par la PO |
| `POST /auth/forgot` | Demander la réinitialisation du mot de passe (réponse neutre, sans révéler si le compte existe ; RM-ACC-08, RM-ACC-09) | prévue |
| `POST /auth/reset` | Confirmer avec le secret et le nouveau mot de passe ; coupe les sessions existantes (RM-ACC-09, RM-ACC-10) | prévue |

Exemple de connexion, dont le jeton sert ensuite aux routes de Core :

```sh
curl -X POST 'http://localhost:3001/auth/login'   -H 'Content-Type: application/json'   -d '{"identifier":"ash@example.com","password":"<MOT_DE_PASSE>"}'
```
