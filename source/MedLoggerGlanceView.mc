using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.System;
using Toybox.Application;
using Toybox.Time;
using Toybox.Lang;

// Glance view showing last medication logged
class MedLoggerGlanceView extends WatchUi.GlanceView {

    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        // Get last event with null safety
        var eventQueue = new MedLoggerEventQueue();
        var lastEvent = eventQueue.getLastEvent();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        if (lastEvent != null && lastEvent instanceof MedEvent) {
            var event = lastEvent as MedEvent;

            // Display medication name
            if (event.medicationName != null) {
                dc.drawText(
                    dc.getWidth() / 2,
                    5,
                    Graphics.FONT_SMALL,
                    event.medicationName,
                    Graphics.TEXT_JUSTIFY_CENTER
                );
            }

            // Display dose
            var doseText = event.amount.format("%.1f") + " " + event.unit;
            dc.drawText(
                dc.getWidth() / 2,
                25,
                Graphics.FONT_TINY,
                doseText,
                Graphics.TEXT_JUSTIFY_CENTER
            );

            // Display time since
            var timeSince = getTimeSince(event.timestamp);
            dc.drawText(
                dc.getWidth() / 2,
                40,
                Graphics.FONT_XTINY,
                timeSince,
                Graphics.TEXT_JUSTIFY_CENTER
            );

            // Display sync status (Phase 3 feature, showing for completeness)
            var syncStatus = event.synced ? "✓" : "○";
            dc.drawText(
                dc.getWidth() - 10,
                5,
                Graphics.FONT_TINY,
                syncStatus,
                Graphics.TEXT_JUSTIFY_RIGHT
            );
        } else {
            // No medications logged yet
            dc.drawText(
                dc.getWidth() / 2,
                dc.getHeight() / 2,
                Graphics.FONT_SMALL,
                "No meds logged",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }
    }

    // Calculate time since event
    private function getTimeSince(eventTimestamp as Number) as String {
        var now = Time.now();
        if (now == null) {
            return "unknown";
        }

        var currentTime = now.value();
        var diff = currentTime - eventTimestamp;

        if (diff < 60) {
            return "Just now";
        } else if (diff < 3600) {
            var minutes = diff / 60;
            return minutes.toString() + "m ago";
        } else if (diff < 86400) {
            var hours = diff / 3600;
            return hours.toString() + "h ago";
        } else {
            var days = diff / 86400;
            return days.toString() + "d ago";
        }
    }
}
