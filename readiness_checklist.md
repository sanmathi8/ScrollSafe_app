# ScrollSafe Deployment Readiness Checklist

This checklist is designed for final verification on **physical Android hardware** before production release.

## 1. Persistence & Recovery
- [ ] **Reboot Recovery**: Power off the device and restart.
    - [ ] Observe `ScrollSafeBootReceiver` logs in the diagnostic export.
    - [ ] Ensure the app correctly restores its monitoring state without user interaction.
- [ ] **Accessibility Persistence**: Disable Accessibility manually and re-enable it.
    - [ ] Verify the "ACCESSIBILITY DISABLED" banner appears in the Dashboard.
    - [ ] Verify the app redirects correctly to settings when prompted.

## 2. Hardware Connectivity
- [ ] **SIM Removal**: Remove the SIM card while the app is running.
    - [ ] Verify the "NO SIM CARD DETECTED" banner appears.
    - [ ] Attempt an SMS alert (manually or via block) and verify the "ALERT FAILED" SnackBar appears.
- [ ] **Network Switching**: Toggle WiFi and Mobile Data off/on.
    - [ ] Verify "OFFLINE MODE" banner behaviors.
    - [ ] Ensure Firebase Auth session persists through connectivity gaps.

## 3. Security & Hardening
- [ ] **Encryption Check**: On a rooted device (test environment only), verify that the `secured_scrollsafe_prefs.xml` file is encrypted and unreadable as plain text.
- [ ] **Whitelist Integrity**: Try to open 5 different whitelisted apps.
- [ ] **Block Accuracy**: Try to open 5 different non-whitelisted apps.
    - [ ] Verify that each attempt is blocked and redirected to the Home Screen.
    - [ ] Verify that the `BlockOverlay` appears after the redirection.
- [ ] **SMS Cooldown**: Trigger a block, then trigger another block within 5 minutes.
    - [ ] Verify only ONE SMS is sent to the parent.

## 4. Performance & UX
- [ ] **Battery Drain Test**: Let the app run in the background for 2 hours with monitoring active.
    - [ ] Check System Settings > Battery to ensure ScrollSafe usage is < 2%.
- [ ] **Stress Switching**: Rapidly switch between multiple apps using the Recents menu.
    - [ ] Verify no "System UI has stopped" or app ANRs (Application Not Responding).
- [ ] **Log Export**: Shared the technical log to an external email/app.
    - [ ] Verify the .log file contains structured events (BLOCK, SYSTEM, BOOT).

---
**Status: READY FOR HARDWARE STAGING**
