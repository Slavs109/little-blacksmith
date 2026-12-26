# Dependency or asset review

## AndroidX Compose, Material 3, Lifecycle, Kotlin serialization
- Purpose and alternatives: native UI, lifecycle, and versioned JSON saves. Alternatives: Views, Room, hand-rolled JSON.
- Upstream URL and pinned version: Compose BOM 2024.12.01, lifecycle 2.8.7, serialization 1.7.3
- License and redistribution obligations: Apache-2.0
- Cost, quotas and hosting: free
- Security, maintenance and privacy: official AndroidX / JetBrains; no network use in the app
- Android/engine compatibility: minSdk 26, compileSdk 35
- Size and performance impact: Compose runtime is the main APK cost; kept under 30 MiB budget
- Test evidence: unit tests and Gradle assemble
- Decision and rollback: keep; rollback is revert of this rewrite

## LeakCanary 2.14
- Purpose: debug leak detection
- License: Apache-2.0
- Decision: debugImplementation only

## Cinzel and Source Serif 4
- Purpose: medieval display and readable body type
- License: SIL Open Font License 1.1
- Source: Google Fonts / Adobe Source Serif
- Decision: bundled OFL fonts

## Paparazzi 1.3.4, Detekt 1.23.7, ktlint Gradle 12.1.2
- Purpose: screenshot tests and static analysis
- License: Apache-2.0
- Decision: development-only Gradle plugins
