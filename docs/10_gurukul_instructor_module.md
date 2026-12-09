# 10. Gurukul Instructor Module (persona key: `instructor`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Gurukul Instructor console (`/instructor*` — Dashboard, Academic Studio, Course Builder, Batches & Questions + routed tools Enrollment Requests / Students Roster / Teacher Chat / Batches / Assignments / Certificates, plus the shared academy surfaces) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.9.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`InstructorLandingScreen`** (`lib/screens/instructor/instructor_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid of the 10 surfaces, live "My Gurukul" context card from `GET /v1/teachers/home` + `/earnings`, bottom nav Switch Persona · AI Bot · All Tools), cyan `#0097A7` accents. Routed from `HomeScreen` + ALL persona-switch callbacks. **All 9 finalized personas are now implemented — with this module the generic `PersonaLandingScreen` stub has no roster persona left.**

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §10 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `InstructorDashboardPage`: profile + verification card, courses/published/students tiles, earnings card (gross/commission%/net, next payout, on-hold chip) — `GET /v1/teachers/home` (I1), `/earnings` + `/analytics` (I11)
- [x] **Academic Studio** — `AcademicStudioPage`: my courses (module/lesson/student counts, rating), enquiries desk with Accept, teacher profile edit (`PUT /v1/teachers/me`) — I2, I5, I11
- [x] **Course Builder** — `CourseBuilderPage`: create/edit (title/category/level/price/description), modules sheet (add/delete via `GET .../curriculum`), duplicate, delete — I3-I4
- [x] **Batches & Questions** — `BatchesQuestionsPage`: questions tab (unanswered/answered pills, answer composer sheet → `POST .../questions/{qid}/answers`) + batches tab (list + create) — I7, I9
- [x] **Routed tools** — `EnrollmentRequestsPage` (accept/counter/quote, I5) · `StudentsRosterPage` (roster + certificate issue, single-course pre-select, I6) · `TeacherChatRoomsPage` (rooms + `chat/open` → `ChatThreadPage`, I8) · `Batches` tile → batches tab · `InstructorAssignmentsPage` (grade with 0-100 validation, I10) · `InstructorCertificatesPage` (verify by id + revoke, I12)
- Reuse: student-side academy (catalog/My Learning/questions/chat) already live in the shared `CoursesPage` (docs/01) — not duplicated; certificates issue per student via `POST /v1/teachers/courses/{id}/students/{sid}/certificate`

---

## Implementation Notes (2026-12-09)

- **API methods I1-I12** in `api_service.dart` (instructor block after the milk MV-block).
- **Live server truths (curl-verified, dev instructor account):** `teachers/home`, `courses/mine`, `enquiries`, `students`, `batches`, `assignments`, `earnings`, `analytics`, `me` all **200** with real envelopes — no KYC gate on this family; with a non-instructor session (e.g. the demo web build's farmer token) they return **403 FORBIDDEN_ROLE** and the pages degrade to zeros (same bar as other modules).
- **Tests:** `test/instructor_landing_test.dart` (4) + `test/instructor_module_test.dart` (7) — enquiry accept POST path, question answer body, grade validation + body, certificate-issue path asserted. **Live Playwright** `test_instructor.py` (17 checks ×2). Full suite 230/230, `flutter analyze` clean.

---

## App Design & Theme

Reference images: `images_reference/profile_switch/profile_switch.png` (Teacher persona tile — cyan `#0097A7` on `#E0F7FA`), `images_reference/menu/menu.png` (Courses tile — amber `#F57C00` on `#FFF3E0`; My Learning — sky `#0288D1` on `#E1F5FE`). Shared tokens: `docs/12_app_design_theme.md`.

- **Persona identity:** cyan accent (`#0097A7` / `#E0F7FA`) for studio and course-builder UI; shared emerald brand header.
- **Course cards:** thumbnail, title, module/lesson count, enrollment count, rating stars, status pill (Draft = grey, Published = green).
- **Course builder:** step indicator chips (`1. Details → 2. Modules → 3. Lessons → 4. Publish`) reused from the registration wizard; rounded inputs with pastel leading icons; `+ Add Module` outlined CTA; `Publish Course →` emerald gradient.
- **Batches & Q&A:** question list with answered (green) / unanswered (amber) pills; answer composer in a bottom sheet with green send CTA.
- **Certificates & reviews:** certificate card with download row; review list with star rows and reply composer.

---

## Web App Parity (`http://65.20.92.22:5173` — scope per `mainfeatures.md` §3.9)

The web **Gurukul Instructor** menu defines the active options — mobile persona grid mirrors it:

| Web option | Web route | Mobile tile |
| :--- | :--- | :--- |
| Dashboard | `/instructor/dashboard` | Dashboard |
| Academic Studio — instructor console home | `/instructor/home` | Academic Studio |
| Course Builder — create/edit/publish courses | `/instructor/courses` (+ `/instructor/course-builder`, `/instructor/courses/:id/edit`) | Course Builder |
| Batches & Questions — enquiries desk | `/instructor/enquiries` | Batches & Questions |

**Routed instructor tools (active, outside the sidebar menu):** Enrollment Requests (`/instructor/enrollment-requests`), Students Roster (`/instructor/students`), Teacher Chat (`/instructor/chat`), Batches (`/instructor/batches`), Assignments (`/instructor/assignments`), Certificates (`/instructor/certificates`).

**Shared academy surfaces (student side, live):** course catalog `/academy`, My Learning `/academy/my-learning`, instructor profiles `/academy/instructors/:id`, course player `/academy/courses/:id/learn`, course certificate `/academy/courses/:id/certificate`.

> **In-app status (all personas):** the student side is live in the shared `CoursesPage` (docs/01 §2.3) — catalog plus **My Learning** with sub-pills **My Courses** (grouped `GET /v1/courses/my-learning`: continue/free/paid/awaiting/completed, `GET /v1/courses/mine` fallback), **Saved Courses** (`savedCourses` group), **My Questions** (`GET /v1/courses/my-questions`, ask → `POST /v1/courses/{id}/questions`) and **Chat with Instructor** (`POST /v1/courses/{id}/chat` → generic `ChatThreadPage` on `/v1/chat/rooms/{id}/messages`). The instructor-side console above remains pending.

Theme: cyan accent (`#0097A7` / `#E0F7FA`) per the Teacher persona tile in `images_reference/profile_switch/profile_switch.png`.
