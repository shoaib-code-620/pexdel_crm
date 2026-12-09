# Prompt for the backend developer's Claude: finish the whole mobile API

Paste everything below into the Claude that works on the SIS CRM Laravel project.

---

You already built batch 1 of the mobile API (`/crm/api/v1`: auth, devices, attendance, announcements, notifications). It works and our Flutter app is connected to it. Thank you.

Now we need **every remaining endpoint** so the mobile app becomes a complete copy of the CRM admin panel. Build all of it, in the order below, and deliver each group as soon as it works. Do not wait for the whole thing.

## COMPLETENESS REQUIREMENT (most important)

The list in this prompt is only what our app already has. **The mobile API must cover the whole CRM, with nothing left out.** So, before you write any code:

1. Run `php artisan route:list` (and read `routes/web.php` plus every route file it includes) and list **every** page and action the admin panel and the employee panel have, for every role and permission.
2. Create `app/MobileApi/COVERAGE.md`: one row per website route or action, with its mobile endpoint. Every row must be one of: **built**, **planned (with a date)**, or **skipped on purpose (with the reason)**. No route may be missing from the table.
3. Anything the website can **read, create, edit, delete, approve, reject, assign, transfer, import, export, upload, download, print, send or schedule** must have an endpoint, including bulk actions, filters, sorting, comments and notes, activity timelines, per-record logs, file uploads and downloads, profile photo, global search, calendar and reminders.
4. Send us `COVERAGE.md` first, **before building**, so we can add anything you missed. Update it as groups ship.
5. At the end, send a final sign-off: "every website route is covered or listed as skipped".

## Rules (same as batch 1)

1. **Additive only.** New code under `app/MobileApi/` and `routes/api_mobile.php`. Do not change, rename or delete any existing website code, table or column. New tables only if really needed.
2. **Reuse the website's own logic.** Call the same controller actions, services and validation as the web panel, so mobile and website always agree. Do not copy business rules.
3. **Same contract as batch 1.** Bearer token, envelope `{ok, data, message, errors, code, meta}`, `422` with `errors{}`, `401` when the token is invalid, `403` with `code: no_permission`.
4. **Permissions** are the website's switches (`config/permissions.php`), checked on the server for every endpoint. The login response already returns the user's permission list; keep it complete so the app can hide what a user cannot open.
5. **Lists** are paginated: `?page=&per_page=` (default 20, max 100), plus `?q=` for search, `?status=` where the module has a status, and `?from=&to=` (dates) where it makes sense. `meta` carries `page, per_page, total, last_page`.
6. **Every record** returns `id`, all fields below with the same keys, `created_at`, `updated_at`, and `can: {edit, delete}` for the current user.
7. **Deletes** use the website's own behaviour (recycle bin / soft delete) so the Recycle Bin screen can restore them.
8. **Field names** below are the names the app already uses. Keep them exactly, or tell us the mapping in the docs.
9. **Never** return card numbers, CVV or any payment secret.
10. **Write the contract** for every endpoint into `openapi.yaml` with an example response, and add tests like in batch 1.

## Generic CRUD module pattern

For every module in the table, create:

- `GET /{module}` list (paginated, searchable, filter by status)
- `GET /{module}/{id}` one record
- `POST /{module}` create
- `PUT /{module}/{id}` update (partial update allowed)
- `DELETE /{module}/{id}` delete (to the recycle bin)

Use these paths: `deals`, `leads`, `viewrec`, `transferred-leads`, `sales-team`, `email-templates`, `emails`, `training`, `moments`, `shifts`, `holidays`, `departments`, `leave-types`, `leaves`, `kpis`, `jds`, `break-appeals`, `tickets`, `categories`, `states`, `headlines`.

| Module | Fields (key:type [options]) |
|---|---|
| deals | name, value:number, charge_payment:number, remaining_payment:number, closed_by (agent), closer_by (closer), status [WON, LOST, PENDING, DRAFT], client_status [Active Customer, On Hold, Charge Back, Case Study, Deactivated, Win Back, Dispatched Sales, Pending Sales, On Hold (Sales)], business_owner_name, business_number, personal_number, business_email, personal_email, business_hours, yelp_link, google_link, business_address, areas_covered, services_offered |
| leads | name, business_name, phone, email, trade (category), state, city, address, website, source, status [No Answer, Callback Scheduled, Interested, Not Interested], notes |
| viewrec | name, business_name, phone, email, trade, state, city, website, notes, status [New, Verified, Active, Dropped] |
| transferred-leads | business_name, phone, from_agent, to_closer, status [Transferred, Converted, Lost], notes |
| sales-team | name, sudo_name, employee_id_number, role [Sales Agent, Floor Manager, Closer], id_card_number, goal:number, transfers:number, contract_type [Probation, Permanent] |
| email-templates | name, subject, body_html |
| emails | direction [Outbound, Inbound], to_address, subject, body_html |
| training | kind [Written, Recording, Voice note], title, body, media_url, department, is_pinned |
| moments (Floor Decorum) | name, minutes:number, message, tone [Calm, Energetic, Serious], is_active |
| shifts | name, start_time, end_time, grace_minutes, break_minutes |
| holidays | name, start_date, end_date |
| departments | name |
| leave-types | name, code, annual_quota, monthly_quota, paid [Paid, Unpaid] |
| leaves | user, leave_type, start_date, end_date, reason, status [Pending, Approved, Rejected, Cancelled] |
| kpis | user, metric, source (hand, deals, revenue, viewrec, tickets, days, hours, on-time), unit [Number, Amount, Percent], target_value, achieved_value |
| jds | user, title, reports_to, purpose, responsibilities, requirements, tools |
| break-appeals | user, minutes, reason, status [Pending, Approved, Denied] |
| tickets | subject, client, priority [Low, Normal, High], status [Open, In Progress, Resolved], notes |
| categories | name |
| states | name |
| headlines | name, message |

Client lists (Pending Sales, Dispatched, Active Customers, On Hold, Charge Back, Case Studies, Deactivated, Win Back) are deals filtered by `client_status`. Provide `GET /clients?client_status=Active Customer` and the same create/update/delete through `deals`.

## Extra endpoints beyond CRUD

**Lookups (one call to fill every dropdown):** `GET /lookups` returns `agents, closers, employees, departments, leave_types, categories, states, roles, statuses` with ids and names.

**Dashboards and reports**
- `GET /dashboard` for the Overview: monthly target and progress, revenue, deals count, average deal, conversion, leads count, people count, and the "on the floor today" counts (working, on break, finished, absent).
- `GET /sales/history` and `GET /sales/leaderboard` (by agent and by month).
- `GET /hr/dashboard`, `GET /hr/reports/attendance?month=` (the monthly attendance grid per employee with P, L, HD, A, LV, W codes), `GET /hr/work-record`, `GET /hr/performance` (JDs and KPIs).

**Staff and users**
- `GET /users`, `GET /users/{id}`, `POST /users`, `PUT /users/{id}`, `DELETE /users/{id}`. Fields: name, username, email, role, role_label, designation, department, contact, joining, employment, salary, active, disable_message, performer, and `permissions` (list).
- `PUT /users/{id}/permissions` and `GET /permissions/catalog` (all permission keys with labels and groups, so the app can render the switches).
- `POST /users/{id}/reset-password` and `POST /users/{id}/toggle-active`.
- `GET /hr/employees` (employee records with HR details).

**Attendance (additions to batch 1)**
- The staff attendance list (`GET /attendance?scope=all`) must include `user_name` and `user_id` on every row.
- Break appeals approve and deny: `POST /break-appeals/{id}/approve` and `/deny`.
- Leaves approve and reject: `POST /leaves/{id}/approve` and `/reject`.

**HR settings:** `GET/PUT /hr/settings` for the rules the website uses for attendance and salary: shift start, grace minutes, half-day minutes, break minutes, weekly offs, lates per deduction, working days.

**Communication**
- `POST /emails/send` (send a templated email), `GET /emails/history`.
- Team chat: `GET /chat/rooms`, `GET /chat/rooms/{id}/messages?before=`, `POST /chat/rooms/{id}/messages`, `POST /chat/rooms/{id}/read`, and a push notification to the other members when a message arrives.

**Floor and engagement:** `GET /floor-calls`, `POST /floor-calls` (call the floor, the "Call the floor" action), `GET /scores` (scoreboard), `GET /games` and `POST /games/{id}/score`, `GET /wallet` (my earnings and payslip), `GET /wallet/payslip?month=`.

**Files and common features (for every module that has them)**
- `POST /{module}/{id}/attachments` and `GET`/`DELETE` for files and documents, with signed download URLs. `POST /me/photo` for the profile picture.
- `GET /search?q=` global search across leads, deals, clients and staff.
- `GET /{module}/{id}/activity` (timeline of changes) and `GET`/`POST /{module}/{id}/comments` (notes) wherever the website shows them.
- Bulk actions where the website has them: `POST /{module}/bulk` with `ids[]` and an `action` (assign, change status, transfer, delete).
- `POST /{module}/import` (CSV import) wherever the website allows it.
- Calendar and reminders: `GET /calendar?from=&to=` and `GET`/`POST /reminders`.

**System**
- `GET /recycle-bin`, `POST /recycle-bin/{id}/restore`, `DELETE /recycle-bin/{id}` (purge).
- `GET /logs?from=&to=&user_id=` (system logs).
- `GET /settings`, `PUT /settings` (global settings).
- `GET /exports/{module}.csv` for any list (same filters as the list).

## Push notifications

When any of these happen, send an FCM push to the affected users' registered devices (`mobile_devices`) using the Firebase project `pexdelcrm`: new announcement, notification sent, break appeal decided, leave decided, chat message, deal or lead assigned. Include `type` and `id` in the push data so the app opens the right screen.

## What to deliver

0. `COVERAGE.md` first (see the completeness requirement), then the build.
1. All endpoints above, plus every other website route found in the audit, each group as soon as it works, same order as this list: **users and lookups, sales modules, client lists, HR, chat and communication, system, extras**.
2. An updated `openapi.yaml` with an example response for every endpoint, and the same README status table.
3. A **staging URL** with its own database copy, and one test login for each role: owner, admin, HR, sales agent, closer, floor manager. We must not make test entries on the live CRM.
4. A short reply with: the total endpoint count, the date for each group, and anything in this list you cannot build and why.

If a name above differs from what the website uses, keep the website's name and document the mapping. If something is unclear, ask before building.
