# Publier une version

Une version se publie en envoyant sur `main` un changement du fichier `VERSION`. Personne n'a de tag à créer à la main.

**Tant que `Durandal.toc` n'a pas de ligne `## X-Curse-Project-ID`, rien n'est publié**, ni sur CurseForge ni dans les releases GitHub.

## Choisir le numéro

Avancer doucement : après la 0.2.6 viennent 0.2.7, 0.2.8..., pour les corrections comme pour les nouveautés. On ne passe à 0.3.0 ou 1.0.0 que si l'auteur le demande.

## Ne rien casser chez ceux qui l'utilisent

Dès la première version publiée, le comportement en place reste toujours celui par défaut. Un nouveau réglage part sur une valeur qui ne change rien à ce que voient les joueurs déjà installés : c'est à eux de choisir la nouveauté.

## Pour chaque version

1. Mettre le numéro dans `VERSION` :
   - `0.3.0` → fichier de type Release sur CurseForge ;
   - `0.3.0-beta1` → Beta ; `0.3.0-alpha1` → Alpha.
2. Ajouter en haut de `CHANGELOG.md` une section `## 0.3.0` avec les changements (sans le suffixe beta ou alpha).
3. Envoyer sur `main`.

Le workflow « Publish on merge » vérifie qu'aucun tag de ce nom n'existe, lance les tests, crée le tag, puis démarre le workflow « Release » : construction du zip, envoi sur CurseForge, release GitHub. Un envoi qui ne change pas `VERSION` ne publie rien.

Le numéro affiché en jeu vient du tag : la ligne `## Version: @project-version@` de `Durandal.toc` est remplacée à la construction du zip. Une copie de travail affiche « dev ».

## Réglages à faire une fois

1. Créer le projet sur CurseForge avec `publication/curseforge-fiche.md`, puis ajouter dans `Durandal.toc` la ligne `## X-Curse-Project-ID: <numéro du projet>`.
2. Sur GitHub : Settings → Secrets and variables → Actions → New repository secret, nommé `CF_API_KEY`, avec le jeton d'API du compte auteur CurseForge. Ce jeton ne s'écrit nulle part ailleurs : ce dépôt est public.

## Quand le jeu change de version

Mettre à jour `## Interface:` dans `Durandal.toc` (16001 = 1.60.1), puis relancer `sh tests/run_all.sh`.
