# PokeLedger — Architecture en bref

```
        App Android
        │         │
   compte│         │données
        ▼         ▼
      AUTH      CORE ──► Redis ──► catalog-sync ──► CARDEX
        │         │                     │          (API externe)
        └────┬────┴─────────────────────┘
             ▼
        PostgreSQL
   (auth · catalog · collection · goals · history)
```

## 3 services
- **Auth**: comptes, connexion, mot de passe oublié, crée les sessions.
- **Core**: tout le métier (catalogue, inventaire, classeurs, objectifs, historique, import/export, profils, amis, offres et propositions d'échange).
- **catalog-sync**: synchronise le catalogue depuis Cardex.

## Règles à retenir
1. L'app parle **seulement** à Auth et Core.
2. **Core ne parle jamais à Cardex.** Seul catalog-sync lui parle (via Redis).
3. Core lit le catalogue dans **notre base**, pas sur Cardex.
4. Core vérifie le token dans `auth.sessions` (lecture seule) : on y trouve l'utilisateur, son pseudo et son rôle (user ou admin).
5. Un schéma Postgres par domaine ; **seul Auth** touche `auth`.
6. Import/export = un module de Core (pas de service séparé).

## Flux
- **Connexion**: App → Auth → token → App → Core (Core lit la session en base).
- **Synchro catalogue**: cron ou admin → Core → Redis → catalog-sync → Cardex → base.
- **Scan**: OCR → Core cherche en base. Introuvable ? Core demande à catalog-sync de vérifier sur Cardex → `found`, `absent` ou `unavailable`.
- **Import**: aperçu → confirmation → un seul événement « Import ».
- **Échange**: offre sur une possession → proposition d'un autre compte → acceptation → contact des deux participants. Aucun stock ne bouge.

Détails : `docs/03-architecture.md`
