# RE4 Recompile — Over-Shoulder Gameplay Prototype

This repository now contains an original Godot 4 third-person survival-action prototype foundation. The camera, movement, combat, enemy behavior, and touch UI are implemented as reusable systems. The supplied village GLB is loaded by the world scene when Godot imports it successfully.

## Playable systems

- Over-the-shoulder camera with spring-arm collision, camera smoothing, shoulder offset, and aim zoom.
- Keyboard/mouse controls plus a multi-touch mobile HUD.
- Walk, run, strafe, aim, and procedural idle/walk/run/aim animations.
- Pistol firing, hitscan collision, muzzle flash, recoil, magazine/reserve ammo, and reload animation.
- Close-range knife attack.
- Basic enemy chase/attack AI with health and kill counter.
- On-screen health, ammo, and enemy counter.
- Automatically generated static triangle collision for imported village meshes.
- Fallback low-poly village if the imported GLB cannot be loaded.

## Controls

| Action | Keyboard / Mouse | Touch |
|---|---|---|
| Move | WASD / arrows | Left virtual joystick |
| Camera | Mouse drag after click | Drag right side |
| Aim | Right mouse button | AIM |
| Fire | Left mouse button | FIRE |
| Run | Left Shift | RUN |
| Reload | R | RELOAD |
| Knife | F | KNIFE |
| Interact | E | USE |

## Run in Godot

1. Open `project.godot` using Godot 4.3 or later.
2. Allow Godot to import the files under `models/`.
3. Run `scenes/main.tscn` with F6 or press F5 to run the project.
4. To build for Android, install the matching Godot export templates and configure the Android SDK, then create an Android export preset.

The camera follows the player from behind the right shoulder. Hold AIM to tighten the camera distance and field of view. The current character is a procedural placeholder rig so that its animations can be tested before a correctly licensed, rigged character model is added.

## Asset and implementation notes

- `models/re4_village_map.glb` is referenced by `scripts/village_world.gd`; scale and offset are exported there because the supplied GLB's world scale and origin have not been inspected in this environment.
- Static triangle collisions are generated for imported mesh instances at runtime. If the map is too heavy on mobile, disable `generate_mesh_collisions` on the `VillageWorld` node and provide optimized collision meshes instead.
- The other existing GLB assets remain in `models/`; they have not been assumed to be a fully rigged Leon character or a weapon animation set.
- The animations are original procedural Godot animation tracks. No proprietary Resident Evil code, textures, audio, or original character rig has been added.
- The pistol and enemy are simple prototype geometry and can be replaced by assets you have rights to use.

## Current verification status

The source files have been committed to GitHub. Godot is not installed in the editing environment, so an engine import, desktop runtime test, and Android APK build have not yet been verified.
