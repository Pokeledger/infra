# Routes API

Ce document est un début de référence. Core et Auth sont deux services
distincts : les routes d'inscription et de connexion relèvent d'Auth, pas de
Core.

États utilisés : **disponible** (implémentée), **temporaire** (développement
uniquement), **proposition** ou **prévue** (non implémentée, contrat à confirmer), **en revue** (code dans une branche non fusionnée).

L'authentification prévue des routes métier utilise un jeton de session opaque
fourni par Auth dans l'en-tête `Authorization: Bearer <jeton>`, et non un JWT.
Core devra vérifier cette session en base ; cette protection n'est pas encore
implémentée.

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
Cardex. La route est **non protégée** : la vérification des sessions n'est pas
encore implémentée. Elle ne doit pas être exposée en production.
Un jeton de session Bearer est prévu pour la future route protégée ; la route
temporaire actuelle ne le vérifie pas et ne l'exige pas.

Elle est activée uniquement lorsque `NODE_ENV=development` **et**
`ENABLE_UNPROTECTED_CARDS_ROUTE=true`. Sinon, elle répond `404`. Elle nécessite
une base PostgreSQL configurée et une table `catalog.cards` existante avec les
colonnes nécessaires aux filtres utilisés.

Paramètres et en-tête prévus :

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `Authorization: Bearer <jeton>` | En-tête | Authentification prévue ; non vérifiée par la route temporaire |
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

Exemple avec l'en-tête prévu pour la future route protégée :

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

## Routes Core — classeurs (proposition)

Un classeur (*binder*) est un regroupement virtuel de cartes associé à un
utilisateur. Un utilisateur peut avoir plusieurs classeurs. Ils ne modifient
pas les quantités de cartes dans l'inventaire.

Toutes les routes ci-dessous sont des **propositions**, non implémentées. Leurs
contrats restent à confirmer. L'utilisateur n'apparaît jamais dans l'URL : Core
le déduit de la session (jeton Bearer). Pour chaque route portant un
`binderId`, Core vérifie que le classeur appartient à l'utilisateur de la
session. La vérification des sessions n'est pas encore implémentée dans Core.
Les données de carte de l'extrait Cardex ci-dessus peuvent servir de référence,
mais elles ne définissent ni la structure des réponses de classeur ni les
identifiants de leurs associations.

### `GET /binders` — proposition

Retourner la liste des classeurs de l'utilisateur de la session.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `name` | Requête | Filtre sur le nom du classeur (facultatif, chaîne non vide) |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Un paramètre inconnu ou une valeur vide donne `400` (comportement de la branche `feature/ajout-carte-cartable`).
- Pagination et corps de réponse : à définir.

Exemple de requête prévu (route non implémentée) :

```sh
curl 'http://localhost:3000/binders'   -H "Authorization: Bearer $SESSION_TOKEN"
```

### `GET /binders/:binderId/cards` — proposition

Retourner les cartes d'un classeur de l'utilisateur de la session.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `binderId` | Chemin | Identifiant du classeur |
| `name` | Requête | Filtre sur le nom de la carte (facultatif, chaîne non vide) |
| `state` | Requête | `normal`, `holographique`, `reverse-holo` ou `full-holo` (facultatif) |
| `scanned` | Requête | `true` ou `false` (facultatif) |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Un paramètre inconnu ou invalide donne `400` (branche `feature/ajout-carte-cartable`).
- Pagination et corps de réponse : à définir.

Exemple de requête prévu (route non implémentée ; identifiant fictif) :

```sh
curl 'http://localhost:3000/binders/<BINDER_ID>/cards'   -H "Authorization: Bearer $SESSION_TOKEN"
```

### `GET /binders/:binderId/cards/:binderCardId` — proposition

Retourner une carte d'un classeur selon son identifiant dans ce classeur.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `binderId` | Chemin | Identifiant du classeur |
| `binderCardId` | Chemin | Identifiant de la carte dans le classeur |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Réponses et erreurs : à définir.

Exemple de requête prévu (route non implémentée ; identifiants fictifs) :

```sh
curl 'http://localhost:3000/binders/<BINDER_ID>/cards/<BINDER_CARD_ID>'   -H "Authorization: Bearer $SESSION_TOKEN"
```

### Autres routes de classeur — propositions

Ces routes existent dans la branche `feature/ajout-carte-cartable` de Core
(non fusionnée dans `develop`), mais avec un `userId` dans l'URL et un chemin
`binder/` au singulier. La cible documentée ici est la forme sans `userId`, avec
`/binders` au pluriel et l'utilisateur pris dans la session. Corps, réponses et
erreurs : à définir.

| Route | Rôle |
| --- | --- |
| `GET /binders/:binderId` | Consulter un classeur |
| `POST /binders` | Créer un classeur (`name`, `complete`) |
| `PUT /binders/:binderId` | Modifier un classeur (`name`, `complete`) |
| `DELETE /binders/:binderId` | Supprimer un classeur ; retire ses associations, jamais les possessions (RM-BND-02) |
| `POST /binders/:binderId/cards` | Ajouter une carte du catalogue (`cardId`, `scanned`, `quantity`, `state`, `states`) |
| `POST /binders/:binderId/manual-cards` | Ajouter une carte saisie à la main (`name`, `setName`, `number`, …) |
| `PUT /binders/:binderId/cards/:binderCardId` | Modifier une carte du classeur (`scanned`, `quantity`) |
| `DELETE /binders/:binderId/cards/:binderCardId` | Retirer une carte du classeur |
| `POST /binders/:binderId/cards/:binderCardId/states` | Ajouter un état (`state`, `quantity`) |
| `PUT /binders/:binderId/cards/:binderCardId/states/:cardStateId` | Modifier un état |
| `DELETE /binders/:binderId/cards/:binderCardId/states/:cardStateId` | Supprimer un état |

Dans la branche, un corps contenant un champ inconnu est refusé avec `400` ;
un classeur, une carte ou un état introuvable donne `404`, et un doublon ou un
conflit `409`. Les corps de réponse ne sont pas figés.

Dans la branche, `binderId`, `binderCardId` et `cardStateId` sont des entiers ;
`userId` est un UUID. Les routes de la branche sont protégées temporairement par
`NODE_ENV=development` et `ENABLE_UNPROTECTED_BINDERS_ROUTE=true` (sinon `404`),
comme `/cards` avec `ENABLE_UNPROTECTED_CARDS_ROUTE`.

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
| `POST /auth/login` | Ouvrir une session et obtenir un jeton opaque | en revue (branche `P2A26E1-8-connexion`) |
| `POST /auth/refresh` | Repousser l'expiration de la session (le jeton ne change pas) | en revue (même branche) |
| `POST /auth/logout` | Fermer la session | en revue (même branche) |
| `POST /auth/forgot` | Demander la réinitialisation du mot de passe (réponse neutre, sans révéler si le compte existe ; RM-ACC-08, RM-ACC-09) | prévue |
| `POST /auth/reset` | Confirmer avec le secret et le nouveau mot de passe ; coupe les sessions existantes (RM-ACC-09, RM-ACC-10) | prévue |

Exemple de connexion, dont le jeton sert ensuite aux routes de Core :

```sh
curl -X POST 'http://localhost:3001/auth/login'   -H 'Content-Type: application/json'   -d '{"identifier":"ash@example.com","password":"<MOT_DE_PASSE>"}'
```
