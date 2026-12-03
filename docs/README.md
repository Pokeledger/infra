# Documentation PokeLedger

Index de la documentation transverse du projet. Maintenue dans ce repo
d'orchestration parce qu'il est le seul à voir **tous** les services.

| # | Document | Contenu | Statut |
|---|---|---|---|
| 01 | [Produit](01-produit.md) | Vision, périmètre, exigences EF/EN/FA, hors périmètre | Stable |
| 02 | [Règles métier](02-regles-metier.md) | **Source de vérité** des comportements (IDs `RM-*`) | Stable, points ouverts signalés |
| 03 | [Architecture](03-architecture.md) | Services, base, sessions, jobs, flux, contrats | **Brouillon** + écarts signalés |
| 04 | [Infra](04-infra.md) | Compose, env, rôles Postgres, opérations, dette | Vivant (suit le code) |
| 05 | [Décisions client](05-decisions-client.md) | Q1–Q31 + compléments, avec récits liés | Figé (rencontre 30-10-2026) |
| 06 | [Backlog et livraison](06-backlog-et-livraison.md) | Récits RU01–RU23, T01, sprints, Jira | Suit Jira |
| 07 | [Standards](07-standards.md) | Code, sécurité, tests, Git flow, DoD | Stable |
| 08 | [Glossaire](08-glossaire.md) | Définitions des termes métier et techniques | Stable |
| 09 | [Points ouverts](09-points-ouverts.md) | Décisions à prendre + incohérences entre sources | **À consulter souvent** |
| 10 | [Déploiement OVH](10-deploiement-ovh.md) | Serveur de production : état vérifié, mise à jour, sauvegarde, reprise, ce qui reste non vérifié | Vivant (P2A26E1-219) |
| 11 | [Déploiement sans coupure](11-deploiement-sans-coupure.md) | core-api et auth : paliers, retour en arrière, entretien | Vivant, pas encore installé sur le serveur |
| – | [Proposition catalogue à la demande](proposition-catalogue-a-la-demande.md) | P2A26E1-203 : chargement Cardex via catalog-sync (contrat, limites, plan) | **Proposition** à valider |
| – | [Proposition prix supplémentaires](proposition-prix-supplementaires.md) | P2A26E1-214 : sources de repli pour les prix (chaîne, mesure, risques, décisions) | **Proposition** à valider |

## Comment lire selon son rôle

- **Nouveau dans l'équipe** : 01 → 08 → 03 → 04.
- **Dev backend** : 02 → 03 → 09 → 07.
- **Dev frontend (Android)** : 01 → 02 → 05 → 03 §Contrats.
- **Agent IA** : [../AGENTS.md](../AGENTS.md) puis 02, puis le doc de la tâche.
- **Testeur / QA** : 02 (chaque règle `RM-*` est testable) → 06 (DoD) → 07.

## Règles de maintenance de la doc

1. Une règle métier = **un seul endroit** : [02](02-regles-metier.md). Les autres docs la **référencent** par son ID (`RM-INV-03`) au lieu de la recopier.
2. Toute décision tranchée sort de [09](09-points-ouverts.md) et entre dans 02 (et 05 si elle vient du client) **dans le même changement**.
3. Un changement de compose / env / ports / rôles ⇒ mettre à jour 04 et le README racine.
4. Jira est la source pour l'affectation et l'avancement ; ce dossier n'en recopie pas l'état.
5. Dates au format `AAAA-MM-JJ`. Noms techniques en anglais, prose en français.
