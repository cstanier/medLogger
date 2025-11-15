using Toybox.Application;
using Toybox.Lang;
using Toybox.System;

const CURRENT_SCHEMA_VERSION = 1;

// Storage management class for persistent data
class MedLoggerStorage {

    // Initialize storage with version check
    function initStorage() as Void {
        var currentVersion = Application.Storage.getValue("schema_version");
        if (currentVersion == null) {
            Application.Storage.setValue("schema_version", CURRENT_SCHEMA_VERSION);

            // Initialize default storage structures
            Application.Storage.setValue("events", []);
            Application.Storage.setValue("last_event", null);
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

    // Delete value
    function deleteValue(key as String) as Void {
        Application.Storage.deleteValue(key);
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

    // Get storage usage (approximation)
    function getStorageUsage() as Float {
        var stats = System.getSystemStats();
        if (stats != null && stats.usedMemory != null && stats.totalMemory != null) {
            return (stats.usedMemory.toFloat() / stats.totalMemory.toFloat()) * 100;
        }
        return 0.0;
    }

    // Clear all storage (for testing or reset)
    function clearAll() as Void {
        Application.Storage.clearValues();
        initStorage();
    }
}
