form.widget = (opt = {}) ->
  @_root = if typeof(opt.root) == \string => document.querySelector(opt.root) else opt.root
  @evt-handler = {}
  @mod = opt.mod or null
  @i18n = {}
  @_custom = {}
  @_status = 1
  @_meta = {config: {}, key: Math.random!toString(36)substring(2)}
  @_meta_dig = "" # for tracking meta change.
  @ <<< _value: undefined, _empty: true
  @_mode = opt.mode or \edit
  @_validate = opt.validate or null
  @_opsets = ((opt.opsets or []) ++ ((opt.mod or {}).opsets or [])).map (opset) ->
    if typeof(opset) == \string => form.opset.get opset
    else if opset instanceof form.opset => opset
    else new form.opset opset
  @_opsets
    .filter -> it.i18n
    .map ~> for k,v of it.i18n => @i18n{}[k] <<< v
  @_opsets = Object.fromEntries [[(o.id or o.name or ''), o] for o in @_opsets]
  @_errors = []
  @init = proxise.once ~> @_init!
  @

form.widget.prototype = Object.create(Object.prototype) <<< do
  on: (n, cb) -> (if Array.isArray(n) => n else [n]).map (n) ~> @evt-handler.[][n].push cb
  off: (n, cb) -> (if Array.isArray(n) => n else [n]).map (n) ~>
    l = @evt-handler.[][n]
    if l.indexOf(cb) >= 0 => l.splice l.indexOf(cb), 1
  fire: (n, ...v) -> for cb in (@evt-handler[n] or []) => cb.apply @, v
  root: -> @_root
  _init: ->
    <~ Promise.resolve(if @mod and @mod.init => @mod.init.apply @ else '').then _
    @fire \init
  key: (keyonly = false) ->
    return if keyonly => @_meta.key
    else @_meta.alias or @_meta.key
  status: (v) ->
    if !(v?) => return @_status
    ov = @_status
    @_status = v
    if ov != v => @fire \status, v
  serialize: ->
    ret = {} <<< @_meta{key, title, desc, is-required, disabled, readonly, default-value}
    ret.config = JSON.parse(JSON.stringify(@_meta.config or {}))
    ret.term = (@_meta.term or []).map -> it.serialize!
    # kept for whoever evaluates conditions ( e.g., @makeform/nest condctrl reads `meta.condition` / `meta.tag` )
    # `export`: `{header, group}`, header / grouping used only in exported sheets ( see doc/export.md ).
    for k in <[condition tag export]> => if @_meta[k]? => ret[k] = JSON.parse(JSON.stringify(@_meta[k]))
    ret
  deserialize: (v, o = {}) ->
    @_meta <<< v{key, title, desc, is-required, disabled, readonly, default-value}
    @_meta.config = JSON.parse(JSON.stringify(v.config or {}))
    for k in <[condition tag export]> => @_meta[k] = if v[k]? => JSON.parse(JSON.stringify(v[k])) else undefined
    @_meta.term = (v.term or []).map (t) ~>
      new form.term({} <<< t <<< (if @_opsets[t.opset or ''] => {opset: that} else {}))
    dig = JSON.stringify(v)
    # we won't want to fire meta event if no change. also, we should provide init flag
    if @_meta_dig != dig =>
      # we should pass opt (especially the init flag),
      # so widget such as nest can pass it along to subsequential deserialize determine if they should
      @fire \meta, @serialize!, o{init}
    # manager call helps update disable status of sub managers based on the disable status of this widget.
    @manager!
    @_meta_dig = dig
    Promise.resolve!
      .then ~>
        if !o.init => return
        if !(@_meta.default-value? and @is-empty!) => return
        # NOTE: definition of from-source is contradicted in doc and here.
        # before we clarify its purpose, don't use it. also, check doc for more information.
        @value @_meta.default-value, {init: true, from-source: true}
      .then ~> @validate {init: o.init}
      .then ~> @render!

  mode: (m) ->
    if !(m?) => return @_mode
    <~ Promise.resolve!then _
    if !(m in <[edit view config]>) => return Promise.reject(new Error! <<< {name: \lderror, id: 1015})
    if @_mode == m => return
    @_mode = m
    @fire \mode, m
    @validate {init: true} .then ~> @render!

  errors: -> @_errors

  # NOTE: in order to perform synchronous data analysis, value update here must be done synchrnously.
  # however, it still returns a Promise which resolve after validation is done.
  # yet synchronous value update wno't be possible if nested widget must wait before subwidgets initialized,
  # which happens in mod.value. TODO consider to define this in a consistent way.
  value: (v, opt = {}) ->
    if arguments.length == 0 =>
      # internal value should be kept as a new, standalone object
      # otherwise user can modify this value from outside, causing bizarre behavior
      return if @_value? => JSON.parse(JSON.stringify @_value) else @_value
    # dont update value if these values are exactly the same
    if @is-equal(v, @_value) => return Promise.resolve!
    _v = if v? => JSON.parse(_vs = JSON.stringify(v)) else v
    @ <<< _value: _v, _empty: @is-empty(_v)
    # for nested widget ( or any widgets that manipulate values )
    # they might want to be notified once value is updated, even before validation
    # also, they may want to block value / validation until their internal jobs are done.
    p = if @mod and @mod.value =>
      # clone is required, otherwise `is-equal` test above would pass
      # even if there should be difference (due to writing to the same object)
      # and thus validation and events won't be triggered.
      Promise.resolve(@mod.value.call @, (if _vs? => JSON.parse _vs else _v))
    else Promise.resolve!
    <~ p.then _
    @validate opt{init} .then ~>
      # from-source = true: value is set from source, aka we dont need a change event.
      if opt.from-source => return
      @fire \change, (if @_value? => JSON.parse(JSON.stringify @_value) else undefined)

  disabled: -> !!@_meta.disabled
  readonly: -> !!@_meta.readonly
  is-required: -> !!@_meta.is-required

  is-empty: (v) ->
    if !arguments.length => v = @_value
    if @mod and @mod.is-empty => @mod.is-empty.call @, v
    else (v == null or typeof(v) == \undefined or (v == ''))

  is-equal: (u, v) ->
    if arguments.length == 1 => v = @_value
    if @mod and @mod.is-equal => return @mod.is-equal.call @, u, v
    eu = @is-empty u
    ev = @is-empty v
    if eu xor ev => return false
    if eu and ev => return true
    return JSON.stringify(u) == JSON.stringify(v)

  # while we can check if v.v is defined ( or, hasOwnProperty ),
  # we have no idea if it's just not provided yet or if it's a custom format.
  # Thus mod has always to provide a content method even if they use `v.v` to store value
  content: (v) ->
    if !arguments.length => v = @_value
    if @mod and @mod.content => @mod.content.call @, v
    else if typeof(v) == \object and v and v.hasOwnProperty(\v) => v.v
    else v

  valdef: ->
    if @mod and @mod.valdef =>
      if typeof(@mod.valdef) == \function => return @mod.valdef.call @
      return @mod.valdef
    return null

  valspec: ->
    if @mod and @mod.valspec =>
      if typeof(@mod.valspec) == \function => return @mod.valspec.call @
      return @mod.valspec
    return null

  validate: (opt = {}) ->
    lc = v: null, _value: @_value
    # lazy value get since @content! is expensive
    get-val = ~> if lc.v => lc.v else lc.v = @content!
    Promise.resolve!
      .then ~>
        if @mod and @mod.validate => return @mod.validate.call @, opt
        # complex widget tend to have own validate.
        if @_validate => return @_validate get-val!
      .then (ret = []) ~>
        # status 3 (editing) means validation isn't done yet,
        # perhaps due to untouched internal fields, thus we shouldn't skip further checks for now.
        # unlike status 1 which is considered empty in restatus,
        # status 3 won't signal `valid` in restatus if field is empty.
        if ret.status == 3 =>
          @_errors = ret.errors or []
          @status 3
          @render!
          return @_errors
        if ret and ret.length =>
          @_errors = ret
          @status if opt.init => 1 else 2
          @render!
          return @_errors

        if @_empty =>
          if @_meta.is-required =>
            @_errors = ["required"]
            @status (if opt.init => 1 else 2)
            @render!
            return @_errors
          else
            # don't validate empty field.
            @status 0
            @render!
            return @_errors = []
        Promise.all(
          (@_meta?term or [])
            .filter (t) -> t.enabled
            .map (t) ~> t.validate(get-val!).then (v) ~> [t,v]
        )
          .then (ret) ~>
            # Reviews / Tests required
            # we compare value because since term is Promise-based,
            # validation result may expire if between this a new value has been set.
            # not sure if this is still required,
            # since custom validation above returns early anyway,
            # also we would always validate if there is changes anyway.
            # also, skip validation is expensive so we only do it if there is any term.
            # check term only since custom validation above return early anyway.
            if @_meta?term?length and (lc._value != @_value) => return
            # the old approach, even slower (due to content call to huge nested widget)
            #  if !@is-equal (nv = @content!), lc.v => return
            @_errors = ret.filter(->!it.1).map -> it.0.msg or 'error'
            @status if @_errors.length => 2 else 0
            @render!
          .then ~> @_errors

  render: ->
    @fire \render
    if @mod and @mod.render => @mod.render.apply @

  adapt: (...args) ->
    if @mod and @mod.adapt => @mod.adapt.apply @, args

  manager: ({depth = 0} = {}) ->
    ret = if @mod and @mod.manager => @mod.manager.apply(@, [{depth}]) else []
    ret = (if Array.isArray(ret) => ret else [ret]).filter(->it)
    if @disabled! => ret.map -> it.disable!
    return ret

  ctrl: (...args) ->
    if @mod and @mod.ctrl => return @mod.ctrl.apply @, args

  resolve: (path) -> if @mod and @mod.resolve => @mod.resolve.apply(@, [path]) else []
  paths: (path) -> if @mod and @mod.paths => @mod.paths.apply(@, [path]) else []

  # `path` from `mod.export` is relative; group and label of this widget are prepended here.
  # `mod.export` of older widgets returns `header` only, which already includes their title.
  export: ->
    ex = @_meta.export or {}
    # titles may be i18n objects ( e.g., `{lngctx}` from composer ), converted by the widget's hitf if any.
    text = (v) ~>
      if !v or typeof(v) != \object => return v or ''
      h = @mod and @mod.hitf
      (if h and h.totext => h.totext(v) else '') or ''
    # fields in different variants ( e.g., languages ) may share the same title.
    variant = (@_meta.config or {}).variant
    label = text(ex.header) or (text(@_meta.title) + (if variant => "(#variant)" else ""))
    group = (if Array.isArray(ex.group) => ex.group else [ex.group]).map(text).filter -> it
    # untitled levels ( e.g., the root nest ) are skipped.
    head = group ++ (if label => [label] else [])
    cols = if @mod and @mod.export => (@mod.export.apply(@) or [])
    else [{uid: "", path: [], sort-key: [], value: form.value.toString(@value!)}]
    cols.map (col) ->
      # `mod.export` may return raw values ( GWV ); convert them here so widgets don't have to.
      if typeof(col.value) != \string => col.value = form.value.toString col.value
      col.path = if col.path => head ++ col.path else group ++ [col.header or '']
      if !col.path.length => col.path = ['']
      col.header = col.path.filter(-> it).join ' / '
      col

  # widgets with sub managers must implement `mod.export` to expand them,
  # and so are their sub managers. sub managers may come from an older form without `exportable`.
  exportable: ->
    if !(ms = @manager {depth: 1}).length => return true
    if !(@mod and @mod.export) => return false
    ms.every -> it.exportable and it.exportable!

  settle: -> Promise.resolve(if @mod and @mod.settle => @mod.settle.apply @ else null)
