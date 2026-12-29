# Mature resident candidate — premium v2
This isolated candidate preserves the existing v1 role-neutral atlases. It uses the same real 43-joint skinned studio models and original baked joint animation actions, not static sprites or copied commercial character art.

- Source: [Slavs109/Sprite-studio exact 3D library](https://github.com/Slavs109/Sprite-studio/tree/7de9ce2078f1636b03102495f9079fac9a94ce7f/assets/3d) from the citizen-library-production-v2 branch. [CC0-1.0 licensing statement](https://github.com/Slavs109/Sprite-studio/blob/7de9ce2078f1636b03102495f9079fac9a94ce7f/assets/3d/README.md#licensing). Exact SHA-256 for each role GLB recorded in atlas metadata. The existing golden scene for the resident preserves matching source materials/lighting; the three distinct role variants (farmer, guard, builder) come from original studio-authored modular role meshes, headwear and gear.
- Head width/height/volume visibly reduced (linear scale 0.77) around the original neck attachment; mesh-only refinement with smooth neck seam and unchanged rig hierarchy/weights. Original outfit/hair colors are muted and warmed for an earthy style, with original color distinctions retained. Farmer has straw hat and hoe, builder has cap and hammer, guard has actual helmet/gear. The short farmer/builder tools remain weighted to their source attachment joint; grip and animation are unchanged. Shortened gear avoids cell clipping during work strokes.
- True 2.5D sprite rendering: 13 atlases, 4 angles × 8 unique frames each, four roles; idle, gait, role-specific action (generic work, hoe, ready, hammer); baseline resident also has ready state. Renderer uses source clip playback in Blender 4.3.2, fixed camera/light, alpha backgrounds. This is not an IK solve or live 3D.
- Frame dimensions: 128×128, 8 columns, 4 rows SW/SE/NE/NW, pivot 64,112, nominal visible body height 94 px. Source clips and FPS are recorded in `premium_v2/resident_atlas.json`. Actual body scale remains independent from atlas choice.
- Actual review contact sheet and GIF are genuine Blender output; source pose proof measures real limb motion and zero planar root translation. No Android visual/performance certification implied.

## Reproduce
Recover exact studio role GLBs and existing original golden `lookdev_villager.blend`. Use corresponding absolute paths and one separate output per role:
```
ROLE=resident V2_BLEND=/path/resident.blend blender -b /path/lookdev_villager.blend -P .studio/authoring/anim/v2/refine_models.py
ROLE=farmer ROLE_GLB=/path/farmer.glb V2_BLEND=/path/farmer.blend blender -b /path/lookdev_villager.blend -P .studio/authoring/anim/v2/refine_models.py
# Repeat second command for guard and builder.
ROLE=resident RESIDENT_FRAMES=/frames/resident blender -b /path/resident.blend -P .studio/authoring/anim/v2/render_v2.py
# Repeat render for farmer, guard, builder with matching role dir.
python .studio/authoring/anim/v2/pack_v2.py /frames assets/lookdev/animated/premium_v2 /review
```

Runtime integration: role is selected from resident job; render appropriate region from that role's atlas, fallback to resident for unknown jobs. Choose state from actual movement and task, avoid arbitrary animation. Guard uses ready action when standing at post. For actor movement choose direction by interpolated translation, preserve facing while idle. Use common pivot, nominal body scale and runtime step-rate synchronization; actual foot planting/terrain interactions still require separate in-game review.
