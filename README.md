# RE4 Recompile — Skeletal Gameplay Prototype

An original third-person survival-action prototype built with Godot 4.3. The player controller now uses a procedural Skeleton3D rig and bone attachments so a properly licensed weighted character mesh can be connected later.

## Player rig and weapon

- Runtime Skeleton3D with Root, Hips, Spine, Chest, Neck, Head, shoulder, upper/lower arm, hand, thigh, calf, and foot bones.
- BoneAttachment3D nodes attach the low-poly character parts to their bones.
- Pistol and knife attach to the Hand_R bone through RightHandWeaponAttachment.
- Smooth pose blending for idle, walk, run, aim, aim-walk, fire, reload, and knife attack.
- The current body is made from simple low-poly primitives attached to bones. It is a bone-attachment rig prototype, not a skinned/deforming Leon mesh; a weighted character GLB with a compatible armature is still needed for production-quality deformation.

## Combat

- Camera-reticle hitscan pistol fire.
- Independent head and body hit areas on enemies.
- Configurable headshot damage multiplier.
- Hit knockback, hit reaction, falling death animation, and delayed cleanup.
- Reload timing, magazine/reserve ammunition, muzzle flash, and camera recoil.
- Short-range knife attack.

## Camera and mobile controls

- Right-shoulder third-person camera using a SpringArm3D, smoothing, collision, and aim zoom.
- Touch drag on the right half of the display rotates the camera.
- Crosshair is visible only while aiming.
- Virtual joystick and FIRE / AIM / RELOAD / KNIFE / RUN / USE touch buttons.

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
- 960×540 internal viewport and a 60 FPS cap to reduce baseline rendering load.
- No real-time shadows on the main directional light.
- The imported village mesh still needs device profiling and optimized collision meshes for low-end phones.

## Build and validation

- Open project.godot with Godot 4.3.
- Run with F5.
- GitHub Actions validates resource imports and main-scene loading before attempting the Android ARMv7 export.

No runtime test on a physical Android device has been performed as part of these source changes.
