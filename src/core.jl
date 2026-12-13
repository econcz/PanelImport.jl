# The parser of the grid: _xu_main() with _xu_grid(), _xu_esplit(),
# _xu_addstr(), _xu_addnum(), _xu_addtime(), _xu_label() and _xu_finish()

# a column of the result: numbers (Stata missing = MV) or strings
struct _Col
    name::String
    kind::Symbol                 # :num, :str or :time
    num::Vector{Float64}
    str::Vector{String}
    label::String
end

struct _Parsed
    cols::Vector{_Col}
    panelvar::Vector{String}
    keep::Vector{String}
    timevar::String
    varlist::Vector{String}
    layout::String
    header::Int
    F::Float64
    N_g::Int
    T::Int
    nonnumeric::Int
    duplicates::Int
    tnum::Vector{Float64}
end

# the trimmed grid (with the variable names as its first row if hdr)
function _grid(G0::AbstractMatrix{<:AbstractString}, vn::Vector{String}, hdr::Bool)
    G = String[_utrim(x) for x in G0]
    hdr && (G = vcat(reshape(String[_utrim(v) for v in vn], 1, :), G))
    G
end

_lab80(s) = first(s, 80)

function _addstr(n::String, s::Vector{String}, lab::AbstractString, auto::Bool)
    t = filter(!=(""), s)
    if auto && !isempty(t)
        x = _strtoreal.(t)
        if !any(ismv, x) && !any(v -> occursin(r"^0\d", v), t)
            return _Col(n, :num, _strtoreal.(s), String[], _lab80(lab))
        end
    end
    _Col(n, :str, Float64[], s, _lab80(lab))
end

_addnum(n::String, x::Vector{Float64}, lab::AbstractString) =
    _Col(n, :num, x, String[], _lab80(lab))

# Eurostat TSV: a first column "a,b,c\time" joins the identifiers
function _esplit(G::Matrix{String}, vn::Vector{String}, cc::Vector{Int}, o::_Opts)
    re = r"^[^\\,]+(,[^\\,]+)+\\[^\\]*$"
    R, C = size(G)
    for c in 1:min(C, 3)
        h = 0
        for r in 1:min(R, 100)
            if occursin(re, G[r, c])
                h = r
                break
            end
        end
        h == 0 && continue
        k = count(==(','), G[h, c])
        n = ok = 0
        for r in (h + 1):R
            G[r, c] == "" && continue
            n += 1
            ok += count(==(','), G[r, c]) == k
        end
        (n == 0 || ok < 0.9 * n) && continue
        H = fill("", R, k + 1)
        for r in 1:R
            if r == h
                H[r, :] = _split(G[r, c][1:prevind(G[r, c], findfirst('\\', G[r, c]))], k)
            elseif r > h && count(==(','), G[r, c]) == k
                H[r, :] = _split(G[r, c], k)
            else
                H[r, 1] = G[r, c]
            end
        end
        v1 = [vn[c] * (i == 1 ? "" : "_$i") for i in 1:(k + 1)]
        G2 = hcat(G[:, 1:(c - 1)], H, G[:, (c + 1):C])
        vn2 = vcat(vn[1:(c - 1)], v1, vn[(c + 1):end])
        cc2 = vcat(cc[1:(c - 1)], fill(cc[c], k + 1), cc[(c + 1):end])
        push!(o.notes, "the identifiers joined in column $c are split at the commas")
        return G2, vn2, cc2
    end
    return G, vn, cc
end

function _split(s0::AbstractString, k::Integer)
    p = fill("", k + 1)
    s = String(s0)
    for j in 1:k
        i = findfirst(',', s)
        p[j] = strip(s[1:(i - 1)], ' ')
        s = s[(i + 1):end]
    end
    p[k + 1] = strip(s, ' ')
    p
end

function _label(S::Matrix{String}, i::Integer, spec::Vector{String}, nm, hd, lt, cn)
    isempty(spec) && return ""
    k = _cols(spec, nm, hd, lt, cn, "labels()")
    l = ""
    for j in k
        S[i, j] != "" && (l = l * (l != "" ? "; " : "") * S[i, j])
    end
    l
end

_err(msg, code) = throw(PanelImportError(msg; code = code))

_seq(n) = collect(1:n)

"""
    _main(G0, vn0, hdr, o) -> _Parsed

Finds the header, the identifiers, the periods and the values in a grid of
strings and builds the panel (`_xu_main()`).
"""
function _main(G0::AbstractMatrix{<:AbstractString}, vn0::Vector{String}, hdr::Bool, o::_Opts)
    empty!(o.notes)
    mask = o.tformat
    F = _freq(o.tfrequency)
    G = _grid(G0, vn0, hdr)
    vn = copy(vn0)
    rr = findall(i -> any(!=(""), view(G, i, :)), 1:size(G, 1))
    isempty(rr) && _err("no data found", 2000)
    cc = findall(j -> any(!=(""), view(G, :, j)), 1:size(G, 2))
    G = G[rr, cc]
    vn = vn[cc]
    G, vn, cc = _esplit(G, vn, cc, o)
    _dcscan!(G, o)
    R, C = size(G)
    # wide: a header row (or two) with periods; long: a column of periods
    best = h = 0
    two = false
    Ph = fill(MV, C, 2)
    if o.timevar == ""
        for r in 1:min(R, 100)
            P = _perv(G[r, :], mask, F)
            cnt = _ndist(P)
            if cnt > best
                best, h, two, Ph = cnt, r, false, P
            end
            if r < R && mask == ""
                P2 = _hdr2(G[r, :], G[r + 1, :], mask)
                cnt = _ndist(P2[P2[:, 2] .> 1, :])
                if cnt >= 2 && _ndist(P2) > best
                    best, h, two, Ph = _ndist(P2), r, true, P2
                end
            end
        end
    end
    lc = tcol = 0
    nl = min(R, 500)
    named = 0
    if o.timevar != ""
        o.series != "" && _err("series() requires a wide table", 198)
        hd = fill("", C)
        target = _name(o.timevar, "-")
        # Last matching heading before the first observation, across columns.
        for r in 1:R
            count(!isempty, view(G, r, :)) < 2 && continue
            P = _perv(G[r, :], mask, 365.0)
            any(<(MV), view(P, :, 2)) && break
            for j in 1:C
                if _name(G[r, j], "") == target
                    named = r
                    fill!(hd, "")
                    hd[j] = G[r, j]
                    break
                end
            end
        end
        kv = _cols(_tokens(o.timevar), vn, hd, vn, cc, "timevar()")
        length(kv) != 1 && _err("timevar(): one column required", 198)
        tcol = kv[1]
        isempty(hd[tcol]) && (named = 0)
    else
        for j in 1:C
            P = _perv(G[1:nl, j], mask, F)
            k = count(<(MV), view(P, :, 2))
            if k >= 2 && k >= count(!=(""), view(G, 1:nl, j)) / 2
                cnt = _ndist(P)
                if cnt > lc
                    lc, tcol = cnt, j
                end
            end
        end
    end
    wide = o.timevar == "" && best >= 2 && best >= lc
    (!wide && tcol == 0) && _err("no time periods found in the header or in a column", 459)
    if wide
        return _wide(G, vn, cc, rr, hdr, h, two, Ph, F, o)
    end
    return _long(G, vn, cc, rr, hdr, tcol, named, F, o)
end

function _wide(G, vn, cc, rr, hdr, h, two, Ph, F, o)
    R, C = size(G)
    gen = o.generate
    tos = o.tostring
    nonnum = dup = 0
    d0 = h + 1 + two
    d0 > R && _err("no data rows below the header", 2000)
    Dr = collect(d0:R)
    # positional periods: years repeated (or merged) and tfrequency()
    if F < MV && F > 1 && F < 52 && !any(==(F), view(Ph, :, 2))
        k = 0
        for c in 1:C
            if Ph[c, 2] == 1
                k = c
            elseif k > 0 && G[h, c] == ""
                x, _ = _numv(G[Dr, c], o)
                any(<(MV), x) && (Ph[c, 1] = Ph[k, 1]; Ph[c, 2] = 1)
            elseif G[h, c] != ""
                k = 0
            end
        end
        pc = findall(==(1), view(Ph, :, 2))
        if length(pc) > length(unique(Ph[pc, 1]))
            tt = Ph[pc, 1]
            i = 1
            for j in eachindex(pc)
                if j > 1
                    i = (tt[j] == tt[j - 1] && pc[j] == pc[j - 1] + 1) ? i + 1 : 1
                end
                i > F && _err(@sprintf("more than %s columns for %s; use preformat() to drop totals",
                                       _g(F), _g(tt[j])), 198)
                Ph[pc[j], 1] = _mk(tt[j], F, i)
                Ph[pc[j], 2] = F
            end
        end
    end
    pc = findall(<(MV), view(Ph, :, 2))
    ismv(F) && (F = _mode(Ph[pc, 2]))
    sel = [c for c in pc if Ph[c, 2] == F]
    isempty(sel) && _err("no $(_fadj(F)) periods in the header", 459)
    length(sel) < length(pc) &&
        push!(o.notes, "$(length(pc) - length(sel)) column(s) of other frequencies (e.g. totals) left out")
    # one column per period, in time order
    ord = [sel[1]]
    for j in 2:length(sel)
        any(==(Ph[sel[j], 1]), Ph[ord, 1]) || push!(ord, sel[j])
    end
    length(ord) < length(sel) &&
        push!(o.notes, "$(length(sel) - length(ord)) column(s) with a repeated period left out")
    sel = ord[sortperm(Ph[ord, 1])]
    tt = Ph[sel, 1]
    nT = length(sel)
    # data rows: values (or missing codes) under the periods
    X = fill(MV, length(Dr), nT)
    M = falses(length(Dr), nT)
    for j in 1:nT
        x, m = _numv(G[Dr, sel[j]], o)
        X[:, j] = x
        M[:, j] = m
    end
    ok = [any((X[i, j] < MV) || M[i, j] for j in 1:nT) for i in eachindex(Dr)]
    for (i, r) in enumerate(Dr)
        ok[i] || continue
        ok[i] = count(j -> G[r, sel[j]] == G[h, sel[j]], 1:nT) < nT / 2
        if ok[i] && two
            ok[i] = count(j -> G[r, sel[j]] == G[h + 1, sel[j]], 1:nT) < nT / 2
        end
    end
    Dr = Dr[ok]
    X = X[ok, :]
    M = M[ok, :]
    isempty(Dr) && _err("no data rows below the header", 2000)
    Xs = G[Dr, sel]
    tos || (nonnum = count(i -> ismv(X[i]) && Xs[i] != "" && !M[i], eachindex(X)))
    # identifiers
    ic = [c for c in 1:C if ismv(Ph[c, 2]) && any(!=(""), G[Dr, c])]
    hd = fill("", length(ic))
    nm = fill("", length(ic))
    for j in eachindex(ic)
        hd[j] = G[h, ic[j]]
        hd[j] == "" && two && (hd[j] = G[h + 1, ic[j]])
        r = h - 1
        while r >= max(1, h - 3) && hd[j] == ""
            hd[j] = G[r, ic[j]]
            r -= 1
        end
        nm[j] = _name(hd[j], "v" * string(cc[ic[j]]))
    end
    nm = _dedup(nm)
    lt = vn[ic]
    S = G[Dr, ic]
    cn = cc[ic]
    # series(), panelvar(), keep()
    sc = 0
    if o.series != ""
        kv = _cols(_tokens(o.series), nm, hd, lt, cn, "series()")
        length(kv) != 1 && _err("series(): one column required", 198)
        sc = kv[1]
    end
    if o.panel != ""
        pcol = _cols(_tokens(o.panel), nm, hd, lt, cn, "panelvar()")
        pcol = filter(!=(sc), pcol)
    else
        pcol = filter(!=(sc), _seq(length(ic)))
    end
    # regex() and encode(): panel (and series) columns, or all identifiers
    if o.regex != ""
        kv = o.panel != "" ? (sc > 0 ? vcat(pcol, sc) : pcol) : _seq(length(ic))
        keep = _regexkeep(S[:, kv], o)
        for j in kv
            _encode!(S, j, o)
        end
        Dr = Dr[keep]; X = X[keep, :]; Xs = Xs[keep, :]; S = S[keep, :]
        isempty(Dr) && _err("no rows match regex()", 2000)
    end
    sv = sc > 0 ? S[:, sc] : fill("", length(Dr))
    kcol = Int[]
    if o.panel == "" && !isempty(pcol)
        kv = pcol[_varies(S[:, pcol])]
        isempty(kv) && (kv = [pcol[1]])
        o.keep == "" && (kcol = [c for c in pcol if !(c in kv)])
        pcol = kv[1:_prefix(S[:, kv], sv)]
    end
    if o.keep != ""
        kcol = _cols(_tokens(o.keep), nm, hd, lt, cn, "keep()")
        kcol = [c for c in kcol if !(c in pcol) && c != sc]
    end
    # the panel: units x periods (x series)
    key = !isempty(pcol) ? _key(S[:, pcol]) : string.(1:length(Dr))
    u, ng = _group(key)
    if sc > 0
        s, ns = _group(sv)
    else
        s, ns = ones(Int, length(Dr)), 1
    end
    N = ng * nT
    V = fill(MV, N, ns)
    Vs = fill("", tos ? N : 0, ns)
    Fl = falses(N, ns)
    rep = zeros(Int, ng)
    srep = zeros(Int, ns)
    for i in eachindex(Dr)
        rep[u[i]] == 0 && (rep[u[i]] = i)
        srep[s[i]] == 0 && (srep[s[i]] = i)
        base = (u[i] - 1) * nT .+ (1:nT)
        if Fl[base[1], s[i]]
            dup += 1
            continue
        end
        if tos
            Vs[base, s[i]] = Xs[i, :]
        else
            V[base, s[i]] = X[i, :]
        end
        Fl[base, s[i]] .= true
    end
    dup > 0 && push!(o.notes, "$dup repeated row(s) left out")
    # names
    pnm = (length(pcol) <= 1) ? ["unit"] : nm[pcol]
    knm = nm[kcol]
    tn = _fname(F)
    vnames = if sc > 0
        [first(gen * _name(sv[srep[j]], "v$j"), 32) for j in 1:ns]
    else
        [gen != "" ? gen : "value"]
    end
    tk = _dedup(vcat(pnm, knm, [tn], vnames))
    n1 = length(pnm)
    nk = length(knm)
    # the dataset
    idx = 1:N
    uu = [cld(i, nT) for i in idx]
    tv = [tt[mod(i - 1, nT) + 1] for i in idx]
    cols = _Col[]
    if !isempty(pcol)
        for j in 1:n1
            push!(cols, _addstr(tk[j], S[rep[uu], pcol[j]], hd[pcol[j]], true))
        end
    else
        push!(cols, _addstr(tk[1], string.(uu), "", true))
    end
    for j in 1:nk
        push!(cols, _addstr(tk[n1 + j], S[rep[uu], kcol[j]], hd[kcol[j]], true))
    end
    push!(cols, _Col(tk[n1 + nk + 1], :time, tv, String[], ""))
    labspec = _tokens(o.labels)
    for j in 1:ns
        lab = _label(S, srep[j], labspec, nm, hd, lt, cn)
        if tos
            push!(cols, _addstr(tk[n1 + nk + 1 + j], Vs[:, j], lab, false))
        else
            push!(cols, _addnum(tk[n1 + nk + 1 + j], V[:, j], lab))
        end
    end
    return _finish(cols, tk[1:n1], tk[(n1 + 1):(n1 + nk)], tk[n1 + nk + 1],
                   tk[(n1 + nk + 2):end], "wide", rr[h] - hdr, F, ng, nT,
                   nonnum, dup, tv, o)
end

function _long(G, vn, cc, rr, hdr, tcol, named, F, o)
    R, C = size(G)
    mask = o.tformat
    gen = o.generate
    tos = o.tostring
    nonnum = 0
    o.series != "" && _err("series() requires a wide table", 198)
    # Ignore dates in titles above a named header.
    times = G[:, tcol]
    times[1:named] .= ""
    P = _perv(times, mask, 365.0)
    daily = P[:, 2] .== 365
    _days!(P, F, mask)
    # the header is the row above the first period of any frequency, or the
    # row of the name of timevar() above it (before the frequency selection)
    d1 = findfirst(<(MV), view(P, :, 2))
    d1 === nothing && _err("no time periods found in the time column", 459)
    h = named > 0 ? named : d1 - 1
    F < MV && F <= 12 && !any(==(F), view(P, :, 2)) && (P = _down(P, F))
    ismv(F) && (F = _mode(P[:, 2]))
    Dr = F < MV ? findall(==(F), view(P, :, 2)) : Int[]
    if isempty(Dr)
        pf = filter(<(MV), P[:, 2])
        if F < MV && F <= 12 && any(>(12), pf)
            _err("$(_fadj(maximum(pf))) periods cannot be converted to $(_fadj(F)) periods", 459)
        end
        _err("no $(_fadj(F)) periods in the time column", 459)
    end
    nper = count(<(MV), view(P, :, 2))
    length(Dr) < nper &&
        push!(o.notes, "$(nper - length(Dr)) row(s) of other frequencies left out")
    ic = [c for c in 1:C if c != tcol && any(!=(""), G[Dr, c])]
    isempty(ic) && _err("no columns besides the time column", 2000)
    hd = [h > 0 ? G[h, c] : "" for c in ic]
    nm = _dedup([_name(hd[j], "v" * string(cc[ic[j]])) for j in eachindex(ic)])
    lt = vn[ic]
    cn = cc[ic]
    S = G[Dr, ic]
    tv = P[Dr, 1]
    # numeric columns (values) and text columns
    isnum = falses(length(ic))
    X = fill(MV, length(Dr), length(ic))
    for j in eachindex(ic)
        x, miss = _numv(S[:, j], o)
        X[:, j] = x
        ne = (S[:, j] .!= "") .& .!miss
        isnum[j] = count(<(MV), x) >= max(1, sum(ne) / 2)
        isnum[j] && !tos && (nonnum += count(ismv.(x) .& ne))
    end
    pcol = o.panel != "" ? _cols(_tokens(o.panel), nm, hd, lt, cn, "panelvar()") :
           findall(.!isnum)
    if o.regex != "" && !isempty(pcol)
        keep = _regexkeep(S[:, pcol], o)
        for j in pcol
            _encode!(S, j, o)
        end
        Dr = Dr[keep]; S = S[keep, :]; X = X[keep, :]; tv = tv[keep]
        isempty(Dr) && _err("no rows match regex()", 2000)
    end
    if o.panel == "" && !isempty(pcol)
        kv = pcol[_varies(S[:, pcol])]
        isempty(kv) && (kv = [pcol[1]])
        pcol = kv[1:_prefix(S[:, kv], _intstr.(tv))]
    end
    # one row per unit and period (aggregate() combines repeated rows)
    key = !isempty(pcol) ? _key(S[:, pcol]) : fill("", length(Dr))
    u, ng = _group(key .* "\x1f" .* _intstr.(tv))
    # A reported period takes precedence over converted days for this key.
    if F <= 12 && any(daily[Dr]) && !all(daily[Dr])
        reported = falses(ng)
        reported[u[.!daily[Dr]]] .= true
        keep = .!daily[Dr] .| .!reported[u]
        Dr = Dr[keep]; S = S[keep, :]; X = X[keep, :]
        tv = tv[keep]; u = u[keep]
    end
    rep = zeros(Int, ng)
    for i in eachindex(Dr)
        rep[u[i]] == 0 && (rep[u[i]] = i)
    end
    dup = length(Dr) - ng
    agg = o.aggregate
    if dup > 0 && agg != ""
        X[rep, :] = _agg(X, u, ng, agg)
        push!(o.notes, "$dup repeated row(s) combined by aggregate($agg)")
    elseif dup > 0
        push!(o.notes, "$dup repeated row(s) left out; aggregate() combines them")
    end
    rep = sort(rep)
    S = S[rep, :]
    X = X[rep, :]
    tv = tv[rep]
    N = length(rep)
    kcol = [j for j in eachindex(ic) if !(j in pcol) && !isnum[j]]
    idx = [j for j in eachindex(ic) if isnum[j] && !(j in pcol)]
    isempty(idx) && _err("no value columns next to the time column", 459)
    # whole numbers constant within the units next to varying values (e.g.
    # the decimals or the unit multiplier of SDMX files) are attributes
    if length(idx) > 1 && N > 2
        s = !isempty(pcol) ? _group(_key(S[:, pcol]))[1] : ones(Int, N)
        kv = [_fixed(X[:, j], s) for j in idx]
        if any(kv) && any(.!kv)
            push!(o.notes, "$(count(kv)) column(s) of whole numbers constant within the units kept as identifiers")
            kcol = sort(vcat(kcol, idx[kv]))
            idx = idx[.!kv]
        end
    end
    pnm = length(pcol) == 1 ? ["unit"] : nm[pcol]
    knm = nm[kcol]
    vnames = nm[idx]
    if gen != "" && !isempty(idx)
        vnames = length(idx) == 1 ? [gen] : [first(gen * v, 32) for v in vnames]
    end
    tn = _fname(F)
    tk = _dedup(vcat(pnm, knm, [tn], vnames))
    n1 = length(pnm)
    nk = length(knm)
    cols = _Col[]
    for j in 1:n1
        push!(cols, _addstr(tk[j], S[:, pcol[j]], hd[pcol[j]], true))
    end
    for j in 1:nk
        push!(cols, _addstr(tk[n1 + j], S[:, kcol[j]], hd[kcol[j]], true))
    end
    push!(cols, _Col(tk[n1 + nk + 1], :time, tv, String[], ""))
    for j in eachindex(idx)
        if tos
            push!(cols, _addstr(tk[n1 + nk + 1 + j], S[:, idx[j]], hd[idx[j]], false))
        else
            push!(cols, _addnum(tk[n1 + nk + 1 + j], X[:, idx[j]], hd[idx[j]]))
        end
    end
    nT = _group(_intstr.(tv))[2]
    ng = !isempty(pcol) ? _group(_key(S[:, pcol]))[2] : 1
    return _finish(cols, tk[1:n1], tk[(n1 + 1):(n1 + nk)], tk[n1 + nk + 1],
                   tk[(n1 + nk + 2):end], "long", h > 0 ? rr[h] - hdr : 0, F,
                   ng, nT, nonnum, dup, tv, o)
end

_intstr(t::Float64) = ismv(t) ? "." : string(round(Int, t))

# a number as Stata's %g displays a count
_g(x) = x == trunc(x) && abs(x) < 1e15 ? string(Int(x)) : string(x)

function _finish(cols::Vector{_Col}, pv, kv, tv, vv, lay, hrow, F, ng, nT,
                 nonnum, dup, tnum, o::_Opts)
    if o.noempty && !isempty(vv)
        N = length(tnum)
        all_ = trues(N)
        for c in cols
            c.name in vv || continue
            all_ .&= c.kind == :str ? (c.str .== "") : ismv.(c.num)
        end
        if any(all_)
            push!(o.notes, "$(count(all_)) observation(s) without values dropped")
            keep = .!all_
            cols = [_Col(c.name, c.kind, c.kind == :str ? c.num : c.num[keep],
                         c.kind == :str ? c.str[keep] : c.str, c.label) for c in cols]
            tnum = tnum[keep]
        end
    end
    return _Parsed(cols, collect(pv), collect(kv), tv, collect(vv), lay, hrow,
                   F, ng, nT, nonnum, dup, tnum)
end
