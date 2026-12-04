Subject: REST APIs needed to make the SIS CRM mobile app (Flutter) fully functional

Hi,

We have built the mobile app (Android and iOS) for the CRM. All screens are finished and currently run on sample data stored on the phone. To make it functional we need the APIs below. The app has two roles: **Admin** (the whole CRM) and **Employee** (clock in/out, attendance, announcements, notifications).

Please send me the documentation (Postman collection or Swagger/OpenAPI is best), a **test base URL**, and **one test admin and one test employee account**.

## General rules
- JSON over HTTPS. Token auth: login returns a token and the app sends `Authorization: Bearer <token>`.
- Standard error body, for example `{ "message": "..." }`, with proper status codes (401 not logged in, 403 not allowed, 404, 422 validation).
- Timestamps in ISO 8601 with timezone (UTC preferred). The **server** must set clock-in/out and break times, not the phone.
- Lists: pagination (`page`, `per_page`), search (`q`) and filters as listed below. Return a total count.
- Role checks on the server. Employees may only see and change their own attendance. All admin endpoints must reject employees.
- Soft delete: deleting a record moves it to the Recycle Bin and it can be restored.
- Please log every create / update / delete / restore in the audit log (user, action, description, IP, time).

## 1. Auth (both roles)
- `POST /auth/login`: email + password. Returns `token` and `user` (`id`, `name`, `email`, `role` = admin | employee). A deactivated user cannot log in.
- `GET /auth/me`
- `POST /auth/logout`
- `POST /auth/change-password`: `current_password`, `password`, `password_confirmation`.

## 2. Employee: attendance
- `GET /attendance/today`: today's record or null. Fields: `id`, `date`, `clock_in`, `clock_out`, `breaks[]` (`start`, `end`), `status` (not_started | working | on_break | finished).
- `POST /attendance/clock-in` (reject if already clocked in today)
- `POST /attendance/clock-out` (auto-close an open break)
- `POST /attendance/break/start` (reject if not clocked in or already on break)
- `POST /attendance/break/end`
- `GET /attendance/me?from=&to=`: own history with worked time and break time per day.

## 3. Admin: attendance, users, announcements, notifications
- `GET /attendance?date=&user_id=&from=&to=`: all employees' records (name, clock in/out, every break, worked time, break time) and who was absent.
- `GET /attendance/summary?date=`: total employees, present, working, on break, finished, absent, late.
- Users: `GET /users`, `POST /users`, `PUT /users/{id}`, `DELETE /users/{id}`. Fields: `name`, `email`, `password`, `role`, `salary`, `active`.
- Announcements: `GET /announcements` (all roles), `POST`, `DELETE /announcements/{id}` (admin). Creating one also sends a push to everyone.
- Notifications: `GET /notifications` (mine + sent-to-everyone, with `read` flag), `POST /notifications` (admin; `title`, `body`, optional `user_id`; also sends a push), `POST /notifications/read-all`.
- `POST /devices`: register the phone's FCM push token (`token`, `platform` = android | ios) after login; remove it on logout.

## 4. Admin: CRM sections
Each section needs list (with `q` search and filters), create, update and delete (soft delete). Fields are listed so the screens map one to one.

**Dashboard** `GET /dashboard`: `revenue` (all time), `revenue_this_month`, `monthly_target`, `deals_closed`, `avg_deal_size`, `conversion_rate`, `leads_count`, `users_count`, `revenue_by_month` (last 6 months), `leaderboard[]` (`name`, `revenue`, `deals`, `goal`, `transfers`), `recent_deals` (latest 4). Deals with status Charge Back or Deactivated should not count towards revenue.

**Deals** `/deals` (filter `status`): `name` (client/project), `value`, `charge_payment`, `remaining_payment`, `closed_by`, `closer_by`, `business_owner_name`, `status` = Pending | Dispatched | Active | On Hold | Charge Back | Win Back | Case Study | Deactivated. The 8 client pages in the app (Pending Sales, Dispatched, Active Customers, On Hold, Charge back, Case studies, Deactivated, Win back) are this same endpoint filtered by `status`. Also `GET /deals/export` (CSV).

**Leads** `/leads` (filters: `status`, `business_category_id`, `usa_state_id`, `city_id`, `q`): `name`, `business_name`, `phone`, `trade`, `where` (state/city), `calling_list`, `status` = New | Called | Interested | Transferred | Not Interested, `notes`. Also `POST /leads/import` (CSV file) and `GET /leads/export`.

**Viewrec signups** `/viewrec` (filters `on` date, `agent_id`, `status`, `q`): `name`, `business_name`, `phone`, `email`, `trade`, `where`, `signed_up_by`, `status` = New | Contacted | Converted. Rule: max **5 signups per agent per day**; return a clear error when exceeded. `GET /viewrec/export`.

**Sales team** `/team`: `name`, `role` (Agent | Closer | Manager), `monthly_goal`, `transfers`. The company monthly target: `GET/PUT /settings/monthly-target`.

**Sales history** `GET /history?month=YYYY-MM`: per agent: rank, name, goal, transfers, sales count, revenue, conversion rate.

**Email templates** `/email-templates`: `name`, `subject`, `body_html`.

**Emails (inbox and history)** `GET /emails`, `POST /emails/send`: `direction` (Inbound | Outbound), `to_address`, `subject`, `body_html`. Sending should really send the email.

**Training** `/training`: `kind` (Note | Video | Document), `title`, `body`, `media_url` or file upload, `is_pinned`, optional `notify` (push to everyone).

**Floor Decorum** `/moments`: `name`, `minutes`, `message`, `tone` (Calm | Energetic | Serious), `is_active`.

**Wallet / payslip** `GET /wallet?month=YYYY-MM&user_id=`: monthly salary, days present, absent, late, worked hours, net salary, using your payroll rules. Admin can pass `user_id`; employees only get their own. Please document the exact salary formula.

**Recycle bin** `GET /recycle-bin`, `POST /recycle-bin/{id}/restore`.

**System logs** `GET /logs?page=`: `time`, `user`, `action`, `description`, `ip_address`.

## 5. Push notifications
Push via **Firebase Cloud Messaging**. Please add me to the Firebase project (or send `google-services.json` for Android and `GoogleService-Info.plist` for iOS). Push should fire for: new announcement, admin-sent notification, and new training item marked `notify`.

## 6. What I need back
1. Full API documentation with example requests and responses.
2. Test base URL, plus the test admin and employee accounts.
3. Firebase project access.
4. A date for when the APIs will be ready, and any endpoint above you cannot build or want to change.

You are free to rename paths or fields. Just document the final version and I will adapt the app to it.

Thanks!

## 7. Agreed approach (supersedes my earlier assumptions)
The API is added to the existing CRM (Laravel, same database). The CRM's real rules win over anything simpler written above.
- **Roles and permissions:** the CRM has many roles (superadmin, admin, floor manager, HR, agent, closer, QA, editor, plus custom roles). `POST /auth/login` and `GET /auth/me` must return `role` and a `permissions[]` list. The app shows only the screens the user's permissions allow.
- **Company scoping:** every request is limited to the logged-in user's company.
- **Lateness and payroll:** use the CRM's existing shift start time, grace minutes, late-day rules, half days, leave and holidays. The API returns the computed values (`is_late`, `late_minutes`, `days_present`, `days_absent`, `deductions`, `net_salary`). The app does no payroll maths of its own.
- **Timezone:** Asia/Karachi. Return ISO 8601 timestamps with the offset.
- **Viewrec:** the daily 5 is a goal, as in the CRM. The API returns `today_count`, `daily_goal` and `goal_reached`, and does not block extra signups.
- **Clock-in verification:** where HR requires a fingerprint or face check, the API must say so (`requires_verification`) and accept the result of the check done in the app.
- **Recycle bin:** restore exists for deals, leads, users, companies, messages, transfers and the sales team. Restore for announcements, training, templates and signups is added in stage 3.
- **Inbox:** the CRM records sent emails only. Version 1 shows sent history; incoming replies come later if a mailbox is connected.
- **Delivery in 3 stages:** (1) login, attendance and breaks, announcements, notifications, push; (2) dashboard, deals, leads, Viewrec, sales team, history; (3) email, training, Floor Decorum, wallet and payslip, recycle bin, logs, OpenAPI docs.
