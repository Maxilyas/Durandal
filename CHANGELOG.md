# Changelog

## 1.6.7

- The page of a row (rotation, utility, trinkets and consumables, effects) now shows what is in it, and nothing else: no more grey icons.
  - The mouse over an icon shows an "x": a click removes it from the HUD.
  - "+", after the last icon, adds one: what is in no row comes first, then the other rows, then the rest of your spellbook. An ability is in one row at a time: added here, it leaves the other one. Until now this took the mouse mode, or the number of the spell.
  - Blessings, auras and Righteous Fury are not offered there: the blessings panel already follows them.
  - Your HUD itself does not change until you click.
- The tooltips of the settings window are opaque: the page no longer shows through their text.

## 1.6.6

- The mouse over the list of the parts, in `/durandal`, no longer opens a tooltip that covers the buttons beside it: the name shows above the drawing, and the part lights up in it.
- While moving with the mouse, the handle of a short row beside the HUD stays just above its icons. It could float well above them.

## 1.6.5

- The Appearance page is made of cards too. The colours, the opacity at rest and in a fight, when the HUD shows, the countdown and the key bindings are each shown on a little HUD with your own spells. Everything fits without scrolling. No setting changes.
- A list of all the parts under the drawing of `/durandal`: any of them opens in one click, even switched off or covered by another one. A part opens in the moment it is there: the reminders at rest, the target's cast in a fight.
- The target's cast and the aggro line can be moved: "Move with the mouse", then drag them, or their page in `/durandal`. Wheel: size. Right-click: back above the HUD, where they stay unless you move them.
- While moving with the mouse, the handles of blocks at the same place no longer cover each other.
- The drawing no longer piles up what is never there together: the target's cast, the aggro and cleansing are for fights, the reminders and the blessings for the time between them. At the same place, only those of the moment you look at are drawn.

## 1.6.4

- A blessing clicked for an ally who is out of range, dead or offline no longer goes on you: nothing is cast, and the game's "Out of range" message says why. The same for the lists, Oath of Light and cleansing, in a fight or not. The game did it by itself, with its "Auto Self Cast" option.
- "No Seal" could show during a whole fight while your Seal was up, when the fight started right after you cast it or right after another one. Durandal now also relies on Judgement, which the game only allows with a Seal.

## 1.6.3

- With the auras and blessings kept on screen in a fight, a panel that grows to the left moved aside during fights once it had been moved with the mouse, until the next /reload. It stays in its place.

## 1.6.2

- Righteous Fury is no longer red when it is missing, for anyone, tanks included: it is grey. To be warned in red again: `/durandal`, click the blessings panel, then its card under "What to follow". If you had chosen "Always" or "Never", nothing changes for you.
- The same choice for your aura, Oath of Light and your blessings, one card each: "Alert" (red when it is missing), "Quiet" (grey) or "Hidden" (no line at all; blessings always have theirs). They stay on "Alert" unless you change them.
- The settings window shows what each setting does: a card with the icon lit as in a fight, or the mana bar with the mark it adds, instead of a sentence beside a switch. "Where to put it" has drawings of the real places: the blessings panel is right of the mana bar, the reminders left of it. The window is a little larger, and no page of "My HUD" needs scrolling any more.
- The size slider of a page opened for the first time could be drawn without its knob.
- New option, off by default: the time left on Forbearance, on the spells it blocks (Divine Shield, Divine Protection, Templar's Bulwark, Blessing of Protection), with a red edge. In a fight it is counted from your own casts: the one another paladin leaves on you only shows once the fight is over. `/durandal`, click the utility row, "Warn me".

## 1.6.1

First public version.

- Your Seal, your mana with what to keep for your heals, your cooldowns, your next hit and the effects of your talents, right under your character.
- Your aura, Righteous Fury, Oath of Light and the blessing you gave to each ally, in one panel: one click gives it, the mouse over it lists the others. In a fight too, if you keep the panel on screen.
- Cleansing: in a fight, what you can remove shows on the ally who has it, one click removes it.
- Your best attack lit when it is ready, Hammer of Justice when it can stop a cast, a red bar when you fight without a Seal.
- For a tank, a line that tells when your target attacks an ally. With Unsealed Wrath, the Seal to take next.
- Played in game as Holy. Protection and Retribution come from the game's data and the guides: `/durandal report` gives a text to paste if something is wrong.

## 0.2.6

- With the auras and blessings kept on screen in a fight, an ally who leaves the group goes from the panel at once. Their place stayed there in red, without a name, until the end of the fight. The ones who change places in the group are named again, and Oath of Light stays with the one who has it.

## 0.2.5

- Hammer of Justice only lights up during the target's cast when that target is within reach. The colour of the cast bar and the sound follow the same rule: red means that you can stop it now.

## 0.2.4

- With the auras and blessings kept on screen in a fight, the mouse over one of them lists the others, as out of combat: another blessing for that ally, another aura, someone else for Oath of Light. One click gives it. The lists are made ready before the fight, and the game itself opens them: someone who joins during a fight has theirs after it.

## 0.2.3

- The icons to cleanse with are darkened in their own colours: in grey, they looked like empty squares.
- With the panel as a row, "Aura" and "Fury" are written in full instead of a cut name, and "Oath" stands under the one who has Oath of Light.
- Out of a fight, the mana bar is fully readable while you cast, to see what the spell takes. A hidden HUD stays hidden.

## 0.2.2

- Cleansing has its own page in `/durandal`: show "In combat" and click it, or use the button of the blessings panel. On or off, in the HUD, or as a row or a column of its own with its size and its place.
- With the auras and blessings kept on screen in a fight, the icon to cleanse with stands beside each ally, always visible. It used to be hidden behind the blessing until there was something to remove. A click on the blessing gives it, a click on the other icon cleanses.
- The auras and blessings look the same in a fight and out of it: no cooldown sweep, the same time in the same corner.

## 0.2.1

Blessings panel:

- What is active stands out: gold edge, and a green tick on an aura. What is missing is red. Righteous Fury has its line as soon as you know it: lit when it is up, grey when it is not, red only for a tank or if you use it.
- Each line says who it is about: the class in a corner of the icon, and the name, also when the panel is a row (under the icons).
- Oath of Light has its own line: who has it, you included, and the time left. It was only looked for on your allies before. Mouse over to choose someone else; it can be switched off.
- In a fight, the place of the panel shows which allies can be cleansed: the game draws the effect, one click removes it. An option (off) keeps the auras and blessings on screen instead, red once they are gone.

New:

- Protection: in a group, a line above the HUD tells when your target attacks an ally, when you are about to lose it, and how many other enemies are not on you. The taunt lights up in red. Nothing shows when all is well.
- Retribution with Unsealed Wrath (level 40): the Seal to take next lights up left of the Seal bar, after 3 Echoes, then once they are released.
- A row or a column that stands on its own can go on towards the right or towards the left when icons are added. On "Auto", nothing changes.

## 0.2.0

- Blessings panel, right of the HUD and out of combat: your aura, Righteous Fury if you use it, you, and each ally of your group with the blessing **you** gave them and its time left. Click to give it, mouse over to choose another one. The choice is remembered for each ally, and for each class.
- Oath of Light: a small icon on each ally's line shows who has it, and gives it.
- The spell you are casting shows on the mana bar what it will take, and where you will land.
- Racial abilities with the utilities: Will to Survive, Stoneform, Will of the Forsaken. Perception and Cannibalize can be ticked.
- A thin line under the mana shows the 5 seconds before it comes back in full.
- The attack lit up is the first one ready for your build, one at a time: Holy Shield then Holy Strike for a tank, Judgement then Holy Strike for Retribution, Holy Shock for Holy. Judgement says TAUNT while Seal of Fury is up.
- The Judgement tile only shows for who judges with a Seal that leaves something on the target. Light's Vigil stays until Holy Shock goes to the ally who has it.
- The reminder for unused big cooldowns is gone: guides hold them on purpose.
- A blessing or an aura from another paladin no longer counts as yours. A permanent enchantment is no longer taken for an oil.
- Moving an icon onto another one of the same row makes them change places; between two icons, it goes in between. A gold mark shows which before you let go.
## 0.1.0

- First version, for trial: Seal, mana with a healing reserve, effects to follow, rotation, utility, trinkets and potions, swing timer, target's cast, reminders before a fight.
- Six ways to play recognised from the talents: Light's Vigil, Shockadin, Protection, Unsealed Wrath, Retribution, and levelling.
- `/durandal report`: talents, spells and effects as a text to copy.
