"""AI Crop Plan page test — Plan My Season + My AI Plans tabs (docs/02).

Verifies the rebuilt /ai-crop-plan page end-to-end against the live backend:
  1. Stats row (My AI Plans / Season / Planned Profit)
  2. Plan My Season form renders (soil, irrigation, plot, district, season, history)
  3. Generate AI Crop Plan -> live POST /v1/advisory/crop-plan -> option cards
  4. Confirm Plan -> POST /v1/advisory/crop-plan/confirm -> success notice
  5. My AI Plans tab lists the confirmed planner cycle
  6. Expandable plan details + 'Update stage in My Crops' navigation

Run:  python3 test_ai_crop_plan.py   (needs the app on :8085)
Note: page renders with lang='mr' (dev route), so labels are Marathi.
"""
import os
import sys
from playwright.sync_api import sync_playwright

os.makedirs('screenshots', exist_ok=True)
BASE = 'http://localhost:8085'

RESULTS = []


def check(name, ok, extra=''):
    RESULTS.append((name, ok))
    print(f"  {'PASS' if ok else 'FAIL'}: {name} {extra}")


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate('''() => {
      let t = document.body.innerText;
      document.querySelectorAll('[aria-label]').forEach(e => { t += ' | ' + e.getAttribute('aria-label'); });
      return t;
    }''')


def tap(page, text, timeout=3000):
    loc = page.locator(
        f'[role="button"]:has-text("{text}"), [aria-label*="{text}"]'
    ).first
    try:
        if loc.count() > 0:
            loc.click(timeout=timeout)
            return True
    except Exception:
        pass
    return False


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)

        print('1. Open /ai-crop-plan ...')
        page.goto(f'{BASE}/#/ai-crop-plan')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        txt = body_text(page)
        check('page title (AI पीक नियोजन)', 'पीक नियोजन' in txt)
        check('stats: My AI Plans card', 'माझ्या AI योजना' in txt)
        check('stats: Season card (Rabi in Dec)', 'हंगाम' in txt and 'Rabi' in txt)
        check('stats: Planned Profit card', 'नियोजित नफा' in txt)
        page.screenshot(path='screenshots/aip_01_form.png')

        print('2. Plan My Season form fields ...')
        for label in ['मातीचा प्रकार', 'सिंचन', 'जिल्हा', 'पीक इतिहास']:
            check(f'field {label}', label in txt)
        check('generate button', 'AI पीक योजना तयार करा' in txt)

        print('3. Generate AI Crop Plan (live API, up to 160s — AI upstream is slow) ...')
        ok = tap(page, 'AI पीक योजना तयार करा')
        check('tapped generate', ok)
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/aip_02_generating.png')
        # wait until results render (notice banner) or timeout
        got_results = False
        for _ in range(160):
            page.wait_for_timeout(1000)
            t = body_text(page)
            if 'योजना तयार झाल्या' in t or 'योजना पक्की' in t or 'उपलब्ध नाही' in t:
                got_results = True
                break
        txt = body_text(page)
        check('results notice (plans generated)', 'योजना तयार झाल्या' in txt)
        check('comparison/option cards render', 'अंद. नफा' in txt or 'नफा' in txt)
        page.mouse.wheel(0, 900)
        page.wait_for_timeout(800)
        page.screenshot(path='screenshots/aip_03_results.png')

        print('4. Confirm first plan ...')
        page.mouse.wheel(0, 600)
        page.wait_for_timeout(600)
        already = 'योजना निश्चित झाली' in body_text(page)
        confirmed = tap(page, 'योजना निश्चित करा')
        check('tapped confirm plan (or already confirmed)', confirmed or already)
        got_notice = False
        if confirmed:
            for _ in range(20):
                page.wait_for_timeout(1000)
                if 'साठी निश्चित' in body_text(page):
                    got_notice = True
                    break
        check('confirm notice shown (or already confirmed)', got_notice or already)
        check('plan marked confirmed', 'योजना निश्चित झाली' in body_text(page))
        page.screenshot(path='screenshots/aip_04_confirmed.png')

        print('5. My AI Plans tab ...')
        tap(page, 'माझ्या AI योजना', timeout=4000)
        page.wait_for_timeout(3500)
        txt = body_text(page)
        check('plans list header', 'माझ्या AI योजना (' in txt)
        check('at least one confirmed plan card', 'अंद. नफा' in txt or 'कालावधी' in txt)
        check('update-stage link present', 'My Crops मध्ये टप्पा अपडेट करा' in txt)
        page.screenshot(path='screenshots/aip_05_my_ai_plans.png')

        print('6. Expand plan details ...')
        expanded = tap(page, 'योजना तपशील पाहा')
        page.wait_for_timeout(800)
        txt = body_text(page)
        check('details expanded (sowing window/water rows)', expanded and ('पेरणीची वेळ' in txt or 'पाणी' in txt))
        page.screenshot(path='screenshots/aip_06_plan_details.png')

        browser.close()

    failed = [n for n, ok in RESULTS if not ok]
    print(f"\n{'=' * 50}\n{len(RESULTS) - len(failed)}/{len(RESULTS)} checks passed")
    if failed:
        print('FAILED:', ', '.join(failed))
        sys.exit(1)
    print('ALL CHECKS PASSED')


if __name__ == '__main__':
    main()
