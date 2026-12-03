# Proposition — sources de prix de repli (P2A26E1-214)

Statut : **proposition, non validée.** Aucune règle de [02](02-regles-metier.md) ni de [03](03-architecture.md) n'est
modifiée par ce document ; rien n'est implémenté (le ticket P2A26E1-213 en cours le fera).
Validation requise par l'équipe, la PO et le client (§4). Version lue : infra `1baf3e9` (`develop`, 2026-12-02).
Règles liées : RM-CAT-02, RM-PRI-01 à 05 ([02](02-regles-metier.md)) ; point ouvert [A28](09-points-ouverts.md) et A31.

**Détail, mesures et preuves** : `docs/choix-api-prix-supplementaires.md` du dépôt `pokeledger-catalog-sync`
(branche `P2A26E1-214-choix-api-prix-supplementaires`, pull request n° 28). Il contient les commandes pour revérifier
chaque chiffre ci-dessous.

## 1. Constat

- Le ticket P2A26E1-212 compte 11 810 des 21 421 cartes (55 %) « sans prix chez Cardex ». Cette définition n'y est pas
  écrite ; la mesure la reproduit avec « sans prix bas dans la liste de l'extension ».
- Or `catalog.card_prices` stocke le prix **`market` de la fiche détaillée**. Mesure du 2026-12-02, 660 fiches Cardex
  lues dans 28 extensions : **19,8 %** des cartes sans prix bas dans la liste (intervalle à 95 % : 16,7 à 23,4 %) et
  **5,8 %** de celles qui en ont un (2,9 à 11,6 %) n'ont aucun prix `market`. Extrapolé au catalogue (hypothèse non
  établie) : environ **13 %** des cartes (de 10 à 18 %), pas 55 %. Le manque se concentre sur les extensions récentes
  (102 des 107 cartes vraiment sans prix de l'échantillon).
- Cause non établie. L'hypothèse du point A30 (cartes « pas encore enrichies ») est testée et écartée : 80 fiches relues,
  toutes avec `enrichedAt` renseigné et `enrichmentSource` = `pokemontcgio`.

## 2. Proposition

Ordre de repli, appelé **par catalog-sync seul** (Core ne contacte aucune API externe) :

1. **Cardex** : source actuelle, inchangée.
2. **tcgcsv.com** : prix TCGplayer en USD, un fichier par extension, mis à jour une fois par jour, sans clé.
3. **TCGdex** : prix TCGplayer en USD, une requête par carte, seulement pour les cartes restées sans prix, sans clé.
   Son prix Cardmarket (EUR) reste **facultatif et non activé** (§4, point 2).

Mesure sur les 107 cartes vraiment sans prix `market` chez Cardex : tcgcsv en cote **94,4 %** (101 sur 107, avec sa règle du
produit de base). TCGdex n'a **pas pu être mesuré** sur ces cartes (le certificat HTTPS de son API a expiré le
2026-12-02) ; la veille, sur 244 cartes sans prix bas dans la liste, il en cotait 90,6 % en USD.

Aucun nouveau service, port ni clé : catalog-sync gagne des appels sortants vers `tcgcsv.com` et `api.tcgdex.net`, à
autoriser sur le serveur distant (ticket P2A26E1-219). La source du prix est conservée dans `card_prices.source`.

## 3. Risques

- **Licence.** Les conditions de l'API TCGplayer (2022-06-08) interdisent de combiner ses prix avec d'autres et de donner
  accès à ses données par un tiers ; rien n'indique que tcgcsv.com ou TCGdex aient l'accord de TCGplayer. L'API de
  Cardmarket n'accepte plus de nouvelles demandes. Cardex a déjà le même statut (prix TCGplayer relayés par
  pokemontcg.io). Ce n'est pas un avis juridique.
- **Sources tierces sans engagement** : tcgcsv.com est le projet d'une seule personne ; l'API de TCGdex a été hors service
  pour cause de certificat expiré pendant la mesure. Sans l'une des deux, l'autre cote 90,6 % (TCGdex) ou 93,0 % (tcgcsv)
  de l'échantillon de 244 cartes.
- **Prix différents d'une source à l'autre** : entre Cardex et tcgcsv, l'écart relatif médian est de 12 % (850 couples
  carte × finition). Conséquence : garder `source` et `referencedAt`, ne jamais moyenner deux sources.
- **Risque amont déjà connu** : Cardex dépend de pokemontcg.io, déprécié (clés valides jusqu'au 2027-03-01).

## 4. Décisions à prendre

| # | Décision | Qui | Recommandation (non actée) |
|---|---|---|---|
| 1 | Fournisseurs de repli et ordre (§2) | Équipe / PO | tcgcsv.com puis TCGdex |
| 2 | Devise : le prix Cardmarket est en EUR, RM-PRI-03 impose une seule devise par réponse | Client / PO / Android | USD seulement ; ne pas activer l'étage EUR |
| 3 | Règle du produit de base de tcgcsv (plusieurs produits portent le même numéro : variantes, tampons) : +13 cartes sur 244 | Équipe | l'accepter, en signalant les cartes sans correspondance certaine |
| 4 | Prix `1st Edition` et `Unlimited` des cartes anciennes (RM-PRI-01) | Équipe / PO | Cardex : tranché le 2026-12-03 (`unlimited` accepté, 1re édition ignorée) ; sources de repli : à trancher (les 7 cartes anciennes sans prix de l'échantillon, toutes de `neo2`) |
| 5 | Risque de licence (§3) | Équipe / PO | l'accepter pour un projet de session non commercial, ou obtenir l'accord écrit avant toute publication |
| 6 | Qui tient la table de correspondance extension Cardex → groupe tcgcsv / extension TCGdex | Équipe | les deux sources n'ont pas les mêmes identifiants que Cardex ; 28 extensions testées, 171 non |

## 5. Si validé : changements à apporter à la documentation (non appliqués)

- [03](03-architecture.md) §1 (tableau des services), §2 règle 4, §5.2 et §8 : remplacer « Cardex : seul catalog-sync lui
  parle » par « **les API externes (Cardex, tcgcsv.com, TCGdex) : seul catalog-sync leur parle** ; Core ne fait jamais de
  requête externe », et dire que `card_prices.source` indique la source du prix.
- [02](02-regles-metier.md) RM-CAT-02 : même reformulation ; RM-PRI-02 : les extensions de source `tcgdex` (508 cartes) ne
  sont plus forcément sans prix.
- [09](09-points-ouverts.md) : A28 et A31 retirés au profit des règles tranchées, dans le même changement.

## 6. Demandes à l'équipe infra

1. Exécuter sur la base de l'équipe la requête suivante, pour connaître le nombre exact de cartes actives sans aucun prix
   (elle n'a pas été exécutée faute de base accessible ; ses noms ont été vérifiés contre les migrations de catalog-sync) :

   ```sql
   SELECT count(*)                                 AS cartes_actives,
          count(*) FILTER (WHERE p.card_id IS NULL) AS sans_aucun_prix
   FROM catalog.cards c
   LEFT JOIN (SELECT DISTINCT card_id FROM catalog.card_prices) p ON p.card_id = c.id
   WHERE c.status = 'active';
   ```

2. Prévoir l'autorisation des sorties réseau de catalog-sync vers `tcgcsv.com` et `api.tcgdex.net` (ticket P2A26E1-219).
