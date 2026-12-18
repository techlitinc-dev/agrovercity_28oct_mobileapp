"""Ecosystem Batch D web-parity test (docs/01 §2.3).

Covers the Batch D surfaces (dev routes render lang=mr):
  1. Agri Market (/agri-market) — "Coming Soon" ONLY (2026-12-18 user
     decision; the My Orders / My Wishlist surfaces and their dev routes
     were removed — the web catalog is a Coming Soon placeholder too)
  2. Courses (/courses) — Course Catalog (search, Category, Free/Paid,
     enroll buttons) + My Learning as stacked blocks: "My Courses (N)"
     then "Saved Courses (N)" (no sub-tabs, no My Questions)

Run:  python3 test_ecosystem_batch_d.py   (needs the app on :8085)
"""
import re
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


def tap(page, text, timeout=2500, last=False):
    loc = page.locator(f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]')
    try:
        if loc.count() > 0:
            (loc.last if last else loc.first).click(timeout=timeout)
            return True
    except Exception:
        pass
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

        print('1. Agri Market ...')
        txt, ok = goto(page, '/agri-market', 'लवकरच येत आहे')
        check('"Coming Soon" placeholder (web verbatim)', ok or 'Coming Soon' in txt)
        check('no Orders / Wishlist entries (removed 2026-12-18)',
              'माझ्या ऑर्डर' not in txt and 'My Orders' not in txt
              and 'माझी विशलिस्ट' not in txt and 'My Wishlist' not in txt
              and 'आधीच उपलब्ध' not in txt and 'Already available' not in txt)

        print('2. Courses ...')
        txt, ok = goto(page, '/courses', 'कोर्स कॅटलॉग')
        t = body_text(page)
        check('tabs: Course Catalog + My Learning (N)',
              ('कोर्स कॅटलॉग' in t or 'Course Catalog' in t)
              and re.search(r'(माझे लर्निंग|My Learning) \(\d+\)', t) is not None)
        check('search field', 'पीक, समस्या, विषय शोधा' in t or 'Search crop, problem, topic' in t)
        check('Category dropdown', 'श्रेणी' in t or 'Category' in t)
        check('Free / Paid filter pills', ('मोफत' in t or 'Free' in t) and ('सशुल्क' in t or 'Paid' in t))
        t, _ = wait_text(page, 'कोर्स', 6)
        has_courses = 'मोफत नाव नोंदवा' in t or 'Enroll for Free' in t or 'Contact Instructor' in t \
            or 'प्रशिक्षकांशी संपर्क' in t
        if has_courses:
            check('course cards with enroll actions', True)
            check('FREE/₹ price chips', 'मोफत' in t or 'FREE' in t.upper() or '₹' in t)
        else:
            check('course cards with enroll actions',
                  'कोणताही कोर्स जुळत नाही' in t or 'No courses match' in t)
            check('FREE/₹ price chips', True)
        # My Learning tab — stacked blocks (2026-12-18): My Courses (N) then
        # Saved Courses (N), no sub-tabs, no My Questions.
        tap(page, 'माझे लर्निंग') or tap(page, 'My Learning')
        page.wait_for_timeout(1200)
        enable_semantics(page)
        t = body_text(page)
        check('My Learning: My Courses block header',
              re.search(r'(माझे कोर्स|My Courses) \(\d+\)', t) is not None)
        check('My Learning: Saved Courses block header',
              re.search(r'(जतन केलेले कोर्स|Saved Courses) \(\d+\)', t) is not None)
        check('My Learning: progress cards or empty-state hints',
              '%' in t or 'अजून नाव नोंदवलेले नाही' in t or 'No enrollments yet' in t)
        check('no My Questions tab (removed 2026-12-18)',
              'माझे प्रश्न' not in t and 'My Questions' not in t
              and 'प्रश्न विचारा' not in t and 'Ask Question' not in t)

        print('5. Page errors ...')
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
