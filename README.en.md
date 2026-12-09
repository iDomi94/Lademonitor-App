# Lademonitor App

**Language:** English | [Deutsch](README.md)

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL%20v3-blue.svg)](LICENSE)

SwiftUI app for [Lademonitor](https://github.com/iDomi94/Lademonitor-Server) –
a charging session tracking app for an EV. The app supports two modes,
chosen on first launch: a **local-only mode** (all data stays on the
device via SwiftData, no server needed) and a **server mode** acting as a
REST client against the self-hosted Lademonitor backend with bidirectional
sync, so the web UI and the app always show the same state. The mode can
be switched later at any time; local data can be uploaded to a server when
switching.

## TestFlight

Public beta access via TestFlight:
[testflight.apple.com/join/NMbyFTEK](https://testflight.apple.com/join/NMbyFTEK)

## Features

- Dashboard with cost/kWh statistics per month
- View, create, and edit charging sessions
- Manage vehicles, charging providers, and known charging locations
- Consumption display (kWh/100km) per charging session
- Login/registration against your own server – with either your username
  **or** your email address. Token stored securely in the iOS Keychain (the
  server address itself is not sensitive information and is stored in
  UserDefaults)
- Account settings: store and confirm an email address, change your own
  password, and toggle the server's notifications (failed backup, MyŠkoda
  errors, monthly report, digest of charging sessions awaiting review).
  Requires Lademonitor-Server 0.14.0 or newer – against an older server the
  section stays hidden
- "Forgot password": the app requests the link, the new password is then set
  through the link in the email, in a browser
- Record and view the outside temperature per charging session – the basis of
  the "consumption by outside temperature" analysis in the server dashboard
  (from Lademonitor-Server 0.23.0). It means the value **at the start of
  charging**: the consumption the server attributes to a session comes from the
  drive before it. With Home Assistant you get it automatically; here you can
  add it by hand. Works in local-only mode too
- Tires (Settings → Tires): record every tire change with type, date, odometer reading,
  size (front and rear separately for a staggered fitment), brand and model.
  Plus the overview of how long a set was fitted, how many
  kilometres and drives are on it and how old it is since its first mounting,
  and the temperature-adjusted winter-versus-summer comparison. Requires
  Lademonitor-Server 0.26.1 or newer and is available **in server mode only**:
  attributing the drives and adjusting for temperature happens on the server,
  so app and web never show different numbers
- **Tools** tab with the calculator "Is the tariff worth it?": the effective
  price per kWh including the base fee, whether that is cheaper than charging
  without the tariff, and from how many km per month it pays off. Tariff
  price, base fee, km per month and share on the tariff are sliders, and the
  result updates live while dragging. Prefilled from your own sessions; the
  price without tariff can be taken automatically from what you paid at
  providers set to "On the road" (set on the provider). Runs entirely
  on the device, including local-only mode
- **Range calculator** tool: how far you get from charge level A to B at a
  given outside temperature. In server mode (Lademonitor-Server 0.34.0 or
  newer) the consumption follows the server's real-world range curve
  (consumption from the battery, charging loss removed when known); otherwise
  your own average of the last year applies. Plus the dashboard tile
  "Real-world range (100 → 0 %)" per temperature – server mode only, and only
  when exactly one vehicle with a battery capacity is analysed
- **Reimbursement report** tool for a company car: home charges (providers
  with charging place "Home") of a period with kWh, kWh source (wallbox,
  vehicle or estimated) and amount – a flat rate per kWh with "valid from"
  rates or the actual cost, optionally incl. base fees. Share as PDF or CSV.
  Calculated on the device, also in local-only mode; company car details and
  rates sync with Lademonitor-Server 0.35.0 or newer
- **Review** tool: a year or a month in numbers – kWh, cost, distance, average
  price and consumption compared to the previous period, savings compared to a
  combustion car (euros and CO₂), records and distribution. Calculated on the
  device, also in local-only mode. The comparison vehicle lives in the settings
  and syncs with Lademonitor-Server 0.36.0 or newer
- **When you charge** tool: charging starts as a grid of weekday and hour,
  filterable by period, AC/DC and vehicle. Calculated on the device, also in
  local-only mode
- **Charging curve** (server mode, Lademonitor-Server 0.60.0 or newer): power
  per session over time or over battery level; on the dashboard the curve by
  battery level from all charges as a scatter cloud with the mean per 5 %, AC
  and DC separate
- **Data quality** tool (server mode, Lademonitor-Server 0.59.0 or newer, at
  the top of Tools): why numbers are missing or look off, like the web page –
  with editing, merging duplicates (with undo), discarding stuck sessions and
  "Mark as checked"
- Shortcuts for Siri, Spotlight and the Shortcuts app: "Log a charging session
  in Lademonitor" (asks only for kWh and price, saves right away – even while
  the iPhone is locked – then opens the form for review), "What did charging
  cost this month in Lademonitor" (the same figures as the widget), "Last
  charging session in Lademonitor" and "What is due in Lademonitor". They work
  on the data on the device, without network, in both modes
- Charging sessions, vehicles, providers and charging locations deleted on the
  server now disappear from the app on the next sync. Previously they lingered
  as "ghost rows" until you deleted them here too - the app must not infer a
  deletion from an entry merely missing in the server's response, because any
  incomplete response would then silently destroy local data. The server now
  reports deletions explicitly. Requires Lademonitor-Server 0.22.0 or newer;
  against an older server the app behaves as before
- Up to server 0.22.0 the charging session list only ever showed the 200 most
  recent entries (a server-side limit no client ever lifted) - with a current
  server you get all of them, with nothing to configure in the app
- When you sign in to an account this device has never synced with, and data is
  already stored locally, **the app asks first**: upload it, or delete it from
  the device. Previously it silently went into whichever account you had just
  signed in to – on an account switch that included your own charging locations
  and their coordinates. Nothing is ever deleted on the server

## Deployment options

- **Standalone locally:** runs entirely offline on the device, no server
  needed (see local-only mode above)
- **Self-hosted:** your own
  [Lademonitor-Server](https://github.com/iDomi94/Lademonitor-Server), open
  source and run via Docker – full control over your own data
- **Public server** (coming soon at `lademonitor.cloud`): no server operation
  of your own, updates and backups are handled by the operator, ready to go
  instantly without a Docker/domain setup

Server mode (self-hosted or public) additionally provides automatic charging
session detection via Home Assistant and access from the web UI, with
bidirectional synchronization between the app, web UI, and other devices.

## Requirement

None in local-only mode – the app runs entirely offline on the device.

For server mode, a running
[Lademonitor-Server](https://github.com/iDomi94/Lademonitor-Server)
(self-hosted, via Docker). On first launch, enter the server address
(domain, e.g. `lademonitor.example.com` – `https://` is automatically added
if no scheme is specified) as well as the username or email address and the
password of an account registered on the server.

**Note:** Resetting or changing the password signs out every device on the
server. After a change made in the app's own settings this app stays signed in
(the server returns the new token directly, from server 0.14.1); after a reset
via the email link a fresh login is required.

## Project structure

```
Lademonitor/
  Models/Models.swift          - Codable counterpart to the server schemas
  Networking/
    APIClient.swift            - REST calls, attaches the Authorization header
    AppSettings.swift          - Server address (UserDefaults)
    KeychainStore.swift        - Token storage (Keychain)
    SessionManager.swift       - Login/session state
    CurrentLocationProvider.swift
  Views/                       - Dashboard, SessionsList, AddEditSession,
                                  Vehicles-/Providers-/LocationsSettings, Auth,
                                  AccountSettings (email, password,
                                  notifications)
```

## Build

Open the Xcode project (`Lademonitor-App.xcodeproj`) and run it on a
device/simulator. No CocoaPods/SPM setup needed beyond the standard
frameworks.

## License

AGPL-3.0, see [LICENSE](LICENSE) – matching the server repo.
