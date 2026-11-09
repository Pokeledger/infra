# Routes API

Ce document est un début de référence. Core et Auth sont deux services
distincts : les routes d'inscription et de connexion relèvent d'Auth, pas de
Core.

États utilisés : **disponible** (implémentée), **temporaire** (développement
uniquement), **proposition** ou **prévue** (non implémentée, contrat à confirmer).

L'authentification des routes métier de Core (inventaire, classeurs) utilise un
jeton de session opaque fourni par Auth dans l'en-tête
`Authorization: Bearer <jeton>`, et non un JWT. En production, Core vérifie cette
session en lecture seule dans `auth.sessions` ; sans jeton valide, la réponse est
`401 UNAUTHORIZED`. Hors production, un faux fournisseur de sessions sert au
développement (voir le README de Core).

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

### `GET /cards` — temporaire

Liste les identifiants des cartes du catalogue local, sans appel direct à
Cardex. La route est **non protégée** : elle n'utilise pas la session (contrairement
à l'inventaire et aux classeurs). Elle est réservée au développement et ne doit pas
être exposée en production. Elle ne vérifie pas le jeton Bearer et ne l'exige pas.

Elle est activée uniquement lorsque `NODE_ENV=development` **et**
`ENABLE_UNPROTECTED_CARDS_ROUTE=true`. Sinon, elle répond `404`. Elle nécessite
une base PostgreSQL configurée et une table `catalog.cards` existante avec les
colonnes nécessaires aux filtres utilisés.

Paramètres et en-tête prévus :

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `Authorization: Bearer <jeton>` | En-tête | Ignoré par cette route temporaire |
| `name` | Requête | Nom de la carte (facultatif) |
| `setId` | Requête | Identifiant du set (facultatif) |
| `rarity` | Requête | Rareté (facultatif) |
| `supertype` | Requête | Supertype (facultatif) |
| `type` | Requête | Un élément du tableau `types` de la carte (facultatif) |

Les valeurs sont des chaînes comparées par égalité, sans distinction de
casse. Les filtres combinés doivent tous correspondre ; `type` est filtré en
mémoire après les autres filtres. Une chaîne vide est acceptée et comparée
comme telle. Les paramètres inconnus ou répétés sont refusés avec `400` ; il
n'y a pas de paramètres de pagination.

- Réponse `200` : tableau d'objets contenant uniquement `id`, triés par
  identifiant croissant, par exemple `[{"id":"swsh3-136"}]`. Aucun résultat
  donne `[]`.
- Sans filtre, toutes les cartes sont renvoyées, sans pagination.
- Une erreur d'accès à la base peut entraîner une réponse `500`.

Exemple :

```sh
curl 'http://localhost:3000/cards?name=Pikachu&type=Lightning'
```

Le résultat dépend des données présentes dans le catalogue local. Exemple
de réponse `200` sans résultat :

```json
[]
```

Autre exemple, si la carte Furret `swsh3-136` est présente dans le catalogue
local avec ces valeurs :

```sh
curl 'http://localhost:3000/cards?name=Furret&setId=swsh3'
```

```json
[{"id":"swsh3-136"}]
```

L'identifiant, le nom et le set correspondent aux données de
[Cardex](https://cardex-api.dev/api/cards/swsh3-136), mais cette réponse reste
celle de Core : elle ne contient que l'identifiant.

Exemple avec un en-tête Bearer (ignoré par cette route temporaire) :

```sh
curl 'http://localhost:3000/cards?name=Pikachu&type=Lightning' \
  -H 'Authorization: Bearer <jeton_de_session>'
```

## Routes Core — cartes (proposition)

### `GET /cards/:cardId` — proposition

Consulter une carte par son identifiant fournisseur opaque, par exemple
`swsh3-136`. Cette route HTTP n'est pas implémentée ; son chemin et son
contrat restent à confirmer.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `cardId` | Chemin | Identifiant fournisseur opaque de la carte, par exemple `swsh3-136` |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Réponses et erreurs : à définir.

Exemple de requête prévu (route non implémentée) :

```sh
curl 'http://localhost:3000/cards/swsh3-136' \
  -H 'Authorization: Bearer <jeton_de_session>'
```

À titre de référence pour concevoir la réponse future, voici un **extrait**
des données de la carte `swsh3-136` fournies par
[Cardex](https://cardex-api.dev/api/cards/swsh3-136) ; ce n'est **pas** une
réponse actuelle ou un contrat confirmé de Core :

```json
{
  "id": "swsh3-136",
  "setId": "swsh3",
  "name": "Furret",
  "number": "136",
  "rarity": "Uncommon",
  "supertype": "Pokémon",
  "types": [],
  "hp": 110,
  "evolvesFrom": "Sentret",
  "nationalPokedexNumbers": [162]
}
```

Les champs et le format exposés par Core restent à définir. Core lira son
catalogue local et n'appellera pas Cardex directement.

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
| `POST /collection/items` | Ajouter une carte à l'inventaire (`cardId`, `finish`, `quantity`, `scanned` facultatif) ; la quantité s'additionne si la carte et la finition existent déjà |
| `POST /collection/items/local` | Créer une carte locale (hors catalogue) et l'ajouter (`name`, `number`, `setId`, `finish`, `quantity`) ; refusée (`409`) si catalog-sync trouve la carte |
| `GET /collection/items` | Inventaire paginé, avec les doubles (`quantité - 1`, par carte et finition) ; filtres `name`, `setId`, `supertype`, `rarity`, `number`, `pokedex`, `secret`, `finish`, `minQuantity`, `doublesOnly`, tri `sort`/`order`, pagination `page`/`pageSize` |
| `PATCH /collection/items/:id` | Modifier la quantité ou la finition ; une finition déjà présente est fusionnée sans perte |
| `DELETE /collection/items/:id` | Retirer la possession et ses liens aux classeurs |
| `GET /binders` | Lister les classeurs de l'utilisateur (filtre `name`) |
| `POST /binders` | Créer un classeur (`name`, `complete`) |
| `GET /binders/:binderId` | Détail d'un classeur |
| `PUT /binders/:binderId` | Modifier un classeur |
| `DELETE /binders/:binderId` | Supprimer le classeur et ses liens, jamais les possessions (RM-BND-02) |
| `GET /binders/:binderId/items` | Possessions du classeur, dans l'ordre manuel |
| `POST /binders/:binderId/items` | Lier une possession (`itemId`) à la fin du classeur, sans doublon |
| `PUT /binders/:binderId/items/:itemId` | Changer la position (`position`) |
| `DELETE /binders/:binderId/items/:itemId` | Retirer le lien, sans toucher à la quantité |

Finitions : `normal`, `holo`, `reverse` seulement (RM-INV-03). Quantité : entier supérieur
ou égal à 1. `id`, `binderId` et `itemId` sont des entiers. Une carte retirée du catalogue
répond `409` ; une carte absente de la base locale est vérifiée auprès de catalog-sync
(`absent` donne `404`, `unavailable` donne `503`). Format d'erreur commun :
`{ "statusCode": 404, "code": "NOT_FOUND", "message": "..." }`.

Il n'y a **pas** d'état physique de carte, ni de routes `/binders/:binderId/cards`
(décision B13 : le schéma de la doc fait foi).

Exemple (inventaire de l'utilisateur de la session) :

```sh
curl 'http://localhost:3000/collection/items'   -H "Authorization: Bearer $SESSION_TOKEN"
```

## Routes Core — prévues par l'architecture (proposition)

Chemins issus de `docs/03-architecture.md` et `docs/02-regles-metier.md`. Aucune
n'est implémentée. Toutes exigent une session valide
(`Authorization: Bearer <jeton>`), sauf mention contraire ; une session absente
ou expirée répond `401`. Contrats JSON, pagination et codes HTTP : à définir
sauf mention.

### `POST /catalog/match` — proposition

Recherche dans le catalogue local à partir des informations reconnues par OCR.
Core n'appelle pas Cardex. Au plus 10 candidats au premier résultat. La
recherche ne crée jamais de possession. Carte introuvable en local : enchaîner
avec `POST /catalog/verify`.

### `POST /catalog/verify` — proposition

Demande à catalog-sync, via un job Redis `verify`, de contrôler une carte ou un
set sur Cardex. Corps : `type` (`card` ou `set`) et critères (détail à définir).

- Réponse : `found`, `absent` ou `unavailable`. Seul `absent` signifie « non
  répertoriée » ; une panne, un délai ou un quota donnent `unavailable`. Sans
  résultat dans le délai (environ 3 s), Core répond aussi `unavailable`.
- Une carte locale ne peut être créée qu'après un verdict `absent` récent.

### `POST /admin/catalog/sync` — proposition

Déclenche une synchronisation du catalogue. Rôle `admin` requis (`403` sinon).
Paramètre de requête `mode` : `full` ou `incremental`. Core enfile un job
`sync` ; catalog-sync écrit `catalog.sets`, `catalog.cards` et
`catalog.sync_runs`, sans supprimer de carte. Le suivi se fait par polling.

### `GET /admin/catalog/sync/:id` — proposition

Lit l'état d'une exécution dans `catalog.sync_runs`. Rôle `admin` requis.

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
| `POST /auth/forgot` | Demander la réinitialisation du mot de passe (réponse neutre, sans révéler si le compte existe ; RM-ACC-08, RM-ACC-09) | prévue |
| `POST /auth/reset` | Confirmer avec le secret et le nouveau mot de passe ; coupe les sessions existantes (RM-ACC-09, RM-ACC-10) | prévue |

Exemple de connexion, dont le jeton sert ensuite aux routes de Core :

```sh
curl -X POST 'http://localhost:3001/auth/login'   -H 'Content-Type: application/json'   -d '{"identifier":"ash@example.com","password":"<MOT_DE_PASSE>"}'
```
