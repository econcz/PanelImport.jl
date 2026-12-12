# Time periods: Stata's %t numbering, the period parser (_xu_per() and its
# helpers) and the displays of the periods.
#
# Missing values of Stata (`.`) are represented by +Inf, which keeps Stata's
# comparisons: a missing value is larger than any number, equal to itself,
# sorts last and stays missing in arithmetic.

const MV = Inf
ismv(x::Real) = !(x < MV)

const _D0 = Date(1960, 1, 1)

# Stata's date functions
_yh(y, h) = (ismv(y) || ismv(h)) ? MV : (y - 1960) * 2 + h - 1
_yq(y, q) = (ismv(y) || ismv(q)) ? MV : (y - 1960) * 4 + q - 1
_ym(y, m) = (ismv(y) || ismv(m)) ? MV : (y - 1960) * 12 + m - 1
_yw(y, w) = (ismv(y) || ismv(w)) ? MV : (y - 1960) * 52 + w - 1

function _mdy(m, d, y)
    (ismv(m) || ismv(d) || ismv(y)) && return MV
    (m == trunc(m) && d == trunc(d) && y == trunc(y)) || return MV
    (1 <= m <= 12 && 1 <= d <= 31 && 100 <= y <= 9999) || return MV
    d > Dates.daysinmonth(Int(y), Int(m)) && return MV
    Float64(Dates.value(Date(Int(y), Int(m), Int(d)) - _D0))
end

_tddate(t) = _D0 + Day(Int(t))
_day(t)   = ismv(t) ? MV : Float64(Dates.day(_tddate(t)))
_month(t) = ismv(t) ? MV : Float64(Dates.month(_tddate(t)))
_year(t)  = ismv(t) ? MV : Float64(Dates.year(_tddate(t)))

# Stata's mod() (x - y * floor(x / y)) with missing values
_smod(x, y) = (ismv(x) || ismv(y)) ? MV : x - y * floor(x / y)

const _MONTHS = ("january", "february", "march", "april", "may", "june",
                 "july", "august", "september", "october", "november",
                 "december")

function _mon(m::AbstractString)
    m == "sept" && return 9
    length(m) < 3 && return 0
    for i in 1:12
        startswith(_MONTHS[i], m) && return i
    end
    return 0
end

function _roman(r::AbstractString)
    r == "i"   && return 1.0
    r == "ii"  && return 2.0
    r == "iii" && return 3.0
    r == "iv"  && return 4.0
    return MV
end

function _mk(y, f, k)
    (ismv(y) || ismv(k)) && return MV
    f == 1  && return y
    f == 2  && return 1 <= k <= 2  ? _yh(y, k) : MV
    f == 4  && return 1 <= k <= 4  ? _yq(y, k) : MV
    f == 12 && return 1 <= k <= 12 ? _ym(y, k) : MV
    f == 52 && return 1 <= k <= 52 ? _yw(y, k) : MV
    return MV
end

"""
    _freq(s) -> 1, 2, 4, 12, 52, 365 or MV

The frequency of `tfrequency()` from its first letter: Y (or A), H (or S),
Q, M, W, D.
"""
function _freq(s)
    (s === nothing || s == "") && return MV
    t = lowercase(first(strip(string(s)), 1))
    t == "" && return MV
    (t == "y" || t == "a") && return 1.0
    (t == "h" || t == "s") && return 2.0
    t == "q" && return 4.0
    t == "m" && return 12.0
    t == "w" && return 52.0
    t == "d" && return 365.0
    throw(PanelImportError("tfrequency() must be Y, H, Q, M, W or D"; code = 198))
end

function _fname(f)
    f == 1  && return "year"
    f == 2  && return "halfyear"
    f == 4  && return "quarter"
    f == 12 && return "month"
    f == 52 && return "week"
    return "date"
end

function _fadj(f)
    f == 1  && return "yearly"
    f == 2  && return "half-yearly"
    f == 4  && return "quarterly"
    f == 12 && return "monthly"
    f == 52 && return "weekly"
    return "daily"
end

# Stata's %t display of a period: 2020, 2020h1, 2020q1, 2020m1, 2020w5,
# 01jan2020
function _tdisplay(t, f)
    ismv(t) && return "."
    t = Int(t)
    f == 1  && return string(t)
    f == 2  && return string(1960 + fld(t, 2), "h", mod(t, 2) + 1)
    f == 4  && return string(1960 + fld(t, 4), "q", mod(t, 4) + 1)
    f == 12 && return string(1960 + fld(t, 12), "m", mod(t, 12) + 1)
    f == 52 && return string(1960 + fld(t, 52), "w", mod(t, 52) + 1)
    return _tdstr(_tddate(t))
end

# the label of tstring: 2020, 2020-H1, 2020-Q1, 2020-M1, 2020-W5, 2020-01-31
function _tlabel(t, f)
    ismv(t) && return ""
    f == 1   && return string(Int(t))
    f == 365 && return Dates.format(_tddate(t), "yyyy-mm-dd")
    s = _tdisplay(t, f)
    uppercase(replace(s, r"^(\d{4})([hqmw])(\d+)$" => s"\1-\2\3"))
end

# the first day of a period (Stata's weeks: week w of year y starts on
# 1 January + 7(w - 1))
function _tdate(t, f)
    t = Int(t)
    f == 365 && return _tddate(t)
    f == 1   && return Date(t, 1, 1)
    f == 2   && return Date(1960 + fld(t, 2), 6 * mod(t, 2) + 1, 1)
    f == 4   && return Date(1960 + fld(t, 4), 3 * mod(t, 4) + 1, 1)
    f == 12  && return Date(1960 + fld(t, 12), mod(t, 12) + 1, 1)
    return Date(1960 + fld(t, 52), 1, 1) + Day(7 * mod(t, 52))
end

# --------------------------------------------------------------------------
# masks of tformat(): the subset of Stata's date(), weekly(), monthly(),
# quarterly(), halfyearly() and yearly() used for periods
# --------------------------------------------------------------------------

function _mask(s::AbstractString, mask::AbstractString)
    M = uppercase(mask)
    if occursin('D', M)
        t = _maskparse(s, M, 'D'); return ismv(t) ? (MV, MV) : (t, 365.0)
    elseif occursin('W', M)
        t = _maskparse(s, M, 'W'); return ismv(t) ? (MV, MV) : (t, 52.0)
    elseif occursin('M', M)
        t = _maskparse(s, M, 'M'); return ismv(t) ? (MV, MV) : (t, 12.0)
    elseif occursin('Q', M)
        t = _maskparse(s, M, 'Q'); return ismv(t) ? (MV, MV) : (t, 4.0)
    elseif occursin('H', M)
        t = _maskparse(s, M, 'H'); return ismv(t) ? (MV, MV) : (t, 2.0)
    end
    t = _maskparse(s, M, 'Y')
    return ismv(t) ? (MV, MV) : (t, 1.0)
end

function _maskparse(s0::AbstractString, M::AbstractString, kind::Char)
    # the letters of the mask (Y, M, D, Q, H, W) with an optional century
    # before Y (e.g. 19Y or 20Y)
    cent = MV
    elems = Char[]
    for mm in eachmatch(r"(\d\d)?([YMDQHW])", M)
        mm[1] !== nothing && mm[2] == "Y" && (cent = parse(Float64, mm[1]))
        push!(elems, mm[2][1])
    end
    isempty(elems) && return MV
    s = lowercase(strip(s0))
    toks = [x.match for x in eachmatch(r"\d+|[a-z]+", s)]
    # letters are month names (for M) or separators (q, h, w, ...)
    vals = Any[]
    for t in toks
        if isdigit(t[1])
            push!(vals, t)
        elseif _mon(t) > 0 && 'M' in elems
            push!(vals, _mon(t))
        end
    end
    # a run of digits without separators split by the widths of the mask
    if length(vals) == 1 && vals[1] isa AbstractString && length(elems) > 1
        d = vals[1]
        w = [e == 'Y' ? (ismv(cent) ? 4 : 2) : (e in ('Q', 'H') ? 1 : 2) for e in elems]
        if sum(w) == length(d)
            vals = Any[]
            p = 1
            for k in w
                push!(vals, d[p:p + k - 1]); p += k
            end
        end
    end
    length(vals) == length(elems) || return MV
    y = m_ = d_ = q = h = w_ = MV
    for (e, v) in zip(elems, vals)
        x = v isa Integer ? Float64(v) : parse(Float64, v)
        if e == 'Y'
            if v isa AbstractString && length(v) <= 2
                ismv(cent) && return MV
                x = 100 * cent + x
            end
            y = x
        elseif e == 'M'; m_ = x
        elseif e == 'D'; d_ = x
        elseif e == 'Q'; q = x
        elseif e == 'H'; h = x
        elseif e == 'W'; w_ = x
        end
    end
    kind == 'D' && return _mdy(m_, d_, y)
    kind == 'W' && return _mk(y, 52, w_)
    kind == 'M' && return _mk(y, 12, m_)
    kind == 'Q' && return _mk(y, 4, q)
    kind == 'H' && return _mk(y, 2, h)
    return y
end

# --------------------------------------------------------------------------
# the parser of periods
# --------------------------------------------------------------------------

# Unicode-aware trimming as Stata's ustrtrim()
const _WS = r"^[\s\p{Z}]+|[\s\p{Z}]+$"
_utrim(s::AbstractString) = replace(s, _WS => "")

const _Y  = "(1[6-9]\\d\\d|2[0-2]\\d\\d)"
const _SP = "\\s?[-/._]?\\s?"
_re(s) = Regex(s)

const RE_DMY0   = r"^\d{1,2}[/.-]\d{1,2}[/.-]\d{4}"
const RE_DMY1   = r"^(\d{1,2})([/.-])(\d{1,2})"
const RE_FOOT   = r"\s*(\*+|\([^)]*\)|\[[^\]]*\])$"
const RE_YEAR   = _re("^" * _Y * "(\\.0+)?(\\s?[epf])?\$")
const RE_FYM    = _re("^" * _Y * "\\s?[/-]\\s?(\\d{1,2})\$")
const RE_H1     = _re("^" * _Y * _SP * "[hs]([12])\$")
const RE_H2     = _re("^[hs]([12])" * _SP * _Y * "\$")
const RE_H3     = _re("^([12])[hs]" * _SP * _Y * "\$")
const RE_Q1     = _re("^" * _Y * _SP * "[qkt]([1-4])\$")
const RE_Q2     = _re("^[qkt]([1-4])" * _SP * _Y * "\$")
const RE_Q3     = _re("^([1-4])[qkt]" * _SP * _Y * "\$")
const RE_Q4     = _re("^" * _Y * _SP * "([1-4])[qkt]\$")
const RE_Q5     = _re("^(iv|iii|ii|i)" * _SP * _Y * "\$")
const RE_Q6     = _re("^" * _Y * _SP * "(iv|iii|ii|i)\$")
const RE_W1     = _re("^" * _Y * _SP * "w(\\d{1,2})\$")
const RE_W2     = _re("^w(\\d{1,2})" * _SP * _Y * "\$")
const RE_M1     = _re("^" * _Y * _SP * "m(\\d{1,2})\$")
const RE_M2     = _re("^m(\\d{1,2})" * _SP * _Y * "\$")
const RE_M3     = _re("^(\\d{1,2})[-/.]" * _Y * "\$")
const RE_M4     = _re("^([a-z]+)\\.?" * _SP * "(\\d{4}|\\d\\d)\$")
const RE_M5     = _re("^" * _Y * _SP * "([a-z]+)\\.?\$")
const RE_D1     = _re("^" * _Y * "-(\\d{1,2})-(\\d{1,2})([ t].*)?\$")
const RE_D2     = _re("^(\\d{1,2})([/.-])(\\d{1,2})[/.-]" * _Y * "( .*)?\$")
const RE_D3     = _re("^(\\d{1,2})[-/ ]?([a-z]+)\\.?[-/ ]?" * _Y * "\$")
const RE_D4     = _re("^([a-z]+)\\.? (\\d{1,2}),? " * _Y * "\$")
const RE_FY     = r"^(1[6-9]|2[0-2])\d\d\s?[/-]\s?\d\d$"

_num(s) = something(tryparse(Float64, s), MV)

"""
    _dmy(cells) -> 1 (day-month-year) or 2 (month-day-year)

The order of day and month of a set of cells (`_xu_dmy()`): a value above
12 shows it; otherwise dots mean day first, then the order that makes every
date the first of a month, then month-day-year.
"""
function _dmy(s0::AbstractVector{<:AbstractString})
    s = [x for x in (_utrim(y) for y in s0) if occursin(RE_DMY0, x)]
    isempty(s) && return 2
    a = Float64[]; b = Float64[]
    dot = 0
    for x in s
        m = match(RE_DMY1, x)
        push!(a, _num(m[1])); push!(b, _num(m[3]))
        dot += m[2] == "."
    end
    any(>(12), a) && return 1
    any(>(12), b) && return 2
    dot > 0 && return 1
    all(==(1), a) && !all(==(1), b) && return 1
    all(==(1), b) && !all(==(1), a) && return 2
    return 2
end

"""
    _per(cell, dmy, mask) -> (t, f)

The period of a cell (`_xu_per()`): the Stata date `t` and the frequency `f`
(1, 2, 4, 12, 52 or 365), or `(MV, MV)`.
"""
function _per(s0::AbstractString, dmy::Integer, mask::AbstractString)
    mask != "" && return _mask(_utrim(s0), mask)
    s = lowercase(_utrim(s0))
    s == "" && return (MV, MV)
    s = replace(s, r"[\s\p{Z}]+" => " ")
    s = replace(s, RE_FOOT => "")
    # years, possibly marked as estimates or forecasts: 2020, 2020e
    (m = match(RE_YEAR, s)) !== nothing && return (_num(m[1]), 1.0)
    # fiscal years 2013/14 and months 2020-01, 2020/1
    if (m = match(RE_FYM, s)) !== nothing
        y = _num(m[1]); k = _num(m[2])
        (k > 12 || k == 0) && k == mod(y + 1, 100) && return (y, 1.0)
        1 <= k <= 12 && return (_ym(y, k), 12.0)
        return (MV, MV)
    end
    # half years
    (m = match(RE_H1, s)) !== nothing && return (_yh(_num(m[1]), _num(m[2])), 2.0)
    (m = match(RE_H2, s)) !== nothing && return (_yh(_num(m[2]), _num(m[1])), 2.0)
    (m = match(RE_H3, s)) !== nothing && return (_yh(_num(m[2]), _num(m[1])), 2.0)
    # quarters
    (m = match(RE_Q1, s)) !== nothing && return (_yq(_num(m[1]), _num(m[2])), 4.0)
    (m = match(RE_Q2, s)) !== nothing && return (_yq(_num(m[2]), _num(m[1])), 4.0)
    (m = match(RE_Q3, s)) !== nothing && return (_yq(_num(m[2]), _num(m[1])), 4.0)
    (m = match(RE_Q4, s)) !== nothing && return (_yq(_num(m[1]), _num(m[2])), 4.0)
    (m = match(RE_Q5, s)) !== nothing && return (_yq(_num(m[2]), _roman(m[1])), 4.0)
    (m = match(RE_Q6, s)) !== nothing && return (_yq(_num(m[1]), _roman(m[2])), 4.0)
    # weeks
    if (m = match(RE_W1, s)) !== nothing
        k = _mk(_num(m[1]), 52, _num(m[2])); return ismv(k) ? (MV, MV) : (k, 52.0)
    end
    if (m = match(RE_W2, s)) !== nothing
        k = _mk(_num(m[2]), 52, _num(m[1])); return ismv(k) ? (MV, MV) : (k, 52.0)
    end
    # months
    if (m = match(RE_M1, s)) !== nothing
        k = _mk(_num(m[1]), 12, _num(m[2])); return ismv(k) ? (MV, MV) : (k, 12.0)
    end
    if (m = match(RE_M2, s)) !== nothing
        k = _mk(_num(m[2]), 12, _num(m[1])); return ismv(k) ? (MV, MV) : (k, 12.0)
    end
    if (m = match(RE_M3, s)) !== nothing
        k = _mk(_num(m[2]), 12, _num(m[1])); return ismv(k) ? (MV, MV) : (k, 12.0)
    end
    if (m = match(RE_M4, s)) !== nothing
        mo = _mon(m[1])
        y = _num(m[2])
        y < 100 && (y += y <= 50 ? 2000 : 1900)
        mo > 0 && return (_ym(y, mo), 12.0)
    end
    if (m = match(RE_M5, s)) !== nothing
        mo = _mon(m[2])
        mo > 0 && return (_ym(_num(m[1]), mo), 12.0)
    end
    # days
    if (m = match(RE_D1, s)) !== nothing
        d = _mdy(_num(m[2]), _num(m[3]), _num(m[1]))
        return ismv(d) ? (MV, MV) : (d, 365.0)
    end
    if (m = match(RE_D2, s)) !== nothing
        a = _num(m[1]); b = _num(m[3]); y = _num(m[4])
        o = dmy
        o == 0 && (o = a > 12 ? 1 : (b > 12 ? 2 : (m[2] == "." ? 1 : 2)))
        d = o == 1 ? _mdy(b, a, y) : _mdy(a, b, y)
        return ismv(d) ? (MV, MV) : (d, 365.0)
    end
    if (m = match(RE_D3, s)) !== nothing
        mo = _mon(m[2])
        if mo > 0
            d = _mdy(mo, _num(m[1]), _num(m[3]))
            return ismv(d) ? (MV, MV) : (d, 365.0)
        end
    end
    if (m = match(RE_D4, s)) !== nothing
        mo = _mon(m[1])
        if mo > 0
            d = _mdy(mo, _num(m[2]), _num(m[3]))
            return ismv(d) ? (MV, MV) : (d, 365.0)
        end
    end
    return (MV, MV)
end

# sub-period labels under a row of years: Q1, 1Q, I-IV, H1, S2, M01, Jan
function _sub(s0::AbstractString)
    s = replace(lowercase(_utrim(s0)), r"[\s\p{Z}.]+" => "")
    s == "" && return (MV, MV)
    (m = match(r"^[qkt]([1-4])$", s)) !== nothing && return (4.0, _num(m[1]))
    (m = match(r"^([1-4])[qkt]$", s)) !== nothing && return (4.0, _num(m[1]))
    occursin(r"^(iv|iii|ii|i)$", s) && return (4.0, _roman(s))
    (m = match(r"^[hs]([12])$", s)) !== nothing && return (2.0, _num(m[1]))
    (m = match(r"^([12])[hs]$", s)) !== nothing && return (2.0, _num(m[1]))
    if (m = match(r"^m(\d{1,2})$", s)) !== nothing
        k = _num(m[1])
        return 1 <= k <= 12 ? (12.0, k) : (MV, MV)
    end
    if occursin(r"^[a-z]+$", s)
        k = _mon(s)
        k > 0 && return (12.0, Float64(k))
    end
    return (MV, MV)
end

# days that are all first (or all last) days of months become months,
# quarters, half years or years; tfrequency() converts days directly
function _days!(P::Matrix{Float64}, F::Float64, mask::AbstractString)
    i = findall(==(365.0), view(P, :, 2))
    isempty(i) && return P
    t = P[i, 1]
    m = _month.(t)
    y = _year.(t)
    if !ismv(F) && F != 365
        F == 1  && (P[i, 1] .= y; P[i, 2] .= 1)
        F == 2  && (P[i, 1] .= _yh.(y, ceil.(m ./ 6)); P[i, 2] .= 2)
        F == 4  && (P[i, 1] .= _yq.(y, ceil.(m ./ 3)); P[i, 2] .= 4)
        F == 12 && (P[i, 1] .= _ym.(y, m); P[i, 2] .= 12)
        return P
    end
    (F == 365 || mask != "") && return P
    d = _day.(t)
    nx = _day.(t .+ 1)
    first_ = all(==(1), d)
    last_ = all(==(1), nx)
    (!first_ && !last_) && return P
    if first_
        if all(==(1), m)
            P[i, 1] .= y; P[i, 2] .= 1
        elseif all(x -> x == 1 || x == 7, m)
            P[i, 1] .= _yh.(y, ceil.(m ./ 6)); P[i, 2] .= 2
        elseif all(x -> mod(x, 3) == 1, m)
            P[i, 1] .= _yq.(y, ceil.(m ./ 3)); P[i, 2] .= 4
        else
            P[i, 1] .= _ym.(y, m); P[i, 2] .= 12
        end
    else
        if all(==(12), m)
            P[i, 1] .= y; P[i, 2] .= 1
        elseif all(x -> x == 6 || x == 12, m)
            P[i, 1] .= _yh.(y, ceil.(m ./ 6)); P[i, 2] .= 2
        elseif all(x -> mod(x, 3) == 0, m)
            P[i, 1] .= _yq.(y, ceil.(m ./ 3)); P[i, 2] .= 4
        else
            P[i, 1] .= _ym.(y, m); P[i, 2] .= 12
        end
    end
    return P
end

"""
    _perv(cells, mask, F) -> Matrix (n × 2)

The periods of a vector of cells (`_xu_perv()`): the order of day and month
from all of them, fiscal years when every YYYY/YY cell is followed by the
next year, and days converted to lower frequencies.
"""
function _perv(s::AbstractVector{<:AbstractString}, mask::AbstractString, F::Float64)
    n = length(s)
    P = fill(MV, n, 2)
    dmy = _dmy(s)
    for i in 1:n
        s[i] == "" && continue
        t, f = _per(s[i], dmy, mask)
        P[i, 1] = t; P[i, 2] = f
    end
    if mask == ""
        st = [_utrim(x) for x in s]
        fy = [occursin(RE_FY, x) for x in st]
        if sum(fy) >= 2
            k = true
            for i in 1:n
                fy[i] || continue
                a = _num(first(st[i], 4)); b = _num(last(st[i], 2))
                k = k && (mod(a + 1, 100) == b)
            end
            if k
                for i in 1:n
                    fy[i] && (P[i, 1] = _num(first(st[i], 4)); P[i, 2] = 1)
                end
            end
        end
    end
    return _days!(P, F, mask)
end

# the number of distinct periods
function _ndist(P::AbstractMatrix{Float64})
    s = Set{Tuple{Float64, Float64}}()
    for i in axes(P, 1)
        P[i, 2] < MV && push!(s, (P[i, 1], P[i, 2]))
    end
    length(s)
end

# periods from a row of years and the row of sub-labels below it
function _hdr2(a::AbstractVector{<:AbstractString}, b::AbstractVector{<:AbstractString},
               mask::AbstractString)
    n = length(a)
    P = fill(MV, n, 2)
    y = MV
    for c in 1:n
        pa = a[c] != "" ? _per(a[c], 0, mask) : (MV, MV)
        if pa[2] == 1
            y = pa[1]
        elseif a[c] != ""
            y = MV
        end
        sb = _sub(b[c])
        if sb[1] < MV && y < MV
            P[c, 1] = _mk(y, sb[1], sb[2]); P[c, 2] = sb[1]
        elseif pa[2] == 1 && b[c] == ""
            P[c, 1] = pa[1]; P[c, 2] = pa[2]
        end
    end
    return P
end

# periods of a higher frequency converted to the lower frequency F of
# tfrequency() in a long table
function _down(P0::Matrix{Float64}, F::Float64)
    P = copy(P0)
    for i in axes(P, 1)
        f = P[i, 2]
        (ismv(f) || f <= F || f > 12) && continue
        mod(f, F) != 0 && continue
        ismv(P[i, 1]) && continue
        y = floor(P[i, 1] / f) + 1960
        k = _smod(P[i, 1], f)
        if F == 1
            P[i, 1] = y; P[i, 2] = 1
        else
            P[i, 1] = (y - 1960) * F + floor(k * F / f); P[i, 2] = F
        end
    end
    return P
end

# the frequency: the most frequent one (ties: higher)
function _mode(f::AbstractVector{Float64})
    cnt = 0
    F = MV
    for h in (1.0, 2.0, 4.0, 12.0, 52.0, 365.0)
        k = count(==(h), f)
        if k > 0 && k >= cnt
            cnt = k
            F = h
        end
    end
    F
end
