form.manager = (o = {}) ->
  # widgets
  @_ws =
    w: {} # path to Widget
    p: new WeakMap! # widget to Path
    s: {} # path to status ( as cache )
    l: {} # path to widget change Listener function
  @_disabled = false
  @_evthdr = {}
  @_status = 1
  @_mode = \edit
  @_mod = {}
  @_check-debounced = debounce 10, (...args) ~> @_check.apply @, args
  @_restatus-debounced = debounce 10, (...args) ~> @_restatus.apply @, args
  @

## widget def
# - path(): get path ( position in json tree, such as: a.b.c )
# - on
#   - change
form.manager.prototype = Object.create(Object.prototype) <<< do
  on: (n, cb) -> (if Array.isArray(n) => n else [n]).map (n) ~> @_evthdr.[][n].push cb
  # deprecated: use `conditor` instead.
  condition: -> @_cond or= new form.condctrl manager: @
  # conditional states of widgets under this manager, including ones in nested widgets. see `form.conditor`.
  conditor: -> @_conditor or= new form.conditor manager: @
  disabled: -> !!@_disabled
  disable: -> @_disabled = if it? => !!it else true
  fire: (n, ...v) -> for cb in (@_evthdr[n] or []) => cb.apply @, v
  # add(o): add an widget or a list of widgets. o:
  #  - list
  #  - {widget, path}
  add: (o) ->
    if Array.isArray(o) => return o.map ~> @add it
    [w,p] = [o.widget, o.path]
    if @_ws.p.get w => return
    @_ws.w[p] = w
    @_ws.p.set w, p
    @_ws.l[p] = {}
    @_ws.s[p] = w.status!
    w.mode @_mode
    w.on \meta, (
      @_ws.l[p].m = (v) ~>
        @fire \meta, {widget: w, path: p, meta: v}
    )
    w.on \change, (
      @_ws.l[p].c = (v) ~>
        @fire \change, {widget: w, path: p, value: v}
    )
    w.on \status, (
      @_ws.l[p].s = (s) ~>
        @_ws.s[p] = s
        if @_ws.w[p]._meta.disabled => return
        @fire \status, {widget: w, path: p, status: s}
        @_restatus-debounced!
    )

  # remove(o): remove an widget or a list of widgets. o:
  #  - list
  #  - {path}
  remove: (o) ->
    if Array.isArray(o) => return o.map ~> @remove it
    if !(ws = @_ws.w[o.path]) => return
    ws.off \meta, @_ws.l[o.path].m
    ws.off \change, @_ws.l[o.path].c
    ws.off \status, @_ws.l[o.path].s
    @_ws.p.delete ws
    delete @_ws.w[o.path]
    delete @_ws.l[o.path]

  widgets: -> {} <<< (@_ws.w or {})
  widget: (p) -> @_ws.w[p]

  content: (p) -> if @_ws.w[p] => that.content! else null

  status: -> @_status
  progress: ({_recurred = false} = {}) ->
    ret = total: 0, invalid: 0, done: 0
    list = [{k,s} for k,s of @_ws.s].filter ~>
      @_ws.w[it.k] and  @_ws.w[it.k]._meta and !@_ws.w[it.k]._meta.disabled
    list.for-each (o) ~>
      w = @_ws.w[o.k]
      # `w.manager!` gets all managers under this manager
      # thus we only check progress in them if this progress is not a recursive call.
      if !_recurred and (ms = w.manager!).length =>
        ms = ms.filter(->!it.disabled!).filter (m) ->
          p = m.progress {_recurred: true}
          ret.total += p.total
          ret.invalid += p.invalid
          ret.done += p.done
          return !!p.invalid
        if ms.length => return
      # this design above (return if any manager contains failed fields ) skip any nested widget
      # that contains error, which may provide better progress information,
      # however this makes total amount vary.
      ret.total += 1
      e = w.errors!
      if e.length == 1 and e.0 == \nested => return
      if o.s? and o.s == 2 => ret.invalid += 1
      if o.s? and o.s == 0 => ret.done += 1
    ret.percent = if !ret.total => 1 else (ret.done / ( ret.total or 1))
    return ret

  # returns all currently invalid (status=2) non-disabled leaf widgets,
  # using the same traversal logic as progress! so container/leaf hierarchy is handled correctly.
  # intended for rebuilding invalid lists without a force-validate.
  invalid-widgets: ->
    ret = []
    list = [{k,s} for k,s of @_ws.s].filter ~>
      @_ws.w[it.k] and @_ws.w[it.k]._meta and !@_ws.w[it.k]._meta.disabled
    list.for-each (o) ~>
      w = @_ws.w[o.k]
      if (ms = w.manager!).length =>
        ms.filter(->!it.disabled!).for-each (m) ->
          ret ++= m.invalid-widgets!
        # also capture container's own errors beyond child propagation (e.g. list-mode terms)
        e = w.errors!
        if o.s? and o.s == 2 and !(e.length == 1 and e.0 == \nested) =>
          ret.push {widget: w, path: o.k, status: 2}
        return
      e = w.errors!
      if e.length == 1 and e.0 == \nested => return
      if o.s? and o.s == 2 => ret.push {widget: w, path: o.k, status: 2}
    ret

  _restatus: ->
    os = @_status
    delete @_status
    ret = [{k,v} for k,v of @_ws.w]
      .filter ({k,v}) ~>!v._meta.disabled
      .map ({k,v})~>
        s = @_ws.s[k]
        if !s? => return true
        if s == 0 => return false
        if s == 1 and !v._meta.is-required => return false
        return true
      .filter(->it)
      .length
    @_status = if ret => 1 else 0
    if os != @_status => @fire \readystatechange, @_status == 0

  # o:
  #  - a list of below
  #  - a single object of { widget, path, now(TBD) }
  #  - null: check all
  check: (o, opt) ->
    if typeof(opt) != \object => opt = {now: opt}
    Promise.resolve!
      .then ~>
        if !o =>
          return @check(
            [{widget: w, path: p} for p,w of @_ws.w]
              .filter ({widget}) ->
                if widget._meta.disabled => return false
                # we can tune range of widgets to check even if check all is requested.
                # e.g., set `opt.skipEmpty` to true instruct it to check widgets
                # only if they are not empty or has status 2
                return if !opt.skip-empty => true
                else !widget.is-empty! or widget.status! == 2
            opt
          )
        @[]check-list ++= (if Array.isArray(o) => o else [o])
        return if opt.now => @_check(null, opt) else @_check-debounced(null, opt)
      .then ~> @_restatus!; it

  _check: (o, opt = {}) ->
    if !o =>
      list = (@check-list or [])
      @check-list = []
      return @_check list, opt
    if Array.isArray(o) =>
      return Promise
        .all(o.map ~> @_check it, opt)
        .then -> it.filter(->it)
    return new Promise (res, rej) ~>
      # TBD _now = o.now is defined in spec yet we seem never use it.
      [w, p, _now] = [o.widget, o.path, o.now]
      if !(w and p) => return res!
      if !w and !(w = @_ws.w[p]) => return res!
      if !p => p = @_ws.p[w]
      w.validate opt{force, init, skip-empty}
        .then ~>
          os = @_ws.s[p]
          @_ws.s[p] = w.status!
          if os != @_ws.s[p] => @fire \status, {path: p, widget: w, status: @_ws.s[p]}
          @_ws.s[p]
        .then ~> if @_ws.s[p] == 2 => res {widget: w, path: p, status: @_ws.s[p]} else res!

  # return a FormData with all fields flattened by its path as form data field name.
  form-data: ->
    fd = new FormData!
    for p,w of @_ws.w =>
      if w._meta.disabled => continue
      val = w.value!
      # if we omit the (), else will not be executed when !v.files. so keep it here.
      if Array.isArray(v) => (for i from 0 til v.length => fd.append "#p[]", v[i])
      else fd.append p, val
    return fd

  # NOTE: in order to perform synchronous data analysis, value update here must be done synchrnously.
  # however, it still returns a Promise which resolve after validation is done.
  value: (v, opt = {}) ->
    # TODO decompose p and fill ret with given hierarchy
    if !arguments.length =>
      ret = {}
      for p,w of @_ws.w => if !(opt.partial and w._meta.disabled) => ret[p] = w.value!
      return ret
    # dup v to prevent internal change pollutes host object.
    v = if v? => JSON.parse(JSON.stringify(v)) else {}
    # even if v[p] is "", 0 or event undefined, we should still update them
    # since user may explicitly enter this value in order to overwrite previous value.
    # we by default iterate through all widgets for values even if it's undefined
    # since we don't know if some value are skipped intentionally or accenditally
    # however, user can enforce a partial update by setting opt.partial to true.
    # NOTE use try / catch instead of Promise to guarantee synchronously data update
    try
      ps = for p, w of @_ws.w
        # even if w is disabled, we should still set its value
        # since it may just be disabled temporarily.
        if !v.hasOwnProperty(p) and opt.partial => continue
        # value in widget should also guarantee synchronous data update.
        w.value v[p], opt
      return Promise.all ps
    catch e
      return Promise.reject e

  mode: (m) ->
    if !(m?) => return @_mode
    <~ Promise.resolve!then _
    if !(m in <[edit view config]>) => return Promise.reject(new Error! <<< {name: \lderror, id: 1015})
    if @_mode == m => return
    @_mode = m
    @fire \mode, m
    # we used to filter widgets by disabled status, but this shouldn't be done,
    # because disabled widgets may be enabled later, and we should still apply mode to them.
    Promise.all [w for p, w of @_ws.w].map((w)->w.mode m)

  order: ->
    node-idx = (r, n, opt) ->
      opt.idx++
      if r == n => return true
      if !(r and r.childNodes) => return
      for i from 0 til r.childNodes.length
        v = node-idx r.childNodes[i], n, opt
        if v => return true
      return
    _ = (m, obj) ->
      ws = m._ws.w
      for k,v of ws =>
        ms = v.manager! or []
        if ms.length =>
          child = {}
          ms.map (m) -> _ m, child
        else child = null
        opt = {idx: 0}
        node-idx document.body, v._root, opt
        obj[k] =
          title: v._meta.title
          idx: opt.idx
          child: child
          meta: v.serialize!
    _ @, obj = {}
    return obj

  export: ->
    # sort-key: rank in DOM order instead of absolute DOM index, so it's comparable across records.
    attached = (w) -> w._root and w._root.isConnected
    ws = [{k, v} for k,v of @_ws.w]
    ws.sort (a, b) ->
      [ra, rb] = [attached(a.v), attached(b.v)]
      if !(ra and rb) => return if ra => -1 else if rb => 1 else 0
      if a.v._root == b.v._root => return 0
      if a.v._root.compareDocumentPosition(b.v._root) .&. Node.DOCUMENT_POSITION_FOLLOWING => -1 else 1
    cols = []
    for {k, v}, rank in ws =>
      cols ++= v.export!map (col) ->
        col.sort-key = [rank] ++ col.sort-key
        col.uid      = if col.uid => "#{k}|#{col.uid}" else k
        col
    cols.sort (a, b) -> form.utils.lex-compare a.sort-key, b.sort-key

  exportable: -> [v for k,v of @_ws.w].every -> it.exportable!

  # 2: columns come with `path` for multi-level headers. absent in older versions.
  export-version: 2

  # wait until widgets finish applying values set previously, e.g., nest entries being created.
  settle: -> Promise.all [v.settle! for k,v of @_ws.w]

  manager: (opt) ->
    ret = []
    for k,s of @_ws.s =>
      if !(@_ws.w[k] and @_ws.w[k]._meta and !@_ws.w[k]._meta.disabled) => continue
      if !(w = @widget k) => continue
      if !(mgrs = w.manager(opt) or []).length => continue
      ret ++= mgrs
    if @disabled! => ret.map -> it.disable!
    return ret

  # resolve(path): traverse path and return matching widget(s).
  # returns Array<widget>. supports fan-out for container widgets (e.g. nest in list mode).
  # segments may be selectors ( see `form.conditor.is-selector` ); here: `*`, `#<key>` and `[tag~=<tag>]`.
  resolve: (path) ->
    if !path or !path.length => return []
    [head, ...tail] = path
    ws = if form.conditor.is-selector(head) => @_select head else if @_ws.w[head] => [that] else []
    if !tail.length => return ws
    ws.map(-> it.resolve tail).reduce(((a, b) -> a ++ b), [])

  _select: (s) ->
    if s == \* => return [v for k,v of @_ws.w]
    if typeof(s) != \string => return []
    if (m = /^#(.+)$/.exec s) => return if @_ws.w[m.1] => [that] else []
    if (m = /^\[tag~=["']?([^"'\]]+)["']?\]$/.exec s) =>
      return [v for k,v of @_ws.w].filter -> m.1 in (it._meta.tag or [])
    []

  # paths(path): return available next-segment options after the given path prefix.
  # returns Array<{id, name}>, for use in form builder UI autocomplete.
  paths: (path) ->
    if !path or !path.length =>
      return [{id: k, name: (v._meta.title or k)} for k, v of @_ws.w]
    [head, ...tail] = path
    w = @_ws.w[head]
    if !w => return []
    w.paths tail
