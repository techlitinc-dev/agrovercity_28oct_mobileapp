import time
from playwright.sync_api import sync_playwright

def run():
    with sync_playwright() as p:
        browser = p.chromium.launch(channel='chrome', headless=True)
        page = browser.new_page(viewport={'width': 412, 'height': 892}, device_scale_factor=2)
        page.goto('http://localhost:8085')
        page.wait_for_timeout(3500)
        
        # Enable Flutter semantics
        page.evaluate('document.querySelector("flt-semantics-placeholder")?.click()')
        page.wait_for_timeout(1000)
        
        # 1. Switch to Registration Tab
        reg_tab = page.locator('[role="button"]:has-text("Register"), [aria-label*="Register"], [aria-label*="RegistrationTab"]').first
        if reg_tab.count() > 0:
            reg_tab.click()
        else:
            page.mouse.click(310, 220)
        print("1. Switched to Registration tab")
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/reg_step1.png')
        
        # 2. Click Send OTP button
        send_otp_btn = page.locator('[role="button"]:has-text("Send OTP"), [aria-label*="Send OTP"]').first
        if send_otp_btn.count() > 0:
            send_otp_btn.click()
        else:
            page.mouse.click(206, 755)
        print("2. Clicked Send OTP")
        page.wait_for_timeout(3500)
        page.screenshot(path='screenshots/reg_step1_otp_sent.png')
        
        # 3. Click Verify OTP button (devOtp is auto-filled)
        verify_btn = page.locator('[role="button"]:has-text("OTP सत्यापि"), [aria-label*="OTP सत्यापि"]').first
        if verify_btn.count() > 0:
            verify_btn.click()
        else:
            page.mouse.click(206, 755)
        print("3. Clicked verify OTP button")
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/reg_step2_mpin.png')
        
        # 4. Step 2: Fill both MPIN fields
        inputs = page.locator('input').all()
        print(f"Found {len(inputs)} inputs in Step 2")
        if len(inputs) >= 2:
            inputs[0].click()
            inputs[0].fill('1234')
            page.wait_for_timeout(200)
            inputs[1].click()
            inputs[1].fill('1234')
            page.wait_for_timeout(300)
        else:
            page.mouse.click(206, 472)
            page.keyboard.type('1234')
            page.mouse.click(206, 575)
            page.keyboard.type('1234')
            
        page.wait_for_timeout(1000)
        page.screenshot(path='screenshots/reg_step2_filled.png')
        print("4. Filled MPIN")
        
        # Click Save MPIN button
        save_mpin_btn = page.locator('[role="button"]:has-text("MPIN सहेजें"), [aria-label*="MPIN सहेजें"]').first
        if save_mpin_btn.count() > 0:
            save_mpin_btn.click()
        else:
            page.mouse.click(206, 655)
        print("5. Clicked Save MPIN button")
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/reg_step3_farm.png')
        print("Saved reg_step3_farm.png")
        
        # 5. Scroll Step 3 to show crops & submit button
        page.mouse.wheel(0, 700)
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/reg_step3_scrolled.png')
        print("Saved reg_step3_scrolled.png")
        
        # Click Complete Registration button
        comp_btn = page.locator('[role="button"]:has-text("पंजीकरण पूर्ण करें"), [aria-label*="पंजीकरण पूर्ण करें"]').first
        if comp_btn.count() > 0:
            comp_btn.click(force=True)
        else:
            page.mouse.click(206, 760)
        print("6. Clicked Complete Registration button")
        page.wait_for_timeout(5000)
        page.screenshot(path='screenshots/reg_completed_home.png')
        print("Saved reg_completed_home.png")
        
        browser.close()
        print("All completed successfully!")

if __name__ == '__main__':
    run()
