# Quick Note

Notes and tagged tasks in a keyboard-driven popup on the Omarchy bar. The widget shows how many tasks are still open. Everything stays on this machine: the plugin makes no network requests, starts no services, and needs no extra packages.

The interface follows the language chosen in Omarchy. English and Czech ship with the plugin; any other language falls back to English.

## Install

```sh
omarchy plugin add https://github.com/Morganczech/omarchy-quicknote.git --enable
```

That clones the plugin to `~/.config/omarchy/plugins/gruut.quicknote`, checks the manifest, and places the widget on the bar. On an interactive install, Omarchy asks which section to use. The default is the right side.

Installing does not change Hyprland keybindings. Omarchy will warn that a plugin runs as unsandboxed code inside the shell; read the repository before you enable it.

To put it on the bar later:

```sh
omarchy plugin enable gruut.quicknote --section right
```

## Usage

Left-click the bar button to open or close the popup. Right-click opens it on the Tasks tab. Escape, a click outside the popup, or the close button dismisses it. The same toggle works from a terminal:

```sh
omarchy-shell shell toggle gruut.quicknote
```

The header shows **Super+N** and, beside it, the plugin version from `manifest.json`. The plugin does not register that key. Bind it yourself if you want it; see [Configure](#configure).

### Tasks

Type a task and press Enter, or use Add. A `#tag` in the text assigns that tag, creating it when it does not exist yet, and the tag token is removed from the title. The tag menu beside the field assigns the selected tag as well. Trailing punctuation after a tag name stays out of the tag.

The sidebar filters by all tasks, tasks with no tag, or one tag. Manage tags adds, renames, and deletes tags. Deleting a tag leaves its tasks in place and only removes that tag from them. The search field matches task titles and tag names, and ignores accents.

Up and Down move through the open tasks. Enter and Space mark the selected task done or open again. Delete asks before removing it. Each row can also be completed, renamed, retagged, or deleted with the pointer. Completed tasks stay hidden until you show them.

### Notes

The Notes tab lists notes with the most recently edited one first. A note has a title and a body, and it saves shortly after you stop typing. Closing the popup saves immediately. The status line reports saving, saved, or a failed save.

The formatting buttons insert plain-text markers. The editor shows those markers as typed; it does not render them.

| Marker | Meaning |
| --- | --- |
| `**text**` | Bold |
| `*text*` | Italic |
| `++text++` | Underline |
| `- item` | Bullet list |
| `1. item` | Numbered list |
| `` `code` `` | Inline code |
| A fenced block | Code block |

Expanding the editor hides the sidebar. Deleting a note asks for confirmation first.

## Shortcuts

Super+N works after the binding in [Configure](#configure). The other keys work inside the open popup.

| Key | Where | Action |
| --- | --- | --- |
| Super+N | Anywhere | Open or close the popup, once bound |
| Left click | Bar button | Open or close the popup |
| Right click | Bar button | Open the Tasks tab |
| Escape | Popup | Close it |
| Escape | Search field or task field | Clear that field |
| Escape | Note title | Move into the note body |
| Enter | Task field | Add the task |
| Up / Down | Task list | Move the selection |
| Enter, Space | Task list | Toggle completion |
| Delete | Task list | Ask to delete the task |
| Enter | Note title | Move into the note body |
| Ctrl+B | Note body | Bold |
| Ctrl+I | Note body | Italic |
| Ctrl+U | Note body | Underline |

### Limits

A task title can be 500 characters and a tag name 60. One task holds up to 20 tags. The store keeps up to 2,000 tasks, 200 tags, and 500 notes. A note title can be 200 characters and a note body 256 KB.

## Configure

Move the widget:

```sh
omarchy bar move gruut.quicknote --section right
```

Sections are `left`, `centerBegin`, `center`, `centerEnd`, `tray`, and `right`.

By default the bar shows an icon, the label, and the number of open tasks. On a vertical bar it already shows only the icon and the count. The same compact label can be turned on for a horizontal bar. The value has to be JSON, because a plain `true` would be stored as text and ignored:

```sh
omarchy bar set gruut.quicknote compactBar true --json
omarchy bar set gruut.quicknote compactBar false --json
```

### Optional Super+N binding

Super+N is free in the default Omarchy bindings. Super+Shift+N opens the editor, and Super+Ctrl+N opens the network panel. To open this popup with Super+N, add this to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + N", "Notes and tasks", { panel = "gruut.quicknote" })
```

Hyprland reloads the file on save. Remove the shortcut by deleting that line.

## Data

Notes, tasks, and tags are stored under `$XDG_DATA_HOME/gruut.quicknote`, which is `~/.local/share/gruut.quicknote` when `XDG_DATA_HOME` is unset.

| File | Contents |
| --- | --- |
| `store.json` | Tasks, tags, and notes |
| `state.json` | Last tab, tag filter, open note, whether completed tasks are visible, and whether the editor is expanded |

Both files are written atomically. Updating or removing the plugin leaves them in place.

If `store.json` cannot be parsed, the plugin copies it aside as `store.json.corrupt-…` and starts empty. If the file was written by a newer version of the plugin, the popup opens read-only and says so. A file that cannot be read because of permissions stays unread, and the popup reports that too.

## Remove

Take the widget off the bar and keep the checkout:

```sh
omarchy plugin disable gruut.quicknote
```

Remove the plugin:

```sh
omarchy plugin remove gruut.quicknote
```

That disables the widget and deletes `~/.config/omarchy/plugins/gruut.quicknote`. It does not delete your notes. To delete those as well:

```sh
rm -rf "${XDG_DATA_HOME:-$HOME/.local/share}/gruut.quicknote"
```

If you added the Super+N binding, delete that line from `~/.config/hypr/bindings.lua` too.

Bring a later revision in with:

```sh
omarchy plugin update gruut.quicknote
```

Omarchy shows the diff and keeps the previous checkout if the new one fails validation. Your notes stay in the data directory.

## Dependencies

None at runtime. The plugin does not install packages, run an installer, call sudo, talk to the network, or start a background service.

Node.js is only for the model tests:

```sh
node tests/model.test.js
```

## License

MIT. See [LICENSE](LICENSE).
