# Cleanup Follow-up

Source-of-truth checklist for finishing the current cleanup pass. Update this file as items land.

## Goal

Remove dead legacy UI paths, keep the mobile Immersive/Liquidum migration coherent, and leave the repo in a buildable, reviewable state.

## Completed

- [x] Removed unused legacy screens (uncommitted deletions):
  - `lib/features/home/presentation/screens/home_screen.dart`
  - `lib/features/search/presentation/screens/search_screen.dart`
  - `lib/features/main_screen/presentation/screens/mobile_screen.dart`
  - `lib/features/main_screen/presentation/screens/desktop_screen.dart`
  - `lib/features/main_screen/presentation/screens/library_hub_screen.dart`
- [x] `MainScreen` routes directly to `ImmersiveMobileMainScreen` (`lib/features/main_screen/router/display_route.dart`).
- [x] `FullPlayerScreen` is a thin wrapper to `ImmersiveFullPlayerScreen` (no legacy player implementation).
- [x] OTA comment updated to reference `immersive_mobile_screen.dart`.
- [x] Removed dead legacy theme/color code: deleted unused `lib/core/constants/app_colors.dart` and removed unused `AppTheme.lightTheme`/`darkTheme`/old builder from `lib/core/theme/app_theme.dart`.
- [x] Fixed search bottom obstruction: search results/lists now use scroll bottom padding (`ImmersiveTokens.bottomChrome + safe area`, or keyboard inset when open) so bottom items remain visible/tappable (`lib/features/search/presentation/screens/immersive_search_screen.dart`).
- [x] `flutter analyze` passes on the current working tree.

## Next cleanup tasks

- [ ] Review and commit/stage the current deletion + route changes as one coherent cleanup change.
- [ ] Decide whether to keep a desktop route fallback. `desktop_screen.dart` is removed but desktop/web source still exists elsewhere; this branch is mobile-focused per `docs/immersive-ui-redesign.md`.
- [ ] Remove or archive stale root planning notes:
  - [ ] `TODO.md` (completed/stale; contains mojibake)
  - [ ] `plan.md` (duplicates `docs/liquid-glass-integration-plan.md`; keep one source of truth)
- [ ] Continue Phase 6 surface cleanup from `docs/liquid-glass-integration-plan.md`:
  - [ ] Migrate remaining custom sheet routes/dialogs selectively to Liquidum/Immersive primitives.
  - [ ] Evaluate lyrics/queue panel presentation.
  - [ ] Migrate remaining mobile settings/filter/menu/detail controls only where Liquidum is a clear benefit.
- [ ] Audit for dead code/assets after screen deletions (unused widgets, imports, images, translation keys) before removing anything user-facing.
- [ ] Run full verification before release/PR:
  - [ ] `dart format .`
  - [ ] `flutter analyze`
  - [ ] `flutter test`
  - [ ] `flutter build apk --debug`

## Guardrails

- Do not delete desktop/web code in this branch unless the scope is explicitly expanded; the immersive plan defers desktop work.
- Do not remove user-facing functionality during UI cleanup; relocate or preserve behavior.
- Preserve localization keys and existing provider/service behavior.
- For Liquidum-derived code, keep MIT license/attribution intact (`third_party/liquidum/LICENSE`, `UPSTREAM.md`).

## Verification

```powershell
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

## Notes

- Current branch has unrelated/uncommitted work already present; avoid reverting user changes.
- Device profiling is still pending (no Android device/emulator recorded in the immersive plan).
