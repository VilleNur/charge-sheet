import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as K
import org.kde.plasma.components as C
// The icon and heading of a part of the pop-up.
RowLayout {
    property alias icon: symbol.source
    property alias text: words.text
    spacing: K.Units.largeSpacing
    K.Icon {
        id: symbol
        isMask: true
        color: K.Theme.textColor
        Layout.preferredWidth: K.Units.iconSizes.smallMedium
        Layout.preferredHeight: Layout.preferredWidth
    }
    C.Label { id: words; font.weight: Font.DemiBold }
}
