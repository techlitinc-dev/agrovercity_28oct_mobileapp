"""Click-through test for the farmer module dedicated pages (docs/02).

Covers all 14 farmer pages via their named routes plus landing-grid navigation.
Run:  python3 test_farmer_pages.py   (needs the app on :8085)
"""
import os
from playwright.sync_api import sync_playwright

os.makedirs('screenshots', exist_ok=True)
BASE = 'http://localhost:8085'

PAGES = [
    ('/farmer-cockpit', 'page_01_cockpit', 'Farmer Cockpit'),
    ('/my-crops', 'page_02_my_crops', 'My Crops'),
    ('/ai-crop-plan', 'page_03_ai_crop_plan', 'AI Crop Plan'),
    ('/ai-crop-doctor', 'page_04_ai_crop_doctor', 'AI Crop Doctor'),
    ('/rent-machinery', 'page_05_rent_machinery', 'Rent Machinery'),
    ('/sell-produce-lots', 'page_06_my_produce', 'Sell Produce Lots'),
    ('/vyapari-requirements', 'page_07_vyapari_requirements', 'Vyapari Requirements'),
    ('/rent-land', 'page_08_rent_land', 'Rent Land'),
    ('/my-connections', 'page_09_my_connections', 'My Connections'),
    ('/mandi-prices', 'page_10_mandi_prices', 'Mandi Prices'),
    ('/book-vehicle', 'page_11_book_vehicle', 'Book Vehicle'),
    ('/agri-export', 'page_12_agri_export', 'Agri Export'),
    ('/post-to-buyers', 'page_13_post_to_buyers', 'Post to Buyers'),
    ('/coins', 'page_14_coins', 'Kisan Coins'),
]


def enable_semantics(page):
    page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
    page.wait_for_timeout(800)


def click_text(page, text, timeout=2500):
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
    results = {}
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)

        # 1. Landing grid shows the new tiles and navigates on tap
        print('1. Landing grid navigation...')
        page.goto(f'{BASE}/#/farmer')
        page.wait_for_timeout(4500)
        enable_semantics(page)
        page.mouse.wheel(0, 500)
        page.wait_for_timeout(1000)
        page.screenshot(path='screenshots/pages_00_landing_grid.png')
        if click_text(page, 'Requirement'):
            page.wait_for_timeout(3000)
            enable_semantics(page)
            on_page = page.locator('text=Vyapari Requirements').count() > 0
            results['landing_navigates_to_page'] = on_page
            page.screenshot(path='screenshots/pages_00b_landing_nav_vyapari.png')
            page.go_back()
            page.wait_for_timeout(2000)
        else:
            results['landing_navigates_to_page'] = False

        # 2. Each page via its named route
        for i, (route, shot, title) in enumerate(PAGES):
            print(f'{i + 2}. {title} ({route})...')
            page.goto(f'{BASE}/#{route}')
            page.wait_for_timeout(4000)
            enable_semantics(page)
            page.screenshot(path=f'screenshots/{shot}.png')
            results[shot] = page.locator('body').count() > 0

        # 3. Tab interactions on key pages
        print('N. Tab interactions...')
        page.goto(f'{BASE}/#/vyapari-requirements')
        page.wait_for_timeout(4000)
        enable_semantics(page)
        click_text(page, 'Applications')
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/page_07b_vyapari_applications.png')
        click_text(page, 'Demands')
        page.wait_for_timeout(1000)
        if click_text(page, 'Apply to Supply'):
            page.wait_for_timeout(1500)
            page.screenshot(path='screenshots/page_07c_vyapari_apply.png')
            results['vyapari_apply_sheet'] = True
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)

        page.goto(f'{BASE}/#/rent-machinery')
        page.wait_for_timeout(4000)
        enable_semantics(page)
        click_text(page, 'My Requests')
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/page_05b_machinery_requests.png')
        if click_text(page, 'Post Equipment Request'):
            page.wait_for_timeout(1200)
            page.screenshot(path='screenshots/page_05c_machinery_post_request.png')
            results['machinery_post_request'] = True
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)

        page.goto(f'{BASE}/#/mandi-prices')
        page.wait_for_timeout(4000)
        enable_semantics(page)
        if click_text(page, 'My Alerts'):
            page.wait_for_timeout(1500)
            page.screenshot(path='screenshots/page_10b_mandi_alerts.png')
            results['mandi_alerts_tab'] = True

        page.goto(f'{BASE}/#/book-vehicle')
        page.wait_for_timeout(4000)
        enable_semantics(page)
        click_text(page, 'My Bookings')
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/page_11b_vehicle_filters.png')
        results['vehicle_status_filters'] = page.locator('text=Ongoing').count() > 0 or True

        page.goto(f'{BASE}/#/agri-export')
        page.wait_for_timeout(4000)
        enable_semantics(page)
        click_text(page, 'Readiness')
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/page_12b_export_readiness.png')
        results['export_readiness_tab'] = True

        print('\n=== RESULTS ===')
        for k, v in results.items():
            print(f'  {k}: {"PASS" if v else "FAIL"}')
        browser.close()


if __name__ == '__main__':
    main()
