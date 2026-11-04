# Routes API

Ce document est un début de référence. Core et Auth sont deux services
distincts : les routes d'inscription et de connexion relèvent d'Auth, pas de
Core.

L'authentification prévue des routes métier utilise un jeton de session opaque
fourni par Auth dans l'en-tête `Authorization: Bearer <jeton>`, et non un JWT.
Core devra vérifier cette session en base ; cette protection n'est pas encore
implémentée.

## Routes Core disponibles

### `GET /`

Route initiale du projet, accessible sans authentification.

- Réponse `200` : `Hello World!`

### `GET /health/live`

Vérifie que le processus répond, sans vérifier la disponibilité de PostgreSQL.
Cette route est accessible sans authentification.

- Réponse `200` : `{"status":"ok"}`

### `GET /cards` — route temporaire de développement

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

Les valeurs sont des chaînes comparées **exactement**, sans distinction de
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
curl 'http://localhost:3000/cards?name=Pikachu&type=Lightning' \
  -H 'Authorization: Bearer <jeton_de_session>'
```

## Routes Core pour les cartes à définir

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

## Routes Core pour les cartables à définir

Les cartables sont des regroupements virtuels de cartes associés à un
utilisateur. Un utilisateur peut avoir plusieurs cartables. Ils ne modifient
pas les quantités de cartes dans l'inventaire.

Les routes suivantes sont des **propositions**, non implémentées. Leurs
contrats et les règles d'autorisation restent à confirmer. La vérification
des sessions n'est pas encore implémentée dans Core.

### `GET /:userId/cartable` — proposition

Retourner la liste des cartables d'un utilisateur.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `userId` | Chemin | Identifiant de l'utilisateur |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Paramètres, pagination, réponses et erreurs : à définir.

### `GET /cartable/:idCartable/cards` — proposition

Retourner les cartes d'un cartable selon son identifiant.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `idCartable` | Chemin | Identifiant du cartable |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Paramètres, pagination, réponses et erreurs : à définir.

### `GET /cartable/:idCartable/cards/:idCartableCard` — proposition

Retourner une carte d'un cartable selon son identifiant dans ce cartable.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `idCartable` | Chemin | Identifiant du cartable |
| `idCartableCard` | Chemin | Identifiant de la carte dans le cartable |
| `Authorization: Bearer <jeton>` | En-tête | Jeton de session prévu |

- Réponses et erreurs : à définir.

## Routes Auth disponibles

Ces routes sont implémentées dans le service Auth, distinct de Core. Dans la
stack d'infrastructure, Auth est accessible sur le port hôte `3001` par défaut
(configurable avec `AUTH_PORT`).

### `GET /health/live` et `GET /health/ready`

Routes de santé du service Auth.

- Réponse `200` ; `503` si la base ne répond pas.

### `POST /auth/register`

Créer un compte utilisateur. Corps de la requête :

| Paramètre | Type | Description |
| --- | --- | --- |
| `email` | Chaîne | Adresse courriel du compte |
| `username` | Chaîne | Nom d'utilisateur du compte |
| `password` | Chaîne | Mot de passe du compte |

- Réponse `201` : `id`, `email`, `username`, `createdAt`.

### `POST /auth/login`

Authentifier un utilisateur et ouvrir une session. Corps de la requête :

| Paramètre | Type | Description |
| --- | --- | --- |
| `identifier` | Chaîne | Adresse courriel ou nom d'utilisateur |
| `password` | Chaîne | Mot de passe du compte |

- Réponse `200` : `token`, `expiresAt`, `user`.
- Réponse `401` : `INVALID_CREDENTIALS`, que le compte existe ou non.

### `POST /auth/refresh`

Renouveler une session.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `Authorization: Bearer <token>` | En-tête | Jeton de session |

- Réponse `200` : `expiresAt`.
- Réponse `401` : `UNAUTHORIZED`.

### `POST /auth/logout`

Fermer une session.

| Paramètre | Emplacement | Description |
| --- | --- | --- |
| `Authorization: Bearer <token>` | En-tête | Jeton de session |

- Réponse `204`.

Les erreurs Auth contiennent `statusCode`, `code` et `message`, ainsi que
`errors` pour les réponses `400` et `409`. Pour le contrat détaillé et les
règles de validation, consulter `docs/api/auth.md` dans le dépôt Auth.
