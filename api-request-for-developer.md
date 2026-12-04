Subject: REST APIs needed for the new Attendance mobile app (Flutter)

Hi,

We are building a mobile app (Android and iOS) for the CRM's attendance side. It has an **Admin** role and an **Employee** role. Please build the REST APIs below and send me the documentation (a Postman collection or Swagger/OpenAPI link is best) with a test base URL and one test admin account and one test employee account.

## General requirements
- JSON requests and responses, HTTPS only.
- Token auth: login returns a token (JWT or similar) that the app sends as `Authorization: Bearer <token>`.
- Consistent error format, for example `{ "message": "..." }`, with proper status codes (401 = not logged in, 403 = not allowed, 422 = validation).
- All timestamps in ISO 8601 with timezone (UTC preferred), for example `2026-12-04T09:02:11Z`.
- Role checks on the server: employees must only ever see and change their own attendance. Admin endpoints must reject employees.
- Lists should support pagination (`page`, `per_page`).

## 1. Auth (both roles)
- `POST /auth/login`: `email` and `password`. Returns `token` and `user` (`id`, `name`, `email`, `role` = admin | employee).
- `GET /auth/me`: the current user.
- `POST /auth/logout`: invalidates the token.

## 2. Employee: clock in / out and breaks
- `GET /attendance/today`: today's record for the logged-in user, or null. Returns `id`, `date`, `clock_in`, `clock_out`, `breaks[]` (each with `start`, `end`), and the current status (not_started | working | on_break | finished).
- `POST /attendance/clock-in`: starts the day. Reject if already clocked in today.
- `POST /attendance/clock-out`: ends the day. If a break is open, close it automatically.
- `POST /attendance/break/start`: reject if not clocked in or already on break.
- `POST /attendance/break/end`
- `GET /attendance/me?from=&to=`: own attendance history. Each record includes total worked time and total break time.

Please tell me: the server should be the source of truth for the time (do not trust the phone clock). Is there a limit on the number or length of breaks per day?

## 3. Admin: attendance
- `GET /attendance?date=YYYY-MM-DD&user_id=`: all employees' records for a day, or for one employee over a range (`from`, `to`). Include employee name, clock in/out, every break, worked time and break time.
- `GET /attendance/summary?date=`: counts for the dashboard: total employees, present, working now, on break, absent, late.
- Optional (nice to have): an endpoint for an admin to correct or add an attendance record manually.

## 4. Admin: user management
- `GET /users`: list (name, email, role, salary, active).
- `POST /users`: create (name, email, password, role, salary).
- `PUT /users/{id}`: edit, including activate / deactivate.
- `DELETE /users/{id}`
A deactivated user must not be able to log in.

## 5. Announcements
- `GET /announcements`: all users can read.
- `POST /announcements`: admin only (`title`, `body`).
- `DELETE /announcements/{id}`: admin only.
Creating an announcement should also trigger a push notification to all employees.

## 6. Notifications and push
- `GET /notifications`: the logged-in user's notifications (their own and the ones sent to everyone), with a `read` flag, newest first.
- `POST /notifications`: admin only. `title`, `body`, and optional `user_id` (empty = everyone). Also sends a push.
- `POST /notifications/read-all`: mark all as read for the current user.
- `POST /devices`: the app registers its push token (`token`, `platform` = android | ios) after login. Remove the token on logout.
- Push delivery via **Firebase Cloud Messaging**. Please send me the Firebase project details or add me to the Firebase project so I can get `google-services.json` (Android) and `GoogleService-Info.plist` (iOS).

## 7. What I need back
1. The full API documentation with example requests and responses.
2. Base URL for a test environment.
3. Test accounts: one admin and one employee.
4. Firebase project access for push notifications.
5. A rough date for when these will be ready, and a list of any endpoints above you cannot build.

If you would rather name the fields and paths differently, that is fine. Just document the final version, and I will adapt the app to it.

Thanks!
