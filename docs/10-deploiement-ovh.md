# 10 — Déploiement sur le serveur OVH : état, mise à jour, sauvegarde, reprise

Ticket : P2A26E1-219. Document **vivant** : à mettre à jour dans le même changement que tout ce qui touche le
serveur de production. Les faits datés « vérifié » ont été relevés le **2 déc. 2026**, en lecture seule, sauf le branchement du courriel (section 6) qui a modifié le `.env` du serveur ce jour-là. Ce qui n'a
**pas** été vérifié est dit comme tel (section 7). Aucun secret dans ce document.

## 1. Ce qui tourne

| Élément | Valeur (vérifiée) |
|---|---|
| Serveur | VPS OVH, Ubuntu 24.04, Docker 29 et Compose v5, 38 Go de disque (35 % utilisés), 3,8 Go de mémoire + 2 Go de swap |
| Adresse | `167.114.183.221` ; accès par SSH avec un compte personnel (`<utilisateur>`), sudo sans mot de passe |
| Dossier de la stack | `/opt/pokeledger` (copie de ce repo + `services/` + `.env`) |
| Services | postgres, redis, core-api, auth, catalog-sync, admin, adminer, caddy (8 conteneurs, tous en `restart: unless-stopped`) |
| Versions déployées | fichier `/opt/pokeledger/DEPLOYED_VERSIONS` : infra v0.3.1, auth v0.3.0, core-api v0.3.2, catalog-sync v0.3.1, admin v0.3.2 |
| Pare-feu | `ufw` actif : seuls 22 (SSH), 80 et 443 (tcp et udp) sont ouverts, en IPv4 et IPv6 |

Noms de domaine (DNS chez Cloudflare, domaine `pokeledger.trade`, valable jusqu'au 30 nov. 2027) :

| Nom | Va vers |
|---|---|
| `api.pokeledger.trade` | core-api |
| `auth.pokeledger.trade` | auth |
| `pokeledger.trade` | admin (redirige, code 302) |

Les trois noms pointent vers `167.114.183.221`. Seul **Caddy** écoute sur internet (ports 80 et 443) ; il obtient et renouvelle seul les
certificats Let's Encrypt, et renvoie `http` vers `https`. Postgres, Redis, Core, Auth et catalog-sync ne sont **pas** publiés directement.

Le **portail admin est public** : `https://pokeledger.trade` y mène, à travers Caddy. Ses ports d'hôte (admin sur `127.0.0.1:3002`) et celui
d'Adminer (`127.0.0.1:8080`), eux, ne répondent que sur le serveur (tunnel SSH). Adminer n'a aucun nom de domaine.

### Réglage obligatoire d'Auth derrière Caddy

`AUTH_TRUST_PROXY: "1"` (posé dans `deploy/ovh/docker-compose.override.yml`) : un seul proxy devant Auth, Caddy.
Sans lui, Auth voit l'adresse de Caddy pour tout le monde et les limites par IP (connexion, inscription, limite générale)
sont communes à tous les utilisateurs.

Posé et vérifié sur le serveur le 3 déc. 2026, avec des demandes sans effet sur `/auth/refresh` : avant, deux adresses
différentes vidaient le même compteur ; après, chacune a le sien, et un en-tête `X-Forwarded-For` inventé ne donne pas un
compteur neuf.

Reste commun : les connexions faites par le portail admin, qui appelle Auth directement sans transmettre l'adresse du visiteur.

### Réglages obligatoires du portail admin en https

Le `.env` du serveur **doit** contenir ces trois lignes (les défauts de `.env.example` sont faits pour le poste local et ne conviennent pas en public) :

```
ADMIN_PUBLIC_ORIGIN=https://pokeledger.trade
ADMIN_COOKIE_SECURE=true
ADMIN_ALLOW_LOCAL_HTTP=false
```

Vérifié le 3 déc. 2026 (UTC) : les trois valeurs sont posées sur le serveur et vues par le conteneur ; le cookie de session `pl_admin` est `Secure`, `HttpOnly`,
`SameSite=Strict`, l'en-tête `Strict-Transport-Security` est présent et `http://pokeledger.trade` répond 308 vers `https`.

La configuration propre au serveur est versionnée dans [deploy/ovh/](../deploy/ovh/) : `Caddyfile` et
`docker-compose.override.yml`, copies exactes de ce qui tourne (aucun secret). Le `.env` de production n'est **pas** dans git.

**Emplacements sur le serveur** (ils diffèrent de ceux du dépôt) :

| Fichier du dépôt | Emplacement sur le serveur |
|---|---|
| `deploy/ovh/docker-compose.override.yml` | `/opt/pokeledger/docker-compose.override.yml` |
| `deploy/ovh/Caddyfile` | `/opt/pokeledger/caddy/Caddyfile` (l'override monte `./caddy/Caddyfile`) |
| `deploy/ovh/pokeledger-backup.cron` | `/etc/cron.d/pokeledger-backup` |
| `deploy/ovh/pokeledger-backup.logrotate` | `/etc/logrotate.d/pokeledger-backup` (proposé, pas encore installé) |

Depuis `/opt/pokeledger`, les deux premiers se posent ainsi :

```bash
sudo mkdir -p caddy
sudo install -m 644 deploy/ovh/Caddyfile caddy/Caddyfile
sudo install -m 644 deploy/ovh/docker-compose.override.yml docker-compose.override.yml
```

## 2. Vérifier que tout va bien

Sur le serveur (`cd /opt/pokeledger`, les commandes `docker compose` demandent `sudo` : le `.env` n'est lisible que par root) :

```bash
sudo docker compose ps                       # tous les services « Up », les healthchecks « healthy »
curl -s -o /dev/null -w "%{http_code}\n" https://auth.pokeledger.trade/health/live   # attendu : 200
curl -s -o /dev/null -w "%{http_code}\n" https://api.pokeledger.trade/health/live    # attendu : 200
sudo docker compose logs --since 1h auth core-api | grep -i error
```

Vérifié le 2 déc. 2026, depuis le serveur : 200 pour Auth et Core, certificat Let's Encrypt valide jusqu'au 28 fév. 2027.

> **Piège réseau.** Depuis certains réseaux (réseau d'école avec pare-feu), le DNS **et** le certificat https sont
> falsifiés : le domaine semble pointer ailleurs et le certificat vient du pare-feu (Fortinet). Ce n'est pas une panne du
> serveur. Pour tester de l'extérieur, utiliser les **données mobiles** ou lancer le test depuis le serveur.

## 3. Mettre à jour une version

> Une fois installé, le [déploiement sans coupure](11-deploiement-sans-coupure.md) remplace cette procédure pour `core-api` et `auth`.

Principe : les images sont **construites sur le serveur** (`docker compose build`, directive `build:` du compose), à partir du code
présent dans `services/<dépôt>`. Il n'y a pas de registre d'images.

Procédure proposée (**non rejouée** : voir section 7) :

1. Sauvegarder la base (section 4). Noter les versions actuelles (`cat DEPLOYED_VERSIONS`).
2. Mettre le code de la version taguée voulue dans `services/<dépôt>`.
3. `sudo docker compose up -d --build <service>` (un service à la fois : `auth`, `core-api`, `catalog-sync`, `admin`).
   Les migrations tournent **avant** le service : `catalog-migrate` et `core-migrate` sont des services du compose qui s'exécutent une fois (ils sont à l'état « Exited (0) » quand tout va bien) ; Auth applique les siennes à son démarrage (`npm run start:docker`, soit `prisma migrate deploy` puis le service). Si Compose relance bien `core-migrate` après une reconstruction de l'image : non vérifié.
4. Contrôler la section 2, puis mettre à jour `DEPLOYED_VERSIONS`.
5. En cas d'échec : remettre le code de la version précédente et refaire l'étape 3. Si une migration a changé la base, restaurer la sauvegarde de l'étape 1 (section 5).

## 4. Sauvegarde de la base

Script : [scripts/backup-db.sh](../scripts/backup-db.sh). Un `pg_dump` (format `custom`) par exécution, fichier lisible par le propriétaire seulement,
suppression des sauvegardes de plus de 7 jours (`BACKUP_KEEP_DAYS`, 7 par défaut, 1 au minimum). Un fichier vide n'est jamais gardé et rien n'est supprimé si la sauvegarde échoue.

```bash
cd /opt/pokeledger
sudo BACKUP_DIR=/var/backups/pokeledger ./scripts/backup-db.sh
```

Règle retenue par défaut : **1 sauvegarde par jour, 7 jours gardés, sur le serveur**. Une sauvegarde qui ne vit que sur le serveur ne protège pas contre la
perte du serveur : copier de temps en temps un fichier ailleurs (décision d'équipe à prendre).

**État au 2 déc. 2026 : installé sur le serveur.**
- Script copié dans `/opt/pokeledger/scripts/backup-db.sh` (propriétaire root), dossier `/var/backups/pokeledger` (droits 700, root seulement).
- Tâche automatique : [deploy/ovh/pokeledger-backup.cron](../deploy/ovh/pokeledger-backup.cron), installée dans `/etc/cron.d/pokeledger-backup`. Elle tourne **chaque jour à 03:00 heure du serveur (UTC)**, soit 22:00 à Montréal en hiver, et écrit son journal dans `/var/log/pokeledger-backup.log`.
- **Vérifié** : une sauvegarde lancée à la main le 2 déc. 2026 a produit un fichier de 1,8 Mo (droits 600), lisible comme une archive valide (`pg_restore --list` : 5 schémas, 62 tables).
- **Non vérifié** : une exécution **automatique** par `cron` (le journal de `cron` n'a rien montré au moment de l'installation). À contrôler le lendemain : un nouveau fichier doit apparaître dans `/var/backups/pokeledger` et le journal ne doit contenir aucune erreur.

**Journal.** `/var/log/pokeledger-backup.log` grossit à chaque exécution. La rotation proposée est dans
[deploy/ovh/pokeledger-backup.logrotate](../deploy/ovh/pokeledger-backup.logrotate) ; elle **n'est pas installée** sur le serveur.

La copie du script installée sur le serveur le 2 déc. 2026 est antérieure au refus de `BACKUP_KEEP_DAYS=0` ; la tâche automatique passe `7`, elle n'est donc pas concernée. À recopier à la prochaine mise à jour.

Pour réinstaller sur un autre serveur : copier le script dans `/opt/pokeledger/scripts/`, créer le dossier (`sudo install -d -m 700 /var/backups/pokeledger`), puis copier le fichier `.cron` dans `/etc/cron.d/` (propriétaire root, droits 644).

## 5. Reprise après incident

| Situation | Action |
|---|---|
| Un service est tombé | `sudo docker compose up -d <service>` ; lire `sudo docker compose logs <service>`. La reprise après redémarrage du serveur est automatique (`restart: unless-stopped`). |
| La base est perdue ou abîmée | Restaurer la dernière sauvegarde (ci-dessous). |
| Le serveur est perdu | Nouveau serveur, Docker, copie du repo, de `services/`, du `.env`, des fichiers de `deploy/ovh/` aux emplacements de la section 1 (dont `caddy/Caddyfile`), DNS vers la nouvelle adresse, puis restauration de la base. Caddy refait les certificats seul. |

Restauration (**destructive : demande l'accord du responsable du back-end avant de la faire en production**). La séquence
« base vide puis `pg_restore` » a été **testée en local le 2 déc. 2026** : mêmes tables, et les propriétaires des schémas (`auth_svc`, `core_svc`) sont conservés.

```bash
cd /opt/pokeledger
sudo docker compose stop core-api auth catalog-sync admin        # personne n'écrit pendant la restauration
sudo docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d postgres -c "DROP DATABASE IF EXISTS \"$POSTGRES_DB\"" -c "CREATE DATABASE \"$POSTGRES_DB\""'
sudo docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --exit-on-error' < /var/backups/pokeledger/pokeledger-AAAAMMJJ-HHMMSS.dump
sudo docker compose up -d core-api auth catalog-sync admin
```

Les rôles (`auth_svc`, `core_svc`, `catalog_sync_svc`) existent déjà tant que le volume Postgres n'est pas recréé (voir règle 3 de `AGENTS.md`).

## 6. Courriel du mot de passe oublié en production

**Branché et prouvé le 2 déc. 2026.** Avant, `AUTH_MAIL_TRANSPORT` était vide : Auth le signalait (`MailNotConfiguredError`) et aucun courriel ne partait.
Les réglages sont maintenant posés dans le `.env` du serveur (réservé à root, jamais dans git, jamais dans Jira) : `AUTH_MAIL_TRANSPORT=smtp`, `AUTH_SMTP_HOST`,
`AUTH_SMTP_USER`, `AUTH_SMTP_PASSWORD`, `AUTH_MAIL_FROM` (port 587 et `starttls`), puis `sudo docker compose up -d auth` (seul Auth est relancé, quelques secondes sans connexion).

Preuve : un compte a été créé en production, puis « mot de passe oublié » a été demandé avec l'adresse de ce compte. Auth a créé un code de récupération, n'a journalisé aucune
erreur d'envoi, et le courriel « Votre code de récupération PokeLedger » est arrivé **dans la boîte de réception** (pas dans les indésirables). Le code reçu a ensuite été appliqué (`POST /auth/reset-password`) et Auth a répondu **204** : le mot de passe du compte a été changé. Le parcours complet « mot de passe oublié » est donc prouvé en production (courriel reçu, code accepté, mot de passe changé).

Le compte d'envoi est **temporaire** (une adresse Gmail de l'équipe, mot de passe d'application) : il sera remplacé par un compte Google d'entreprise dédié à PokeLedger.
Pour le remplacer, il suffit de changer ces lignes du `.env` et de relancer Auth, puis de refaire la preuve ci-dessus.
Le fournisseur et ses limites sont décrits dans la décision 7 de `docs/architecture.md` du repo `pokeledger-auth` (A22 dans [09](09-points-ouverts.md)).

## 7. Non vérifié (à ne pas présenter comme fait)

- **Comment le code est arrivé dans `services/`** : ces dossiers ne sont pas des dépôts git, et la méthode de copie (et qui la fait) n'est écrite nulle part. La procédure de la section 3 est donc une proposition.
- **Aucune mise à jour n'a été rejouée** sur le serveur pour écrire ce document.
- **La sauvegarde automatique n'a pas encore tourné toute seule** (section 4). **La restauration n'a pas été essayée sur le serveur**, seulement en local, sur une base de test presque vide (6 tables dans `auth`, les autres schémas vides) ; sur le serveur, seule la validité de l'archive a été contrôlée.
- **Parcours complet sur un téléphone réel** (inscription, scan, inventaire, classeurs, objectifs, export/import, mot de passe oublié) : **non fait**. Un test partiel a été fait le 2 déc. 2026 sur un **émulateur** (voir la section 8).
- **Courriel en production** : prouvé avec une seule adresse (Gmail vers Gmail). Les autres fournisseurs (Outlook, etc.) et la limite d'environ 500 messages par jour ne sont pas vérifiés. Le compte d'envoi est temporaire.
- **Qui a accès** au serveur, au compte Cloudflare et au compte OVH : à consigner par l'équipe, sans mot de passe.

## 8. Test de l'application sur émulateur (2 déc. 2026)

Application Android compilée **dans une copie** du dépôt frontend (le dépôt n'a pas été modifié) : version debug, adresses `https://auth.pokeledger.trade/` et
`https://api.pokeledger.trade/` passées en paramètres de compilation, tous les simulateurs (`pokeledger.mock.*`) désactivés. Lancée sur un émulateur Pixel 9 Pro (Android 37), le Mac étant
sur le partage de connexion d'un téléphone (pas sur le réseau de l'école, qui falsifie le DNS et le certificat).

| Étape | Résultat |
|---|---|
| Écran de connexion | S'affiche, l'application joint la production |
| « Forgot your password ? » avec une adresse sans compte | Passe à l'étape 2 avec le message neutre « If an account matches this email, a code has been sent to it… » ; **l'application ne dit pas que le compte n'existe pas** |
| Connexion avec un compte de production (identifiants saisis par l'équipe) | **Réussie** : écran Collection |
| Collection | « Your inventory is empty » (compte neuf) : Core répond |
| Catalogue | Liste d'extensions réelles (Delta Reign, 30th Celebration, Pitch Black…) : le catalogue de la base est servi |
| Goals | « No goals » (compte neuf) : Core répond |

**Non testé** : inscription depuis l'application, scan (caméra), ajout d'une carte, classeurs, export et import, écran Social, et tout test sur un **téléphone réel**. Un émulateur ne remplace pas un téléphone (caméra, réseau mobile).
