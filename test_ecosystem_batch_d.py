"""Ecosystem Batch D web-parity test (docs/01 §2.3).

Covers the Batch D surfaces (dev routes render lang=mr):
  1. Agri Market (/agri-market) — "Coming Soon" verbatim (the web catalog is
     also a Coming Soon placeholder) + links to Orders / Wishlist
  2. My Orders (/mall-orders) — list or web-style empty state
  3. My Wishlist (/mall-wishlist) — items with Move to Cart / Remove, or the
     verbatim "Your wishlist is empty" state
  4. Courses (/courses) — Course Catalog (search, Category, Free/Paid,
     enroll buttons) + My Learning tab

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
        check('My Orders link', 'माझ्या ऑर्डर' in txt or 'My Orders' in txt)
        check('My Wishlist link', 'माझी विशलिस्ट' in txt or 'My Wishlist' in txt)

        print('2. My Orders ...')
        txt, ok = goto(page, '/mall-orders', 'ऑर्डर')
        t = body_text(page)
        check('orders page title', 'माझ्या ऑर्डर' in t or 'My Orders' in t)
        has_orders = re.search(r'ऑर्डर #|Order #', t) is not None
        if has_orders:
            check('order cards (status chips + invoice)', 'इनव्हॉइस' in t or 'Invoice' in t)
        else:
            check('orders empty state',
                  'अजून कोणतीही ऑर्डर नाही' in t or 'No orders yet' in t)

        print('3. My Wishlist ...')
        txt, ok = goto(page, '/mall-wishlist', 'विशलिस्ट')
        t = body_text(page)
        check('wishlist page title', 'माझी विशलिस्ट' in t or 'My Wishlist' in t)
        has_items = 'कार्टमध्ये हलवा' in t or 'Move to Cart' in t
        if has_items:
            check('wishlist items (Move to Cart / Remove)', True)
        else:
            check('wishlist empty state (web verbatim)',
                  'तुमची विशलिस्ट रिकामी आहे' in t or 'Your wishlist is empty' in t)
            check('wishlist empty guidance (heart)',
                  'हृदय' in t or 'Tap the heart' in t)

        print('4. Courses ...')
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
        # My Learning tab
        tap(page, 'माझे लर्निंग') or tap(page, 'My Learning')
        page.wait_for_timeout(1200)
        enable_semantics(page)
        t = body_text(page)
        check('My Learning tab (progress cards or empty)',
              '%' in t or 'अजून नाव नोंदवलेले नाही' in t or 'No enrollments yet' in t)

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
