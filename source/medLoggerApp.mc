import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class medLoggerApp extends Application.AppBase {
    private var _storage as MedLoggerStorage;

    function initialize() {
        AppBase.initialize();
        _storage = new MedLoggerStorage();
    }

    // onStart() is called on application start up
    function onStart(state as Dictionary?) as Void {
        // Initialize storage and check schema version
        _storage.initStorage();

        var version = _storage.getValue("schema_version");
        if (version == null || version < CURRENT_SCHEMA_VERSION) {
            _storage.migrateSchema(version, CURRENT_SCHEMA_VERSION);
        }
    }

    // onStop() is called when your application is exiting
    function onStop(state as Dictionary?) as Void {
        // Cleanup: nothing specific needed for Phase 1
    }

    // Return the initial view of your application here
    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new MedLoggerWidgetView();
        var delegate = new MedLoggerWidgetDelegate(view);
        return [ view, delegate ];
    }

    // Return the glance view
    function getGlanceView() as Array<WatchUi.GlanceView> or Null {
        return [ new MedLoggerGlanceView() ] as Array<WatchUi.GlanceView>;
    }

    // Get storage instance
    function getStorage() as MedLoggerStorage {
        return _storage;
    }
}

function getApp() as medLoggerApp {
    return Application.getApp() as medLoggerApp;
}