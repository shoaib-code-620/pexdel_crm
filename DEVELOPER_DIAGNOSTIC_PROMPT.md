You are working inside the codebase of our live CRM (https://systematicitsolutions.com/crm). We are building a mobile app for it and need to understand exactly what the server already exposes. THIS IS A READ-ONLY INVESTIGATION.

RULES
- Do NOT modify, create, rename or delete any file, route, migration, config or database record. Do not run migrations, seeders, artisan commands that write, or any request that creates or changes data.
- Do NOT paste secrets (.env values, API keys, passwords, tokens, database credentials, private keys). If you need to mention one, say only that it exists and where.
- Only read code, list routes and describe. Reply with a clear written report.

WHAT WE SAW FROM OUTSIDE
- https://systematicitsolutions.com/crm shows the public Sales Performance Scoreboard page.
- Routes are prefixed with the company, for example /crm/systematic-it/rush-hour/status (returns {"active":false}). /crm/api is treated as a company name and fails with "No query results for model [App\Models\Company]".
- Every API-style path we tried returns Laravel's 404 JSON "The route ... could not be found", for example /crm/api/v1/me, /crm/api/v1/auth/login, /crm/api/login, /crm/api/attendance/today, /crm/systematic-it/api/v1/me, /crm/systematic-it/api/login, /crm/admin/api/login.
- We were told the APIs are live. We cannot find them.

PLEASE ANSWER EACH OF THESE
1. Routes: list every route that returns JSON or is meant for a mobile or external client (run `php artisan route:list --json`, or read routes/api.php and any other route files). For each: method, full URL path as it works on the live server (including the company prefix if any), controller, middleware, and whether it needs a token or a session.
2. Where is the API actually deployed? Give the exact base URL a mobile app should call (for example https://.../crm/systematic-it/api/...). Is routes/api.php registered, and with what prefix? Is it deployed on the live server, on a staging server, or only on your machine or a branch?
3. Authentication: how does a user log in through the API (Sanctum, Passport, JWT, session)? Give the login endpoint and show the exact request body and the exact JSON response of a successful login, using fake values. How is the token sent on later requests (header name)? How long does it last?
4. Attendance: which endpoints exist for clock in, clock out, break start, break end, today's record and history? For each give the request body and a sample JSON response. Where is the lateness, half-day and salary logic, and can the API return its results?
5. Which of these already exist as endpoints: announcements, notifications, users and permissions, deals, leads, Viewrec, sales team, wallet, dashboard figures, HR and leaves, chat, floor calls, recycle bin, logs, settings? List what is done and what is missing.
6. How do the 12 roles and the 31 menu permissions work in the code? Show the role-to-permission mapping and how the API checks it.
7. Is there anything that blocks a mobile app: CORS, a firewall or CDN rule (the server header says hcdn), IP allow-lists, CSRF, rate limits, a maintenance mode, or HTTPS issues?
8. Is there API documentation (Swagger, OpenAPI, Postman, README)? If so, include or attach it.
9. Give one working example request for the login and one for clock-in as curl commands with fake values, and the real base URL.
10. List anything we asked for earlier that you have NOT built yet, and your honest estimate of when it will be ready.

FORMAT
Reply with a short summary first (what exists, what does not, the real base URL), then the detailed answers numbered 1 to 10. If something does not exist, say "not built" instead of guessing.
