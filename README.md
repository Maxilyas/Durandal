# Durandal

A Paladin HUD for **World of Warcraft: Forever** (1.60.x). It reads your talents and lays itself out for the way you play: Holy, Shockadin, Protection or Retribution.

*Un HUD Paladin pour WoW Forever, en français et en anglais. [Lire en français](#en-français).*

> **Early version.** The spells and effects come from the game's own tables, but little of it has been tried in game yet. `/durandal report` gives a text to copy in an issue when something is missing or wrong.

## What it shows

- **Your Seal**, with the time it has left. Orange 5 seconds before the end, red when you fight without one.
- **Your mana**, with a gold mark: the mana to keep for your next heals (3 by default). Attack while you are above it. While you cast, the bar shows what the spell will take; a thin line shows the 5 seconds before mana comes back in full.
- **What to follow**: Judgement on the target, Holy Shield, Light's Vigil, and the stacks of Vengeance, Reckoning, Redoubt or your stored Seals, depending on your talents.
- **Your rotation**, with your best attack that is ready lit, one at a time, and Hammer of Wrath or Exorcism when they can be used.
- **Hammer of Justice** lit when the target casts.
- Control, defence and emergency spells, trinkets, potions, swing timer.
- **Your blessings**, out of combat: your aura, Righteous Fury if you use it, and the blessing *you* gave to each ally, with its time left, and who has Oath of Light. One click gives it, and the mouse over it lists the other choices.
- **In a fight**, the allies you can cleanse, with a click; and if you like, your auras and blessings too.
- **For a tank**, a line that tells when your target attacks an ally, and how many enemies are not on you.
- **With Unsealed Wrath**, the Seal to take next.
- **Before a fight**, an oil or a stone missing on the weapon, and a used trinket to change, with a click too.

Everything can be moved, resized, hidden or sorted in a window that shows the HUD as you change it: `/durandal`.

| Command | |
|---|---|
| `/durandal` or `/dur` | the options |
| `/durandal unlock` | move the HUD with the mouse |
| `/durandal test` | see it in action for 20 seconds |
| `/durandal report` | talents, spells and effects as a text to copy |
| `/durandal diag` | state of the addon in the chat |

## What the game hides

In combat, Forever hides mana, effects and cooldown numbers from addons. Durandal passes hidden values straight to the game's own bars and buttons, which draw them, and counts the Seal from your own casts. It never guesses a hidden value.

## Tests

`sh tests/run_all.sh` runs the addon on a simulated client (Lua 5.1).

## En français

Durandal affiche l'essentiel du Paladin et s'adapte à vos talents : Sacré, Sacré hybride, Protection ou Vindicte.

- **Votre Sceau** et le temps qu'il lui reste : orange 5 secondes avant la fin, rouge si vous combattez sans.
- **Votre mana**, avec un repère doré : ce qu'il faut garder pour vos prochains soins. Attaquez tant que vous êtes au-dessus. Pendant une incantation, la barre montre ce que le sort va coûter.
- **Vos effets à suivre** : Jugement sur la cible, Bouclier sacré, et les charges de vos talents.
- **Votre rotation**, avec votre meilleure attaque prête allumée, une seule à la fois.
- **Vos bénédictions**, hors combat : votre aura, Fureur vertueuse si vous vous en servez, et la bénédiction que *vous* avez mise à chaque allié. Un clic la met, et la souris dessus montre les autres choix. Et qui a Oath of Light.
- **En combat**, les alliés que vous pouvez purifier, au clic ; et si vous voulez, vos auras et bénédictions aussi.
- **Pour un tank**, une ligne prévient quand votre cible attaque un allié, et combien d'ennemis ne sont pas sur vous.
- **Avec Unsealed Wrath**, le prochain Sceau à prendre.

`/durandal` ouvre les réglages, `/durandal report` donne un texte à copier si quelque chose manque.

## Licence

MIT. Durandal is built on [Surin](https://www.curseforge.com/projects/1887200), the Rogue HUD by the same author.
