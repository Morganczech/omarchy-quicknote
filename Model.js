// Model.js - Pure data model for gruut.quicknote.
//
// Validation, CRUD, filtering and formatting helpers live here so they can be
// tested without the shell (see tests/). Store.qml only owns files, timers and
// the QML-facing state.

var STORE_VERSION = 1
var UI_VERSION = 1

var TAB_TASKS = "tasks"
var TAB_NOTES = "notes"

var FILTER_ALL = "all"
var FILTER_UNTAGGED = "untagged"

var LIMITS = {
  taskTitle: 500,
  tagName: 60,
  noteTitle: 200,
  noteContent: 262144,
  tasks: 2000,
  tags: 200,
  notes: 500,
  tagsPerTask: 20
}

// Diacritics folded by hand: Qt's JS engine may not implement
// String.prototype.normalize, and search/tag matching must not depend on it.
var FOLD_MAP = {
  "á": "a", "ä": "a", "à": "a", "â": "a", "ã": "a", "å": "a",
  "č": "c", "ć": "c", "ç": "c",
  "ď": "d", "đ": "d",
  "é": "e", "ě": "e", "è": "e", "ê": "e", "ë": "e",
  "í": "i", "ì": "i", "î": "i", "ï": "i", "ı": "i",
  "ň": "n", "ñ": "n",
  "ó": "o", "ö": "o", "ò": "o", "ô": "o", "õ": "o", "ø": "o",
  "ř": "r",
  "š": "s", "ś": "s", "ß": "ss", "ş": "s",
  "ť": "t", "ţ": "t",
  "ú": "u", "ů": "u", "ü": "u", "ù": "u", "û": "u",
  "ý": "y", "ÿ": "y",
  "ž": "z", "ź": "z", "ż": "z"
}

function isObject(value) {
  return value !== null && typeof value === "object" && !Array.isArray(value)
}

function asString(value) {
  return value === undefined || value === null ? "" : String(value)
}

function asTime(value, fallback) {
  var n = Number(value)
  return isFinite(n) && n > 0 ? n : fallback
}

function asBool(value) {
  return value === true
}

function stripControls(value, keepNewlines) {
  var s = asString(value)
  if (keepNewlines) s = s.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "")
  else s = s.replace(/[\u0000-\u001F\u007F]/g, " ")
  return s
}

// Single-line text: control characters become spaces, runs of whitespace
// collapse, and the result is capped at `max` characters.
function clampText(value, max) {
  var s = stripControls(value, false).replace(/\s+/g, " ").trim()
  if (max > 0 && s.length > max) s = s.slice(0, max).trim()
  return s
}

// Multi-line text: newlines are kept, only control characters go.
function clampBlock(value, max) {
  var s = stripControls(value, true).replace(/\r\n?/g, "\n")
  if (max > 0 && s.length > max) s = s.slice(0, max)
  return s
}

function foldName(value) {
  var s = asString(value).toLowerCase()
  var out = ""
  for (var i = 0; i < s.length; i++) {
    var c = s.charAt(i)
    out += FOLD_MAP[c] !== undefined ? FOLD_MAP[c] : c
  }
  return out.replace(/\s+/g, " ").trim()
}

function uid(prefix, now, rand) {
  var time = Number(now || Date.now())
  var r = rand === undefined ? Math.random() : Number(rand)
  var suffix = Math.floor((isFinite(r) ? r : 0) * 2176782336).toString(36)
  return asString(prefix || "x") + "_" + time.toString(36) + suffix
}

function cleanId(value) {
  var s = asString(value).replace(/[^A-Za-z0-9_-]/g, "")
  return s.length > 0 && s.length <= 64 ? s : ""
}

function defaultDataDir(home, xdgData) {
  var base = asString(xdgData).trim()
  if (!base) base = asString(home).replace(/\/+$/, "") + "/.local/share"
  return base.replace(/\/+$/, "") + "/gruut.quicknote"
}

function emptyData() {
  return { version: STORE_VERSION, tasks: [], tags: [], notes: [] }
}

function emptyUi() {
  return {
    version: UI_VERSION,
    activeTab: TAB_TASKS,
    selectedTagId: FILTER_ALL,
    selectedNoteId: "",
    showCompleted: false,
    editorExpanded: false
  }
}

function cloneData(data) {
  return JSON.parse(JSON.stringify(isObject(data) ? data : emptyData()))
}

function serialize(value) {
  return JSON.stringify(value, null, 2) + "\n"
}

// ---- Tags -----------------------------------------------------------------

function sanitizeTags(raw, time) {
  var list = Array.isArray(raw) ? raw : []
  var tags = []
  var ids = {}
  var names = {}
  for (var i = 0; i < list.length && tags.length < LIMITS.tags; i++) {
    if (!isObject(list[i])) continue
    var id = cleanId(list[i].id) || uid("g", time + i)
    var name = clampText(list[i].name, LIMITS.tagName)
    if (!name) continue
    var folded = foldName(name)
    if (ids[id] || names[folded]) continue
    ids[id] = true
    names[folded] = true
    tags.push({ id: id, name: name, createdAt: asTime(list[i].createdAt, time) })
  }
  return tags
}

function findTag(data, id) {
  var tags = data && Array.isArray(data.tags) ? data.tags : []
  for (var i = 0; i < tags.length; i++) if (tags[i].id === id) return tags[i]
  return null
}

function findTagByName(data, name) {
  var folded = foldName(name)
  var tags = data && Array.isArray(data.tags) ? data.tags : []
  for (var i = 0; i < tags.length; i++) {
    if (foldName(tags[i].name) === folded) return tags[i]
  }
  return null
}

function addTag(data, name, now, id) {
  var next = cloneData(data)
  var clean = clampText(name, LIMITS.tagName)
  if (!clean) return { data: data, error: "empty" }
  if (findTagByName(next, clean)) return { data: data, error: "duplicate" }
  if (next.tags.length >= LIMITS.tags) return { data: data, error: "limit" }
  var tag = { id: cleanId(id) || uid("g", now), name: clean, createdAt: asTime(now, Date.now()) }
  next.tags.push(tag)
  return { data: next, tag: tag, error: "" }
}

function renameTag(data, id, name) {
  var next = cloneData(data)
  var tag = findTag(next, id)
  if (!tag) return { data: data, error: "missing" }
  var clean = clampText(name, LIMITS.tagName)
  if (!clean) return { data: data, error: "empty" }
  var other = findTagByName(next, clean)
  if (other && other.id !== id) return { data: data, error: "duplicate" }
  tag.name = clean
  return { data: next, error: "" }
}

// Deleting a tag never deletes tasks: the tag simply stops being referenced.
function deleteTag(data, id) {
  var next = cloneData(data)
  var tags = []
  for (var i = 0; i < next.tags.length; i++) if (next.tags[i].id !== id) tags.push(next.tags[i])
  next.tags = tags
  for (var j = 0; j < next.tasks.length; j++) {
    var kept = []
    for (var k = 0; k < next.tasks[j].tagIds.length; k++) {
      if (next.tasks[j].tagIds[k] !== id) kept.push(next.tasks[j].tagIds[k])
    }
    next.tasks[j].tagIds = kept
  }
  return { data: next, error: "" }
}

// ---- Tasks ----------------------------------------------------------------

function sanitizeTasks(raw, tags, time) {
  var list = Array.isArray(raw) ? raw : []
  var tasks = []
  var ids = {}
  var known = {}
  for (var t = 0; t < tags.length; t++) known[tags[t].id] = true

  for (var i = 0; i < list.length && tasks.length < LIMITS.tasks; i++) {
    if (!isObject(list[i])) continue
    var title = clampText(list[i].title, LIMITS.taskTitle)
    if (!title) continue
    var id = cleanId(list[i].id) || uid("t", time + i)
    if (ids[id]) id = uid("t", time + i, i / 97)
    ids[id] = true

    var tagIds = []
    var seen = {}
    var rawIds = Array.isArray(list[i].tagIds) ? list[i].tagIds : []
    for (var j = 0; j < rawIds.length && tagIds.length < LIMITS.tagsPerTask; j++) {
      var tagId = asString(rawIds[j])
      if (!known[tagId] || seen[tagId]) continue
      seen[tagId] = true
      tagIds.push(tagId)
    }

    var createdAt = asTime(list[i].createdAt, time)
    var completed = asBool(list[i].completed)
    tasks.push({
      id: id,
      title: title,
      completed: completed,
      tagIds: tagIds,
      createdAt: createdAt,
      updatedAt: asTime(list[i].updatedAt, createdAt),
      completedAt: completed ? asTime(list[i].completedAt, createdAt) : null
    })
  }
  return tasks
}

function sanitizeNotes(raw, time) {
  var list = Array.isArray(raw) ? raw : []
  var notes = []
  var ids = {}
  for (var i = 0; i < list.length && notes.length < LIMITS.notes; i++) {
    if (!isObject(list[i])) continue
    var id = cleanId(list[i].id) || uid("n", time + i)
    if (ids[id]) id = uid("n", time + i, i / 97)
    ids[id] = true
    var createdAt = asTime(list[i].createdAt, time)
    notes.push({
      id: id,
      title: clampText(list[i].title, LIMITS.noteTitle),
      content: clampBlock(list[i].content, LIMITS.noteContent),
      createdAt: createdAt,
      updatedAt: asTime(list[i].updatedAt, createdAt)
    })
  }
  return notes
}

function sanitizeData(raw, now) {
  var time = asTime(now, Date.now())
  var src = isObject(raw) ? raw : {}
  var tags = sanitizeTags(src.tags, time)
  var data = {
    version: STORE_VERSION,
    tasks: sanitizeTasks(src.tasks, tags, time),
    tags: tags,
    notes: sanitizeNotes(src.notes, time)
  }
  var changed
  try {
    changed = serialize(data) !== serialize(raw)
  } catch (error) {
    changed = true
  }
  return { data: data, changed: changed }
}

function parseData(text) {
  var source = asString(text)
  if (source.trim() === "") {
    return { ok: true, data: emptyData(), changed: true, version: STORE_VERSION, error: "" }
  }
  var raw
  try {
    raw = JSON.parse(source)
  } catch (error) {
    return { ok: false, data: emptyData(), changed: false, version: 0, error: "parse" }
  }
  if (!isObject(raw)) {
    return { ok: false, data: emptyData(), changed: false, version: 0, error: "shape" }
  }
  var version = asTime(raw.version, 0) || 0
  if (version > STORE_VERSION) {
    // Newer schema: keep it read-only, but sanitise for display so the UI
    // never indexes a missing tagIds/notes array. Nothing is written back.
    var display = sanitizeData(raw, Date.now())
    return {
      ok: true,
      data: display.data,
      changed: false,
      version: version,
      error: "future"
    }
  }
  var result = sanitizeData(raw, Date.now())
  return { ok: true, data: result.data, changed: result.changed, version: version || STORE_VERSION, error: "" }
}

// "#Nákup" in a task title becomes a tag. Trailing punctuation that belongs to
// the sentence is not part of the tag name.
function parseTaskInput(raw) {
  var names = []
  var seen = {}
  var source = clampBlock(raw, LIMITS.taskTitle + 600)
  var title = source.replace(/(^|\s)#([^\s#]+)/g, function(match, lead, token) {
    var name = token.replace(/[.,;:!?)\]}"'»]+$/g, "")
    var folded = foldName(name)
    if (folded && !seen[folded]) {
      seen[folded] = true
      names.push(clampText(name, LIMITS.tagName))
    }
    return " "
  })
  title = clampText(title, LIMITS.taskTitle)
  return { title: title, tagNames: names }
}

function addTask(data, input, selectedTagId, now, id) {
  var parsed = parseTaskInput(input)
  if (!parsed.title) return { data: data, error: "empty" }

  var next = cloneData(data)
  var tagIds = []
  var addedTags = []

  for (var i = 0; i < parsed.tagNames.length && tagIds.length < LIMITS.tagsPerTask; i++) {
    var tag = findTagByName(next, parsed.tagNames[i])
    if (!tag) {
      if (next.tags.length >= LIMITS.tags) continue
      tag = { id: uid("g", now, (i + 1) / 97), name: parsed.tagNames[i], createdAt: asTime(now, Date.now()) }
      next.tags.push(tag)
      addedTags.push(tag)
    }
    var known = false
    for (var k = 0; k < tagIds.length; k++) if (tagIds[k] === tag.id) known = true
    if (!known) tagIds.push(tag.id)
  }

  var selected = findTag(next, selectedTagId)
  if (selected) {
    var present = false
    for (var s = 0; s < tagIds.length; s++) if (tagIds[s] === selected.id) present = true
    if (!present && tagIds.length < LIMITS.tagsPerTask) tagIds.push(selected.id)
  }

  if (next.tasks.length >= LIMITS.tasks) return { data: data, error: "limit" }

  var time = asTime(now, Date.now())
  var task = {
    id: cleanId(id) || uid("t", time),
    title: parsed.title,
    completed: false,
    tagIds: tagIds,
    createdAt: time,
    updatedAt: time,
    completedAt: null
  }
  next.tasks.unshift(task)
  return { data: next, task: task, addedTags: addedTags, error: "" }
}

function findTask(data, id) {
  var tasks = data && Array.isArray(data.tasks) ? data.tasks : []
  for (var i = 0; i < tasks.length; i++) if (tasks[i].id === id) return tasks[i]
  return null
}

function updateTask(data, id, patch, now) {
  var next = cloneData(data)
  var task = findTask(next, id)
  if (!task) return { data: data, error: "missing" }
  var source = isObject(patch) ? patch : {}

  if (source.title !== undefined) {
    var title = clampText(source.title, LIMITS.taskTitle)
    if (!title) return { data: data, error: "empty" }
    task.title = title
  }
  if (source.tagIds !== undefined) {
    var tagIds = []
    var rawIds = Array.isArray(source.tagIds) ? source.tagIds : []
    for (var i = 0; i < rawIds.length && tagIds.length < LIMITS.tagsPerTask; i++) {
      var tagId = asString(rawIds[i])
      if (!findTag(next, tagId)) continue
      var seen = false
      for (var j = 0; j < tagIds.length; j++) if (tagIds[j] === tagId) seen = true
      if (!seen) tagIds.push(tagId)
    }
    task.tagIds = tagIds
  }
  task.updatedAt = asTime(now, Date.now())
  return { data: next, error: "" }
}

function toggleTask(data, id, now) {
  var next = cloneData(data)
  var task = findTask(next, id)
  if (!task) return { data: data, error: "missing" }
  var time = asTime(now, Date.now())
  task.completed = !task.completed
  task.completedAt = task.completed ? time : null
  task.updatedAt = time
  return { data: next, task: task, error: "" }
}

function deleteTask(data, id) {
  var next = cloneData(data)
  var tasks = []
  var found = false
  for (var i = 0; i < next.tasks.length; i++) {
    if (next.tasks[i].id === id) found = true
    else tasks.push(next.tasks[i])
  }
  if (!found) return { data: data, error: "missing" }
  next.tasks = tasks
  return { data: next, error: "" }
}

function tagMatches(task, filterId) {
  if (filterId === FILTER_ALL || filterId === "" || filterId === undefined) return true
  if (filterId === FILTER_UNTAGGED) return task.tagIds.length === 0
  for (var i = 0; i < task.tagIds.length; i++) if (task.tagIds[i] === filterId) return true
  return false
}

function taskMatchesQuery(data, task, query) {
  var q = foldName(query)
  if (!q) return true
  if (foldName(task.title).indexOf(q) !== -1) return true
  for (var i = 0; i < task.tagIds.length; i++) {
    var tag = findTag(data, task.tagIds[i])
    if (tag && foldName(tag.name).indexOf(q) !== -1) return true
  }
  return false
}

function sortTasks(tasks, field) {
  var copy = tasks.slice()
  copy.sort(function(a, b) {
    var av = Number(a[field]) || 0
    var bv = Number(b[field]) || 0
    if (av !== bv) return bv - av
    return asString(a.id) < asString(b.id) ? -1 : 1
  })
  return copy
}

function filterTasks(data, filterId, query, completed) {
  var tasks = data && Array.isArray(data.tasks) ? data.tasks : []
  var out = []
  for (var i = 0; i < tasks.length; i++) {
    if (tasks[i].completed !== completed) continue
    if (!tagMatches(tasks[i], filterId)) continue
    if (!taskMatchesQuery(data, tasks[i], query)) continue
    out.push(tasks[i])
  }
  return sortTasks(out, completed ? "completedAt" : "createdAt")
}

function activeTasks(data, filterId, query) {
  return filterTasks(data, filterId, query, false)
}

function completedTasks(data, filterId, query) {
  return filterTasks(data, filterId, query, true)
}

function countActive(data, filterId) {
  var tasks = data && Array.isArray(data.tasks) ? data.tasks : []
  var n = 0
  for (var i = 0; i < tasks.length; i++) {
    if (!tasks[i].completed && tagMatches(tasks[i], filterId)) n++
  }
  return n
}

// { all, untagged, byId: { tagId: count } }, completed tasks excluded.
function tagCounts(data) {
  var counts = { all: 0, untagged: 0, byId: {} }
  var tags = data && Array.isArray(data.tags) ? data.tags : []
  for (var t = 0; t < tags.length; t++) counts.byId[tags[t].id] = 0
  var tasks = data && Array.isArray(data.tasks) ? data.tasks : []
  for (var i = 0; i < tasks.length; i++) {
    if (tasks[i].completed) continue
    counts.all++
    if (tasks[i].tagIds.length === 0) counts.untagged++
    for (var j = 0; j < tasks[i].tagIds.length; j++) {
      var id = tasks[i].tagIds[j]
      if (counts.byId[id] !== undefined) counts.byId[id]++
    }
  }
  return counts
}

// ---- Notes ----------------------------------------------------------------

function findNote(data, id) {
  var notes = data && Array.isArray(data.notes) ? data.notes : []
  for (var i = 0; i < notes.length; i++) if (notes[i].id === id) return notes[i]
  return null
}

function sortNotes(notes) {
  var copy = (Array.isArray(notes) ? notes : []).slice()
  copy.sort(function(a, b) {
    var av = Number(a.updatedAt) || 0
    var bv = Number(b.updatedAt) || 0
    if (av !== bv) return bv - av
    return asString(a.id) < asString(b.id) ? -1 : 1
  })
  return copy
}

function addNote(data, now, id, title) {
  var next = cloneData(data)
  if (next.notes.length >= LIMITS.notes) return { data: data, error: "limit" }
  var time = asTime(now, Date.now())
  var note = {
    id: cleanId(id) || uid("n", time),
    title: clampText(title, LIMITS.noteTitle),
    content: "",
    createdAt: time,
    updatedAt: time
  }
  next.notes.unshift(note)
  return { data: next, note: note, error: "" }
}

function updateNote(data, id, patch, now) {
  var next = cloneData(data)
  var note = findNote(next, id)
  if (!note) return { data: data, error: "missing" }
  var source = isObject(patch) ? patch : {}
  if (source.title !== undefined) note.title = clampText(source.title, LIMITS.noteTitle)
  if (source.content !== undefined) {
    if (asString(source.content).length > LIMITS.noteContent) return { data: data, error: "tooLong" }
    note.content = clampBlock(source.content, LIMITS.noteContent)
  }
  note.updatedAt = asTime(now, Date.now())
  return { data: next, note: note, error: "" }
}

function deleteNote(data, id) {
  var next = cloneData(data)
  var notes = []
  var found = false
  for (var i = 0; i < next.notes.length; i++) {
    if (next.notes[i].id === id) found = true
    else notes.push(next.notes[i])
  }
  if (!found) return { data: data, error: "missing" }
  next.notes = notes
  return { data: next, error: "" }
}

// ---- UI state -------------------------------------------------------------

function sanitizeUi(raw, data) {
  var src = isObject(raw) ? raw : {}
  var ui = emptyUi()
  ui.activeTab = src.activeTab === TAB_NOTES ? TAB_NOTES : TAB_TASKS
  var selectedTagId = asString(src.selectedTagId)
  if (selectedTagId === FILTER_ALL || selectedTagId === FILTER_UNTAGGED) ui.selectedTagId = selectedTagId
  else if (findTag(data, selectedTagId)) ui.selectedTagId = selectedTagId
  var selectedNoteId = asString(src.selectedNoteId)
  if (findNote(data, selectedNoteId)) ui.selectedNoteId = selectedNoteId
  else {
    var notes = sortNotes(data ? data.notes : [])
    ui.selectedNoteId = notes.length > 0 ? notes[0].id : ""
  }
  ui.showCompleted = asBool(src.showCompleted)
  ui.editorExpanded = asBool(src.editorExpanded)
  return ui
}

function parseUi(text, data) {
  var source = asString(text)
  if (source.trim() === "") return { ui: sanitizeUi({}, data), changed: false }
  var raw
  try {
    raw = JSON.parse(source)
  } catch (error) {
    return { ui: sanitizeUi({}, data), changed: false }
  }
  if (!isObject(raw)) return { ui: sanitizeUi({}, data), changed: false }
  var ui = sanitizeUi(raw, data)
  var changed = false
  try {
    changed = JSON.stringify(ui) !== JSON.stringify(raw)
  } catch (error) {
    changed = true
  }
  return { ui: ui, changed: changed }
}

// ---- Display helpers ------------------------------------------------------

function sameDay(a, b) {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
}

// Returns a translation bucket: none | now | time | yesterday | date.
// Formatting itself happens in QML so it follows the Omarchy language.
function relativeTime(ms, now) {
  var t = Number(ms)
  if (!isFinite(t) || t <= 0) return { kind: "none" }
  var then = new Date(t)
  var current = new Date(now === undefined ? Date.now() : Number(now))
  if (sameDay(then, current)) {
    if (current.getTime() - t < 60000) return { kind: "now", ts: t }
    return { kind: "time", ts: t }
  }
  var yesterday = new Date(current.getTime())
  yesterday.setDate(yesterday.getDate() - 1)
  if (sameDay(then, yesterday)) return { kind: "yesterday", ts: t }
  return { kind: "date", ts: t }
}

// ---- Formatting helpers ---------------------------------------------------
// The editor is plain text, so the toolbar wraps a selection in Markdown
// syntax. These return the new text plus the selection to restore, which is
// all a TextArea needs and all a test needs to check.

function wrapSelection(text, start, end, prefix, suffix, placeholder) {
  var s = asString(text)
  var a = Math.max(0, Math.min(Number(start) || 0, s.length))
  var b = Math.max(a, Math.min(Number(end) || a, s.length))
  var selected = s.slice(a, b)
  if (!selected) selected = asString(placeholder)
  var next = s.slice(0, a) + asString(prefix) + selected + asString(suffix) + s.slice(b)
  return {
    text: next,
    selStart: a + asString(prefix).length,
    selEnd: a + asString(prefix).length + selected.length
  }
}

// Expand the selection to whole lines so a bullet list applies per line.
function lineRange(text, start, end) {
  var s = asString(text)
  var a = Math.max(0, Math.min(Number(start) || 0, s.length))
  var b = Math.max(a, Math.min(Number(end) || a, s.length))
  var from = s.lastIndexOf("\n", Math.max(0, a - 1)) + 1
  var to = s.indexOf("\n", b)
  return { start: from, end: to === -1 ? s.length : to }
}

// buildPrefix(index) -> "- " for bullets, (i + 1) + ". " for numbered lists.
function prefixLines(text, start, end, buildPrefix) {
  var s = asString(text)
  var range = lineRange(s, start, end)
  var lines = s.slice(range.start, range.end).split("\n")
  for (var i = 0; i < lines.length; i++) lines[i] = asString(buildPrefix(i)) + lines[i]
  var block = lines.join("\n")
  var next = s.slice(0, range.start) + block + s.slice(range.end)
  return { text: next, selStart: range.start, selEnd: range.start + block.length }
}

if (typeof module !== "undefined") {
  module.exports = {
    STORE_VERSION: STORE_VERSION,
    UI_VERSION: UI_VERSION,
    TAB_TASKS: TAB_TASKS,
    TAB_NOTES: TAB_NOTES,
    FILTER_ALL: FILTER_ALL,
    FILTER_UNTAGGED: FILTER_UNTAGGED,
    LIMITS: LIMITS,
    isObject: isObject,
    clampText: clampText,
    clampBlock: clampBlock,
    foldName: foldName,
    uid: uid,
    defaultDataDir: defaultDataDir,
    emptyData: emptyData,
    emptyUi: emptyUi,
    cloneData: cloneData,
    serialize: serialize,
    sanitizeData: sanitizeData,
    parseData: parseData,
    parseTaskInput: parseTaskInput,
    findTag: findTag,
    findTagByName: findTagByName,
    addTag: addTag,
    renameTag: renameTag,
    deleteTag: deleteTag,
    addTask: addTask,
    findTask: findTask,
    updateTask: updateTask,
    toggleTask: toggleTask,
    deleteTask: deleteTask,
    tagMatches: tagMatches,
    activeTasks: activeTasks,
    completedTasks: completedTasks,
    countActive: countActive,
    tagCounts: tagCounts,
    findNote: findNote,
    sortNotes: sortNotes,
    addNote: addNote,
    updateNote: updateNote,
    deleteNote: deleteNote,
    sanitizeUi: sanitizeUi,
    parseUi: parseUi,
    relativeTime: relativeTime,
    wrapSelection: wrapSelection,
    lineRange: lineRange,
    prefixLines: prefixLines
  }
}
