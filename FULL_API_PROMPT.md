Build a complete mobile REST API for our existing CRM (https://systematicitsolutions.com/crm/admin/) so our Flutter app can do everything the web CRM does. Work directly on the CRM codebase and database. Do it fast: expose what already exists, do not redesign anything.

RULES
- Base path /api/v1, JSON only, HTTPS. Token auth (Laravel Sanctum or equivalent), header "Authorization: Bearer <token>".
- Every response: {"ok":true,"data":...,"message":""}. Errors: {"ok":false,"message":"...","errors":{"field":["..."]}} with HTTP 401 (bad/expired token), 403 (no permission), 422 (validation), 404, 500.
- Reuse the existing CRM models, validation and business logic. Check the user's permission on the server for every endpoint (the same 31 menu permissions the web uses). Never return card numbers or CVV.
- Lists: page, per_page, search, filters, sort; return updated_at on every record. Writes: create, update, delete (soft delete to the recycle bin) and restore.
- Timestamps ISO-8601 with offset, timezone Asia/Karachi. The server sets the time for attendance, but accept an optional "occurred_at" on attendance POSTs (offline queue; reject if in the future or older than 24 hours).

BUILD THESE, FOR EVERY MENU/PAGE THE WEB ADMIN AND EMPLOYEE PANELS HAVE
1. AUTH: POST /auth/login (email/username + password) returns token, user (id, name, email, role, designation, department, salary, active, disable_message), permissions[] (exact permission keys), company, server_time. POST /auth/logout, GET /me, POST /me/password, POST /devices (FCM token). Disabled users get their disable message.
2. ATTENDANCE: POST /attendance/clock-in, /clock-out, /break/start, /break/end; GET /attendance/today; GET /attendance?from&to&user_id; GET /attendance/summary?month&user_id (present, late, half day, absent, leave, hours, deduction, net pay, computed with the CRM's own rules). Reject double clock-in and clock-out during a break.
3. USERS and ROLES: CRUD users, roles, per-user permissions, active/disable + message, salary.
4. SALES: deals, leads, transferred leads, Viewrec signups, sales team, sales history, wallet, dashboard/overview figures (target, revenue, deals, conversion, leaderboard, recent deals).
5. CLIENT LISTS by status: pending, dispatched, active, on hold, charge back, case study, deactivated, win back.
6. COMMUNICATION: email templates, inbox/history, announcements (GET/POST/DELETE), notifications (GET, POST /notifications/read, admin send to all or one user), chat (channels + direct messages: send, history, unread counts).
7. HR: HR dashboard, employee records/onboarding, leave types, leave requests with approve/reject, team work record, monthly attendance report, HR settings (shifts, weekly offs, holidays, departments, rules), JDs and KPIs, break appeals, payroll/salary.
8. OTHER: training, floor decorum, support tickets, news headlines, business categories, states, floor calls (start/stop + GET /floor-call), games scores (GET/POST /scores), recycle bin (list/restore), system logs (read only), settings (read only).
9. PUSH: Firebase Cloud Messaging (HTTP v1). Send pushes for new announcement, admin notification, leave decision, floor call, chat message, new assignment.

DELIVER
- A staging URL with test data and one login per role (superadmin, admin, editor, floor_manager, support_manager, support_agent, hr, team_lead, agent, qa, closer, web_developer). Never test on live data.
- Full API docs: an OpenAPI/Swagger file or Postman collection with example request and response for every endpoint.
- Order of delivery: first Auth + Attendance + Announcements + Notifications + Devices (this alone lets staff use the app), then Sales/Clients/Communication, then HR/Users/Chat/Other. Send each part as soon as it works; do not wait to finish everything.
- Reply with the list of endpoints you could not map to an existing CRM feature, and the default permissions per role.
