# Change Logs

## v0.4.1

 - fix bug: `widget.export` shows `[object Object]` in headers when the title ( or `meta.export.header` / `group` ) is an i18n object ( e.g., `{lngctx}` from composer ). converted by the widget's `hitf.totext` now


## v0.4.0

 - features:
   - export: columns come with `path` for multi-level headers; `merge-exports` returns `paths`.
     `mod.export` returns relative paths, and `widget.export` prepends the widget title.
   - `meta.export {header, group}`: header / grouping used in exports only. kept by `serialize` / `deserialize`.
   - export: `placeholder` columns for list widgets without entries; `form.utils.drop-placeholders`, `form.utils.trim-paths`.
   - `manager.exportVersion` ( `2` ) for callers to detect the new export.
   - `widget.export` converts non-string values from `mod.export` by `form.value.toString`.
 - bug fix:
   - `form.value.toString` throws on numbers / booleans ( `in` on non-object ), which fails the whole export.
 - doc: `doc/export.md` updated.


## v0.3.3

 - fix bug: default `content()` never unwraps `{v}` since it checks `v.hasOwnProperty(v)` instead of `hasOwnProperty('v')`


## v0.3.2

 - fix bug: `conditor` throws `TypeError: object null is not iterable` when a key changes more than once in the same tick
   ( e.g., widgets being filled on load ), since the second change also queues a microtask


## v0.3.1

 - `conditor`: disabled widgets are read as usual instead of as empty, so results depend on values only.
   rules relying on an upstream condition should state it explicitly, via `precond` or in `when`.


## v0.3.0

 - rewrite `conditor`: serializable rules with JSONLogic expressions ( `when` ) and paths with selectors ( `effect.targets` ).
   rules are re-evaluated only when values they read change. effects from all conditors on a widget are merged.
   see `doc/conditor/index.md`.
 - add `manager.conditor()`
 - `manager.resolve` supports selectors in path segments: `*`, `#<key>`, `[tag~=<tag>]`
 - deprecate `condctrl`. `manager.condition()` now creates it on first call.


## v0.2.5

 - fix bug: `manager.manager` throws ReferenceError since it uses undefined `it` instead of loop key
 - widget meta keeps `condition` and `tag` in `serialize` / `deserialize`, so condition evaluators
   ( e.g., `@makeform/nest` condctrl, which reads `meta.condition` / `meta.tag` ) get them from widgets


## v0.2.4

 - fix bug: `manager.export` uses absolute DOM index as sort-key, which shifts with amount of entries in preceding lists
   and leads to incorrect column order in `merge-exports`. use rank among sibling widgets in DOM order instead.
 - add `settle` api in manager and widget for waiting until values are fully applied
 - add `exportable` api in manager and widget for checking if `export` covers all content
 - widget.export: append variant to default header, since fields in different variants may share the same title


## v0.2.3

 - fix bug: size-limit ops function returns incorrect result
 - size-limit ops: use `max` with `size`/`val` as fallback for backward compatibility


## v0.2.2

 - fix bug: widget.value throws SyntaxError when clearing value (null/undefined) on widgets with `mod.value`


## v0.2.1

 - add `invalidWidgets` api to recursively list all current invalid widgets
 - upgrade dependencies
 - use `@plotdb/quill` to replace `quill`


## v0.2.0

 - fix typo in image opset
 - tweak file opset: update i18n and add min-size in size-limit op
 - add `paths` and `resolve` api
 - add experimental conditor module
 - upgrade dependencies
 - fix bug: child isn't reinitialized in manager.order api
 - support export api in manager and widget
 - support `mod.value` api
 - explicitly define the purpose of fromSource option in value api
 - widget.validate: lazy get of widget content to improve performance
 - widget.value: equality check in widget.validate use internal value.
 - add form.value.toString api for convert generic widget value to string
 - add additional utils api for merging exported json



## v0.1.3

 - upgrade dependencies
 - add `widgets` api in manager
 - tweak `condctrl` interface
 - add valspec and valdef support in widget
 - add choice opset for valspec @plotdb/form:valdef/choice
 - support id in term
 - support function-based meta in op
 - tweak length opset i18n


## v0.1.2

 - fix bug: `disabled`, `isRequired`, `readonly` may return undefined, causing issue for caller that need an explicit defined value.
 - disable widget manager if this widget is disabled.
   - update manager disable status also upon deserialize is called.
   - add dev note about manager disable status in widget doc
 - support disabling managers with `disabled()` and `disable()` api
   - disable nested managers if this manager is disabled.
   - check progress only on enabled managers.
 - progress return percent 1 if total = 0


## v0.1.1

 - fix bug: exception when setting value with `manager.value` if value is undefined.
 - support synchronously value update while still return Promise from validation in `value` API.
 - add `manager` API in manager to recursively get submanagers from widgets.


## v0.1.0

 - [breaking change] remove the `init` event inside deserialize; use `meta` with `init` option instead.
 - add `opset.list` api for listing available opsets
 - add experimental condctrl submodule
 - add depth option in manager api
 - add english translation for opset i18n object


## v0.0.68

 - add `order` api in form.manager for automatically determing field orders


## v0.0.67

 - add `isRequired` api in form.widget


## v0.0.66

 - fix bug: check `_meta` before using in progress
 

## v0.0.65

 - fix bug: check `_meta` before using in progress
 

## v0.0.64

 - fix bug: url op only supports 6 characters long top level domain
 

## v0.0.63

 - fix bug: recursive progress may count nested fields multiple times


## v0.0.62

 - update progress based on recursive manager hierarchy


## v0.0.61

 - fix bug: check term and fallback to `[]` in serialize if term is not available.


## v0.0.60

 - add `ctrl` for accessing custom api in widget


## v0.0.59

 - consider widget internal opset if available for term construction


## v0.0.58

 - support `readonly()` and `disabled()` in `form.widget` api


## v0.0.57

 - `value` of form manager now returns full data including disabled fields.
 - support `partial` option for retrieving value partially without disabled fields.


## v0.0.56

 - add `gte` op in length opset


## v0.0.55

 - fire `init` event when init or deserialize with `init` option.


## v0.0.54

 - fix bug: current formmgr mode doesn't affect newly added widgets
 - upgrade dependencies to fix vulnerabilities


## v0.0.53

 - fix bug: extension check error if filename is not provided


## v0.0.52

 - meta event should provide meta value in `meta` field instead of `value` field.
 - also provide `invalid` count in progress api
 - meta change event only fired if meta digest changes and is not a init call


## v0.0.51

 - fire meta event from manager triggered by widget.
 - upgrade dependencies


## v0.0.50

 - fix bug: set mode for all widgets without filtering out disabled widgets


## v0.0.49

 - extension op: trim input to acces configs with space like `jpg, jpeg`


## v0.0.48

 - make value still work for disabled widgets


## v0.0.47

 - remove unnecessary log


## v0.0.46

 - add opset `image` for checking image size / pixels


## v0.0.45

 - add opset for date with an op `age`


## v0.0.44

 - list opset: support checkbox / radio style content


## v0.0.43

 - length opset: add `range` op for limiting word length in a range.


## v0.0.42

 - support status 3 from custom `validate` which suppress checks but also not considered empty.
 - extend `check` api params in backward compatible fashion to support both boolean and object for configuration.
 - support `skipEmpty` option in `check`
 - pass `check` options into `validate`


## v0.0.41

 - don't validate terms of empty fields that are not required, otherwise they may become forced to be required.


## v0.0.40

 - support `simple-word` algorithm for counting string length in `length` opset. 


## v0.0.39

 - remove unwanted log


## v0.0.38

 - add opset for `list`. use the same code for list count in `list` and `file` opset.
 - check emptyness and terms even if validate function is provided in a widget.


## v0.0.37

 - add `count-min`, `count-max` and `count-range` file ops. deprecate `count-limit` file op.


## v0.0.36

 - support `disabled` flag in widget to indicate widgets to skip in manager.


## v0.0.35

 - fix bug: in manager, getting content for non-existent widgets causing exception


## v0.0.34

 - add `manager` api in mod for supporting recursive form manager


## v0.0.33

 - fix bug: remove widget in form manager use an incorrect object to invoke widget's off function


## v0.0.32

 - upgrade dependencies to fix vulnerabilities
 - fix bug: widget tries to clone `undefined` when firing change event.


## v0.0.31

 - support `url` op in string opset


## v0.0.30

 - fix bug: `manager._restatus` should consider widget status as `0` if it has status `1` and `isRequired` as false.
 - support option in `deserialize` to control `init` flag in subsequential calls to `validate` and `value`. 


## v0.0.29

 - fix bug: `check` should return a list instead of undefined
 - fix bug: `null` should also be treated as `empty`.


## v0.0.28

 - fix bug: extension matching should ignore case


## v0.0.27

 - fix bug: value in widget change event should be cloned, otherwise user can alter widget internal value.


## v0.0.26

 - fix bug: widget value call should return cloned value, and should also store cloned value.


## v0.0.25

 - fix bug: incorrect parameter value ( which should be opt ) passed to submod validator


## v0.0.24

 - support `defaultValue` in widget


## v0.0.23

 - add string `regex` op


## v0.0.22

 - add length `eq` op


## v0.0.21

 - fix bug: internal widget changes affect host object when setting value with `manager.value`.
 - add `isEqual` widget and widget mod api.


## v0.0.20

 - add `msg` field in term for showing error message
 - add `meta` event, fired when `meta` is modified.


## v0.0.19

 - provide `isEmpty(v)` api for accessing `mod.isEmpty`
 - accept param in `content(v)` so `content` can also be an utility function for value testing.


## v0.0.18

 - fix bug: validation sometimes fails due to object content returned for comparison.


## v0.0.17

 - fix bug: file opset validation failed due to illegal value in list
 - add a `content` api in both manager and widget for users to retrieve content defined by widget.
   - also rename `mod.value` to `mod.content` for consistency


## v0.0.16

 - check arguments.length instead of typeof(v) in widget.value to support setting undefined as value
 - add `partial` option to support manager value partially update
 - use `undefined` as initial value for widget
 - support `mod.value` for value parsing
 - change default check for emptiness from (!v) to either undefined or empty strgin ''


## v0.0.15

 - add file opset


## v0.0.14

 - use `isRequired` instead of `config.isRequired` since it's mandatory


## v0.0.13

 - bug fix: set mode failed


## v0.0.12

 - bug fix: setting manager mode doesn't always return a Promise.


## v0.0.11

 - bug fix: don't set value only if it's undefined


## v0.0.10

 - bug fix: `is-empty` of widget mod can't be executed correctly


## v0.0.9

 - bug fix: manager status isn't updated correctly due to status update logic incorrect


## v0.0.8

 - bug fix: race condition in value validation.
 - spec changes: `mode`, `value`, `deserialize` now return Promise, resolves when validation is finished.


## v0.0.7

 - bug fix: `manager.widget` doesn't work


## v0.0.6

 - bug fix: widget status change isn't logged in form manager.
 - bug fix: widget init status isn't logged in form manager.
 - bug fix: progress NaN when there is no widget.


## v0.0.5

 - bug fix: `check` is not finished immediately even if `now` is true
 - bug fix: set value may fail due to empty value provided
 - bug fix: `check` from `status` / `change` events of form.widget causes redundant validation.
 - bug fix: `change` event of form.widget isn't forwarded to form.manager correctly.
 - return invalid widgets from `check` call in ( if applicable, array of ) `{widget, path, status}` object.


## v0.0.4

 - add `root()` function to get root element of an widget


## v0.0.3

 - changes about `mode`:
   - add `mode` in `form.manager`
   - mode change triggers event `mode` with new mode value
   - redefine mode values to `edit`, `view` and `config`
   - update documentation

## v0.0.2

 - add `length` opset
 - add `is` in `number` opset
 - add `convert` in `number` opset
 - support ldform favor `status` and `off` ( removeListener )
 - support form.manager based on `ldform` logic
 - update documentation


## v0.0.1

 - initial release
