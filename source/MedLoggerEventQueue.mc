using Toybox.Application;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;

const MAX_QUEUE_SIZE = 100;
const DUPLICATE_WINDOW_MINUTES = 5;

// Event queue management class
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

        // Add new event (as dictionary for storage)
        eventArray.add(event.toDictionary());
        Application.Storage.setValue("events", eventArray);

        // Update last event
        Application.Storage.setValue("last_event", event.toDictionary());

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
            var eventDict = eventArray[i];
            if (eventDict instanceof Dictionary) {
                result.add(new MedEvent(eventDict as Dictionary));
            }
        }

        return result;
    }

    // Get last event
    function getLastEvent() as MedEvent or Null {
        var lastEventDict = Application.Storage.getValue("last_event");
        if (lastEventDict != null && lastEventDict instanceof Dictionary) {
            return new MedEvent(lastEventDict as Dictionary);
        }
        return null;
    }

    // Get unsynced events
    function getUnsyncedEvents(limit as Number) as Array {
        var events = Application.Storage.getValue("events");
        var result = [];

        if (events != null && events instanceof Array) {
            var eventArray = events as Array;
            for (var i = 0; i < eventArray.size() && result.size() < limit; i++) {
                var eventDict = eventArray[i];
                if (eventDict instanceof Dictionary) {
                    var event = new MedEvent(eventDict as Dictionary);
                    if (!event.synced) {
                        result.add(event);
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
            var eventDict = eventArray[i];
            if (eventDict instanceof Dictionary) {
                var event = new MedEvent(eventDict as Dictionary);
                for (var j = 0; j < ids.size(); j++) {
                    if (event.id.equals(ids[j])) {
                        event.synced = true;
                        eventArray[i] = event.toDictionary();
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
