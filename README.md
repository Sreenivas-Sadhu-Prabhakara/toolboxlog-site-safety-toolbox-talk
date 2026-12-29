# ToolboxLog — Site Safety, Toolbox-Talk & Incident Register

Part of **[Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/)** — open-source software for micro and small businesses in India and the Philippines.

An offline Flutter app for construction contractors and site safety officers. It keeps the Construction Safety & Health paper trail that a client audit or an accident investigation asks for — toolbox talks and attendance, PPE issue, inductions, near-misses and incidents — in an **append-only, tamper-evident register** on the device, tracks the statutory **reporting deadline** on every incident, and compiles a **CSHP working file** you can copy out for your audit folder.

## What it does

- **One append-only register.** Every event is a line in a log that can only be added to. No edit, no delete, no back-dating. A mistake is fixed by a new entry that supersedes the old one; the old one stays in the record, struck through. Every total (how many talks, how much PPE, which incidents are overdue) is **replayed from the log**, never a stored running total that could drift.
- **Tamper-evident.** Each entry carries the SHA-256 hash of the previous entry plus its own content (canonical form tagged `toolboxlog-entry-v1`). Edit, insert, delete or reorder an entry in the saved file and the register stops verifying; the app names the exact entry where the chain breaks.
- **Toolbox talks with attendance** by worker, taken from the roster so a worker is never counted twice.
- **PPE issue** with an exact whole-piece quantity, and **inductions**, both attached to a roster worker.
- **Near-misses and incidents.** An incident snapshots the reporting rule in force when it is logged, then counts down to the notice deadline: *within time*, *overdue*, *reported on time* or *reported late* — always showing the rule it used.
- **CSHP working file** — a plain-text document with the roster, talks, PPE, inductions, incidents and the integrity result, ready to copy out.

## Who it's for

Site safety officers, small and mid-size construction contractors, and project-management consultants (PMCs) on sites in India and the Philippines who must show a Construction Safety & Health paper trail.

## The named rules it implements

Deadlines are **user-editable parameters**, each shown in the app with its source and a *verified* flag, and an unset or unverified rule produces a **DRAFT** result that is never judged as "on time". The compiled CSHP file states plainly that it is this tool's own working layout, **not** a prescribed government form. Nothing below makes you compliant; the app shows the rule and the deadline, and the report and the judgement remain yours.

| Rule | What the app does | Source | Checked |
|------|-------------------|--------|---------|
| **RA 11058** and **DOLE Department Order 252-25** (revised IRR), with **Department Order 13 s.1998** for construction (Philippines) | Cited in the CSHP file; the app notes that since March 2026 the CSHP is filed online with DOLE before work starts, free of charge. | leglobal.law summary of DO 252-25 — https://leglobal.law/2025/06/24/philippines-stricter-rules-safer-workplaces-tightening-of-occupational-safety-and-health-standards-under-do-252-25-or-the-revised-implementing-rules-and-regulations-of-r-a-no-11058/ · Online CSHP filing — https://newswav.com/article/dole-streamlines-construction-safety-compliance-with-online-filing-A2603_3LCFZ4 | 2026-12-22 (`law_check`) |
| **PH accident-report deadlines (DO 252-25)** | **Left unset on purpose** — not confirmed when the tool was built. The app refuses to compute a Philippine deadline and shows DRAFT / "look up the rule". The user can enter the real value, which is then shown as their own asserted figure. | Not confirmed (`law_check`: DOLE site blocks automated reading) | 2026-12-22 |
| **OSH Code 2020 and the OSH (Central) Rules, 2026** (India; the BOCW Act 1996 is repealed) | Seeded India defaults: a **death** is reportable **immediately** (Form XI); a **serious injury** (48h+ off work) within **12 hours after those 48 hours** (modelled as 60h from the event, assuming continuous absence); a **dangerous occurrence** within **12 hours**. Shown as Central Rules — your State may differ. | OSH (Central) Rules, 2026 (PRS India) — https://prsindia.org/files/bills_acts/bills_parliament/2026/Occupational_Safety_Rules,%202026.pdf · https://prsindia.org/billtrack/the-occupational-safety-health-and-working-conditions-central-rules-2026 | 2026-05-09 (rules notified); confirmed in `law_check` 2026-12-22 |
| **Four Labour Codes in force (21 Nov 2025)** | Context only: the app cites the OSH Code, not the repealed Acts, and flags that State rules vary. | Cyril Amarchand client alert — https://www.cyrilshroff.com/wp-content/uploads/2026/05/Client-Alert-Labour-Codes-Implementation-of-Rules.pdf | 2026-12-22 (`law_check`) |

The seeded India serious-injury deadline is this tool's own reading of "within 12 hours after the injury keeps the worker off work for 48 hours". It assumes the 48-hour absence starts at the event, so it times the deadline at 60 hours; where absence started later, edit the rule. Treat every seeded figure as a starting point to **confirm against the current text and your State's rules** before relying on it.

## Install and run

Flutter 3.44+ (Dart SDK ^3.12.1). Standard-library and three pure/plugin dependencies only (`shared_preferences`, `crypto`, `flutter_lints`).

```sh
flutter pub get
flutter run                 # on a connected phone or emulator

flutter test                # register, hash-chain, deadline and UI tests
flutter analyze             # clean

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

The project layout follows the Open MSME Flutter convention: pure-Dart logic in `lib/domain/` (no Flutter imports), device storage in `lib/data/`, UI in `lib/ui/`, tests in `test/`, and the Pages explainer in `docs/`.

## Scope and accuracy (what it does NOT do)

- **It is not the official CSHP form.** The compiled file is this tool's own working layout and says so; check it against the current prescribed form before filing.
- **It does not make you compliant, certified or eligible.** It records events and shows rules; it files nothing and decides nothing.
- **It does not capture photos, thumbprints or GPS.** Attendance is recorded by name from the roster. Keep your signed or thumbprinted paper sheets as the biometric evidence; the app lets you note where they are filed.
- **It does not sync between devices** and has no server. The register lives on one device. There is no cloud backup — copy the CSHP file out as your backup, and if the device is lost or wiped the register goes with it.
- **It makes no network calls.** All data — worker names, site IDs, incident records — stays on the device. That data is readable by anyone with access to this device and the app; no identifier is sent anywhere or written to any filename.
- **It is not an accounting, payroll or legal-advice tool.** It does not calculate or display the Philippine daily non-compliance fine (PHP 100,000 under DO 252-25) or any other penalty; that figure is named here only to point you to the current rules.

## License

MIT — see [LICENSE](LICENSE).
