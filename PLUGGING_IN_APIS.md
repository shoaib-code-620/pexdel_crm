# Plugging in the developer's APIs

Everything for the CRM modules (leads, deals, viewrec, tickets, leaves, categories and so on) goes
through one table: `lib/api/module_plug.dart`.

## Switch a module on

1. Open the developer's `openapi.yaml` and check the module's path and field names.
2. In `ModulePlug.endpoints`, fix the path if it is different.
3. If a field has another name on the server, add `rename: {'phone': 'phone_number'}` (app key -> server key).
4. Add the module id to `ModulePlug.live`.
5. Run `flutter test` and then build. The LOCAL tag disappears from that section by itself.

## What happens when a module is switched on

- Opening the screen, pulling down, and every app refresh download the module (all pages, 100 per page).
- Creating, editing and deleting call the server. If the server refuses, the app shows the server's message
  and reloads the real data, so the screen never shows something that was not saved.
- If the server is unreachable or answers something unexpected, the saved copy stays on screen.
- Related records such as `closed_by: {id, name}` show as the name. Missing fields become empty text.
  True/false for Yes/No dropdowns is handled. Unknown extra fields are kept.
- Client pages (Pending Sales, Active Customers and so on) are the deals module filtered by client status.

## Screens that are not plain lists

Dashboard, staff list, users and permissions, HR dashboard and reports, chat, wallet, games, floor calls,
recycle bin, logs and settings each need their own small wiring when their endpoints exist. When one is
done, add its drawer id (see `shell.dart`) to `ModulePlug.liveScreens` so its LOCAL tag goes away.

## Not switched on yet

`ModulePlug.live` is empty on purpose: nothing changes until an endpoint is confirmed.
