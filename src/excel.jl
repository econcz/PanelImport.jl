# Excel workbooks as grids of strings, as Stata's `import excel ..., allstring`
# gives them: .xlsx/.xlsm with XLSX.jl, binary .xls (BIFF8 in an OLE2
# compound file) with the small reader below. Numbers are written with 16
# significant digits, Excel dates in the built-in format 14 as m/d/yyyy and
# other dates as Stata's %td (31jan2020); the columns are named by their
# letters from the first column of the used range.

# Excel letters of a column: 1 A, 27 AA
function _colletters(c::Integer)
    l = ""
    n = c
    while n > 0
        l = string(Char(65 + mod(n - 1, 26))) * l
        n = (n - 1) ÷ 26
    end
    l
end

function _colnumber(s::AbstractString)
    n = 0
    for ch in uppercase(s)
        n = 26n + (Int(ch) - 64)
    end
    n
end

# A starting cell, an endpoint prefixed by ":", or two ordered endpoints.
function _parse_cellrange(s::AbstractString, nr, nc)
    s = strip(s)
    startswith(s, ":") && (s = "A1" * s)
    m = match(r"^([A-Za-z]{1,3})0*([0-9]{1,7})(?::([A-Za-z]{1,3})0*([0-9]{1,7}))?$", s)
    m === nothing && throw(PanelImportError("invalid cellrange(): $s"; code = 198))
    c1 = _colnumber(m[1])
    r1 = parse(Int, m[2])
    c2 = m[3] === nothing ? nc : _colnumber(m[3])
    r2 = m[4] === nothing ? nr : parse(Int, m[4])
    1 <= r1 <= r2 <= nr && 1 <= c1 <= c2 <= nc ||
        throw(PanelImportError("invalid cellrange(): $s"; code = 198))
    (r1, c1, r2, c2)
end

# a number as text as Stata's import excel, allstring writes it
function _xlnum(x::Real)
    x = Float64(x)
    isfinite(x) || return ""
    a = abs(x)
    if x == trunc(x) && a < 1e15
        return string(Int64(x))
    end
    if a >= 1e16 || a < 1e-5
        return @sprintf("%.11e", x)
    end
    s = @sprintf("%.16g", x)
    if occursin('e', s)
        d = 16 - (floor(Int, log10(a)) + 1)
        s = Printf.format(Printf.Format("%.$(d)f"), x)
        occursin('.', s) && (s = rstrip(rstrip(s, '0'), '.'))
    end
    startswith(s, "0.") && (s = s[2:end])
    startswith(s, "-0.") && (s = "-" * s[3:end])
    s
end

const _MON3 = ("jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep",
               "oct", "nov", "dec")

# Stata's %td display: 31jan2020
_tdstr(d::Date) = @sprintf("%02d%s%04d", Dates.day(d), _MON3[Dates.month(d)],
                           Dates.year(d))

# a date cell: format 14 as m/d/yyyy, other date formats as %td
function _xldate(d::Union{Date, DateTime}, fmt14::Bool)
    dd = Date(d)
    fmt14 && return string(Dates.month(dd), "/", Dates.day(dd), "/",
                           Dates.year(dd))
    _tdstr(dd)
end

# Excel serial day number -> Date (1900 or 1904 system)
function _xlserial(x::Float64, d1904::Bool)
    d1904 && return Date(1904, 1, 1) + Day(floor(Int, x))
    Date(1899, 12, 30) + Day(floor(Int, x))
end

# whether a number format code is a date (or time) format
function _isdatefmt(id::Integer, code::AbstractString)
    (14 <= id <= 22 || 45 <= id <= 47) && return true
    id < 164 && return false
    c = lowercase(code)
    c = replace(c, r"\[[^\]]*\]|\"[^\"]*\"|_.|\\.|\*." => "")
    occursin(r"[dmyhs]", c) && !occursin("general", c)
end

"""
    _excel_sheets(file) -> Vector{String}

The names of the worksheets of a workbook.
"""
function _excel_sheets(f::AbstractString)
    _xlguard(f) do
        if _bytes(f, 4) == UInt8[208, 207, 17, 224]
            return [s.name for s in _biff_book(f).sheets]
        end
        xf = _xlsx_open(f)
        return XLSX.sheetnames(xf)
    end
end

# the errors of the readers (zip, XML, bounds) of a workbook that cannot be
# read: Stata's r(603)
function _xlguard(g, f::AbstractString)
    try
        return g()
    catch e
        e isa PanelImportError && rethrow()
        e isa InterruptException && rethrow()
        throw(PanelImportError("file $f could not be read as an Excel workbook"; code = 603))
    end
end

function _xlsx_open(f::AbstractString)
    try
        return XLSX.readxlsx(f)
    catch e
        # XLSX.jl may insist on an .xlsx extension: read a copy
        tmp = tempname() * ".xlsx"
        cp(f, tmp)
        try
            return XLSX.readxlsx(tmp)
        finally
            rm(tmp; force = true)
        end
    end
end

"""
    _read_excel(file, sheet, cellrange) -> (grid, varnames)

A sheet of a workbook (the first one if `sheet` is `nothing`; a name or a
position) as a matrix of strings and the column letters.
"""
function _read_excel(f::AbstractString, sheet, cellrange)
    _xlguard(() -> _read_excel0(f, sheet, cellrange), f)
end

function _read_excel0(f::AbstractString, sheet, cellrange)
    if _bytes(f, 4) == UInt8[208, 207, 17, 224]
        return _read_xls(f, sheet, cellrange)
    end
    xf = _xlsx_open(f)
    names = XLSX.sheetnames(xf)
    k = _sheetindex(names, sheet)
    ws = xf[k]
    dim = XLSX.get_dimension(ws)
    cells = Dict{Tuple{Int, Int}, String}()
    wb = XLSX.get_workbook(ws)
    r1 = c1 = typemax(Int)
    r2 = c2 = 0
    for row in XLSX.eachrow(ws)
        r = row.row
        for cell in values(row.rowcells)
            cell isa XLSX.Cell || continue
            c = cell.ref.column_number
            v = XLSX.getdata(ws, cell)
            s = _xlsx_cellstring(wb, cell, v)
            s === nothing && continue
            cells[(r, c)] = s
            r1 = min(r1, r); c1 = min(c1, c); r2 = max(r2, r); c2 = max(c2, c)
        end
    end
    if dim !== nothing
        r1 = min(r1, dim.start.row_number); c1 = min(c1, dim.start.column_number)
        r2 = max(r2, dim.stop.row_number); c2 = max(c2, dim.stop.column_number)
    end
    return _cells_grid(cells, r1, c1, r2, c2, cellrange)
end

function _sheetindex(names::Vector{String}, sheet)
    sheet === nothing && return 1
    if sheet isa Integer
        1 <= sheet <= length(names) ||
            throw(PanelImportError("worksheet $sheet not found"; code = 601))
        return Int(sheet)
    end
    k = findfirst(==(String(sheet)), names)
    k === nothing && (k = findfirst(n -> lowercase(n) == lowercase(String(sheet)), names))
    k === nothing && throw(PanelImportError("worksheet $sheet not found"; code = 601))
    k
end

function _xlsx_cellstring(wb, cell, v)
    (v === missing || v === nothing) && return nothing
    if v isa AbstractString
        return String(v)
    elseif v isa Bool
        return v ? "1" : "0"
    elseif v isa Union{Date, DateTime}
        id = try
            XLSX.styles_cell_xf_numFmtId(wb, Int(cell.style))
        catch
            0
        end
        return _xldate(v, id == 14)
    elseif v isa Dates.Time
        x = (Dates.hour(v) * 3600 + Dates.minute(v) * 60 + Dates.second(v)) / 86400
        return _xlnum(x)
    elseif v isa Real
        return _xlnum(v)
    else
        return string(v)
    end
end

# cells (row, col) => text -> a grid from the used range (or cellrange)
function _cells_grid(cells, r1, c1, r2, c2, cellrange)
    if cellrange !== nothing
        r1, c1, r2, c2 = _parse_cellrange(String(cellrange), r2, c2)
    end
    if isempty(cells) && cellrange === nothing
        return fill("", 0, 0), String[]
    end
    nr = max(0, r2 - r1 + 1)
    nc = max(0, c2 - c1 + 1)
    G = fill("", nr, nc)
    for ((r, c), s) in cells
        (r1 <= r <= r2 && c1 <= c <= c2) || continue
        G[r - r1 + 1, c - c1 + 1] = s
    end
    return G, [_colletters(c) for c in c1:(c1 + nc - 1)]
end

# --------------------------------------------------------------------------
# OLE2 compound file and BIFF8 (Excel 97-2003)
# --------------------------------------------------------------------------

struct _BiffSheet
    name::String
    pos::Int
end

struct _BiffBook
    data::Vector{UInt8}           # the Workbook stream
    sheets::Vector{_BiffSheet}    # worksheets only
    sst::Vector{String}
    xfmt::Vector{Int}             # number format of each XF record
    fmts::Dict{Int, String}
    d1904::Bool
end

_u16(b, i) = UInt16(b[i]) | (UInt16(b[i + 1]) << 8)
_u32(b, i) = UInt32(b[i]) | (UInt32(b[i + 1]) << 8) | (UInt32(b[i + 2]) << 16) |
             (UInt32(b[i + 3]) << 24)
_f64(b, i) = reinterpret(Float64, b[i:i + 7])[1]

# the stream named `want` (or the first of them) of an OLE2 compound file
function _ole_stream(f::AbstractString, want)
    b = read(f)
    length(b) < 512 && throw(PanelImportError("$f is not an Excel workbook"; code = 603))
    ss = 1 << _u16(b, 0x1e + 1)
    mss = 1 << _u16(b, 0x20 + 1)
    nfat = Int(_u32(b, 0x2c + 1))
    dir1 = Int(_u32(b, 0x30 + 1))
    cutoff = Int(_u32(b, 0x38 + 1))
    minifat1 = Int(_u32(b, 0x3c + 1))
    difat1 = Int(_u32(b, 0x44 + 1))
    sector(n) = (n + 1) * ss + 1
    # the FAT sectors: 109 in the header, the rest in DIFAT sectors
    fatsec = Int[]
    for i in 0:108
        v = _u32(b, 0x4c + 4i + 1)
        v >= 0xfffffffa && continue
        push!(fatsec, Int(v))
    end
    d = difat1
    guard = 0
    while d >= 0 && d < 0xfffffffa && guard < 100000
        o = sector(d)
        for i in 0:(ss ÷ 4 - 2)
            v = _u32(b, o + 4i)
            v >= 0xfffffffa && continue
            push!(fatsec, Int(v))
        end
        d = Int(_u32(b, o + ss - 4))
        guard += 1
    end
    fat = UInt32[]
    for s in fatsec[1:min(nfat, length(fatsec))]
        o = sector(s)
        o + ss - 1 <= length(b) || continue
        for i in 0:(ss ÷ 4 - 1)
            push!(fat, _u32(b, o + 4i))
        end
    end
    function chain(start)
        out = UInt8[]
        s = start
        seen = 0
        while s >= 0 && s < 0xfffffffa && s < length(fat) + 1 && seen <= length(fat)
            o = sector(s)
            o > length(b) && break
            append!(out, @view b[o:min(o + ss - 1, length(b))])
            s = Int(fat[s + 1])
            seen += 1
        end
        out
    end
    dir = chain(dir1)
    entries = []
    for i in 0:(length(dir) ÷ 128 - 1)
        o = 128i + 1
        nl = _u16(dir, o + 0x40)
        nl < 2 && continue
        u = [_u16(dir, o + 2k) for k in 0:(nl ÷ 2 - 2)]
        name = _utf16(u)
        typ = dir[o + 0x42]
        st = Int(_u32(dir, o + 0x74))
        sz = Int(_u32(dir, o + 0x78))
        push!(entries, (name = name, typ = typ, start = st, size = sz))
    end
    root = findfirst(e -> e.typ == 5, entries)
    for w in want
        k = findfirst(e -> e.typ == 2 && lowercase(e.name) == lowercase(w), entries)
        k === nothing && continue
        e = entries[k]
        if e.size < cutoff && root !== nothing
            ministream = chain(entries[root].start)
            minifat = UInt32[]
            mf = chain(minifat1)
            for i in 0:(length(mf) ÷ 4 - 1)
                push!(minifat, _u32(mf, 4i + 1))
            end
            out = UInt8[]
            s = e.start
            while s >= 0 && s < 0xfffffffa && s < length(minifat) + 1
                o = s * mss + 1
                o > length(ministream) && break
                append!(out, @view ministream[o:min(o + mss - 1, length(ministream))])
                s = Int(minifat[s + 1])
            end
            return out[1:min(e.size, length(out))]
        end
        out = chain(e.start)
        return out[1:min(e.size, length(out))]
    end
    throw(PanelImportError("$f: no Workbook stream (not an Excel 97-2003 workbook)";
                           code = 603))
end

# the records of a BIFF stream from position p: (type, data, next position)
function _biff_record(b, p)
    p + 3 > length(b) && return nothing
    t = _u16(b, p)
    n = _u16(b, p + 2)
    q = p + 4
    return (t, view(b, q:min(q + n - 1, length(b))), q + n)
end

# a reader of a string over a record and its CONTINUE records: at the start
# of a CONTINUE record within the characters, a new flags byte follows
mutable struct _Seg
    parts::Vector{Vector{UInt8}}
    k::Int
    i::Int
end
_Seg(parts) = _Seg(parts, 1, 1)

function _segbyte!(s::_Seg)
    while s.k <= length(s.parts) && s.i > length(s.parts[s.k])
        s.k += 1
        s.i = 1
    end
    s.k > length(s.parts) && return nothing
    v = s.parts[s.k][s.i]
    s.i += 1
    v
end
function _segbytes!(s::_Seg, n)
    out = Vector{UInt8}(undef, n)
    for j in 1:n
        v = _segbyte!(s)
        v === nothing && return out[1:j - 1]
        out[j] = v
    end
    out
end
function _segnewpart(s::_Seg)
    # true if the reader is at the boundary of a CONTINUE record
    s.i > length(s.parts[s.k]) && s.k < length(s.parts)
end

# XLUnicodeRichExtendedString (SST) or XLUnicodeString (lenbytes = 2)
function _segstring!(s::_Seg; rich::Bool = true)
    lo = _segbyte!(s); hi = _segbyte!(s)
    (lo === nothing || hi === nothing) && return ""
    cch = Int(lo) | (Int(hi) << 8)
    flags = _segbyte!(s)
    flags === nothing && return ""
    high = (flags & 0x01) != 0
    crun = 0
    cbext = 0
    if rich && (flags & 0x08) != 0
        a = _segbytes!(s, 2); crun = Int(a[1]) | (Int(a[2]) << 8)
    end
    if rich && (flags & 0x04) != 0
        a = _segbytes!(s, 4)
        cbext = Int(a[1]) | (Int(a[2]) << 8) | (Int(a[3]) << 16) | (Int(a[4]) << 24)
    end
    u = UInt16[]
    while length(u) < cch
        if _segnewpart(s)
            s.k += 1
            s.i = 1
            f2 = _segbyte!(s)
            f2 === nothing && break
            high = (f2 & 0x01) != 0
        end
        if high
            a = _segbyte!(s); c = _segbyte!(s)
            (a === nothing || c === nothing) && break
            push!(u, UInt16(a) | (UInt16(c) << 8))
        else
            a = _segbyte!(s)
            a === nothing && break
            push!(u, UInt16(a))
        end
    end
    _segbytes!(s, 4crun + cbext)
    _utf16(u)
end

function _biff_book(f::AbstractString)
    b = _ole_stream(f, ("Workbook", "Book"))
    sheets = _BiffSheet[]
    sst = String[]
    xfmt = Int[]
    fmts = Dict{Int, String}()
    d1904 = false
    p = 1
    r = _biff_record(b, p)
    (r === nothing || r[1] != 0x0809) &&
        throw(PanelImportError("$f: not a BIFF8 workbook"; code = 603))
    if length(r[2]) >= 2 && _u16(r[2], 1) != 0x0600
        throw(PanelImportError("$f: Excel 5.0/95 and older workbooks are not supported";
                               code = 610))
    end
    p = r[3]
    while true
        r = _biff_record(b, p)
        r === nothing && break
        t, d, p = r
        if t == 0x000a
            break
        elseif t == 0x0085                         # BOUNDSHEET
            pos = Int(_u32(d, 1))
            typ = d[6]
            s = _Seg([collect(d[7:end])])
            cch = Int(_segbyte!(s))
            fl = _segbyte!(s)
            u = UInt16[]
            for _ in 1:cch
                if (fl & 0x01) != 0
                    a = _segbyte!(s); c = _segbyte!(s)
                    push!(u, UInt16(a) | (UInt16(c) << 8))
                else
                    push!(u, UInt16(_segbyte!(s)))
                end
            end
            typ == 0x00 && push!(sheets, _BiffSheet(_utf16(u), pos))
        elseif t == 0x00fc                         # SST and its CONTINUEs
            parts = [collect(d)]
            while true
                r2 = _biff_record(b, p)
                (r2 === nothing || r2[1] != 0x003c) && break
                push!(parts, collect(r2[2]))
                p = r2[3]
            end
            nuniq = Int(_u32(parts[1], 5))
            parts[1] = parts[1][9:end]
            s = _Seg(parts)
            for _ in 1:nuniq
                push!(sst, _segstring!(s))
            end
        elseif t == 0x041e                         # FORMAT
            id = Int(_u16(d, 1))
            s = _Seg([collect(d[3:end])])
            fmts[id] = _segstring!(s; rich = false)
        elseif t == 0x00e0                         # XF
            push!(xfmt, Int(_u16(d, 3)))
        elseif t == 0x0022                         # DATEMODE
            d1904 = _u16(d, 1) == 1
        end
    end
    _BiffBook(b, sheets, sst, xfmt, fmts, d1904)
end

function _rk(v::UInt32)
    x = if (v & 0x02) != 0
        Float64(reinterpret(Int32, v) >> 2)
    else
        reinterpret(Float64, UInt64(v & 0xfffffffc) << 32)
    end
    (v & 0x01) != 0 ? x / 100 : x
end

function _read_xls(f::AbstractString, sheet, cellrange)
    bk = _biff_book(f)
    names = [s.name for s in bk.sheets]
    k = _sheetindex(names, sheet)
    b = bk.data
    p = bk.sheets[k].pos + 1
    r = _biff_record(b, p)
    (r === nothing || r[1] != 0x0809) &&
        throw(PanelImportError("$f: damaged worksheet"; code = 603))
    p = r[3]
    cells = Dict{Tuple{Int, Int}, String}()
    r1 = c1 = typemax(Int)
    r2 = c2 = 0
    dr1 = dc1 = typemax(Int)
    dr2 = dc2 = 0
    function numcell(x, ixfe)
        ifmt = 1 <= ixfe + 1 <= length(bk.xfmt) ? bk.xfmt[ixfe + 1] : 0
        if _isdatefmt(ifmt, get(bk.fmts, ifmt, "")) && isfinite(x) && x >= 0 &&
           x < 2958466
            return _xldate(_xlserial(x, bk.d1904), ifmt == 14)
        end
        _xlnum(x)
    end
    function put!(row, col, s)
        cells[(row + 1, col + 1)] = s
        r1 = min(r1, row + 1); c1 = min(c1, col + 1)
        r2 = max(r2, row + 1); c2 = max(c2, col + 1)
    end
    pending = nothing                       # a FORMULA waiting for STRING
    while true
        r = _biff_record(b, p)
        r === nothing && break
        t, d, p = r
        t == 0x000a && break
        if t == 0x0200 && length(d) >= 12                     # DIMENSIONS
            dr1 = Int(_u32(d, 1)) + 1
            dr2 = Int(_u32(d, 5))
            dc1 = Int(_u16(d, 9)) + 1
            dc2 = Int(_u16(d, 11))
        elseif t == 0x0203                                    # NUMBER
            put!(_u16(d, 1), _u16(d, 3), numcell(_f64(d, 7), _u16(d, 5)))
        elseif t == 0x027e                                    # RK
            put!(_u16(d, 1), _u16(d, 3), numcell(_rk(_u32(d, 7)), _u16(d, 5)))
        elseif t == 0x00bd                                    # MULRK
            row = _u16(d, 1); col = _u16(d, 3)
            n = (length(d) - 6) ÷ 6
            for j in 0:(n - 1)
                o = 5 + 6j
                put!(row, col + j, numcell(_rk(_u32(d, o + 2)), _u16(d, o)))
            end
        elseif t == 0x00fd                                    # LABELSST
            i = Int(_u32(d, 7))
            put!(_u16(d, 1), _u16(d, 3), i + 1 <= length(bk.sst) ? bk.sst[i + 1] : "")
        elseif t == 0x0204 || t == 0x00d6                     # LABEL, RSTRING
            s = _Seg([collect(d[7:end])])
            put!(_u16(d, 1), _u16(d, 3), _segstring!(s; rich = false))
        elseif t == 0x0205                                    # BOOLERR
            v = d[7]; iserr = d[8]
            put!(_u16(d, 1), _u16(d, 3), iserr == 0 ? string(Int(v)) : _xlerr(v))
        elseif t == 0x0006                                    # FORMULA
            row = _u16(d, 1); col = _u16(d, 3); ixfe = _u16(d, 5)
            if _u16(d, 13) == 0xffff
                kind = d[7]
                if kind == 0x00
                    pending = (row, col)
                elseif kind == 0x01
                    put!(row, col, string(Int(d[9])))
                elseif kind == 0x02
                    put!(row, col, _xlerr(d[9]))
                end
            else
                put!(row, col, numcell(_f64(d, 7), ixfe))
            end
        elseif t == 0x0207 && pending !== nothing             # STRING
            parts = [collect(d)]
            while true
                r3 = _biff_record(b, p)
                (r3 === nothing || r3[1] != 0x003c) && break
                push!(parts, collect(r3[2]))
                p = r3[3]
            end
            s = _Seg(parts)
            put!(pending[1], pending[2], _segstring!(s; rich = false))
            pending = nothing
        end
    end
    if dr1 < typemax(Int)
        r1 = min(r1, dr1); c1 = min(c1, dc1); r2 = max(r2, dr2); c2 = max(c2, dc2)
    end
    for (key, v) in collect(cells)
        v == "" && delete!(cells, key)
    end
    _cells_grid(cells, r1, c1, r2, c2, cellrange)
end

function _xlerr(v)
    get(Dict(0x00 => "#NULL!", 0x07 => "#DIV/0!", 0x0f => "#VALUE!",
             0x17 => "#REF!", 0x1d => "#NAME?", 0x24 => "#NUM!",
             0x2a => "#N/A"), v, "#N/A")
end
