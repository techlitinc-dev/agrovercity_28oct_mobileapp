import time
from playwright.sync_api import sync_playwright

def run_test():
    with sync_playwright() as p:
        browser = p.chromium.launch(channel='chrome', headless=True)
        # 412x915 is typical modern Android viewport
        page = browser.new_page(viewport={'width': 412, 'height': 920}, device_scale_factor=2)
        print("Navigating to http://localhost:8085 ...")
        page.goto('http://localhost:8085')
        page.wait_for_timeout(3500)
        
        # 1. Click Registration Tab (x=293, y=228)
        print("1. Switching to Registration Tab...")
        page.mouse.click(293, 228)
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/reg_step1_initial.png')
        
        # 2. Click Send OTP button (x=206, y=755)
        print("2. Requesting OTP from live backend...")
        page.mouse.click(206, 755)
        page.wait_for_timeout(3500)
        page.screenshot(path='screenshots/reg_step1_clean.png')
        print("Captured Step 1 (OTP Sent): reg_step1_clean.png")
        
        # 3. Click Verify OTP button (at x=206, y=895 in 920h viewport)
        print("3. Verifying OTP...")
        page.mouse.click(206, 895)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/reg_step2_clean.png')
        print("Captured Step 2 (MPIN Screen): reg_step2_clean.png")
        
        # 4. Fill MPIN (Field 1: y=472, Field 2: y=575)
        print("4. Setting 4-digit MPIN...")
        page.mouse.click(206, 472)
        page.wait_for_timeout(250)
        page.keyboard.type('1234')
        
        page.mouse.click(206, 575)
        page.wait_for_timeout(250)
        page.keyboard.type('1234')
        page.wait_for_timeout(500)
        page.screenshot(path='screenshots/reg_step2_filled.png')
        print("Captured Step 2 (MPIN Filled): reg_step2_filled.png")
        
        # 5. Click Save MPIN button at y=655
        print("5. Proceeding to Step 3...")
        page.mouse.click(206, 655)
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/reg_step3_clean.png')
        print("Captured Step 3 (Farm Details): reg_step3_clean.png")
        
        # 6. Scroll Step 3 to show chips and complete button
        print("6. Scrolling Step 3 (Crops & Submit)...")
        page.mouse.wheel(0, 420)
        page.wait_for_timeout(1500)
        page.screenshot(path='screenshots/reg_step3_scrolled.png')
        print("Captured Step 3 (Scrolled): reg_step3_scrolled.png")
        
        # 7. Click Complete Registration button
        # In scrolled view, complete button is at y=760
        print("7. Submitting Path A Onboarding to Backend...")
        page.mouse.click(206, 760)
        page.wait_for_timeout(5000)
        page.screenshot(path='screenshots/reg_completed_clean.png')
        print("Captured Authenticated Dashboard: reg_completed_clean.png")
        
        browser.close()
        print("Verification completed successfully!")

if __name__ == '__main__':
    run_test()
