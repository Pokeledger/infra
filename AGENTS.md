# AGENTS.md — consignes pour agents IA (et humains pressés)

Repo : **pokeledger-infra** — orchestration Docker de la stack backend PokeLedger.
Langue de travail : **français** pour la doc et les messages ; **anglais** pour le
code, les identifiants, les noms de tables/colonnes/routes.

## 1. Lis ceci avant de toucher quoi que ce soit

| Tâche | Document obligatoire |
|---|---|
| Toute question « comment le produit doit se comporter » | [docs/02-regles-metier.md](docs/02-regles-metier.md) |
| Toucher compose, Postgres, `.env`, scripts | [docs/04-infra.md](docs/04-infra.md) |
| Toucher schémas / rôles / droits SQL | [docs/03-architecture.md](docs/03-architecture.md) §Base de données + [docs/04-infra.md](docs/04-infra.md) §Rôles |
| Vocabulaire ambigu (finition, double, secret rare…) | [docs/08-glossaire.md](docs/08-glossaire.md) |
| Tu hésites entre deux documents contradictoires | [docs/09-points-ouverts.md](docs/09-points-ouverts.md) |
| Toucher au serveur de production (OVH), le mettre à jour, le sauvegarder ou le restaurer | [docs/10-deploiement-ovh.md](docs/10-deploiement-ovh.md) |

Ordre de priorité des sources en cas de conflit :
1. Réponses du client ([docs/05-decisions-client.md](docs/05-decisions-client.md))
2. Règles métier ([docs/02-regles-metier.md](docs/02-regles-metier.md))
3. Dossier de démarrage / Jira (résumés dans [docs/06](docs/06-backlog-et-livraison.md))
4. Brouillon d'architecture ([docs/03](docs/03-architecture.md)) — **c'est un brouillon**

## 2. Ce que fait (et ne fait pas) ce repo

Fait : compose, init Postgres, `.env.example`, clonage des repos de service, doc transverse.
Ne fait pas : code NestJS / Android, migrations applicatives, logique métier.
→ Si une demande implique du code métier, il va dans le repo du service concerné
(`services/<nom>/`, qui est un repo git **séparé** et ignoré ici).

## 3. Règles d'or

1. **Ne jamais committer `.env`** (ignoré). Seul `.env.example` est versionné, **sans secret réel**.
2. **Ne jamais écrire un mot de passe/secret dans un log, une doc ou un commit.**
3. `postgres/init/*.sh` ne s'exécute **qu'à la première création du volume**.
   Après modification : `./reset-all.sh` (⚠ efface toutes les données locales — demander confirmation).
4. Les mots de passe `*_DB_PASSWORD` sont injectés dans du SQL entre apostrophes :
   **pas d'apostrophe** dans leurs valeurs.
5. Respecter l'**ownership des schémas** : `auth` → `auth_svc` seul ; `catalog`, `collection`,
   `goals`, `history` → `core_svc`. Core lance ses migrations ; `catalog_sync_svc` peut créer
   ses propres tables dans `catalog` et accorde automatiquement `SELECT` à Core.
6. **Pas de FK SQL cross-schéma vers `auth.users`** ; `user_id` = UUID de la session (`auth.sessions.user_id`). Core ne lit que `auth.sessions` et `auth.account_deletions` (lecture seule, P2A26E1-199).
7. **catalog-sync jamais exposé** (pas de `ports:`). Import/export = module de Core, **pas** de service séparé.
   **Core ne parle jamais à Cardex** : tout (lots et vérifications) passe par catalog-sync (`RM-CAT-14`).
8. **N'invente pas de règle métier.** Si le doc ne tranche pas : ajoute/lis l'entrée dans
   [docs/09-points-ouverts.md](docs/09-points-ouverts.md) et demande, au lieu de choisir en silence.
9. **Doc dans le même changement que le code** : modifier compose/env/ports/rôles ⇒ mettre à jour
   README + [docs/04-infra.md](docs/04-infra.md) dans le même commit.
10. Actions destructrices ou sortantes (`./reset-all.sh`, `docker volume rm`, `git push`, `--force`) :
    **confirmer avec l'utilisateur d'abord.**

## 4. Commandes

```bash
./start-all.sh             # .env (si absent) + sync repos + démarre les services dont le repo a un Dockerfile
./start-all.sh --flush     # idem + supprime les clones inutiles (jamais ceux avec modifs/commits non poussés)
./start-all.sh --no-front  # idem, sans cloner ni démarrer pokeledger-frontend (app Android, pas un service Docker)
./scripts/flush-repos.sh   # supprime seulement les clones propres
./status.sh                # état de tous les services
./stop-all.sh              # stop, garde les données
./logs.sh [service]        # logs en continu
./reset-all.sh             # EFFACE la base (demande confirmation ; --yes pour l'éviter)
./scripts/sync-repos.sh      # clone / met à jour services/ selon repos.txt
./scripts/try-branches.sh [service=branche ...]  # teste des branches dans une pile isolée + smoke test, puis nettoie (~4 min)
./scripts/smoke-test.sh    # test de bout en bout d'une pile déjà démarrée (écrit un compte et une carte de test)

docker compose config -q                              # valider le YAML compose
docker compose ps                                     # état + health
docker compose exec postgres psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c '\dn+'   # schémas
docker compose --profile '*' ps                                                     # tous profils confondus
```

## 5. Vérifier son travail (checklist avant de dire « terminé »)

- [ ] `docker compose config -q` passe.
- [ ] Si SQL/init modifié : `./reset-all.sh && ./start-all.sh`, puis `\dn+` et `\du` montrent les bons schémas/rôles.
- [ ] Si port/variable/service ajouté : `.env.example`, README, [docs/04-infra.md](docs/04-infra.md) à jour.
- [ ] Aucun secret dans `git diff`.
- [ ] Si tu as touché une règle métier ou une décision : [docs/02](docs/02-regles-metier.md) / [docs/09](docs/09-points-ouverts.md) à jour.
- Ne prétends **pas** avoir vérifié ce que tu n'as pas exécuté (voir DoD dans [docs/07-standards.md](docs/07-standards.md)).

## 6. Conventions de commit / Git

- Branches du projet : `develop` (dev) et `main` (production taguée). Récits Jira : `P2A26E1-<n>`.
- Message de commit : `<Portée>: <résumé impératif>` (ex. `Infra: ajoute healthcheck core-api`), clé Jira si applicable.
- Ne committer/pousser que sur demande explicite.

## 7. Vocabulaire minimal (détails dans le glossaire)

- **Finition** : `normal` | `holo` | `reverse` (rien d'autre côté client).
- **Possession** : (utilisateur, carte, finition, quantité ≥ 1) — unique par triplet.
- **Double** : `max(quantité − 1, 0)` **par carte ET finition**. 1 normale + 1 holo = 0 double.
- **Wishlist = objectif** (même structure) ; **n'est pas** une possession.
- **Numéro Pokédex ≠ numéro de collection ≠ identifiant fournisseur** — ne jamais les substituer.
- **Carte locale** : hors API, appartient à un utilisateur, jamais dans un set officiel.
