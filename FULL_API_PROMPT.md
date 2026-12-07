You are working inside the codebase of our live CRM (https://systematicitsolutions.com/crm/admin/). Your job: ADD a mobile JSON API so our Flutter app can connect to this CRM's server and data. Do not change the existing CRM.

HARD RULES (read first)
1. Do NOT modify, rename, move or delete any existing file, route, controller, model, view, migration, config or database table/column. The web CRM must behave exactly as before.
2. Only ADD new files: new API controllers, new route file (routes/api_mobile.php or similar, registered with the smallest possible addition), new API resources/transformers, and, only if unavoidable, ONE new migration that creates new tables (never alters existing ones), e.g. api_tokens/personal_access_tokens, device_tokens, game_scores, offline-sync log. If an existing file must be touched at all (for example to register the new route file or enable the token package), keep it to a one-line change and list it for me.
3. Reuse the existing models, validation rules, permission checks and business logic by calling them from the new controllers. Do not duplicate or reimplement business rules (attendance lateness, half day, deductions, leave rules, etc.); call the existing code or the same queries.
4. Work on a staging copy / local database, never on live data. Do not run anything destructive. Do not seed or delete real records.
5. Never return card numbers or CVV in any response.

API CONTRACT
- Base path /api/v1, JSON only, HTTPS, token auth (Sanctum/Passport or the simplest token method already available): header "Authorization: Bearer <token>".
- Response envelope: {"ok":true,"data":...,"message":""}. Errors: {"ok":false,"message":"...","errors":{"field":["..."]}} with HTTP 401 (bad/expired token), 403 (no permission), 422 (validation), 404, 500.
- Enforce the same menu permissions as the web (31 permission keys, 12 roles) on the server for every endpoint.
- Lists: page, per_page, search, filters, sort; include id and updated_at. Writes: create, update, soft delete (recycle bin) and restore, using the same fields and validation as the web forms.
- Timestamps ISO-8601 with offset, timezone Asia/Karachi. Attendance time is set by the server; also accept optional "occurred_at" on attendance POSTs (offline queue): reject if in the future or older than 24 hours; duplicates return 422 with a clear message.

ENDPOINTS, mirroring every page of the admin and employee panels
1. AUTH: POST /auth/login (email or username + password) -> token, user (id, name, email, role, designation, department, salary, active, disable_message), permissions[] (the exact menu permission keys), company, server_time. POST /auth/logout, GET /me, POST /me/password, POST /devices (FCM token + platform). Disabled users get their disable message.
2. ATTENDANCE: POST /attendance/clock-in, /clock-out, /break/start, /break/end; GET /attendance/today; GET /attendance?from&to&user_id; GET /attendance/summary?month&user_id (present, late, half day, absent, leave, hours, deduction, net pay using the CRM's own rules). Record shape: {id,user_id,date,clock_in,clock_out,breaks:[{start,end}]}. Reject double clock-in and clock-out during an open break.
3. USERS/ROLES: CRUD users, role, per-user permission switches, active/disable + message, salary, linked sales performer.
4. SALES: deals, leads, transferred leads, Viewrec signups, sales team, sales history, wallet, dashboard/overview figures (target, revenue, deals, avg deal, conversion, leaderboard, recent deals).
5. CLIENT LISTS by status: pending, dispatched, active, on hold, charge back, case study, deactivated, win back.
6. COMMUNICATION: email templates, inbox/history, announcements (GET/POST/DELETE), notifications (GET, POST /notifications/read, admin send to all or one user), chat (channels General/Sales Floor/Support + direct messages: send, history, unread counts).
7. HR: dashboard, employee records/onboarding, leave types, leave requests with approve/reject, team work record, monthly attendance report grid, HR settings (shifts, weekly offs, holidays, departments, rules), JDs and KPIs, break appeals, payroll/salary.
8. OTHER: training, floor decorum, support tickets, news headlines, business categories, states, floor calls (start/stop + GET /floor-call), game scores (GET/POST /scores, new table), recycle bin (list/restore), system logs (read only), settings (read only).
9. PUSH: Firebase Cloud Messaging HTTP v1 (service account kept on the server only) for new announcement, admin notification, leave decision, floor call, chat message, new assignment. Hook it from the new API code only; do not edit the existing web flows. If a push must be triggered from an existing web action, tell me and propose the smallest additive hook (an event listener) instead of editing that code.

ORDER OF WORK (send each batch as soon as it works, do not wait for the whole thing)
Batch 1: auth, attendance, announcements, notifications, devices. Batch 2: sales, client lists, communication. Batch 3: HR, users, chat, floor calls, recycle bin, logs, settings, scores.

DELIVER
- The new files only, plus a list of every existing file touched (ideally none or one route-registration line).
- Postman collection or OpenAPI file with an example request and response for every endpoint.
- Test logins on staging, one per role: superadmin, admin, editor, floor_manager, support_manager, support_agent, hr, team_lead, agent, qa, closer, web_developer.
- A short note listing anything in the CRM you could not map to an endpoint, and the default permission set for each role.
