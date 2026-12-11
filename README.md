# Poznámky a úkoly

Plugin do panelu Omarchy pro úkoly se štítky a místní poznámky. Běží uvnitř Quickshellu, nepotřebuje síť a drží data jen na disku.

## Instalace

Složka pluginu musí být `~/.config/omarchy/plugins/gruut.quicknote`. Z adresáře projektu:

```sh
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/gruut.quicknote"
mkdir -p "$plugin_dir"
cp -a manifest.json qmldir LICENSE README.md BarWidget.qml Panel.qml Store.qml Model.js i18n views tests "$plugin_dir/"
# validate odmítá složku, která je jen symlink; kontroluje se skutečný adresář
omarchy plugin validate "$(realpath "$plugin_dir")"
omarchy-shell shell rescanPlugins
omarchy plugin enable gruut.quicknote --section right
```

`enable` zapíše widget do `~/.config/omarchy/shell.json`. Bez toho se plugin načte, ale na panelu není.

## Zkratka Super+N

V hlavičce okna je nápis Super+N. Globálně zkratka zaregistrovaná není. Ve výchozích bindách Omarchy volná je (`Super+Shift+N` je editor, `Super+Ctrl+N` je síť). Megamenu ji ale používá, dokud má jeho okno fokus, na novou poznámku. Globální bind by mu ji vzal.

Když ti to nevadí, do `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + N", "Poznámky a úkoly", "omarchy-shell shell toggle gruut.quicknote")
```

Stejný příkaz okno otevře a zavře i z terminálu.

## Ovládání

- Klik na tlačítko v panelu okno otevře nebo zavře. Pravý klik otevře úkoly.
- Escape a klik mimo okno ho zavře.
- Enter v poli úkolu úkol přidá. `#štítek` v textu štítek přiřadí, nebo založí, a z názvu zmizí.
- Šipky, Enter a mezerník v seznamu přepínají dokončení. Delete se ptá na smazání.
- V poznámce Ctrl+B, Ctrl+I a Ctrl+U vloží značky tučného textu, kurzívy a podtržení.

Formátování zůstává v prostém textu (`**tučně**`, `*kurzíva*`, `++podtržení++`, seznamy, `` `kód` ``). Editor značky nevykresluje. Text poznámky se nesmí dostat do rich textu, protože by se z něj dal načíst vzdálený obsah.

## Data

`~/.local/share/gruut.quicknote/store.json` jsou úkoly, štítky a poznámky. `state.json` je poslední záložka, filtr, poznámka, viditelnost dokončených a rozšířený editor. Obojí se zapisuje atomicky a při aktualizaci pluginu se nemaže. Poškozený `store.json` se odloží vedle jako `store.json.corrupt-…` a plugin začne prázdný.

Jazyk rozhraní sleduje jazyk Omarchy. Překlady jsou `i18n/en.json` a `i18n/cs.json`.

## Testy

```sh
node tests/model.test.js
```

## Licence

MIT. Viz [LICENSE](LICENSE).
