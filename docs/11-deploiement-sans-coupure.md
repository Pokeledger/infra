# 11 — Déploiement sans coupure (core-api et auth)

Document **vivant**. Installé sur le serveur OVH le 3 déc. 2026 (pipeline infra n° 102, bouton « deployer »).

## Comment ça marche

1. `core-api` et `auth` ont deux places : **bleu** (`core-api`, `auth`) et **vert** (`core-api-vert`, `auth-vert`). Une seule est en service.
2. La nouvelle version est construite et démarrée dans la place libre. Si elle n'est pas en santé, tout s'arrête et personne ne la voit.
3. Caddy lui envoie 5, 25, 50 puis 100 % des demandes, 5 minutes par palier. Les règles de Caddy ne changent pas : le script crée des
   fichiers vides (« drapeaux ») que Caddy lit à chaque demande. Une personne connectée garde la même version pour un palier donné
   (la première lettre de son jeton choisit le drapeau) ; sans jeton, c'est un tirage à chaque demande.
4. Toutes les 15 s, le script envoie 200 demandes d'essai et lit le journal de Caddy. **Plus de 1 demande ratée sur 100** depuis le
   contrôle précédent : tout le monde revient directement sur l'ancienne, la nouvelle est éteinte. Est « ratée » une réponse 500 ou plus,
   ou une demande que l'autre place a dû reprendre.
5. À 100 % sans problème, l'ancienne est éteinte.

Secours : si la place choisie ne répond plus du tout, Caddy envoie la demande à l'autre.

Le portail admin passe par Caddy (`caddy:8001` pour Core, `caddy:8002` pour Auth). `catalog-sync` n'a pas de paliers : il est remplacé directement.

## Déployer

Dans Bitbucket, dépôt infra : **Pipelines → Run pipeline**, branche `main`, pipeline **custom: deployer**.

La pipeline tourne sur le serveur (exécuteur `ovh-deploiement`) et lance `deploy/ovh/livrer.sh` :

1. Récupère `main` de `catalog-sync`, `core-api` et `auth`. Chaque `main` doit porter une étiquette `vX.Y.Z`, sinon rien ne change.
2. Compare avec `DEPLOYED_VERSIONS` : un service déjà à jour est laissé tranquille.
3. Sauvegarde la base. Si la sauvegarde échoue, rien n'est déployé.
4. Pose les fichiers d'infra (anciens gardés dans `/opt/pokeledger/avant/<date>/`), vérifie les réglages, met Caddy et le portail à jour.
5. Déploie dans l'ordre `catalog-sync`, `core-api`, `auth` avec `deployer.sh`. Au premier échec : l'ancien code est remis, la suite est annulée.

Environ 20 minutes par service avec paliers.

La **toute première fois**, Caddy est recréé : les trois sites coupent quelques secondes, cette seule fois.

À la main (dépannage seulement), depuis `/opt/pokeledger`, avec le code déjà en place :

```bash
sudo ./deployer.sh core-api vX.Y.Z
```

Réglages possibles : `PALIERS`, `OBSERVATION` (s), `INTERVALLE` (s), `SEUIL` (%), `ESSAIS`.

## Lancement automatique

Une nouvelle étiquette `v…` dans `core-api`, `auth`, `catalog-sync` ou infra lance une petite pipeline (« la sonnette »,
`scripts/sonner-deploiement.mjs`, même fichier dans les quatre dépôts). Elle demande à Bitbucket de lancer dans infra la pipeline
**custom: automatique** sur `main`. Rien ne tourne quand il n'y a pas de nouvelle étiquette.

| Situation | Ce que fait le lancement automatique |
|---|---|
| Rien de nouveau | rien : ni sauvegarde ni redémarrage |
| Un `main` pas encore étiqueté | s'arrête sans rien toucher ; l'étiquette suivante relancera |
| Une version qui a déjà échoué (fichier `/opt/pokeledger/ECHECS`) | ne la retente pas ; publier une nouvelle version, ou lancer le bouton « deployer » |
| Les réglages d'infra de cette version ont déjà échoué | ne déploie rien, même de nouveaux services ; lancer le bouton « deployer » |

Réglages, une seule fois :

1. Dépôt infra → **Repository settings → Access tokens** : une clé avec les droits **Pipelines : Read et Write**.
2. Dans chacun des quatre dépôts → **Repository settings → Repository variables** : `DEPLOIEMENT_TOKEN`, case **Secured** cochée.

La clé **expire** : à sa date, la sonnette échoue (code 401) et il faut en créer une autre. La sonnette tourne sur un exécuteur
`pokeledger.ci` : sans exécuteur en ligne au moment de l'étiquette, rien ne part (relancer la pipeline de l'étiquette, ou le bouton).

Pour l'arrêter : retirer la variable `DEPLOIEMENT_TOKEN` ou supprimer la clé.

## Préparer le serveur (une seule fois)

1. Exécuteur Bitbucket « Linux Shell » du dépôt infra, étiquette `pokeledger.deploy` (fait le 3 déc. 2026, lancé dans `tmux`).
2. Une clé SSH **de lecture** par dépôt, dans le compte qui fait tourner l'exécuteur : `~/.ssh/pokeledger-catalog-sync`,
   `~/.ssh/pokeledger-core-api`, `~/.ssh/pokeledger-auth` (sans phrase de passe). La partie `.pub` se colle dans
   Bitbucket, dépôt concerné → **Repository settings → Access keys** (fait et lecture vérifiée le 3 déc. 2026).

## Entretenir

| Besoin | Commande ou action |
|---|---|
| Quelle place est en service | `sudo docker compose exec caddy cat /drapeaux/core/actif` (ou `auth`) |
| Journaux d'une application | `sudo docker compose logs <core-api ou core-api-vert>` : prendre la place en service |
| Comprendre un refus | la ligne « palier refusé » et les 30 lignes de journal affichées dessous |
| Revenir en arrière après la fin | publier une nouvelle version sur `main` qui annule le changement, puis relancer la pipeline |
| « un autre déploiement est en cours » alors qu'il n'y en a pas | `sudo docker compose exec caddy rmdir /drapeaux/verrou` |
| Changer une règle de Caddy | modifier `caddy/Caddyfile`, `caddy validate`, puis `caddy reload` (quelques demandes peuvent se perdre) |

Ne pas lancer `docker compose up -d` sans nommer de service : cela redémarrerait aussi la place éteinte (sans trafic, mais inutile).

## Résultats des essais (3 déc. 2026, Mac, 20 s par palier)

Des faux utilisateurs, dont un compte connecté, envoyaient des demandes pendant tout le déploiement.

| Essai | Résultat | Demandes des utilisateurs |
|---|---|---|
| core-api v0.3.2 vers v0.3.3 | en service | 38 973, toutes en 200 |
| auth v0.3.0 vers v0.3.1 | en service | 33 286, toutes en 200 ; la session ouverte avant fonctionne après |
| nouvelle version tuée à 25 % | retour en arrière | 9 238, toutes en 200 |

Répétition complète de `livrer.sh` le 3 déc. 2026 sur une copie du serveur (Mac, 30 s par palier), de la vraie configuration actuelle vers les versions de `main` :

| Essai | Résultat | Demandes core et auth |
|---|---|---|
| première installation | 3 services en service | environ 35 ratées sur 15 500 par entrée, pendant la recréation de Caddy |
| déploiement suivant, en automatique | en service, bascule vert vers bleu | environ 48 000, 0 ratée |
| automatique sans nouveauté | rien n'est touché | 0 ratée |
| version d'auth cassée exprès | jamais servie, ancien code remis, pas retentée au tour suivant | 0 ratée |

Sur le serveur (3 déc. 2026, première installation, 5 min par palier) : 3 services mis en ligne, environ 21 000 demandes d'essai,
4 ratées, toutes pendant la recréation de Caddy.

## Limites connues

- **Base partagée** : les deux versions utilisent la même base, déjà migrée. Une migration doit seulement ajouter.
- **Auth en double pendant un déploiement** : ses limites de tentatives sont en mémoire, donc jusqu'au double d'essais ; deux demandes
  « mot de passe oublié » simultanées pourraient envoyer deux codes (déduit du code, non testé) ; un courriel en attente dans l'ancienne
  peut être perdu à son extinction.
- La purge des comptes supprimés de core-api tourne dans les deux versions.
- Les demandes d'essai ne visitent qu'une adresse (`/sets` pour Core, `/health/ready` pour Auth) ; une panne ailleurs n'est vue que par les vraies demandes.
- Une demande qui modifie des données, en cours au moment d'une panne, peut échouer.
- La clé de la sonnette permet de lancer des pipelines d'infra : toute personne qui peut écrire dans un des quatre dépôts peut la lire.
- `livrer.sh` est aussi essayé avec de faux dépôts (`node --test scripts/livrer.test.mjs scripts/surveiller.test.mjs`).
- L'exécuteur ne redémarre pas seul après un redémarrage du serveur.
- Toute personne qui peut écrire dans le dépôt infra peut faire exécuter des commandes sur le serveur par cet exécuteur.
- Le portail admin n'est pas redéployé par cette pipeline.
