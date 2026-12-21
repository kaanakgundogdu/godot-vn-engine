<p align="left">
  <img src="readme_files/images/icons/vn_icon_256.png" width="128" alt="VN Engine icon">
</p>

# VN Engine

A small visual novel engine for Godot 4.4. You write the story in plain text
files, set up the game with `.tres` resources and run it inside one scene.

Dialogue, characters, backgrounds, choices, flags, save and load, backlog,
auto and skip, rollback, gallery, endings, flowchart and credits.

<p align="left"><img src="readme_files/images/cover.png" width="800" alt="VN Engine cover"></p>

The plugin doesn't change your project. No autoloads, no project settings,
no main scene change.

The screenshots are from my demo game, its art isn't part of the addon. Backgrounds: "Cozy Cottage" by vanilleblooms (CC BY 4.0). Character: "Free Female Character" by Odyssey Creations.

## What you get

Characters with side images. They move their mouth while they talk and blink.

<p align="left"><img src="readme_files/images/game_cottage.jpg" width="800" alt="a character talking in front of a cottage"></p>

Rain, snow and fog, background zoom and pan, music and ambient sound.

<p align="left"><img src="readme_files/images/game_storm.jpg" width="800" alt="a rainy night scene"></p>

NVL mode for full screen text. Choices can be locked with a hint.

<p align="left"><img src="readme_files/images/game_nvl.jpg" width="800" alt="NVL page with choices"></p>

<p align="left"><img src="readme_files/images/mouth_and_blink.gif" width="640" alt="character talking and blinking"></p>

## The VN Engine tab

The tab makes a new game and runs it. On the Characters page you can see
each character's looks, set the default look and see missing images.

<p align="left"><img src="readme_files/images/editor_characters.png" width="800" alt="Characters page"></p>

The Look page changes the whole UI with one theme.

<p align="left"><img src="readme_files/images/editor_look.png" width="800" alt="Look page"></p>

## Writing and testing

Scenario files get syntax colors in the script editor. Put the cursor on a
line and press **Ctrl+Alt+P**, the game starts from that line.

<p align="left"><img src="readme_files/images/editor_scenario.png" width="800" alt="scenario file in the script editor"></p>

Press **F4** in a game run from the editor to change flags while testing.
**F3** shows the current chapter, line and flags.

<p align="left"><img src="readme_files/images/game_variables.jpg" width="800" alt="variables panel over the game"></p>

## Getting started

**1.** Put the `vn_engine` folder inside your project's `addons/` folder, or install it from the Asset Library.

<p align="left"><img src="readme_files/images/vn_eng_%20(1).png" width="800" alt="addons folder"></p>

**2.** Open **Project > Project Settings**.

<p align="left"><img src="readme_files/images/vn_eng_%20(2).png" width="800" alt="project menu"></p>

**3.** Go to the **Plugins** tab and turn on **VN Engine**.

<p align="left"><img src="readme_files/images/vn_eng_%20(3).png" width="800" alt="plugins tab"></p>

**4.** Open the **VN Engine** tab, pick the sample game and press **Run**.
Or open `addons/vn_engine/sample_game/play_sample_game.tscn` and press **F6**.

## Next steps

To make your own game, read the plugin's own
[README](addons/vn_engine/README.md). It explains the folder layout, the
config files and how to start the engine from code.

## License

MIT, see [LICENSE](LICENSE).
