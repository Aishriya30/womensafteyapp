package com.example.womensafetyapp

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent
import android.os.SystemClock

class VolumeKeyAccessibilityService : AccessibilityService() {

    private var tapCount = 0
    private var lastTapTime: Long = 0
    private val tapWindowMs = 2000L // 2 seconds to press 3 times
    private val debounceMs = 250L // ignore taps within 250ms of each other to count double events as one

    override fun onKeyEvent(event: KeyEvent): Boolean {
        val keyCode = event.keyCode
        val action = event.action

        if (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN) {
            if (action == KeyEvent.ACTION_DOWN) {
                val now = SystemClock.uptimeMillis()
                
                // Debounce check to ensure rapid multiple events (like hold) aren't counted multiple times
                if (now - lastTapTime > debounceMs) {
                    if (now - lastTapTime > tapWindowMs) {
                        tapCount = 1
                    } else {
                        tapCount++
                    }
                    lastTapTime = now

                    if (tapCount >= 3) {
                        tapCount = 0
                        lastTapTime = 0
                        launchAppAndTriggerSOS()
                    }
                }
            }
            // Return false to let the volume change normally
            return false
        }
        return super.onKeyEvent(event)
    }

    private fun launchAppAndTriggerSOS() {
        val intent = Intent(this, MainActivity::class.java).apply {
            action = "TRIGGER_SOS"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("trigger_sos", true)
        }
        startActivity(intent)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}

    override fun onInterrupt() {}
}
