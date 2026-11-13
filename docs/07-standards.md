# 07 — Standards

## Code

- Code, identifiants, tables, routes : **anglais**. Prose/doc : **français**.
- Noms explicites ; commentaires pour expliquer les **décisions**, pas le code évident.
- **Backend** : classes `PascalCase`, fonctions/variables `camelCase` ; organisation NestJS **par fonctionnalité** (contrôleurs / services / DTO séparés).
- **Frontend** : guide de style Kotlin de Google ; textes visibles **uniquement** dans les ressources FR/EN.
- Formatage et analyse statique **automatisés** (ESLint côté Node ; Android Lint/detekt côté Kotlin), config versionnée.
- Citer l'ID de règle (`RM-INV-07`) dans les tests/commentaires qui l'implémentent.

## Interfaces et données

- Contrats API **avant** l'intégration : routes, JSON, types, pagination, codes HTTP, exemples.
- **Format d'erreur commun** ; le serveur renvoie des erreurs structurées, l'app les traduit.
- Validation **des deux côtés** (Android pour guider, serveur pour garantir).
- Schéma **versionné** et migrations ; pas de modification manuelle non documentée.
- Documentation OpenAPI/Swagger dans le dépôt backend ; fichiers d'exemple d'import/export.

## Sécurité et configuration

- **Aucun secret** dans le code, les commits, les logs. Variables d'environnement ; secrets de CI ; `.env.example` sans valeur sensible.
- Mots de passe **hachés** ; HTTPS ; **propriétaire vérifié côté serveur** pour chaque ressource privée.
- Session protégée sur Android ; configs dev / test / démo séparées.
- Preuve exigée : tests de **refus d'accès entre deux comptes**.

## Tests

| Zone | Outils | À couvrir |
|---|---|---|
| Backend | Jest, Supertest, ESLint | Règles métier, validation, authentification, autorisation, cas nominaux/erreurs/limites |
| Frontend | JUnit, tests Compose, Android Lint | Logique, UI, parcours FR/EN **sur appareil réel** |
| Caméra/OCR | Manuel (S25 Ultra) | Permissions, OCR, correspondances — non automatisable |

Une PR est **bloquée** si le build, un test ou l'analyse (erreur bloquante) échoue.
Tout seuil de couverture est à convenir et configurer par l'équipe.

## Git flow

| Élément | Règle |
|---|---|
| Branches | `develop` = version fonctionnelle de dev ; `main` = production **taguée** |
| Branches de travail | Une par récit/sous-tâche, préfixée par la clé Jira (`P2A26E1-<n>`) |
| Revue | CI verte + approbation d'**au moins un collègue ET un agent IA** |
| Dépôts | Bitbucket (<https://bitbucket.org/cstjean/workspace/projects/P2A26E1>) |
| Documentation | Mise à jour **dans la même PR** que le changement |

## Définition de terminé (DoD)

Une tâche n'est « terminée » que si **toutes** les lignes applicables sont vraies, preuve à l'appui. Aucune case n'est cochée avant vérification.

- [ ] Critères d'acceptation vérifiés et **preuve liée au récit**.
- [ ] Code relu par au moins un pair **et** un agent IA, puis intégré selon le workflow.
- [ ] Tests et analyse statique exécutés **au terminal et dans la CI**.
- [ ] **FRONTEND** : parcours vérifié sur Android réel, dans les langues concernées.
- [ ] **BACKEND** : parcours vérifié avec des requêtes API.
- [ ] Documentation, contrats et données de test mis à jour.

Une ligne non applicable est indiquée **comme telle avec justification** en revue
(ex. tâche de conception : pas de CI ni de requêtes API à prétendre).

**Règle d'honnêteté** : ne jamais déclarer testé/déployé/vérifié ce qui ne l'a pas été.

## Contrat d'équipe (extraits utiles)

Prévenir sur Discord avant tout retard/absence · demander de l'aide tôt en cas de
blocage · lire ses messages au moins une fois par jour · tout changement touchant
les deux sous-équipes est **communiqué tôt et documenté**.
