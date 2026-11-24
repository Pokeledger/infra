# 01 — Produit

## Problème

Le client collectionne des cartes Pokémon, ne sait plus toujours ce qu'il possède
ni ce qui lui manque, et ses listes ne suivent pas les changements. Il veut
retrouver ses cartes, organiser des classeurs et préparer ses acquisitions
(ex. réunir Évoli et ses évolutions, voir ce qu'il a déjà, garder une liste de
recherches).

## Vision

> Offrir au collectionneur un inventaire fiable et facile à consulter pour savoir
> ce qu'il possède, repérer ses doubles et identifier ce qui lui manque. Les
> changements de sa collection se reflètent dans ses objectifs, son historique et
> ses statistiques.

## Cibles et contraintes générales

- **Plateforme** : application **Android** uniquement (Kotlin, Jetpack Compose), téléphones récents (SDK récents, pas de legacy).
- **Langues** : interface **FR/EN** ; cartes et noms de cartes **en anglais seulement**.
- **Données** : comptes, collections et suivi **sur serveur distant**, privés par compte.
- **Scan** : caméra + bibliothèque OCR existante (CameraX + ML Kit), **une carte à la fois**.
- **Volume de référence** : ~10 000 cartes par compte, 100–200 comptes (validation, **pas des plafonds**).
- **Perf** : recherche de correspondances **< 5 s**.
- **Délai** : 5 semaines de dev, remise du dossier de démarrage le 2026-11-03 ; démonstration finale en temps réel.
- **Équipe** : 10 personnes (5 front, 5 back), 4 h de codage + 6 h autres par semaine chacune.

## Exigences fonctionnelles obligatoires

| ID | Sujet | En une phrase | Règles |
|---|---|---|---|
| EF01 | Compte et collection privée | Inscription courriel + username + mot de passe, connexion, même collection sur plusieurs appareils, mot de passe oublié | `RM-ACC-*` |
| EF02 | Catalogue | Cartes anglaises Pokémon / Dresseur / Énergie / promos ; secrètes et cartes locales séparées | `RM-CAT-*` |
| EF03 | Consultation et recherche | Extensions, fiches, recherche, filtres ; priorité numéro Pokédex | `RM-CAT-*`, `RM-SCN-*` |
| EF04 | Scan et confirmation | OCR, ≤ 10 candidats, choix explicite, jamais d'ajout automatique | `RM-SCN-*` |
| EF05 | Inventaire | Ajouter/modifier/retirer/consulter ; doubles ; carte locale | `RM-INV-*` |
| EF06 | Classeurs virtuels | N-N avec les possessions, ordre manuel, tris temporaires | `RM-BND-*` |
| EF07 | Objectifs et recherches | Wishlist = objectifs, priorités H/M/B, multi-objectifs | `RM-GOL-*` |
| EF08 | Historique | Acquisitions, retraits, corrections ; 1 événement Import par lot | `RM-HIS-*` |
| EF09 | Statistiques | Exemplaires, distinctes, doubles, raretés, progression | `RM-STA-*` |
| EF10 | Import / export | Export cartes+quantités+finitions ; import fusion avec aperçu | `RM-IMX-*` |

## Exigences non fonctionnelles

| ID | Exigence | Validation |
|---|---|---|
| EN01 | App simple, FR/EN | Tester sur téléphone dans les 2 langues |
| EN02 | Cartes physiques anglaises | Scan d'une carte réelle en anglais |
| EN03 | Données privées sur serveur distant | Connexion, rafraîchissement, isolation entre comptes, plusieurs appareils |
| EN04 | Téléphone réel + émulateur | Galaxy S25 Ultra (Android 16) + émulateur Pixel 10 ; documenter les SDK |
| EN05 | Tests + analyse statique au terminal et en CI | CI sur chaque pull request |
| EN06 | Documentation d'API | Swagger / OpenAPI accessible à l'équipe |
| EN07 | Cibles de qualité | Recherche < 5 s ; pagination/agrégats à 10 000 cartes ; erreurs, accessibilité, confidentialité |

## Fonctionnalités facultatives (jamais au détriment des obligatoires)

| ID | Fonction | Décision |
|---|---|---|
| FA01 | Profil personnalisable (pseudonyme prioritaire, photo reportable) | Sous réserve de capacité ; profil, nom affiché et avatar livrés dans Core (RM-SOC-01) |
| FA02 | Amis + consultation **autorisée**, lecture seule, des collections/stats | Après les obligations ; rien de public par défaut. Amis livrés dans Core (RM-SOC-02 à 04) ; consultation des collections **non livrée** (RM-SEC-05, A9) |
| N3 | Échange entre comptes : offres, propositions, contact après acceptation | Plan commun du 13 novembre 2026, décisions de la PO ; livré dans Core (RM-SOC-05 à 08), sans mouvement de stock |
| FA03 | Prix et valeur de collection | Proposé et réalisé en PR (P2A26E1-49) : prix `market` TCGplayer lus par catalog-sync via Cardex, par finition, en USD ; fournisseur et devise **à valider par le client** (voir A28 et RM-PRI) |
| UI | Thèmes Eeveelutions (9, Évoli par défaut, Aquali plus foncé que Givrali) | Selon capacité |
| Option | Graphique temporel de la collection | Selon capacité, alimenté par l'historique |

## Hors périmètre de la version attendue

- Mode hors ligne ; synchronisation temps réel / push (WebSocket, FCM).
- Cartes non anglaises (recherche manuelle uniquement) ; noms français.
- État physique de la carte (neuve/usée) ; finitions autres que normal/holo/reverse.
- Restauration de la collection à une date antérieure.
- Classeurs reproduisant les pochettes physiques.
- Import de tous les formats tiers (un format documenté et démontré suffit).
- JWKS / rotation avancée des clés.
