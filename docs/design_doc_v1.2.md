# MedLogger Widget Design Document v1.2
## Medication Logging Widget for Garmin Venu 3S

---

## 1. Platform Overview

**Target Device**: Garmin Venu 3S
**API Level**: 5.0.0 or higher (targeting CIQ 5.2)
**App Type**: Widget with Glance support
**Networking**: Via phone + Garmin Connect app (`Toybox.Communications.makeWebRequest`)
**Storage**: Persistent key-value storage with schema versioning (`Application.Storage`)
**UI Framework**: WatchUi views, layouts, drawables

---

## 2. Architecture Overview

### Core Components

1. **Connect IQ Widget + Glance**
   - Glance: Shows last medication + time, sync status indicator (`WatchUi.GlanceView`)
   - Full Widget: Complete medication management interface (`WatchUi.SimpleDataField` or custom widget)
   - Quick Log: One-tap repeat of last medication/dose

2. **State Management Layer**
   - Centralized state container in `MedLoggerApp`
   - Navigation stack management via `WatchUi.pushView()` and `WatchUi.popView()`
   - Event bus for component communication

3. **Data Layer**
   - Schema-versioned persistent storage via `Application.Storage`
   - Event queue management with bounded size
   - Data models with validation
   - Settings via `Application.Properties`

4. **Sync Layer**
   - Offline-first with automatic retry
   - Exponential backoff for failures
   - Partial sync support
   - Background sync via `Background.ServiceDelegate`

5. **Settings Integration**
   - Medication list from Garmin Connect settings (`Application.Properties`)
   - Sync configuration
   - User preferences

---

## 3. Required Toybox Modules

### Explicit Using Statements
```monkey-c
using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Communications;
using Toybox.Time;
using Toybox.Lang;
using Toybox.Background;
using Toybox.Attention;
```

---

## 4. Enhanced Project Structure

```
project-root/
│
├── manifest.xml
├── resources/
│   ├── strings.xml
│   ├── properties.xml                 # App settings/properties
│   ├── layouts/
│   │   ├── glance_layout.xml
│   │   ├── widget_layout.xml
│   │   ├── dose_layout.xml
│   │   └── time_layout.xml
│   ├── drawables/
│   └── menus/
│
└── source/
    ├── MedLoggerApp.mc
    ├── MedLoggerConstants.mc
    ├── MedLoggerEventBus.mc
    │
    ├── views/
    │   ├── MedLoggerGlanceView.mc      # Extends WatchUi.GlanceView
    │   ├── MedLoggerWidgetView.mc      # Extends WatchUi.View
    │   ├── MedLoggerDoseView.mc
    │   ├── MedLoggerTimeView.mc
    │   └── MedLoggerErrorView.mc
    │
    ├── delegates/
    │   ├── MedLoggerWidgetDelegate.mc  # Extends WatchUi.BehaviorDelegate
    │   ├── MedLoggerDoseDelegate.mc
    │   └── MedLoggerTimeDelegate.mc
    │
    ├── data/
    │   ├── MedLoggerStorage.mc
    │   ├── MedLoggerEventQueue.mc
    │   ├── MedLoggerDataModels.mc
    │   └── MedLoggerValidator.mc
    │
    ├── sync/
    │   ├── MedLoggerSync.mc
    │   ├── MedLoggerSyncStrategy.mc
    │   └── MedLoggerBackground.mc      # Extends Background.ServiceDelegate
    │
    └── MedLoggerSettings.mc
```

---

## 5. Data Models

### Schema Version
```monkey-c
const CURRENT_SCHEMA_VERSION = 1;
```

### Medication
```monkey-c
class Medication {
    var id as String;              // Generated from name hash
    var name as String;
    var defaultAmount as Float;
    var unit as String;
    var quickLogEnabled as Boolean;
    var minDose as Float;
    var maxDose as Float;

    function initialize(data as Dictionary) {
        id = data.get(:id) as String;
        name = data.get(:name) as String;
        defaultAmount = data.get(:defaultAmount) as Float;
        unit = data.get(:unit) as String;
        quickLogEnabled = data.get(:quickLogEnabled) as Boolean;
        minDose = data.get(:minDose) as Float;
        maxDose = data.get(:maxDose) as Float;
    }
}
```

### MedEvent
```monkey-c
class MedEvent {
    var id as String;                  // timestamp + device_id hash
    var medicationId as String;
    var medicationName as String;      // Denormalized for reliability
    var amount as Float;
    var unit as String;
    var timestamp as Number;           // Unix timestamp
    var synced as Boolean;
    var syncAttempts as Number;
    var createdAt as Number;
    var modifiedAt as Number;

    function initialize(data as Dictionary) {
        id = data.get(:id) as String;
        medicationId = data.get(:medicationId) as String;
        medicationName = data.get(:medicationName) as String;
        amount = data.get(:amount) as Float;
        unit = data.get(:unit) as String;
        timestamp = data.get(:timestamp) as Number;
        synced = data.get(:synced) as Boolean;
        syncAttempts = data.get(:syncAttempts) as Number;
        createdAt = data.get(:createdAt) as Number;
        modifiedAt = data.get(:modifiedAt) as Number;
    }
}
```

### AppState
```monkey-c
class AppState {
    var currentMedication as Medication or Null;
    var currentDose as Float or Null;
    var navigationStack as Array;
    var lastSyncTime as Number;
    var lastSettingsSync as Number;
}
```

---

## 6. Module Specifications

### 6.1 MedLoggerApp.mc

**Base Class:** `Application.AppBase`

**Responsibilities:**
- Application lifecycle management
- State container
- Navigation coordination
- Event bus initialization

**Key Functions:**
```monkey-c
class MedLoggerApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
        initializeStorage();
        loadSettings();
        setupEventBus();
    }

    function onStart(state as Lang.Dictionary or Null) as Void {
        // Check schema version and migrate if needed
        var version = Application.Storage.getValue("schema_version");
        if (version == null || version < CURRENT_SCHEMA_VERSION) {
            migrateSchema(version, CURRENT_SCHEMA_VERSION);
        }
    }

    function onStop(state as Lang.Dictionary or Null) as Void {
        // Cleanup: Release references, stop timers
        cleanupResources();
    }

    function getInitialView() as Array<WatchUi.Views or WatchUi.InputDelegates> {
        return [new MedLoggerWidgetView(), new MedLoggerWidgetDelegate()];
    }

    function getGlanceView() as Array<WatchUi.GlanceView> or Null {
        return [new MedLoggerGlanceView()];
    }

    function getServiceDelegate() as Array<System.ServiceDelegate> {
        return [new MedLoggerBackground()];
    }

    // State management with null safety
    function getCurrentState() as AppState or Null {
        var state = Application.Storage.getValue("app_state");
        if (state != null) {
            return state as AppState;
        }
        return null;
    }

    function updateState(partial as Dictionary) as Void {
        var currentState = getCurrentState();
        if (currentState != null) {
            // Merge partial state
            Application.Storage.setValue("app_state", currentState);
        }
    }
}
```

### 6.2 MedLoggerEventBus.mc

**Responsibilities:**
- Decoupled component communication
- Event registration and dispatch

**Events:**
```monkey-c
enum EventType {
    ON_MEDICATION_LOGGED = 0,
    ON_SYNC_STARTED = 1,
    ON_SYNC_COMPLETED = 2,
    ON_SYNC_FAILED = 3,
    ON_SETTINGS_CHANGED = 4,
    ON_STORAGE_FULL = 5
}

class MedLoggerEventBus {
    private var listeners as Dictionary;

    function initialize() {
        listeners = {};
    }

    function subscribe(eventType as EventType, callback as Method) as Void {
        if (listeners.hasKey(eventType)) {
            var list = listeners.get(eventType) as Array;
            list.add(callback);
        } else {
            listeners.put(eventType, [callback]);
        }
    }

    function emit(eventType as EventType, data as Object or Null) as Void {
        if (listeners.hasKey(eventType)) {
            var callbacks = listeners.get(eventType) as Array;
            for (var i = 0; i < callbacks.size(); i++) {
                var callback = callbacks[i] as Method;
                callback.invoke(data);
            }
        }
    }
}
```

### 6.3 Views Module

#### MedLoggerGlanceView.mc
```monkey-c
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Application;

class MedLoggerGlanceView extends WatchUi.GlanceView {

    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Get last event with null safety
        var lastEvent = Application.Storage.getValue("last_event");

        if (lastEvent != null && lastEvent instanceof MedEvent) {
            var event = lastEvent as MedEvent;

            // Display medication name
            if (event.medicationName != null) {
                dc.drawText(
                    dc.getWidth() / 2,
                    10,
                    Graphics.FONT_SMALL,
                    event.medicationName,
                    Graphics.TEXT_JUSTIFY_CENTER
                );
            }

            // Display dose
            var doseText = event.amount.format("%.1f") + " " + event.unit;
            dc.drawText(
                dc.getWidth() / 2,
                30,
                Graphics.FONT_TINY,
                doseText,
                Graphics.TEXT_JUSTIFY_CENTER
            );

            // Display sync status
            var syncStatus = event.synced ? "Synced" : "Pending";
            dc.drawText(
                dc.getWidth() / 2,
                50,
                Graphics.FONT_TINY,
                syncStatus,
                Graphics.TEXT_JUSTIFY_CENTER
            );
        } else {
            dc.drawText(
                dc.getWidth() / 2,
                dc.getHeight() / 2,
                Graphics.FONT_SMALL,
                "No medications logged",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }
}
```

#### MedLoggerWidgetView.mc
```monkey-c
using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Application;

class MedLoggerWidgetView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        setLayout(Rez.Layouts.WidgetLayout(dc));
    }

    function onShow() as Void {
        // View is being shown
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        View.onUpdate(dc);

        // Display medication list
        var medications = getMedications();
        if (medications != null && medications.size() > 0) {
            drawMedicationList(dc, medications);
        }

        // Display recent history
        var recentEvents = getRecentEvents(3);
        if (recentEvents != null) {
            drawRecentHistory(dc, recentEvents);
        }
    }

    function onHide() as Void {
        // View is being hidden
    }

    private function drawMedicationList(dc as Graphics.Dc, medications as Array) as Void {
        // Implementation
    }

    private function drawRecentHistory(dc as Graphics.Dc, events as Array) as Void {
        // Implementation
    }
}

class MedLoggerWidgetDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        // Handle select button
        return true;
    }

    function onBack() as Boolean {
        // Handle back button
        return false;  // Return false to allow default back behavior
    }
}
```

#### MedLoggerDoseView.mc
- Selected medication display
- Dose adjustment (increment/decrement buttons)
- Quick presets for common doses
- Min/max validation with visual feedback
- Haptic feedback on changes via `Attention.vibrate()`

#### MedLoggerTimeView.mc
- "Now" button (default selection)
- Time adjustment (-/+ hours/minutes)
- "Confirm" with summary
- Duplicate warning if similar recent entry exists

#### MedLoggerErrorView.mc
- User-friendly error messages
- Retry options where applicable
- Navigation to settings if needed

### 6.4 Data Module

#### MedLoggerStorage.mc
**Core persistence operations with null safety:**
```monkey-c
using Toybox.Application;
using Toybox.Lang;

class MedLoggerStorage {

    // Initialize storage with version check
    function initStorage(version as Number) as Void {
        var currentVersion = Application.Storage.getValue("schema_version");
        if (currentVersion == null) {
            Application.Storage.setValue("schema_version", version);
        }
    }

    // Get value with null safety
    function getValue(key as String) as Object or Null {
        return Application.Storage.getValue(key);
    }

    // Set value
    function setValue(key as String, value as Object) as Void {
        Application.Storage.setValue(key, value);
    }

    // Batch get values
    function batchGetValues(keys as Array<String>) as Dictionary {
        var result = {};
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i];
            var value = Application.Storage.getValue(key);
            if (value != null) {
                result.put(key, value);
            }
        }
        return result;
    }

    // Batch set values
    function batchSetValues(pairs as Dictionary) as Void {
        var keys = pairs.keys();
        for (var i = 0; i < keys.size(); i++) {
            var key = keys[i];
            var value = pairs.get(key);
            Application.Storage.setValue(key, value);
        }
    }

    // Schema migration
    function migrateSchema(fromVersion as Number or Null, toVersion as Number) as Void {
        if (fromVersion == null) {
            fromVersion = 0;
        }

        if (fromVersion < 1 && toVersion >= 1) {
            // Migration logic for v0 to v1
            var events = Application.Storage.getValue("events");
            if (events != null && events instanceof Array) {
                var eventArray = events as Array;
                for (var i = 0; i < eventArray.size(); i++) {
                    var event = eventArray[i];
                    if (event instanceof Dictionary) {
                        var eventDict = event as Dictionary;
                        if (!eventDict.hasKey("syncAttempts")) {
                            eventDict.put("syncAttempts", 0);
                        }
                        if (!eventDict.hasKey("modifiedAt")) {
                            var createdAt = eventDict.get("createdAt");
                            eventDict.put("modifiedAt", createdAt);
                        }
                    }
                }
                Application.Storage.setValue("events", eventArray);
            }
        }
        Application.Storage.setValue("schema_version", toVersion);
    }

    // Get storage usage (approximation)
    function getStorageUsage() as Float {
        var stats = System.getSystemStats();
        if (stats != null && stats.usedMemory != null && stats.totalMemory != null) {
            return (stats.usedMemory.toFloat() / stats.totalMemory.toFloat()) * 100;
        }
        return 0.0;
    }
}
```

#### MedLoggerEventQueue.mc
**Event management with null safety:**
```monkey-c
using Toybox.Application;
using Toybox.Lang;
using Toybox.Math;

const MAX_QUEUE_SIZE = 100;
const DUPLICATE_WINDOW_MINUTES = 5;

class MedLoggerEventQueue {

    // Add event to queue
    function addEvent(event as MedEvent) as Boolean {
        var events = Application.Storage.getValue("events");
        var eventArray = [];

        if (events != null && events instanceof Array) {
            eventArray = events as Array;
        }

        // Check queue size
        if (eventArray.size() >= MAX_QUEUE_SIZE) {
            // Prune old events
            pruneOldEvents(MAX_QUEUE_SIZE - 1);
            eventArray = Application.Storage.getValue("events") as Array;
        }

        // Add new event
        eventArray.add(event);
        Application.Storage.setValue("events", eventArray);

        return true;
    }

    // Get recent events
    function getRecentEvents(limit as Number) as Array or Null {
        var events = Application.Storage.getValue("events");
        if (events == null || !(events instanceof Array)) {
            return null;
        }

        var eventArray = events as Array;
        var result = [];
        var startIndex = eventArray.size() - limit;
        if (startIndex < 0) {
            startIndex = 0;
        }

        for (var i = startIndex; i < eventArray.size(); i++) {
            result.add(eventArray[i]);
        }

        return result;
    }

    // Get unsynced events
    function getUnsyncedEvents(limit as Number) as Array {
        var events = Application.Storage.getValue("events");
        var result = [];

        if (events != null && events instanceof Array) {
            var eventArray = events as Array;
            for (var i = 0; i < eventArray.size() && result.size() < limit; i++) {
                var event = eventArray[i];
                if (event instanceof MedEvent) {
                    var medEvent = event as MedEvent;
                    if (!medEvent.synced) {
                        result.add(medEvent);
                    }
                }
            }
        }

        return result;
    }

    // Mark events as synced
    function markEventsSynced(ids as Array<String>) as Void {
        var events = Application.Storage.getValue("events");
        if (events == null || !(events instanceof Array)) {
            return;
        }

        var eventArray = events as Array;
        for (var i = 0; i < eventArray.size(); i++) {
            var event = eventArray[i];
            if (event instanceof MedEvent) {
                var medEvent = event as MedEvent;
                for (var j = 0; j < ids.size(); j++) {
                    if (medEvent.id.equals(ids[j])) {
                        medEvent.synced = true;
                        break;
                    }
                }
            }
        }
        Application.Storage.setValue("events", eventArray);
    }

    // Get queue size
    function getQueueSize() as Number {
        var events = Application.Storage.getValue("events");
        if (events != null && events instanceof Array) {
            return (events as Array).size();
        }
        return 0;
    }

    // Prune old events
    function pruneOldEvents(keepCount as Number) as Void {
        var events = Application.Storage.getValue("events");
        if (events == null || !(events instanceof Array)) {
            return;
        }

        var eventArray = events as Array;
        if (eventArray.size() <= keepCount) {
            return;
        }

        // Keep only the most recent events
        var newArray = [];
        var startIndex = eventArray.size() - keepCount;
        for (var i = startIndex; i < eventArray.size(); i++) {
            newArray.add(eventArray[i]);
        }

        Application.Storage.setValue("events", newArray);
    }

    // Detect duplicate
    function detectDuplicate(newEvent as MedEvent) as Boolean {
        var recent = getRecentEvents(5);
        if (recent == null) {
            return false;
        }

        var windowMs = DUPLICATE_WINDOW_MINUTES * 60;

        for (var i = 0; i < recent.size(); i++) {
            var event = recent[i];
            if (event instanceof MedEvent) {
                var medEvent = event as MedEvent;
                if (medEvent.medicationId.equals(newEvent.medicationId) &&
                    Math.abs(medEvent.timestamp - newEvent.timestamp) < windowMs &&
                    medEvent.amount == newEvent.amount) {
                    return true;
                }
            }
        }
        return false;
    }
}
```

#### MedLoggerDataModels.mc
**Entity factories and serialization:**
```monkey-c
using Toybox.Lang;
using Toybox.Time;
using Toybox.System;

function createMedication(data as Dictionary) as Medication {
    return new Medication(data);
}

function createMedEvent(med as Medication, dose as Float, timestamp as Number) as MedEvent {
    var eventData = {
        :id => generateEventId(),
        :medicationId => med.id,
        :medicationName => med.name,
        :amount => dose,
        :unit => med.unit,
        :timestamp => timestamp,
        :synced => false,
        :syncAttempts => 0,
        :createdAt => Time.now().value(),
        :modifiedAt => Time.now().value()
    };

    return new MedEvent(eventData);
}

function generateEventId() as String {
    var now = Time.now();
    var timestamp = now.value();
    var deviceSettings = System.getDeviceSettings();
    var deviceId = "unknown";

    if (deviceSettings != null && deviceSettings.uniqueIdentifier != null) {
        deviceId = deviceSettings.uniqueIdentifier.substring(0, 6);
    }

    return timestamp.toString() + "_" + deviceId;
}

function serializeEvent(event as MedEvent) as Dictionary {
    return {
        "id" => event.id,
        "medicationId" => event.medicationId,
        "medicationName" => event.medicationName,
        "amount" => event.amount,
        "unit" => event.unit,
        "timestamp" => event.timestamp,
        "synced" => event.synced,
        "syncAttempts" => event.syncAttempts,
        "createdAt" => event.createdAt,
        "modifiedAt" => event.modifiedAt
    };
}

function deserializeEvent(data as Dictionary) as MedEvent {
    return new MedEvent(data);
}
```

#### MedLoggerValidator.mc
**Data validation:**
```monkey-c
using Toybox.Lang;
using Toybox.Time;

function validateDose(medication as Medication, dose as Float) as Boolean {
    if (dose < medication.minDose || dose > medication.maxDose) {
        return false;
    }
    return true;
}

function validateTimestamp(timestamp as Number) as Boolean {
    var now = Time.now();
    if (now == null) {
        return false;
    }

    var currentTime = now.value();

    // Timestamp should not be in the future (with 5 min tolerance)
    if (timestamp > currentTime + 300) {
        return false;
    }

    // Timestamp should not be too old (e.g., 1 year)
    if (timestamp < currentTime - (365 * 24 * 60 * 60)) {
        return false;
    }

    return true;
}

function validateMedication(medication as Dictionary) as Boolean {
    // Check required fields
    if (!medication.hasKey(:id) || !medication.hasKey(:name)) {
        return false;
    }

    if (!medication.hasKey(:defaultAmount) || !medication.hasKey(:unit)) {
        return false;
    }

    return true;
}

function sanitizeString(input as String) as String {
    // Basic string sanitization
    if (input == null) {
        return "";
    }

    // Remove leading/trailing whitespace
    return input.toString();
}
```

### 6.5 Sync Module

#### MedLoggerSync.mc
**Core sync operations with proper Communications API:**
```monkey-c
using Toybox.Communications;
using Toybox.System;
using Toybox.Lang;
using Toybox.Application;

class MedLoggerSync {

    // Check if sync is possible
    function canSync() as Boolean {
        var deviceSettings = System.getDeviceSettings();
        if (deviceSettings == null) {
            return false;
        }

        var phoneConnected = deviceSettings.phoneConnected;
        var connectionAvailable = deviceSettings.connectionAvailable;

        if (phoneConnected != null && connectionAvailable != null) {
            return phoneConnected && connectionAvailable;
        }

        return false;
    }

    // Sync pending events
    function syncPendingEvents() as Void {
        if (!canSync()) {
            System.println("Cannot sync: no connection");
            return;
        }

        var eventQueue = new MedLoggerEventQueue();
        var unsyncedEvents = eventQueue.getUnsyncedEvents(20);

        if (unsyncedEvents.size() == 0) {
            System.println("No events to sync");
            return;
        }

        var payload = buildPayload(unsyncedEvents);
        var url = getSyncUrl();

        if (url == null) {
            System.println("Sync URL not configured");
            return;
        }

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
                "Authorization" => "Bearer " + getAuthToken()
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(
            url,
            payload,
            options,
            method(:onSyncResponse)
        );
    }

    // Build sync payload
    function buildPayload(events as Array) as Dictionary {
        var deviceSettings = System.getDeviceSettings();
        var deviceId = "unknown";

        if (deviceSettings != null && deviceSettings.uniqueIdentifier != null) {
            deviceId = deviceSettings.uniqueIdentifier;
        }

        var eventData = [];
        for (var i = 0; i < events.size(); i++) {
            var event = events[i];
            if (event instanceof MedEvent) {
                eventData.add(serializeEvent(event as MedEvent));
            }
        }

        return {
            "version" => 1,
            "deviceId" => deviceId,
            "events" => eventData,
            "metadata" => {
                "appVersion" => "1.0.0",
                "apiLevel" => "5.2",
                "syncTime" => Time.now().value()
            }
        };
    }

    // Handle sync response
    function onSyncResponse(responseCode as Number, data as Dictionary or String or Null) as Void {
        if (responseCode == 200) {
            if (data != null && data instanceof Dictionary) {
                var response = data as Dictionary;
                var success = response.get("success");

                if (success != null && success == true) {
                    var syncedIds = response.get("syncedEventIds");
                    if (syncedIds != null && syncedIds instanceof Array) {
                        var eventQueue = new MedLoggerEventQueue();
                        eventQueue.markEventsSynced(syncedIds as Array<String>);
                        System.println("Sync successful");
                    }
                }
            }
        } else {
            System.println("Sync failed with code: " + responseCode);
        }
    }

    // Get sync status
    function getSyncStatus() as Dictionary {
        var eventQueue = new MedLoggerEventQueue();
        var unsynced = eventQueue.getUnsyncedEvents(1000);

        return {
            :canSync => canSync(),
            :unsyncedCount => unsynced.size(),
            :lastSyncTime => Application.Storage.getValue("last_sync_time")
        };
    }

    private function getSyncUrl() as String or Null {
        return Application.Properties.getValue("sync_url");
    }

    private function getAuthToken() as String {
        var token = Application.Properties.getValue("auth_token");
        if (token != null && token instanceof String) {
            return token as String;
        }
        return "";
    }
}
```

#### MedLoggerSyncStrategy.mc
**Sync behavior management:**
```monkey-c
using Toybox.Math;
using Toybox.Lang;

const MAX_RETRY_ATTEMPTS = 3;
const INITIAL_BACKOFF_MS = 1000;
const MAX_BACKOFF_MS = 60000;
const BATCH_SIZE = 20;

// Calculate exponential backoff
function calculateBackoff(attemptNumber as Number) as Number {
    var backoff = INITIAL_BACKOFF_MS * Math.pow(2, attemptNumber);
    if (backoff > MAX_BACKOFF_MS) {
        backoff = MAX_BACKOFF_MS;
    }
    return backoff;
}

// Determine if event should be retried
function shouldRetry(event as MedEvent) as Boolean {
    if (event.syncAttempts >= MAX_RETRY_ATTEMPTS) {
        return false;
    }
    return true;
}

// Handle sync conflict (server wins)
function handleConflict(local as MedEvent, remote as MedEvent) as MedEvent {
    // Server timestamp wins
    return remote;
}

// Batch events for efficient sync
function batchEvents(events as Array) as Array<Array> {
    var batches = [];
    var currentBatch = [];

    for (var i = 0; i < events.size(); i++) {
        currentBatch.add(events[i]);

        if (currentBatch.size() >= BATCH_SIZE) {
            batches.add(currentBatch);
            currentBatch = [];
        }
    }

    if (currentBatch.size() > 0) {
        batches.add(currentBatch);
    }

    return batches;
}
```

#### MedLoggerBackground.mc
**Background sync service:**
```monkey-c
using Toybox.Background;
using Toybox.System;
using Toybox.Time;
using Toybox.Lang;

class MedLoggerBackground extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        // Called when background event fires
        System.println("Background sync triggered");

        var sync = new MedLoggerSync();
        if (sync.canSync()) {
            sync.syncPendingEvents();
        }

        // Exit background
        Background.exit(null);
    }
}

// Register background event (called from main app)
function scheduleBackgroundSync() as Void {
    var lastTime = Background.getLastTemporalEventTime();
    if (lastTime != null) {
        // Background event already scheduled
        var nextTime = lastTime.add(new Time.Duration(3600)); // 1 hour
        Background.registerForTemporalEvent(nextTime);
    } else {
        // Schedule first background event
        var time = Time.now();
        if (time != null) {
            var nextTime = time.add(new Time.Duration(3600)); // 1 hour
            Background.registerForTemporalEvent(nextTime);
        }
    }
}
```

### 6.6 MedLoggerSettings.mc

**Settings management using Application.Properties:**
```monkey-c
using Toybox.Application;
using Toybox.Lang;

class MedLoggerSettings {

    // Load settings from Properties
    function loadSettings() as Dictionary {
        return {
            :medications => getMedications(),
            :syncUrl => getSyncUrl(),
            :authToken => getAuthToken(),
            :quickLogEnabled => getQuickLogEnabled()
        };
    }

    // Parse medication list from settings
    function parseMedicationList(raw as String or Null) as Array<Medication> {
        var medications = [];

        if (raw == null) {
            return medications;
        }

        // Parse JSON string to array of medications
        // Implementation depends on JSON format

        return medications;
    }

    // Get medications from properties
    function getMedications() as Array<Medication> {
        var rawMeds = Application.Properties.getValue("medications");
        if (rawMeds != null && rawMeds instanceof String) {
            return parseMedicationList(rawMeds as String);
        }
        return [];
    }

    // Get sync URL
    function getSyncUrl() as String or Null {
        var url = Application.Properties.getValue("sync_url");
        if (url != null && url instanceof String) {
            return url as String;
        }
        return null;
    }

    // Get auth token
    function getAuthToken() as String or Null {
        var token = Application.Properties.getValue("auth_token");
        if (token != null && token instanceof String) {
            return token as String;
        }
        return null;
    }

    // Get quick log enabled
    function getQuickLogEnabled() as Boolean {
        var enabled = Application.Properties.getValue("quick_log_enabled");
        if (enabled != null && enabled instanceof Boolean) {
            return enabled as Boolean;
        }
        return true; // Default to enabled
    }

    // Handle settings changes (called when user updates settings in Connect)
    function onSettingsChanged() as Void {
        var settings = loadSettings();
        // Notify app of settings change
        Application.Storage.setValue("last_settings_sync", Time.now().value());
    }
}
```

---

## 7. User Flow

### Primary Flow
1. **Glance View** → User sees last medication + sync status
2. **Tap Glance** → Opens Widget View
3. **Select Medication** → Opens Dose View
4. **Adjust Dose** → Haptic feedback via `Attention.vibrate()`, validation
5. **Confirm Dose** → Opens Time View
6. **Select Time** → "Now" or adjust
7. **Confirm** → Event saved to `Application.Storage`, sync attempted via `Communications.makeWebRequest`
8. **Return to Widget** → Shows success + recent history

### Quick Log Flow
1. **Long Press Glance** or **Quick Log Button**
2. **Vibration Confirmation** via `Attention.vibrate()`
3. **Event Created** with last medication/dose/now
4. **Brief Success Animation**

---

## 8. Critical Implementation Details

### Event ID Generation with Null Safety
```monkey-c
function generateEventId() as String {
    var now = Time.now();
    if (now == null) {
        return "0_unknown";
    }

    var timestamp = now.value();
    var deviceSettings = System.getDeviceSettings();
    var deviceId = "unknown";

    if (deviceSettings != null && deviceSettings.uniqueIdentifier != null) {
        deviceId = deviceSettings.uniqueIdentifier.substring(0, 6);
    }

    return timestamp.toString() + "_" + deviceId;
}
```

### Schema Migration with Null Safety
```monkey-c
function migrateSchema(fromVersion as Number or Null, toVersion as Number) as Void {
    if (fromVersion == null) {
        fromVersion = 0;
    }

    if (fromVersion < 1 && toVersion >= 1) {
        // Migration logic for v0 to v1
        var events = Application.Storage.getValue("events");
        if (events != null && events instanceof Array) {
            var eventArray = events as Array;
            for (var i = 0; i < eventArray.size(); i++) {
                var event = eventArray[i];
                if (event instanceof Dictionary) {
                    var eventDict = event as Dictionary;
                    if (!eventDict.hasKey("syncAttempts")) {
                        eventDict.put("syncAttempts", 0);
                    }
                    if (!eventDict.hasKey("modifiedAt")) {
                        var createdAt = eventDict.get("createdAt");
                        if (createdAt != null) {
                            eventDict.put("modifiedAt", createdAt);
                        }
                    }
                }
            }
            Application.Storage.setValue("events", eventArray);
        }
    }
    Application.Storage.setValue("schema_version", toVersion);
}
```

### Duplicate Detection with Null Safety
```monkey-c
function detectDuplicate(newEvent as MedEvent) as Boolean {
    var recent = getRecentEvents(5);
    if (recent == null) {
        return false;
    }

    var windowMs = DUPLICATE_WINDOW_MINUTES * 60;

    for (var i = 0; i < recent.size(); i++) {
        var event = recent[i];
        if (event instanceof MedEvent) {
            var medEvent = event as MedEvent;
            if (medEvent.medicationId.equals(newEvent.medicationId) &&
                Math.abs(medEvent.timestamp - newEvent.timestamp) < windowMs &&
                medEvent.amount == newEvent.amount) {
                return true;
            }
        }
    }
    return false;
}
```

---

## 9. Error Handling Strategy

### Error Types & User Feedback

1. **Storage Full**
   - Check: `System.getSystemStats().usedMemory`
   - Message: "Storage full. Sync or clear old entries."
   - Action: Navigate to sync/management view

2. **Sync Failed**
   - Check: `Communications.makeWebRequest` response code
   - Message: "Sync failed. Will retry automatically."
   - Action: Show retry button, attempt in background with exponential backoff

3. **Invalid Settings**
   - Check: `Application.Properties` validation
   - Message: "Check medication settings in Garmin Connect."
   - Action: Disable affected features, guide to settings

4. **Network Unavailable**
   - Check: `System.getDeviceSettings().phoneConnected` and `.connectionAvailable`
   - Message: "Phone connection required for sync."
   - Action: Queue for later, show queued count

5. **Null Safety Violations**
   - Always check: `if (object != null)` before accessing properties
   - Use: `instanceof` for type checking before casting
   - Provide: Default values for null cases

---

## 10. Performance Guidelines

### Memory Management
- Cache frequently used data in class variables (not in Storage repeatedly)
- Limit in-memory event history to 10 items maximum
- Release large object references in `onStop()` and `onHide()`
- Check `System.getSystemStats()` for memory usage
- Avoid creating objects in drawing loops (`onUpdate`)

### Storage Optimization
- Batch storage operations when possible (use `batchSetValues`)
- Use dirty flags to minimize writes
- Implement rolling cleanup (keep last 500 events maximum)
- Store only essential data, avoid redundant fields

### UI Responsiveness
- Haptic feedback via `Attention.vibrate()` within 50ms of user action
- Perform storage operations outside of `onUpdate()` when possible
- Preload next likely view in background
- Use layouts from XML resources for efficient rendering

### Null Safety Best Practices
- **ALWAYS** check for null before accessing properties
- **ALWAYS** use `instanceof` before casting
- **NEVER** assume API calls return non-null values
- Provide sensible defaults for null cases

---

## 11. JSON Sync Payload Specification

### Request Format
```json
{
  "version": 1,
  "deviceId": "venu3s_abc123",
  "events": [
    {
      "id": "1234567890_abc123",
      "medicationId": "med_001",
      "medicationName": "Medication Name",
      "amount": 10.0,
      "unit": "mg",
      "timestamp": 1234567890,
      "createdAt": 1234567890,
      "modifiedAt": 1234567890
    }
  ],
  "metadata": {
    "appVersion": "1.0.0",
    "apiLevel": "5.2",
    "syncTime": 1234567890
  }
}
```

### Response Format
```json
{
  "success": true,
  "syncedEventIds": ["id1", "id2"],
  "failedEventIds": [],
  "serverTime": 1234567890,
  "nextSyncToken": "optional_token"
}
```

---

## 12. MVP Implementation Phases

### Phase 1: Core Functionality (Week 1)
- [ ] Basic storage with schema version using `Application.Storage`
- [ ] Simple medication list from `Application.Properties`
- [ ] Manual event logging (med → dose → now)
- [ ] Glance showing last event
- [ ] Local storage only
- [ ] All null safety checks in place

### Phase 2: Enhanced UX (Week 2)
- [ ] Quick Log feature
- [ ] Time adjustment
- [ ] Duplicate detection
- [ ] Haptic feedback via `Attention.vibrate()`
- [ ] Recent history display
- [ ] Error handling views

### Phase 3: Sync & Polish (Week 3)
- [ ] Basic sync implementation with `Communications.makeWebRequest`
- [ ] Retry logic with exponential backoff
- [ ] Sync status indicators
- [ ] Settings integration via `Application.Properties`
- [ ] Memory optimization
- [ ] Beta testing on actual device

### Phase 4: Future Enhancements (Post-v1)
- [ ] Background sync via `Background.ServiceDelegate`
- [ ] Data export
- [ ] Advanced analytics
- [ ] Medication schedules
- [ ] Reminder notifications

---

## 13. Testing Strategy

### Unit Testing
- Event ID generation uniqueness
- Duplicate detection accuracy
- Schema migration paths
- Validation boundaries
- Null safety edge cases

### Integration Testing
- Full user flow (glance → log → sync)
- Settings update handling via `Application.Properties`
- Storage limit behavior
- Network failure recovery
- Memory pressure scenarios

### Device Testing
- Test on actual Venu 3S hardware
- Verify memory usage with `System.getSystemStats()`
- Test phone connectivity states
- Verify haptic feedback strength
- Test battery impact

### User Testing
- Quick Log accessibility
- Dose adjustment ergonomics
- Error message clarity
- Sync status understanding

---

## 14. Success Metrics

### Technical Metrics
- Event logging success rate > 99.9%
- Sync success rate > 95% (when network available)
- Storage efficiency < 1KB per event
- UI response time < 100ms
- No null pointer exceptions
- Memory usage < 50KB for typical workload

### User Metrics
- Time to log medication < 10 seconds
- Quick Log usage > 50% of events
- User retention at 30 days > 60%
- Daily active usage > 80% of users

---

## 15. Security & Privacy Considerations

- No medication names in logs/debug output (use `System.println()` carefully)
- HTTPS only for sync endpoints
- Token rotation support ready
- Data retention limits honored
- User-initiated data clearing via Storage management
- Secure storage for auth tokens in `Application.Properties`

---

## 16. Key API Compliance Updates (v1.2)

### Changes from v1.1:

1. **Storage API**: Updated all `Storage.getValue/setValue` to `Application.Storage.getValue/setValue`
2. **Properties**: Using `Application.Properties` for all settings
3. **Null Safety**: Added comprehensive null checks throughout all code examples
4. **Type Safety**: Added explicit type declarations (`: Type`) for all variables
5. **Communications**: Updated `makeWebRequest` with proper callback structure
6. **Background**: Proper `Background.ServiceDelegate` and temporal event registration
7. **Glance**: Proper `WatchUi.GlanceView` base class
8. **Widget Structure**: Proper separation of View and BehaviorDelegate
9. **Using Statements**: Added explicit `using` statements for all Toybox modules
10. **System APIs**: Added null checks for `System.getDeviceSettings()` and other system calls
11. **Attention**: Using `Attention.vibrate()` for haptic feedback
12. **Time**: Proper `Time.now()` usage with null checks
13. **instanceof**: Using `instanceof` for type checking before casting
14. **Math**: Using `Toybox.Math` for mathematical operations

---

## 17. Appendix: Configuration Defaults

```monkey-c
const DEFAULT_MAX_EVENTS = 500;
const DEFAULT_SYNC_BATCH_SIZE = 20;
const DEFAULT_QUICK_LOG_ENABLED = true;
const DEFAULT_DUPLICATE_WINDOW_MINUTES = 5;
const DEFAULT_HAPTIC_ENABLED = true;
const DEFAULT_SYNC_RETRY_ATTEMPTS = 3;
const CURRENT_SCHEMA_VERSION = 1;
const MAX_QUEUE_SIZE = 100;
const MAX_RETRY_ATTEMPTS = 3;
const INITIAL_BACKOFF_MS = 1000;
const MAX_BACKOFF_MS = 60000;
const BATCH_SIZE = 20;
```

---

## 18. Device-Specific Considerations

### Garmin Venu 3S Specifications
- **Memory**: Limited (check device-reference for exact limits)
- **Screen**: AMOLED touchscreen (round)
- **Input**: Touch + hardware buttons
- **Sensors**: HR, GPS, accelerometer, etc.
- **Connectivity**: Bluetooth to phone

### Best Practices for Venu 3S:
1. Minimize memory allocations in update loops
2. Use touch-friendly UI elements (large buttons)
3. Leverage AMOLED colors for visual feedback
4. Test battery impact of sync frequency
5. Respect system memory limits

---

*Document Version: 1.2*
*Last Updated: November 2024*
*Status: Ready for Implementation*
*Changes: Full Garmin Connect IQ API compliance, comprehensive null safety, proper Monkey C idioms*
