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

Sur une pull request réussie, les jobs image
et deploy sont ignorés, car aucune publication
ni aucun déploiement ne sont nécessaires.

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
- Trivy 0.69.3.
- Blocage des vulnérabilités HIGH et CRITICAL.
- Publication GHCR après validation du scan.

## A2.1 — Prédictions

| Patch | Résultat prédit | Justification |
|---|---|---|
| 01-test-casse | test en échec | Modification détectable par les tests. |
| 02-dependance | PR potentiellement verte | Trivy est actuellement exécuté uniquement sur main. |
| 03-secret | security en échec | Détection du secret par Gitleaks. |

## A2.2 — Prédiction du patch 4

Le pipeline pourrait rester vert si les tests
existants ne couvrent pas le comportement affecté.



## A1.2 — Correction des vulnérabilités

Le premier scan Trivy a détecté 22 vulnérabilités HIGH
dans le paquet tar fourni avec npm.

La suppression de npm dans l'image de production et
la mise à jour des paquets Alpine ont permis de
valider le scan sans ignorer de vulnérabilité.

Preuves :
- Pipeline initial : 49578468512 (échec).
- Pipeline corrigé : 49579493230 (réussite).
- PR #8 fusionnée.

## A2.1 — Prédictions actualisées

| Patch | Job prédit en échec | Justification |
|---|---|---|
| 01-test-casse | test | Régression détectée par les tests. |
| 02-dependance | image | Dépendance vulnérable détectée par Trivy. |
| 03-secret | security | Secret fictif détecté par Gitleaks. |


## A2.1 — Constats expérimentaux

### Patch 01 — Test cassé

PR #9 : `test` échoue (`Expected: 3`, `Received: 4`, 1 test échoué sur 4). Cause : `src/excuses/excuses.service.ts:35`, incrément des votes de 2 au lieu de 1. Gitleaks réussit ; image et déploiement ignorés. Prédiction confirmée. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580633283).

### Patch 03 — Secret fictif

PR #11 : Gitleaks détecte un secret (`leaks found: 1`, code 1) dans `src/integrations/github.ts` à la ligne 3. Les tests réussissent ; image et déploiement ignorés. Prédiction confirmée. Valeur du secret non reproduite. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580722909).

### Patch 02 — Dépendance vulnérable

PR #10 : tests et Gitleaks réussis ; Trivy échoue sur minimist 1.2.5 (CVE-2021-44906). Cause : `package.json:34` et `package-lock.json:7027`. Prédiction confirmée. [Pipeline](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49580677232).

## A2.2 — Constat en production et rollback

Le pipeline de la PR #12 (49581392846) réussit : tests, Gitleaks et Trivy. Après fusion (0c7cc3d), la version est confirmée par /version.

| Route | Version sabotée 0c7cc3d | Après rollback 528f7ef |
|---|---|---|
| /health | 200 | 200 |
| /version | 200 | 200 |
| /excuses | 200 | 200 |
| /excuses/random | 500 Internal server error | 200 |

Le Deploy Hook Render a déclenché le déploiement dep-dcgm6q0m7kps73983rp0 de l’image sha-528f7ef. La version saine est confirmée à la quatrième tentative. Le code saboté reste sur main pour l'expérience A2.3. Les journaux Render restent à relever ; le message HTTP 500 ne suffit pas à prouver le détail de l'exception serveur.

Preuves : [PR #12](https://github.com/BLK185/Excuses-as-a-Service/pull/12), [pipeline main](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49581829133), sorties curl du 15 décembre 2026.

## A2.3 — Smoke test avant publication

Prédiction : le job image doit échouer sur GET /excuses/random (HTTP 500), après succès des tests, de Gitleaks et de Trivy. Le smoke test démarre une instance PostgreSQL 16 et l'image excuses:ci sur un réseau Docker isolé, contrôle /health puis /excuses/random avec curl -f. Les conteneurs et le réseau sont supprimés à la fin.

La tentative de push direct sur main a été refusée (GH006 : PR obligatoire, contrôle test requis). La protection est conservée ; l'expérience est réalisée sur la PR #13, commit 2aad46f, avant annulation du patch 04. [Pipeline expérimental](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49583309811). Résultat à constater après exécution du smoke test.

### A2.3 — Résultat expérimental

Pipeline 49583309811, PR #13 : tests, Gitleaks et Trivy réussis. Le smoke test échoue sur GET /excuses/random avec HTTP 500 ; le journal de l'application confirme l'erreur PostgreSQL `function rand() does not exist`. La publication GHCR est ignorée. La prédiction est confirmée. [Preuve GitHub Actions](https://github.com/BLK185/Excuses-as-a-Service/actions/runs/49583309811). La prochaine étape consiste à annuler le patch 04 et à confirmer un smoke test vert.
