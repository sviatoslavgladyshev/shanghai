# Discovery platform transformation audit

## 1. Existing Flutter application

The application is a single Flutter project rooted at `lib/`, bootstrapped by
`bootstrapApp()` and rendered by `MyApp`. It uses `WidgetsApp`, ForUI, a custom
`AppThemeScope`, and direct `Navigator.push` routes rather than a named router.
Application state is intentionally lightweight: static service classes expose
`ValueNotifier` and streams instead of Provider, Riverpod, or Bloc.

Firebase is already the source of identity and application data:
Authentication (Google, Apple, anonymous guest sessions), Firestore, Storage,
App Check, and Analytics-compatible infrastructure are present. The generation
API uses authenticated HTTP while room data is managed directly through
Firebase. Errors are represented with typed API exceptions and screen-level
loading/error/empty widgets. Images use `cached_network_image`; motion values,
spacing, radii, typography, colours, cards, sheets, buttons, and the liquid
glass bottom navigation are reusable.

## 2. Infrastructure and components to reuse

- Firebase initialization, AuthGate, anonymous guest access, account moderation,
  App Check, auth headers, profile documents, and theme-mode persistence.
- `AppThemeScope`, `AppColors`, `AppDimens`, `AppMotion`, typography, transitions,
  `ScreenScaffold`, `SlideRoute`, shared state widgets, image carousel, search
  fields, dialogs, sheets, buttons, and the liquid-glass navigation.
- The existing static-service/ValueNotifier convention. Discovery repositories
  follow it now, avoiding a second state-management architecture.
- Direct navigation until route complexity justifies a migration.

## 3. Interior-design functionality to retire

The room scan/generation flows, PLY/GLB viewer, furniture catalogue, generation
tracking/recovery, design gallery, design taxonomy, usage quotas, in-app design
subscriptions, onboarding questions, design-specific backend endpoints, room
assets, and design-specific copy are outside the new product. They remain
temporarily isolated so the migration stays buildable and reversible; references
from the primary application shell are removed first, followed by service and
asset deletion after discovery persistence is production-ready.

## 4. Target Flutter feature structure

```text
lib/
  l10n/
  data/discovery/
    models/
    repositories/
  features/
    auth/ home/ search/ categories/ map/
    businesses/ reviews/ saved/ collections/
    trips/ guides/ profile/ notifications/
  core/
    theme/ config/ analytics/ errors/
```

The initial vertical slice lives under `lib/features/discovery/` and
`lib/data/discovery/`. It implements city selection, browse/search, reusable
listing cards, listing details, Chinese address presentation, foreigner
requirements, saves, a map-provider boundary, and the five-section shell.

## 5. Business dashboard structure

```text
apps/business-web/
  app/[locale]/
    (auth)/sign-in/
    onboarding/
    dashboard/
    listing/
  components/ui/
  components/business/
  lib/api/ lib/auth/ lib/i18n/ lib/validation/
  public/
packages/
  api-contracts/
  design-tokens/
backend/
  firestore.rules
  firestore.indexes.json
```

The dashboard is Next.js App Router + TypeScript + Tailwind and uses shadcn-style
local primitives. Its demo repository is labelled as mock data and can be
replaced by the shared Firebase adapter without changing page components.

## 6. Shared backend model

Canonical Firestore collections:

- `users`, `businessAccounts`, `businessTeams`, `teamInvitations`
- `businesses`, `businesses/{id}/locations`, `categories`, `cities`,
  `districts`, `metroStations`
- `photos`, `menus`, `services`, `reviews`, `reviewReplies`, `promotions`,
  `reservations`, `questions`
- `collections`, `trips`, `guides`, `translations`, `analyticsEvents`

Localized fields are objects (`ru`, `zhHans`, `en`) and never overwrite source
content. Translation records contain source/target language, provider,
`machineGenerated`, editor, review status, and timestamps. All seed records carry
`environment: "demo"` and never receive verified status.

## 7. Authentication and permissions

Consumers may browse anonymously. Firebase authentication is required for saves,
reviews, trips, corrections, and sharing. Business users authenticate through
the same Firebase Auth tenant but receive no authority from client claims alone.
Membership documents map a user to business/location IDs and one of `owner`,
`administrator`, `manager`, `contentEditor`, `reviewManager`, or `analyst`.
Firestore Rules and backend endpoints enforce membership, role, location scope,
field validation, and publication transitions. Consumer reads use a separately
published projection and cannot read team, draft, analytics, or internal fields.

## 8. Non-breaking migration

1. Add discovery schemas, repository interfaces, localization, and demo data.
2. Switch only `MainHost` to discovery tabs; keep AuthGate and Firebase startup.
3. Add Firestore adapters alongside demo adapters, then dual-read and validate.
4. Migrate user profiles/saves using versioned documents and idempotent scripts.
5. Publish consumer-safe listing projections from reviewed business drafts.
6. Move obsolete design code/assets behind an archival tag, then delete it only
   after tests and production-data checks pass.
7. Deploy restrictive rules before enabling dashboard writes.

## 9. Ordered checklist

- [x] Audit and target architecture
- [x] Shared discovery model and Russian localization foundation
- [x] Five-tab consumer shell
- [x] City → browse/search → listing → address/requirements → save/route slice
- [x] Dashboard shell and create/claim → profile → preview → submit foundation
- [ ] Firebase discovery repositories and generated Dart/TypeScript contracts
- [ ] Production security rules, indexes, Storage rules, and Cloud Functions
- [ ] Reviews, collections, trips, guides, map provider integration
- [ ] Dashboard reviews, promotions, reservations, teams, and entitlements
- [ ] Analytics, translation provider, accessibility audit, integration tests
- [ ] Remove archived interior-design modules and assets
