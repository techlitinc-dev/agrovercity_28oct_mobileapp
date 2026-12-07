# 10. Gurukul Instructor Module (persona key: `instructor`)

Base URL: `http://65.20.92.22:8000`
Swagger docs: `http://65.20.92.22:8000/docs#/`
OpenAPI spec: `http://65.20.92.22:8000/openapi.json`

> **Parity policy (docs/11 §Scope & Parity Policy):** when this module is built, every page/tab/option of the web Gurukul Instructor console (`/instructor*` — Dashboard, Academic Studio, Course Builder, Batches & Questions + routed tools Enrollment Requests / Students Roster / Teacher Chat / Batches / Assignments / Certificates, plus the shared academy surfaces) must be mirrored 1:1 — verbatim labels per `docs/13`, same dialogs and API calls. Scope = `mainfeatures.md` §3.9.

**Status legend**
- `[x]` = UI + API wired (live or with mock fallback)
- `[~]` = stub only (UI placeholder added, "Coming Soon" sheet — endpoints listed below are the wiring targets)
- `[ ]` = not started

App entry: stub grid in `lib/screens/persona_landing_screen.dart`.

**Labeling (mandatory):** feature names use the website's exact sidebar labels from `docs/13_web_canonical_labels.md` §10 (verbatim, as-is); the app renders these labels.

---

- [~] **Dashboard** — `GET /v1/users/me/dashboard/instructor`
- [~] **Academic Studio** — `GET /v1/courses/mine`, `GET /v1/courses/purchased/list`, teacher profile via instructor profile endpoints, enquiries `POST /v1/teachers/enquiries/{enquiry_id}/accept`
- [~] **Course Builder** — `POST/GET /v1/courses`, `PUT/DELETE /v1/courses/{course_id}`, `POST .../duplicate`, `POST .../modules`, `PUT/DELETE .../modules/{module_id}`, `POST .../assignments`, `GET .../curriculum`, `POST .../lessons/{lesson_id}/progress`
- [~] **Batches & Questions** — `GET/POST /v1/courses/{course_id}/questions`, `POST .../questions/{question_id}/answers`, `GET /v1/courses/my-questions`, enrollments via `POST /v1/courses/{course_id}/enroll`, progress `GET /v1/courses/{course_id}/progress`
- Routed instructor tools (active on web per `mainfeatures.md` §3.9): Enrollment Requests, Students Roster, Teacher Chat, Batches, Assignments, Certificates
- Supporting: purchases `POST /v1/courses/{course_id}/purchase`, `POST /v1/courses/purchases/verify`, certificate `GET /v1/courses/{course_id}/certificate`, reviews `GET/POST /v1/courses/{course_id}/reviews`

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
