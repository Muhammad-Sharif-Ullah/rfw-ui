/// Coach marks, walkthrough steps and Back for rfw_ui screens.
///
/// An add-on of the kit: `createUiWidgets(addons: const [UiCoachAddon()])`
/// adds `CoachTarget` and `CoachLabel` to the `ui` library, and every
/// `UiRemoteWidget` over it carries out `ui.coach`, `ui.coachNext`,
/// `ui.step` and `ui.undo`. See doc/coach.md.
library;

export 'src/addon.dart' show UiCoachAddon, UiCoachSession;
export 'src/catalog.dart' show coachCatalog;
export 'src/coach.dart' show UiCoach, UiCoachHost;
export 'src/coach_overlay.dart' show UiCoachLabel, UiCoachSpot;
