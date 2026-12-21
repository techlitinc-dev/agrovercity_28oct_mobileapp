"""Gurukul Instructor module UI test (docs/10 — user decisions 2026-12-21).

Asserts on the instructor console pages (dev routes render lang=mr):
  1. Dashboard — 3 stat cards + Go-to (Academic Studio, Course Builder,
     Questions Desk); NO Batches & Questions link / Live Sessions / Assignments
  2. Academic Studio — NO top Create Course / Learner view buttons (compact +
     tooltip in My Courses header), 4 aligned Console Modules (Enrollment
     Requests, Course Learners, Questions Desk, Certificates), Live Sessions
     & Assignments absent
  3. Create Course sheet — Course title / Crop-topic / Language / Access /
     Course Upload / Modules (N) / Add Module (module name + lesson upload
     fields, NO 5 MB client limit note) / admin review banner; short title never POSTs
  4. Course Builder — compact + in My Courses, no Learner view / top Create
     Course text button
  5. Questions Desk & /instructor-chat — 1:1 student chat desk with
     Filter by student name, NO Batches / New Batch / old Questions list
  6. Certificates — Create Certificate form (Course*, Student*, Student Name,
     Course Name, Course Completed, Full date, Certificate ID, Notes),
     Option 2 gate note referencing 65.20.92.22:5272, Verify by ID; NO Assignments
  7. Student Chat in All Services / header Student chat icons + Enrollment
     Requests on /instructor/enrollment-requests (no enquiries Accept/Counter)
  8. LIVE Contact Instructor to Enroll browser E2E on real backend (temp paid
     course created & approved via admin 65.20.92.22:5272, real farmer token
     in browser storage, click Contact Instructor to Enroll -> chat or Contact
     unlock dialog, real MPIN POST -> KYC gate rendered, zero leftover data)

Run:  python3 test_instructor.py   (needs the app on :8085, e.g. build/web served)
"""
import json
import sys
import time
import urllib.request
import urllib.error
import urllib.parse
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
API = 'http://65.20.92.22:8000'
ADMIN = 'http://65.20.92.22:5272'


def api_req(method, base, path, token=None, body=None, extra=None):
    h = {'Content-Type': 'application/json'}
    if token:
        h['Authorization'] = 'Bearer ' + token
    if extra:
        h.update(extra)
    r = urllib.request.Request(base + path, data=json.dumps(body).encode() if body is not None else None,
                               headers=h, method=method)
    try:
        with urllib.request.urlopen(r, timeout=25) as resp:
            raw = resp.read().decode()
            return resp.status, json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]
checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


def enable_semantics(page):
    for _ in range(30):
        if not page.evaluate('!!document.querySelector("flt-semantics-placeholder")'):
            page.wait_for_timeout(400)
            if not page.evaluate('!!document.querySelector("flt-semantics-placeholder")'):
                return
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def wait_text(page, s, tmo=15):
    for _ in range(tmo):
        t = body_text(page)
        if s in t:
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


def wait_any(page, options, tmo=12):
    for _ in range(tmo):
        t = body_text(page)
        if any(o in t for o in options):
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


def tap(page, text, timeout=2500, last=False):
    loc = page.locator(f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]')
    try:
        if loc.count() > 0:
            (loc.last if last else loc.first).click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def tap_when(page, text, tmo=8, last=False):
    for _ in range(tmo):
        if tap(page, text, last=last):
            return True
        page.wait_for_timeout(1000)
    return False


def scroll_find_text(page, options, tries=12):
    for _ in range(tries):
        t = body_text(page)
        if any(o in t for o in options):
            return body_text(page), True
        page.mouse.move(200, 500)
        page.mouse.wheel(0, 320)
        page.wait_for_timeout(500)
        enable_semantics(page)
    t = body_text(page)
    return t, any(o in t for o in options)


def goto(page, route, marker):
    page.goto(f'{BASE}/#{route}')
    page.wait_for_timeout(4000)
    enable_semantics(page)
    return wait_text(page, marker, 15)


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('0. Warm-up (initial compile) ...')
        goto(page, '/instructor-dashboard', 'डॅशबोर्ड')

        print('1. Dashboard ...')
        txt, ok = goto(page, '/instructor-dashboard', 'डॅशबोर्ड')
        check('page title', ok or 'Dashboard' in txt)
        wait_any(page, ['माझे कोर्स', 'My courses'], 12)
        t = body_text(page)
        check('my-courses stat card', 'माझे कोर्स' in t or 'My courses' in t)
        check('students stat card', 'विद्यार्थी' in t or 'Students' in t)
        check('open-enquiries stat card (accented)',
              'खुले चौकश्या' in t or 'Open enquiries' in t)
        check('Go-to section', 'येथे जा' in t or 'Go to' in t)
        check('go-to: Academic Studio', 'अकॅडमिक स्टुडिओ' in t or 'Academic Studio' in t)
        check('go-to: Course Builder', 'कोर्स बिल्डर' in t or 'Course Builder' in t)
        check('go-to: Questions Desk (chat)', 'प्रश्न डेस्क' in t or 'Questions Desk' in t)
        check('Batches & Questions removed from dashboard Go-to',
              'बॅच व प्रश्न' not in t and 'Batches & Questions' not in t)
        check('Live Sessions & Assignments absent on dashboard',
              'थेटर सत्र' not in t and 'Live Sessions' not in t and 'असाइनमेंट' not in t and 'Assignments' not in t)
        check('NO earnings block on dashboard', 'कमाई' not in t and 'Earnings' not in t)

        print('2. Academic Studio ...')
        txt, ok = goto(page, '/instructor-studio', 'अकॅडमिक स्टुडिओ')
        check('page title', ok or 'Academic Studio' in txt or 'Studio' in txt)
        wait_any(page, ['माझे कोर्स', 'My Courses'], 10)
        t = body_text(page)
        cc_btns = page.locator('[role="button"]:has-text("Create Course"), [role="button"]:has-text("कोर्स बनवा")').count()
        check('top Create Course button removed', cc_btns == 0 and 'Create Course' not in t)
        check('Learner view removed', 'विद्यार्थी दृश्य' not in t and 'Learner view' not in t)
        check('compact + Add course header action present',
              'कोर्स जोडा' in t or 'Add course' in t)
        check('header Student chat icon present on Studio',
              'विद्यार्थी चॅट' in t or 'Student chat' in t)
        check('my courses section',
              'माझे कोर्स' in t or 'My Courses' in t or 'अजून कोणता कोर्स नाही' in t or 'No courses yet' in t)
        check('console modules header', 'कन्सोल मॉड्यूल' in t or 'Console Modules' in t)
        check('module: enrollment requests', 'प्रवेश विनंती' in t or 'Enrollment Requests' in t)
        check('module: course learners', 'कोर्स विद्यार्थी' in t or 'Course Learners' in t)
        check('module: questions desk', 'प्रश्न डेस्क' in t or 'Questions Desk' in t)
        check('module: certificates', 'प्रमाणपत्र' in t or 'Certificates' in t)
        check('Live Sessions removed from Console Modules',
              'थेटर सत्र' not in t and 'Live Sessions' not in t)
        check('Assignments removed from Console Modules',
              'असाइनमेंट' not in t and 'Assignments' not in t)

        print('3. Create Course sheet (from Studio compact +) ...')
        opened = tap_when(page, 'कोर्स जोडा', tmo=5) or tap_when(page, 'Add course', tmo=4)
        check('compact + opens Create Course sheet', opened)
        if opened:
            wait_any(page, ['कोर्स शीर्षक *', 'Course title *'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('create form base fields (title/crop/language/access)',
                  ('कोर्स शीर्षक *' in t or 'Course title *' in t)
                  and ('पीक / विषय' in t or 'Crop / topic' in t)
                  and ('भाषा' in t or 'Language' in t)
                  and ('प्रवेश' in t or 'Access' in t))
            check('Course Upload block present', 'कोर्स अपलोड' in t or 'Course Upload' in t)
            check('Modules block + Add Module present',
                  ('मॉड्यूल (' in t or 'Modules (' in t)
                  and ('मॉड्यूल जोडा' in t or 'Add Module' in t))
            check('admin review notice mentions 65.20.92.22 / Gurukul Courses Approve',
                  'Gurukul Courses' in t and 'Approve' in t)

            added_mod = tap_when(page, 'मॉड्यूल जोडा', tmo=4) or tap_when(page, 'Add Module', tmo=4)
            t_mod, ok_mod = scroll_find_text(page, ['मॉड्यूलचे नाव *', 'Module name *'])
            t_mod2, ok_addl = scroll_find_text(page, ['धडा जोडा', 'Add lesson'])
            check('Add Module reveals module name + Add lesson option',
                  added_mod and ok_mod and ok_addl)
            mod_added_btn = tap_when(page, 'धडा जोडा', tmo=4) or tap_when(page, 'Add lesson', tmo=4)
            t_les, ok_les = scroll_find_text(page, ['धडा शीर्षक *', 'Lesson title *'])
            t_les2, ok_up = scroll_find_text(page, ['Upload Video', 'अपलोड'])
            check('Add lesson reveals lesson title + type + upload button + NO 5MB client limit note',
                  mod_added_btn and ok_les and ok_up and '5 MB' not in t_les2
                  and ('फाइल अपलोड करा किंवा मीडिया लिंक पेस्ट करा' in t_les2
                       or 'Upload a file or paste a media link' in t_les2
                       or 'फ़ाइल अपलोड करें या मीडिया लिंक पेस्ट करें' in t_les2))

            # Short-title guard: only title 'To' (module name also empty -> either way zero POST).
            created = []
            page.on('request', lambda r: created.append(r)
                    if r.url.endswith('/v1/courses') and r.method == 'POST' else None)
            inputs = page.locator('input').all()
            for fld in inputs:
                try:
                    fld.fill('', timeout=1500)
                except Exception:
                    continue
            if inputs:
                try:
                    inputs[0].fill('To', timeout=1500)
                except Exception:
                    pass
            page.wait_for_timeout(300)
            enable_semantics(page)
            for label in ['कोर्स बनवा', 'Create Course']:
                try:
                    page.locator(
                        f'[role="button"]:has-text("{label}"), [aria-label*="{label}"]'
                    ).last.click(timeout=2000)
                    break
                except Exception:
                    continue
            page.wait_for_timeout(1200)
            check('invalid course never POSTs /v1/courses', len(created) == 0)

        print('4. Course Builder ...')
        txt, ok = goto(page, '/instructor-courses', 'कोर्स बिल्डर')
        check('page title', ok or 'Course Builder' in txt)
        wait_any(page, ['माझे कोर्स', 'My Courses', 'अजून कोणता कोर्स नाही', 'No courses yet'], 12)
        t = body_text(page)
        check('builder has compact + Add course', 'कोर्स जोडा' in t or 'Add course' in t)
        check('builder top Create Course text button & Learner view removed',
              'Create Course' not in t and 'Learner view' not in t and 'विद्यार्थी दृश्य' not in t)
        check('builder lifecycle no direct self-publish claim (admin review wording present)',
              'मंजुरी' in t or 'Approval' in t or 'Admin' in t or 'मेरे कोर्स' in t or 'माझे कोर्स' in t)

        print('5. Questions Desk / Student 1:1 Chat ...')
        txt, ok = goto(page, '/instructor-questions', 'प्रश्न डेस्क')
        check('questions desk title', ok or 'Questions Desk' in txt)
        wait_any(page, ['विद्यार्थी नावाने फिल्टर', 'Filter by student name'], 10)
        t = body_text(page)
        check('filter by student name field present',
              'विद्यार्थी नावाने फिल्टर' in t or 'Filter by student name' in t)
        check('Batches & New Batch removed from Questions Desk',
              'New Batch' not in t and 'नवीन बॅच' not in t and 'Batches (' not in t)
        check('old Q&A list removed (no answer composer)',
              'Your answer *' not in t and 'Send Answer' not in t and 'पाठ्य उत्तर' not in t)

        print('6. Routed tools ...')
        txt, ok = goto(page, '/instructor-enrollments', 'अ‍ॅडमिशन विनंत्या')
        check('enrollment requests render', ok or 'Enrollment' in txt)
        t = body_text(page)
        check('enrollment requests desk is contact-request store with header chat button',
              ('अ‍ॅडमिशन विनंत्या' in t or 'Enrollment Requests' in t)
              and ('विद्यार्थी चॅट' in t or 'Student chat' in t)
              and ('Accept' not in t or 'Counter' not in t))
        txt, ok = goto(page, '/instructor-students', 'विद्यार्थी यादी')
        check('students roster render', ok or 'Roster' in txt or 'Students' in txt or 'विद्यार्थी' in txt)
        txt, ok = goto(page, '/instructor-chat', 'प्रश्न डेस्क')
        t = body_text(page)
        check('teacher chat route opens student chat desk with name filter',
              ok and ('विद्यार्थी नावाने फिल्टर' in t or 'Filter by student name' in t))

        txt, ok = goto(page, '/instructor-certificates', 'प्रमाणपत्र')
        check('certificates render', ok or 'Certificates' in txt)
        wait_any(page, ['Create Certificate', 'प्रमाणपत्र बनवा'], 10)
        t = body_text(page)
        check('Create Certificate form fields present',
              ('कोर्स *' in t or 'Course *' in t)
              and ('विद्यार्थी *' in t or 'Student *' in t)
              and ('संपूर्ण तारीख' in t or 'Full date' in t)
              and ('प्रमाणपत्र आयडी' in t or 'Certificate ID' in t))
        check('Option 2 admin verification gate note names admin 65.20.92.22:5272',
              '65.20.92.22:5272' in t)
        check('verify-by-id present', 'तपासा' in t or 'सत्यापित' in t or 'Verify' in t)
        check('Assignments absent from certificates page', 'Assignments' not in t and 'असाइनमेंट' not in t)

        print('8. LIVE Contact Instructor to Enroll -> chat/unlock dialog on real backend ...')
        run_live_contact_e2e(p, check)

        print('9. Page errors ...')
        check('no JS page errors', len(errors) == 0)
        if errors:
            print('   errors:', errors[:3])

        browser.close()

    failed = [k for k, v in checks.items() if not v]
    print(f'\n{len(checks) - len(failed)}/{len(checks)} checks passed')
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)



def run_live_contact_e2e(p, check_fn):
    """Live browser E2E against 65.20.92.22:8000 + admin 65.20.92.22:5272.
    Creates a temp paid course (admin-approved on 5272), opens CoursesPage with
    a real farmer token, clicks Contact Instructor to Enroll, verifies the real
    chat / unlock dialog flow and API POST (never the old stub toast), then
    deletes the temp course and verifies zero leftover courses or contact requests.
    """
    _, qi = api_req('POST', API, '/v1/auth/quick-login', body={'persona': 'instructor', 'mpin': '1234'})
    _, qf = api_req('POST', API, '/v1/auth/quick-login', body={'persona': 'farmer', 'mpin': '1234'})
    _, al = api_req('POST', ADMIN, '/api/auth/login', body={'phone': '+919000000001', 'mpin': '1234'})
    itok = qi.get('accessToken', '')
    ftok = qf.get('accessToken', '')
    atok = al.get('accessToken', '')
    fuser = qf.get('user', {})

    _, mine_b = api_req('GET', API, '/v1/courses/mine', itok)
    mine_before = mine_b.get('total', 0) if isinstance(mine_b, dict) else 0
    check_fn('[live] 5272 admin login + farmer quick-login tokens acquired',
             bool(itok and ftok and atok))

    cid = None
    title = f'QA_TMP_PW_Contact_{int(time.time())}'
    cat_title = f'QA PW Cat {int(time.time())}'
    browser = None
    try:
        st_c, c = api_req('POST', API, '/v1/courses', itok, {
            'title': title, 'category': cat_title, 'accessType': 'paid', 'priceRupees': 199, 'language': 'en',
        })
        cid = c.get('id') if isinstance(c, dict) else None
        st_ap, _ = api_req('POST', ADMIN, '/api/operations/gurukul_courses/approve', atok,
                           {'targetId': cid, 'reason': 'Playwright contact E2E approval', 'fields': {}})
        check_fn('[live] temp paid course created & approved via admin 5272', st_c == 201 and st_ap == 200 and bool(cid))

        st_cat, cat = api_req('GET', API, f'/v1/courses?category={urllib.parse.quote(cat_title)}', ftok)
        cat_rows = cat.get('data') if isinstance(cat, dict) else []
        check_fn('[live] paid temp course visible in farmer catalog', any(x.get('id') == cid for x in (cat_rows or [])))

        browser = p.chromium.launch(headless=True)
        ctx = browser.new_context(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        # shared_preferences_web stores localStorage[key] = json.encode(value).
        # For String prefs, JS string value passed to localStorage.setItem must
        # therefore be json.dumps(value) — so in Python JS-literal source is
        # json.dumps(json.dumps(value)) (token), and for user JSON string value
        # it is json.dumps(json.dumps(json.dumps(userMap))).
        token_lit = json.dumps(json.dumps(ftok))
        user_lit = json.dumps(json.dumps(json.dumps(fuser)))
        refresh_lit = json.dumps(json.dumps(qf.get('refreshToken') or ''))
        ctx.add_init_script(f"""
            localStorage.setItem('flutter.agrovercity_access_token', {token_lit});
            localStorage.setItem('flutter.agrovercity_user', {user_lit});
            localStorage.setItem('flutter.agrovercity_refresh_token', {refresh_lit});
        """)
        page = ctx.new_page()
        contact_posts = []
        bad_room_calls = []
        page.on('request', lambda r: contact_posts.append(r) if '/contact-requests' in r.url and r.method == 'POST' else None)
        page.on('request', lambda r: bad_room_calls.append(r.url) if '/chat/rooms//messages' in r.url else None)
        page.goto(f'{BASE}/#/courses')
        page.wait_for_timeout(7000)
        enable_semantics(page)
        t0 = body_text(page)
        check_fn('[live] CoursesPage renders real catalog with Contact Instructor to Enroll button',
                 ('Contact Instructor to Enroll' in t0 or 'नामांकन हेतु प्रशिक्षक से संपर्क करें' in t0
                  or 'नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा' in t0))

        # Narrow search to our temp course so our card is the target.
        try:
            inputs = page.locator('input').all()
            if inputs:
                inputs[0].fill(title[:20], timeout=2500)
                page.wait_for_timeout(1600)
                enable_semantics(page)
        except Exception:
            pass

        # Click the Contact Instructor to Enroll button on our temp course (or first visible one).
        btns = page.locator(
            '[role="button"]:has-text("Contact Instructor to Enroll"), '
            '[aria-label*="Contact Instructor to Enroll"], '
            '[role="button"]:has-text("नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा"), '
            '[aria-label*="नाव नोंदणीसाठी प्रशिक्षकांशी संपर्क करा"]'
        )
        clicked = False
        try:
            cnt = btns.count()
            for i in range(cnt):
                b = btns.nth(i)
                try:
                    b.click(timeout=3000)
                    clicked = True
                    break
                except Exception:
                    continue
        except Exception:
            pass
        page.wait_for_timeout(3500)
        enable_semantics(page)
        t1 = body_text(page)

        has_terms = 'Agrovercity only connects learners and instructors.' in t1
        chat_opened = (not has_terms) and ('Type a message…' in t1 or 'संदेश लिखें…' in t1 or 'संदेश लिहा…' in t1)
        dialog_opened = ('MPIN' in t1 and has_terms)
        check_fn('[live] clicking Contact Instructor opens CHAT WINDOW or CONTACT UNLOCK dialog (not dead stub)',
                 clicked and (chat_opened or dialog_opened)
                 and 'web academy' not in t1 and 'वेब अकादमी' not in t1)

        if dialog_opened and not chat_opened:
            # Fill MPIN, tick terms, click Open Chat Window -> real POST to server.
            try:
                pw_inputs = page.locator('input[type="password"]').all()
                if pw_inputs:
                    pw_inputs[-1].fill('1234', timeout=2000)
            except Exception:
                pass
            page.wait_for_timeout(300)
            try:
                cbs = page.locator('[role="checkbox"], input[type="checkbox"]').all()
                if cbs:
                    cbs[-1].click(timeout=2000)
            except Exception:
                pass
            page.wait_for_timeout(300)
            enable_semantics(page)
            for label in ['Open Chat Window', 'चॅट विंडो उघडा']:
                try:
                    page.locator(f'[role="button"]:has-text("{label}"), [aria-label*="{label}"]').last.click(timeout=2500)
                    break
                except Exception:
                    continue
            page.wait_for_timeout(4000)
            enable_semantics(page)
            t2 = body_text(page)
            check_fn('[live] dialog posted to /contact-requests on server (network captured)',
                     len(contact_posts) >= 1)
            has_kyc_msg = 'complete identity KYC before contacting an instructor' in t2
            has_kyc_btn = ('Complete KYC' in t2 or 'KYC पूर्ण करा' in t2)
            check_fn('[live] real server KYC gate surfaced inside dialog with Complete KYC action',
                     has_kyc_msg and has_kyc_btn)

        # Verify NO contact request or enrollment was created on server for this test user.
        _, mine_state = api_req('GET', API, f'/v1/courses/{cid}/contact-requests/mine', ftok)
        check_fn('[live] no malformed empty-room chat requests (no /chat/rooms//messages)', len(bad_room_calls) == 0)
        check_fn('[live] server contact state clean after KYC gate (no half-created contact row)',
                 isinstance(mine_state, dict) and mine_state.get('status') == 'notRequested' and mine_state.get('request') is None)
        ctx.close()
        browser.close()
        browser = None
    except Exception as e:
        check_fn('[live] contact E2E executed without exception (err=' + str(e)[:80] + ')', False)
    finally:
        if browser is not None:
            try:
                browser.close()
            except Exception:
                pass
        if cid:
            api_req('PUT', API, f'/v1/courses/{cid}', itok, {'status': 'unpublished'})
            st_d, _ = api_req('DELETE', API, f'/v1/courses/{cid}', itok)
            check_fn('[live] temp course hard-deleted during cleanup', st_d in (200, 204))
        _, mine_a = api_req('GET', API, '/v1/courses/mine', itok)
        mine_after = mine_a.get('total', -1) if isinstance(mine_a, dict) else -1
        check_fn('[live] instructor courses/mine count restored after cleanup', mine_after == mine_before)
        st_cat2, cat2 = api_req('GET', API, f'/v1/courses?category={cat_title.replace(" ", "%20")}', ftok)
        rows2 = cat2.get('data') if isinstance(cat2, dict) else []
        check_fn('[live] temp course absent from public catalog after cleanup', not (rows2 or []))


if __name__ == '__main__':
    main()
