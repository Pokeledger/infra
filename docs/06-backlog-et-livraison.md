# 06 — Backlog et plan de livraison

Source de vérité de l'avancement : **Jira** (projet `P2A26E1`,
<https://cstjean.atlassian.net/jira/software/projects/P2A26E1/summary>).
Ce document est un **instantané au 2026-10-30** ; il ne suit pas l'état des tickets.

## Conventions Jira

- Le champ « Story point estimate » contient des **heures de codage**, pas des points d'effort.
- Estimation d'un récit = **somme de ses sous-tâches** (ne pas additionner récit + sous-tâches).
- Sous-tâches regroupées : **Backend — …** et **Frontend — …** (frontend = écran + mock + intégration + tests).
- Priorités Jira (Highest→Low) ≠ priorités métier des cartes (Haute/Moyenne/Basse).
- Étiquettes : `backend`, `frontend`, `facultatif`, `a-confirmer`, `clarifications-client`, `architecture`.
- Kanban : À faire → En cours → En revue → Terminé.

## Récits utilisateurs

| RU | Jira | Récit | EF | Priorité | h | Sprint | Règles |
|---|---|---|---|---|---|---|---|
| RU01 | P2A26E1-4 | Créer un compte | EF01 | Très élevée | 10 | 1 | RM-ACC |
| RU02 | P2A26E1-7 | Se connecter de manière sécurisée | EF01 | Très élevée | 6 | 1 | RM-ACC |
| RU03 | P2A26E1-13 | Consulter le catalogue | EF02/03 | Très élevée | 10 | 1 | RM-CAT |
| RU04 | P2A26E1-16 | Rechercher et filtrer le catalogue | EF03 | Élevée | 6 | 1 | RM-SCN-13/14 |
| RU05 | P2A26E1-19 | Scanner une carte et confirmer | EF04 | Élevée | 10 | 2 | RM-SCN |
| RU06 | P2A26E1-22 | Ajouter des cartes (catalogue/manuel) | EF05 | Très élevée | 7 | 1 | RM-INV, RM-CAT-12 |
| RU07 | P2A26E1-25 | Modifier ou retirer des possessions | EF05 | Élevée | 4 | 2 | RM-INV |
| RU08 | P2A26E1-28 | Inventaire et doubles | EF05 | Élevée | 5 | 2 | RM-INV-07/12 |
| RU09 | P2A26E1-31 | Gérer les classeurs virtuels | EF06 | Élevée | 6 | 2 | RM-BND |
| RU10 | P2A26E1-34 | Carte dans plusieurs classeurs | EF06 | Élevée | 8 | 2 | RM-BND |
| RU11 | P2A26E1-37 | Objectifs et wishlist | EF07 | Élevée | 8 | 2 | RM-GOL |
| RU12 | P2A26E1-40 | Progression des objectifs | EF07/09 | Élevée | 10 | 3 | RM-GOL-06.. |
| RU13 | P2A26E1-43 | Historique de collection | EF08 | Moyenne | 8 | 3 | RM-HIS |
| RU14 | P2A26E1-46 | Statistiques de collection | EF09 | Moyenne | 8 | 4 | RM-STA |
| RU15 | P2A26E1-52 | Exporter l'inventaire | EF10 | Moyenne | 7 | 3 | RM-IMX |
| RU16 | P2A26E1-55 | Importer avec aperçu | EF10 | Moyenne | 10 | 3 | RM-IMX |
| RU17 | P2A26E1-127 | Application FR/EN | EN01/04 | Moyenne | 5 | 4 | RM-NFR-04 |
| RU22 | P2A26E1-130 | Mot de passe oublié | EF01 | Élevée | 5 | 3 | RM-ACC-08..10 |
| T01 | P2A26E1-135 | Concevoir le modèle de données | EF01–10 | Élevée | 5 | 1 | [03](03-architecture.md) |
| RU18 | P2A26E1-10 | Profil *(facultatif)* | FA01 | Basse | 10 | 4 | RM-SEC-06 |
| RU19 | P2A26E1-58 | Liste d'amis *(facultatif)* | FA02 | Basse | 6 | 4 | RM-SEC-04 |
| RU20 | P2A26E1-61 | Collections/stats d'amis *(facultatif)* | FA02 | Basse | 5 | 4 | RM-SEC-05 |
| RU21 | P2A26E1-49 | Valeur de la collection *(facultatif)* | FA03 | Basse | 6 | 4 | — |
| RU23 | P2A26E1-133 | Thèmes Eeveelutions *(facultatif)* | UI | Basse | 3 | 4 | — |

Totaux : 23 récits, 44 sous-tâches, 1 tâche technique = 68 tickets. 163 h (récits) + 5 h (T01) = **168 h** ; options facultatives = 30 h.

## Plan par sprint

| Sprint | Charge | Travail | Jalon |
|---|---|---|---|
| 1 | 44 h (⚠ +4) | T01, RU01, RU02, RU03, RU04, RU06 | Fondations, maquettes, CI, explorations critiques |
| 2 | 41 h (⚠ +1) | RU05, RU07, RU08, RU09, RU10, RU11 | 1re intégration réelle limitée (locale si besoin) |
| 3 | 40 h | RU12, RU22, RU13, RU15, RU16 | Backend distant dispo, communications réelles étendues |
| 4 | 43 h (⚠ +3) | RU14, RU17, puis facultatifs selon capacité | Fonctions obligatoires sans mocks, installation vérifiée |
| 5 | réserve | Corrections, régression, sécurité, guides, démo | Version stabilisée, répétition de livraison |

Capacité : 40 h de codage/sem (10 × 4 h). Les sprints 1, 2, 4 dépassent de 8 h au
total ; à rééquilibrer **sans** réduire la stabilisation ni masquer le report du
facultatif.

## Chemin des dépendances

```
T01 (modèle) + contrats ─► RU01/02 (comptes, sessions) ─► RU06 (inventaire) ─► RU07/08
Cardex + recherche (RU03/04) ─► RU05 (scan) ─► ajout confirmé (RU06)
Inventaire ─► classeurs (RU09/10) ─► objectifs (RU11) ─► progression (RU12) ─► historique (RU13) ─► stats (RU14)
Format d'échange ─► export (RU15) ─► import (RU16)
```

Le frontend avance avec des **réponses simulées** conformes aux contrats.

## Rythme d'équipe

- Daily scrum **mercredi et vendredi** ; message Discord au **début et à la fin** de chaque tâche et en cas de blocage.
- Revues de PR « le plus vite possible » ; décisions à la **majorité**.
- Conflits : scrum master de la sous-équipe, puis chargé de projet.

## Rôles (sprint 0)

| Sous-équipe | Rôles notables |
|---|---|
| Frontend | Logan Archambault Vallée (architecte), Eva Beaulieu (scrum master), Lili-Rose Blouin (UX), Ariane De Guise (PO front, QA), Martin Soltan |
| Backend | Sébastien Bouchard (architecte BD), Samuel Cuerrier (scrum master), Prince Elonga Kiese, Malaika Chloe Nguedia Tcheugueu (PO back, QA), Galilée Wandji (architecte) |

Responsables : contrats API & import/export → Logan A. V. + Galilée W. ;
règles de cohérence → Ariane D. G. + Malaika C. N. T. ; Cardex → Sébastien B. ;
prototype scan/OCR → Ariane D. G. ; modèle de données (T01) → Sébastien B.

## Risques et replis

| Risque | Signal | Repli |
|---|---|---|
| OCR insuffisant | Échecs répétés nom/numéro sur le jeu de référence | Mesurer par éclairage/type ; améliorer cadrage ; recherche manuelle ; seuil validé avec le client (ne pas retirer l'exigence sans accord) |
| API catalogue indisponible/limitée | Erreurs, quota, données absentes | Gestion d'erreurs explicite, cache si permis, fournisseur alternatif (TCGdex), mocks front |
| Retard / intégration instable | Dépassements, contrats incompatibles, CI rouge | Réaffecter, **reporter le facultatif**, préserver le sprint 5 |

## Livrables

App Android installable + code Kotlin + ressources FR/EN · serveur NestJS déployé et
configuration documentée · schéma, migrations, jeux de test · doc d'installation,
d'architecture, contrats API, format import/export · backlog Jira + preuves de tests ·
dossier de projet et **démonstration en temps réel**.
