# Lean local development pilot — December 29, 2026

Base: `ef640f5595e8668fe036ee6907bb5e92dd35f91d`; engine Godot 4.8 in the shared Linux development sandbox. This is an isolated technical pilot, not an approved vertical slice or a production release.

## Player-facing outcome
Resume a partially crafted item or unsold finished item without losing paid materials, quality, XP or sale rewards. Keep the existing save location and support legacy economy-only saves. Record the current crafting stage after every successful action using a temporary file and replacement; the regression uses a separate process-specific save file. No gameplay or art redesign.

## Evidence
- Existing economy tests: 0 failures, baseline 0.341 s, after 0.399 s.
- Baseline actual scene/button regression: 2 failures (resume stage and paid materials/quality), 0.550 s.
- Revised actual scene/button regression: 0 failures, 0.540 s; also tests complete crafting, reopen before sale, single sale across reopen, and legacy save compatibility.
- Scene startup: passed headless, 0.401 s on a smoke run.
- Android initial export: failed when the isolated test data directory hid the export templates; retried using the existing configured SDK and templates. Godot 4.8 required an explicit include filter and ETC2/ASTC texture setting; fixed both. The original project lacked an icon; added an original generic anvil SVG icon (reusable, authored for this project, no third-party source).
- Final debug export: succeeded in 19.493 s, APK 27,542,427 bytes, ARM64, package com.slavs109.littleblacksmith, version 0.1.0 / code 1. SHA-256 679321eb2ad145394196589d2139700b51cb1e137f6c963070ca7e5635482183; apksigner verified v2 and v3.
- Godot attempted ADB but the sandbox denied daemon connection. The installed emulator/device gate was not exercised; the project-specific emulator exception applies, but a physical test remains necessary. AAPT emitted a themed-icon resource reference warning; investigate on compatible device before production.
- Display server could not establish listening sockets in this sandbox. No rendered gameplay screenshot, device performance assessment, human fun review, independent reviewer, or owner stage approval. No release promotion.
- One lead AI session, no paid service invocation, no agent swarm, no new orchestration or render (0 successful renders). Ollama was not available; local model routing, exact AI tokens/cost, Windows PC configuration and comparative full-build speed were not measured.
- CI regression step added. Cloud CI intentionally not dispatched for this pilot; run applicable CI before merging or promotion. Existing CI targets Godot 4.4.1; that version was not available for local compatibility validation.

## Reproduce
Run `godot --headless --path . -s tests/economy_test.gd`, `godot --headless --path . -s tests/pilot_resume_test.gd`, and `godot --headless --path . --quit-after 8`. Export locally with the configured Android SDK and matching Godot templates. Debug-signing identity is not established as the identity of previous APKs; do not uninstall or overwrite user data to force installation.
