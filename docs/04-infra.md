# 04 — Infra (ce repo)

Document **vivant** : à mettre à jour dans le même commit que tout changement de
compose, env, ports, scripts ou rôles.

## Contenu du repo


| Fichier                                                 | Rôle                                                                      |
| ------------------------------------------------------- | ------------------------------------------------------------------------- |
| [docker-compose.yml](../docker-compose.yml)             | Définit postgres, adminer, redis, core-api, auth, catalog-sync            |
| [start-all.sh](../start-all.sh), [stop-all.sh](../stop-all.sh), [status.sh](../status.sh), [logs.sh](../logs.sh), [reset-all.sh](../reset-all.sh) | Les commandes (`start-all.sh --flush` supprime ensuite les clones inutiles) |
| [.env.example](../.env.example)                         | Modèle de configuration (versionné, **sans secret réel**)                 |
| `.env`                                                  | Config locale (**ignoré par git**)                                        |
| [repos.txt](../repos.txt)                               | `nom url branche` des services à cloner                                   |
| [scripts/sync-repos.sh](../scripts/sync-repos.sh)       | Clone ou met à jour chaque repo dans `services/` ; **ignore** (avertissement) un repo absent, inaccessible ou vide ; ne touche pas à un clone modifié |
| [scripts/auth.sh](../scripts/auth.sh) | Inscription et connexion interactives ; conserve le jeton dans le shell courant |
| [start-all.sh](../start-all.sh) | Active les profils compose des services dont le repo a un `Dockerfile`, puis `up --build -d` ; `--flush` appelle `flush-repos.sh` ; `--no-front` saute le frontend (variable `NO_FRONT=1` lue par `sync-repos.sh`) |
| [scripts/flush-repos.sh](../scripts/flush-repos.sh) | Supprime les clones de `services/` **sans** modification ni commit non poussé |
| [postgres/init/01-init.sh](../postgres/init/01-init.sh) | Crée rôles et schémas (1re création du volume uniquement)                 |
| `services/`                                             | Repos clonés (**ignoré par git**)                                         |

Les URL de `repos.txt` utilisent `ssh.bitbucket.org`. Lors de la synchronisation,
les anciennes URL SSH `git@bitbucket.org:` et `ssh://git@bitbucket.org/` sont
redirigées vers ce nouvel hôte sans modifier les remotes des clones existants.
Pour les autres commandes Git, mettre à jour les remotes concernés séparément.
Avant la première connexion, vérifier la clé d'hôte avec les empreintes publiées
par [Bitbucket](https://support.atlassian.com/bitbucket-cloud/docs/configure-ssh-and-two-step-verification/)
et l'accepter avec `ssh -T git@ssh.bitbucket.org`.




## Services, ports, profils


| Service      | Image / build                        | Port hôte → conteneur           | Profil    | Dépend de                 | Healthcheck      |
| ------------ | ------------------------------------ | ------------------------------- | --------- | ------------------------- | ---------------- |
| postgres     | `postgres:17`                        | `${POSTGRES_PORT:-5432}` → 5432 | défaut    | –                         | `pg_isready`     |
| adminer      | `adminer:5`                          | `127.0.0.1:${ADMINER_PORT:-8080}` → 8080 | défaut | postgres (healthy) | ❌ aucun |
| redis        | `redis:7-alpine`                     | `${REDIS_PORT:-6379}` → 6379    | défaut    | –                         | `redis-cli ping` |
| core-api     | `./services/pokeledger-core-api`     | `${CORE_PORT:-3000}` → 3000     | défaut    | postgres, redis (healthy), core-migrate (terminé avec succès) | ✅ `/health/live` |
| core-migrate | `./services/pokeledger-core-api` (cible `migrate`) | **aucun** | défaut | postgres (healthy), catalog-migrate (terminé avec succès) | ❌ aucun (s'arrête une fois terminé) |
| auth         | `./services/pokeledger-auth`         | `${AUTH_PORT:-3001}` → 3000     | `auth`    | postgres                  | ❌ aucun          |
| catalog-migrate | `./services/pokeledger-catalog-sync` (cible `migrate`) | **aucun** | défaut | postgres (healthy) | ❌ aucun (s'arrête une fois terminé) |
| catalog-sync | `./services/pokeledger-catalog-sync` | **aucun**                       | `workers` | postgres, redis, catalog-migrate (terminé avec succès) | ❌ aucun          |


**Frontend (hors Docker)** : `pokeledger-frontend` (app Android, Kotlin/Compose) figure dans `repos.txt` pour être cloné dans `./services/`,
mais il n'a ni `Dockerfile`, ni bloc dans `docker-compose.yml`, ni port. `./start-all.sh` le clone mais ne le démarre jamais (message d'information à chaque lancement) : comportement attendu.
L'app se compile et se lance avec Android Studio, pas avec Docker. `--no-front` évite le clone.

Chaque service d'application reçoit seulement les variables dont il a besoin
(`DATABASE_URL` avec **son** rôle, `REDIS_URL`).
Les services écoutent sur `PORT=3000` **dans** le conteneur ; seul le port hôte diffère.

> Serveur OVH : les réglages propres au serveur (`deploy/ovh/`, dont `AUTH_TRUST_PROXY` et les places bleu/vert de `core-api` et `auth`) sont décrits dans [10](10-deploiement-ovh.md) et [11](11-deploiement-sans-coupure.md).

## Variables d'environnement (`.env`)


| Variable                                                | Usage                                                                      | Remarque                                                                       |
| ------------------------------------------------------- | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------ |
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`     | Superuser/DB Postgres                                                      | Superuser jamais utilisé par les services                                      |
| `AUTH_DB_PASSWORD`                                      | Mot de passe du rôle `auth_svc`                                            | **Sans apostrophe** (injecté dans du SQL)                                      |
| `AUTH_MAIL_TRANSPORT`, `AUTH_MAIL_FROM` | Transport et expéditeur des courriels de récupération | `smtp` et une adresse autorisée par le fournisseur. Transport vide par défaut. |
| `AUTH_SMTP_HOST`, `AUTH_SMTP_PORT`, `AUTH_SMTP_SECURITY` | Connexion SMTP d’Auth | Par défaut, port `587` et `starttls`. Le mode `none` est réservé aux tests isolés comme Mailpit. |
| `AUTH_SMTP_USER`, `AUTH_SMTP_PASSWORD` | Identifiants SMTP, à fournir ensemble si requis | Injecter par des variables de déploiement protégées ou dans `.env` local. |
| `CORE_DB_PASSWORD`                                      | Rôle `core_svc`                                                            | idem                                                                           |
| `CATALOG_SYNC_DB_PASSWORD`                              | Rôle `catalog_sync_svc`                                                    | idem                                                                           |
| `CARDEX_BASE_URL`, `CARDEX_API_KEY`                     | API catalogue — **catalog-sync seulement** (Core ne parle jamais à Cardex) | Clé reçue par courriel via `POST /api/keys/register` ; **ne jamais committer** |
| `CARDEX_EXTRA_SECRET_RARITIES`                          | **Facultatif** : **ajoute** des raretés à la liste fixe des raretés « secrètes » (RM-CAT-05), sans la remplacer — **catalog-sync seulement** | Laisser vide en usage normal (liste dans `secret-rarities.ts` de catalog-sync). Une synchro **complète** est nécessaire après un changement (la synchro incrémentale ignore les sets inchangés) |
| `TCGCSV_MIN_INTERVAL_MS`, `TCGDEX_MIN_INTERVAL_MS` | Espacement des requêtes de prix dans catalog-sync uniquement | 250 ms (minimum 100) et 300 ms (minimum 1) par défaut ; aucune clé |
| `PRICE_API_TIMEOUT_MS` | Délai des sources de prix de repli, catalog-sync uniquement | 10 000 ms par défaut ; entier positif |
| `POSTGRES_PORT`, `ADMINER_PORT`, `REDIS_PORT`, `CORE_PORT`, `AUTH_PORT` | Ports hôte | Changer si conflit local ; Adminer est lié à `127.0.0.1` |

Les sources de repli sont tcgcsv puis TCGdex (prix market en USD, sans clé).
Après trois pannes réseau, réponses 429 ou 5xx consécutives, la source concernée
est suspendue jusqu'à la prochaine synchronisation ; les diagnostics le signalent.
Les espacements sont propres au processus : ils ne constituent pas un compteur
distribué du quota tcgcsv de 10 000 requêtes par 24 h. Les droits de réutilisation
des prix amont restent à valider avant publication.


> Changer un `*_DB_PASSWORD` **après** le premier démarrage ne change **pas** le rôle
> existant (le script d'init ne rejoue pas) : `./reset-all.sh` (efface les données) ou
> `ALTER ROLE … PASSWORD …` manuel.

À venir probablement (pas encore dans le compose) : durées de vie des tokens. La configuration
d'envoi de courriel (mot de passe oublié) est déjà dans le compose et dans le tableau ci-dessus.
À ajouter à `.env.example` **et** à ce tableau quand introduit.

## Rôles et schémas Postgres

Voir la matrice d'accès dans [03-architecture.md](03-architecture.md#base-de-données).
Points d'attention opérationnels :

- `REVOKE ALL ON SCHEMA public FROM PUBLIC` : aucun service n'écrit dans `public`.
Prisma stocke sa table `_prisma_migrations` dans le schéma de sa connexion : **à valider**
avec les équipes de service (schéma cible des migrations, `multiSchema`).
- Le schéma `catalog` appartient à `core_svc`. `catalog_sync_svc` a `USAGE` et `CREATE`
  sur ce schéma : il peut y créer les objets du catalogue, dont les tables, qui lui appartiennent.
  PostgreSQL ne permet pas de limiter `CREATE` aux seules tables.
- Les tables créées par `catalog_sync_svc` donnent automatiquement `SELECT` à `core_svc`
  (pas de droit d'écriture). Les tables Core des schémas `collection/goals/history`, et ses
  propres tables de `catalog`, restent créées par les migrations exécutées avec `core_svc`.
- Les migrations du catalogue (tables `sets`, `cards`, `sync_runs`) sont lancées par le service
  `catalog-migrate` avec `core_svc`, une fois, avant le démarrage de `catalog-sync`. Si elles échouent,
  le worker ne démarre pas. Le mot de passe de `core_svc` n'est jamais donné au worker.
  `catalog-migrate` n'a pas de profil : il tourne toujours, car Core ne peut pas migrer sans le catalogue.
- Les migrations de Core (tables `collection.items`, `binders`, `binder_cards`) sont lancées par le service
  `core-migrate` avec `core_svc`, une fois, **après** `catalog-migrate` et **avant** `core-api` (leurs tables
  pointent vers `catalog.cards`). Ordre de démarrage : postgres → catalog-migrate → core-migrate → core-api.
  Si une migration échoue, `core-api` ne démarre pas. Le journal Prisma de Core vit dans le schéma `collection`
  (celui du catalogue reste dans `catalog`). Rejouer `core-migrate` est sans effet quand tout est déjà appliqué.
- Prérequis entre repos : `pokeledger-core-api` et `pokeledger-catalog-sync` doivent fournir une cible Docker
  `migrate`. `start-all.sh` refuse de démarrer si le repo catalog-sync n'a pas de Dockerfile.
- Auth gère seul son schéma `auth` (migrations avec `auth_svc`). Exception : `core_svc` a `USAGE` sur `auth` et `SELECT` sur `auth.sessions` seulement (ajouté par la migration d'Auth).
- Créer un nouveau schéma/rôle ⇒ modifier `01-init.sh`, la matrice d'accès, `.env.example`, le compose, et ce document.



## Opérations courantes

Pour consulter la base, ouvrir [http://localhost:8080](http://localhost:8080)
(ou le port `ADMINER_PORT` de `.env`). Dans Adminer, choisir PostgreSQL et le
serveur `postgres`, puis saisir les valeurs locales de `POSTGRES_USER`,
`POSTGRES_PASSWORD` et `POSTGRES_DB`. L'interface permet aussi les modifications
autorisées par le rôle utilisé ; elle n'est accessible que depuis localhost.

```bash
./start-all.sh                       # démarre tout ce dont le repo a un Dockerfile (postgres, redis + services prêts)
./start-all.sh --flush               # idem + supprime ensuite les clones propres de services/
./start-all.sh --no-front            # idem, sans cloner ni démarrer pokeledger-frontend
./status.sh                       # état de tous les services (tous profils)
./logs.sh                     # suivre
docker compose ps             # états + health
docker compose exec postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB"
   # \dn+  schémas    \du  rôles    \dt collection.*  tables
./reset-all.sh                    # ⚠ efface la base et rejoue l'init
docker compose config -q      # valider le YAML
```

Pour tester les routes authentifiées sans frontend, lancer `source ./scripts/auth.sh`
dans Bash, puis utiliser `curl -H "Authorization: Bearer $TOKEN" http://localhost:3000/collection/items`.
Le script nécessite `curl` et `python3` et utilise `AUTH_URL` (par défaut
`http://localhost:3001`). Le jeton reste uniquement dans ce terminal ; Core doit
utiliser ses vraies sessions (`NODE_ENV=production`) pour l'accepter.



### Lancer une synchro du catalogue à la main

Core 0.1.0 expose `POST /admin/catalog/sync` (session au rôle `admin`, corps `{ "mode": "full" }` ou `{ "mode": "incremental" }`, réponse 202 avec un `runId`). Sans compte admin (ce rôle s'attribue en SQL, jamais par l'API publique), on
envoie le job `sync` dans la file `catalog-sync` depuis le conteneur du worker (qui connaît `REDIS_URL`).
Prérequis : la pile tourne avec le profil `workers` (`./start-all.sh` l'ajoute tout seul).

```bash
docker compose --profile workers exec catalog-sync node -e "const {Queue}=require('bullmq');const q=new Queue('catalog-sync',{connection:{url:process.env.REDIS_URL}});q.add('sync',{mode:'full'}).then(j=>{console.log('job',j.id);return q.close()})"
```

`mode` : `full` (tout) ou `incremental` (sets nouveaux ou dont le total change). Suivre l'avancement dans la
base (Adminer, `http://localhost:8080`) :

```sql
select id, status, counters, error from catalog.sync_runs order by started_at desc limit 3;
select (select count(*) from catalog.sets) as extensions, (select count(*) from catalog.cards) as cartes;
```

`status` passe de `running` à `completed`, `partial` (des extensions ont échoué : relancer, les extensions déjà
faites ne sont pas refaites et il n'y a pas de doublon, l'upsert se fait par identifiant Cardex) ou `failed`.
Le worker ne journalise que son démarrage ; les causes sont dans `catalog.sync_runs.error` (`network_error`,
`timeout`, `http_error`, `truncated_pagination`, `duplicate_page_item`, `incomplete_set`).
Un `total` d'extension inférieur à sa liste Cardex (prouvée complète par la pagination) n'est pas une erreur :
l'extension est enregistrée et l'écart est signalé dans `catalog.sync_runs.counters.diagnostics`
(`provider_total_exceeded`, avec `declaredTotal` et `receivedTotal`). Voir P2A26E1-197 et le README de catalog-sync.

**Clé Cardex.** Sans `CARDEX_API_KEY`, Cardex limite à **100 requêtes par jour et par IP** (`429`) : une synchro
complète échoue en `partial`/`failed`. Remplir la ligne du `.env` de ce repo, **sans guillemets ni espace**, puis
**recréer** le worker (un simple redémarrage ne relit pas le `.env`) et vérifier que la clé est arrivée sans
l'afficher :

```bash
docker compose --profile workers up -d --force-recreate catalog-sync
docker compose --profile workers exec -T catalog-sync node -e "console.log('longueur:',(process.env.CARDEX_API_KEY||'').length)"
```

Pendant une synchro complète (plusieurs heures), garder la machine réveillée et sur un réseau stable : une veille
ou un pare-feu qui réécrit les certificats HTTPS (`network_error`) fait échouer des extensions.

### Qui planifie la synchronisation du catalogue

Une seule synchronisation `incremental` automatique tourne : celle de **catalog-sync** (`catalog-sync-every-24h`, 1440 minutes par défaut ;
cette pile ne transmet pas `CATALOG_SYNC_INTERVAL_MINUTES`, la valeur par défaut s'applique). Core 0.1.0 a son propre déclenchement quotidien
(03:00 UTC, `@nestjs/schedule`) : cette pile le désactive avec `CATALOG_SYNC_SCHEDULE_ENABLED: "false"` dans le bloc `core-api` du
compose, sinon deux synchronisations incrémentales par jour doubleraient la consommation du quota Cardex.
Décision du 2026-11-12 : c'est catalog-sync qui planifie. Le déclenchement manuel (`POST /admin/catalog/sync` de Core) reste disponible.
Un déploiement hors de cette pile doit définir la même variable sur Core.

### Tester des branches sans toucher à sa pile

`./scripts/try-branches.sh [--keep] [service=branche ...]` copie l'infra dans un dossier temporaire, y écrit
un `repos.txt` avec les branches demandées, démarre une pile **isolée** (projet Docker `pokeledger-try`, donc
volume `pokeledger-try_pgdata`, ports 13000 Core, 13001 Auth, 15432 Postgres, 16379 Redis, 18080 Adminer),
attend `core-api`, lance `./scripts/smoke-test.sh`, puis supprime la pile et la copie (`--keep` les garde).
Le projet Docker porte le nom fixe `pokeledger` (`name:` du compose) : toute copie lancée sans
`COMPOSE_PROJECT_NAME` partage le volume de la vraie base. Le script le fixe toujours.

### Ajouter un service (checklist)

1. Ajouter/décommenter la ligne dans `repos.txt` (nom, URL SSH Bitbucket, **branche**).
2. Ajouter le bloc dans `docker-compose.yml` (profil si optionnel, **pas de** `ports:` **pour un worker**, `depends_on` avec `service_healthy`) **et** une ligne `add <profil> <repo>` dans `start-all.sh` pour l'activer automatiquement.
3. Si besoin d'un rôle/schéma : `01-init.sh` + variable `*_DB_PASSWORD` dans `.env.example` et compose.
4. Mettre à jour README (tableau des ports) + ce document + [AGENTS.md](../AGENTS.md) si une règle change.
5. `./reset-all.sh && ./start-all.sh`, puis vérifier `ps`, `\dn+`, `\du`.



### Dépannage


| Symptôme                                         | Cause probable                                 | Action                                                           |
| ------------------------------------------------ | ---------------------------------------------- | ---------------------------------------------------------------- |
| `./start-all.sh` échoue au clonage                      | Clé d'hôte non acceptée, pas de clé SSH Bitbucket ou branche inexistante | Vérifier `ssh -T git@ssh.bitbucket.org`, la branche dans `repos.txt` |
| Message « app Android, non démarrée par Docker » pour `pokeledger-frontend` | Normal : app Android, pas un service Docker | Rien à faire |
| `build` : `services/…` introuvable               | `sync` non exécuté / clone échoué              | `./scripts/sync-repos.sh`                                                      |
| Rôle ou schéma manquant / mot de passe refusé    | Volume créé avant la modif d'init              | `./reset-all.sh`                                                     |
| `permission denied for schema/table` côté worker | Volume initialisé avant l'ajout du droit `CREATE` ou table hors `catalog` | Appliquer les permissions de `01-init.sh` manuellement, ou recréer le volume après sauvegarde |
| Port déjà utilisé                                | Conflit local                                  | Changer `*_PORT` dans `.env`                                     |
| Init SQL en erreur                               | Apostrophe dans un mot de passe                | Retirer l'apostrophe, `./reset-all.sh`                               |




## État actuel et dette connue


| #   | Constat                                                                                                                                       | Impact                            | Piste                                                                     |
| --- | --------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------- | ------------------------------------------------------------------------- |
| 1   | **Validé le 2026-10-31** : `./start-all.sh` clone, construit et démarre Postgres, Redis et core-api ; schémas, rôles et isolation de `auth` vérifiés | –                                 | Auth et catalog-sync restent à tester (repos pas encore créés sur Bitbucket) |
| 2   | ~~`core-api` suit la branche `feature/docker`~~ **Réglé** : `repos.txt` suit `develop` sur la branche `develop` et `main` sur la branche `main` (release 0.1.0 ; PR Docker de core-api #8 fusionnée) | –                                 | –                                                                         |
| 3   | `.env` identique à `.env.example` (valeurs d'exemple)                                                                                         | Secrets faibles                   | Régénérer mots de passe                                   |
| 4   | Healthcheck seulement sur core-api (`/health/live`)                                                                                           | Auth et catalog-sync à ajouter    | Exposer `/health` dans chaque service                                     |
| 5   | ~~Pas de cible pour les profils~~ **Réglé** : `./start-all.sh` active seul les profils des repos prêts                                                                                                          | –         | –                                                       |
| 6   | Pas de seed/jeu de données de test (10 000 cartes, 2 comptes)                                                                                 | Perf/isolation non testables      | Script de seed                                                            |
| 7   | ~~Pas de CI sur ce repo~~ **Réglé** : `bitbucket-pipelines.yml` (compose valide, aucun `.env` versionné, scripts `.sh` sans erreur de syntaxe) + relecture IA `Claude review`. Variables Bitbucket à créer par repo : `CLAUDE_CODE_OAUTH_TOKEN` et `BITBUCKET_REVIEW_TOKEN` (secrètes) | – | – |
| 8   | Le fournisseur SMTP doit être configuré pour chaque déploiement qui livre des courriels | Auth | Voir les variables d’environnement ci-dessus. |
| 9   | `./reset-all.sh` ne redémarre pas la stack                                                                                                        | –                                 | Documenté ; enchaîner avec `./start-all.sh`                                      |
| 10  | Redis sans mot de passe, ports Postgres/Redis exposés sur l'hôte                                                                              | Acceptable en dev local seulement | Ne pas déployer tel quel                                                  |

## Portail admin — P2A26E1-206

Service `admin`, profil `admin`, build `services/pokeledger-admin`, port
`127.0.0.1:${ADMIN_PORT:-3002}:3000`, dépendances Auth démarré et Core sain.
Healthcheck `/health/live` défini par son Dockerfile. Aucun volume, schéma ou rôle SQL.
Le site consomme `POST /auth/login`, `POST /auth/logout`, `GET /admin/session`,
`POST /admin/catalog/sync`, `GET /admin/catalog/sync/:id`. Les documents OpenAPI
sont livrés avec une révision source et servis derrière la même garde admin.

| Variable | Usage |
|---|---|
| `ADMIN_PORT` | Port hôte local, 3002 par défaut |
| `ADMIN_PUBLIC_ORIGIN` | Origine exacte du navigateur pour la validation Origin/CSRF |
| `ADMIN_SESSION_KEY` | Clé AES-GCM, 32 octets en hex ; générée par start-all.sh dans .env, jamais affichée |
| `ADMIN_COOKIE_SECURE` | `false` en HTTP local ; `true` avec HTTPS |
| `ADMIN_ALLOW_LOCAL_HTTP` | `true` seulement pour cette pile locale ; `false` avec HTTPS |

`AUTH_BASE_URL=http://auth:3000` et `CORE_BASE_URL=http://core-api:3000` restent
internes. Le navigateur ne reçoit pas le token Auth : cookie chiffré HttpOnly,
SameSite Strict, expiration Auth conservée et revalidation de rôle par requête.
Le site échoue fermé si Core est indisponible, et conserve la session pour permettre une reprise.
La déconnexion révoque dans Auth avant de confirmer le succès ; une panne est affichée.

Prérequis de livraison : publier le nouveau dépôt et livrer l’endpoint Core
`GET /admin/session` avant d’activer le portail. L’API refuse un rôle `user` avec 403
et une session absente/expirée/supprimée avec 401. Aucune requête du portail ne renouvelle
l’expiration de la session et aucun JWT n’est introduit.
