pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Model.js" as Model

// The single owner of the plugin's files. Bar widget and panel both bind to
// this; nothing else touches disk.
//
// Layout:
//   store.json  tasks, tags, notes      (rewritten only when data changes)
//   state.json  active tab, filters,    (rewritten only when UI state changes)
//               last note, editor mode
//
// Writes are atomic (FileView.atomicWrites) and debounced, "saved" is only
// reported after the write actually landed.
Item {
  id: store

  readonly property string dataDir: Model.defaultDataDir(Quickshell.env("HOME"), Quickshell.env("XDG_DATA_HOME"))
  readonly property string storePath: dataDir + "/store.json"
  readonly property string statePath: dataDir + "/state.json"

  property var data: Model.emptyData()
  property var ui: Model.emptyUi()

  property bool ready: false
  property bool loaded: false
  property bool readOnly: false
  property string loadError: ""        // "" | corrupt | corrupt-kept | future | read
  property string saveState: "idle"    // idle | saving | saved | error
  property real savedAt: 0

  property bool dataDirty: false
  property bool uiDirty: false
  property bool suppressWatch: false
  property string pendingData: ""

  property var pendingUi: null
  property bool stateLoaded: false
  property string backupPath: ""
  // A corrupt store must stay untouched until its copy has landed. A failed
  // copy leaves this set, so a later edit cannot replace the original.
  property bool holdStore: false
  property int uiSaveAttempts: 0

  readonly property int activeCount: Model.countActive(data, Model.FILTER_ALL)
  readonly property var tagCounts: Model.tagCounts(data)
  readonly property var notes: Model.sortNotes(data.notes)

  // ---- data operations ----------------------------------------------------

  function addTask(input, selectedTagId) {
    if (readOnly) return "readOnly"
    var result = Model.addTask(data, input, selectedTagId, Date.now(), Model.uid("t", Date.now()))
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function updateTask(id, patch) {
    if (readOnly) return "readOnly"
    var result = Model.updateTask(data, id, patch, Date.now())
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function toggleTask(id) {
    if (readOnly) return "readOnly"
    var result = Model.toggleTask(data, id, Date.now())
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function deleteTask(id) {
    if (readOnly) return "readOnly"
    var result = Model.deleteTask(data, id)
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function addTag(name) {
    if (readOnly) return "readOnly"
    var result = Model.addTag(data, name, Date.now(), Model.uid("g", Date.now()))
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function renameTag(id, name) {
    if (readOnly) return "readOnly"
    var result = Model.renameTag(data, id, name)
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function deleteTag(id) {
    if (readOnly) return "readOnly"
    var result = Model.deleteTag(data, id)
    if (result.error) return result.error
    // A deleted tag cannot stay selected.
    if (ui.selectedTagId === id) setUi({ selectedTagId: Model.FILTER_ALL })
    commitData(result.data)
    return ""
  }

  function addNote(title) {
    if (readOnly) return "readOnly"
    var result = Model.addNote(data, Date.now(), Model.uid("n", Date.now()), title)
    if (result.error) return result.error
    commitData(result.data)
    if (result.note) setUi({ selectedNoteId: result.note.id, activeTab: Model.TAB_NOTES })
    return ""
  }

  function updateNote(id, patch) {
    if (readOnly) return "readOnly"
    var result = Model.updateNote(data, id, patch, Date.now())
    if (result.error) return result.error
    commitData(result.data)
    return ""
  }

  function deleteNote(id) {
    if (readOnly) return "readOnly"
    var result = Model.deleteNote(data, id)
    if (result.error) return result.error
    commitData(result.data)
    if (ui.selectedNoteId === id) setUi({ selectedNoteId: "" })
    return ""
  }

  function commitData(next) {
    data = next
    dataDirty = true
    saveState = "saving"
    saveTimer.restart()
  }

  // ---- UI state -----------------------------------------------------------

  function setUi(patch) {
    var merged = Object.assign({}, ui, patch)
    var next = Model.sanitizeUi(merged, data)
    if (JSON.stringify(next) === JSON.stringify(ui)) return
    ui = next
    uiDirty = true
    uiSaveAttempts = 0
    uiTimer.restart()
  }

  // ---- persistence --------------------------------------------------------

  function writeData() {
    if (!loaded || readOnly || !dataDirty || holdStore) return
    saveTimer.stop()
    suppressWatch = true
    pendingData = Model.serialize(data)
    saveState = "saving"
    storeFile.setText(pendingData)
  }

  function writeUi() {
    if (!stateLoaded || !ready) {
      if (uiDirty) uiTimer.restart()
      return
    }
    uiTimer.stop()
    suppressWatch = true
    stateFile.setText(Model.serialize(ui))
  }

  function hydrateData(text) {
    var parsed = Model.parseData(text)

    if (!parsed.ok) {
      // Block every replacement write first. flush() on close would otherwise
      // put the empty store over the original while cp is still running.
      holdStore = true
      backupPath = storePath + ".corrupt-" + new Date().toISOString().replace(/[:.]/g, "-")
      data = Model.emptyData()
      loaded = true
      dataDirty = true
      applyPendingUi()
      backupProcess.running = true
      return
    }

    loadError = parsed.error === "future" ? "future" : ""
    readOnly = parsed.error === "future"
    data = parsed.data
    loaded = true
    applyPendingUi()

    // Migration or sanitising changed the shape: persist once so the file
    // matches what the plugin reads. Guarded against a write loop by `changed`.
    if (parsed.changed && !readOnly) {
      dataDirty = true
      writeData()
    }
  }

  function hydrateUi(text) {
    stateLoaded = true
    pendingUi = typeof text === "string" ? text : ""
    applyPendingUi()
  }

  function applyPendingUi() {
    if (pendingUi === null || !loaded) return
    var parsed = Model.parseUi(pendingUi, data)
    pendingUi = null
    var next = Model.sanitizeUi(parsed.ui, data)
    if (JSON.stringify(next) !== JSON.stringify(ui)) {
      ui = next
      uiDirty = true
      uiTimer.restart()
    }
  }

  function flush() {
    writeData()
    writeUi()
  }

  Component.onCompleted: mkdirProcess.running = true
  Component.onDestruction: flush()

  Process {
    id: mkdirProcess
    command: ["mkdir", "-p", store.dataDir]
    running: false
    onExited: function(code) {
      if (code === 0) store.ready = true
      else store.loadError = "read"
    }
  }

  // The corrupt file is copied aside before the empty store may replace it.
  // Recovering means copying that file back, never digging through the plugin directory.
  Process {
    id: backupProcess
    command: ["cp", "--", store.storePath, store.backupPath]
    running: false
    onExited: function(code) {
      if (code === 0) {
        store.holdStore = false
        store.loadError = "corrupt"
        store.writeData()
        return
      }
      // The copy never landed. Keep the original bytes and drop the empty
      // replacement so a later flush cannot overwrite them.
      store.data = Model.emptyData()
      store.dataDirty = false
      store.readOnly = true
      store.saveState = "error"
      store.loadError = "corrupt-kept"
    }
  }

  FileView {
    id: storeFile
    path: store.ready ? store.storePath : ""
    atomicWrites: true
    watchChanges: true
    printErrors: false

    onLoaded: store.hydrateData(storeFile.text())
    onLoadFailed: function(error) {
      if (error === FileViewError.FileNotFound) {
        store.loaded = true
        store.data = Model.emptyData()
        store.applyPendingUi()
        store.dataDirty = true
        store.writeData()
      } else {
        store.loaded = true
        store.loadError = "read"
      }
    }
    onSaved: {
      if (Model.serialize(store.data) === store.pendingData) {
        store.dataDirty = false
        store.saveState = "saved"
        store.savedAt = Date.now()
      } else {
        store.saveState = "saving"
        store.saveTimer.restart()
      }
      store.suppressWatch = false
    }
    onSaveFailed: function(error) {
      store.saveState = "error"
      store.suppressWatch = false
    }
    onFileChanged: {
      if (!store.loaded || store.suppressWatch || store.dataDirty || store.readOnly) return
      reload()
    }
  }

  FileView {
    id: stateFile
    path: store.ready ? store.statePath : ""
    atomicWrites: true
    watchChanges: false
    printErrors: false

    onLoaded: store.hydrateUi(stateFile.text())
    onLoadFailed: function(error) {
      store.stateLoaded = true
      store.ui = Model.sanitizeUi({}, store.data)
      // First run: persist the defaults once so the file exists and the next
      // start reads what the plugin is actually using.
      store.uiDirty = true
      uiTimer.restart()
    }
    onSaved: {
      store.uiDirty = false
      store.uiSaveAttempts = 0
    }
    // A failed write used to clear the dirty flag, so the last tab, filter
    // and open note were forgotten and never tried again.
    onSaveFailed: {
      store.uiSaveAttempts++
      if (store.uiDirty && store.uiSaveAttempts < 5) uiTimer.restart()
    }
  }

  Timer {
    id: saveTimer
    interval: 400
    onTriggered: store.writeData()
  }

  Timer {
    id: uiTimer
    interval: 300
    onTriggered: store.writeUi()
  }
}
