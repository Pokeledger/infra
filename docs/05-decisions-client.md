# 05 — Décisions du client (rencontre du 2026-10-30)

Synthèse des réponses de M. Leduc aux 31 questions + compléments. Sources :
« Questions pour la rencontre initiale », « Réponses client », dossier de
démarrage §4. **Validation formelle du compte rendu par le client : à obtenir**
(une décision ouverte n'est pas approuvée).

Colonne « Règles » : où la décision est appliquée dans [02](02-regles-metier.md).
Colonne « Récits » : récits utilisateurs ([06](06-backlog-et-livraison.md)).

## P1 — Questions bloquantes

| Q | Décision | Règles | Récits |
|---|---|---|---|
| Q1 | Cartes et noms **anglais seulement** ; FR possible plus tard. Interface FR/EN conservée. | RM-CAT-01 | RU03–05, RU17 |
| Q2 | **Numéro d'identification prioritaire** (+ combinaisons nom/numéro). Doublon : carte la plus probable d'abord. Shiny = identifiants différents. *Précisé par l'équipe : numéro national Pokédex.* | RM-SCN-02/03/04, RM-CAT-06 | RU04, RU05 |
| Q3 | Finition choisie/cochée **manuellement**, y compris après ajout. | RM-INV-05 | RU05–07 |
| Q4 | **< 5 s** ; ~10 cartes au premier plan + « More… », pas de limite stricte ; aucun match ⇒ nom dans la recherche manuelle. | RM-SCN-05/06/07 | RU04, RU05 |
| Q5 | Énergie : scanner le **nom**, choisir l'extension à la main. **Non prioritaire.** | RM-SCN-11 | RU05, RU06 |
| Q6 | Langue anglaise ; **état de carte non géré** ; réglage manuel. | RM-INV-04 | RU06, RU07 |
| Q7 | Doubles : logique par finition/variété. *Précisé : par carte ET finition.* | RM-INV-07 | RU08, RU14 |
| Q8 | **Secret Rares séparées** du set ; **hors %** de complétion du set. | RM-CAT-05, RM-GOL-09 | RU03, RU11, RU12, RU14 |
| Q9 | Numérotation auto **ou** mode manuel ; tri par **lignée d'évolution** ou personnalisé. | RM-BND-05/06 | RU09 |

## P2 — Par fonctionnalité

| Q | Décision | Règles | Récits |
|---|---|---|---|
| Q10 | Un set n'apparaît que lorsqu'on **scanne une carte** qui en fait partie ; avertir si non supporté. | RM-CAT-08/09 | RU03 |
| Q11 | **Ajout manuel** de cartes hors API, dans un set « non officiel / unregistered ». | RM-CAT-12 | RU06 |
| Q12 | **Pas de mode hors ligne.** | RM-CAT-11 | RU03 |
| Q13 | Carte étrangère : recherche manuelle ; autres langues plus tard (non prioritaire). | RM-SCN-10 | RU05 |
| Q14 | Finitions : **normale, holo, reverse** (variétés existantes). | RM-INV-03 | RU06, RU07 |
| Q15 | Tris/filtres : extension, ordre alphabétique, nom, numéro, rareté, type, quantité. | RM-INV-12 | RU08 |
| Q16 | Cartes non possédées via une **Wishlist séparée** de la collection. | RM-GOL-04, RM-BND-07 | RU10, RU11 |
| Q17 | Carte retirée de l'inventaire ⇒ retirée/mise à jour (classeurs). | RM-INV-09 | RU07, RU10 |
| Q18 | Ordre **personnalisable** ; tris temporaires ; retour à l'ordre personnel. | RM-BND-05 | RU09, RU10 |
| Q19 | Wishlist et objectifs : **même logique/structure**. | RM-GOL-01 | RU11, RU12 |
| Q20 | Priorité : **Haute / Moyenne / Basse**. | RM-GOL-03 | RU11 |
| Q21 | Une carte peut compter dans **plusieurs objectifs**. | RM-GOL-05 | RU11, RU12 |
| Q22 | Import de masse ⇒ **un seul événement « Import »**. | RM-HIS-02 | RU13, RU16 |
| Q23 | Graphique d'évolution temporelle **si possible** (facultatif). | RM-HIS-07 | RU14 |
| Q24 | Format normalisé (CSV/JSON) **compatible avec d'autres applis** de cartes. | RM-IMX-02 | RU15, RU16 |
| Q25 | Import = **ajout/fusion**, jamais d'écrasement. | RM-IMX-04 | RU16 |
| Q26 | Export : **cartes et quantités** (+ finitions, précisé par l'équipe). | RM-IMX-01 | RU15 |
| Q27 | **Mot de passe oublié : oui. Vérification courriel : non.** Suppression de compte : à notre discrétion. | RM-ACC-03/08/11 | RU01, RU02, RU22 |
| Q28 | Collection **synchronisée sur le compte** ; pas de push temps réel. | RM-ACC-12 | RU02, RU07, RU08 |

## P3 — Qualité, appareils, confidentialité

| Q | Décision | Règles | Récits |
|---|---|---|---|
| Q29 | ~10 000 cartes/utilisateur (« sky is the limit »), ~100–200 utilisateurs. | RM-INV-13, RM-NFR-02 | RU06, RU08, RU14 |
| Q30 | Téléphones récents, derniers SDK ; pas de legacy. | RM-NFR-05 | RU17 |
| Q31 | Inscription : **courriel, username, mot de passe**. | RM-ACC-01 | RU01 |

## Demandes complémentaires

- **Système social** (amis, consulter la collection des autres) : intéressant **si le temps le permet** → FA02.
- **Thèmes** : choix parmi les **9 Eeveelutions**, **Évoli par défaut**, **Aquali plus foncé** pour se distinguer de Givrali → option UI (RU23).

## Précisions ultérieures de l'équipe (intégrées au dossier)

Numéro Pokédex = numéro **national** ; doubles **par carte ET finition** ; export =
cartes + quantités + **finitions** ; mot de passe oublié = **choix d'équipe**.

## Questions encore ouvertes avec le client

Voir [09](09-points-ouverts.md) : complétion par une ou toutes les finitions ·
portée de la découverte de sets et délai de nouveaux sets · format d'échange +
preuve d'une app externe · modifications simultanées · suppression de compte ·
consentement/visibilité sociale.
