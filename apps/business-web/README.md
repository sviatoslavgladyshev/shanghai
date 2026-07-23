# Ateno Business

Separate Next.js App Router dashboard foundation. The current page is a working
demo of the priority path: create/claim status → complete multilingual business
profile → consumer preview → submit for review.

All records in `lib/demo-business.ts` are explicitly development data. Before
production, replace that adapter with Firebase Auth/Firestore and enforce roles
in backend rules as documented in `../../docs/discovery-platform-audit.md`.

```bash
npm install
npm run dev
npm run typecheck
```
