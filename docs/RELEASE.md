# Release guide

## Release checklist
1. Publish the place and set **max players to 6**. There are six plots.
2. Turn on Studio access to API services while testing, using a separate test experience so test saves never mix with live ones.
3. Playtest in Studio: finish the tutorial, stop, play again, and confirm the zoo is back.
4. Listen to each sound on a device. All sounds come from files that ship with Roblox, so nothing needs uploading.
5. Play on a low-end phone for ten minutes in a full server and watch the frame rate (Performance Stats in the Roblox settings menu).
6. Play once with only a gamepad, once with only touch, and once at the largest text size.
7. Fill in the experience questionnaire (maturity rating). There is no violence, no chat feature and no paid random item.
8. Create the passes and products below and paste their IDs into `GameConfig.GamePasses` and `GameConfig.Products`. Until then the Robux buttons stay hidden and ribbon prices work.
9. Make one real test purchase of each product, leave, rejoin, and confirm it was granted once.
10. Check the dates of `GameConfig.Events` and the expiry of `GameConfig.Codes`.
11. Upload the icon, thumbnails and description.
12. Release to friends first, watch the error report for a day, then open to everyone.

### Passes and products
| Key | Type | Suggested Robux | What it unlocks |
|---|---|---|---|
| `ArchitecturePack` | Pass | 199 | Royal Gardens and Grand Glasshouse styles |
| `DecorationPack` | Pass | 149 | Festival Lanterns and Crystal Garden |
| `VisitorWardrobe` | Pass | 99 | Gala Night visitor outfits |
| `StarlightDisplay` | Product | 79 | Starlight signs, kept forever |
| `ConfettiParade` | Product | 25 | A 45-second parade for the whole server |

## Analytics events
Sent by `src/server/Services/Telemetry.luau` from live servers only. They appear under Analytics in the Creator Dashboard.

| Event | Type | Question it answers |
|---|---|---|
| `FindEgg` to `Explore` (8 steps) | Onboarding funnel | Where do new players get stuck? |
| `ZooLevel` | Progression | How far do players get, and where do they slow down? |
| `Coins`, `Ribbons` | Economy | Which sources and sinks matter? Every change carries a reason. |
| `FirstSession`, `SessionStart` | Custom | How many sessions are first visits? |
| `ExhibitionRank` | Custom | Are players entering, and do they win enough? |
| `BorrowStarted`, `BorrowWon`, `BorrowFailed` | Custom | Is borrowing popular, and is it fair? |
| `Purchase_<key>` | Custom | Which cosmetics sell? |
| `Code_<name>` | Custom | Which codes bring people in? |

Targets for the first month: at least 80% of new players finish `Upgrade`, and borrowing wins stay between 40% and 65%.

## Live-ops hooks
All of them are entries in `GameConfig`. Publish, then restart servers from the dashboard.

- **Codes**: `Codes`. Each player redeems a code once. Launch codes: `WELCOMEZOO`, `TINYPAWS`, `FIRSTRIBBON`.
- **Events**: `Events`. Growth Weekend runs every Saturday and Sunday (UTC). Grand Opening is set for 28 December 2026 to 11 January 2027 (UTC), so move it if you launch later.
- **Weekly theme**: `Exhibition.themes` rotates by itself and resets the weekly board.
- **New creatures**: add a species to `Species`. A good rhythm is one creature every two weeks and one code with each update.

## Icon and thumbnail brief
**Style:** bright, rounded and toy-like, with soft daylight. No blood, weapons, frightened animals or fake buttons.

**Icon (512 x 512):** a Clover Bunny peeks out of a cracked, speckled egg held up by a cheering avatar. Purple zoo gate behind, blurred. One subject, large face, thick light outline, no text. It must read at 64 pixels.

**Thumbnails (1920 x 1080):**
1. *Build:* your gate from a low angle with the sign, four different habitats and happy visitors. Text: "BUILD YOUR ZOO".
2. *Borrow:* a player tiptoes away with a smiling Bramble Fox while the owner runs after them, laughing. Text: "BORROW A CREATURE".
3. *Discover:* Sun Lion plus Aurora Bear, an arrow, and a dark silhouette with a question mark. Text: "WHAT WILL YOU BREED?"
4. *Compete:* three creatures on a podium under confetti. No text.

Capture them in the game with the menu closed. Keep text inside the middle 80% and away from the bottom right corner.

## Store description
> **Build a cozy zoo. Hatch adorable creatures. Borrow your neighbour's best one!**
>
> 🥚 Explore four wild zones and find eggs
> 🏡 Build enclosures and tune the warmth, plants and water
> 🎨 Raise creatures in unusual habitats to change how they look
> 💞 Breed pairs to discover six secret hybrids
> 🏆 Enter exhibitions with a new theme every week
> 🤝 Opt in to borrowing challenges. Borrowed creatures always go home, so you never lose one!
>
> Play on phone, tablet, PC or console. Your zoo saves automatically and earns while you are away.
>
> 🎁 Code: WELCOMEZOO

**Genre:** Simulation, Tycoon. **Short pitch:** A cozy zoo tycoon where stealing means borrowing.

## Final checklist
Checked by the automated tests, which run the real scripts in a simulated Roblox. The last column says what a simulator cannot show.

| Check | Result | Evidence | Still to confirm in Studio |
|---|---|---|---|
| Boots with zero errors and warnings | PASS | `session.luau`, strict type check | Sound files load |
| First upgrade within 3 minutes | PASS | `session.luau`: 44 seconds with a scripted player | Pace with a human player |
| Rejoin keeps progress | PASS | `session.luau`, `security.luau` | Real data stores |
| Two players do not interfere | PASS | `session.luau` | None |
| 50x remote spam changes nothing | PASS | `security.luau` | None |
| No memory growth over 10 minutes | PASS | `soak.luau`: 9,105 to 9,090 instances and about 24 MB with six full zoos | Client memory on a phone |
| Stable FPS | PASS for script time only | `profile.luau`: about 0.25 ms of script per frame on a desktop-class CPU | **Real FPS on a phone has not been measured** |

## Best next features, by player impact
1. **Friend visits and co-op care.** Let friends feed and play with your creatures for a shared bonus. It gives players a reason to invite people.
2. **Daily keeper tasks with a streak.** Three small goals a day that pay ribbons, for a clear reason to return.
3. **A fifth habitat, Moonlit Cavern,** with three wild creatures and two hybrids. New discoveries drive returning players.
4. **Creature trading with a two-step confirmation.** It makes rare looks social, once the player base is large enough to support it.
5. **Photo mode.** Pose creatures and hide the menus, so players share pictures of their zoo.
