![Durandal](publication/images/top.jpg)

# Durandal – Paladin HUD for WoW Forever

**[Download on CurseForge](https://www.curseforge.com/projects/1898037)** · *[Lire en français](README.fr.md)*

**Strike and heal without losing sight of the fight.** Durandal puts your whole paladin right under your character: your Seal, your mana with what to keep for your heals, your cooldowns, your blessings, and a glow when there is something to do.

Install it, log in, play. It reads your talents and sets itself up. Nothing to import, nothing to script.

![Durandal in a fight](publication/images/combat.gif)

## 🎯 It tells you when to act

- 🔴 **No Seal in a fight?** Its bar turns red. It turns orange 5 seconds before the end.
- 🟡 **Your best attack** lights up in gold as soon as you can press it, one at a time, from your build.
- 🔴 **Hammer of Justice** lights up in red when your target casts something you can stop, within reach.
- 🔵 **Your mana** carries a gold mark: what to keep for your next heals. Above it, attack.
- 🩹 **Casting?** The bar shows what the spell will take, before you spend it.

The rest of the time, it stays quiet.

![Alerts](publication/images/alerts.jpg)

## ✨ Your blessings, one click away

![The blessings panel](publication/images/blessings.jpg)

- **Who has your blessing**, and for how long. Only yours: the ones of another paladin do not count.
- **One click** gives it. **The mouse over it** lists the others.
- Your **aura**, **Righteous Fury** and **Oath of Light** are in the same place.
- **Cleansing**: in a fight, what you can remove shows on the ally who has it. One click removes it.
- An option keeps the whole panel on screen during the fight.

## 👀 Everything in one look

![What the HUD shows](publication/images/look.jpg)

- Your Seal, your mana, your next hit, and the 5 seconds before mana comes back in full
- Judgement on the target, Holy Shield, Light's Vigil, Infusion of Light, and the stacks of Vengeance, Reckoning, Redoubt or your stored Seals
- Your cooldowns, your active buffs, your stuns on the target, your racial abilities
- Trinkets, potions, runes and bandages, with how many you have left
- Before a fight: an oil or a stone missing on your weapon, a used trinket to change, with one click
- Your key bindings on the icons, read from your own action bars

## 🛡️ It knows your build

![Builds](publication/images/builds.jpg)

- **Holy**: Shockadin, or Light's Vigil. The mana to keep comes first.
- **Protection**: Holy Shield first, Judgement that says when it taunts, and in a group a line that tells when your target attacks an ally.
- **Retribution**: Vengeance, or Unsealed Wrath with the Seal to take next.

Change your talents and the HUD follows. Still levelling? Only the spells you know are shown.

## 🖱️ Click your HUD to set it up

Type `/durandal`. Your HUD is drawn in the window: click a part of it, and its size, its place, its icons and its alerts open beside it.

![The options window](publication/images/click.jpg)

- **Three models to start from**: Essential, Balanced or Complete
- **"×" removes** an icon, **"+" adds** any other to the row you want, even from the rest of your spellbook
- **Any part, anywhere**: in the HUD, or on its own as a row or a column
- **Your look**: size, width, opacity, colours, highlights
- **Your settings in one text**, to copy to another paladin
- In English and in French

## ⌨️ Commands

- `/durandal` or `/dur`: options
- `/durandal unlock`: move the HUD and its icons with the mouse
- `/durandal test`: see it move for 20 seconds, without a fight
- `/durandal report`: a text to copy for a bug report

## 💡 Good to know

- Paladin only. On your other characters, it does nothing.
- In combat, WoW Forever hides mana, auras and cooldown times from addons. Durandal lets the game draw them itself, and counts your Seal from your own casts.
- A change made in combat is applied when the fight ends.
- No numbers on the cooldown icons? Turn on "Show Numbers for Cooldowns" in the game's Action Bars options.

## 💬 Young, and it needs you

Durandal is new. It is played in game as **Holy**. **Protection** and **Retribution** are built from the game's own data and from the guides: if you play them, tell me what is wrong or missing. Type `/durandal report` and paste the text in [an issue](https://github.com/Maxilyas/Durandal/issues/new/choose).

## 🔧 For developers

- `sh tests/run_all.sh` runs the addon on a simulated client (Lua 5.1). It also runs on every push.
- Spells, effects and durations come from the client's own tables (build 1.60.1). They are in `Data.lua`.
- `python3 tests/tools/render_options.py OUT_DIR` draws the options window and the HUD without the game.
- A bug? [Open an issue](https://github.com/Maxilyas/Durandal/issues/new/choose) with the text of `/durandal report`.

## Licence

MIT. Durandal is built on [Surin](https://www.curseforge.com/projects/1887200), the rogue HUD by the same author.
