# 08 — Glossaire

| Terme | Définition | Ne pas confondre avec |
|---|---|---|
| **Carte** | Impression précise d'une carte (extension + numéro + variante). Fournisseur ou locale. | L'espèce Pokémon |
| **Identifiant fournisseur** | ID stable d'une carte chez l'API catalogue (Cardex). | Numéro de collection, numéro Pokédex |
| **Numéro de collection** | Numéro **imprimé** sur la carte dans son extension (ex. `133/198`). | Numéro Pokédex |
| **Numéro national du Pokédex** | Numéro de l'**espèce** (Évoli = 133). Premier filtre de recherche des Pokémon. N'identifie **ni une carte ni une impression**. | Numéro de collection |
| **Extension / set** | Série de cartes publiée ensemble. | Classeur |
| **Set de base** | Cartes numérotées de l'extension **hors** secrètes. Base du % de complétion. | Extension complète |
| **Carte secrète (Secret Rare)** | Carte au-delà du set de base ; suivie **séparément**, exclue du % de base. | Rare normale |
| **Variante** | Version d'une carte (shiny, impression différente…) ; a son identité propre. | Finition |
| **Finition** | Traitement de surface : `normal`, `holo`, `reverse`. Choisie par l'utilisateur, uniquement si la variante l'existe. | Variante, état physique |
| **État physique** | Neuve/usée. **Non géré.** | Finition |
| **Possession** | (utilisateur, carte, finition, quantité ≥ 1). Unique par triplet. | Exemplaire, carte recherchée |
| **Exemplaire** | Une unité physique ; total = somme des quantités. | Carte distincte |
| **Carte distincte** | Une carte comptée une fois, quelle que soit la quantité. | Exemplaire |
| **Double** | Exemplaire supplémentaire : `max(quantité − 1, 0)` **par carte et finition**. | « Plus d'une carte toutes finitions confondues » |
| **Carte locale** | Carte hors API créée par l'utilisateur, privée, jamais dans un set officiel. | Carte fournisseur |
| **Classeur (binder)** | Regroupement **virtuel** de possessions avec ordre manuel. Ne modifie pas le stock. | Extension |
| **Inventaire** | Classeur **par défaut, virtuel** : toutes les possessions (`items`) d'un compte, sans ligne dans `binders`. Seul endroit où vit la **quantité**, une ligne par carte **et par finition**. | Classeur créé par l'utilisateur |
| **Wishlist / objectif (goal)** | Liste de cartes recherchées (quantité cible + priorité). **Même structure.** N'est pas du stock. | Possession |
| **Carte recherchée (goal target)** | Ligne d'un objectif : carte, cible ≥ 1, priorité. | Possession |
| **Priorité** | `high` / `medium` / `low` (Haute/Moyenne/Basse) pour une carte recherchée. | Priorité Jira |
| **Acquis / manquant** | `min(possédé, cible)` / `max(cible − possédé, 0)`. | – |
| **Découverte (d'une extension)** | Une extension devient visible dans la collection d'un compte après qu'une de ses cartes a été reconnue. | – |
| **Événement d'historique** | Acquisition, retrait, correction ou **Import** (un par lot). | Ligne de log technique |
| **Lot d'import** | Un fichier confirmé ; idempotent ; un seul événement. | – |
| **Aperçu (preview)** | Simulation d'import **sans écriture**. | Apply |
| **Fusion (merge)** | `final = existant + importé`. Jamais d'écrasement. | Remplacement |
| **Profil** | Identité publique d'un compte dans Core (même identifiant que le compte Auth) : pseudo, nom affiché, avatar, visibilité, message de contact. | Compte Auth, courriel |
| **Visibilité** | `public` (vu de tout compte connecté) ou `private` (vu des amis seulement), privé par défaut. Ne concerne ni l'inventaire ni les quantités. | Consentement à consulter une collection (RM-SEC-05, non livré) |
| **Ami** | Relation entre deux comptes créée par une demande d'ami acceptée. | – |
| **Offre d'échange** | Déclaration, par le propriétaire, qu'une quantité d'une de ses possessions est disponible. Ne modifie pas le stock. | Possession |
| **Proposition d'échange** | Demande d'un autre compte sur une offre, avec ou sans cartes en retour ; en attente, acceptée, refusée ou annulée. Ne modifie aucun stock. | Offre |
| **Contact d'échange** | Messages de contact des deux participants, visibles seulement une fois la proposition acceptée. | Courriel |
| **Auth / Core / catalog-sync** | Service de comptes / API métier (inclut import/export) / worker de synchronisation du catalogue. | – |
| **Vérification (verify)** | Demande de Core à catalog-sync (job `verify`), qui interroge Cardex, quand une carte/un set est absent de la base locale ; verdict `found` / `absent` / `unavailable`. | Synchronisation |
| **Synchronisation (sync)** | Tirage en lots du catalogue Cardex par catalog-sync ; mode `full` ou `incremental`. | Vérification |
| **Session** | Ligne de `auth.sessions` (hash du token, `user_id`, `username`, `role`, expiration). Core la lit pour authentifier. | JWT (non utilisé) |
| **Profil compose** | `auth`, `workers` : groupes de services optionnels. | – |
| **Cardex / TCGdex** | Fournisseurs de catalogue (retenu / alternative). | – |
| **Eeveelutions** | Les 9 thèmes visuels facultatifs (Évoli + 8 évolutions). | – |
| **RU / EF / EN / FA / RM** | Récit utilisateur / exigence fonctionnelle / non fonctionnelle / fonctionnalité facultative / règle métier. | – |
