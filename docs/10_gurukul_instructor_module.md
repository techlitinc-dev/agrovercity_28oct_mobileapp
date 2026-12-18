# 10. Gurukul Instructor Module (persona key: `instructor`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Gurukul Instructor console (`/instructor*` — Dashboard, Academic Studio, Course Builder, Batches & Questions + routed tools Enrollment Requests / Students Roster / Teacher Chat / Batches / Assignments / Certificates, plus the shared academy surfaces) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.9.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: **`InstructorLandingScreen`** (`lib/screens/instructor/instructor_landing_screen.dart`) — the Farmer landing layout end-to-end (emerald header + search, banner carousel, All Services grid, live "My Gurukul" context card from `GET /v1/teachers/home` + `/earnings`, bottom nav Switch Persona · AI Bot · All Tools), cyan `#0097A7` accents. Routed from `HomeScreen` + ALL persona-switch callbacks. **All 9 finalized personas are now implemented — with this module the generic `PersonaLandingScreen` stub has no roster persona left.**
> **2026-12-15 reliability pass:** create forms start **empty** with per-field trilingual hints (create-course category no longer pre-fills 'General' — the service falls back only when left blank), and the My Courses list renders the shared `LoadErrorState` (message + Retry) on load failure instead of a silent empty screen — `ApiService.lastLoadError('instructor.courses')`, 8 s `listTimeout` (pattern in docs/02 intro).

**Home All Services scope (2026-12-10, trimmed to website-sidebar parity):** the landing grid + "See all" sheet show only the **4 core surfaces** — Dashboard · Academic Studio · Course Builder · Batches & Questions (`mainfeatures.md` §3.9 core four). The following were **removed from the home page**: Course Catalog, Certificates, Assignments, Batches, Teacher Chat, Students Roster, Enrollment Requests. The routed-tool **pages stay in the app** and remain reachable via **Academic Studio → Console Modules** (Enrollment Requests, Course Learners/Students Roster, Questions Desk, Live Sessions/Batches, Assignments, Certificates) — only the home shortcuts are gone. The canonical `persona_menu.dart` instructor list mirrors the same 4.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §10 (verbatim, as-is); the app renders these labels.

---

- [x] **Dashboard** — `InstructorDashboardPage`: three stat cards only — **My courses** (count), **Students** (count), **Open enquiries** (count, amber accent) — plus a **"Go to"** quick-link grid: Academic Studio, Course Builder, Batches & Questions. **No earnings block** (website dashboard has none). Data: `GET /v1/teachers/courses/mine` (I2) + `/students` (I6) + `/enquiries` (I5)
- [x] **Academic Studio** — `AcademicStudioPage` (website `InstructorConsoleHome` parity): **Create Course** button + **Learner view** (opens the shared academy catalog `CoursesPage`), **My Courses** list (status chips), and the **Console Modules** grid — Enrollment Requests, Course Learners, Questions Desk, Live Sessions, Assignments, Certificates
- [x] **Create Course sheet** — `InstructorCreateCourseSheet` (shared by Studio + Builder): **Course title \***, **Crop / topic**, **Language** (Hindi/Marathi/English), **Access** (Free — instant enrolment / Paid — learner pays you directly), **Listed price (INR) \*** (required when Paid; Free shows ₹0) → `POST /v1/courses` (`createCourse`, returns the created course) — **then the sheet immediately publishes the course** (`PUT /v1/courses/{id}` {status: `published`}, 2026-12-18, user decision). **Why:** the server creates courses as **`pendingReview`**, and the student-side catalog (`GET /v1/courses` — the Courses tile /academy) **only serves `published` courses** (live-verified 2026-12-18: a freshly created course is invisible to learners, including under its category filter, until published); previously the only publish path was the builder's toggle, so teacher-created courses silently never reached students. Self-publish is teacher-allowed server-side (no admin gate); a publish failure leaves the course `pendingReview` (never lost) with a toast pointing to the builder's Publish toggle as the retry. Success toast: *"Course published — it is now visible in the Courses catalog under its category."* The teacher's category then appears in the catalog's Category dropdown automatically (options derive from the live courses); website parity: after create, the builder opens
- [x] **Course Builder** — `CourseBuilderPage` (website `CourseBuilderHomePage` parity): Create Course + Learner view buttons, My Courses management — modules sheet (add/delete via `GET .../curriculum`), **Submit for Review** (draft/rejected → `pendingReview`), **Publish/Unpublish** toggle, edit (title/category/level/price/description), duplicate, delete — I3-I4 + `setCourseStatus` (`PUT /v1/courses/{id}` {status}; CourseStatus enum: draft/pendingReview/published/unpublished/rejected/archived)
- [x] **Batches & Questions** — `BatchesQuestionsPage`: questions tab (unanswered/answered pills, answer composer sheet → `POST .../questions/{qid}/answers`) + batches tab (list + create) — I7, I9
- [x] **Routed tools** — `EnrollmentRequestsPage` (accept/counter/quote, I5) · `StudentsRosterPage` (roster + certificate issue, single-course pre-select, I6) · `TeacherChatRoomsPage` (rooms + `chat/open` → `ChatThreadPage`, I8) · `Batches` tile → batches tab · `InstructorAssignmentsPage` (grade with 0-100 validation, I10) · `InstructorCertificatesPage` (verify by id + revoke, I12)
- Reuse: student-side academy (catalog/My Learning/questions/chat) already live in the shared `CoursesPage` (docs/01) — not duplicated; certificates issue per student via `POST /v1/teachers/courses/{id}/students/{sid}/certificate`

---

## Implementation Notes (2026-12-10) — Home All Services trim

The landing "All Services" grid + "See all" sheet now show only the **4 core surfaces** (Dashboard · Academic Studio · Course Builder · Batches & Questions — website sidebar parity). Removed from the home page: Course Catalog, Certificates, Assignments, Batches, Teacher Chat, Students Roster, Enrollment Requests. The pages themselves are untouched and stay reachable via **Academic Studio → Console Modules** (except Teacher Chat, which remains routable via `openInstructorFeature` but has no home/console link). `persona_menu.dart` instructor list trimmed to the same 4. Tests: `test/instructor_landing_test.dart` asserts the 4 present + 6 removed-absent; suite 242/242, analyze clean.

## Implementation Notes (2026-12-10) — Dashboard/Studio/Builder restructure

Re-aligned the three console pages with the website sources (`/src/views/academy/InstructorDashboard.tsx`, `InstructorConsoleHome.tsx`, `CourseBuilderHomePage.tsx`, fetched from the Vite dev server):
- **Dashboard** now shows only the three website stat cards (My courses / Students / Open enquiries, the latter amber-accented) + the **Go to** grid (Academic Studio · Course Builder · Batches & Questions). The earnings card, profile/verification card and Published tile were **removed** — the website dashboard has none of them (earnings stay reachable via the routed tools, not on the dashboard).
- **Academic Studio** rebuilt as the console home: Create Course + Learner view buttons, My Courses list, and the six **Console Modules** (Enrollment Requests · Course Learners · Questions Desk · Live Sessions · Assignments · Certificates). The old enquiries-accept list and teacher-profile edit moved out (enquiries are covered by Enrollment Requests / Questions Desk).
- **Create Course** is a shared bottom sheet (`create_course_sheet.dart`) used by both Studio and Builder: title\* / crop-topic / language / access / listed-price\* — submitted to **`POST /v1/courses`** (the website's `courses.create`, academy module with `language`+`accessType`), replacing the app's earlier `/v1/teachers/courses/create` path. **2026-12-18: the sheet then auto-publishes** (`setCourseStatus(id, 'published')`) — the server creates `pendingReview` and the student catalog only serves `published`, so this guarantees teacher-created courses (and their categories) appear in the Courses tile immediately (live-verified; publish failure → stays `pendingReview` with the builder Publish toggle as retry). After create the Course Builder opens (website behavior).
- **Course Builder** gained the publish lifecycle: Submit for Review (draft/rejected → `pendingReview`), Publish/Unpublish toggle via `setCourseStatus` (`PUT /v1/courses/{id}` {status}), plus the edit dialog, modules sheet, duplicate and delete.
- Router aliases added: `Course Learners`/`Questions Desk`/`Live Sessions` tile titles resolve to the roster / questions tab / batches tab respectively.
- Tests: `test/instructor_module_test.dart` dashboard+studio cases rewritten for the new layouts (incl. create-sheet POST body assertion `{title, category, accessType, priceRupees, language}`), `test/instructor_landing_test.dart` builder case updated (Create Course + Learner view replace the New-Course FAB). Live Playwright `test_instructor.py` rewritten — 30 checks (stats, Go-to, no-earnings, six console modules, create-form fields, short-title POST guard) ×2 runs. Suite 242/242, `flutter analyze` clean.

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
