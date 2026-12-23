# Durandal

A Paladin HUD for **World of Warcraft: Forever** (1.60.x). It reads your talents and lays itself out for the way you play: Holy, Shockadin, Protection or Retribution.

*Un HUD Paladin pour WoW Forever, en français et en anglais. [Lire en français](#en-français).*

> **Early version.** The spells and effects come from the game's own tables, but little of it has been tried in game yet. `/durandal report` gives a text to copy in an issue when something is missing or wrong.

## What it shows

- **Your Seal**, with the time it has left. Orange 5 seconds before the end, red when you fight without one.
- **Your mana**, with a gold mark: the mana to keep for your next heals (3 by default). Attack while you are above it.
- **What to follow**: Judgement on the target, Holy Shield, Light's Vigil, and the stacks of Vengeance, Reckoning, Redoubt or your stored Seals, depending on your talents.
- **Your rotation**, with your main attack lit when it is ready, and Hammer of Wrath or Exorcism when they can be used.
- **Hammer of Justice** lit when the target casts.
- Control, defence and emergency spells, trinkets, potions, swing timer.
- **Before a fight**, what you are missing: a blessing, an aura, Righteous Fury for a tank, an oil on the weapon. One click does it, and the mouse over it lists the other choices.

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
- **Votre mana**, avec un repère doré : ce qu'il faut garder pour vos prochains soins. Attaquez tant que vous êtes au-dessus.
- **Vos effets à suivre** : Jugement sur la cible, Bouclier sacré, et les charges de vos talents.
- **Votre rotation**, avec votre attaque principale allumée quand elle est prête.
- **Avant le combat**, ce qui vous manque : bénédiction, aura, Fureur vertueuse pour un tank, huile sur l'arme. Un clic suffit, et la souris dessus montre les autres choix.

`/durandal` ouvre les réglages, `/durandal report` donne un texte à copier si quelque chose manque.

## Licence

MIT. Durandal is built on [Surin](https://www.curseforge.com/projects/1887200), the Rogue HUD by the same author.
