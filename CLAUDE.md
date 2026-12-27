@AGENTS.md

Follow the shared Android development standard in AGENTS.md. Verify actual test results before reporting success.

## Shared studio standards
Read AGENTS.md in full at session start and follow its current autonomous execution, game production, specialist agent and Claude Code integration requirements. Treat approved scope as authorization for routine implementation through verified release, subject to tool permissions and quality gates.

## Failure recovery escalation
After repeated failures, inspect full logs, verify upstream version-specific documentation, reproduce minimally, compare known-good configurations, and try alternative compatible build paths. Record hypotheses and evidence; retain quality gates. Apply equally to Claude Code and ChatGPT/Codex. CI alone cannot repair code; report when no active agent is running.

## Mandatory error-to-APK closure
Every build, test, lint, runtime, export, signing, CI or release error and failed report must be triaged, tracked and addressed, including errors emitted by otherwise passing jobs. Investigate root causes, implement fixes, add regression coverage where applicable and rerun affected gates until a verified signed APK is produced and available for download. Do not treat a passing exit code as proof that logged errors are resolved. Document evidence for any false positive; never suppress real errors or bypass failed gates. Escalate repeated failures to alternative compatible approaches without waiting for user approval. Only stop for a genuine access, resource, safety or material decision blocker; report the exact blocker and outstanding work. Respect explicitly authorized test deferrals and label such APKs as internal previews, not production-verified releases. CI cannot independently repair code without an active agent; scheduled monitoring must report failures and recovery truthfully. Apply identically to Claude Code and ChatGPT/Codex.

## Crownfall
This repository is the native Android tactical kingdom builder. Keep CLAUDE.md aligned with AGENTS.md. Preserve `com.slavs109.littleblacksmith`, offline saves, and the shared APK workflow pin recorded in `.github/workflows/android.yml`.

## Studio automated build review
Follow the shared studio standards at https://github.com/Slavs109/android-build-tools/blob/main/AGENTS.md and https://github.com/Slavs109/android-build-tools/blob/main/docs/studio-review-automation.md. Review every new completed build attempt, including errors in otherwise successful jobs. Download the studio-build-review artifact, inspect actual evidence, use the shared review roles, prioritize actionable fixes and suggestions, implement confirmed approved-scope improvements in the authorized development branch, then retest. Keep signing, existing save data, user-approved scope and all mandatory release gates. Mark unknown evidence; never silently certify a build. Claude/Codex use the same review packet and task instructions; separate hosted provider review requires explicit repository opt-in and credentials. No automatic paid activation or auto-publish. Respect branch protections; the designated rollout branch is cursor/crownfall-kingdom-builder-9507.

## Operational studio resource selection
Before game/asset work, load the `studio-resource-router` portable skill and run `python3 .studio/resource-router.py --check` then `python3 .studio/resource-router.py --task all` (or the task being worked on). The project-specific route uses its current engine/layout, reviewed resource pins, native-first fallback and acceptance scenario. Follow [shared operational guidance](https://github.com/Slavs109/android-build-tools/blob/145d901d0116c23ede7e56bd82e0cae8f0fa5dc9/docs/studio-operational-resource-router.md). No automated installation, migration, model call, visual approval, gameplay/device verification or publishing is implied. Preserve existing mandatory stage, build, signing, test and art approval gates.
