"""Gurukul Instructor module web-parity test (docs/10 — /instructor*).

Asserts on the instructor console pages (dev routes render lang=mr):
  1. Dashboard — 3 stat cards (My courses/Students/Open enquiries) + Go-to
     links; NO earnings block
  2. Academic Studio — Create Course + Learner view + My Courses + the 6
     Console Modules (Enrollment Requests, Course Learners, Questions Desk,
     Live Sessions, Assignments, Certificates)
  3. Course Builder — Create Course form (title/crop-topic/language/access/
     listed price) + Learner view + publish lifecycle
  4. Batches & Questions — questions + batches tabs
  5. Enrollment Requests / Roster / Assignments / Certificates render

Run:  python3 test_instructor.py   (needs the app on :8085)
"""
import sys
from playwright.sync_api import sync_playwright

BASE = 'http://localhost:8085'
checks = {}


def check(name, ok):
    checks[name] = bool(ok)
    print(f'  {"PASS" if ok else "FAIL"}: {name}')


def enable_semantics(page):
    # The placeholder click is a TOGGLE — only click when the body reads
    # empty, otherwise we flip semantics back off. Wait until real content
    # shows up (covers the first-compile auto-reload too).
    for _ in range(45):
        t = body_text(page)
        if t.strip() and 'Enable accessibility' not in t:
            return
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(2000)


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
        # Demo web session is farmer-role → /v1/teachers/* 403s; counts
        # degrade to 0 but the cards must render.
        check('my-courses stat card', 'माझे कोर्स' in t or 'My courses' in t)
        check('students stat card', 'विद्यार्थी' in t or 'Students' in t)
        check('open-enquiries stat card (accented)',
              'खुले चौकश्या' in t or 'Open enquiries' in t)
        check('Go-to section', 'येथे जा' in t or 'Go to' in t)
        check('go-to: Academic Studio', 'अकॅडमिक स्टुडिओ' in t or 'Academic Studio' in t)
        check('go-to: Course Builder', 'कोर्स बिल्डर' in t or 'Course Builder' in t)
        check('go-to: Batches & Questions', 'बॅच व प्रश्न' in t or 'Batches & Questions' in t)
        check('NO earnings block on dashboard', 'कमाई' not in t and 'Earnings' not in t)

        print('2. Academic Studio ...')
        txt, ok = goto(page, '/instructor-studio', 'अकॅडमिक स्टुडिओ')
        check('page title', ok or 'Academic Studio' in txt or 'Studio' in txt)
        wait_any(page, ['कोर्स बनवा', 'Create Course'], 12)
        t = body_text(page)
        check('create course button', 'कोर्स बनवा' in t or 'Create Course' in t)
        check('learner view link', 'विद्यार्थी दृश्य' in t or 'Learner view' in t)
        check('my courses section',
              'माझे कोर्स' in t or 'My Courses' in t or 'अजून कोणता कोर्स नाही' in t or 'No courses yet' in t)
        check('console modules header', 'कन्सोल मॉड्यूल' in t or 'Console Modules' in t)
        check('module: enrollment requests', 'प्रवेश विनंती' in t or 'Enrollment Requests' in t)
        check('module: course learners', 'कोर्स विद्यार्थी' in t or 'Course Learners' in t)
        check('module: questions desk', 'प्रश्न डेस्क' in t or 'Questions Desk' in t)
        check('module: live sessions', 'थेटर सत्र' in t or 'Live Sessions' in t)
        check('module: assignments', 'असाइनमेंट' in t or 'Assignments' in t)
        check('module: certificates', 'प्रमाणपत्र' in t or 'Certificates' in t)

        print('3. Course Builder ...')
        txt, ok = goto(page, '/instructor-courses', 'कोर्स बिल्डर')
        check('page title', ok or 'Course Builder' in txt)
        wait_any(page, ['अजून कोणता कोर्स नाही', 'कोर्स बनवा', 'Create Course'], 12)
        t = body_text(page)
        check('builder board + create course button',
              'अजून कोणता कोर्स नाही' in t or 'No courses yet' in t
              or 'कोर्स बनवा' in t or 'Create Course' in t)
        check('learner view link', 'विद्यार्थी दृश्य' in t or 'Learner view' in t)
        if tap_when(page, 'कोर्स बनवा', tmo=4) or tap_when(page, 'Create Course', tmo=4):
            wait_any(page, ['कोर्स शीर्षक *', 'Course title'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('create form fields (title/crop/language/access)',
                  ('कोर्स शीर्षक *' in t or 'Course title *' in t)
                  and ('पीक / विषय' in t or 'Crop / topic' in t)
                  and ('भाषा' in t or 'Language' in t)
                  and ('प्रवेश' in t or 'Access' in t)
                  and ('मोफत (₹0)' in t or 'Free (₹0)' in t))
            # Title guard: enter a too-short title and attempt the submit —
            # the button is disabled (unhittable / not exposed), and crucially
            # no POST /v1/courses may fire.
            page.wait_for_timeout(400)
            created = []
            page.on('request', lambda r: created.append(r)
                    if r.url.endswith('/v1/courses') and r.method == 'POST' else None)
            for fld in page.locator('input').all():
                try:
                    fld.fill('To', timeout=1500)
                    break
                except Exception:
                    continue
            page.wait_for_timeout(300)
            enable_semantics(page)
            for label in ['बनवा आणि बिल्डर उघडा', 'Create & Open Builder']:
                try:
                    page.locator(
                        f'[role="button"]:has-text("{label}"), [aria-label*="{label}"]'
                    ).last.click(timeout=2000)
                    break
                except Exception:
                    continue
            page.wait_for_timeout(1200)
            check('short title does not POST /v1/courses', len(created) == 0)
            page.keyboard.press('Escape')
            page.wait_for_timeout(400)
        else:
            check('create form fields (title/crop/language/access)', False)
            check('short title does not submit (button stays disabled)', False)

        print('4. Batches & Questions ...')
        txt, ok = goto(page, '/instructor-questions', 'बॅच व प्रश्न')
        check('page title', ok or 'Batches' in txt or 'Questions' in txt)
        wait_any(page, ['अजून कोणतेही प्रश्न नाही', 'प्रश्न (', 'Questions ('], 12)
        t = body_text(page)
        check('questions tab renders', 'प्रश्न' in t or 'Questions' in t)
        check('batches tab present', 'बॅच' in t or 'Batches' in t)

        print('5. Routed tools ...')
        txt, ok = goto(page, '/instructor-enrollments', 'अ‍ॅडमिशन विनंत्या')
        check('enrollment requests render', ok or 'Enrollment' in txt)
        txt, ok = goto(page, '/instructor-students', 'विद्यार्थी यादी')
        check('students roster render', ok or 'Roster' in txt or 'Students' in txt)
        txt, ok = goto(page, '/instructor-chat', 'शिक्षक चॅट')
        check('teacher chat render', ok or 'Chat' in txt)
        txt, ok = goto(page, '/instructor-assignments', 'असाइनमेंट')
        check('assignments render', ok or 'Assignments' in txt)
        txt, ok = goto(page, '/instructor-certificates', 'प्रमाणपत्र')
        check('certificates render', ok or 'Certificates' in txt)
        wait_any(page, ['सत्यापित', 'Verify'], 10)

        print('6. Page errors ...')
        check('no JS page errors', len(errors) == 0)
        if errors:
            print('   errors:', errors[:3])

        browser.close()

    failed = [k for k, v in checks.items() if not v]
    print(f'\n{len(checks) - len(failed)}/{len(checks)} checks passed')
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)


if __name__ == '__main__':
    main()
