# Android App

Android client for Bro Trainer MVP.

## Features
- Local monitoring service based on UsageStats polling.
- Rule-based intervention trigger with cooldown + snooze support.
- Overlay/notification intervention UI with actions:
  - Done
  - Snooze 15m
  - Dismiss
- HTTP client integration with API v1 (`done`, `snooze`, `interventions/events`).

## Project layout
- `app/src/main/java/com/brotrainer/ui`: `MainActivity`, `OverlayService`.
- `app/src/main/java/com/brotrainer/monitor`: activity monitor + foreground app detection.
- `app/src/main/java/com/brotrainer/core`: rule engine and local state helpers.
- `app/src/main/java/com/brotrainer/network`: API client.
- `app/src/test`: JVM unit tests for core decisioning and API request behavior.

## Local commands
- `cd /Users/velizard/Projects/bro-trainer/android`
- `./gradlew assembleDebug`
- `./gradlew testDebugUnitTest`

## Runtime requirements
- Usage Access permission.
- Overlay permission.
- Foreground service + notification permissions.
- Reachable server URL (default: `http://seggver:18080`).
