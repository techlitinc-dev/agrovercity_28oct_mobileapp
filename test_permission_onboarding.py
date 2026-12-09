#!/usr/bin/env python3
"""First-launch permissions onboarding — Playwright verification (web).

Asserts (Flutter web renders to canvas — text lives in aria-labels, so we
enable semantics and read aria-labels like the other test_*.py suites):
  1. Fresh storage → permission onboarding shows before any destination
  2. Camera / Photos & Files / Location / Microphone rows with purposes
  3. Web rows are "Browser"-managed with Try-it guidance
  4. Continue forwards to login/registration
  5. Reload → onboarding NOT shown again (flag persisted)

Needs the app already served on :8090.
"""
import sys
from playwright.sync_api import sync_playwright

BASE = "http://localhost:8090"


def body_text(page):
    return page.evaluate(
        """() => {
        let t = document.body.innerText || '';
        document.querySelectorAll('[aria-label]').forEach(e => { t += '\\n' + e.getAttribute('aria-label'); });
        return t;
    }"""
    )


def is_ready(t):
    # "Enable accessibility" is the semantics placeholder itself — the app is
    # only readable once real content shows up.
    return bool(t.strip()) and "Enable accessibility" not in t


def wait_text(page, s, tmo=20):
    for _ in range(tmo):
        t = body_text(page)
        if s in t:
            return t, True
        page.wait_for_timeout(1000)
    return body_text(page), False


passed = failed = 0


def check(name, cond):
    global passed, failed
    if cond:
        passed += 1
        print(f"  PASS  {name}")
    else:
        failed += 1
        print(f"  FAIL  {name}")


with sync_playwright() as p:
    browser = p.chromium.launch()
    ctx = browser.new_context(viewport={"width": 420, "height": 900})
    page = ctx.new_page()

    page.goto(BASE)
    # The web-server compiles on first hit and auto-reloads when done — that
    # reload resets the semantics tree. The placeholder click is a TOGGLE, so
    # only click it when the body reads empty (clicking every poll would keep
    # flipping semantics back off).
    body = ""
    for _ in range(45):
        body = body_text(page)
        if is_ready(body):
            break
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(2000)

    body, ok = wait_text(page, "Allow app permissions")
    check("onboarding shows on first launch", ok)
    check("camera row", "Camera" in body)
    check("photos row", "Photos & Files" in body)
    check("location row", "Location" in body)
    check("microphone row", "Microphone" in body)
    check("camera purpose listed", "AI Crop Scanner" in body)
    check("web rows marked Browser-managed", "Browser" in body)

    page.get_by_text("Try it", exact=True).first.click()
    page.wait_for_timeout(1000)
    body = body_text(page)
    check("Try-it shows browser guidance", "lock icon" in body)

    page.get_by_text("Continue", exact=True).click()
    page.wait_for_timeout(3000)
    body = body_text(page)
    arrived = ("Secure Login" in body) or ("Register" in body) or ("मोबाईल" in body) \
        or ("Mobile" in body) or ("OTP" in body)
    check("Continue forwards to login/registration", arrived)

    page.reload()
    for _ in range(20):
        body = body_text(page)
        if is_ready(body):
            break
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(2000)
    check("onboarding not shown after reload", "Allow app permissions" not in body)

    page.screenshot(path="screenshots/permission_onboarding_web.png")
    browser.close()

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
