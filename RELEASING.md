# Publier une version

Une version se publie en envoyant sur `main` un changement du fichier `VERSION`. Personne n'a de tag à créer à la main.

## Choisir le numéro

Avancer doucement : après la 1.6.1 (première version publiée) viennent 1.6.2, 1.6.3..., pour les corrections comme pour les nouveautés. On ne passe à 1.7.0 ou 2.0.0 que si l'auteur le demande.

## Ne rien casser chez ceux qui l'utilisent

Le comportement en place reste toujours celui par défaut. Un nouveau réglage part sur une valeur qui ne change rien à ce que voient les joueurs déjà installés : c'est à eux de choisir la nouveauté.

## Pour chaque version

1. Mettre le numéro dans `VERSION` :
   - `1.6.2` → fichier de type Release sur CurseForge ;
   - `1.6.2-beta1` → Beta ; `1.6.2-alpha1` → Alpha.
2. Ajouter en haut de `CHANGELOG.md` une section `## 1.6.2` avec les changements (sans le suffixe beta ou alpha).
3. Envoyer sur `main`.

Le workflow « Publish on merge » vérifie qu'aucun tag de ce nom n'existe, lance les tests, crée le tag, puis démarre le workflow « Release » : construction du zip, envoi sur CurseForge, release GitHub. Un envoi qui ne change pas `VERSION` ne publie rien.

Le numéro affiché en jeu vient du tag : la ligne `## Version: @project-version@` de `Durandal.toc` est remplacée à la construction du zip. Une copie de travail affiche « dev ».

## Réglages faits une fois

Sur GitHub, dans Settings → Secrets and variables → Actions :

1. `CF_PROJECT_ID` : le numéro du projet CurseForge.
2. `CF_API_KEY` : le jeton d'API du compte auteur CurseForge. Il ne s'écrit nulle part ailleurs : ce dépôt est public.

Si l'un des deux manque, rien n'est publié et aucun tag n'est créé.

## Quand le jeu change de version

Mettre à jour `## Interface:` dans `Durandal.toc` (16001 = 1.60.1), puis relancer `sh tests/run_all.sh`.
