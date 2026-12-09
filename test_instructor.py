"""Gurukul Instructor module web-parity test (docs/10 — /instructor*).

Asserts on the instructor console pages (dev routes render lang=mr):
  1. Dashboard — profile/verification + stats + earnings card
  2. Academic Studio — courses + enquiries + profile row
  3. Course Builder — board + create form guard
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
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(500)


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
        wait_any(page, ['Dev instructor', 'कोर्स'], 12)
        t = body_text(page)
        # The demo web session's farmer token is role-gated on
        # /v1/teachers/* (403) — the dashboard degrades to zeros; with an
        # instructor-role session it shows the real profile.
        check('profile/verification card renders (degraded on demo session)',
              'असत्यापित' in t or 'Dev instructor' in t or 'Unverified' in t)
        check('stats tiles', 'कोर्स' in t and 'विद्यार्थी' in t)
        check('earnings card', 'कमाई' in t and '₹' in t)
        check('on-hold chip', 'थांबले' in t or 'On hold' in t)

        print('2. Academic Studio ...')
        txt, ok = goto(page, '/instructor-studio', 'अकॅडमिक स्टुडिओ')
        check('page title', ok or 'Academic Studio' in txt or 'Studio' in txt)
        wait_any(page = page, options=['अजून कोणता कोर्स नाही', 'My Courses', 'मेरे कोर्स', 'पूछताछ'], tmo=12)
        t = body_text(page)
        check('studio board (empty state or courses)',
              'अजून कोणता कोर्स नाही' in t or 'My Courses' in t or 'मेरे कोर्स' in t or 'पूछताछ' in t or 'चौकशी' in t)

        print('3. Course Builder ...')
        txt, ok = goto(page, '/instructor-courses', 'कोर्स बिल्डर')
        check('page title', ok or 'Course Builder' in txt)
        wait_any(page, ['अजून कोणता कोर्स नाही', 'New Course', 'नवीन कोर्स'], 12)
        t = body_text(page)
        check('builder board (empty state or courses)',
              'अजून कोणता कोर्स नाही' in t or 'New Course' in t or 'नवीन कोर्स' in t)
        if tap_when(page, 'नवीन कोर्स') or tap_when(page, 'New Course'):
            wait_any(page, ['शीर्षक *', 'Title'], 8)
            enable_semantics(page)
            t = body_text(page)
            check('create form fields (title/category/level/price)',
                  'शीर्षक *' in t and 'स्तर' in t and 'किंमत (₹, 0 = मोफत)' in t)
            # Empty submit → title guard.
            page.wait_for_timeout(400)
            enable_semantics(page)
            if tap_when(page, 'बनवा', tmo=4, last=True) or tap_when(page, 'Create', tmo=2, last=True):
                wait_any(page, ['शीर्षक टाका', 'Enter the title', 'required'], 8)
                enable_semantics(page)
                t = body_text(page)
                check('create form guards the title', 'शीर्षक टाका' in t or 'Enter the title' in t or 'required' in t.lower())
            else:
                check('create form guards the title', False)
            page.keyboard.press('Escape')
            page.wait_for_timeout(400)
        else:
            check('create form fields (title/category/level/price)', False)
            check('create form guards the title', False)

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
