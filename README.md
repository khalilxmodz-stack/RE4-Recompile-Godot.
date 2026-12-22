# Resident Evil 4 — Leon Village Prototype

A third-person survival-action prototype built with Godot 4.3 and the imported village environment.

## Imported player model

- The player now instantiates the actual Leon coat model stored at `models/pc_computer_-_resident_evil_4_-_leon_coat.glb`.
- The source asset is Z-up and is converted to Godot's Y-up orientation, then scaled to a human-sized character.
- This GLB contains static meshes only: it has no skeleton, skin weights, or animation clips. The prototype adds subtle full-body movement/bobbing; it does not claim to provide skeletal limb animation.
- The pistol and knife remain available as separate gameplay attachments.

### Leon model attribution

"PC Computer - Resident Evil 4 - Leon Coat" by s.c animaciones, licensed under Creative Commons Attribution 4.0 (CC BY 4.0).
Source: https://sketchfab.com/3d-models/pc-computer-resident-evil-4-leon-coat-ce2af36c8a964f1aa179493843bc8802

## Village and player spawn

- The imported village scene has a root translation of approximately (51.9, -6.3, -88.3). The world script applies the inverse offset so the playable village is centered around the gameplay origin.
- Player and enemies now spawn inside the recentered map.
- A broad fallback ground collider covers the playable village footprint, while imported mesh collisions are generated at runtime.

## Combat

- Third-person camera and shoulder aiming.
- Camera-reticle hitscan pistol fire.
- Independent head and body hit areas on enemies.
- Reload timing, magazine/reserve ammunition, muzzle flash, and camera recoil.
- Short-range knife attack.
- Enemy hit reactions, knockback, and death handling.

## Camera and mobile controls

- Right-shoulder third-person camera with smoothing, collision, and aim zoom.
- Touch drag on the right half of the display rotates the camera.
- Virtual joystick and FIRE / AIM / RELOAD / KNIFE / RUN / USE touch buttons.
- Android is configured for landscape gameplay and immersive display.

## Controls

| Action | Keyboard / Mouse | Touch |
|---|---|---|
| Move | WASD / arrows | Left virtual joystick |
| Camera | Mouse movement after click | Drag right side |
| Aim | Right mouse button | AIM |
| Fire | Left mouse button | FIRE |
| Run | Left Shift | RUN |
| Reload | R | RELOAD |
| Knife | F | KNIFE |
| Interact | E | USE |

## Android 32-bit export

The repository includes an Android ARMv7 export preset and a GitHub Actions job that installs the matching Godot 4.3 export templates and Android SDK, then exports a debug APK with armeabi-v7a enabled and arm64-v8a disabled. A successful build is uploaded as the RE4-Android-ARMv7 workflow artifact.

The APK is a debug build for testing. A release build for distribution needs a private signing key and release signing configuration.

## Performance notes

- GL Compatibility renderer for broad Android support.
- 960×540 internal viewport and a 60 FPS cap.
- No real-time shadows on the main directional light.
- Imported village mesh collisions and character mesh still need device profiling.

## Build and validation

- Open `project.godot` with Godot 4.3.
- Run with F5.
- GitHub Actions validates resource imports and main-scene loading before attempting the Android ARMv7 export.

No runtime test on a physical Android device has been performed as part of these source changes.
