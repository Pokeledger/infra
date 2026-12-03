# pokeledger-infra

Repo d'**orchestration** de PokeLedger : il démarre toute la stack backend
(Postgres, Redis, Core API, Auth, catalog-sync) avec un seul `./start-all.sh`.
Il ne contient **aucun code métier** : le code vit dans les repos de service
listés dans [repos.txt](repos.txt), clonés dans `./services/`.

> PokeLedger = application Android (Kotlin / Compose) pour inventorier sa
> collection de cartes Pokémon (scan OCR), l'organiser en classeurs virtuels et
> suivre ses objectifs. Projet de session 5 (420-5B6-ST, Équipe 1), client : M. Leduc.

## Démarrage rapide

Prérequis : Docker + Docker Compose v2, `git`, accès SSH au workspace
Bitbucket `cstjean` (pour cloner les services).

Les clones utilisent `ssh.bitbucket.org`. Avant la première synchronisation, vérifier
la clé d'hôte selon [les empreintes Bitbucket](https://support.atlassian.com/bitbucket-cloud/docs/configure-ssh-and-two-step-verification/),
puis lancer `ssh -T git@ssh.bitbucket.org` pour l'accepter. La synchronisation
redirige aussi les anciennes URL SSH Bitbucket des clones existants, sans modifier
leurs remotes ; les autres commandes Git nécessitent encore leur mise à jour.

```bash
./start-all.sh            # clone/maj des repos + démarre tous les services prêts
./start-all.sh --flush    # idem, puis supprime les clones inutiles (images déjà construites)
./start-all.sh --no-front # idem, mais sans cloner ni démarrer le frontend
./status.sh               # état des services
./logs.sh [service]       # suivre les logs
./stop-all.sh             # arrêter (garde la base)
./reset-all.sh            # arrêter ET effacer la base (demande confirmation)
```

Le fichier `.env` est créé automatiquement depuis `.env.example` au premier démarrage :
**changer tous les mots de passe**.

| Service | Port hôte | Profil compose | Repo (dans `services/`) |
|---|---|---|---|
| core-migrate | aucun | _(défaut)_ | `pokeledger-core-api` (cible `migrate`, s'arrête une fois terminé) |
| core-api | 3000 | _(défaut)_ | `pokeledger-core-api` |
| admin | 3002 (localhost uniquement) | `admin` | `pokeledger-admin` |
| auth | 3001 | `auth` | `pokeledger-auth` |
| catalog-migrate | aucun | _(défaut)_ | `pokeledger-catalog-sync` (cible `migrate`, s'arrête une fois terminé) |
| catalog-sync | aucun | `workers` | `pokeledger-catalog-sync` |
| postgres | 5432 | _(défaut)_ | image `postgres:17` |
| adminer | 8080 (localhost uniquement) | _(défaut)_ | image `adminer:5` |
| redis | 6379 | _(défaut)_ | image `redis:7-alpine` |

`./start-all.sh` démarre automatiquement **tous les services dont le repo est prêt** (présence d'un
`Dockerfile`). Un repo absent, vide ou sans Dockerfile est **ignoré avec un avertissement** :
Auth et catalog-sync s'ajoutent donc tout seuls dès que leur repo est livré.
`--flush` supprime ensuite les clones de `services/` sans modification ni commit non poussé
(le code n'est plus nécessaire pour faire tourner les images ; `./start-all.sh` les reclone au besoin).

`pokeledger-frontend` (app Android) est listé dans `repos.txt` pour être cloné avec les autres, mais ce n'est **pas** un service Docker :
il n'a pas de `Dockerfile` ni de bloc dans `docker-compose.yml`. `./start-all.sh` le clone mais ne le démarre pas
(message « app Android, non démarrée par Docker » à chaque lancement). C'est normal, il n'y a rien à corriger.
`./start-all.sh --no-front` saute complètement le frontend (ni clone, ni démarrage).

catalog-sync n'est **jamais** exposé en HTTP. L'import/export est un module de Core (pas de service séparé).
Dans PostgreSQL, le schéma `catalog` appartient à Core; catalog-sync peut y créer ses tables,
que Core peut lire sans les modifier.

Pour les cartes sans prix market, catalog-sync interroge tcgcsv puis TCGdex ;
Core n'appelle aucune de ces API. Les correspondances non vérifiées et les pannes
sont signalées, les prix existants sont conservés. Les intervalles et délais sont
configurables dans `.env` : voir [la documentation infra](docs/04-infra.md#variables-denvironnement-env)
et le README de catalog-sync pour les limites, la couverture et les licences.

### Se connecter sans frontend

Avec Auth démarré, Bash, `curl` et `python3` :

```bash
source ./scripts/auth.sh
curl -i http://localhost:3000/collection/items -H "Authorization: Bearer $TOKEN"
```

Choisir **1** pour créer un compte avec un nom d'utilisateur, un courriel et un mot
de passe, puis se connecter ; choisir **2** pour se connecter à un compte existant.
Il faut utiliser `source` : le jeton reste ainsi dans `$TOKEN` dans ce terminal,
sans être affiché ni écrit dans un fichier. Pour changer l'adresse d'Auth, définir
`AUTH_URL` avant de lancer le script. Core doit utiliser ses vraies sessions
(`NODE_ENV=production`) pour accepter ce jeton.

### Activer les courriels de réinitialisation

Définir `AUTH_MAIL_TRANSPORT=smtp`, l’expéditeur et le serveur SMTP pour Auth.
Injecter les identifiants SMTP depuis l’environnement de déploiement ou le
fichier local `.env` ignoré par Git. Redémarrer Auth après modification.
Les paramètres sont décrits dans [la documentation infra](docs/04-infra.md#variables-denvironnement-env).

### Consulter la base de données

Après le démarrage, ouvrir [http://localhost:8080](http://localhost:8080) (ou le
port `ADMINER_PORT` configuré dans `.env`). Dans Adminer, choisir **PostgreSQL**,
utiliser le serveur `postgres`, puis saisir `POSTGRES_USER`, `POSTGRES_PASSWORD`
et `POSTGRES_DB` depuis le fichier `.env` local. Adminer permet aussi de modifier
les données selon les droits du compte utilisé ; son accès est limité à localhost.

## Tester les branches d'une PR (sans toucher à sa pile)

Une commande démarre les branches voulues dans une pile **isolée** (autre volume de base, autres
ports), lance le test de bout en bout, puis supprime tout. Ta pile habituelle, tes données et
tes clones `services/` ne sont pas touchés.

```bash
./scripts/try-branches.sh core-api=fix/ma-branche catalog-sync=fix/autre-branche   # ~4 min
./scripts/try-branches.sh                  # tout sur les branches de repos.txt
./scripts/try-branches.sh --keep core-api=fix/ma-branche   # garde la pile (Core :13000, Auth :13001)
CARDEX_API_KEY=... ./scripts/try-branches.sh               # avec une clé Cardex (écrite seulement dans le .env jetable)
```

Le test (`./scripts/smoke-test.sh`) enchaîne inscription, connexion, jeton refusé ou accepté par Core,
inventaire, classeur, déconnexion. Il peut aussi viser une pile déjà démarrée
(`./scripts/smoke-test.sh`), mais il y écrit un compte et une carte de test.

> Ne lancez jamais `docker compose` d'une copie de ce repo sans `COMPOSE_PROJECT_NAME` : le projet
> s'appelle `pokeledger` partout et la copie réutiliserait le volume de votre vraie base.

## Documentation

Tout est dans [docs/](docs/README.md). Points d'entrée :

| Je veux… | Lire |
|---|---|
| Comprendre le produit | [docs/01-produit.md](docs/01-produit.md) |
| Connaître les **règles métier** (source de vérité) | [docs/02-regles-metier.md](docs/02-regles-metier.md) |
| Comprendre l'architecture et les contrats | [docs/03-architecture.md](docs/03-architecture.md) |
| Opérer / modifier cette infra | [docs/04-infra.md](docs/04-infra.md) |
| Voir ce que le client a répondu (Q1–Q31) | [docs/05-decisions-client.md](docs/05-decisions-client.md) |
| Backlog, sprints, Jira | [docs/06-backlog-et-livraison.md](docs/06-backlog-et-livraison.md) |
| Standards, Git flow, définition de terminé | [docs/07-standards.md](docs/07-standards.md) |
| Un terme (finition, double, set secret…) | [docs/08-glossaire.md](docs/08-glossaire.md) |
| Points ouverts et incohérences entre documents | [docs/09-points-ouverts.md](docs/09-points-ouverts.md) |
| Le serveur OVH : état, mise à jour, sauvegarde, reprise | [docs/10-deploiement-ovh.md](docs/10-deploiement-ovh.md) |

**Agents IA** (Claude Code, Cursor, Copilot…) : lire d'abord [AGENTS.md](AGENTS.md).

## Structure du repo

```
pokeledger-infra/
├── README.md                 ← vous êtes ici
├── AGENTS.md / CLAUDE.md     ← consignes pour agents IA
├── docs/                     ← documentation (voir docs/README.md)
├── docker-compose.yml        ← stack complète
├── start-all.sh stop-all.sh status.sh logs.sh reset-all.sh   ← les commandes
├── .env.example              ← modèle de config (le vrai .env n'est PAS versionné)
├── bitbucket-pipelines.yml   ← robots lancés sur chaque PR (vérifications + relecture IA)
├── repos.txt                 ← services à cloner (nom, url, branche)
├── scripts/                  ← sync-repos.sh, flush-repos.sh (appelés par start-all)
├── postgres/init/01-init.sh  ← rôles + schémas (exécuté UNE fois, 1re création du volume)
└── services/                 ← (ignoré par git) repos clonés
```

## Principes d'architecture en 6 lignes

1. L'app Android parle à **Auth** (compte, tokens) et à **Core** (métier) ; jamais aux workers.
2. 1 PostgreSQL, un **schéma par domaine**, un **rôle par service** ; seul Auth touche `auth.*`.
3. Auth crée des **sessions** (`auth.sessions`) ; Core vérifie le token en **lecture seule** dans cette table ; `userId` = `user_id` de la session.
4. 1 Redis : file de synchronisation du catalogue (Core → catalog-sync) et mémoire courte des absences Cardex confirmées.
   **Seul catalog-sync parle à Cardex** (lots et vérifications unitaires) ; Core ne l'appelle jamais.
5. Les données privées sont **isolées par compte**, vérifié côté serveur.
6. Rien n'est inventé : donnée absente = signalée, pas devinée.

## Portail d’administration (P2A26E1-206)

Le sixième dépôt `pokeledger-admin` fournit un site interne TypeScript/Fastify.
`start-all.sh` le clone et active le profil `admin` si son Dockerfile est présent.
Ouvrir <http://localhost:3002> après démarrage. Le compte doit avoir le rôle `admin` ;
aucune promotion n’est possible depuis le site. Core doit inclure `GET /admin/session`
(branche P2A26E1-206-admin-site pendant la revue). Le portail ne reçoit aucun droit SQL.

La clé `ADMIN_SESSION_KEY` est générée dans `.env` sans être affichée. Une rotation
force une reconnexion au portail. Le site valide chaque accès auprès de Core,
y compris Swagger et les fichiers OpenAPI. Les opérations passent uniquement par Auth et Core.
HTTP local est explicitement autorisé via `ADMIN_ALLOW_LOCAL_HTTP=true` ; pour HTTPS,
configurer l’origine publique, `ADMIN_COOKIE_SECURE=true` et `ADMIN_ALLOW_LOCAL_HTTP=false`.
Les clones du nouveau dépôt restent vides tant que son code n’est pas publié.
