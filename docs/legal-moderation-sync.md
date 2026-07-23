# Legal + Moderation UX Sync Summary

## Source Of Truth
- The canonical Privacy Policy and Terms of Service now live on the website:
  - `website/src/pages/legal/PrivacyPage.jsx`
  - `website/src/pages/legal/TermsPage.jsx`
- Last-updated metadata is centralized in:
  - `website/src/pages/legal/legalMeta.js`

## How Website + App Stay In Sync
- The Flutter app no longer renders independent hardcoded legal text.
- App legal screens now load hosted website legal pages in-app via WebView:
  - `mvp/lib/ui/screens/shared/privacy_policy_screen.dart`
  - `mvp/lib/ui/screens/shared/terms_of_service_screen.dart`
- Shared legal URLs for the app are centralized in:
  - `mvp/lib/core/config/legal_config.dart`
- Legacy duplicate app legal text sources were removed:
  - `mvp/lib/legal/legal_data.dart`
  - `mvp/lib/legal/privacy_policy_data.dart`
  - `mvp/lib/legal/terms_of_service_data.dart`
  - `mvp/lib/ui/screens/shared/legal_document_view.dart`

## Moderation-Related Legal Updates Added
- Terms of Service now explicitly covers:
  - prohibited conduct (abuse, harassment, fraud, spam, misuse, security abuse)
  - moderation actions (warn, restrict, suspend, ban)
  - temporary/permanent enforcement outcomes
  - emergency restriction/removal without prior notice when required
  - investigation rights and review-request handling at Ateno discretion
  - consequences for violations
- Privacy Policy now explicitly covers:
  - moderation status/state data (active/warned/suspended/banned)
  - moderation metadata and immutable moderation event logging
  - safety/fraud/legal use cases for moderation records
  - legal/protective disclosures
  - retention of moderation/safety records where required

## Banned Screen Flow
- `account_banned_screen.dart` was rebuilt to use shared app design primitives
  (`ScreenScaffold`, `AppPageContent`, `AppSurface`, `AtenoButton`,
  `AtenoCircleIcon`) and no stock Material fallback UI.
- Banned UX now includes:
  - clear restricted-access title/message
  - optional safe reason display
  - optional status timestamp display
  - support action (opens hosted support page)
  - return-to-sign-in action with sign-out safety
- Auth and API moderation wiring continues to route banned users to this screen
  through `ModerationGuardService` + `AuthGate`.
