form.value =
  toString: (v) ->
    list2str = (list) ->
      if list.0 and list.0.key? and list.0.value? =>
        list.map(-> form.value.toString it.value).join ' / '
      else list.map(-> form.value.toString it).join ' / '
    if typeof v == \string => v
    else if !v? => ''
    # numbers, booleans etc. the object checks below ( e.g., `in` ) throw on them.
    else if typeof(v) != \object => "#v"
    else if Array.isArray(v) => list2str v
    else if v.filename => v.filename
    else if v.key? and v.value? => form.value.toString v.value
    else if v.list and v.other =>
      parts = (v.list or []).map -> form.value.toString it
      if v.other.enabled and v.other.text => parts ++= [v.other.text]
      parts.join ' / '
    else if v.list and Array.isArray v.list => list2str v.list
    else if (\v of v) => form.value.toString v.v
    else JSON.stringify v

form.utils =
  lex-compare: (a, b) ->
    for i from 0 til Math.max a.length, b.length
      if !a[i]? and b[i]? => return -1
      if a[i]? and !b[i]? => return 1
      if !a[i]? and !b[i]? => return 0
      if a[i] != b[i] => return a[i] - b[i]
    0

  merge-exports: (records) ->
    uid-map = {}
    records.map (cols) ->
      cols.map (col) ->
        if !uid-map[col.uid] => uid-map[col.uid] = col{uid, header, path, sort-key, placeholder}
    headers = form.utils.drop-placeholders [{k, v} for k, v of uid-map], (.v)
      .sort (a, b) -> form.utils.lex-compare a.v.sort-key, b.v.sort-key
    rows = records.map (cols) ->
      val-map = {}
      cols.map -> val-map[it.uid] = it.value
      headers.map -> val-map[it.k] or ''
    paths = form.utils.trim-paths headers.map(-> (it.v.path or [it.v.header]).slice!)
    {headers: headers.map(-> it.v.header), paths, rows}

  # list widgets with no entry export an empty `placeholder` column with their own path ( e.g., `[成員]` ).
  # drop it if other columns are under that path ( e.g., `[成員, 第 1 筆, 姓名]` ).
  drop-placeholders: (list, get = (-> it)) ->
    key = (p) -> JSON.stringify(p).replace(/]$/, ',')
    prefixes = {}
    list.map (it) -> if (p = get(it).path) => for i from 1 til p.length => prefixes[key p.slice(0, i)] = true
    list.filter (it) -> !((c = get it).placeholder and c.path and prefixes[key c.path])

  # drop leading levels shared by all paths ( e.g., everything is under `base` ), keeping at least one level.
  trim-paths: (paths) ->
    if !paths.length => return paths
    while paths.every((p) -> p.length > 1 and p.0 == paths.0.0) => paths = paths.map -> it.slice 1
    paths
