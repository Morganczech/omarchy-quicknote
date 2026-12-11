const assert = require("assert")
const M = require("../Model.js")

const NOW = 1765500000000

// ---- paths -----------------------------------------------------------------

assert.strictEqual(M.defaultDataDir("/home/u", ""), "/home/u/.local/share/gruut.quicknote")
assert.strictEqual(M.defaultDataDir("/home/u/", undefined), "/home/u/.local/share/gruut.quicknote")
assert.strictEqual(M.defaultDataDir("/home/u", "/data/"), "/data/gruut.quicknote")

// ---- task input ------------------------------------------------------------

let input = M.parseTaskInput("Koupit mléko #domov #nákup")
assert.strictEqual(input.title, "Koupit mléko")
assert.deepStrictEqual(input.tagNames, ["domov", "nákup"])

input = M.parseTaskInput("Zavolat Petrovi #práce.")
assert.strictEqual(input.title, "Zavolat Petrovi")
assert.deepStrictEqual(input.tagNames, ["práce"])

input = M.parseTaskInput("#Práce #prace #PRÁCE")
assert.strictEqual(input.title, "")
assert.deepStrictEqual(input.tagNames, ["Práce"])

input = M.parseTaskInput("opravit # v textu")
assert.strictEqual(input.title, "opravit # v textu")

input = M.parseTaskInput("   ")
assert.strictEqual(input.title, "")

input = M.parseTaskInput("a".repeat(900))
assert.strictEqual(input.title.length, M.LIMITS.taskTitle)

// ---- sanitising ------------------------------------------------------------

const messy = {
  version: 1,
  tags: [
    { id: "g_work", name: "Práce", createdAt: 1 },
    { id: "g_work", name: "Duplicate id", createdAt: 2 },
    { id: "g_home", name: "  Domov  ", createdAt: 3 },
    { id: "g_home2", name: "domov", createdAt: 4 },
    { id: "", name: "", createdAt: 5 }
  ],
  tasks: [
    { id: "t_1", title: "  Úkol  ", completed: false, tagIds: ["g_work", "nope", "g_work"], createdAt: 10 },
    { id: "t_1", title: "Second", completed: true, tagIds: ["g_home"], createdAt: 20 },
    { id: "t_3", title: "", completed: false, tagIds: [], createdAt: 30 },
    { title: "Bez id", completed: false, tagIds: [], createdAt: 40 }
  ],
  notes: [
    { id: "n_1", title: "A", content: "line1\r\nline2", createdAt: 5 },
    { id: "n_1", title: "B", content: "", createdAt: 6 }
  ]
}

const clean = M.sanitizeData(messy, NOW)
assert.strictEqual(clean.changed, true)
assert.strictEqual(clean.data.tasks.length, 3)
assert.strictEqual(clean.data.tags.length, 2)
assert.strictEqual(clean.data.tasks[0].title, "Úkol")
assert.deepStrictEqual(clean.data.tasks[0].tagIds, ["g_work"])
assert.notStrictEqual(clean.data.tasks[1].id, clean.data.tasks[0].id)
assert.strictEqual(clean.data.notes[0].content, "line1\nline2")
assert.notStrictEqual(clean.data.notes[0].id, clean.data.notes[1].id)

// sanitising already clean data changes nothing
assert.strictEqual(M.sanitizeData(clean.data, NOW).changed, false)

// ---- parsing ---------------------------------------------------------------

assert.deepStrictEqual(M.parseData(""), { ok: true, data: M.emptyData(), changed: true, version: 1, error: "" })
assert.strictEqual(M.parseData("{not json").ok, false)
assert.strictEqual(M.parseData("[]").ok, false)
assert.strictEqual(M.parseData("null").ok, false)

const future = M.parseData(JSON.stringify({ version: 99, tasks: [{ id: "x", title: "T" }], tags: [], notes: [] }))
assert.strictEqual(future.ok, true)
assert.strictEqual(future.error, "future")
assert.strictEqual(future.changed, false)

// ---- tags ------------------------------------------------------------------

let data = M.emptyData()
let added = M.addTag(data, "  Práce ", NOW, "g_work")
assert.strictEqual(added.error, "")
assert.strictEqual(added.tag.name, "Práce")
data = added.data

assert.strictEqual(M.addTag(data, "   ", NOW).error, "empty")
assert.strictEqual(M.addTag(data, "práce", NOW).error, "duplicate")

data = M.addTag(data, "Domov", NOW, "g_home").data
let renamed = M.renameTag(data, "g_home", "Doma")
assert.strictEqual(renamed.error, "")
assert.strictEqual(M.findTag(renamed.data, "g_home").name, "Doma")
assert.strictEqual(M.renameTag(renamed.data, "g_home", "PRÁCE").error, "duplicate")
assert.strictEqual(M.renameTag(renamed.data, "missing", "X").error, "missing")
assert.strictEqual(M.renameTag(renamed.data, "g_home", "").error, "empty")

// ---- tasks -----------------------------------------------------------------

let taskResult = M.addTask(data, "Koupit mléko #domov", "g_work", NOW, "t_1")
assert.strictEqual(taskResult.error, "")
assert.strictEqual(taskResult.task.title, "Koupit mléko")
assert.deepStrictEqual(taskResult.task.tagIds, ["g_home", "g_work"])
assert.strictEqual(taskResult.task.completed, false)
assert.strictEqual(taskResult.task.completedAt, null)
data = taskResult.data

// unknown tags are created once, matching by folded name
taskResult = M.addTask(data, "Zavolat #Práce #novy", "", NOW + 1, "t_2")
assert.strictEqual(taskResult.error, "")
assert.deepStrictEqual(taskResult.task.tagIds, ["g_work", M.findTagByName(taskResult.data, "novy").id])
assert.strictEqual(taskResult.data.tags.length, 3)

assert.strictEqual(M.addTask(data, "   ", "", NOW).error, "empty")
assert.strictEqual(M.addTask(data, "#jenom", "", NOW).error, "empty")

const limited = M.emptyData()
for (let i = 0; i < M.LIMITS.tasks; i++) {
  limited.tasks.push({ id: "t" + i, title: "T" + i, completed: false, tagIds: [], createdAt: i, updatedAt: i, completedAt: null })
}
assert.strictEqual(M.addTask(limited, "next", "", NOW).error, "limit")

// toggle
let toggled = M.toggleTask(data, "t_1", NOW + 10)
assert.strictEqual(toggled.error, "")
assert.strictEqual(toggled.task.completed, true)
assert.strictEqual(toggled.task.completedAt, NOW + 10)
data = toggled.data
toggled = M.toggleTask(data, "t_1", NOW + 20)
assert.strictEqual(toggled.task.completed, false)
assert.strictEqual(toggled.task.completedAt, null)

// update
let updated = M.updateTask(data, "t_1", { title: "  Upraveno  ", tagIds: ["g_home", "nope", "g_home"] }, NOW + 30)
assert.strictEqual(updated.error, "")
assert.strictEqual(M.findTask(updated.data, "t_1").title, "Upraveno")
assert.deepStrictEqual(M.findTask(updated.data, "t_1").tagIds, ["g_home"])
assert.strictEqual(M.updateTask(updated.data, "t_1", { title: "  " }, NOW).error, "empty")

// delete tag keeps tasks, strips references
let stripped = M.deleteTag(updated.data, "g_home")
assert.strictEqual(stripped.error, "")
assert.strictEqual(M.findTag(stripped.data, "g_home"), null)
assert.deepStrictEqual(M.findTask(stripped.data, "t_1").tagIds, [])

// delete task
assert.strictEqual(M.deleteTask(stripped.data, "t_1").error, "")
assert.strictEqual(M.findTask(M.deleteTask(stripped.data, "t_1").data, "t_1"), null)
assert.strictEqual(M.deleteTask(stripped.data, "missing").error, "missing")

// ---- filtering and counts --------------------------------------------------

data = M.emptyData()
data = M.addTag(data, "Práce", NOW, "g_work").data
data = M.addTag(data, "Domov", NOW, "g_home").data
data = M.addTask(data, "Dokončit prezentaci #Práce", "", NOW + 1, "t_1").data
data = M.addTask(data, "Koupit kávu #Domov", "", NOW + 2, "t_2").data
data = M.addTask(data, "Bez štítku", "", NOW + 3, "t_3").data
data = M.addTask(data, "Hotový úkol #Práce", "", NOW + 4, "t_4").data
data = M.toggleTask(data, "t_4", NOW + 5).data

assert.strictEqual(M.countActive(data, M.FILTER_ALL), 3)
assert.strictEqual(M.countActive(data, M.FILTER_UNTAGGED), 1)
assert.strictEqual(M.countActive(data, "g_work"), 1)
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "").length, 3)
assert.strictEqual(M.completedTasks(data, M.FILTER_ALL, "").length, 1)
assert.strictEqual(M.completedTasks(data, "g_work", "").length, 1)
assert.strictEqual(M.activeTasks(data, "g_work", "").length, 1)

const counts = M.tagCounts(data)
assert.strictEqual(counts.all, 3)
assert.strictEqual(counts.untagged, 1)
assert.strictEqual(counts.byId.g_work, 1)
assert.strictEqual(counts.byId.g_home, 1)

// search folds diacritics and matches tag names
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "kavu")[0].title, "Koupit kávu")
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "KÁVU").length, 1)
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "prace").length, 1)
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "domov").length, 1)
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "nic").length, 0)
assert.strictEqual(M.activeTasks(data, M.FILTER_ALL, "")[0].id, "t_3")

// ---- notes -----------------------------------------------------------------

let notes = M.emptyData()
let created = M.addNote(notes, NOW, "n_1")
assert.strictEqual(created.error, "")
assert.strictEqual(created.note.title, "")
assert.strictEqual(M.addNote(M.emptyData(), NOW, "n_t", "  Nová poznámka  ").note.title, "Nová poznámka")
notes = created.data
notes = M.updateNote(notes, "n_1", { title: "  Nápady  " }, NOW + 1).data
notes = M.updateNote(notes, "n_1", { content: "první\n druhý" }, NOW + 100).data
assert.strictEqual(M.findNote(notes, "n_1").title, "Nápady")
assert.strictEqual(M.findNote(notes, "n_1").content, "první\n druhý")

notes = M.addNote(notes, NOW - 50, "n_2").data
notes = M.updateNote(notes, "n_2", { title: "Starší" }, NOW - 40).data
assert.deepStrictEqual(M.sortNotes(notes.notes).map(n => n.id), ["n_1", "n_2"])

assert.strictEqual(M.updateNote(notes, "n_1", { content: "x".repeat(M.LIMITS.noteContent + 1) }, NOW).error, "tooLong")
assert.strictEqual(M.updateNote(notes, "missing", { title: "x" }, NOW).error, "missing")
assert.strictEqual(M.deleteNote(notes, "n_1").error, "")
assert.strictEqual(M.findNote(M.deleteNote(notes, "n_1").data, "n_1"), null)

// note limit
const fullNotes = M.emptyData()
for (let i = 0; i < M.LIMITS.notes; i++) {
  fullNotes.notes.push({ id: "n" + i, title: "", content: "", createdAt: i, updatedAt: i })
}
assert.strictEqual(M.addNote(fullNotes, NOW).error, "limit")

// ---- UI state --------------------------------------------------------------

let ui = M.sanitizeUi({}, data)
assert.deepStrictEqual(ui, M.emptyUi())
assert.strictEqual(ui.selectedNoteId, "")

ui = M.sanitizeUi({ activeTab: "notes", selectedTagId: "g_home", selectedNoteId: "nope", showCompleted: true, editorExpanded: true }, data)
assert.strictEqual(ui.activeTab, "notes")
assert.strictEqual(ui.selectedTagId, "g_home")
assert.strictEqual(ui.selectedNoteId, "")
assert.strictEqual(ui.showCompleted, true)
assert.strictEqual(ui.editorExpanded, true)

ui = M.sanitizeUi({ activeTab: "bogus", selectedTagId: "gone", selectedNoteId: "", showCompleted: "yes" }, data)
assert.strictEqual(ui.activeTab, "tasks")
assert.strictEqual(ui.selectedTagId, "all")
assert.strictEqual(ui.showCompleted, false)

// missing selected tag falls back to all, existing tag survives
const withTag = M.sanitizeUi({ selectedTagId: "g_work" }, data)
assert.strictEqual(withTag.selectedTagId, "g_work")
const withoutTag = M.sanitizeUi({ selectedTagId: "g_work" }, M.emptyData())
assert.strictEqual(withoutTag.selectedTagId, "all")

// selected note survives when it exists, otherwise the newest note is chosen
const uiNotes = M.sanitizeUi({ selectedNoteId: "n_2" }, notes)
assert.strictEqual(uiNotes.selectedNoteId, "n_2")
const uiFallback = M.sanitizeUi({ selectedNoteId: "gone" }, notes)
assert.strictEqual(uiFallback.selectedNoteId, "n_1")

assert.strictEqual(M.parseUi("", data).ui.activeTab, "tasks")
assert.strictEqual(M.parseUi("{bad", data).ui.activeTab, "tasks")
assert.strictEqual(M.parseUi(JSON.stringify({ activeTab: "notes" }), data).ui.activeTab, "notes")

// ---- relative time ---------------------------------------------------------

assert.strictEqual(M.relativeTime(0, NOW).kind, "none")
assert.strictEqual(M.relativeTime(NOW - 5000, NOW).kind, "now")
assert.strictEqual(M.relativeTime(NOW - 3600000, NOW).kind, "time")
assert.strictEqual(M.relativeTime(NOW - 86400000, NOW).kind, "yesterday")
assert.strictEqual(M.relativeTime(NOW - 5 * 86400000, NOW).kind, "date")

// ---- serialisation round-trip ---------------------------------------------

const text = M.serialize(data)
const parsed = M.parseData(text)
assert.strictEqual(parsed.ok, true)
assert.strictEqual(parsed.changed, false)
assert.deepStrictEqual(parsed.data, M.sanitizeData(data, NOW).data)

// long input is clipped, never thrown away silently
assert.strictEqual(M.clampText("  a  b  ", 100), "a b")
assert.strictEqual(M.clampText("x".repeat(600), 500).length, 500)
assert.strictEqual(M.clampBlock("a\nb\tc", 100), "a\nb\tc")
assert.strictEqual(M.clampBlock("x".repeat(10), 4), "xxxx")

// ---- formatting ------------------------------------------------------------

let wrapped = M.wrapSelection("hello world", 0, 5, "**", "**", "text")
assert.strictEqual(wrapped.text, "**hello** world")
assert.strictEqual(wrapped.selStart, 2)
assert.strictEqual(wrapped.selEnd, 7)

wrapped = M.wrapSelection("abc", 3, 3, "<u>", "</u>", "podtržené")
assert.strictEqual(wrapped.text, "abc<u>podtržené</u>")
assert.strictEqual(wrapped.selStart, 6)
assert.strictEqual(wrapped.selEnd, 15)

// out-of-range selections are clamped, not thrown
wrapped = M.wrapSelection("abc", 99, -5, "`", "`", "")
assert.strictEqual(wrapped.text, "abc``")

const lined = M.prefixLines("first\nsecond\nthird", 7, 7, function() { return "- " })
assert.strictEqual(lined.text, "first\n- second\nthird")
assert.strictEqual(lined.selStart, 6)
assert.strictEqual(lined.selEnd, 14)

const numbered = M.prefixLines("a\nb", 0, 3, function(i) { return (i + 1) + ". " })
assert.strictEqual(numbered.text, "1. a\n2. b")

// a newline-terminated block keeps the trailing newline outside the range
const block = M.prefixLines("x\n", 0, 0, function() { return "* " })
assert.strictEqual(block.text, "* x\n")

assert.deepStrictEqual(M.lineRange("aa\nbb\ncc", 4, 4), { start: 3, end: 5 })

console.log("Model tests passed")
