import time
import sys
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
        
        print("1. Navigating to Registration Wizard...")
        # Click the 'Register' tab (x=300, y=238)
        reg_tab = page.locator('[role="button"]:has-text("Register"), [aria-label*="Register"]').first
        if reg_tab.count() > 0:
            reg_tab.click()
        else:
            page.mouse.click(300, 238)
        page.wait_for_timeout(1500)
        
        # Click 'Send OTP' button (approx x=206, y=500-510 or by button text)
        print("2. Sending OTP...")
        send_otp_btn = page.locator('[role="button"]:has-text("OTP भेजें"), [aria-label*="OTP भेजें"]').first
        if send_otp_btn.count() > 0:
            send_otp_btn.click()
        else:
            page.mouse.click(206, 508)
        page.wait_for_timeout(3000)
        
        page.screenshot(path='screenshots/reg_step1_clean.png')
        print("Captured Step 1: reg_step1_clean.png")
        
        # Verify OTP
        # In our Flutter code, _devOtp is automatically set into _otpController upon sendOtp response!
        # Click the verify button
        print("3. Verifying OTP...")
        verify_btn = page.locator('[role="button"]:has-text("OTP सत्यापित करें"), [aria-label*="OTP सत्यापित करें"]').first
        if verify_btn.count() > 0:
            verify_btn.click()
        else:
            # Click bottom button (approx y=890 on screen or scroll if needed)
            page.mouse.click(206, 895)
        page.wait_for_timeout(2500)
        
        page.screenshot(path='screenshots/reg_step2_clean.png')
        print("Captured Step 2: reg_step2_clean.png")
        
        # Step 2: Fill MPIN
        print("4. Filling MPIN...")
        # In step 2, there are two MPIN inputs
        # Let's find inputs or click coordinates
        # Let's see semantics inputs
        inputs = page.locator('input').all()
        print(f"Found {len(inputs)} input fields in step 2")
        # In Step 2, the MPIN inputs:
        if len(inputs) >= 2:
            inputs[0].click()
            inputs[0].fill('1234')
            page.wait_for_timeout(300)
            inputs[1].click()
            inputs[1].fill('1234')
        else:
            # Fallback coordinates:
            page.mouse.click(206, 390)
            page.keyboard.type('1234')
            page.mouse.click(206, 490)
            page.keyboard.type('1234')
            
        page.wait_for_timeout(1000)
        page.screenshot(path='screenshots/reg_step2_filled.png')
        
        # Click Next (सुरक्षा सहेजें और आगे बढ़ें)
        print("5. Proceeding to Step 3...")
        step2_btn = page.locator('[role="button"]:has-text("सुरक्षा सहेजें"), [aria-label*="सुरक्षा सहेजें"]').first
        if step2_btn.count() > 0:
            step2_btn.click()
        else:
            page.mouse.click(206, 580)
            
        page.wait_for_timeout(2500)
        page.screenshot(path='screenshots/reg_step3_clean.png')
        print("Captured Step 3: reg_step3_clean.png")
        
        # In Step 3: Farm & Crops
        # Village is pre-filled with 'Pimpalgaon', Tehsil with 'Niphad'
        # Click Complete Registration button
        print("6. Submitting Onboarding (Path A)...")
        complete_btn = page.locator('[role="button"]:has-text("पंजीकरण पूर्ण करें"), [aria-label*="पंजीकरण पूर्ण करें"]').first
        if complete_btn.count() > 0:
            complete_btn.click()
        else:
            # It's at the bottom of the form
            page.mouse.wheel(0, 500)
            page.wait_for_timeout(1000)
            page.screenshot(path='screenshots/reg_step3_scrolled.png')
            page.mouse.click(206, 820)
            
        page.wait_for_timeout(5000)
        page.screenshot(path='screenshots/reg_completed_clean.png')
        print("Captured Completed: reg_completed_clean.png")
        
        browser.close()
        print("Verification finished successfully!")

if __name__ == '__main__':
    run()
