# Partner Ledger

Pre-opening expense tracker for a six-partner ladies wear boutique, built from
*Ladies Wear Partner Expense App — FRD v2.0*. Android + iOS from one Flutter codebase,
Firebase backend.

## What's in it (FRD v2.0 scope)

| Area | Behaviour |
|---|---|
| **Accounts** | 6 partner logins; the admin is one of the six (no separate 7th user). Email + password, password-reset email, admin can disable a login. |
| **Expenses** | Amount, date (defaults to today), category, description, vendor, payment mode, notes, up to 5 bill photos. *Paid by* is always the signed-in partner and can't be changed. Visible to everyone instantly — no approval step. |
| **Editing** | A partner edits only their own expenses. Every edit is kept in an edit trail (old → new). No hard delete: "Cancel" keeps the record with a reason and removes it from totals. The admin can cancel anyone's wrong entry but can't change its contents. |
| **Dashboard** | Total spend, capital raised, your share, partner-wise bars, category donut, recent expenses, next meeting. |
| **Expense list** | Search (description, vendor, ID, amount), filters by date range / partner / category / payment mode, grouped by day. |
| **Capital contributions** | Recorded by the admin (partner, amount, date, mode, reference, notes, receipt). Reported **separately** — never added to expenses. |
| **Reports** | Total expenses, total capital, partner-wise capital vs. bills paid, by category, month by month, by payment mode, copy summary to WhatsApp. |
| **Meetings (MoM)** | Schedule with agenda in advance; afterwards record discussion, decisions, and action items (assignee, due date, Open / In progress / Done). Everyone reads; admin + partners given "manage meetings" edit; the assignee can update their own action item's status. |
| **Activity log** | Append-only log of who created, edited or cancelled what. |
| **Categories** | The 10 categories from FRD §4.3 are seeded; admin can add, rename, recolour or disable. |
| **Offline** | Firestore offline cache — entries made without signal sync when back online (bill photos need a connection). |

Security is enforced server-side in [firestore.rules](firestore.rules) and [storage.rules](storage.rules),
not only in the UI — e.g. an expense can only be created with `paidBy == request.auth.uid` (FRD §7.2, §9).

## Try it now (Demo mode)

Until Firebase is connected the app starts in **Demo mode**: a sample shop with six partners and
sample data, held in memory. Pick any partner on the login screen to see what they can and can't do.

```bash
flutter run                    # phone/emulator, Windows or Edge
flutter run --dart-define=DEMO=true   # force demo even after Firebase is set up
```

## Firebase (live)

Connected to project **`partner-ledger-boutique`**
(<https://console.firebase.google.com/project/partner-ledger-boutique/overview>):

- Firestore `(default)` in `asia-south1` (Mumbai), rules + indexes deployed
- Authentication: Email/Password enabled (deployed from `firebase.json` → `auth`)
- Apps registered: Android, iOS, web (`lib/firebase_options.dart`, `android/app/google-services.json`)
- **Storage: not set up yet.** It needs the Blaze (pay-as-you-go) plan. Until then, expenses save
  fine but bill photos can't be attached. To turn it on: console → Storage → *Get started*
  (choose `asia-south1`), then `firebase deploy --only storage`.

Redeploy after changing rules: `firebase deploy --only firestore:rules,storage,auth`.
Windows desktop has no Firebase config and runs in Demo mode.

Go live:

1. Run the app on a phone → **First-time setup (admin)** → enter shop name and the admin partner's details.
   That creates the shop and seeds the categories. Firestore rules allow this only once.
5. In the app: **More → Partners → +** to add the other five partners with a temporary password.
   They can change it via "Forgot password".

App IDs: Android `com.partnerledger.boutique`, iOS `com.partnerledger.boutique`.

## Data model (Firestore)

```
config/app                 shopName, adminUid
users/{uid}                name, email, phone, role (admin|partner), active, canManageMeetings
categories/{id}            name, icon, color, hint, active, order
expenses/{id}              code, amount, date, categoryId/Name, description, vendor, paymentMode,
                           notes, billUrls[], paidBy, paidByName, createdBy, createdAt, updatedAt,
                           status (active|cancelled), cancelReason, cancelledBy, editCount
expenses/{id}/history/{h}  action (created|edited|cancelled), by, byName, at, changes{field:[old,new]}, note
contributions/{id}         partnerId, partnerName, amount, date, mode, reference, notes, attachmentUrl, status
meetings/{id}              title, dateTime, online, venue, attendeeIds[], agenda[], discussion, decisions[]
meetings/{id}/actions/{a}  text, assigneeId, assigneeName, dueDate, status (open|in_progress|done)
auditLogs/{id}             action, entity, entityId, summary, actorId, actorName, at
Storage: bills/{uid}/{expenseId}/…, contributions/{id}/…
```

## Project layout

```
lib/
  main.dart                 picks Firebase or Demo backend
  core/                     theme (palette, gradients), catalog (categories, payment modes), formatters (₹, dates)
  models/models.dart
  data/                     repository contract + Firebase and Demo implementations
  state/app_state.dart      session + live data + totals
  widgets/                  pattern background, gradient header, empty states, charts, expense tile
  screens/                  auth, dashboard, expenses, meetings, contributions, reports, more, admin
assets/branding/            app icon & logo (SVG source + PNG)
assets/illustrations/       empty-state illustrations (SVG)
```

Regenerate icons / splash after changing the artwork:

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Phase 2 (per FRD §12)

Excel/PDF export, push notifications, budgets, settlement / reimbursement calculation,
phone-OTP login, multi-shop support.
