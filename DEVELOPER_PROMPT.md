# Prompt for the backend developer: take the SIS CRM mobile app live

Copy everything below into your message (or into the AI assistant you use on the CRM codebase).
Attach `api-request-full-crm.md` and `CRM_SURVEY.md` from the app repository
(https://github.com/shoaib-code-620/pexdel_crm).

---

Hi. We have built a Flutter mobile app (Android and iOS) for the Systematic IT Solutions CRM
(https://systematicitsolutions.com/crm/admin/). The screens, the permission-driven menu, the
employee panel (clock in/out, breaks, attendance, announcements) and the admin/HR screens are done
and working on sample data stored on the phone. The only thing missing is the real backend. The
app already has a switchable API layer (`lib/api/`, flag `useApi`), so once your endpoints exist we
only need to point it at them.

Please build and send us the following. Reply with a short plan and dates before you start.

## 1. A test server first
- A staging copy of the CRM with its own database and fake data. We must never test against the
  live data.
- Staging base URL (HTTPS), plus one login per role: superadmin, admin, editor, floor_manager,
  support_manager, support_agent, hr, team_lead, agent, qa, closer, web_developer.

## 2. Mobile API (JSON, HTTPS, versioned `/api/v1`)
Token auth (Laravel Sanctum is fine). Every response uses one envelope, for example
`{ "ok": true, "data": ..., "message": "" }`, with proper HTTP status codes and validation errors
as `{ "ok": false, "errors": { "field": ["..."] } }`. All list endpoints paginate
(`page`, `per_page`, `search`, filters) and return `updated_at` so the app can sync.

**Auth**
- `POST /auth/login` (email or username + password) returns token, user (id, name, email, role key,
  designation, department, salary, active flag, disable message), `permissions[]` (the exact menu
  permission keys the CRM uses, so the app can hide menu items), company, server time and timezone.
- `POST /auth/logout`, `GET /me`, `POST /me/password`, `POST /auth/refresh` if tokens expire.
- Disabled users get a clear message, not a generic error.
- Roles: Super Admin, Admin, Editor, Floor Manager, Support Manager, Support Agent, HR, Team Lead,
  Agent, QA, Closer, Web Developer. Please confirm the default permissions for each role, because
  the app currently uses our best guess (see `lib/access.dart`).

**Attendance (the most important part)**
- `POST /attendance/clock-in`, `/clock-out`, `/break/start`, `/break/end`. The server records the
  time, not the phone. Reject double clock-in and clock-out during an open break.
- `GET /attendance/today`, `GET /attendance?from&to&user_id` (staff report for permitted roles),
  `GET /attendance/summary?month&user_id` (days present/late/half day/absent/leave, hours, net pay).
- Please compute lateness, half days, weekly offs, holidays, leave days and salary deduction on the
  server with the CRM's own rules (shift start, grace minutes, lates per deduction, required and
  half-day minutes). The app will display your numbers instead of calculating its own.
- Timezone: confirm the CRM uses Asia/Karachi and that all timestamps are ISO-8601 with offset.
- Break limits: tell us the CRM's break rules (allowed minutes, appeals) so we show the same ones.
- Decision needed: should clock-in require a fingerprint/face check on the phone (we can do this
  with the phone's biometrics) or is it not needed for the pilot?

**Users and permissions** (admin only)
- CRUD for users, role, per-user permission switches, active/disabled + message, salary,
  linked sales performer, company.

**Announcements and notifications**
- `GET/POST/DELETE /announcements`, `GET /notifications`, `POST /notifications/read`,
  `POST /admin/notifications/send` (to everyone or one user).

**CRM modules, each with list / create / update / delete (soft delete to the recycle bin) / restore**
Deals, Leads, Transferred Leads, Viewrec signups, Sales Team, Email Templates, Inbox/History,
Training, Floor Decorum, Support tickets, News Headlines, Business Categories, States, and the
client lists by status (Pending, Dispatched, Active, On Hold, Charge back, Case Study,
Deactivated, Win Back). Field names, statuses and validation exactly as the CRM web forms.
- Please do NOT return card numbers or CVV to the app. We deliberately left them out.
- Viewrec: the web CRM treats "free signups per day" as a goal, not a hard limit. Please confirm
  and expose the goal value in settings.
- Dashboard: `GET /dashboard` with the figures the web Overview shows (target, revenue, deals,
  average deal, conversion, leads, people, leaderboard, recent deals).
- Wallet (in Rs) and Sales History: the same numbers the web pages show.

**HR**
- Dashboard (present/late/absent/on leave/early off), employee records and onboarding, leave
  types, leave requests with approve/reject, team work record, monthly attendance report grid,
  HR settings (shifts, weekly offs, holidays, departments, rules), JDs and KPIs, break appeals.

**Chat**
- Channels (General, Sales Floor, Support) and direct messages: send, history, unread counts.
  Polling is acceptable for the first release; websockets later.

**Floor calls**
- Start/stop a floor call (Rush Hour, Break, Prayer, Lunch with minutes and message) and a way for
  every phone to know one is active (included in push and in `GET /floor-call`).

**System**
- Recycle bin list/restore, system logs (read only), global settings (read only for the app).
- Company scoping: confirm whether one login can see more than one company, and how the app
  should pick it.

## 3. Push notifications (Firebase)
- Create a Firebase project, add the Android app `com.sis.sis_attendance` and the iOS app with the
  same bundle id, and send us `google-services.json` and `GoogleService-Info.plist`.
- Upload the Apple APNs key (.p8) to Firebase (needs the Apple Developer account, see below).
- Endpoint `POST /devices` to register or remove a device token for the logged-in user (platform,
  token, app version).
- The server sends pushes for: new announcement, admin notification, leave approved/rejected,
  floor call started, new chat message, new assignment (lead/deal/transfer). Use FCM HTTP v1 with a
  service-account key kept on the server only.

## 4. Accounts and release (needs the business owner)
- **Google Play Console** account and the app listing (name "SIS CRM", icon is in
  `assets/logo.png`). We will give you the signed `.aab`.
- **Apple Developer Program** account, App Store Connect access, the bundle id
  `com.sis.sis_attendance`, and a distribution certificate/provisioning profile (or an App Store
  Connect API key) so the iOS build can be signed in CI. The iOS build runs on GitHub Actions
  (macOS runner); we also need a signing setup for it.
- A privacy policy URL and a support email (both stores ask).
- Decide internal distribution for the pilot (TestFlight and Play internal testing) before the
  public release.

## 5. Security and quality
- HTTPS only; rate-limit login; lock out after repeated failures; tokens revocable per device.
- Every endpoint checks the user's permission on the server. Hiding a menu item in the app is not
  security.
- No secrets in the app. Production base URL and keys are supplied at build time.
- Return clear 401 (expired token), 403 (no permission) and 422 (validation) so the app can react.
- Provide API documentation (OpenAPI/Swagger or a Postman collection) with example requests and
  responses for every endpoint above, and keep it updated when fields change.
- Backups of the production database before go-live; a rollback plan.
- Do not give the app direct database access.

## 6. Delivery in three stages (please confirm)
1. **Stage 1, within the first week:** staging server, login with roles and permissions, attendance
   (clock in/out/break, today, history, summary), announcements, notifications, devices + FCM.
   This alone lets employees use the app for attendance.
2. **Stage 2:** deals, leads, viewrec, transfers, team, templates, dashboard, wallet, sales history,
   client lists, training, floor decorum.
3. **Stage 3:** HR (leaves, reports, settings, KPIs), user management, chat, floor calls, recycle
   bin, logs, then production go-live.

## 6b. URGENT: minimum to go live for office use (needed first)
We want employees using the app for attendance as soon as possible. Please deliver this subset first,
even before everything else:
1. Staging or production base URL (HTTPS) and `POST /auth/login`, `POST /auth/logout`, `GET /me`.
2. `POST /attendance/clock-in`, `/clock-out`, `/break/start`, `/break/end`, `GET /attendance/today`,
   `GET /attendance?from&to&user_id`.
3. `GET/POST/DELETE /announcements`, `GET /notifications`, `POST /notifications/read`.
4. `POST /devices` (push token registration).
A working reference of exactly these endpoints is in `tools/fake_server.dart` in the repository
(run `dart run tools/fake_server.dart`). Please match its request and response shapes, or tell us
what differs. Once these exist we only change the base URL and build.

## 6c. Details the app already relies on
- Envelope: `{ "ok": true, "data": ..., "message": "" }`; errors `{ "ok": false, "message": "...",
  "errors": { "field": ["..."] } }` with 401 (expired token), 403 (no permission), 422 (validation).
- Offline actions: when the phone has no signal, clock/break actions are queued and sent later with
  `occurred_at` (ISO-8601, UTC) in the body. Please accept `occurred_at` on the four attendance POSTs
  and store it as the real time (reject only if it is in the future or older than 24 hours).
  Duplicate or out-of-order requests should return 422 with a clear message, not 500.
- Token: sent as `Authorization: Bearer <token>`. On 401 the app signs the user out.
- Attendance record shape: `{ id, user_id, date, clock_in, clock_out, breaks: [{start, end}] }`
  with ISO-8601 timestamps.
- Games and team scoreboard (low priority, after Stage 2): `GET /scores` (leaderboard),
  `POST /scores` (`{ game, points, level }`), and `GET/POST /team-rush` for the shared team game.
- Base URL and flags are build-time only: `--dart-define=USE_API=true
  --dart-define=API_BASE_URL=https://.../api/v1`.

## 7. What we need back
- Staging URL and test logins for all roles
- API documentation
- Firebase files and confirmation that pushes reach a test phone
- Answers to the open questions: role default permissions, break rules, Viewrec goal vs limit,
  clock-in biometric check, timezone, company scoping, which web pages are meant to stay web-only
- Dates for each stage

Thank you. Anything unclear in `api-request-full-crm.md` or the app screens, ask us and we will
show you the exact screen.
