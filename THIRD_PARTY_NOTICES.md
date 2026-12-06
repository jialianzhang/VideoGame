# Third-Party Notices & Asset Attributions

**RIFT SURVIVOR · 裂隙幸存者** builds upon the following open-source engines, public-domain game assets, and pixel VFX pipelines. The project's own GDScript source code, shaders, configuration data, and documentation are licensed under the [MIT License](./LICENSE); third-party components retain their respective licenses below.

---

## 1. Godot Engine 4.7

- **License**: MIT License
- **Website**: https://godotengine.org/
- **Usage**: Core runtime, Forward+ 3D/2D hybrid renderer, procedural sky & shader pipeline, HDR glow, and audio engine.

## 2. Duelyst Open-Source Assets

- **License**: Creative Commons Zero v1.0 Universal (CC0 1.0 Public Domain Dedication)
- **Source**: Counterplay Games — [open-duelyst](https://github.com/open-duelyst/duelyst)
- **Usage**: Hero/enemy/boss pixel sprite sheets, Tier-2 evolved general sprites, HD portraits, faction crests, spell/artifact icons, arena textures, and background audio tracks imported under `assets/art/` and `assets/audio/` via `tools/import_duelyst_assets.py`.

## 3. PixelFX / Sprite Fusion Pixel Art VFX / Hollow Crown

- **License**: MIT License
- **Sources & Copyrights**:
  - **patch-gg/pixelfx** — https://github.com/patch-gg/pixelfx — Copyright (c) 2026 Patch & Hugo Duprez (MIT License)
  - **Sprite Fusion Pixel Art VFX** — https://www.spritefusion.com/pixel-art-vfx — Copyright (c) 2026 Hugo Duprez (MIT License)
  - **Hollow Crown** — https://github.com/rehan-remade/hollow-crown — Copyright (c) 2026 rehan-remade (MIT License)
- **Usage**: Offline pixel-art VFX baking workflow (`tools/bake_pixelfx.mjs`) used to render four-faction-palette sprite sheets stored in `assets/art/fx/pixelfx/`.

```text
MIT License

Copyright (c) 2026 Patch
Copyright (c) 2026 Hugo Duprez
Copyright (c) 2026 rehan-remade

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
