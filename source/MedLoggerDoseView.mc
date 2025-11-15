using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Time;
using Toybox.Application;
using Toybox.Lang;

// Dose selection view
class MedLoggerDoseView extends WatchUi.View {
    private var _medication as Medication;
    private var _currentDose as Float;
    private var _increment as Float;

    function initialize(medication as Medication) {
        View.initialize();
        _medication = medication;
        _currentDose = medication.defaultAmount;

        // Calculate increment based on unit
        if (medication.unit.equals("mg")) {
            _increment = 50.0;
        } else if (medication.unit.equals("IU")) {
            _increment = 100.0;
        } else {
            _increment = 1.0;
        }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // Draw medication name
        dc.drawText(
            dc.getWidth() / 2,
            10,
            Graphics.FONT_SMALL,
            _medication.name,
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Draw current dose (large and prominent)
        var doseText = _currentDose.format("%.1f");
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() / 2 - 30,
            Graphics.FONT_NUMBER_HOT,
            doseText,
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Draw unit
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() / 2 + 10,
            Graphics.FONT_MEDIUM,
            _medication.unit,
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Draw min/max range
        var rangeText = "(" + _medication.minDose.format("%.0f") + "-" +
                       _medication.maxDose.format("%.0f") + ")";
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() / 2 + 40,
            Graphics.FONT_XTINY,
            rangeText,
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Draw instructions
        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() - 40,
            Graphics.FONT_XTINY,
            "Up/Down: Adjust",
            Graphics.TEXT_JUSTIFY_CENTER
        );

        dc.drawText(
            dc.getWidth() / 2,
            dc.getHeight() - 25,
            Graphics.FONT_XTINY,
            "Select: Confirm",
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Validation indicator
        if (!isValidDose()) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(
                dc.getWidth() / 2,
                dc.getHeight() / 2 + 55,
                Graphics.FONT_TINY,
                "Out of range!",
                Graphics.TEXT_JUSTIFY_CENTER
            );
        }
    }

    function increaseDose() as Void {
        _currentDose += _increment;
        if (_currentDose > _medication.maxDose) {
            _currentDose = _medication.maxDose;
        }
        WatchUi.requestUpdate();
    }

    function decreaseDose() as Void {
        _currentDose -= _increment;
        if (_currentDose < _medication.minDose) {
            _currentDose = _medication.minDose;
        }
        WatchUi.requestUpdate();
    }

    function getCurrentDose() as Float {
        return _currentDose;
    }

    function getMedication() as Medication {
        return _medication;
    }

    function isValidDose() as Boolean {
        return _currentDose >= _medication.minDose && _currentDose <= _medication.maxDose;
    }

    function confirmDose() as Void {
        if (!isValidDose()) {
            return;
        }

        // Create event with current time ("now")
        var now = Time.now();
        if (now == null) {
            return;
        }

        var timestamp = now.value();
        var event = createMedEvent(_medication, _currentDose, timestamp);

        // Save to event queue
        var eventQueue = new MedLoggerEventQueue();
        eventQueue.addEvent(event);

        // Return to main view
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

// Delegate for dose view
class MedLoggerDoseDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MedLoggerDoseView;

    function initialize(view as MedLoggerDoseView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        // Confirm dose and log medication
        _view.confirmDose();
        return true;
    }

    function onNextPage() as Boolean {
        // Increase dose
        _view.increaseDose();
        return true;
    }

    function onPreviousPage() as Boolean {
        // Decrease dose
        _view.decreaseDose();
        return true;
    }

    function onBack() as Boolean {
        // Allow back to medication selection
        return false;
    }
}
