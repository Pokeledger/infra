# pokeledger-infra

Démarre toute la stack PokeLedger.

    make up      # clone les repos de repos.txt, puis docker compose up
    make down
    make reset   # supprime la base

| Service | Port |
|---|---|
| core-api | 3000 |
| auth | 3001 (profil `auth`) |
| postgres | 5432 |
| redis | 6379 |

Les workers n'ont pas de port. Pour ajouter un service : décommenter sa ligne
dans `repos.txt`, puis lancer `docker compose --profile auth --profile workers up --build`.

Postgres : un rôle par service (`auth_svc`, `core_svc`, `catalog_sync_svc`,
`import_export_svc`). Seul `auth_svc` accède au schéma `auth`.
