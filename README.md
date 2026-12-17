# Kill Base

Kill Base is a 2D base defense game built with Godot 4.8 stable and the Compatibility renderer. The P01 preset displays the Giant Crosswalk arena with a fixed seed and a run timer. Move Nao and aim the gold arrow independently. Combat is unavailable.

## Run locally

1. Open the standard Godot 4.8 stable editor.
2. In the Project Manager, import [game/project.godot](game/project.godot) and open the project.
3. Press **F5** to run. Choose **P01 / Giant Crosswalk**. Press **F8** in the editor to stop.

| Action | Keyboard and mouse | Gamepad |
| --- | --- | --- |
| Move | WASD | Left stick |
| Aim | Mouse | Right stick |
| Navigate | ↑ / ↓ | D-pad or left stick |
| Select | Enter | A / Cross |
| Open test menu | Esc | Start / Options |
| Back to arena | Esc | B / Circle |

Release the right stick to keep aiming in the same direction. If your controller disconnects, reconnect and press A / Cross or use WASD to continue with the same Defender.

In solo P01, the test menu pauses the timer. **Restart run** resets the timer and keeps the seed.

The [game/](game/) directory contains the complete Godot project. The external design notes are optional.

## License

[MIT](LICENSE)
