# Durandal – consignes pour Claude

HUD Paladin pour **World of Warcraft: Forever** (client 1.60.x, interface 16001, Lua 5.1). Publié sur CurseForge (projet 1898037). Construit sur Surin, le HUD Voleur du même auteur, dont il partage la structure.

## Travailler avec l'auteur

- Répondre en **français**, simplement. L'auteur joue, teste en jeu et envoie des captures ou des vidéos : les regarder image par image, on y trouve souvent plus que ce qui est décrit.
- Dire clairement ce qui est **testé hors jeu** et ce qui est **vu en jeu**. Un test vert n'est pas une preuve : le client simulé ne connaît que ce qu'on lui a appris.
- L'auteur aime les visuels propres, symétriques, sans surcharge, et accepte les avis francs.
- **Le comportement en place reste toujours celui par défaut.** Une nouveauté qui change ce que voient les joueurs est une option éteinte, ou une valeur « Auto » qui ne change rien.
- **Les numéros de version avancent doucement** : 1.6.2, 1.6.3... (voir `RELEASING.md`).
- **Changer `VERSION` sur `main` publie aussitôt sur CurseForge.** Ne le faire que quand l'auteur demande de publier. Avant cela, lui envoyer un zip d'essai. Jusqu'ici, les changements sont partis directement sur `main`, à sa demande.
- Le dépôt est **public** : ni adresse, ni jeton, ni nom de joueur (texte, captures, tests). Les captures sont cadrées pour n'en montrer aucun.

## Commandes

| | |
|---|---|
| `sh tests/run_all.sh` | tous les tests, en parallèle (15 s ; `lua5.1` et `luac5.1`) |
| `lua5.1 tests/group.lua tests .` | un seul fichier de tests |
| `python3 tests/tools/render_options.py DOSSIER scène...` | dessine la fenêtre ou le HUD sans le jeu, pour juger d'un visuel avant de l'envoyer |
| `python3 publication/source/build.py` | refait le logo et les images de la page CurseForge |

Scène `page-main`, `page-mana`, `page-group-rest`... : la page d'une partie. Scènes `over` (la souris sur une icône : son « x ») et `add` (la page du « + »). Scènes du HUD : `list`, `panel-missing`, `panel-row`, `fight`, `fight-all`, `fight-all-row`. `DURANDAL_ICONS` nomme un dossier d'icônes `<id>.png` (images de `wow.zamimg.com/images/wow/icons/large/<nom>.jpg`) ; à ne pas mettre dans le dépôt.

**Zip d'essai** : `git archive HEAD` dans un dossier `Durandal/`, enlever ce que liste `ignore:` dans `.pkgmeta`, remplacer `@project-version@` dans le `.toc`. Un nouveau fichier `.lua` demande de relancer complètement le jeu ; sinon `/reload` suffit.

## Ce que le jeu interdit, et comment on fait

C'est le cœur de l'addon. À relire avant toute nouveauté.

- **En combat, le jeu cache** mana, vie, auras, temps de recharge et coûts : ce sont des « valeurs secrètes ». Les lire, les comparer ou les calculer provoque une erreur. Passer par les aides de `Core.lua` (`ns.Call`, `ns.Num`, `ns.Bool`, `ns.Plain`, `ns.IsSecret`, `ns.Present`). Restent lisibles : la cible, le temps, les sorts que le joueur lance, l'état de menace.
- **Une valeur secrète se donne telle quelle** à une méthode qui l'accepte (barre, texte, `SetAlphaFromBoolean`). Aucune animation sur un parent d'un cadre dont l'opacité est secrète : il disparaît.
- **Les effets en combat sont dessinés par le jeu** (`AuraContainer`, dans `Auras.lua` : `ns.GameAura`). Ses boutons ne se touchent plus en combat : tout se prépare avant, et on ne change ensuite que l'opacité d'un cadre au-dessus.
  - Filtres utiles : `HELPFUL|PLAYER` (mes effets), `HARMFUL|RAID` (ce que je peux purifier).
  - Un effet néfaste sur un allié ne se choisit pas par identifiant, seulement par filtre.
  - `SetApplicationBar` avec `minApplications` ne montre quelque chose qu'à partir de N charges.
- **Lancer un sort au clic** demande un bouton sécurisé, préparé hors combat, dans un cadre à part placé en coordonnées d'écran (`Click.lua`). Le jeu l'affiche ou le cache lui-même : `[combat] hide; show`, `[combat] show; hide`, `[@party1,exists] show; hide`.
- **Une liste au survol en combat** s'ouvre par les gestionnaires sécurisés du jeu (`SecureHandlerWrapScript`, `RegisterAutoHide`).
- **La bénédiction ou l'aura d'un autre paladin** hors du groupe n'a pas de lanceur : ne compter que `sourceUnit == "player"`.
- **Un sort lancé sur un allié hors de portée part sur le joueur** (option « Auto Self Cast » du jeu). Hors combat, le bouton perd son sort ; en combat, un cadre ordinaire se place devant lui et arrête le clic (`shield`, dans `Click.lua`). La portée d'un allié reste lisible en combat.
- **Judgement exige un Sceau**, et `C_Spell.IsSpellUsable` n'est jamais caché : c'est la preuve, même en combat, qu'un Sceau est là (`ns.SealUp`). Son nom et son temps restant viennent toujours des lancers.
- **Un personnage a un nom de famille.** `UnitName` rend le prénom et le nom séparément, mais le jeu écrit « Prénom Nom » dans `UNIT_SPELLCAST_SENT`. Ne jamais comparer les deux directement (`named`, dans `State.lua`).
- **La largeur du panneau des bénédictions change** : groupe complet d'exemples pendant « Déplacer à la souris », rien quand le joueur est mort. Ce qui se place par rapport à lui passe par `group.KeptLeft()`, jamais par son bord gauche du moment.
- Un changement de disposition demandé en combat attend la fin du combat (`ns.RequestRebuild`).
- En champ de bataille, tout reste caché pendant tout le match, même hors combat.

Le code public de l'interface du jeu répond à la plupart des questions : dépôt `Gethe/wow-ui-source`, branche `forever`. Les sorts, durées et coûts viennent des tables du client (`wago.tools/db2/<Table>/csv?build=1.60.1.71619`), jamais de la mémoire.

## Où sont les choses

- **Socle** : `Core.lua` (réglages par défaut, messages, aides), `Data.lua` (sorts, effets, builds), `Talents.lua` (ce que le personnage connaît), `State.lua` (cible, minuteurs tirés des lancers), `Locale.lua` (anglais et français, à garder en phase).
- **Blocs au-dessus du HUD** (incantation de la cible, aggro) : à leur place ou déplacés, par `ns.BlockPlace` et `ns.PutBlock` (`Layout.lua`).
- **HUD** : `Resource.lua` (Sceau, mana), `Icons.lua`, `Auras.lua`, `CastBar.lua`, `Swing.lua`, `Threat.lua` (aggro), `Swap.lua` (changement de Sceau), `Layout.lua`.
- **Bénédictions** : `Group.lua` (hors combat), `Fight.lua` (en combat, option `groupCombat`), `Cleanse.lua` (purification), `Click.lua` (boutons et listes).
- **Avant un combat** : `Reminders.lua`, `Trinkets.lua`.
- **Réglages** : `Options.lua`, `Preview.lua` (le HUD dessiné dans la fenêtre), `Edit.lua` (à la souris), `Share.lua` (réglages en texte), `Report.lua` (`/durandal report`).

Les lignes du panneau des bénédictions se règlent toutes de la même façon : `ns.db.track[ligne]` vaut `red`, `grey` ou `never`, et `ns.TRACKED` (`Data.lua`) dit ce que chacune accepte. Une nouvelle ligne passe par là. Righteous Fury est grise par défaut, à la demande de l'auteur.

Dans « My HUD » et « Appearance », un réglage est une **carte** : un dessin de ce qu'il change à l'écran, un nom court, et la phrase complète au survol. Les cartes sont dans `Controls.lua` (`C.Cards`, `C.SwitchCard`, `C.DotsCard`...), leurs dessins et leur liste dans `Options.lua` (`PART_CARDS`). L'ordre d'une page, voulu par l'auteur : taille, « Où la mettre », ce qu'elle montre, alertes. La page d'une rangée ne montre que ce qu'elle contient : « x » retire (`takeOut`), « + » ouvre la page d'ajout (`buildAdding`, `Options.lua`), qui propose ce qui est éteint, les autres rangées, puis le reste du grimoire (`ns.OtherSpells`, `Talents.lua`). Bénédictions, auras et Righteous Fury (`row = "none"`) n'y sont pas, à la demande de l'auteur : le panneau les suit. **Aucune page ne doit défiler**, sans être serrée pour autant : `tests/pages.lua` le vérifie, même avec tout à part. Sous l'aperçu, la liste de toutes les parties (`PARTS`, `Options.lua`) : une nouvelle partie s'y ajoute, avec son texte court `CHIP_...`. Dans l'aperçu, ce qui n'existe qu'en combat ou qu'au repos porte `when` (`Preview.lua`) : à la même place, seul ce qui est du moment est dessiné.

Un nouveau réglage se déclare dans `ns.defaults` (`Core.lua`) et doit pouvoir se changer dans la fenêtre : `tests/options.lua` le vérifie. S'il prend une valeur parmi plusieurs, l'ajouter à `CHOICES` dans `Share.lua`.

## Ce qui est vu en jeu, et ce qui ne l'est pas

**Vu en jeu, en Sacré (Shockadin, niveaux 39 et 40), avec un seul allié** : Sceau et alerte rouge, mana et coût du sort en cours, règle des 5 secondes, rotation, panneau des bénédictions au repos et en combat, Oath of Light, liste au survol en combat, purification au clic, fenêtre d'options en cartes (1.6.2), Righteous Fury grise en combat, temps de Forbearance sur les sorts bloqués, en combat et hors combat (1.6.2), panneau qui s'étend vers la gauche en place en combat après un déplacement à la souris (1.6.3), clic sur un allié hors de portée sans effet, Sceau gardé d'un combat à l'autre (1.6.4), page « Appearance » en cartes, liste des parties, incantation de la cible déplacée à la souris (1.6.5), liste des parties sans bulle d'aide, poignées au ras de leur ligne (1.6.6).

**Pas encore confirmé** : « x » et « + » dans la page d'une rangée, bulles d'aide opaques (après la 1.6.6), Hammer of Justice allumé seulement à portée (0.2.5), un allié qui quitte le groupe en combat (0.2.6), rappels d'huile et de bijou, ligne d'aggro déplacée à la souris (1.6.5), groupe complet, raid, champ de bataille.

**Jamais joué** : Protection (aggro, provocation, Holy Shield), Vindicte (Vengeance, changement de Sceau avec Unsealed Wrath), Light's Vigil. Les retours des joueurs arrivent avec le texte de `/durandal report`.

## Limites connues et idées

- **Forbearance** (option `forbearance`, éteinte) est un minuteur tiré des lancers (`State.lua`), corrigé hors combat par ce que montre le jeu. En combat, celle que laisse la Bénédiction de protection d'un autre paladin n'est pas connue, ni celle d'un allié. L'ensemble Justice Battleplate (5 pièces : 10 secondes de moins) n'est pas compté : ses objets ne sont pas encore dans le client (1.60.1.71619).
- Un allié arrivé pendant un combat n'a sa ligne qu'après.
- Hammer of Justice s'allume aussi sur une cible insensible aux étourdissements : le jeu ne le dit pas.
- Idées tirées des guides, à proposer avant de les faire : allumer Holy Light pendant Infusion of Light ; rappeler la bénédiction remplacée par Freedom, Protection ou Sacrifice ; marquer sur la barre de coup le moment où changer de Sceau est trop tard ; signaler Reckoning à 4 charges ; prévenir un non-tank qui garde Righteous Fury en groupe.
