using Toybox.Lang;
using Toybox.Time;
using Toybox.System;

// Data model for a medication
class Medication {
    var id as String;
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

    function toDictionary() as Dictionary {
        return {
            :id => id,
            :name => name,
            :defaultAmount => defaultAmount,
            :unit => unit,
            :quickLogEnabled => quickLogEnabled,
            :minDose => minDose,
            :maxDose => maxDose
        };
    }
}

// Data model for a medication event
class MedEvent {
    var id as String;
    var medicationId as String;
    var medicationName as String;
    var amount as Float;
    var unit as String;
    var timestamp as Number;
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

    function toDictionary() as Dictionary {
        return {
            :id => id,
            :medicationId => medicationId,
            :medicationName => medicationName,
            :amount => amount,
            :unit => unit,
            :timestamp => timestamp,
            :synced => synced,
            :syncAttempts => syncAttempts,
            :createdAt => createdAt,
            :modifiedAt => modifiedAt
        };
    }
}

// Factory function to create a medication from dictionary
function createMedication(data as Dictionary) as Medication {
    return new Medication(data);
}

// Factory function to create a medication event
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

// Generate a unique event ID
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

// Serialize event to dictionary for storage
function serializeEvent(event as MedEvent) as Dictionary {
    return event.toDictionary();
}

// Deserialize event from dictionary
function deserializeEvent(data as Dictionary) as MedEvent {
    return new MedEvent(data);
}
