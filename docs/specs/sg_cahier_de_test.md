# Méthode SG — Cahier de test « 100% du monde »

> Spec de méthode réutilisable (Broccers → accopilot → tout projet SG).
> Un cahier de test SG **exécute réellement** le système et **prouve** qu'il
> fonctionne — il ne documente pas des intentions, il produit des verdicts.

## 1. Principe fondateur

> **On teste 100% du monde dans lequel le code vit — pas 100% des lignes.**

La couverture de lignes ment (on peut couvrir une ligne sans vérifier son
comportement). Le cahier SG couvre la **surface observable** du système :
chaque commande, chaque route, chaque règle métier inviolable, chaque frontière
de sécurité, exercées **contre l'artefact réellement livré** (le binaire compilé,
pas un mock du binaire).

Trois qualités non négociables :

1. **Réel** — on boote le vrai serveur, on tape les vraies commandes, on lit les
   vraies réponses. Zéro simulation de la chose testée.
2. **Exhaustif** — la surface est *énumérée depuis le code* (toutes les
   commandes, toutes les routes), pas devinée. Ce qui n'est pas testable dans
   l'environnement est **SKIP explicite** (jamais masqué).
3. **Verdict** — chaque cas produit PASS / SKIP / FAIL avec le détail observé.
   Le rapport est la source de vérité, pas l'optimisme.

## 2. Les trois couches

| Couche | Ce qu'elle prouve | Outil | Exemple Broccers |
|--------|-------------------|-------|------------------|
| **Unitaire** | Les règles métier inviolables sont correctes en isolation | `dart test` | pause légale = 20 min ; UUID v7 triable |
| **Intégration / E2E** | Le système assemblé se comporte correctement bout-en-bout | harnais data-driven contre le binaire live | 100% des commandes + REST + auth/RBAC |
| **Smoke artefact** | Les binaires livrés démarrent et répondent | orchestrateur | `br health`, `br-tui`, conteneur `healthy` |

## 3. Énumérer la surface depuis le code (obligatoire)

Ne jamais lister les cas « de mémoire ». On extrait la surface du source :

```bash
# Toutes les sous-commandes command-first
awk '/_dispatch/{...} /case /{print}' command_handler.dart
# Toutes les routes REST
grep -oE "\.(get|post|put|delete)\('[^']+'" api_router.dart
```

Le cahier doit couvrir **chaque** entrée de ces listes (ou la marquer SKIP avec
raison). Un écart entre la surface énumérée et les cas du cahier est un bug du
cahier.

## 4. Anatomie d'un cas

```
ID · Catégorie · Objectif · (précondition) · Action · Attendu → Verdict + Observé
```

- **ID** stable et court (`EMP-01`, `AUTH-04`) — traçable, citable.
- **Catégorie** = domaine métier (Personnel, Carte, Cuisine, Auth/RBAC, …).
- **Action** = un appel réel (commande ou route).
- **Attendu** = assertion sur la réponse réelle.
- **Verdict** :
  - `PASS` — assertion vérifiée.
  - `SKIP` — non exécutable ici (dépendance externe absente : IA, matériel).
    **Toujours motivé.** Un SKIP n'est jamais un échec masqué.
  - `FAIL` / `ERROR` — comportement incorrect ou exception.

## 5. Chaînage d'état (scénario réaliste)

Le cahier E2E n'est pas une liste de cas isolés : c'est **une journée réelle**
qui construit son propre état, comme un vrai utilisateur.

```
créer employé → capturer empId
  clock-in(empId) → capturer shiftId
    pause légale start/end(empId)
    changement de rôle(shiftId)
  publier carte → capturer cardId → PDF(cardId)
  ...
  journal : vérifier que TOUTES ces actions ont laissé une trace
```

Chaque étape capture les identifiants réels que les suivantes consomment. On ne
« prépare » pas la BD par des insertions directes : on la construit par les
mêmes commandes que l'utilisateur — c'est ça, tester le monde réel.

## 6. Ce qu'un bon cahier trouve VRAIMENT

Un cahier qui ne trouve jamais rien ne teste rien. Exemples réels trouvés sur
Broccers pendant l'écriture de ce cahier :

- **Rate-limit indiscernable** : le blocage après 5 essais renvoyait `401`
  (comme un mauvais PIN) au lieu de `429`. Corrigé : `SgBrocRateLimitFailure` → 429.
- **Dépendances IA non isolées** : `ticket parse` / `onboarding generate`
  exigent le CLI `claude` — correctement dégradés en échec **gracieux** (pas de
  crash), et marqués SKIP quand l'IA est absente.

## 7. 100% dans le langage du projet — pas de script shell

> **On est en Dart/Flutter : le cahier est un `dart test`, pas un `.sh`.**

Un orchestrateur bash serait un aveu que le langage ne suffit pas. Tout se pilote
depuis le test lui-même :

- **Boot in-process** : le serveur est démarré dans le test (`BrServerBuilder.start`
  avec secrets injectés + port éphémère) — pas de sous-processus à orchestrer.
- **Quirks résolus en code** : le binding SQLite FFI est rendu robuste *dans le
  serveur* (`applySqliteLinuxFallback` : override `open` Dart → `.so.0`). Plus de
  `LD_LIBRARY_PATH` ni de symlink Docker à gérer côté script.
- **Aucune dépendance de test lourde** (pas de Playwright/Chrome pour l'API/E2E).
  Uniquement `package:test` + la lib standard.
- **BD temporaire jetable** (`Directory.systemTemp`) ; secrets de test générés à la
  volée (`BCrypt.hashpw`), **jamais** ceux de prod.

Lancer : `dart test packages/br_server/test/cahier_e2e_test.dart`. Rien d'autre.

## 8. Sortie : rapport auto-porté

Le harnais émet deux artefacts :

- `cahier-de-test.json` — machine-lisible (CI, historisation, diff entre runs).
- `cahier-de-test.html` — auto-porté (inline CSS), servi via `/docs/cahier`,
  KPIs en tête (%, PASS/SKIP/FAIL), détail par catégorie.

Le rapport est **régénéré à chaque run**, jamais édité à la main.

## 9. Implémentation de référence (ce dépôt)

Le rapport est produit par le **canon SG `sg_test_report`** (builder →
générateurs HTML/JSON/JUnit), pas en HTML maison — pour une **consistance
inter-projets**. Voir le standard : `sg-packages/packages/sg_test_report/HANDOFF.md`.

| Fichier | Rôle |
|---------|------|
| `packages/br_server/test/cahier_e2e_test.dart` | Cahier E2E : `dart test`, serveur in-process, 100% surface + **coverage guard** |
| `packages/br_server/test/cahier/harness.dart` | Harnais : transport HTTP, runner PASS/SKIP/FAIL, **émission via `SgTestReportBuilder` + générateurs canon** |
| `packages/br_core/test/*_test.dart` | Couche unitaire (règles métier inviolables) |

Lancer :
```bash
dart test packages/br_server/test/cahier_e2e_test.dart   # cahier E2E + rapport
dart test packages/br_core                                # règles métier
```
→ `docs/cahier-de-test.{html,json,xml}`, HTML servi via `/docs/cahier`.
Le **coverage guard** (`COV-01`) échoue si une commande du registre `help` n'est
exercée par aucun cas.

## 10. Portage vers un autre projet SG (accopilot)

1. **Énumérer la surface** du projet (commandes, endpoints, jobs, events).
2. **Copier `harness.dart`** ; remplacer les helpers de transport (ici HTTP
   `/api/command`) par ceux du projet.
3. **Créer un `*_e2e_test.dart`** : `setUpAll` boote le système in-process,
   `tearDownAll` émet le rapport, chaque cas est un `test()` appelant `cas()`.
4. **Réécrire les catégories** selon les domaines métier ; **coder le scénario
   chaîné** (le « jour type »).
5. **Résoudre les quirks en code** (dans le produit, pas dans un script) — comme
   l'override SQLite.
6. **Règle d'or** : tout ce qui est dans la surface énumérée est PASS ou SKIP —
   jamais absent. Et : `dart test`, jamais un `.sh`.

---
*Méthode SG. « Un test qui ne peut pas échouer ne prouve rien. »*
