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

