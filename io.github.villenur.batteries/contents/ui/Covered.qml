import QtQuick
import org.kde.taskmanager as TaskManager
// Whether a full-screen window covers the pop-up. A pop-up that is kept open is under such a window, but a drawer would be
// over it. Loaded separately, because the module isn't a public one.
Item {
    id: covered
    property var popup: null
    readonly property bool yes: {
        if (!popup || popup.active) return false
        const here = w => w.area.x <= popup.x+popup.width/2 && popup.x+popup.width/2 < w.area.x+w.area.width && w.area.y <= popup.y+popup.height/2 && popup.y+popup.height/2 < w.area.y+w.area.height
        const all = []
        windows.revision
        for (let i = 0; i < windows.count; i++) { const w = windows.objectAt(i); if (w) all.push(w) }
        // It stays on top until another window on the same screen is used, not one on another screen or none at all.
        const used = all.find(w => w.used)
        return all.some(w => w.full && !w.small && here(w) && (w.used || !used || !here(used)))
    }
    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }
    Instantiator {
        id: windows
        property int revision: 0
        model: TaskManager.TasksModel {
            virtualDesktop: desktops.currentDesktop
            activity: activities.currentActivity
            filterByVirtualDesktop: true
            filterByActivity: true
            groupMode: TaskManager.TasksModel.GroupDisabled
        }
        delegate: QtObject {
            required property var model
            readonly property bool full: model.IsFullScreen === true
            readonly property bool used: model.IsActive === true
            readonly property bool small: model.IsMinimized === true
            readonly property rect area: model.ScreenGeometry ?? Qt.rect(0,0,0,0)
        }
        onObjectAdded: revision++
        onObjectRemoved: revision++
    }
}
