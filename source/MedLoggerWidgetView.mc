using Toybox.WatchUi;
using Toybox.Graphics;
using Toybox.Application;
using Toybox.Lang;

// Main widget view showing medication list and recent history
class MedLoggerWidgetView extends WatchUi.View {
    private var _medications as Array or Null;
    private var _selectedIndex as Number;

    function initialize() {
        View.initialize();
        _selectedIndex = 0;
        _medications = null;
    }

    function onShow() as Void {
        // Load medications from properties
        _medications = loadMedications();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // Draw title
        dc.drawText(
            dc.getWidth() / 2,
            10,
            Graphics.FONT_SMALL,
            "Select Medication",
            Graphics.TEXT_JUSTIFY_CENTER
        );

        // Draw medication list
        if (_medications != null && _medications.size() > 0) {
            drawMedicationList(dc, _medications);
        } else {
            dc.drawText(
                dc.getWidth() / 2,
                dc.getHeight() / 2,
                Graphics.FONT_SMALL,
                "No medications\nconfigured",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
            );
        }

        // Draw recent history at bottom
        drawRecentHistory(dc);
    }

    function onHide() as Void {
    }

    private function drawMedicationList(dc as Graphics.Dc, medications as Array) as Void {
        var yPos = 40;
        var listHeight = 120;
        var itemHeight = 25;

        for (var i = 0; i < medications.size() && i < 5; i++) {
            var med = medications[i];
            if (med instanceof Medication) {
                var medication = med as Medication;
                var isSelected = (i == _selectedIndex);

                if (isSelected) {
                    dc.setColor(Graphics.COLOR_DK_BLUE, Graphics.COLOR_DK_BLUE);
                    dc.fillRectangle(0, yPos - 2, dc.getWidth(), itemHeight);
                    dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                }

                var text = medication.name + " (" + medication.defaultAmount.format("%.1f") + " " + medication.unit + ")";
                dc.drawText(
                    dc.getWidth() / 2,
                    yPos,
                    Graphics.FONT_TINY,
                    text,
                    Graphics.TEXT_JUSTIFY_CENTER
                );

                yPos += itemHeight;
            }
        }
    }

    private function drawRecentHistory(dc as Graphics.Dc) as Void {
        var eventQueue = new MedLoggerEventQueue();
        var recentEvents = eventQueue.getRecentEvents(3);

        if (recentEvents == null || recentEvents.size() == 0) {
            return;
        }

        var yPos = dc.getHeight() - 60;

        dc.drawText(
            5,
            yPos,
            Graphics.FONT_XTINY,
            "Recent:",
            Graphics.TEXT_JUSTIFY_LEFT
        );

        yPos += 15;

        for (var i = 0; i < recentEvents.size() && i < 2; i++) {
            var event = recentEvents[recentEvents.size() - 1 - i];
            if (event instanceof MedEvent) {
                var medEvent = event as MedEvent;
                var text = medEvent.medicationName.substring(0, 10) + " " +
                          medEvent.amount.format("%.1f") + medEvent.unit;
                dc.drawText(
                    5,
                    yPos,
                    Graphics.FONT_XTINY,
                    text,
                    Graphics.TEXT_JUSTIFY_LEFT
                );
                yPos += 12;
            }
        }
    }

    function getSelectedMedication() as Medication or Null {
        if (_medications != null && _medications.size() > 0) {
            if (_selectedIndex >= 0 && _selectedIndex < _medications.size()) {
                return _medications[_selectedIndex] as Medication;
            }
        }
        return null;
    }

    function selectNext() as Void {
        if (_medications != null && _medications.size() > 0) {
            _selectedIndex = (_selectedIndex + 1) % _medications.size();
            WatchUi.requestUpdate();
        }
    }

    function selectPrevious() as Void {
        if (_medications != null && _medications.size() > 0) {
            _selectedIndex = _selectedIndex - 1;
            if (_selectedIndex < 0) {
                _selectedIndex = _medications.size() - 1;
            }
            WatchUi.requestUpdate();
        }
    }

    private function loadMedications() as Array {
        var meds = [];

        // Load from Application Properties
        var medsConfig = Application.Properties.getValue("medications");

        // If no medications configured, provide defaults for testing
        if (medsConfig == null) {
            // Default test medications
            meds.add(new Medication({
                :id => "med_001",
                :name => "Aspirin",
                :defaultAmount => 100.0,
                :unit => "mg",
                :quickLogEnabled => true,
                :minDose => 50.0,
                :maxDose => 500.0
            }));
            meds.add(new Medication({
                :id => "med_002",
                :name => "Vitamin D",
                :defaultAmount => 1000.0,
                :unit => "IU",
                :quickLogEnabled => true,
                :minDose => 400.0,
                :maxDose => 5000.0
            }));
        }

        return meds;
    }
}

// Delegate for widget view
class MedLoggerWidgetDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MedLoggerWidgetView;

    function initialize(view as MedLoggerWidgetView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        // Select button pressed - move to dose view
        var medication = _view.getSelectedMedication();
        if (medication != null) {
            var doseView = new MedLoggerDoseView(medication as Medication);
            var doseDelegate = new MedLoggerDoseDelegate(doseView);
            WatchUi.pushView(doseView, doseDelegate, WatchUi.SLIDE_LEFT);
            return true;
        }
        return false;
    }

    function onNextPage() as Boolean {
        _view.selectNext();
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.selectPrevious();
        return true;
    }

    function onBack() as Boolean {
        // Allow default back behavior
        return false;
    }
}
