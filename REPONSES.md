# Partie B — Sous le capot

## 1. Couches et cache

Les couches contenant l'image de base, le répertoire
de travail et les dépendances changent rarement.

Les sources et leur compilation peuvent changer à
chaque commit.

Placer COPY package*.json avant COPY . . permet
de conserver le cache de npm ci lorsque seules
les sources sont modifiées.

Lors de notre test, le temps de construction
est passé de 13,7 secondes à 1,7 seconde,
soit une réduction de 87,6 %.

## 2. Le fichier .dockerignore

Sans ce fichier, des éléments inutiles ou sensibles
pourraient être envoyés dans le contexte de build
et copiés dans l'étape de compilation.

- node_modules : dépendances locales potentiellement
  incompatibles avec le conteneur.
- dist : fichiers régénérés pendant la compilation.
- .git : historique Git inutile à l'exécution.
- .env : informations potentiellement sensibles.
- coverage : résultats des tests.

Leur exclusion limite la taille du contexte et
les risques de divulgation de données.

## 3. Image et conteneur

Une image est un modèle immuable contenant les
fichiers et dépendances nécessaires à l'application.

Un conteneur est une instance de cette image,
possédant sa propre couche accessible en écriture.

Un conteneur arrêté existe normalement toujours
et peut être redémarré.

Dans notre TP, l'option --rm provoque sa
suppression automatique lorsqu'il s'arrête.

## 4. npm ci et npm install

npm ci installe les versions exactes définies dans
package-lock.json et ne modifie pas ce fichier.

npm install peut mettre à jour le lockfile
et résoudre de nouvelles versions compatibles.

npm ci garantit donc une installation plus
reproductible lors des constructions Docker.

Dans l'image finale, npm ci --omit=dev permet
d'exclure les dépendances de développement.

## 5. Taille de l'image

Une image volumineuse augmente les besoins en
stockage et les volumes de données transférés.

Cela peut ralentir la publication vers GHCR
et le téléchargement de l'image par Render.

Notre image multi-stage est passée de 634 Mo
à 407 Mo d'utilisation disque.

Cela représente une économie de 227 Mo,
soit une réduction de 35,8 %.

La taille du contenu est passée de 140 Mo
à 93,3 Mo, soit une réduction de 33,4 %.

## 6. localhost

Dans un conteneur, localhost désigne le
conteneur lui-même et non la machine hôte
ou un autre conteneur.

En local, localhost peut fonctionner lorsque
PostgreSQL est accessible sur la même machine.

Dans notre réseau Docker excuses-net,
l'application doit utiliser db:5432 pour
joindre le conteneur PostgreSQL.

En production, DATABASE_URL utilise le nom
du serveur PostgreSQL distant fourni par Neon,
avec une connexion chiffrée.


---

# TP2 — Le pipeline de bout en bout

# Partie B — Sous le capot

## 1. actions/checkout et actions/setup-node

L'action actions/checkout récupère le dépôt Git
et place les fichiers du commit à tester dans
le répertoire de travail du runner.

Elle est nécessaire avant npm ci, car cette
commande utilise package.json et package-lock.json.

L'action actions/setup-node configure la version
de Node.js utilisée par le runner. Dans notre
pipeline, nous utilisons Node.js 24 ainsi que
le cache npm.

Sans setup-node, le runner pourrait utiliser
une version de Node.js incompatible avec
l'application, voire ne pas disposer de Node.js.

## 2. sha-… vs latest

Le tag latest peut être réattribué à une nouvelle
image et ne permet pas d'identifier précisément
le commit correspondant.

Le tag sha-… associe une image Docker à un
commit Git précis, ce qui facilite la traçabilité
des versions et la reproductibilité du déploiement.

Lors de notre TP, nous avons effectué un retour
arrière de sha-8139729 vers sha-aa910c9 en
modifiant le paramètre imgURL du Deploy Hook Render.

Nous avons ensuite restauré sha-8139729.

Le retour arrière ne nécessite donc pas de
recompiler l'application lorsque l'ancienne
image est encore disponible dans GHCR.

## 3. GITHUB_TOKEN vs PAT

GITHUB_TOKEN est généré automatiquement par
GitHub Actions pour chaque job.

Il possède une durée de vie limitée et ses
permissions peuvent être définies dans le workflow.

Dans notre job image, nous utilisons :

- contents: read
- packages: write

Ces permissions permettent de récupérer le code
et de publier l'image dans GHCR.

Un PAT (Personal Access Token) est associé à
un utilisateur et doit être créé, stocké et
renouvelé manuellement.

GITHUB_TOKEN limite les risques liés à la
conservation d'un jeton permanent.

Il reste toutefois limité aux permissions
accordées et, principalement, au dépôt
dans lequel le workflow s'exécute.

## 4. Secrets et variables

RENDER_DEPLOY_HOOK est un secret, car son URL
permet de déclencher un déploiement Render.

Sa divulgation pourrait permettre à une personne
non autorisée de déclencher des déploiements.

APP_URL est une variable, car elle contient
uniquement l'adresse publique de notre API.

Dans notre pipeline :

- RENDER_DEPLOY_HOOK : secret GitHub.
- DISCORD_WEBHOOK_URL : secret GitHub.
- APP_URL : variable GitHub.

En cas de fuite du Deploy Hook, il faut
régénérer son URL dans Render et mettre à jour
le secret correspondant dans GitHub Actions.

## 5. CI vs CD, livraison vs déploiement

L'intégration continue (CI) permet de vérifier
automatiquement la qualité et le fonctionnement
du code à chaque modification.

Dans notre pipeline, le job test exécute :

- npm ci
- npm run lint
- npm run build
- npm test
- npm run test:e2e

La livraison continue consiste à produire un
artefact prêt à être déployé, tout en conservant
une intervention manuelle pour le déploiement.

Le déploiement continu automatise également
la mise en production après validation des tests.

Dans notre pipeline, le job image construit
et publie l'image Docker dans GHCR.

Le job deploy déclenche automatiquement Render
et vérifie que /version retourne le SHA attendu.

Notre pipeline réalise donc du déploiement
continu après chaque fusion réussie sur main.

## 6. if: failure()

Le job notify-ko dépend des jobs test, image
et deploy.

Par défaut, un job dépendant d'un autre job
en échec est ignoré.

La condition if: failure() permet au job
notify-ko de s'exécuter lorsqu'un job dont
il dépend, directement ou indirectement, échoue.

Si cette condition était uniquement placée
dans un step, le job pourrait être ignoré
avant même d'atteindre ce step.

À la fin du TP2, sur une pull request réussie, les jobs image
et deploy étaient ignorés. Depuis le TP3, image exécute les scans
et le smoke test sur les PR ; seuls la publication et le déploiement
restent réservés aux pushes sur main.

Un job ignoré n'est pas considéré comme un échec.

Lors de notre test, nous avons remplacé
npm run lint par npm run lintt.

Le job test a échoué et notify-ko a transmis
une notification Discord contenant le SHA
et le lien vers l'exécution GitHub Actions.

Après correction et fusion sur main,
notify-ok a confirmé le déploiement réussi
du commit 095500a.


# TP3 — Inspection continue et sabotage

## Étape 0 — Préparation

- Pipeline S2 validé sur main.
- Docker Engine 29.10.1 opérationnel.
- Quatre patchs téléchargés et exclus de Git.
- Les quatre vérifications git apply --check réussissent.

## A1.1 — Gitleaks

- Scan des secrets en conteneur Docker.
- Exécution sur push et pull_request.
- Job image dépendant de test et security.
- PR #6 : tests et Gitleaks réussis.
- Pipeline main 49576239934 : déploiement réussi.

## A1.2 — Sécurisation de l'image

- Docker Login Action v3.5.0 épinglée sur SHA.
- Docker Build Push Action v6.18.0 épinglée sur SHA.
- Construction locale avec load: true.
- Gitleaks v8.24.2 (scan de l'arbre courant, `--redact`).
- Trivy 0.69.3 (`--severity HIGH,CRITICAL --exit-code 1`).
- Scan de l'image sur PR et push ; authentification GHCR, publication et déploiement uniquement sur push main.
- Blocage des vulnérabilités HIGH et CRITICAL.
- Publication GHCR après validation du scan.

## A1.2 — Correction des vulnérabilités

Le premier scan Trivy a détecté 22 vulnérabilités HIGH
dans le paquet tar fourni avec npm.

La suppression de npm dans l'image de production et
la mise à jour des paquets Alpine ont permis de
valider le scan sans ignorer de vulnérabilité.

Preuves :
- Pipeline initial : 49578468512 (échec).
- Pipeline corrigé : 49579493230 (réussite sur PR), puis 49579961408 (main, déploiement réussi).
- PR #8 fusionnée.

## A2.1 — Prédictions avant expérimentation

La première hypothèse pour le patch 02 était une PR verte, car Trivy ne tournait initialement que sur main. Avant l'application des patchs, la PR #8 a étendu le scan aux PR ; la prédiction a donc été actualisée comme suit.

| Patch | Job prédit en échec | Justification |
|---|---|---|
| 01-test-casse | test | Régression détectée par les tests. |
| 02-dependance | image | Dépendance vulnérable détectée par Trivy. |
| 03-secret | security | Secret fictif détecté par Gitleaks. |


## A2.1 — Constats expérimentaux

### Patch 01 — Test cassé

PR #9 : `test` échoue (`Expected: 3`, `Received: 4`, 1 test échoué sur 4). Cause : `src/excuses/excuses.service.ts:35`, incrément des votes de 2 au lieu de 1. Gitleaks réussit ; image et déploiement ignorés. Prédiction confirmée. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580633283).

### Patch 02 — Dépendance vulnérable

PR #10 : tests et Gitleaks réussis ; Trivy échoue sur minimist 1.2.5 (CVE-2021-44906, CRITICAL ; version corrigée 1.2.6 dans la branche 1.x). Log : `Total: 1 (HIGH: 0, CRITICAL: 1)` ; code de sortie 1. Cause : `package.json:34` et `package-lock.json:7027`. Prédiction confirmée. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580677232).

### Patch 03 — Secret fictif

PR #11 : Gitleaks détecte un secret (`leaks found: 1`, code 1) dans `src/integrations/github.ts` à la ligne 3. Les tests réussissent ; image et déploiement ignorés. Prédiction confirmée. Valeur du secret non reproduite. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580722909).

Les PR #9, #10 et #11 ont été fermées sans fusion ; main est restée sur 528f7ef pendant ces trois expérimentations.

## A2.2 — Constat en production et rollback

**Prédiction avant exécution :** le pipeline reste vert si les tests existants ne couvrent pas le comportement affecté ; une régression peut néanmoins apparaître en production.

Le pipeline de la PR #12 (49581392846) réussit : tests, Gitleaks et Trivy. Après fusion (0c7cc3d), la version est confirmée par /version.

| Route | Version sabotée 0c7cc3d | Après rollback 528f7ef |
|---|---|---|
| /health | 200 | 200 |
| /version | 200 | 200 |
| /excuses | 200 | 200 |
| /excuses/random | 500 Internal server error | 200 |

Le Deploy Hook Render a déclenché le déploiement dep-dcgm6q0m7kps73983rp0 de l’image sha-528f7ef. La version saine est confirmée à la quatrième tentative. Le code saboté a été conservé sur main jusqu'à l'expérience A2.3. Les journaux Render restent à relever ; le message HTTP 500 ne suffit pas à prouver le détail de l'exception serveur.

Preuves : [PR #12](https://github.com/BLK185/Excuses-as-a-Service/pull/12), [pipeline main](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49581829133), sorties curl du 15 décembre 2026.

## A2.3 — Smoke test avant publication

Prédiction : le job image doit échouer sur GET /excuses/random (HTTP 500), après succès des tests, de Gitleaks et de Trivy. Le smoke test démarre une instance PostgreSQL 16 et l'image excuses:ci sur un réseau Docker isolé, contrôle /health puis /excuses/random avec curl -f. Les conteneurs et le réseau sont supprimés à la fin.

La tentative de push direct sur main a été refusée (GH006 : PR obligatoire, contrôle test requis). La protection est conservée ; l'expérience est réalisée sur la PR #13, commit 2aad46f, avant annulation du patch 04. [Pipeline expérimental](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49583309811).

### A2.3 — Résultat expérimental

Pipeline 49583309811, PR #13 : tests, Gitleaks et Trivy réussis. Le smoke test échoue sur GET /excuses/random avec HTTP 500 ; le journal de l'application confirme l'erreur PostgreSQL `function rand() does not exist`. La publication GHCR est ignorée. La prédiction est confirmée. [Preuve GitHub Actions](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49583309811).

### A2.3 — Correction et validation

Le patch 04 a été annulé avec `git apply -R patches/04-piege-qui-passe.patch` (commit 9b3fe20). Le pipeline [49583544963](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49583544963) valide test, security, Trivy et smoke test. La PR #13 est fusionnée (066839d). Le [pipeline main 49584008488](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49584008488) est lancé ; validation finale du déploiement à confirmer. La protection de main a été conservée : la démonstration rouge puis verte a été effectuée sur PR ; la publication et le déploiement sont désactivés sur PR indépendamment du résultat du smoke test.

## A2.4 — Fiche d'incident — Tirage aléatoire indisponible

- **Date / Auteur de la fiche** : 15 décembre 2026 / Francis Boscarol.
- **Commit / PR incriminé** : add1b6f, PR #12, fusion 0c7cc3d.
- **Symptôme observé** : GET /excuses/random retourne HTTP 500, `{"statusCode":500,"message":"Internal server error"}`. Les routes /health, /version et /excuses restent à HTTP 200. Le smoke test reproduit le défaut et affiche `QueryFailedError: function rand() does not exist` (journal GitHub Actions du 15 décembre à 17 h 01 min 37 s CET). Le journal Render original n'a pas été récupéré ; le message SQL est attesté par le smoke test, pas par Render.
- **Job(s) en échec** : aucun dans le pipeline initial 49581829133. Après ajout du smoke test, job image en échec sur l'étape Smoke test with PostgreSQL (49583309811), curl code 22 et étape code 1.
- **Cause racine** : `src/excuses/excuses.service.ts:21`, dans findRandom(), remplacement de `.orderBy('RANDOM()')` par `.orderBy('RAND()')`. PostgreSQL ne fournit pas cette fonction RAND().
- **Garde-fou qui aurait dû l'attraper** : test e2e de la route avec une vraie base PostgreSQL, ou smoke test de l'image finale.
- **Pourquoi il est passé** : les tests existants ne détectaient pas cette requête invalide ; le lint et la compilation ne valident pas la sémantique SQL, Gitleaks cherche des secrets, Trivy des vulnérabilités connues.
- **Correctif** : rollback Render vers sha-528f7ef (déploiement dep-dcgm6q0m7kps73983rp0), puis annulation du patch 04 par git apply -R, commit 9b3fe20, PR #13 validée et fusionnée. Le rollback a rétabli HTTP 200 sur /excuses/random.
- **Action préventive** : conserver le smoke test de l'image finale avec PostgreSQL 16, après Trivy et avant push GHCR ; curl -f sur /excuses/random, nettoyage des conteneurs et réseau. Ajouter également un test e2e spécifique à cette route avec PostgreSQL et vérifier le job image avant fusion.

## Partie B — Sous le capot

### 1. Tag déplacé et épinglage SHA

Dans le scénario du sujet, une référence uses: docker/build-push-action@v6 peut exécuter un autre commit si le tag v6 est déplacé. Un commit compromis pourrait exécuter du code dans le runner, accéder aux données ou jetons disponibles selon les permissions du job et altérer les artefacts. Un SHA complet fixe la révision examinée et empêche qu'un déplacement du tag change silencieusement le code exécuté. Il faut toutefois vérifier le commit choisi et suivre les mises à jour de sécurité. Dans notre workflow, login-action et build-push-action sont épinglées sur leurs SHA complets.

### 2. Faux positif et faux négatif

Un faux positif est une alerte alors qu'il n'existe pas de problème réel : Gitleaks peut reconnaître une chaîne de test inoffensive comme un secret ; Trivy peut attribuer par erreur une CVE à un paquet déjà corrigé par un rétroportage non reconnu. Une CVE réelle mais non exploitable dans notre contexte est plutôt une alerte non applicable qu'un faux positif de détection. Un faux négatif est un problème réel non détecté : un secret dont le format ne correspond à aucune règle Gitleaks, ou une vulnérabilité encore absente de la base Trivy. Le faux négatif est ici le plus dangereux, car une image ou un secret problématique peut franchir les contrôles et atteindre la production. Un faux positif peut néanmoins bloquer une livraison légitime ; il doit être analysé avant toute exception.

### 3. Pourquoi scanner l'image finale ?

npm audit examine les dépendances npm du projet, alors que Trivy examine les composants effectivement présents dans l'image, notamment les paquets système Alpine et les dépendances de production. Une image peut embarquer des composants absents du package.json de l'application, comme npm et son paquet tar, qui ont effectivement provoqué notre premier scan rouge. Inversement, des dépendances de développement ne sont pas forcément présentes dans l'image runtime. Les deux approches sont complémentaires. Scanner avant publication garantit que l'artefact contrôlé est celui destiné au déploiement.

### 4. Placement des garde-fous pour /excuses/random

| Garde-fou | Placement | Rôle |
|---|---|---|
| Lint | Job test, avant build | Conventions et erreurs statiques JavaScript/TypeScript. |
| Test unitaire | Job test | Vérifier la logique du service indépendamment de la base ; ne suffit pas à valider le dialecte SQL. |
| Test e2e | Job test, avec PostgreSQL | Vérifier la route HTTP et la requête réelle sur PostgreSQL. |
| Gitleaks | Job security parallèle à test, avant image | Détecter les secrets dans l'arbre du dépôt. |
| Trivy | Job image, après construction et avant publication | Détecter les vulnérabilités connues de l'image finale. |
| Smoke test | Job image, après Trivy et avant push | Démarrer l'image finale avec PostgreSQL, contrôler /health et /excuses/random avec curl -f. |

Le job image dépend de test et security ; deploy dépend de image. Un échec bloque donc les étapes suivantes sur main.

### 5. Garde-fous ayant arrêté les patchs 1 à 3

- Patch 01 : test unitaire (votes attendus 3, obtenus 4). Le lint ne voit pas une erreur métier dans une addition valide, Gitleaks et Trivy n'analysent pas cette logique, et le smoke test actuel ne teste que la route aléatoire. Un e2e ciblant les votes aurait aussi pu détecter la régression, mais le pipeline s'est arrêté au test unitaire.
- Patch 02 : Trivy détecte minimist 1.2.5, CVE-2021-44906, CRITICAL. Les tests fonctionnels, le lint et le smoke test ne recherchent pas les CVE ; Gitleaks recherche des secrets, pas les dépendances vulnérables. Le paquet peut fonctionner normalement malgré la vulnérabilité.
- Patch 03 : Gitleaks détecte un secret fictif dans le code. Les tests et le lint peuvent accepter une chaîne syntaxiquement valide ; Trivy est ici configuré comme contrôle de vulnérabilités HIGH/CRITICAL et n'est pas le garde-fou dédié au secret dans le dépôt. Le smoke test n'exerce pas cette intégration. Un autre scanner de secrets pourrait aussi le détecter ; il ne faut pas affirmer qu'aucun outil ne le pourrait en principe.
