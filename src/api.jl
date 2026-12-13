# panelimport(): reading the file, the sheets, preformat() and
# postformat(), the sorted result with labels and the stored results

const _AGGS = ("mean", "sum", "first", "last", "min", "max")

_str(x) = x === nothing ? "" : (x isa AbstractString ? String(x) : _spec(x))
_unq(s::AbstractString) = (t = strip(s); length(t) >= 2 && startswith(t, '"') &&
                           endswith(t, '"') ? String(t[2:prevind(t, lastindex(t))]) : String(t))

# the file type from the extension
function _type(file::AbstractString, type)
    if type !== nothing
        t = lowercase(String(type))
        return t == "use" ? "dta" : t
    end
    e = lowercase(splitext(file)[2])
    e in (".xls", ".xlsx", ".xlsm") && return "excel"
    e == ".dta" && return "dta"
    return "delimited"
end

# the grid as a DataFrame of strings for preformat(), and back
_griddf(G::AbstractMatrix{String}, vn::Vector{String}) =
    DataFrame([vn[j] => G[:, j] for j in eachindex(vn)]; makeunique = true)
function _dfgrid(d)
    d isa AbstractDataFrame ||
        throw(PanelImportError("preformat() must return a DataFrame"; code = 198))
    vn = String.(names(d))
    G = fill("", nrow(d), ncol(d))
    for j in 1:ncol(d), i in 1:nrow(d)
        v = d[i, j]
        G[i, j] = v === Base.missing || v === nothing ? "" :
                  v isa AbstractString ? String(v) :
                  v isa Real ? _xlnum(v) : string(v)
    end
    G, vn
end

"""
    panelimport(file; type = nothing, panel = nothing, keep = nothing,
                series = nothing, labels = nothing, regex = nothing,
                encode = nothing, timevar = nothing, tformat = nothing,
                tfrequency = nothing, tstring = false, generate = "value",
                float = false, ignore = nothing, percent = false,
                dpcomma = false, tostring = false, missing = nothing,
                noempty = false, aggregate = nothing, sheet = nothing,
                cellrange = nothing, encoding = nothing, delimiter = nothing,
                preformat = nothing, postformat = nothing, quiet = false)
        -> DataFrame

Import time series and panel data from a non-trivial spreadsheet or text
file (Excel, delimited text, IMF World Economic Outlook exports, Stata
datasets) as units, a time variable and values: the Julia port of Stata's
`xtimportu` 2.0.2.

The file is read as a grid of strings; the header with the time periods
("wide" tables, also two rows of years over quarters or months) or the time
column ("long" tables), the identifiers, the data rows and the values are
found in it, and the panel is built with one row per unit and period,
sorted by the units and time.

# Arguments
- `file`: the path of the file.
- `type`: `"excel"`, `"delimited"` or `"dta"` (default: from the extension;
  .xls, .xlsx and .xlsm are Excel, but a "spreadsheet" that is text, such as
  the WEO exports, is read as delimited text; .dta is a Stata dataset).
- `panel`, `keep`, `series`, `labels`, `timevar`: columns, as a string of
  names separated by blanks or a vector; a column is named by the name that
  `panelimport` gives it (lower case, e.g. `"weosubjectcode"`), by its header
  text, by its Excel letter (`"A"`) or as `"v1"`, `"v2"`, ... (its position).
  `panel`: the identifiers of the units (default: the shortest set of
  varying identifier columns that identifies the rows); `keep`: other
  identifiers kept (default: the constant ones); `series`: a column whose
  values name the series, each a variable; `labels`: columns whose values
  label the variables of `series`; `timevar`: the time column of a long
  table. There is no row limit for named headers. Among rows with at least
  two nonempty cells, use the last matching row before any period appears
  and its leftmost match. A data-only name gives error 111.
- `regex`, `encode`: keep the rows whose identifiers match a regular
  expression; relabel the matches of its alternatives (`"a|b"`) with the
  names of `encode` (`"A|B"`).
- `tformat`: a mask such as `"YQ"` or `"DMY"` for the periods instead of the
  automatic recognition (a subset of Stata's masks).
- `tfrequency`: `"Y"`, `"H"`, `"Q"`, `"M"`, `"W"` or `"D"` (default: the most
  frequent one). In long tables, a reported year, half year, quarter or
  month takes precedence over days converted to it for that unit before
  aggregation. Weeks cannot be converted to those periods, nor days to weeks.
- `tstring`: the periods as strings: `"2020"`, `"2020-H1"`, `"2020-Q1"`,
  `"2020-M1"`, `"2020-W5"`, `"2020-01-31"`.
- `generate`: the name of the value variable; with `series` or several value
  columns, a prefix (default: `"value"`, i.e. no prefix).
- `float`: the values as `Float32`. `ignore`: characters removed from the
  values. `percent`: values divided by 100. `dpcomma`: decimal commas (also
  detected without it). `missing`: further codes of missing values (a
  string of codes separated by blanks or a vector). `noempty`: drop the rows
  without any value. `tostring`: the values as strings.
- `aggregate`: `"mean"`, `"sum"`, `"first"`, `"last"`, `"min"` or `"max"`: the
  repeated rows of a unit and period of a long table combined (default: the
  first row is kept).
- `sheet` (a name or a position), `cellrange` (e.g. `"A3:D5"`): the sheet and
  range of a workbook (without `sheet`, the first sheet with periods).
  Addresses are absolute. An omitted start means the first used row and
  column. The header counts from the first row read. Reversed ranges or
  cells outside the used area give error 198.
- `encoding` (e.g. `"latin1"`), `delimiter` (e.g. `";"` or `"tab"`): of
  delimited text (default: detected).
- `preformat`: a function of the grid of strings (a `DataFrame` with the
  columns `A`, `B`, ... of a workbook, `v1`, `v2`, ... of text or the
  variables of a dataset) returning it, run before the grid is parsed;
  `postformat`: a function of the result returning it.
- `quiet`: no messages.

# Returns
A `DataFrame`: the identifiers (a single one is named `unit`; strings, or
`Float64` when all are numbers without leading zeros), the time variable
`year` (`Int`), `halfyear`, `quarter`, `month`, `week` (the `Date` of the first
day of the period; Stata's week w starts on 1 January + 7(w − 1)) or `date`
(`Date`), or strings with `tstring`, and the values (`Float64`, with
`missing`). The column metadata `"label"` holds the variable labels (the
header text or the `labels` of a series); the table metadata
`"panelimport"` holds the stored results of Stata (`N`, `N_g`, `T`,
`header`, `nonnumeric`, `duplicates`, `first`, `last`, `freq`, `layout`,
`varlist`, `timevar`, `panelvar`, `keep`, `encoding`, `delimiter`) as a
`Dict{String, Any}`.

Notes of Stata (e.g. *commas were read as decimal separators*) and the
summary line are logged with `@info` unless `quiet`; errors throw a
[`PanelImportError`](@ref) with Stata's message and return code (the message
ends with it, e.g. *worksheet Data not found (r(601))*).

# Examples
Example 2 of Stata's `xtimportu`, a semicolon-delimited file with a title,
decimal commas, a missing-value code and a note below the data:

```julia
using PanelImport, DataFrames
f = tempname() * ".csv"
write(f, "Table 1. Real GDP growth, percent\\n\\n",
      "Country;2020Q1;2020Q2;2020Q3\\nAustria;-2,4;-11,8;11,3\\n",
      "Czechia;-3,1;-8,9;n/a\\n\\nNote: preliminary\\n")
d = panelimport(f; dpcomma = true)
metadata(d, "panelimport")["freq"]           # "quarterly"
@assert nrow(d) == 6 && count(ismissing, d.value) == 1
@assert nrow(panelimport(f; noempty = true)) == 5
rm(f)
```

Use the reported annual total for store X and add the daily rows for Y.
Only the latter contributes to the count of duplicate observations.

```julia
using PanelImport, DataFrames
mktempdir() do dir
    f = joinpath(dir, "sales.csv")
    write(f, "id,obs,sales\\nX,2024-02-28,2\\nX,2024-02-29,3\\nX,2024,5\\n",
          "Y,2024-02-28,4\\nY,2024-02-29,7\\n")
    d = panelimport(f; timevar = "obs", tfrequency = "Y", aggregate = "sum")
    @assert d.sales == [5, 11]
    @assert metadata(d, "panelimport")["duplicates"] == 1
end
```
"""
function panelimport(file::AbstractString; type = nothing, panel = nothing,
                     keep = nothing, series = nothing, labels = nothing,
                     regex = nothing, encode = nothing, timevar = nothing,
                     tformat = nothing, tfrequency = nothing,
                     tstring::Bool = false, generate = "value",
                     float::Bool = false, ignore = nothing,
                     percent::Bool = false, dpcomma::Bool = false,
                     tostring::Bool = false, missing = nothing,
                     noempty::Bool = false, aggregate = nothing,
                     sheet = nothing, cellrange = nothing, encoding = nothing,
                     delimiter = nothing, preformat = nothing,
                     postformat = nothing, quiet::Bool = false)
    misscodes = missing
    file = String(file)
    agg = lowercase(strip(_str(aggregate)))
    agg in ("", _AGGS...) ||
        _err("aggregate() must be mean, sum, first, last, min or max", 198)
    agg != "" && tostring && _err("option aggregate() may not be combined with tostring", 198)
    tostring && (float || _str(ignore) != "" || percent || dpcomma) &&
        _err("options float, ignore(), percent and dpcomma may not be combined with tostring", 198)
    isfile(file) || _err("file $file not found", 601)
    gen = generate === nothing ? "" : String(generate)
    gen == "value" && (gen = "")
    o = _Opts(panel = _spec(panel), keep = _spec(keep), series = _spec(series),
              labels = _spec(labels), regex = _unq(_str(regex)),
              encode = _unq(_str(encode)), timevar = _spec(timevar),
              tformat = _str(tformat), tfrequency = _str(tfrequency),
              tstring = tstring, generate = gen, float = float,
              ignore = _unq(_str(ignore)), percent = percent,
              dpcomma = dpcomma, tostring = tostring,
              missing = lowercase.(_tokens(misscodes isa AbstractString ?
                                           _unq(misscodes) : misscodes)),
              noempty = noempty, aggregate = agg)
    # the type of the file
    typ = _type(file, type)
    typ in ("excel", "delimited", "dta") ||
        _err("type must be excel, delimited or dta", 198)
    notes = String[]
    if typ in ("excel", "delimited")
        k = _kind(file)
        k == "markup" && _err("$file is an HTML or XML file, not a table", 610)
        if typ == "excel" && k == "text"
            push!(notes, "$file is a text file; it is read as delimited")
            typ = "delimited"
        end
    end
    pre(G, vn) = preformat === nothing ? (G, vn) : _dfgrid(preformat(_griddf(G, vn)))
    hdr = false
    local res::_Parsed
    if typ == "excel"
        if sheet === nothing
            # without sheet, the other sheets are tried in turn
            sh = _excel_sheets(file)
            i = 1
            while true
                G, vn = pre(_read_excel(file, i, cellrange)...)
                if i < length(sh)
                    try
                        res = _main(G, vn, hdr, o)
                        break
                    catch e
                        (e isa PanelImportError && e.code == 459) || rethrow()
                    end
                    i += 1
                    push!(notes, "no time periods in sheet \"$(sh[i - 1])\"; " *
                                 "sheet \"$(sh[i])\" is read")
                else
                    res = _main(G, vn, hdr, o)
                    break
                end
            end
        else
            G, vn = pre(_read_excel(file, sheet, cellrange)...)
            res = _main(G, vn, hdr, o)
        end
    else
        if typ == "delimited"
            encoding === nothing && (o.enc = _encoding(file))
            delimiter === nothing && (o.dlm = _delimiter(file, o.enc))
            dl = delimiter === nothing ? o.dlm : String(delimiter)
            dchars = lowercase(dl) in ("tab", "\\t") ? ['\t'] : collect(dl)
            G, vn = _read_delimited(file, encoding === nothing ? o.enc : String(encoding),
                                    dchars)
        else
            G, vn = _read_dta(file)
            hdr = true
        end
        G, vn = pre(G, vn)
        res = _main(G, vn, hdr, o)
    end
    append!(notes, o.notes)
    d, info = _result(res, o)
    if !quiet
        for n in notes
            @info "note: " * n
        end
        @info _summary(res)
        res.nonnumeric > 0 &&
            @info "note: $(res.nonnumeric) cell(s) not numeric, set to missing"
        o.dc && @info "note: commas were read as decimal separators (no cell has a decimal point)"
    end
    metadata!(d, "panelimport", info; style = :default)
    if postformat !== nothing
        d2 = postformat(d)
        d2 isa AbstractDataFrame ||
            throw(PanelImportError("postformat() must return a DataFrame"; code = 198))
        d = d2
        metadata!(d, "panelimport", info; style = :default)
    end
    return d
end

function _summary(r::_Parsed)
    s = "($(r.layout) table"
    r.header > 0 && (s *= ", header in row $(r.header)")
    s *= ": $(r.N_g) unit(s), $(r.T) $(_fadj(r.F)) period(s)"
    if !isempty(r.tnum)
        s *= " " * _tdisplay(minimum(r.tnum), r.F) * "-" * _tdisplay(maximum(r.tnum), r.F)
    end
    s * ", $(length(r.varlist)) variable(s), $(length(r.tnum)) observations)"
end

# the result: columns in Stata's types, sorted by the units and time, with
# labels and the stored results
function _result(r::_Parsed, o::_Opts)
    N = length(r.tnum)
    F = r.F
    # the sort of the ado-file: the panel variables, then time
    keys = Any[]
    for p in r.panelvar
        c = r.cols[findfirst(c -> c.name == p, r.cols)]
        push!(keys, c.kind == :str ? c.str : c.num)
    end
    tc = r.cols[findfirst(c -> c.name == r.timevar, r.cols)]
    push!(keys, tc.num)    # time order, also with tstring
    perm = sort(collect(1:N); lt = (a, b) -> begin
        for k in keys
            x, y = k[a], k[b]
            isless(x, y) && return true
            isless(y, x) && return false
        end
        false
    end)
    d = DataFrame()
    for c in r.cols
        v = if c.kind == :time
            t = c.num[perm]
            if o.tstring
                [_tlabel(x, F) for x in t]
            elseif F == 1
                [round(Int, x) for x in t]
            else
                [_tdate(x, F) for x in t]
            end
        elseif c.kind == :str
            c.str[perm]
        else
            x = c.num[perm]
            if c.name in r.varlist && o.float
                Union{Missing, Float32}[ismv(y) ? Base.missing : Float32(y) for y in x]
            else
                Union{Missing, Float64}[ismv(y) ? Base.missing : y for y in x]
            end
        end
        d[!, c.name] = v
        colmetadata!(d, c.name, "label", c.label; style = :note)
    end
    info = Dict{String, Any}(
        "N" => N, "N_g" => r.N_g, "T" => r.T, "header" => r.header,
        "nonnumeric" => r.nonnumeric, "duplicates" => r.duplicates,
        "first" => N > 0 ? _tdisplay(minimum(r.tnum), F) : "",
        "last" => N > 0 ? _tdisplay(maximum(r.tnum), F) : "",
        "freq" => _fadj(F), "layout" => r.layout,
        "varlist" => join(r.varlist, " "), "timevar" => r.timevar,
        "panelvar" => join(r.panelvar, " "), "keep" => join(r.keep, " "),
        "encoding" => o.enc, "delimiter" => o.dlm)
    return d, info
end
