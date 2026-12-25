# DEAD DISTRICT

A third-person 3D survival game for Android and iOS, built with Flutter, Dart and `flutter_scene`. It contains a campaign of six levels.

## Overview

The city is sealed off and its air is turning toxic. A last boat leaves from the commercial harbour. You cross six districts to reach it, with a flashlight, a pistol, a few first aid kits and a dog named Echo. Every shot and every machine you start attracts the infected.

The game shows no blood or gore, and includes a gentle mode and parental controls.

| | |
| --- | --- |
| Genre | Action, survival, horror, exploration |
| Target audience | Ages 10 to 35, with a gentle mode for younger players |
| Target platforms | Android and iOS, landscape. A web build is used for development and testing |
| Languages | English, with French available in the settings |
| Status | Six playable levels, tested in Chrome. Not yet built or tested on a phone |

## Project Objectives

- Prove that a lit, weather-driven 3D world can run in Flutter without an external game engine.
- Deliver a short, complete campaign in which every level has its own scenery, light and objective.
- Keep the rules of the game independent of rendering, so that they can be tested without a screen.
- Offer three graphics presets, with a target of at least 30 frames per second on a mid-range phone.
- Use only original assets, with no third-party brand or character.

## Features

**Campaign**

| Level | Place | Objective | What changes |
| --- | --- | --- | --- |
| 1 | District 07 | Restart three air purifiers, reach the shelter | Avenue at dusk |
| 2 | North Hospital | Find three fuses, start the generator, get out | Dark corridors that light up again, first runners |
| 3 | Metro, Line 3 | Raise two gates, reach the exit | Deep water, almost no light, a flashlight that runs down |
| 4 | Covered Market | Find three survivors and lead them to the truck | Morning mist, first brutes |
| 5 | Chemical Plant | Close four valves, leave by the north gate | Air that quickly becomes deadly |
| 6 | Commercial Harbour | Light the signal, hold until the boat arrives, board | Night storm, growing waves |

- Levels open one after another, and progress is saved on the device
- City map to choose a level, and a briefing before each mission
- Result screen with time, accuracy and one to three stars: one for finishing, one for time, one for accuracy

**Infected**

| Type | How to recognise it | Behaviour |
| --- | --- | --- |
| Walker | Stands upright, arms ahead | Average speed and strength |
| Runner | Thin, leaning forward | Faster than a walking player, falls after two bullets |
| Brute | Very wide and tall | The slowest and the toughest, with a heavy blow |
| Screamer | Long coat, swollen throat | Weak alone, but its scream calls every infected in the level |
| Blind One | Cloth over the eyes, hands feeling ahead | Sees nothing, hears everything |
| Stalker | Dark hood, bent low | Fast and quiet, flees from the flashlight and from flares |

Blind Ones and Stalkers first appear in the metro, Screamers in the market.

**Stealth**

- Crouching makes steps silent and shortens the distance from which the player is seen
- Hiding in lockers, vehicles, containers and under market stalls. Whoever saw the player go in looks inside, and the horde learns when hiding is used too often or for too long
- Bottles, radios and flares that lure the infected away
- A quick dodge, which slows the world down when it is timed at the last moment
- Thunder covers gunshots, and rain dampens footsteps

**Echo, the dog**

- Growls at an infected coming from behind and shows from which side
- Smells hidden supplies and digs them up
- Runs ahead and barks on command to draw the infected, then needs a rest
- Is never harmed

**Gameplay**

- Third-person camera over the shoulder, with an optional first-person view
- Free movement: the survivor turns and walks or sprints to the left, to the right and back as fast as forward, and keeps facing the target while aiming
- Walking, sprinting with stamina, aiming, shooting, reloading and first aid
- Infected that wander, hear gunshots and machines, see the player, hunt, attack, stagger and fall
- Survivors who hide, follow, can be hurt and can be helped up
- Contamination that rises over time, brings more infected and becomes harmful above 85 %
- Infection vision that reveals the infected, their tracks and hidden supplies, on a limited charge
- Breakable crates, visible supplies and hidden caches

**World**

- Day and night cycle, rain, lightning and thunder
- Flashlight, failing neon signs, street lamps, burning barrels and a rotating harbour signal
- Fog, mist, ash, smoke, sparks, puddles, and lamps that glow in the wet air
- Vegetation, sky and fog that change with the contamination

**Interface**

- Discreet display: health, stamina, ammunition and objective appear when needed, or stay on by choice
- Rotating mini-map with objective, supplies and hunting infected
- Multi-touch controls that can be moved, resized, faded and mirrored for left-handed players
- Keyboard and mouse support
- Main menu, city map, briefing, pause, results, controls help and settings

**Parental control**

- Age question at the first launch, which selects the gentle or the standard mode
- Daily play time limit
- Four-digit PIN that protects the parental section

## Technologies Used

| Technology | Version | Purpose |
| --- | --- | --- |
| Flutter | 3.50 or later | Application framework and interface |
| Dart | 3.14.4 or later | Language |
| `flutter_scene` | 0.25.1 | 3D rendering on Flutter GPU |
| `flutter_scene_soloud` | ^0.3.0 | Music, ambience and positional sound |
| `vector_math` | ^2.4.4 | Vectors and matrices |
| `shared_preferences` | ^2.5.6 | Settings and campaign progress saved on the device |
| `material_ui` | ^1.1.0 | Interface widgets |
| Python with NumPy, SciPy and Pillow | 3.x | Optional: regenerates models, textures, sounds and the logo |

## UI/UX Design

- **Direction:** flat cold black panels, bone-white type, one off-white accent (`#F4F1EE`), red for danger and toxic green for contamination. No gradients in the interface.
- **Type:** Sofia Sans Extra Condensed for titles, Atkinson Hyperlegible Next for texts and digits, chosen because its characters are hard to confuse. No interface text style is set below 14 px.
- **One button system:** a cut corner, at least 50 px high, with an immediate reaction to the finger. The main action of a menu is solid off-white. During play, only Fire is.
- **Original icons:** every icon is drawn in code on the same 24-unit grid.
- **A quiet screen:** the picture carries the information first. Colour drains and edges darken when the survivor is hurt or tired.
- **Thumb reach:** movement on one side, combat on the other. Aiming is a toggle and the firing thumb can keep turning the view.
- **Menus beside the living level:** a solid panel on one side, slow travelling shots on the other.
- **Accessibility:** button size and opacity, left-handed layout, aim assist, inverted vertical look, screen reader labels and visible keyboard focus.

## Project Architecture

The simulation never imports the renderer. The renderer reads the simulation and never changes it. A controller connects both to sound and interface.

```mermaid
flowchart LR
  UI["ui: menus, HUD, touch controls"] --> C["game: GameController"]
  C -->|input, time step| S["sim: rules, AI, weather, camera"]
  C -->|draw| V["scene: district, characters, effects"]
  C -->|events| A["audio: music, ambience, effects"]
  V -->|reads| S
  P["core: settings, quality, strings"] --> C
```

| Layer | Responsibility |
| --- | --- |
| `sim` | Pure Dart. Level layouts, collisions, path-finding, player, infected, survivors, missions, weather |
| `scene` | Builds each level from the same layout data, animates skeletons, lights and particles |
| `audio` | Mixes music beds and plays positional sounds |
| `game` | Game flow, input, transitions and play time |
| `ui` | Flutter widgets |
| `core` | Quality presets, preferences, campaign progress, translations |

The same automatic player is used by the tests to finish every level and, in developer builds, to play the real game.

One breadth-first flow field guides every infected, so path-finding costs the same for one or for fourteen of them.

## Installation

**Requirements**

- Flutter 3.50 or later. `flutter_scene` 0.25.1 does not support Flutter versions older than 3.47.6
- For Android: Android Studio with the Android SDK and NDK
- For iOS: macOS with Xcode
- For the web build: Google Chrome

```bash
cd dead_district
flutter pub get
```

The first build compiles the 3D engine's shaders and can take several minutes. Later builds reuse them.

## Getting Started

Run on a connected phone or an emulator:

```bash
flutter run --release
```

Run in Chrome:

```bash
flutter run -d chrome --release
```

Build the web version:

```bash
flutter build web --release
```

Run the static analysis and the tests:

```bash
flutter analyze
flutter test
```

`flutter test` compiles the sound engine for your computer and needs a C++ compiler (Visual Studio on Windows). Without one, use the runner that replaces sound with a silent stand-in:

```bash
python tool/run_tests.py
```

To use a Flutter version that is not on your `PATH`, pass its path first: `python tool/run_tests.py <path to flutter>`.

**Controls**

| Action | Touch | Keyboard and mouse |
| --- | --- | --- |
| Move | Virtual stick | `W` `A` `S` `D`, `Z` `Q` `S` `D` or arrow keys |
| Look | Drag on the screen | Drag. The left and right arrows also turn the view while walking, and all four aim while aiming |
| Fire | Button | `Space` |
| Aim | Button (toggle) | `Ctrl`, `X` or right mouse button |
| Sprint | Button (toggle) | `Shift` |
| Interact | Button (hold) | `E` (hold) |
| Reload | Button | `R` |
| Heal | Button | `H` |
| Flashlight | Button | `F` |
| Infection vision | Button | `V` |
| Crouch | Button (toggle) | `C` |
| Dodge | Button | `J`, or a movement key twice |
| Throw | Button | `G` |
| Change what is thrown | Slide on the throw button | `T` |
| Make Echo bark | Button | `B` |
| Hide, leave a hiding place | Button | `E` |
| Change camera | Button | `P` |
| Pause | Button | `Esc` |

## Project Structure

```text
dead_district/
├── android/, ios/, web/     Platform shells
├── assets/
│   ├── audio/               Original synthesised sounds (WAV)
│   ├── fonts/               Sofia Sans and Atkinson Hyperlegible, with their licences (OFL)
│   ├── images/              Game logo (PNG)
│   ├── models/              Original characters and pistol (GLB)
│   └── textures/            Original surfaces, signs and sprites (PNG)
├── docs/                    Logo in full size, captures of the running game
├── flutter_scene_generated/ Shaders and models converted by flutter_scene
├── hook/build.dart          Asset build step of flutter_scene
├── lib/
│   ├── audio/               Sound
│   ├── core/                Settings, quality presets, translations
│   ├── game/                Game controller
│   ├── scene/               3D view
│   ├── sim/                 Rules, without any rendering
│   ├── ui/                  Interface
│   └── main.dart
├── test/                    Simulation and interface tests
└── tool/                    Asset generators and test runner (Python)
```

## Configuration

Everything a player can change is in the in-game settings: graphics preset, camera, display mode, language, sensitivity, controls, volumes and parental control.

| File | What it configures |
| --- | --- |
| `lib/core/quality.dart` | The three graphics presets |
| `lib/sim/levels/` | One file per level: layout, supplies, difficulty, light and star goals |
| `lib/sim/player.dart`, `lib/sim/zombie.dart` | Movement, weapon and infected values |
| `pubspec.yaml`, section `hooks` | Lighting features compiled into the shaders |

**Developer build.** `--dart-define=DD_DEV=true` enables test switches in the web address, for example `?autostart&nocrane&nointro&quality=high&hour=22&rain=0.8`, prints the frame rate to the console and maps the digit keys to fixed views. `level=1` to `level=6` picks a level, `open` unlocks all of them, `auto` lets the automatic player play and `speed=3` accelerates it. The `0` key places an infected ahead, and `kind=0` to `kind=5` chooses which. Normal builds ignore all of them.

**Regenerating the assets** is optional, because the results are included:

```bash
pip install numpy scipy pillow
python tool/bake_textures.py
python tool/bake_audio.py
python tool/bake_logo.py
```

`tool/bake_characters.py` rebuilds the models; the names it accepts are listed at the top of the file.

## Screenshots & Preview

Captured from the running game in Chrome.

| Main menu | City map |
| --- | --- |
| ![Main menu beside the district](docs/screenshots/menu.jpg) | ![City map with finished, open and locked levels](docs/screenshots/city-map.jpg) |

| Briefing | End of the campaign |
| --- | --- |
| ![Briefing of the chemical plant](docs/screenshots/briefing.jpg) | ![The boat leaves behind the result screen](docs/screenshots/ending.jpg) |

| 1. District 07 | 2. North Hospital |
| --- | --- |
| ![The hotel crossing at dusk](docs/screenshots/level-1-district.jpg) | ![A dark ward by flashlight](docs/screenshots/level-2-hospital.jpg) |

| 3. Metro, Line 3 | 4. Covered Market |
| --- | --- |
| ![A flooded platform by flashlight](docs/screenshots/level-3-metro.jpg) | ![Stalls under a torn roof in the mist](docs/screenshots/level-4-market.jpg) |

| 5. Chemical Plant | 6. Commercial Harbour |
| --- | --- |
| ![A leaking valve and green air](docs/screenshots/level-5-plant.jpg) | ![The quay at night](docs/screenshots/level-6-harbour.jpg) |

| Walker, runner and brute |
| --- |
| ![The three types of infected around the survivor](docs/screenshots/infected.jpg) |

| Walking to the right |
| --- |
| ![The survivor seen from the side, walking to the right](docs/screenshots/movement.jpg) |

| Echo at heel | Inside a hiding place |
| --- | --- |
| ![The dog beside the survivor](docs/screenshots/echo.jpg) | ![The street seen from a hiding place](docs/screenshots/hiding.jpg) |

| Screamer | Stalker |
| --- | --- |
| ![The Screamer in the avenue](docs/screenshots/screamer.jpg) | ![The Stalker shields its face from the flashlight](docs/screenshots/stalker.jpg) |

## Video Presentation

No video is available yet.

## Performance & Optimization

| | Low | Medium | High |
| --- | --- | --- | --- |
| Rendering scale | 70 % | 100 % | 100 % |
| Infected at once | 7 | 10 | 14 |
| Infected model | Simplified | Full | Full |
| Flashlight shadows | No | Yes | Yes |
| Sun and moon shadows | No | Yes | Yes |
| Bloom | No | Yes | Yes |
| Ambient occlusion | No | No | Yes |
| Screen-space reflections | No | No | Yes |
| Rain, mist and flickering lights | Reduced | Standard | Full |

- The engine lowers the rendering resolution by itself when the frame rate drops below the preset's target.
- Static geometry is merged by material, and each ruin is a separate node so that hidden ones are skipped.
- Infected bodies are recycled, and lighting features the game does not use are left out of the shaders.

**Measured frame rate.** Release web build, Chrome, 1100 × 509 window, laptop with Intel UHD Graphics, display limit removed, 10 to 14 seconds of automatic play per level. The first two seconds after the start of a level are slower and are given apart.

| Level | Medium, after 6 s | Medium, first 2 s | High, after 10 s | High, first 2 s |
| --- | --- | --- | --- | --- |
| 1. District 07 | 76 to 86 | 36 | 47 to 50 | 24 |
| 2. North Hospital | 89 to 97 | 38 | 63 to 68 | 21 |
| 3. Metro, Line 3 | 45 to 64 | 32 | 41 to 43 | 19 |
| 4. Covered Market | 61 to 67 | 28 | 42 to 50 | 18 |
| 5. Chemical Plant | 66 to 77 | 32 | 47 to 54 | 19 |
| 6. Commercial Harbour | 90 to 101 | 44 | 80 to 85 | 24 |

These figures describe one computer. The 30 frames per second target has not been verified on a phone.

**Known limits.** Fog is a distance fog with drifting mist sprites, not a volumetric one. Only the flashlight, the sun and the moon cast shadows; neon signs and fires do not. Wet roads reflect lights and sky on every preset, and nearby objects on High only.

## Responsive Design

- The game is designed for landscape phones and tablets, and respects notches and rounded corners.
- Button positions are computed from the safe area, and scale with the shorter side of the screen.
- Automated tests check that menus, city map, briefings, results and display fit 568 × 320, 740 × 360, 932 × 430 and 1180 × 820, and that no two buttons overlap in right- and left-handed layouts.

## Security

- The game has no account, no server, no advertising, no analytics and no purchase.
- Settings, campaign progress and play time are stored on the device only.
- The parental PIN is stored in the app's local preferences without encryption. It keeps children out of the parental section, but it is not a security credential, so do not reuse a real PIN.

## Future Improvements

- Limited backpack, crafting table, gas mask with filters, and new weapons
- Permanent upgrades, a shelter that grows, and other playable characters
- Bosses, infection that affects the player, a scout drone and a grappling hook
- Barricades, environmental traps, puzzles, vehicles and surprise events
- Side missions, an investigation and several endings
- New areas, endless waves, daily missions, New Game+ and a photo mode
- Online co-operative play

Before release, the Android and iOS builds must be compiled, tested and measured on real phones. So far the game has only been run in Chrome. All models, textures and sounds are original placeholders generated by the scripts in `tool/`, and can be replaced by final artwork.

## Author

Dhia Eddine Saied - Full Stack Developer and UI/UX Designer

* GitHub: [@dhiasaied](https://github.com/dhiasaied)
* LinkedIn: [saied-dhia](https://www.linkedin.com/in/saied-dhia)
* TikTok: [@devdhia](https://www.tiktok.com/@devdhia)

## License

© Dhia Eddine Saied — All Rights Reserved.
