![Durandal](publication/images/top.jpg)

# Durandal – HUD Paladin pour WoW Forever

**[Télécharger sur CurseForge](https://www.curseforge.com/projects/1898037)** · *[Read in English](README.md)*

**Frappez et soignez sans quitter le combat des yeux.** Durandal met tout votre paladin juste sous votre personnage : votre Sceau, votre mana avec ce qu'il faut garder pour soigner, vos recharges, vos bénédictions, et une lueur quand il y a quelque chose à faire.

Installez, connectez-vous, jouez. Il lit vos talents et se règle tout seul. Rien à importer, rien à programmer.

![Durandal en combat](publication/images/combat.gif)

## 🎯 Il vous dit quand agir

- 🔴 **Pas de Sceau en combat ?** Sa barre passe au rouge. Elle est orange 5 secondes avant la fin.
- 🟡 **Votre meilleure attaque** s'allume en doré dès que vous pouvez la lancer, une seule à la fois, selon votre build.
- 🔴 **Hammer of Justice** s'allume en rouge quand la cible incante un sort que vous pouvez arrêter, à portée.
- 🔵 **Votre mana** porte un repère doré : ce qu'il faut garder pour vos prochains soins. Au-dessus, attaquez.
- 🩹 **Vous incantez ?** La barre montre ce que le sort va coûter, avant de le dépenser.

Le reste du temps, il se fait discret.

![Alertes](publication/images/alerts.jpg)

## ✨ Vos bénédictions à un clic

![Le panneau des bénédictions](publication/images/blessings.jpg)

- **Qui a votre bénédiction**, et pour combien de temps. Seulement la vôtre : celles d'un autre paladin ne comptent pas.
- **Un clic** la donne. **La souris dessus** montre les autres.
- Votre **aura**, **Righteous Fury** et **Oath of Light** sont au même endroit.
- **Purification** : en combat, ce que vous pouvez enlever s'affiche sur l'allié touché. Un clic l'enlève.
- Une option garde tout le panneau à l'écran pendant le combat.

## 👀 Tout d'un coup d'œil

![Ce que montre le HUD](publication/images/look.jpg)

- Votre Sceau, votre mana, votre prochain coup, et les 5 secondes avant que le mana revienne à plein
- Le Jugement sur la cible, Holy Shield, Light's Vigil, Infusion of Light, et les charges de Vengeance, Reckoning, Redoubt ou de vos Sceaux accumulés
- Vos recharges, vos buffs actifs, vos étourdissements sur la cible, vos raciaux
- Bijoux, potions, runes et bandages, avec le nombre restant
- Avant le combat : une huile ou une pierre qui manque sur l'arme, un bijou utilisé à changer, en un clic
- Vos raccourcis clavier sur les icônes, lus sur vos barres d'action

## 🛡️ Il connaît votre build

![Builds](publication/images/builds.jpg)

- **Sacré** : Shockadin, ou Light's Vigil. Le mana à garder passe en premier.
- **Protection** : Holy Shield d'abord, un Jugement qui dit quand il provoque, et en groupe une ligne qui prévient quand votre cible attaque un allié.
- **Vindicte** : Vengeance, ou Unsealed Wrath avec le prochain Sceau à prendre.

Changez de talents, le HUD suit. Encore en leveling ? Seuls les sorts que vous connaissez s'affichent.

## 🖱️ Cliquez sur votre HUD pour le régler

Tapez `/durandal`. Votre HUD est dessiné dans la fenêtre : cliquez sur une partie, et sa taille, sa place, ses icônes et ses alertes s'ouvrent à côté.

![La fenêtre d'options](publication/images/click.jpg)

- **Trois modèles pour commencer** : Essentiel, Équilibré ou Complet
- **Chaque partie où vous voulez** : dans le HUD, ou à part, en ligne ou en colonne
- **À votre goût** : taille, largeur, opacité, couleurs, surbrillances
- **Vos réglages dans un texte**, à copier sur un autre paladin
- En français et en anglais

## ⌨️ Commandes

- `/durandal` ou `/dur` : options
- `/durandal unlock` : déplacer le HUD et ses icônes à la souris
- `/durandal test` : le voir bouger pendant 20 secondes, sans combat
- `/durandal report` : un texte à copier pour un rapport de bug

## 💡 Bon à savoir

- Paladin uniquement. Sur vos autres personnages, il ne fait rien.
- En combat, WoW Forever cache aux addons le mana, les auras et les temps de recharge. Durandal laisse le jeu les dessiner lui-même, et compte la durée de votre Sceau à partir de vos propres lancers.
- Un changement fait en combat est appliqué à la fin du combat.
- Pas de chiffres sur les icônes de recharge ? Activez « Afficher les chiffres des temps de recharge » dans les options du jeu (Barres d'action).

## 💬 Il est jeune, et il a besoin de vous

Durandal est tout nouveau. Il est joué en jeu en **Sacré**. **Protection** et **Vindicte** sont construits à partir des données du jeu et des guides : si vous les jouez, dites-moi ce qui est faux ou ce qui manque. Tapez `/durandal report` et collez le texte dans [un rapport](https://github.com/Maxilyas/Durandal/issues/new/choose).

## 🔧 Pour les développeurs

- `sh tests/run_all.sh` lance l'addon sur un client simulé (Lua 5.1). Les tests tournent aussi à chaque envoi.
- Les sorts, effets et durées viennent des tables du client (build 1.60.1). Ils sont dans `Data.lua`.
- `python3 tests/tools/render_options.py DOSSIER` dessine la fenêtre d'options et le HUD sans le jeu.
- Un bug ? [Ouvrez un rapport](https://github.com/Maxilyas/Durandal/issues/new/choose) avec le texte de `/durandal report`.

## Licence

MIT. Durandal est construit sur [Surin](https://www.curseforge.com/projects/1887200), le HUD Voleur du même auteur.
