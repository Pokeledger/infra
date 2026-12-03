# Changelog

Toutes les modifications notables de PokeLedger Infra sont consignées ici.
Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et le projet suit le [versionnement sémantique](https://semver.org/lang/fr/).

## [Non publié]

## [0.4.1] - 2026-12-03

### Modifié
- Règles de prix (accord de l'équipe du 2026-12-03) : RM-PRI-01 accepte `unlimited` et `unlimitedHolofoil` de Cardex, RM-PRI-04 garde un prix sans date avec la date de lecture, signalée.

### Ajouté
- Une nouvelle étiquette de version (`v…`) demande la mise en ligne à pokeledger-infra (variable secrète `DEPLOIEMENT_TOKEN`).

## [0.4.0] - 2026-12-03

### Ajouté
- Lancement automatique : pipeline « automatique » programmée sur `main`, qui ne déploie que du nouveau et ne retente pas seule une version en échec.
- Pipeline Bitbucket « deployer » (bouton) : récupère les versions étiquetées de `main`, sauvegarde la base et déploie sans coupure (`deploy/ovh/livrer.sh`).
- Déploiement sans coupure de `core-api` et `auth` sur le serveur OVH : deux places, montée par paliers, retour en arrière automatique (`deploy/ovh/deployer.sh`, `docs/11-deploiement-sans-coupure.md`).

## [0.3.3] - 2026-12-03

Correctif urgent : un seul réglage change.

### Corrigé
- Serveur OVH : `AUTH_TRUST_PROXY=1` pour Auth. Les limites de tentatives par adresse étaient communes à tous les utilisateurs, Auth voyant l'adresse de Caddy.

## [0.3.2] - 2026-12-02

### Ajouté
- Docker Compose transmet à catalog-sync les réglages des prix de secours `TCGCSV_MIN_INTERVAL_MS`, `TCGDEX_MIN_INTERVAL_MS`, `PRICE_API_TIMEOUT_MS` (P2A26E1-213).
- Sauvegarde de la base : `scripts/backup-db.sh` (supprime les sauvegardes de plus de `BACKUP_KEEP_DAYS` × 24 h) et fichiers du serveur OVH dans `deploy/ovh/` (P2A26E1-219).

### Documenté
- Déploiement sur le serveur OVH, reprise et ce qui reste non vérifié : `docs/10-deploiement-ovh.md` (P2A26E1-219).
- Fournisseur de courriel tranché (A22, P2A26E1-217) et proposition de sources de prix de repli (P2A26E1-214).

## [0.3.1] - 2026-11-25

### Modifié
- Photos de possession (P2A26E1-207) : la variable `CORE_PUBLIC_URL` est retirée de `docker-compose.yml`, de `.env.example` et de `docs/04-infra.md`. Core renvoie maintenant `photoUrl` comme un chemin relatif à son adresse (comme les photos des classeurs partagés) et n'a plus besoin de ce réglage. À déployer avec la PR correspondante de pokeledger-core-api ; une variable `CORE_PUBLIC_URL` restée dans un `.env` existant est simplement ignorée.

## [0.3.0] - 2026-11-25

### Ajouté
- Docker Compose transmet à Auth les paramètres d'envoi de courriel `AUTH_MAIL_*` et `AUTH_SMTP_*` (P2A26E1-194).
- Le portail admin est intégré à Docker Compose (profil `admin`, accessible depuis la machine seulement) ; `start-all.sh` génère la clé `ADMIN_SESSION_KEY` dans `.env` sans l'afficher (P2A26E1-206).

### Documenté
- Règles de confirmation d'un échange terminé (P2A26E1-198), suppression de compte (P2A26E1-199, RM-ACC-11), chargement du catalogue à la demande (P2A26E1-203) et codes de pagination de catalog-sync (P2A26E1-197).

## [0.2.0-preview] - 2026-11-19

Préversion de développement, pas la version finale. Limites connues : aucun serveur déployé ni HTTPS ; secrets d'exemple dans la pile ; catalogue partiel (10 extensions refusées par la synchro Cardex) ; non vérifié sur appareil réel ni au-delà de 1 000 cartes.

Pile Docker complète avec migrations ordonnées, contrat de session documenté, hôte SSH corrigé. Limite : `repos.txt` exige une clé SSH.

## [0.1.0] - 2026-11-12

Première version d'Infra : le repo d'orchestration qui démarre toute la pile backend de PokeLedger avec un seul `./start-all.sh`. Il ne contient aucun code métier. Version préliminaire (0.x). Ce repo n'a pas de `package.json` : la version est portée par le tag `v0.1.0` sur `main`.

Les quatre repos listés dans `repos.txt` ont chacun leur tag `v0.1.0` sur `main` (Core API, Auth, catalog-sync, frontend). Sur `main`, `repos.txt` suit donc leur branche `main` ; sur `develop`, il continue de suivre `develop` (le report de la release dans `develop` ne l'écrase pas).

### Ajouté

#### Pile Docker (`docker-compose.yml`)
- Projet Docker `pokeledger`. Services : `postgres` (PostgreSQL 17), `adminer` (Adminer 5, lié à `127.0.0.1`, port 8080), `redis` (Redis 7), `core-api` (port 3000, vérifié par `/health/live`), `core-migrate`, `auth` (profil `auth`, port 3001), `catalog-migrate` et `catalog-sync` (profil `workers`, aucun port : jamais exposé en HTTP).
- Ordre de démarrage : `catalog-migrate` puis `core-migrate` puis `core-api`, chacun attendant la fin réussie du précédent. Core ne peut pas migrer sans les tables du catalogue.
- Un rôle PostgreSQL par service (`auth_svc`, `core_svc`, `catalog_sync_svc`) et un schéma par domaine, créés par `postgres/init/01-init.sh` à la première création du volume. Chaque service ne reçoit que ses variables, avec son propre rôle. Le worker catalog-sync n'a jamais le mot de passe de migration.
- Le fichier `.env` est créé depuis `.env.example` au premier démarrage ; il n'est jamais versionné.
- `pokeledger-frontend` (app Android) est cloné par `repos.txt` mais jamais démarré par Docker (aucun `Dockerfile`).

#### Commandes
- `./start-all.sh [--flush] [--no-front]`, `./stop-all.sh`, `./status.sh`, `./logs.sh [service]`, `./reset-all.sh [--yes]` (efface la base, demande confirmation).
- `scripts/sync-repos.sh` clone ou met à jour les repos de `repos.txt` dans `services/` ; un repo absent, vide ou sans `Dockerfile` est ignoré avec un avertissement, sauf `core-api`, obligatoire. `scripts/flush-repos.sh` supprime les clones devenus inutiles et conserve ceux qui ont des modifications ou des commits non poussés.
- `source ./scripts/auth.sh` crée un compte ou se connecte à Auth ; le jeton reste dans `$TOKEN`, sans être affiché ni écrit dans un fichier (PR #14).
- `scripts/smoke-test.sh` : parcours de bout en bout inscription, connexion, jeton refusé puis accepté par Core, inventaire, classeur, déconnexion. `scripts/try-branches.sh [--keep] [service=branche ...]` le lance sur une pile isolée (autre projet Docker, autre volume, autres ports) bâtie sur les branches voulues, puis supprime tout, en environ 4 minutes (PR #12).

#### Intégration continue
- Bitbucket Pipelines sur chaque pull request, avec deux étapes en parallèle sur les runners du cours : « Qualité du code » (aucun `.env` versionné, `docker compose config` valide, syntaxe des scripts `.sh`) et « Claude review » (revue au format P0 à P3 avec verdict de merge, relue en plusieurs parties pour les gros diffs ; l'étape devient rouge si Claude n'a plus de crédits). Consignes de revue dans `.claude/review-instructions.md` (PR #2, #4, #7, #13).

#### Documentation
- `docs/` : produit, règles métier, architecture, infra, décisions du client, backlog, standards, glossaire, points ouverts et résumé d'architecture. `AGENTS.md` et `CLAUDE.md` pour les agents.

### Décisions
- Planificateur de la synchronisation du catalogue (2026-11-12) : c'est catalog-sync qui garde la synchronisation `incremental` quotidienne (`catalog-sync-every-24h`, 1440 minutes par défaut). Le déclenchement quotidien de Core 0.1.0 (03:00 UTC) est désactivé dans la pile avec `CATALOG_SYNC_SCHEDULE_ENABLED: "false"` sur `core-api`, pour ne pas doubler la consommation du quota Cardex. Le déclenchement manuel par `POST /admin/catalog/sync` reste disponible. Voir `docs/04-infra.md`.

### Limites connues
- La pile ne transmet pas `CATALOG_SYNC_INTERVAL_MINUTES` à catalog-sync : l'intervalle reste à 24 heures. Un déploiement hors de cette pile doit lui-même désactiver le planificateur de Core, qui est actif par défaut.
- Sans `CARDEX_API_KEY`, Cardex limite à 100 requêtes par jour et par IP : une synchronisation complète échoue en `partial` ou `failed`.
- Redis n'a pas de mot de passe et les ports PostgreSQL et Redis sont publiés sur l'hôte : pile de développement local, à ne pas déployer telle quelle. Le `.env` créé au premier démarrage porte les mots de passe d'exemple, à changer.
- Seul `core-api` a un contrôle de santé dans le compose. Il n'y a pas de jeu de données de test.
- `scripts/smoke-test.sh` et `scripts/try-branches.sh` demandent Docker et ne sont pas lancés par la CI.
