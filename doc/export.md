# Export

`@plotdb/form` provides export functionality to convert form data into structured formats suitable for spreadsheets and other tabular outputs.


## Concepts

### Flat Column Format

The canonical intermediate export format. Each record (e.g. a submitted form) is represented as an array of column objects:

```
[
  { uid, header, path, sort-key, value, placeholder }
  ...
]
```

Fields:
- `uid` - stable string identifier for this column, constructed from widget paths and entry indices. e.g. `"member|1|name"`. Used as the merge key across records.
- `header` - human-readable column title, joined from `path`. e.g. `"成員 / 第 1 筆 / 姓名"`. kept for single row headers.
- `path` - column title by levels, for multi-level headers. e.g. `["成員", "第 1 筆", "姓名"]`. ( since 0.4.0, see `manager.exportVersion` )
- `sort-key` - array of numbers for stable lexicographic ordering across nested levels. e.g. `[2, 0, 0]`
- `value` - cell content as string, converted from GWV via `form.value.toString`
- `placeholder` - optional. `true` for the empty column a list widget exports when it has no entry, so the group still shows up. dropped when merging if any record has columns under its path.


### Sort Key

Sort keys are hierarchical arrays built by prepending each level's rank - the position of a widget among widgets of the same manager, in DOM order:

```
root manager widget (rank=2)            → [2]
  nest widget, entry 0
    sub-widget (rank=0)                 → [2, 0, 0]
    sub-widget (rank=1)                 → [2, 0, 1]
  nest widget, entry 1
    sub-widget (rank=0)                 → [2, 1, 0]
root manager widget (rank=3)            → [3]
```

Lexicographic comparison guarantees that fields after a nest always sort after all entries of that nest, regardless of how many entries exist.

Rank, instead of absolute DOM index, is used so that sort keys depend only on form structure: absolute DOM index of a widget shifts with the amount of entries in preceding lists, which makes sort keys from different records incomparable when merging. Widgets not in document are ranked last.


### Export Flow

```
manager.value(data)              → load a record
manager.settle()                 → wait until widgets are ready ( e.g., nest entries are created )
manager.export()                 → flat column array (one record)
form.utils.merge-exports([...])  → { headers, paths, rows } (spreadsheet-ready)
```

`paths` can be turned into header rows with merged cells by `csv4xls.headerFromPaths` ( csv4xls >= 0.7.0 ).


### Path

`path` is built bottom-up. a widget returns levels inside itself only, and its own title is prepended by `widget.export`:

```
姓名 ( in an entry of nest 成員 )  mod.export → path []        widget.export → ["姓名"]
成員 ( nest, list mode )          mod.export → ["第 2 筆", "姓名"]  widget.export → ["成員", "第 2 筆", "姓名"]
```

- untitled widgets ( e.g., the root nest ) add no level.
- `meta.export` of a widget changes its level in exports only:
  - `header`: title used instead of `meta.title`.
  - `group`: string or array, levels prepended above it. e.g. two `姓名` widgets in a flat form, with `group: "主持人"` and `group: "聯絡人"` respectively.


## API

### `form.value.toString(v)`

Converts a Generic Widget Value (GWV, see `value.md`) to a plain string for use as a spreadsheet cell value.

Handles all standard GWV shapes:
- string → itself
- null / undefined → `''`
- `{ filename }` → `filename`
- `{ key, value }` → recurse on `value`
- `{ list, other }` → join list items and `other.text` if enabled
- `{ list }` → join list items recursively
- `{ v }` → recurse on `v`
- numbers, booleans → `"#v"`
- anything else → `JSON.stringify`

The `form.value` namespace is the intended scope for GWV-related utilities, providing a natural extension point for future operations (e.g. `form.value.toHTML`, `form.value.compare`).


### `manager.export()`

Returns a flat column array representing the current state of all widgets owned by this manager.

Behaviour:
- Iterates widgets in DOM order
- For each widget, calls `widget.export()` and prepends the widget's rank to `sort-key`, and its path key to `uid`
- Does **not** directly recurse into child managers; that is delegated to `widget.export()`
- Returns columns sorted by `sort-key`


### `manager.exportVersion`

`2` since 0.4.0: columns come with `path`. absent in older versions; callers ( e.g., a host page loading custom forms ) can check it, or check `path` of every column, before using multi-level headers.


### `widget.export()`

Returns a flat column array for this widget's contribution to the export.

Default implementation (fallback for widgets that do not define `mod.export`):
- Returns a single column using `form.value.toString(widget.value())` as the cell value
- `uid` is `""` (the manager prepends the widget's own path)
- `sort-key` is `[]` (the manager prepends the DOM index)
- `path` is `[]`, so the label below is the only level

For all widgets, columns from `mod.export` are then post-processed:
- label ( `meta.export.header`, or `widget._meta.title` followed by `(variant)` if `widget._meta.config.variant` is set ) and `meta.export.group` are prepended to `path`
- columns without `path` ( from widgets written before 0.4.0 ) use `[header]`, with `meta.export.group` prepended
- non-string `value` is converted by `form.value.toString`
- `header` is rebuilt from `path`, joined with ` / `

Widgets with child managers (e.g. `@makeform/nest`) **must** implement `mod.export` to expand their sub-fields. Without it, the entire nested GWV is collapsed into a single cell and sub-field ordering is lost.

Custom `mod.export` is responsible for:
- Calling child managers' `export()` for each entry
- Prepending entry index to `sort-key` (list mode)
- Constructing `uid` and relative `path` for each sub-column


### `form.utils.merge-exports(records)`

Merges an array of flat column arrays (one per record) into a spreadsheet-ready structure.

```
form.utils.merge-exports(records)
→ { headers: [string], paths: [[string]], rows: [[string]] }
```

- `headers` - ordered list of column header strings (union of all records' columns, sorted by sort-key)
- `paths` - `path` of each column, aligned to `headers`. leading levels shared by all columns are trimmed ( `form.utils.trim-paths` )
- `rows` - one array per record; values aligned to `headers`; missing columns filled with `''`

Steps:
1. Collect all unique `uid`s across all records
2. Drop placeholder columns covered by other columns ( `form.utils.drop-placeholders` ), then sort by the first-seen `sort-key` for each `uid`
3. For each record, map values by `uid`; fill `''` for absent columns


## Extension

To support export in a custom widget, implement `mod.export`:

```livescript
mod.export = ->
  # return flat column array
  # sort-key and uid here are relative (internal only)
  # the parent manager will prepend its own dom-idx and path key
  # path is relative: the widget title is prepended by widget.export.
  [{
    uid: "my-sub-field"
    path: ["My Sub Field"]
    sort-key: [0]
    value: @value!.sub   # GWV or string; converted by widget.export
  }]
```

For widgets with child managers (like nest), iterate each manager and prepend entry context:

```livescript
mod.export = ->
  cols = []
  child-managers.map (mgr, i) ->
    mgr.export!.map (col) ->
      col.sort-key = [i] ++ col.sort-key
      col.uid      = "#{i + 1}|#{col.uid}"
      col.path     = ["第 #{i + 1} 筆"] ++ (col.path or [col.header or ''])
    cols ++= that
  # no entry: an empty placeholder column, so the group still shows up.
  if !cols.length => cols = [{uid: "", path: [], sort-key: [], value: '', placeholder: true}]
  cols
```
