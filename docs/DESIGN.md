# Build a Zoo, Steal a Creature: Design Doc

One map, one mode, up to 6 zoos per server. Every number below lives in `src/shared/GameConfig.luau`; that file wins if the two ever disagree.

## Pitch
Find eggs in the wild, hatch charming creatures, tune each enclosure until its residents thrive, and show them off. If you want a thrill, opt in to borrowing challenges: carry a neighbour's creature home for a short guest visit. Borrowed creatures always go back, so nobody ever loses anything.

## Loop
1. **Find** eggs in four wild zones (Meadow, Lagoon, Desert, Frost).
2. **Hatch** them in the incubator.
3. **Build** an enclosure and place the creature.
4. **Tune** Warmth, Greenery and Water. Comfort sets growth speed, final size and income.
5. **Collect** visitor income from the ticket booth.
6. **Upgrade** the zoo and unlock slots and habitats.
7. **Breed** two adults to discover six hybrids.
8. **Exhibit** a creature every few minutes under a weekly theme.
9. **Borrow** (optional), then repeat.

## The strategic choice
A creature raised in its native habitat grows faster and larger. A creature raised mostly in a *foreign* habitat grows slowly but takes on that habitat's look (Verdant, Tidal, Sunkissed or Frosted), which scores higher in exhibitions. Raising a native at 90% comfort or better earns the Radiant look instead.

## Controls
| Action | Touch | Keyboard and mouse | Gamepad |
|---|---|---|---|
| Move, look, jump | Thumbstick, drag, button | WASD, mouse, Space | Sticks, A |
| Interact | Tap the prompt | E | X |
| Open or close the menu | Menu button | M | Y |
| Panels | Tap a tab | Click a tab | D-pad and A |
| Close a panel | Tap X | M or click X | B |
| Go home | Home button | H | D-pad down |

## Progression
- Zoo level 1 to 20 from XP: `100 * (level - 1) ^ 1.9`.
- Slots: 2 at level 1, then a new one at levels 2, 4, 6, 8, 11 and 14 (8 total).
- Habitats: Meadow 1, Lagoon 3, Desert 5, Frost 8.
- Breeding from level 2, borrowing from level 3.
- 18 species: 12 wild and 6 hybrids. Each new one fills the encyclopedia and pays coins and XP.

## Economy
| Item | Number |
|---|---|
| Starting coins | 100 |
| First enclosure | 50, then x2.6 each |
| Base income per second | Common 1, Uncommon 2.2, Rare 5, Epic 9, Legendary 18 |
| Life stage income | Baby x0.6, Juvenile x0.85, Adult x1.2 |
| Comfort income | x0.5 at 0% to x1.5 at 100% |
| First zoo upgrade | 60 to 100, then x1.8 to x2.5 each, 8 to 25 levels |
| Ticket booth cap | 10 minutes of income, upgradable |
| Offline income | 50% for up to 2 hours |
| Exhibition prizes | 6 / 4 / 3 / 2 ribbons |

**Coins** buy progress. **Ribbons** come only from play and buy cosmetics. Neither currency is ever sold for Robux, so eggs are not paid random items. Hatch odds are shown in the encyclopedia anyway.

## Win and lose
There is no fail state for the zoo. Short-term wins are hatches, exhibition ranks and finished challenges. The long-term win is a complete encyclopedia and a top spot on the weekly board. A failed borrowing challenge costs only a cooldown.

## Borrowing rules
- Off by default. You can only borrow, or be borrowed from, while your own switch is on.
- Locked creatures, babies and juveniles can never be borrowed.
- The borrower has 75 seconds to walk home while slowed. The owner can reclaim by reaching them.
- On success the creature appears as a guest for 3 minutes. The owner keeps its income and gets a thank-you payment.
- Nothing about a borrow is written to either save, so a crash or a disconnect cannot move a creature.
- Alone on a server? Professor Pip's mini zoo has a practice creature guarded by a patrolling warden.

## First 10 minutes
| Time | Beat |
|---|---|
| 0:00 | Spawn at your gate. A gold arrow points at a gift egg a few steps away. |
| 0:10 | Pick it up, start the incubator (5 seconds). |
| 0:25 | First hatch reveal. |
| 0:40 | Build a Meadow enclosure and place the creature. Visitors arrive. |
| 1:30 | Collect from the booth, buy the first upgrade. |
| 2:30 | First trip to the Meadow for more eggs. |
| 4:00 | Tune the habitat, first adult. |
| 6:00 | First exhibition. |
| 8:00 | First breeding attempt. |
| 10:00 | Lagoon in sight, borrowing introduced. |

## Monetization
Cosmetic only: building styles, decorations, visitor outfits, display themes and a server-wide confetti parade. Every permanent paid cosmetic can also be earned with ribbons.

## Decisions made without asking
- **"Steal" means borrow.** The brief says temporary and opt-in, so there is no permanent theft.
- **Income is collected at a booth** so there is a reason to walk through your own zoo.
- **Clients draw creatures, eggs, fences and visitors** from small replicated records. The server owns the facts and never pays for the visuals.
- **Rounds of exhibitions run every few minutes**; the theme, points and leaderboard reset weekly.
- **Computer rivals fill empty exhibition places**, so solo players can compete.
- **Music is generated live** from one engine sound, so no audio needs uploading.
