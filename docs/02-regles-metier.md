# 02 — Règles métier (source de vérité)

Chaque règle a un **ID stable** (`RM-<DOMAINE>-<n>`) à citer dans le code, les
tests, les PR et Jira. Chaque règle est **testable**.

Légende de statut : ✅ confirmée (client ou équipe) · 🟡 décision d'équipe, à
documenter/tester · ❓ **ouverte** (voir [09](09-points-ouverts.md)) — ne pas
trancher en silence.

Origine : Q# = réponse client ([05](05-decisions-client.md)) ; EF/EN = exigences ([01](01-produit.md)).

---

## RM-ACC — Comptes et sessions (EF01, Q27, Q28, Q31)

| ID | Règle | Statut |
|---|---|---|
| RM-ACC-01 | L'inscription exige **courriel + username + mot de passe**. Aucune autre donnée personnelle n'est obligatoire. | ✅ Q31 |
| RM-ACC-02 | Courriel **et** username sont **uniques**. Les règles de normalisation (casse, espaces) sont documentées et testées. | 🟡 règle exacte à écrire |
| RM-ACC-03 | **Pas de vérification de courriel** à l'inscription. | ✅ Q27 |
| RM-ACC-04 | Le mot de passe est **haché** ; il n'apparaît **jamais** dans une réponse, un log ou une preuve de test. | ✅ |
| RM-ACC-05 | Une inscription refusée (champ invalide, identifiant déjà pris) ne crée **rien** (pas de création partielle). | ✅ |
| RM-ACC-06 | Une connexion échouée renvoie une erreur **identique** que le compte existe ou non. | ✅ |
| RM-ACC-07 | Connexion par courriel, par username, ou les deux : **à documenter**. | ❓ |
| RM-ACC-08 | **Mot de passe oublié : retenu.** Demande sans authentification, réponse **neutre** (ne révèle pas l'existence du compte). | ✅ Q27 |
| RM-ACC-09 | Le secret de récupération est **à durée limitée, à usage unique**, jamais journalisé ; demandes et tentatives **limitées** (rate limit). Canal d'envoi : courriel par SMTP, Gmail, adresse temporaire, à remplacer par un compte Google d'entreprise dédié (à créer ; A22, tranché dans P2A26E1-217, envoi réel vérifié) ; durée = choix d'équipe à documenter. | 🟡 |
| RM-ACC-10 | Après réinitialisation : l'ancien mot de passe ne marche plus ; sort des sessions existantes **documenté et testé** ; la collection est inchangée. | 🟡 |
| RM-ACC-11 | Suppression de compte **immédiate et irréversible**, confirmée par le mot de passe actuel (`DELETE /auth/account`). Supprime le compte, **toutes** ses sessions et toutes ses données (profil, possessions et photos, classeurs, imports, objectifs, historique, amitiés et demandes, offres et propositions d'échange, y compris acceptées chez l'autre participant, cartes locales). Courriel et username redeviennent libres. | 🟡 proposition P2A26E1-199, à confirmer par la PO |
| RM-ACC-12 | Un compte retrouve **la même collection** depuis plusieurs téléphones (lecture/rafraîchissement/reconnexion). **Pas de push temps réel.** | ✅ Q28 |
| RM-ACC-13 | Mutations de quantité concurrentes : **aucun ajout perdu** (incréments atomiques). Politique de conflit pour les autres modifications : **documentée et testée** ; ne pas présenter un « dernier écrit gagne » silencieux comme règle client. | ❓ politique |
| RM-ACC-14 | Toute route privée exige une session valide ; un utilisateur ne lit ni ne modifie **jamais** les données d'un autre (vérifié côté serveur). | ✅ |
| RM-ACC-15 | Un compte a un **rôle** (`user` par défaut, `admin`) porté par sa session (`auth.sessions.role`). Les routes `/admin/*` (ex. synchronisation du catalogue) exigent `admin`. Un admin est promu **manuellement** (SQL), jamais par l'API publique. | ✅ 2026-10-31 |

## RM-CAT — Catalogue (EF02, EF03, Q1, Q8, Q10–Q12)

| ID | Règle | Statut |
|---|---|---|
| RM-CAT-01 | Le catalogue contient les cartes **Pokémon, Dresseur, Énergie et promos**, **en anglais**, via une API externe, et accepte de nouvelles extensions. | ✅ |
| RM-CAT-02 | Fournisseur : **Cardex** (décision 2026-10-31, prototype fait : [03 §8](03-architecture.md)). **Seul catalog-sync communique avec Cardex ; Core ne lui fait jamais de requête.** TCGdex = repli. | ✅ |
| RM-CAT-03 | Une carte conserve **distinctement** : identifiant fournisseur, numéro de collection, numéro national du Pokédex (si dispo), extension, variante. **Aucun n'est substitué à un autre.** | ✅ |
| RM-CAT-04 | Une donnée absente chez le fournisseur est **signalée** ; on **n'invente ni ne déduit** (ex. lignée d'évolution des Dresseurs/Énergies). | ✅ |
| RM-CAT-05 | Les **cartes secrètes** (Secret Rare) sont identifiables **séparément** du set de base. Cardex n'expose **aucun drapeau** : classification **par rareté** (liste fixe dans catalog-sync : `Rare Secret`, `Rare Rainbow`, `Illustration Rare`, `Special Illustration Rare`, `Ultra Rare`, `Hyper Rare`, `Rare Shining`, établie sur les données de Cardex le 2026-11-09 ; complétable par `CARDEX_EXTRA_SECRET_RARITIES`, qui ajoute sans remplacer), jamais inventée. | ✅ Q8 |
| RM-CAT-06 | Les **variantes shiny** ont des identifiants différents et sont des cartes distinctes. | ✅ Q2 |
| RM-CAT-07 | Une **panne réseau/fournisseur** est distinguée d'une **carte/extension non prise en charge** (réponses documentées, distinctes). | ✅ |
| RM-CAT-08 | Une extension n'apparaît dans la **vue des extensions de la collection** qu'après **découverte** (carte reconnue par scan). État de découverte **propre au compte**. | ✅ Q10 |
| RM-CAT-09 | Un set/carte non supporté par l'API est **signalé clairement** à l'utilisateur. | ✅ Q10 |
| RM-CAT-10 | Portée de la découverte sur le catalogue **global** et délai de publication d'un nouveau set : à confirmer. | ❓ |
| RM-CAT-11 | **Aucun mode hors ligne.** Perte de connexion = état explicite + reprise possible. | ✅ Q12 |
| RM-CAT-12 | **Carte locale (hors API)** : créée par l'utilisateur, **appartient à son compte**, a son propre identifiant, **sans** identifiant Cardex, **jamais** dans un set officiel, **n'affecte jamais** la complétion d'un set officiel. Regroupement « non répertorié » = proposition d'implémentation, pas un set officiel. | ✅ Q11 |
| RM-CAT-13 | Les listes du catalogue sont **paginées** (`{ items, page, pageSize, total }`) ; carte inconnue → `404 CARD_NOT_FOUND`. | ✅ |
| RM-CAT-14 | **Vérification explicite** : si une carte/un set est introuvable en base locale, Core demande à **catalog-sync** (job `verify` via Redis, **jamais Cardex directement**) de vérifier sur Cardex avant de conclure ; sans réponse à temps ⇒ `unavailable`. Route `POST /catalog/verify` → verdict `found` \| `absent` \| `unavailable`. Une carte n'est « non répertoriée » que sur verdict **`absent`** (réponse explicite de Cardex) ; panne/délai/quota ⇒ `unavailable` (jamais « non répertoriée »). Créer une carte locale exige un verdict `absent` récent. Les absences confirmées sont mémorisées ≈ 24 h. | ✅ 2026-10-31 |
| RM-CAT-15 | **Synchronisation** : mode `full` (1re fois / à la demande) puis `incremental` (sets nouveaux ou dont le nombre de cartes change). Upsert par identifiant Cardex ; **aucune carte n'est supprimée** (marquée « retirée » si disparue) ; une extension en erreur n'arrête pas les autres ; chaque exécution est tracée (`catalog.sync_runs`). Déclenchée par cron et manuellement par un **admin** via Core. | ✅ 2026-10-31 |

## RM-SCN — Recherche, scan et correspondance (EF03, EF04, Q2, Q4, Q5, Q13)

| ID | Règle | Statut |
|---|---|---|
| RM-SCN-01 | Le scan traite **une seule carte anglaise à la fois**. | ✅ |
| RM-SCN-02 | Pour un **Pokémon**, le **numéro national du Pokédex est le filtre prioritaire** quand il est disponible, valide et fiable. Nom anglais, numéro de collection et extension servent de **repli et de désambiguïsation**. | ✅ Q2 |
| RM-SCN-03 | Le numéro Pokédex identifie une **espèce**, pas une carte ni une impression. **Jamais** de fusion de cartes (même espèce, shiny, impressions) sur ce seul numéro : renvoyer des **candidats à identité exacte distincte**. | ✅ |
| RM-SCN-04 | Si doublon/ambiguïté : la carte **la plus probable en premier**. | ✅ Q2 |
| RM-SCN-05 | Premiers résultats en **< 5 s** (protocole documenté ; mesurer **séparément** : OCR, requête serveur, affichage de bout en bout). | ✅ Q4 |
| RM-SCN-06 | **≤ 10 candidats** au premier affichage + accès « Plus… » aux suivants ; **aucun plafond total**. (« 10 » ≠ 10 secondes.) | ✅ Q4 |
| RM-SCN-07 | **Aucun match** : préremplir la **recherche manuelle** avec le nom anglais reconnu (s'il existe) ; critères modifiables. | ✅ Q4 |
| RM-SCN-08 | **La recherche/le scan ne crée jamais de possession.** L'ajout = choix explicite carte + finition + quantité, puis confirmation. | ✅ |
| RM-SCN-09 | La **recherche manuelle** est toujours disponible (permission caméra refusée, OCR raté, carte non anglaise). | ✅ |
| RM-SCN-10 | Carte **non anglaise** : hors périmètre obligatoire → proposer reprise ou recherche manuelle. | ✅ Q13 |
| RM-SCN-11 | Scan des **Énergies** par nom puis choix manuel de l'extension : **non prioritaire** ; recherche/ajout manuels restent disponibles. | ✅ Q5 |
| RM-SCN-12 | L'extraction OCR n'est **pas garantie** : un **prototype** (S25 Ultra) documente ce qui est réellement lisible (le numéro Pokédex est-il imprimé/lisible ?), l'éclairage et le repli. | 🟡 à faire |
| RM-SCN-13 | Recherche par nom ou numéro ; filtres extension + catégorie, **combinables** ; **paramètres invalides rejetés** ; recherche vide → liste vide ; changement de critères → pagination réinitialisée. | ✅ |
| RM-SCN-14 | Les contrats API **distinguent** filtre « numéro Pokédex », « numéro de collection » et « identifiant fournisseur ». | ✅ |

## RM-INV — Inventaire (EF05, Q3, Q6, Q7, Q14, Q15, Q17, Q29)

| ID | Règle | Statut |
|---|---|---|
| RM-INV-01 | Une **possession** = (utilisateur, carte, finition, quantité). **Unique par (utilisateur, carte, finition).** | ✅ |
| RM-INV-02 | Quantité = **entier ≥ 1** ; les valeurs non entières, nulles ou négatives sont refusées. | ✅ |
| RM-INV-03 | Finitions : **`normal`, `holo`, `reverse`**, et **seulement celles qui existent** pour la variante de la carte. Aucun autre type. Cardex ne renseigne pas de façon fiable les finitions (`hasHolo/hasNormal/hasReverse` nuls) : on les **déduit des clés de prix** (`tcgplayerPricingDetail`) quand elles existent, sinon les 3 sont proposées. | ✅ Q14 · 🟡 déduction |
| RM-INV-04 | **Pas d'état physique** (neuve/usée) ; **langue = anglais** (non demandée). | ✅ Q6 |
| RM-INV-05 | La finition se choisit **manuellement** à l'ajout et reste **modifiable après**. | ✅ Q3 |
| RM-INV-06 | Ajouts successifs de la même carte+finition : **cumul atomique**. | ✅ |
| RM-INV-07 | **Double** = `max(quantité − 1, 0)` **par couple carte–finition**, sans regroupement entre finitions. Total de doubles = somme. Ex. : 1 normale + 1 holo ⇒ **0** ; 2 holo ⇒ **1**. | ✅ Q7 |
| RM-INV-08 | Changer la finition vers une entrée **déjà existante** : **fusion**, aucune quantité perdue. Avec une quantité saisie (total souhaité de la source), elle **remplace** celle de la source avant la fusion, puis les quantités s'additionnent (2 holo + 4 reverse, saisie 3 → 7 reverse) ; sans quantité, la source garde toute sa quantité. Le total ne dépasse pas 2 147 483 647 (`409`). | 🟡 proposée par le frontend, implémentée (PR 25 de Core), à valider ([09 A24](09-points-ouverts.md)) |
| RM-INV-09 | **Retrait complet** d'une possession : supprime ses **associations aux classeurs** ; la carte du catalogue est conservée ; **wishlist/objectifs inchangés**. | ✅ Q17 |
| RM-INV-10 | **Réduction partielle** : associations valides conservées ; inventaire, progression et historique mis à jour. | ✅ |
| RM-INV-11 | Ajout d'une **carte locale** : voir `RM-CAT-12`. Champs minimaux documentés ; quantités privées au compte. | ✅ |
| RM-INV-12 | L'inventaire est **paginé** ; tris : **nom (défaut), extension, rareté (les plus rares d'abord), quantité totale de la carte (croissante ou décroissante)**, les possessions d'une carte restant ensemble ; filtres : **nom (contient), numéro de collection, numéro Pokédex, extension, rareté, finition, carte, quantité exacte ou minimale d'une possession** (+ type/secret selon données dispo). Le catalogue partage les critères de carte. | ✅ Q15 (classement des raretés : [09 A25](09-points-ouverts.md)) |
| RM-INV-13 | **Aucun plafond arbitraire** (10 000 = volume de **test**, pas une limite codée). Seule limite : un entier 32 bits, 2 147 483 647 par possession (`409 QUANTITY_OVERFLOW`, jamais un `500`). | ✅ Q29 |
| RM-INV-14 | Une opération refusée (invalide, absente, d'un autre compte) n'a **aucun effet**. | ✅ |
| RM-INV-15 | Les **états vide / chargement / erreur** sont distincts côté API et UI. | ✅ |

## RM-BND — Classeurs virtuels (EF06, Q9, Q16–Q18)

| ID | Règle | Statut |
|---|---|---|
| RM-BND-01 | Un classeur a un **propriétaire** et un **nom validé** ; création, renommage, suppression via API ; opérations sur le classeur d'autrui refusées. | ✅ |
| RM-BND-02 | **Supprimer un classeur** retire ses associations, **jamais** les possessions. | ✅ |
| RM-BND-03 | Association **N-N** classeur ↔ **possession du même utilisateur**. Une possession peut être dans plusieurs classeurs **sans** dupliquer ni modifier la quantité. | ✅ |
| RM-BND-04 | Associer deux fois = **pas de doublon** ; absent ou d'un autre compte = refusé sans effet. | ✅ |
| RM-BND-05 | **Ordre manuel** persisté (position dans l'association) ; **tris temporaires** (par numéro, par lignée) **non destructifs** ; retour à l'ordre personnel, y compris après rechargement. | ✅ Q18 |
| RM-BND-06 | Tris automatiques par **numérotation** ou **lignée d'évolution** ; **repli déterministe** si la donnée de lignée manque ; couverture indiquée à l'utilisateur. | ✅ Q9 |
| RM-BND-07 | Une carte **non possédée** n'entre **pas** dans un classeur de stock (quantité 0 interdite) : elle se suit dans la **wishlist**. | ✅ Q16 |
| RM-BND-08 | Créer/renommer/supprimer/trier un classeur ne modifie **jamais** les quantités possédées. | ✅ |
| RM-BND-09 | **L'inventaire est le classeur par défaut, virtuel.** « Mon inventaire » existe toujours pour tout compte, n'a **aucune ligne** dans `binders`, ne peut être ni renommé ni supprimé, et liste **toutes** les possessions (`items`). Les classeurs créés par l'utilisateur ont leur propre table (`binders`, `binder_cards`). | ✅ 2026-11-08 |
| RM-BND-10 | **La quantité n'existe qu'à un seul endroit : `items`, une ligne par carte ET par finition** (ex. 3 normal + 2 holo = 2 lignes ; une quantité ne mélange jamais deux finitions). `binder_cards` ne porte **aucune quantité** (seulement le lien vers la possession et la `position`). Pas d'état physique ni de quantité par classeur : une possession dans deux classeurs garde une seule quantité (scénario S4). | ✅ 2026-11-08 |

## RM-GOL — Objectifs et wishlist (EF07, Q8, Q16, Q19–Q21)

| ID | Règle | Statut |
|---|---|---|
| RM-GOL-01 | **Wishlist et objectifs = même structure et logique.** Ne pas créer deux stocks concurrents. | ✅ Q19 |
| RM-GOL-02 | Un objectif porte sur **une extension** ou une **sélection personnelle** ; l'utilisateur ne saisit pas toute l'extension carte par carte. | ✅ |
| RM-GOL-03 | Chaque carte recherchée a une **quantité cible entière ≥ 1** et une **priorité `high`/`medium`/`low`** (Haute/Moyenne/Basse). Ces priorités ≠ priorités Jira. | ✅ Q20 |
| RM-GOL-04 | Une carte **non possédée** peut être recherchée **sans créer de possession** ni de stock fictif. | ✅ Q16 |
| RM-GOL-05 | Une carte peut figurer dans **plusieurs objectifs** ; chacun calcule sa progression **indépendamment** ; **aucune réservation** ni multiplication de stock. | ✅ Q21 |
| RM-GOL-06 | Par carte : `acquis = min(possédé, cible)` ; `manquant = max(cible − possédé, 0)`. Progression totale ∈ [0 %, 100 %]. | ✅ |
| RM-GOL-07 | Un **objectif vide** (0 carte) est **valide** (`targets: []`) : sa progression vaut zéro et l'écran l'affiche explicitement, **sans pourcentage**. | ✅ 2026-11-17 |
| RM-GOL-08 | Une même carte ne figure **qu'une fois** dans un objectif. Un doublon est **refusé** (`400 DUPLICATE_CARD`), jamais fusionné ni additionné : **pas de double comptage**. Pour viser plus d'exemplaires, on augmente la quantité cible. La base de données impose l'unicité (objectif + carte). | ✅ 2026-11-17 |
| RM-GOL-09 | Les **secrètes** sont **séparées** du set de base dans les objectifs d'extension et **n'entrent pas** dans son %. Un objectif peut toutefois les rechercher explicitement. | ✅ Q8 |
| RM-GOL-10 | Les **cartes locales** n'augmentent pas la complétion d'une extension officielle : dans un objectif d'extension, une carte locale reste listée mais n'est **pas comptée** dans la progression. | ✅ |
| RM-GOL-11 | Complétion d'un set : exige-t-elle **toutes les finitions** ou **une** finition par carte ? **Règle provisoire appliquée** (Core et frontend) : les exemplaires de **toutes les finitions s'additionnent** (décision de la PO relayée par le contrat du frontend du 2026-11-13). | ❓ provisoire, à confirmer avec le client |
| RM-GOL-12 | Toute modification d'inventaire (ajout, retrait, changement de finition) **recalcule** la progression à la lecture suivante. | ✅ |

## RM-HIS — Historique (EF08, Q22, Q23, Q25)

| ID | Règle | Statut |
|---|---|---|
| RM-HIS-01 | Hors import, chaque **acquisition, retrait, correction validé** produit **un événement daté** (carte + variation de quantité). | ✅ |
| RM-HIS-02 | Un **import confirmé** produit **un seul** événement `Import` (même pour 200 cartes) avec date et **bilan**. Détail technique éventuellement lié au lot, **non visible** par ligne. | ✅ Q22 |
| RM-HIS-03 | Une opération **refusée** ne produit **aucun** événement ; mutation et événement sont **cohérents** (même transaction). | ✅ |
| RM-HIS-04 | Un import **rejoué/périmé** ne duplique ni stock ni événement. | ✅ |
| RM-HIS-05 | Consultation **paginée**, ordre chronologique **déterministe** (pas de répétition entre pages) ; historique vide géré. | ✅ |
| RM-HIS-06 | **Aucune restauration** de la collection à une date antérieure. | ✅ |
| RM-HIS-07 | Le graphique temporel (optionnel) se calcule **à partir de l'historique** ; **jamais** de courbe fictive tirée du seul stock actuel. | ✅ Q23 |

## RM-STA — Statistiques (EF09, Q7, Q8, Q23, Q29)

| ID | Règle | Statut |
|---|---|---|
| RM-STA-01 | Fournir : **exemplaires totaux**, **cartes distinctes**, **doubles par finition**, **répartition par rareté**, **progression par extension**, **cartes manquantes**. | ✅ |
| RM-STA-02 | « Exemplaires » (somme des quantités) ≠ « cartes distinctes » (nombre de cartes) ≠ « références » (carte+finition) : libellés distincts partout. | ✅ |
| RM-STA-03 | La progression par extension utilise les **cartes distinctes** (pas de double compte) ; **base** et **secrètes** séparées ; **cartes locales exclues** des sets officiels. | ✅ |
| RM-STA-04 | Collection vide ⇒ zéros cohérents, **pas de division par zéro**, aucune donnée d'autrui. | ✅ |
| RM-STA-05 | Agrégats calculés **côté serveur** (pas en chargeant tout l'inventaire sur le client) ; vérifiés à 10 000 cartes / 100–200 comptes. | ✅ |

## RM-PRI — Prix et valeur de la collection (FA03, proposition, voir A28)

| ID | Règle | Statut |
|---|---|---|
| RM-PRI-01 | Le prix d'une possession est le prix `market` TCGplayer **de sa finition** : `normal` = `normal` (sinon `unlimited`), `holo` = `holofoil` (sinon `unlimitedHolofoil`), `reverse` = `reverseHolofoil`. Les autres variantes TCGplayer, dont la 1re édition, sont ignorées. `unlimited` : accord de l'équipe du 2026-12-03 pour les prix Cardex. Une variante absente = prix manquant. | 🟡 À valider (A28) |
| RM-PRI-02 | Un prix manquant n'est **jamais zéro** : la ligne est signalée (`missingReason`) et exclue du total. Sans aucun prix, le total est `null`. Pas de prix, donc `missingReason` : carte personnelle, extension tcgdex, ou carte sans ligne dans `card_prices` (jamais synchronisée avec un prix). | 🟡 À valider (A28) |
| RM-PRI-03 | Le total = somme de `prix × quantité` des lignes avec prix, sans arrondi intermédiaire. Une seule devise par réponse. | 🟡 À valider (A28) |
| RM-PRI-04 | Chaque prix garde sa date (`referencedAt`). Si Cardex ne date pas le prix, on garde la date de lecture et on le signale (`referencedAtIsReadDate`) ; un prix daté remplace toujours un prix sans date, jamais l'inverse (accord de l'équipe du 2026-12-03). L'âge du plus ancien prix est le plus petit `referencedAt` des lignes ; `estimatedAt` est l'heure de la requête. Aucun âge maximal n'est fixé. | 🟡 À valider (A28) |
| RM-PRI-05 | Core lit les prix dans notre base (écrits par catalog-sync) ; il ne contacte jamais Cardex. Une panne de la source ne fait pas échouer la route. | ✅ |

## RM-IMX — Import et export (EF10, Q22, Q24–Q26)

| ID | Règle | Statut |
|---|---|---|
| RM-IMX-01 | **Export** = inventaire **uniquement** : identité de carte, **finition**, **quantité**. **Ni classeurs, ni objectifs, ni secrets.** Export vide = fichier valide. | ✅ Q26 |
| RM-IMX-02 | Format : normalisé, **compatible avec au moins une appli externe de référence** (preuve exigée). CSV UTF-8 = **piste**, pas un standard validé. Encodage, colonnes, identifiants et limites documentés. | ❓ format |
| RM-IMX-03 | Une variante/carte locale **non représentable** dans le format est **signalée** avec sa limite, **sans équivalence inventée**. | ✅ |
| RM-IMX-04 | **Import = ajout/fusion uniquement.** `final = existant + importé` par (carte, finition). Jamais d'écrasement global ; pas d'option « remplacer ». | ✅ Q25 |
| RM-IMX-05 | **Aperçu avant confirmation** : cartes reconnues, quantité existante, ajout prévu, résultat, **lignes non reconnues avec motif**. L'aperçu **ne modifie rien**. | ✅ |
| RM-IMX-06 | **Confirmation atomique et idempotente** par lot : un rejeu/confirmation périmée n'ajoute rien en double ; un fichier invalide n'écrit rien (aucune écriture partielle). | ✅ |
| RM-IMX-07 | Seules les lignes **valides** de l'aperçu sont appliquées ; une ligne ne s'affecte **jamais arbitrairement** à une carte officielle. | ✅ |
| RM-IMX-08 | L'import produit **un seul** événement d'historique (`RM-HIS-02`). | ✅ |
| RM-IMX-09 | Limites de taille de fichier documentées et vérifiées. L'import/export s'exécute en **requêtes synchrones dans Core** (module, pas de worker). | 🟡 |
| RM-IMX-10 | À l'import, les noms de colonnes de CollectHolo sont acceptés comme **alias** (`product_name`→nom, `collector_number`, `set_name`, `quantity`, `printing_variance` : `holofoil`→`holo`, `reverseHolofoil`→`reverse`). Format de référence : « PokeLedger CSV v1 » (`set_name, collector_number, name, finish, quantity, cardex_id`) — à prouver ([09](09-points-ouverts.md) A3). | 🟡 proposé |

## RM-SEC — Confidentialité et social (FA01, FA02)

| ID | Règle | Statut |
|---|---|---|
| RM-SEC-01 | Les données de collection sont **privées par défaut** ; aucune collection **publique** par défaut. | ✅ |
| RM-SEC-02 | Le **propriétaire** est vérifié **côté serveur** sur chaque ressource privée (pas seulement dans l'UI). Test de refus entre deux comptes obligatoire. | ✅ |
| RM-SEC-03 | Aucun secret dans le code, les commits, les logs ; HTTPS ; session protégée sur Android. | ✅ |
| RM-SEC-04 | *(optionnel)* Amis : relations privées au compte ; la **recherche par username** n'expose ni courriel ni donnée privée. Appliqué par RM-SOC-03 et RM-SOC-04. | ✅ |
| RM-SEC-05 | *(optionnel)* Consultation d'une collection d'ami : **lecture seule**, paginée, **consentement explicite**, révocable ; révocation = plus d'accès. Règles exactes à confirmer avant d'ouvrir des données. **Non livré** : Core n'a aucune route de lecture de la collection ni des classeurs d'un autre compte ([09](09-points-ouverts.md) A9). | ❓ |
| RM-SEC-06 | *(optionnel)* Profil : champs autorisés documentés ; courriel et secrets **jamais** publics ; une modification refusée n'écrase rien. Appliqué par RM-SOC-01. | ✅ |

## RM-SOC — Profils, amis et échanges (FA01, FA02 ; décisions de la PO des 13 et 15 novembre 2026)

Marketplace d'échange livré dans Core. Sources : contrats du frontend
([`trades-contract.md`](https://bitbucket.org/cstjean/pokeledger-frontend/src/develop/docs/api/trades-contract.md),
[`social-contract.md`](https://bitbucket.org/cstjean/pokeledger-frontend/src/develop/docs/api/social-contract.md),
[`profile-contract.md`](https://bitbucket.org/cstjean/pokeledger-frontend/src/develop/docs/api/profile-contract.md))
et code de `develop` de `pokeledger-core-api` (`src/profiles/`, `src/social/`, `src/friends/`, `src/trade-offers/`,
`src/trade-proposals/`). Routes : `routes.md` de Core.

| ID | Règle | Statut |
|---|---|---|
| RM-SOC-01 | **Profil** : un par compte, d'identifiant celui du compte Auth (`user_id`, pas de clé étrangère vers `auth.users`), créé à la première utilisation depuis la session. `username` = pseudo Auth, immuable ; `displayName` modifiable (1 à 20 points de code Unicode) ; `contactMessage` facultatif (500 points de code au plus, limite proposée par le frontend) ; `visibility` `public` ou `private`, **privé par défaut**. Une modification vérifie `expectedRevision` (`409 REVISION_CONFLICT`). Avatar : JPEG carré, 2 048 px et 5 Mio au plus, URL versionnée. | ✅ PO |
| RM-SOC-02 | **Visibilité** : un profil public est vu de tout compte connecté, un profil privé de ses amis seulement, chacun voit toujours le sien. Les offres d'échange suivent la visibilité de leur propriétaire ; retirer un ami fait disparaître aussitôt ses offres privées. Un profil refusé répond `404 PROFILE_NOT_FOUND`. | ✅ PO |
| RM-SOC-03 | **Recherche de comptes** : par sous-chaîne du `username` seulement (sans casse), jamais par nom affiché ni courriel ; le compte connecté n'y figure pas ; un profil privé non ami y apparaît avec son identité minimale (pseudo, nom affiché, avatar) et peut recevoir une demande d'ami, sans que son profil détaillé s'ouvre. | ✅ PO |
| RM-SOC-04 | **Amis** : une demande d'ami est acceptée ou refusée par son destinataire seul ; accepter crée l'amitié (une relation entre deux comptes). Refusés : une demande à soi-même, et une demande quand les deux comptes sont déjà amis ou qu'une demande est déjà en attente dans un sens ou l'autre (`409 FRIEND_REQUEST_ALREADY_EXISTS`). Retirer un ami supprime l'amitié. | ✅ PO |
| RM-SOC-05 | **Offre d'échange** : posée par le propriétaire sur une de ses possessions, quantité de 1 jusqu'au stock (toutes les copies possibles). Une seule offre active par possession ; une carte personnelle (RM-CAT-12) n'est pas publiable. Créer, modifier ou retirer une offre ne modifie **jamais** le stock. Seul le propriétaire écrit ; les autres comptes ne voient que l'offre expurgée (carte, finition, quantité offerte, propriétaire : jamais la possession, le stock total, les doubles ni la photo). Une offre dont le stock est tombé sous la quantité offerte devient indisponible : seul son propriétaire la voit, pour la corriger. | ✅ PO |
| RM-SOC-06 | **Proposition d'échange** : faite par un compte sur une offre qu'il voit et qui n'est pas la sienne, pour une quantité au plus égale à l'offre et au stock du propriétaire. Elle peut inclure des cartes proposées en retour : possessions du demandeur, cartes du catalogue, quantité au plus égale au stock, chaque possession une seule fois ; elles sont figées en instantané. Seuls le demandeur et le propriétaire de l'offre la voient (`404` pour tout autre compte). | ✅ PO |
| RM-SOC-07 | **Transitions** : accepter ou refuser = propriétaire, proposition en attente ; annuler = demandeur si en attente, ou l'un ou l'autre une fois acceptée ; **terminer (`complete`, P2A26E1-198) = l'un ou l'autre des deux participants, proposition acceptée seulement, `completed` est final (proposé, à valider par la PO)** ; sinon `409 INVALID_TRANSITION`. Chaque transition vérifie `expectedRevision`. À l'acceptation, l'offre et les possessions des **deux** comptes sont relues (identité, carte, finition, quantité), sinon `409 OFFER_UNAVAILABLE`. **Aucune transition ne modifie un stock** : un échange, terminé compris, ne change jamais les quantités. | ✅ PO (`complete` : ❓ proposé) |
| RM-SOC-08 | **Contact** : le message de contact d'un profil n'est montré qu'aux deux participants d'une proposition **acceptée** (`403 CONTACT_NOT_AVAILABLE` sinon, y compris après annulation) ; il vient des profils de Core, jamais du courriel ni de `auth.users`. | ✅ PO |
| RM-SOC-09 | **Confirmation de l'échange physique (N3.10, P2A26E1-198)** : `POST /trade-proposals/:id/complete`, `accepted` → `completed` par le demandeur ou le propriétaire, **une seule confirmation suffit**, répétition = `409 INVALID_TRANSITION` (ou `REVISION_CONFLICT` si révision périmée), deux confirmations simultanées : une seule réussit. Aucun mouvement de stock ; le contact reste réservé à `accepted`. Contrat : `docs/api-echanges.md` de core-api. **Pas livré** : la lecture des classeurs ou de l'inventaire d'un autre compte. Voir [09](09-points-ouverts.md) A9 et A29. | ❓ proposé |

## RM-NFR — Qualité mesurable

| ID | Règle | Cible |
|---|---|---|
| RM-NFR-01 | Recherche/correspondance | 1ers résultats < 5 s (protocole documenté) |
| RM-NFR-02 | Volume de validation | ~10 000 cartes/compte ; 100–200 comptes ; **simultanéité à préciser** |
| RM-NFR-03 | Pagination/agrégats | Cohérents et isolés entre comptes sur le jeu de référence |
| RM-NFR-04 | Langues | Tous les parcours obligatoires en FR et EN, sans texte tronqué bloquant |
| RM-NFR-05 | Appareils | Galaxy S25 Ultra Android 16 (caméra/OCR) + émulateur Pixel 10 |

---

## Scénarios de référence (à reprendre dans les tests)

| # | Scénario | Résultat attendu |
|---|---|---|
| S1 | 1× Eevee normal + 1× Eevee holo | 0 double (`RM-INV-07`) |
| S2 | 2× Eevee holo | 1 double holo |
| S3 | Ajout de 2 puis de 3 Eevee holo | quantité 5, atomique |
| S4 | Même possession dans binders A et B | quantité reste 5 |
| S5 | Retrait complet de la possession | associations A et B supprimées, wishlist inchangée |
| S6 | Eevee dans objectifs G1 (cible 2) et G2 (cible 4), possédé 3 | G1 acquis 2/manquant 0 ; G2 acquis 3/manquant 1 |
| S7 | Import de 200 lignes (rejeu 2×) | stock ajouté 1 fois, 1 seul événement `Import` |
| S8 | Changer finition normal→holo alors que holo existe | quantités fusionnées, rien de perdu |
| S9 | Compte A lit une ressource du compte B | refus (403/404 documenté), aucun effet |
| S10 | Scan sans correspondance | recherche manuelle préremplie, rien ajouté |
