# Stata datasets (.dta) as grids of strings, as _xu_grid() makes them: the
# variable names form the header, strings are kept, numbers with a %t
# format are displayed in it (2020, 2020q1, 01jan2020) and other numbers
# are written in full; value labels are not applied.

function _read_dta(f::AbstractString)
    t = ReadStatTables.readstat(f; apply_value_labels = false)
    d = DataFrame(t)
    vn = String.(names(d))
    G = fill("", nrow(d), ncol(d))
    for (j, n) in enumerate(vn)
        col = d[!, n]
        col isa ReadStatTables.LabeledArray && (col = ReadStatTables.refarray(col))
        fmt = try
            String(colmetadata(d, n, "format"))
        catch
            ""
        end
        for i in 1:nrow(d)
            v = col[i]
            G[i, j] = v === Base.missing ? "" :
                      v isa AbstractString ? String(v) :
                      v isa Date ? _tdstr(v) :
                      v isa DateTime ? _tdstr(Date(v)) * Dates.format(v, " HH:MM:SS") :
                      v isa Real ? _dtanum(Float64(v), fmt) : string(v)
        end
    end
    G, vn
end

function _dtanum(x::Float64, fmt::AbstractString)
    isfinite(x) || return ""
    m = match(r"^%-?t([cCdwmqhy])", fmt)
    if m !== nothing && x == trunc(x)
        k = m[1]
        k == "y" && return string(Int(x))
        k == "h" && return _tdisplay(x, 2)
        k == "q" && return _tdisplay(x, 4)
        k == "m" && return _tdisplay(x, 12)
        k == "w" && return _tdisplay(x, 52)
        k == "d" && return _tdisplay(x, 365)
    end
    _xlnum(x)
end
