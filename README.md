# Build a Zoo, Steal a Creature

A cozy Roblox tycoon. Find eggs, hatch creatures, tune their habitats, open your gates to visitors, and take part in opt-in borrowing challenges where nobody ever loses a creature.

The rules and numbers behind the game are in [docs/DESIGN.md](docs/DESIGN.md). Everything needed for launch is in [docs/RELEASE.md](docs/RELEASE.md).

## How to run

### Fastest: open the built place
1. Open the ready-made `BuildAZoo.rbxl` you were sent, or build it as shown below, in Roblox Studio (File, Open from File).
2. Press F5 to play.

Without a published place, Studio cannot reach data stores. The game says so in the output and keeps progress in memory until you press Stop.

### From source with Rojo
1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder.
2. Run `rojo build -o BuildAZoo.rbxl` and open the file in Studio.
3. For live editing, run `rojo plugin install` once, then `rojo serve`. In Studio, open the Rojo plugin and press Connect.

### Test saving and two players
1. In Studio, choose File, Publish to Roblox, and create a new private experience.
2. Turn on Studio access to API services in the experience's security settings.
3. Play, earn something, stop, and play again. Your zoo returns.
4. In the Test tab, start a local server with 2 players to try borrowing and exhibitions together.

### Automated checks
The tests run the real game scripts inside a small simulated Roblox, so they need no Studio.

```sh
mkdir -p .tools
curl -L -o .tools/globalTypes.d.luau https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau

rojo sourcemap -o sourcemap.json --include-non-scripts
luau-lsp analyze --definitions=@roblox=.tools/globalTypes.d.luau --sourcemap=sourcemap.json --base-luaurc=.luaurc src

lune run tests/session.luau    # boot, first upgrade, rejoin, two players, every panel
lune run tests/rules.luau      # growth, comfort, economy and breeding rules
lune run tests/security.luau   # spam, forged requests, saves, receipts, borrowing
lune run tests/pacing.luau     # a bot plays two hours and reports the pace
lune run tests/soak.luau       # six full zoos for ten minutes, watching for leaks
lune run tests/profile.luau    # script time per server second and client frame
```

The simulator cannot measure rendering. Check FPS and sound on a real phone.

## How to extend

Open [src/shared/GameConfig.luau](src/shared/GameConfig.luau). It is the one place for all content and every number.

| To add | Add one entry to | Notes |
|---|---|---|
| A creature | `Species` | Pick a biome, rarity, ideal climate and look. The model, encyclopedia page and hatch odds follow. Weight 0 makes it breeding only. |
| A hybrid | `Species` and `Breeding.recipes` | Name two parents, the child and a clue. |
| A rarity | `Rarities` | Give it its own symbol so it never relies on colour alone. |
| A zoo upgrade tier | `Upgrades` (`maxLevel`) | Costs and effects follow from the growth numbers. |
| More zoo levels | `Levels.max` and `Levels.slotUnlocks` | Plots have room for 8 enclosures. |
| A cosmetic | `Cosmetics` | Give it a ribbon price. Add a `gamePass` key only for looks. |
| A code | `Codes` | `expires = 0` never expires. |
| A live event | `Events` | Weekly by weekday, or between two UTC times. |
| An exhibition theme | `Exhibition.themes` | One theme runs each week, in order. |
| A tougher warden | `Warden` | Speed, sight and leash of the practice guard. |

Never rename a key that players may have saved. If saved data must change shape, raise the version in `src/server/Data/ProfileSchema.luau` and add a migration step there.

## Layout

| Folder | What lives there |
|---|---|
| `src/shared` | Config, types, the request schema, and pure rules used by both sides |
| `src/server` | Saves, request checks, world state and all game decisions |
| `src/client` | Drawing, sound, camera and menus. It can only ask, never decide. |
| `tests` | The simulator and the checks above |
