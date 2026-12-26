pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Ui
import "../ui" as Ui

// Injected by the window when the page is loaded: the state every
// row reads, and the calls every control makes.
Ui.SectionBody {
  id: page
  property var app: null

  readonly property var layout: (app.barState.layout !== undefined ? app.barState.layout : ({}))

  function widgets(section) {
    var list = layout[section]
    return list !== undefined && list !== null ? list : []
  }

  // Widths, in step with the ids above: a spacer is nothing but its width, so
  // its row cannot describe itself without this. Null everywhere else.
  readonly property var layoutSizes: (app.barState.sizes !== undefined ? app.barState.sizes : ({}))
  function sizeAt(section, index) {
    var list = layoutSizes[section]
    var size = list !== undefined && list !== null ? list[index] : null
    return size === undefined || size === null ? -1 : Number(size)
  }

  // Blank space is the one bar widget you add rather than own — its manifest
  // allows more than one — so it is added to a section here and removed from
  // it, and never sits in the Disabled group waiting to come back.
  readonly property string spacerId: "omarchy.spacer"

  // One width for every row's controls, so the names after them line up down
  // the whole page. Wide enough in English for the longest set — two arrows,
  // Move and Disable — and as much wider as the longest set turns out to be in
  // a language with longer words for them, or the buttons run over the name.
  property real widestControls: 0
  readonly property real controlsWidth: Math.max(Style.space(200), widestControls)

  // The bar's sections in the order Omarchy draws them (4.5+). centerBegin and
  // centerEnd hang off either edge of the centred group; tray lives inside the
  // tray widget's drawer.
  readonly property var sections: [
    { key: "left", title: Ui.Strings.t("bar.left") },
    { key: "centerBegin", title: Ui.Strings.t("bar.centerBegin") },
    { key: "center", title: Ui.Strings.t("bar.center") },
    { key: "centerEnd", title: Ui.Strings.t("bar.centerEnd") },
    { key: "right", title: Ui.Strings.t("bar.right") },
    { key: "tray", title: Ui.Strings.t("bar.tray") }
  ]
  readonly property var sectionKeys: sections.map(function(s) { return s.key })
  function sectionTitle(key) {
    for (let i = 0; i < sections.length; i++)
      if (sections[i].key === key) return sections[i].title
    return key
  }

  // The bar stores ids; the plugin list is where the names are.
  function pluginFor(id) {
    var key = String(id)
    var list = app.plugins
    for (let i = 0; i < list.length; i++)
      if (String(list[i].id) === key) return list[i]
    return null
  }

  function widgetName(id) {
    var p = pluginFor(id)
    return p !== null ? String(p.name) : String(id)
  }

  // The tray section is drawn inside the tray itself, so neither the built-in
  // tray nor a clone standing in for it can move into its own drawer.
  function isTray(id) {
    var key = String(id)
    if (key === "omarchy.tray") return true
    var p = pluginFor(key)
    return p !== null && String(p.clonedFrom || "") === "omarchy.tray"
  }

  function isMulti(id) {
    var key = String(id)
    if (key === page.spacerId) return true
    var p = pluginFor(key)
    return p !== null && p.allowMultiple === true
  }

  function hasSettings(id) {
    var key = String(id)
    if (key === page.spacerId) return false
    var p = pluginFor(key)
    return p !== null && p.hasSettings === true
  }

  // ------------------------------------------------ per-widget drill-in
  property string openSection: ""
  property int openIndex: -1
  property string openWidgetId: ""
  property real savedScrollY: 0
  readonly property bool editingWidget: openSection !== "" && openIndex >= 0
  readonly property var openedWidget: app.barWidget !== undefined && app.barWidget !== null
    ? app.barWidget : ({})
  readonly property var openedSchema: openedWidget.schema !== undefined ? openedWidget.schema : []
  readonly property var openedValues: openedWidget.values !== undefined ? openedWidget.values : ({})
  readonly property var openedPresent: openedWidget.present !== undefined ? openedWidget.present : []

  headerTitle: editingWidget
    ? (openedWidget.name !== undefined && String(openedWidget.name) !== ""
        ? String(openedWidget.name) : page.widgetName(openWidgetId))
    : ""
  headerBack: editingWidget
  onHeaderBackTriggered: {
    openSection = ""
    openIndex = -1
    openWidgetId = ""
    app.clearBarWidget()
    app.restoreBodyScroll(savedScrollY)
  }

  function openWidget(section, index, id) {
    // Capture before flipping editingWidget: hiding the main list shrinks
    // contentHeight and Flickable immediately clamps contentY to 0.
    savedScrollY = app.saveBodyScroll()
    openSection = String(section)
    openIndex = index
    openWidgetId = String(id)
    app.loadBarWidget(section, index)
    app.scrollBodyTo(0)
  }

  function fieldIsSet(key) {
    var list = page.openedPresent
    for (let i = 0; i < list.length; i++)
      if (String(list[i]) === String(key)) return true
    return false
  }

  function fieldRaw(field) {
    if (!field || !field.key) return null
    var vals = page.openedValues
    if (vals && vals[field.key] !== undefined && vals[field.key] !== null)
      return vals[field.key]
    return field.defaultValue !== undefined ? field.defaultValue : null
  }

  function fieldBool(field) { return page.fieldRaw(field) === true }

  function fieldInt(field) {
    var v = page.fieldRaw(field)
    if (v === null || v === undefined || v === "") return field && field.min !== null ? Number(field.min) : 0
    var n = parseInt(v, 10)
    return isNaN(n) ? 0 : n
  }

  function fieldNumber(field) {
    var v = page.fieldRaw(field)
    if (v === null || v === undefined || v === "") return field && field.min !== null ? Number(field.min) : 0
    var n = Number(v)
    return isNaN(n) ? 0 : n
  }

  function fieldString(field) {
    var v = page.fieldRaw(field)
    return v === null || v === undefined ? "" : String(v)
  }

  function fieldArray(field) {
    var v = page.fieldRaw(field)
    return Array.isArray(v) ? v : []
  }

  function fieldHasOption(field, value) {
    var arr = page.fieldArray(field)
    for (let i = 0; i < arr.length; i++)
      if (String(arr[i]) === String(value)) return true
    return false
  }

  function useChoiceRow(field) {
    if (!field || field.type !== "enum") return false
    var opts = field.options || []
    if (opts.length === 0 || opts.length > 3) return false
    for (let i = 0; i < opts.length; i++)
      if (String(opts[i].label || "").length > 14) return false
    return true
  }

  function setField(key, type, value) {
    if (!page.editingWidget) return
    page.app.run(["bar", "set-at", page.openSection, String(page.openIndex),
                  page.openWidgetId, String(key), String(type), String(value)])
  }

  function unsetField(key) {
    if (!page.editingWidget) return
    page.app.run(["bar", "unset-at", page.openSection, String(page.openIndex),
                  page.openWidgetId, String(key)])
  }

  function toggleMultiselect(field, value) {
    var current = page.fieldArray(field)
    var next = []
    var had = false
    for (let i = 0; i < current.length; i++) {
      if (String(current[i]) === String(value)) had = true
      else next.push(String(current[i]))
    }
    if (!had) next.push(String(value))
    page.setField(field.key, "multiselect", JSON.stringify(next))
  }

  readonly property var barOptions: {
    var all = app.plugins !== undefined ? app.plugins : []
    var out = []
    for (let i = 0; i < all.length; i++) {
      if ((all[i].kinds || []).indexOf("bar") === -1) continue
      let id = String(all[i].id)
      out.push({
        value: id,
        label: id === "omarchy.bar" ? Ui.Strings.t("bar.builtInBar") : String(all[i].name)
      })
    }
    out.sort(function(a, b) {
      if (a.value === "omarchy.bar") return -1
      if (b.value === "omarchy.bar") return 1
      return a.label.localeCompare(b.label)
    })
    return out
  }

  readonly property bool vertical: {
    var pos = page.app.barState.position !== undefined ? String(page.app.barState.position) : "top"
    return pos === "left" || pos === "right"
  }

  readonly property var clockState: page.app.barState.clock !== undefined ? page.app.barState.clock : ({})
  readonly property var powerState: page.app.barState.power !== undefined ? page.app.barState.power : ({})
  readonly property bool hasClock: page.inBar("omarchy.clock")
  readonly property bool hasPower: page.inBar("omarchy.power")

  readonly property string clockFormatValue: page.vertical
    ? (page.clockState.verticalFormat !== undefined ? String(page.clockState.verticalFormat) : "HH\n\u2014\nmm")
    : (page.clockState.format !== undefined ? String(page.clockState.format) : "dddd HH:mm")

  // Matches Omarchy's Appearance → Menu Bar → Bar Indicators → Clock presets,
  // keeping any hand-written format in shell.json selectable as well.
  readonly property var clockFormatOptions: {
    var sample = new Date(2026, 4, 3, 14, 30, 5)
    var presets = page.vertical ? [
      { value: "HH\n\u2014\nmm", label: "14 \u2014 30" },
      { value: "h\n\u2014\nmm\nAP", label: "2 \u2014 30 PM" },
      { value: "dd\nMMM\n'W'ww\n''yy", label: "03 May W18 '26" },
      { value: "HH\nmm", label: "14 30" }
    ] : [
      { value: "dddd HH:mm", label: page.app.formatDate(sample, "dddd HH:mm") },
      { value: "dddd h:mm AP", label: page.app.formatDate(sample, "dddd h:mm AP") },
      { value: "dddd HH:mm:ss", label: page.app.formatDate(sample, "dddd HH:mm:ss") },
      { value: "dddd h:mm:ss AP", label: page.app.formatDate(sample, "dddd h:mm:ss AP") },
      { value: "HH:mm", label: "14:30" },
      { value: "h:mm AP", label: "2:30 PM" },
      { value: "ddd d MMM HH:mm", label: page.app.formatDate(sample, "ddd d MMM HH:mm") },
      { value: "ddd d MMM h:mm AP", label: page.app.formatDate(sample, "ddd d MMM h:mm AP") },
      { value: "d MMMM 'W'ww yyyy", label: "3 May W18 2026" },
      { value: "yyyy-MM-dd HH:mm", label: "2026-05-03 14:30" }
    ]
    var cur = page.clockFormatValue
    if (cur !== "") {
      let found = false
      for (let i = 0; i < presets.length; i++)
        if (presets[i].value === cur) { found = true; break }
      if (!found) presets.push({ value: cur, label: cur.replace(/\n/g, " ") })
    }
    return presets
  }

  Ui.SettingGroup {
    title: Ui.Strings.t("bar.placement")
    visible: !searchEmpty && !page.editingWidget

    Ui.SwitchRow {
      label: Ui.Strings.t("bar.showBar")
      description: Ui.Strings.t("bar.showBarDescription")
      checked: page.app.barState.visible !== false
      onRequested: function(next) { page.app.set("bar-visible", next ? "true" : "false") }
      changed: page.app.isChanged("bar-visible")
      onResetRequested: page.app.resetSetting("bar-visible")
    }

    Ui.PickerRow {
      visible: !searchHidden && page.barOptions.length > 1
      label: Ui.Strings.t("bar.activeBar")
      value: page.app.barState.id !== undefined ? String(page.app.barState.id) : "omarchy.bar"
      options: page.barOptions
      onPicked: function(next) { page.app.set("bar-id", next) }
      changed: page.app.isChanged("bar-id")
      onResetRequested: page.app.resetSetting("bar-id")
    }

    Ui.PickerRow {
      label: Ui.Strings.t("bar.position")
      value: page.app.barState.position !== undefined ? String(page.app.barState.position) : "top"
      options: [
        { value: "top", label: Ui.Strings.t("bar.positionTop") },
        { value: "bottom", label: Ui.Strings.t("bar.positionBottom") },
        { value: "left", label: Ui.Strings.t("bar.positionLeft") },
        { value: "right", label: Ui.Strings.t("bar.positionRight") }
      ]
      onPicked: function(next) { page.app.set("bar-position", next) }
      changed: page.app.isChanged("bar-position")
      onResetRequested: page.app.resetSetting("bar-position")
    }

    Ui.PickerRow {
      label: Ui.Strings.t("bar.background")
      description: Ui.Strings.t("bar.backgroundDescription")
      value: page.app.barState.background !== undefined ? String(page.app.barState.background) : "none"
      // Named as Omarchy's own menu names them; none is what it stores for clear.
      options: [
        { value: "opaque", label: Ui.Strings.t("bar.opaque") },
        { value: "glassy", label: Ui.Strings.t("bar.glassy") },
        { value: "none", label: Ui.Strings.t("bar.clear") }
      ]
      onPicked: function(next) { page.app.set("bar-background", next) }
      changed: page.app.isChanged("bar-background")
      onResetRequested: page.app.resetSetting("bar-background")
    }

    Ui.PickerRow {
      visible: !searchHidden && page.hasClock
      label: Ui.Strings.t("bar.clockFormat")
      value: page.clockFormatValue
      options: page.clockFormatOptions
      onPicked: function(next) {
        page.app.set(page.vertical ? "bar-clock-vertical-format" : "bar-clock-format", next)
      }
      changed: page.app.isChanged(page.vertical ? "bar-clock-vertical-format" : "bar-clock-format")
      onResetRequested: page.app.resetSetting(page.vertical ? "bar-clock-vertical-format" : "bar-clock-format")
    }

    Ui.SwitchRow {
      visible: !searchHidden && page.app.barState.laptop === true && page.hasPower
      label: Ui.Strings.t("bar.batteryPercentage")
      description: Ui.Strings.t("bar.batteryPercentageDescription")
      checked: page.powerState.showPercentage === true
      onRequested: function(next) { page.app.set("bar-battery-percentage", next ? "true" : "false") }
      changed: page.app.isChanged("bar-battery-percentage")
      onResetRequested: page.app.resetSetting("bar-battery-percentage")
    }
  }

  // Every bar widget appears once on this page: under the section it sits in,
  // or — if it is disabled — in the group at the foot. A list of switches
  // beside the three section lists would have named each widget twice and left
  // the reader to work out which of the two lists to believe.
  readonly property var barWidgets: {
    var all = app.plugins !== undefined ? app.plugins : []
    var out = []
    for (let i = 0; i < all.length; i++)
      if ((all[i].kinds || []).indexOf("bar-widget") !== -1) out.push(all[i])
    return out
  }

  function instanceCount(id) {
    var n = 0
    var keys = sectionKeys
    for (let s = 0; s < keys.length; s++) {
      let list = widgets(keys[s])
      for (let i = 0; i < list.length; i++)
        if (String(list[i]) === String(id)) n++
    }
    return n
  }

  function inBar(id) { return instanceCount(id) > 0 }

  // Multi-instance widgets that can be added again: spacer always, plus any
  // other allowMultiple widget already in the bar (when absent, it lives under
  // Disabled with an Enable button).
  readonly property var addableWidgets: {
    var out = [{
      id: page.spacerId,
      name: "",
      description: Ui.Strings.t("bar.addSpacerDescription")
    }]
    for (let i = 0; i < barWidgets.length; i++) {
      let w = barWidgets[i]
      if (w.id === page.spacerId || w.allowMultiple !== true) continue
      if (!page.inBar(w.id)) continue
      out.push({
        id: String(w.id),
        name: String(w.name),
        description: String(w.description || "") !== ""
          ? String(w.description) : Ui.Strings.t("bar.addAnotherDescription")
      })
    }
    return out
  }

  readonly property var offWidgets: {
    var out = []
    var seen = {}
    for (let i = 0; i < barWidgets.length; i++) {
      let widget = barWidgets[i]
      if (widget.id === page.spacerId || page.inBar(widget.id)) continue
      seen[String(widget.id)] = true
      out.push({ id: String(widget.id), name: String(widget.name), detail: String(widget.id) })
    }
    // Custom command/QML modules (and any other non-plugin entries) stashed by
    // Disable stay recoverable here rather than vanishing from the page.
    var hidden = app.barState.hidden !== undefined ? app.barState.hidden : []
    for (let h = 0; h < hidden.length; h++) {
      let hid = String(hidden[h].id || "")
      if (hid === "" || seen[hid] || page.inBar(hid)) continue
      seen[hid] = true
      out.push({
        id: hid,
        name: page.widgetName(hid),
        detail: hidden[h].custom === true ? Ui.Strings.t("bar.customModuleDetail").arg(hid) : hid
      })
    }
    out.sort(function(a, b) { return a.name.localeCompare(b.name) })
    return out
  }

  // ---------------- layout -------------------------------------------------
  // One group per section, in the order the bar draws them. A widget moves
  // sideways between sections and up or down within one, which is the whole
  // vocabulary the bar has: there is no position beyond which section and
  // which place in it.
  Repeater {
    model: page.sections

    delegate: Ui.SettingGroup {
      id: sectionGroup
      required property var modelData
      readonly property string sectionKey: modelData.key
      visible: !searchEmpty && !page.editingWidget
      title: modelData.title
      note: page.widgets(modelData.key).length === 0 ? Ui.Strings.t("bar.nothingHere") : ""

      Repeater {
        model: page.widgets(sectionGroup.modelData.key)
        delegate: Ui.SettingRow {
          id: widgetRow
          required property var modelData
          required property int index
          readonly property string section: sectionGroup.sectionKey
          readonly property int total: page.widgets(section).length

          readonly property bool isSpacer: String(modelData) === page.spacerId
          readonly property bool isTray: page.isTray(modelData)
          readonly property bool isMulti: page.isMulti(modelData)
          readonly property int count: page.instanceCount(modelData)
          readonly property bool removable: isSpacer || (isMulti && count > 1)
          readonly property bool configurable: page.hasSettings(modelData)

          // A width takes a state refresh to come back, so two presses inside
          // that window would both compute from the same stale number and the
          // second would be swallowed. What was asked for stands until the
          // answer arrives.
          readonly property int size: page.sizeAt(section, index)
          property int pending: -1
          readonly property int effective: pending >= 0 ? pending : size
          onSizeChanged: if (size === pending) pending = -1

          function setSize(next) {
            var wanted = Math.max(0, Math.min(400, next))
            if (wanted === effective) return
            pending = wanted
            page.app.run(["bar", "spacer", "size", section, String(index), String(wanted)])
          }

          label: isSpacer ? Ui.Strings.t("bar.spacer") : page.widgetName(modelData)
          // The width was the description while there was nowhere else to
          // say it. The slider reads it out now, so the row says what every
          // other row in the list says: which widget this is.
          description: modelData

          // The width is the only thing a spacer has, so the cursor edits it
          // directly rather than making the reader reach for the buttons.
          navKeys: isSpacer ? [{ key: "←→", label: Ui.Strings.t("common.width") }]
            : configurable ? [{ key: "↵", label: Ui.Strings.t("bar.options") }] : []
          onNavStep: function(delta) {
            if (widgetRow.isSpacer) widgetRow.setSize(widgetRow.effective + delta * 4)
          }
          onNavActivate: {
            if (widgetRow.configurable)
              page.openWidget(widgetRow.section, widgetRow.index, String(widgetRow.modelData))
          }

          // Which section a widget belongs to is one decision, so it is one
          // button: Move asks, and the sections it is not in answer. Neither a
          // spacer nor the tray itself belongs in the tray drawer.
          property bool choosing: false
          readonly property var elsewhere: page.sectionKeys.filter(function(s) {
            return s !== widgetRow.section && !((widgetRow.isSpacer || widgetRow.isTray) && s === "tray")
          })

          // One width for the lot, so every name in the list starts in the
          // same place — until the section chooser opens, when the holder
          // sizes to the buttons instead and the name steps out of their way.
          leadingWidth: widgetRow.choosing ? -1 : page.controlsWidth
          leading: Row {
            id: widgetButtons
            spacing: Style.space(6)
            // Not while it is asking where to: the sections take the name's room
            // for as long as the question stands.
            onImplicitWidthChanged: if (!widgetRow.choosing)
              page.widestControls = Math.max(page.widestControls, implicitWidth)

            // Its place within the section is a straight nudge.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              enabled: widgetRow.index > 0
              opacity: enabled ? 1 : 0.35
              text: "\uf062"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "shift-at", widgetRow.section, String(widgetRow.index),
                                       "up", String(widgetRow.modelData)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              enabled: widgetRow.index < widgetRow.total - 1
              opacity: enabled ? 1 : 0.35
              text: "\uf063"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "shift-at", widgetRow.section, String(widgetRow.index),
                                       "down", String(widgetRow.modelData)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.choosing
              text: Ui.Strings.t("bar.move")
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: widgetRow.choosing = true
            }

            // Which section a widget belongs to is one decision, so it is one
            // button: Move asks, and the sections it is not in answer.
            Repeater {
              model: widgetRow.choosing ? widgetRow.elsewhere : []
              delegate: Button {
                required property var modelData
                anchors.verticalCenter: widgetButtons.verticalCenter
                text: page.sectionTitle(modelData)
                bordered: true
                foreground: Ui.Palette.foreground
                accent: Ui.Palette.accent
                fontFamily: Ui.Palette.fontFamily
                fontSize: Style.font.caption
                // The move goes first and the buttons close after it. Closing
                // them empties this Repeater's model, which destroys this
                // delegate and invalidates the context every id in here is
                // resolved through — `page` included, so the line that did the
                // work came after the line that took away its ability to do it,
                // and the move was silently dropped.
                //
                // By place, not by id: two spacers in a section are the same
                // id twice, and only where they sit tells them apart. The id
                // rides along to be checked against the slot.
                onClicked: {
                  page.app.run(["bar", "move-at", widgetRow.section, String(widgetRow.index),
                                modelData, String(widgetRow.modelData)])
                  widgetRow.choosing = false
                }
              }
            }

            // Asking and then thinking better of it has to be possible.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: widgetRow.choosing
              text: "\uf00d"
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: widgetRow.choosing = false
            }

            // A spacer, or an extra copy of an allowMultiple widget, is removed
            // by position without touching its siblings; the last copy is
            // disabled so its settings and old place stay stashed.
            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: widgetRow.removable && !widgetRow.choosing
              text: Ui.Strings.t("common.remove")
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "remove-at", widgetRow.section, String(widgetRow.index), String(widgetRow.modelData)])
            }

            Button {
              anchors.verticalCenter: parent.verticalCenter
              visible: !widgetRow.removable && !widgetRow.choosing
              text: Ui.Strings.t("bar.disable")
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              onClicked: page.app.run(["bar", "disable-at", widgetRow.section, String(widgetRow.index), String(widgetRow.modelData)])
            }
          }

          Button {
            anchors.right: parent.right
            visible: widgetRow.configurable && !widgetRow.choosing
            text: Ui.Strings.t("bar.options")
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: page.openWidget(widgetRow.section, widgetRow.index, String(widgetRow.modelData))
          }

          // The width is read and set the way every other number in this
          // window is: the slider fills the control side of the row and says
          // what it is worth beside it, the same shape NumberRow gives a
          // setting on any other page. It is a value, not something you do to
          // the row, so it stays on the right while the controls lead.
          Row {
            width: parent.width
            visible: widgetRow.isSpacer && !widgetRow.choosing
            spacing: Style.space(10)

            // Written when the drag ends, like every other slider here, so
            // crossing the row is one write rather than a hundred.
            PanelSlider {
              id: widthSlider
              width: parent.width - widthReadout.width - Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              integer: true
              step: 2
              minimum: 0
              maximum: 400
              value: widgetRow.effective
              onReleased: function(next) { widgetRow.setSize(next) }
            }

            Text {
              id: widthReadout
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(76)
              horizontalAlignment: Text.AlignRight
              text: (widthSlider.dragging ? Math.round(widthSlider.liveValue) : widgetRow.effective) + " px"
              color: Ui.Palette.muted
              font.family: Ui.Palette.fontFamily
              font.pixelSize: Style.font.caption
            }
          }
        }
      }

    }
  }

  // Multi-instance widgets (spacers, indicators, and any third-party plugin
  // declaring allowMultiple) are added here, asking which section to land in.
  Ui.SettingGroup {
    visible: !searchEmpty && !page.editingWidget

    Repeater {
      model: page.addableWidgets

      delegate: Ui.SettingRow {
        id: addWidgetRow
        required property var modelData
        readonly property string targetId: String(modelData.id)
        readonly property bool targetSpacer: targetId === page.spacerId
        readonly property bool targetTray: page.isTray(targetId)
        label: targetSpacer ? Ui.Strings.t("bar.addSpacer")
          : Ui.Strings.t("bar.addWidget").arg(String(modelData.name))
        description: String(modelData.description)
        // The same column as the rows above, so this name lines up with theirs —
        // and the same step-aside once its own chooser opens.
        leadingWidth: addWidgetRow.choosing ? -1 : page.controlsWidth

        property bool choosing: false
        navKeys: [{ key: "↵", label: Ui.Strings.t("common.add") }]
        onNavActivate: addWidgetRow.choosing = true

        // Everything you can do sits in front of the name here too, so this row
        // reads like the ones above it: press Add, then say where.
        leading: Row {
          id: addButtons
          spacing: Style.space(6)

          Button {
            anchors.verticalCenter: parent.verticalCenter
            visible: !addWidgetRow.choosing
            text: Ui.Strings.t("common.add")
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: addWidgetRow.choosing = true
          }

          Repeater {
            model: addWidgetRow.choosing
              ? page.sectionKeys.filter(function(s) {
                  return !((addWidgetRow.targetSpacer || addWidgetRow.targetTray) && s === "tray")
                })
              : []
            delegate: Button {
              id: addSectionBtn
              required property var modelData
              anchors.verticalCenter: addButtons.verticalCenter
              text: page.sectionTitle(addSectionBtn.modelData)
              bordered: true
              foreground: Ui.Palette.foreground
              accent: Ui.Palette.accent
              fontFamily: Ui.Palette.fontFamily
              fontSize: Style.font.caption
              // The work first: closing the buttons destroys this delegate along
              // with the context every id here resolves through.
              onClicked: {
                page.app.run(["bar", "add", addWidgetRow.targetId, String(addSectionBtn.modelData)])
                addWidgetRow.choosing = false
              }
            }
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            visible: addWidgetRow.choosing
            text: "\uf00d"
            bordered: true
            foreground: Ui.Palette.foreground
            accent: Ui.Palette.accent
            fontFamily: Ui.Palette.fontFamily
            fontSize: Style.font.caption
            onClicked: addWidgetRow.choosing = false
          }
        }
      }
    }
  }

  // Not settings, but the other half of the layout: what the bar could show
  // and does not.
  Ui.SettingGroup {
    visible: !searchEmpty && !page.editingWidget
    rowSpacing: Style.space(2)
    title: Ui.Strings.t("bar.disabled")
    note: page.offWidgets.length === 0
      ? Ui.Strings.t("bar.allInBar")
      : Ui.Strings.t("bar.disabledNote")

    Repeater {
      model: page.offWidgets

      delegate: Ui.WidgetRow {
        id: offRow
        required property var modelData
        buttonText: Ui.Strings.t("bar.enable")
        label: String(offRow.modelData.name)
        detail: String(offRow.modelData.detail)
        onTriggered: page.app.run(["bar", "enable", String(offRow.modelData.id)])
      }
    }
  }

  Ui.SettingGroup {
    visible: !searchEmpty && !page.editingWidget
    title: ""

    Ui.ActionRow {
      label: Ui.Strings.t("bar.restoreDefaults")
      description: Ui.Strings.t("bar.restoreDefaultsDescription")
      buttonText: Ui.Strings.t("bar.restore")
      onTriggered: page.app.askConfirm(
        Ui.Strings.t("bar.restoreDefaultsConfirm"),
        Ui.Strings.t("bar.restore"),
        function() { page.app.run(["bar", "defaults"]) }
      )
    }
  }

  // ======================================================== widget options
  Ui.SettingGroup {
    visible: !searchEmpty && page.editingWidget
    title: ""
    note: {
      var desc = page.openedWidget.description !== undefined ? String(page.openedWidget.description) : ""
      var place = page.openSection !== "" ? Ui.Strings.t("bar.inSection").arg(page.sectionTitle(page.openSection)) : ""
      return desc !== "" ? (place !== "" ? desc + " " + place : desc) : place
    }

    Repeater {
      model: page.editingWidget ? page.openedSchema : []

      delegate: Loader {
        id: fieldLoader
        required property var modelData
        width: parent ? parent.width : 0
        sourceComponent: {
          var f = fieldLoader.modelData
          if (!f) return null
          if (f.type === "boolean") return boolFieldComponent
          if (f.type === "enum") return page.useChoiceRow(f) ? choiceFieldComponent : pickerFieldComponent
          if (f.type === "integer")
            return f.min !== null && f.max !== null && Number(f.max) > Number(f.min)
              ? numberFieldComponent : intTextFieldComponent
          if (f.type === "number")
            return f.min !== null && f.max !== null && Number(f.max) > Number(f.min)
              && (Number(f.max) - Number(f.min)) <= 20
              ? factorFieldComponent : numberTextFieldComponent
          if (f.type === "multiselect") return multiselectFieldComponent
          return textFieldComponent
        }
        Binding {
          target: fieldLoader.item
          property: "field"
          value: fieldLoader.modelData
          when: fieldLoader.item !== null
        }
      }
    }
  }

  Component {
    id: boolFieldComponent
    Ui.SwitchRow {
      id: boolRow
      property var field: ({})
      label: String(boolRow.field.label || boolRow.field.key || "")
      description: String(boolRow.field.description || "")
      checked: page.fieldBool(boolRow.field)
      changed: page.fieldIsSet(boolRow.field.key)
      onRequested: function(next) { page.setField(boolRow.field.key, "boolean", next ? "true" : "false") }
      onResetRequested: page.unsetField(boolRow.field.key)
    }
  }

  Component {
    id: choiceFieldComponent
    Ui.ChoiceRow {
      id: choiceRow
      property var field: ({})
      label: String(choiceRow.field.label || choiceRow.field.key || "")
      description: String(choiceRow.field.description || "")
      value: page.fieldString(choiceRow.field)
      options: choiceRow.field.options || []
      changed: page.fieldIsSet(choiceRow.field.key)
      onPicked: function(next) { page.setField(choiceRow.field.key, "enum", next) }
      onResetRequested: page.unsetField(choiceRow.field.key)
    }
  }

  Component {
    id: pickerFieldComponent
    Ui.PickerRow {
      id: pickerRow
      property var field: ({})
      label: String(pickerRow.field.label || pickerRow.field.key || "")
      description: String(pickerRow.field.description || "")
      value: page.fieldString(pickerRow.field)
      options: pickerRow.field.options || []
      changed: page.fieldIsSet(pickerRow.field.key)
      onPicked: function(next) { page.setField(pickerRow.field.key, "enum", next) }
      onResetRequested: page.unsetField(pickerRow.field.key)
    }
  }

  Component {
    id: numberFieldComponent
    Ui.NumberRow {
      id: numRow
      property var field: ({})
      label: String(numRow.field.label || numRow.field.key || "")
      description: String(numRow.field.description || "")
      from: numRow.field.min !== null && numRow.field.min !== undefined ? Number(numRow.field.min) : 0
      to: numRow.field.max !== null && numRow.field.max !== undefined ? Number(numRow.field.max) : 100
      step: numRow.field.step !== null && numRow.field.step !== undefined && Number(numRow.field.step) > 0
        ? Number(numRow.field.step) : 1
      value: page.fieldInt(numRow.field)
      changed: page.fieldIsSet(numRow.field.key)
      onCommitted: function(next) { page.setField(numRow.field.key, "integer", String(next)) }
      onResetRequested: page.unsetField(numRow.field.key)
    }
  }

  Component {
    id: factorFieldComponent
    Ui.FactorRow {
      id: facRow
      property var field: ({})
      label: String(facRow.field.label || facRow.field.key || "")
      description: String(facRow.field.description || "")
      minimum: facRow.field.min !== null && facRow.field.min !== undefined ? Number(facRow.field.min) : 0
      maximum: facRow.field.max !== null && facRow.field.max !== undefined ? Number(facRow.field.max) : 10
      value: page.fieldNumber(facRow.field)
      changed: page.fieldIsSet(facRow.field.key)
      onCommitted: function(next) { page.setField(facRow.field.key, "number", String(next)) }
      onResetRequested: page.unsetField(facRow.field.key)
    }
  }

  Component {
    id: intTextFieldComponent
    Ui.TextRow {
      id: intTextRow
      property var field: ({})
      label: String(intTextRow.field.label || intTextRow.field.key || "")
      description: String(intTextRow.field.description || "")
      value: String(page.fieldInt(intTextRow.field))
      changed: page.fieldIsSet(intTextRow.field.key)
      onCommitted: function(next) {
        var trimmed = String(next).trim()
        if (/^-?[0-9]+$/.test(trimmed)) page.setField(intTextRow.field.key, "integer", trimmed)
      }
      onResetRequested: page.unsetField(intTextRow.field.key)
    }
  }

  Component {
    id: numberTextFieldComponent
    Ui.TextRow {
      id: numTextRow
      property var field: ({})
      label: String(numTextRow.field.label || numTextRow.field.key || "")
      description: String(numTextRow.field.description || "")
      value: String(page.fieldNumber(numTextRow.field))
      changed: page.fieldIsSet(numTextRow.field.key)
      onCommitted: function(next) {
        var trimmed = String(next).trim()
        if (/^-?[0-9]+(\.[0-9]+)?$/.test(trimmed)) page.setField(numTextRow.field.key, "number", trimmed)
      }
      onResetRequested: page.unsetField(numTextRow.field.key)
    }
  }

  Component {
    id: textFieldComponent
    Ui.TextRow {
      id: txtRow
      property var field: ({})
      label: String(txtRow.field.label || txtRow.field.key || "")
      description: String(txtRow.field.description || "")
      value: page.fieldString(txtRow.field)
      changed: page.fieldIsSet(txtRow.field.key)
      onCommitted: function(next) { page.setField(txtRow.field.key, "string", next) }
      onResetRequested: page.unsetField(txtRow.field.key)
    }
  }

  Component {
    id: multiselectFieldComponent
    Column {
      id: multiCol
      property var field: ({})
      readonly property var selected: page.fieldArray(multiCol.field)
      width: parent ? parent.width : 0
      spacing: Style.space(8)
      topPadding: Style.space(6)
      bottomPadding: Style.space(6)

      Row {
        width: parent.width
        spacing: Style.space(10)

        Text {
          textFormat: Text.PlainText
          text: String(multiCol.field.label || multiCol.field.key || "")
          color: Ui.Palette.foreground
          font.family: Ui.Palette.fontFamily
          font.pixelSize: Style.font.bodySmall
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          visible: multiCol.selected.length === 0 && String(multiCol.field.noSelectionText || "") !== ""
          text: String(multiCol.field.noSelectionText || "")
          color: Ui.Palette.muted
          font.family: Ui.Palette.fontFamily
          font.pixelSize: Style.font.caption
        }

        Ui.Chip {
          visible: page.fieldIsSet(multiCol.field.key)
          text: Ui.Strings.t("bar.resetField")
          onClicked: page.unsetField(multiCol.field.key)
        }
      }

      Text {
        width: parent.width
        visible: String(multiCol.field.description || "") !== ""
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: String(multiCol.field.description || "")
        color: Ui.Palette.muted
        font.family: Ui.Palette.fontFamily
        font.pixelSize: Style.font.caption
      }

      Flow {
        width: parent.width
        spacing: Style.space(6)

        Repeater {
          model: multiCol.field.options || []

          delegate: Ui.Chip {
            id: optChip
            required property var modelData
            text: String(optChip.modelData.label || optChip.modelData.value || "")
            on: page.fieldHasOption(multiCol.field, optChip.modelData.value)
            onClicked: page.toggleMultiselect(multiCol.field, optChip.modelData.value)
          }
        }
      }
    }
  }
}
