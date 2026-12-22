# RE4 Recompile — Godot Mobile Prototype

A small Godot 4 project foundation has been added to the repository. The first development step focuses on a reusable third-person controller and multi-touch controls.

## Included in this commit

- Godot 4 project configuration using the **GL Compatibility** renderer.
- A runnable test scene with a basic ground, player capsule, camera, and lighting.
- Desktop movement with **WASD / arrow keys** and mouse camera look.
- Mobile left-side virtual joystick for movement.
- Right-side drag area for camera look.
- On-screen **Fire**, **Aim**, **Reload**, **Knife**, and **Use** buttons.
- Touch buttons feed the same Godot InputMap actions as keyboard/mouse controls.
- The existing files in `models/` are preserved.

## Run the project

1. Install Godot 4.3 or newer.
2. Open this repository's `project.godot` in Godot.
3. Press **F6** or **F5** to run the test scene.
4. For Android, configure the Android SDK and export templates in Godot, then create an Android export preset.

The touch overlay is shown automatically on mobile/touchscreen devices. Set `force_show` on the `TouchControls` node to preview it on a desktop.

## Current limitations

This is a controller and project scaffold, **not a completed Resident Evil 4 recompile**. The repository did not previously contain a Godot project, player scene, or gameplay scripts. The supplied GLB files remain in `models/`, but they are not yet placed in the test scene because their scale, origin, collision setup, and intended spawn position have not been verified. Fire, aim, reload, knife, and use are input actions ready to be connected to gameplay systems; they do not yet implement weapons, enemies, inventory, or interactions.

Only add game code and assets that you have the right to use. This repository does not add original commercial game code, audio, or textures.

---

# النسخة العربية

تمت إضافة أساس مشروع Godot 4 مع:

- عصا لمس افتراضية في الجهة اليسرى للحركة.
- سحب في الجهة اليمنى لتحريك الكاميرا.
- أزرار لمس: إطلاق، تصويب، إعادة تعبئة، سكين، وتفاعل.
- تحكم بالحاسوب عبر WASD والأسهم والماوس.
- مشهد اختبار بسيط لتجربة الحركة.

**مهم:** هذه بداية تقنية وليست إعادة بناء كاملة للعبة. ملفات النماذج الموجودة داخل `models/` محفوظة، لكنها لم تُربط بالمشهد بعد لأننا نحتاج إلى فحص مقياسها ونقطة ظهور اللاعب وإعداد التصادمات. أزرار السلاح والتفاعل ترسل أحداث إدخال فقط إلى أن تُربط بأنظمة اللعب الفعلية.
