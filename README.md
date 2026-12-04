# SIS CRM (Flutter)

Mobile app for the Systematic IT Solutions CRM: admin panel and employee panel
(clock in/out, breaks, attendance, announcements), permission-driven menu.

- Data is sample data stored on the device until the CRM API is connected (`lib/api/`, `useApi = false`).
- `CRM_SURVEY.md` – notes from reading the live CRM (read-only).
- `api-request-full-crm.md` – the API request for the backend developer.
- iOS: run the "Build iOS IPA (unsigned)" workflow; the IPA is an artifact. It must be signed
  (Sideloadly, AltStore or an Apple developer account) before it installs on an iPhone.

Android: `flutter build apk --release --target-platform android-arm64`
