---
name: mobile-cicd-apk
description: Use when building, fixing or rerunning the GitHub Actions APK build for MACAVELA (Flutter), and when reading failed run logs. Adapted from goodiny777/mobile-cicd-skill (MIT).
---

# MACAVELA APK build (GitHub Actions)

## Pipeline
- Repo: `ThugAnt/MACAVELA`. Workflow: `.github/workflows/build-apk.yml` ("Build APK"), runs on push to `main`.
- Steps: prepare `android` folder, `minSdk 24`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --release`, upload artifact `macavela-apk`.
- The user wants every change committed and pushed to `main` so Actions builds a new APK. Commit locally, then push with `cloud_git` (`main`).
- Never put secrets, keys or tokens in files, commands or chat.

## Push, watch, fix loop
1. Commit the change and push to `main`.
2. Wait for the run, then read the result. For failures, get the run log zip, unzip it and read the failing step.
3. Match the failure against the catalogue below before changing code.
4. Fix the cause, commit, push again.
5. Stop and ask only if the same failure repeats after two fixes, or if it needs a value or console action from the user.
6. Success means the artifact `macavela-apk` exists on the run. Give the user the run link.
7. If a run fails from a transient network error (Maven Central 429, Gradle download timeout), re-run the failed jobs once before touching code. Say clearly it is a network error, not a code error.

## Failure catalogue
- `429 Too Many Requests` from Maven Central during Gradle: transient rate limit. Re-run failed jobs and check the new attempt.
- `flutter analyze` errors or warnings: fix the Dart code. Stay at 0 errors and 0 warnings.
- `flutter test` failure: run the focused test locally if the SDK is there, else read the test and fix the code.
- Gradle SDK or minSdk error: check `minSdk 24` and that the Android folder setup step passed.
- Missing artifact: check the upload step and the artifact name `macavela-apk`.
- `pub get` version solving error: do not upgrade packages. Check the `pubspec.yaml` constraint touched by the change.

## Rules
- Do not disable `flutter analyze` or tests to get a green build. Fix the cause.
- Do not add workflow steps or change triggers unless asked.
- Do not delete workflow secrets or rotate anything.
- Prefer the smallest change that fixes the failing step.
- The Flutter SDK is not installed in the VM by default (`/tmp/flutter` is gone after restart). Install it only if a local analyze or test is needed; otherwise rely on the Actions run.
- Report what you checked and what you could not check. A UI change you did not look at is unverified: say so.
