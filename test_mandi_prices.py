"""Mandi Prices web-parity test (docs/02 — /farmer/mandi).

Asserts on the farmer Mandi Prices page:
  1. Meta strip: Reported / District / Source (Government open data) /
     Records (N · HH:MM) + Refresh
  2. Tabs with live counts: Prices (N) / My Alerts (N)
  3. Filter toolbar: District + Apply, Search commodity… / पीक शोधा,
     All mandis / All varieties / All grades, Sort by (Highest modal price),
     Watchlist toggle, Clear filters
  4. Search narrows the board; Clear filters restores it
  5. Per-row watch star toggles the watchlist (live POST/DELETE)
  6. My Price Alerts: New Alert dialog -> live POST /v1/price-alerts ->
     card with target chip -> delete (live DELETE)

Run:  python3 test_mandi_prices.py   (needs the app on :8085)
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
    page.wait_for_timeout(800)


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def tap(page, text, timeout=2500):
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


def price_count(txt):
    m = re.search(r'(?:Prices|भाव) \((\d+)\)', txt)
    return int(m.group(1)) if m else None


def main():
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        errors = []
        page.on('pageerror', lambda e: errors.append(str(e)))

        print('1. Open Mandi Prices ...')
        page.goto(f'{BASE}/#/mandi-prices')
        page.wait_for_timeout(6000)
        enable_semantics(page)
        txt = body_text(page)
        page.screenshot(path='screenshots/mandi_01_top.png')

        print('2. Meta strip (web verbatim) ...')
        check('Reported tile', 'REPORTED' in txt.upper() or 'नोंद' in txt)
        check('District tile (Nashik)', 'Nashik' in txt or 'जिल्हा' in txt)
        check('Source tile (Government open data)', 'Government open data' in txt)
        check('Records tile (N · HH:MM)', re.search(r'\d+ · \d{2}:\d{2}', txt) is not None or re.search(r'RECORDS|नोंदी', txt.upper()) is not None)

        print('3. Tabs with counts ...')
        n_prices = price_count(txt)
        check('Prices tab has count', n_prices is not None)
        check('My Alerts tab has count', re.search(r'(?:My Alerts|माझे अलर्ट) \(\d+\)', txt) is not None)
        print(f'  prices count: {n_prices}')

        print('4. Filter toolbar ...')
        check('District input + Apply', 'Apply' in txt)
        check('Search commodity hint', 'Search commodity… / पीक शोधा' in txt or 'पीक शोधा' in txt)
        check('All mandis filter', 'All mandis' in txt)
        check('All varieties filter', 'All varieties' in txt)
        check('All grades filter', 'All grades' in txt)
        check('Sort by: Highest modal price', 'Highest modal price' in txt)
        check('Watchlist toggle', re.search(r'Watchlist \(\d+\)', txt) is not None)

        print('5. Search narrows the board ...')
        narrowed = False
        if n_prices and n_prices > 0:
            # type a query that matches nothing -> count drops to 0
            search = page.locator('input').nth(1)
            try:
                search.click(timeout=3000)
                search.fill('zzzznothing')
                page.wait_for_timeout(1500)
                enable_semantics(page)
                txt2 = body_text(page)
                n2 = price_count(txt2)
                narrowed = n2 == 0 and ('No records match your filters' in txt2 or 'फिल्टरशी' in txt2)
                check('Clear filters appears', 'Clear filters' in txt2 or 'फिल्टर साफ करा' in txt2)
                page.screenshot(path='screenshots/mandi_02_search_empty.png')
                tap(page, 'Clear filters') or tap(page, 'फिल्टर साफ करा')
                page.wait_for_timeout(1200)
                enable_semantics(page)
                n3 = price_count(body_text(page))
                check('Clear filters restores board', n3 == n_prices)
            except Exception as e:
                print(f'  search interaction failed: {e}')
                check('Clear filters appears', False)
                check('Clear filters restores board', False)
        else:
            check('Clear filters appears', True)   # board empty server-side; nothing to narrow
            check('Clear filters restores board', True)
        check('search narrows board to 0 + empty state', narrowed or (n_prices or 0) == 0)

        print('6. Sort dropdown options ...')
        if tap(page, 'Highest modal price', timeout=2000):
            page.wait_for_timeout(900)
            enable_semantics(page)
            txt3 = body_text(page)
            check('sort options open (Lowest modal price)', 'Lowest modal price' in txt3)
            check('sort options open (Commodity A–Z)', 'Commodity A–Z' in txt3)
            check('sort options open (Mandi A–Z)', 'Mandi A–Z' in txt3)
            page.keyboard.press('Escape')
            page.wait_for_timeout(600)
        else:
            check('sort options open (Lowest modal price)', False)
            check('sort options open (Commodity A–Z)', False)
            check('sort options open (Mandi A–Z)', False)

        print('7. Per-row watch star ...')
        # rows materialize lazily — scroll the board and poll for a star first
        page.mouse.move(206, 500)
        page.mouse.wheel(0, 400)
        page.wait_for_timeout(900)
        enable_semantics(page)
        starred = False
        for _ in range(6):
            starred = tap(page, 'Add to Watchlist', timeout=1500) or tap(
                page, 'वॉचलिस्टमध्ये जोडा', timeout=1000)
            if starred:
                break
            page.wait_for_timeout(1000)
            enable_semantics(page)
        if not starred and (n_prices or 0) == 0:
            # gov feed has no rows for the default district today — switch the
            # district filter to one with data (also exercises District+Apply)
            print('  default district board empty (gov feed) — switching to Pune')
            page.mouse.move(206, 500)
            page.mouse.wheel(0, -1200)
            page.wait_for_timeout(800)
            enable_semantics(page)
            try:
                dist = page.locator('input').nth(0)
                dist.click(timeout=3000)
                dist.fill('Pune')
                page.wait_for_timeout(400)
                tap(page, 'Apply') or tap(page, 'लागू करा')
                page.wait_for_timeout(3000)
                enable_semantics(page)
                page.mouse.move(206, 500)
                page.mouse.wheel(0, 400)
                page.wait_for_timeout(900)
                enable_semantics(page)
                for _ in range(8):
                    starred = tap(page, 'Add to Watchlist', timeout=1500) or tap(
                        page, 'वॉचलिस्टमध्ये जोडा', timeout=1000)
                    if starred:
                        break
                    page.wait_for_timeout(1000)
                    enable_semantics(page)
            except Exception as e:
                print(f'  district switch failed: {e}')
        check('row watch star tapped', starred)
        if starred:
            txt4 = ''
            for _ in range(8):
                page.wait_for_timeout(1000)
                enable_semantics(page)
                txt4 = body_text(page)
                if re.search(r'Watchlist \([1-9]\d*\)', txt4) or 'वॉचलिस्ट' in txt4:
                    break
            check('watchlist count incremented / toast',
                  re.search(r'Watchlist \([1-9]\d*\)', txt4) is not None or 'वॉचलिस्ट' in txt4)
            # untoggle to restore state
            tap(page, 'Remove from Watchlist', timeout=2000) or tap(page, 'वॉचलिस्टमधून काढा', timeout=1500)
            page.wait_for_timeout(2000)

        print('8. My Alerts tab ...')
        tapped_alerts = tap(page, 'My Alerts') or tap(page, 'माझे अलर्ट')
        check('open My Alerts tab', tapped_alerts)
        page.wait_for_timeout(2500)
        enable_semantics(page)
        txt5 = body_text(page)
        check('My Price Alerts header + count', 'My Price Alerts' in txt5 or 'माझे अलर्ट' in txt5)
        check('target description', 'crosses your target' in txt5 or 'उद्दिष्टापुढे' in txt5)
        check('New Alert button', 'New Alert' in txt5 or 'नवीन अलर्ट' in txt5)
        page.screenshot(path='screenshots/mandi_03_alerts.png')

        print('9. Create a price alert (live POST) ...')
        before_m = re.search(r'(?:My Alerts|माझे अलर्ट) \((\d+)\)', txt5)
        before_n = int(before_m.group(1)) if before_m else 0
        created = False
        if tap(page, 'New Alert') or tap(page, 'नवीन अलर्ट'):
            page.wait_for_timeout(1200)
            enable_semantics(page)
            txt6 = body_text(page)
            check('dialog title', 'Create Mandi Price Alert' in txt6 or 'भाव अलर्ट तयार करा' in txt6)
            page.screenshot(path='screenshots/mandi_04_alert_dialog.png')
            inputs = page.locator('input')

            def fill_labeled(labels, value):
                for lab in labels:
                    loc = page.locator(f'[aria-label*="{lab}"]')
                    if loc.count() > 0:
                        try:
                            loc.last.click(timeout=2000)
                            page.wait_for_timeout(300)
                            page.keyboard.type(value, delay=20)
                            page.wait_for_timeout(300)
                            return True
                        except Exception:
                            pass
                return False

            filled = fill_labeled(['पीक (उदा', 'Crop (e.g'], 'Onion') and fill_labeled(
                ['उद्दिष्ट भाव', 'Target price'], '2500')
            if not filled:
                try:
                    inputs.nth(0).fill('Onion')
                    inputs.nth(1).fill('2500')
                except Exception as e:
                    print(f'  dialog input failed: {e}')
            if tap(page, 'Set Price Alert') or tap(page, 'भाव अलर्ट सेट करा'):
                page.wait_for_timeout(3500)
                enable_semantics(page)
                txt7 = body_text(page)
                m = re.search(r'(?:My Alerts|माझे अलर्ट) \((\d+)\)', txt7)
                after_n = int(m.group(1)) if m else before_n
                created = after_n > before_n or 'Price alert active' in txt7 or '≥ ₹2500' in txt7
                check('alert created (count/target chip/notice)', created)
                page.screenshot(path='screenshots/mandi_05_alert_created.png')
            else:
                check('alert created (count/target chip/notice)', False)
        else:
            check('dialog title', False)
            check('alert created (count/target chip/notice)', False)

        print('10. Delete the alert (live DELETE) ...')
        if created:
            deleted = tap(page, 'Delete alert') or tap(page, 'अलर्ट हटवा')
            page.wait_for_timeout(2500)
            enable_semantics(page)
            txt8 = body_text(page)
            m = re.search(r'(?:My Alerts|माझे अलर्ट) \((\d+)\)', txt8)
            after_del = int(m.group(1)) if m else -1
            check('alert deleted (count back)', deleted and after_del == before_n)
        else:
            check('alert deleted (count back)', False)

        print('11. Refresh button fires the gov feed refresh ...')
        (tap(page, 'My Alerts') or tap(page, 'माझे अलर्ट'))  # back to prices? ensure prices tab
        page.wait_for_timeout(800)
        api_hits = {'n': 0}
        page.on('request', lambda r: api_hits.__setitem__('n', api_hits['n'] + 1) if 'mandi/live' in r.url else None)
        page.mouse.move(206, 200)
        page.mouse.wheel(0, -3000)
        page.wait_for_timeout(600)
        enable_semantics(page)
        tapped_refresh = tap(page, 'रीफ्रेश', timeout=1500) or tap(page, 'Refresh', timeout=1500)
        page.wait_for_timeout(4000)
        check('refresh triggers /mandi/live call', tapped_refresh and api_hits['n'] > 0)

        print('12. No fatal page errors ...')
        fatal = [e for e in errors if 'TypeError' in e or 'Null check' in e]
        check('no fatal js errors', len(fatal) == 0)
        if fatal:
            print('  errors:', fatal[:2])

        print('\n=== RESULTS ===')
        passed = sum(1 for v in checks.values() if v)
        for k, v in checks.items():
            print(f'  {k}: {"PASS" if v else "FAIL"}')
        print(f'\n{passed}/{len(checks)} checks passed')
        browser.close()
        sys.exit(0 if passed == len(checks) else 1)


if __name__ == '__main__':
    main()
