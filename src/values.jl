# Values, names, columns and groups: _xu_dcscan(), _xu_num(), _xu_name(),
# _xu_dedup(), _xu_cols(), _xu_key(), _xu_group(), _xu_prefix(), _xu_regex()
# and their helpers

# options of a call that the parser reads (Stata's locals)
Base.@kwdef mutable struct _Opts
    panel::String = ""
    keep::String = ""
    series::String = ""
    labels::String = ""
    regex::String = ""
    encode::String = ""
    timevar::String = ""
    tformat::String = ""
    tfrequency::String = ""
    tstring::Bool = false
    generate::String = ""
    float::Bool = false
    ignore::String = ""
    percent::Bool = false
    dpcomma::Bool = false
    tostring::Bool = false
    missing::Vector{String} = String[]
    noempty::Bool = false
    aggregate::String = ""
    dlm::String = ""
    enc::String = ""
    dc::Bool = false                 # decimal commas found by _dcscan
    notes::Vector{String} = String[]
end

const RE_STRTOREAL = r"^\s*[+-]?(\d+\.?\d*|\.\d+)([eEdD][+-]?\d+)?\s*$"

"""
    _strtoreal(s) -> Float64

Stata's `strtoreal()`: a number (leading and trailing blanks, a sign, a
decimal point, an exponent with e or d) or a missing value (`MV`).
"""
function _strtoreal(s::AbstractString)
    occursin(RE_STRTOREAL, s) || return MV
    t = replace(strip(s), r"[dD]" => "e")
    x = tryparse(Float64, t)
    (x === nothing || !isfinite(x)) && return MV
    x
end

# commas are decimal separators in the whole table if no cell has a decimal
# point and some cell can only be read so (1,5; 0,123; 1.234,5), or in a
# file delimited by semicolons or pipes, where 15,278 is 15.278
function _dcscan!(G::AbstractMatrix{String}, o::_Opts)
    o.dc = false
    (o.dpcomma || isempty(G)) && return
    s = String[]
    for x in vec(G)
        y = replace(_utrim(x), r"[\s\p{Z}'%]" => "")
        occursin(r"^[(+-]?\d*[.,]\d", y) && push!(s, y)
    end
    isempty(s) && return
    dot = any(x -> occursin(r"^[(+-]?(\d*\.(\d{1,2}|\d{4,})|0\.\d+|\d{1,3}(,\d{3})+\.\d+)\)?$", x), s)
    dc = any(x -> occursin(r"^[(+-]?(\d*,(\d{1,2}|\d{4,})|0,\d+|\d{1,3}(\.\d{3})+,\d+)\)?$", x), s)
    if !dc && o.dlm in (";", "|")
        dc = any(x -> occursin(r"^[(+-]?\d{1,3}(,\d{3})+\)?$", x), s)
    end
    dc && !dot && (o.dc = true)
    return
end

const _MISSCODES = [".", "n/a", "na", "n.a.", "nan", "null", "none", "-", "--",
                    "---", "–", "—", "..", "...", "x", ":", "#n/a",
                    "#value!", "#div/0!", "#ref!", "#num!", "nd"]

"""
    _numv(cells, o) -> (x, miss)

The values of a vector of cells (`_xu_num()`) and the flags of the
missing-value codes.
"""
function _numv(s0::AbstractVector{<:AbstractString}, o::_Opts)
    n = length(s0)
    x = fill(MV, n)
    miss = falses(n)
    codes = Set(vcat(_MISSCODES, o.missing))
    for i in 1:n
        s = _utrim(s0[i])
        # flags after the value (12.3 p, : c) and footnote marks (12.3*)
        s = replace(s, r"^(\S+)[\s\p{Z}]+[A-Za-z]{1,3}$" => s"\1")
        s = replace(s, r"\*+$" => "")
        if lowercase(s) in codes
            miss[i] = true
            continue
        end
        s = replace(s, "−" => "-")
        for ch in o.ignore
            s = replace(s, ch => "")
        end
        s = replace(s, r"[\s\p{Z}']" => "")
        s = replace(s, r"^\((.+)\)$" => s"-\1")
        s = replace(s, r"%$" => "")
        if o.dpcomma
            s = replace(replace(s, "." => ""), "," => ".")
        elseif o.dc
            occursin(r"^[+-]?\d{1,3}(\.\d{3})+(,\d*)?$", s) && (s = replace(s, "." => ""))
            s = replace(s, "," => ".")
        else
            occursin(r"^[+-]?\d{1,3}(,\d{3})+(\.\d*)?$", s) && (s = replace(s, "," => ""))
        end
        v = _strtoreal(s)
        o.percent && v < MV && (v /= 100)
        x[i] = v
    end
    return x, miss
end

const _RESERVED = Set(["_all", "_b", "byte", "_coef", "_cons", "double", "float",
                       "if", "in", "int", "long", "_n", "_N", "_pi", "_pred",
                       "_rc", "_skip", "strl", "using", "with"])

"""
    _name(s, fb) -> String

A variable name from a header (`_xu_name()`): lower case, letters, digits
and underscores, without leading digits before a letter, at most 32
characters; `fb` if that is not a valid name.
"""
function _name(s::AbstractString, fb::AbstractString)
    n = replace(lowercase(s), r"[^\p{L}\p{N}_]" => "")
    n = replace(n, r"^[\p{N}_]+(?=\p{L})" => "")
    n = first(n, 32)
    (n == "" || !_isname(n) || n in _RESERVED || occursin(r"^str\d+$", n)) &&
        return String(fb)
    return n
end

# Stata's st_isname(): a letter or underscore followed by letters, digits
# and underscores, at most 32 characters
_isname(n::AbstractString) = length(n) <= 32 && occursin(r"^[\p{L}_][\p{L}\p{N}_]*$", n)

function _dedup(n0::Vector{String}, taken::Vector{String} = String[])
    n = copy(n0)
    u = Set(taken)
    for i in eachindex(n)
        b = n[i]
        k = 1
        while n[i] in u
            k += 1
            n[i] = first(b, 32 - length(string(k)) - 1) * "_" * string(k)
        end
        push!(u, n[i])
    end
    n
end

# Excel letters of the columns of a text file: 1 a, 27 aa
_letter(c::Integer) = lowercase(_colletters(c))

# the tokens of a column option: a string split at blanks, or the elements
# of a vector
function _tokens(spec)
    spec === nothing && return String[]
    spec isa AbstractString && return [String(x) for x in split(spec)]
    return [String(string(x)) for x in spec]
end
_spec(spec) = join(_tokens(spec), " ")

"""
    _cols(spec, nm, hd, lt, cn, opt) -> Vector{Int}

The positions (among the candidate columns) named in an option
(`_xu_cols()`): the names that the parser gives, the original variable
names, the cleaned header, `v#` (the position in the file) or the Excel
letter of a column of a text file. An element with blanks or other
characters is matched by its cleaned form.
"""
function _cols(spec::Vector{String}, nm, hd, lt, cn, opt::AbstractString)
    r = Int[]
    for t0 in spec
        t = lowercase(t0)
        k = 0
        for j in eachindex(nm)
            if t == lowercase(nm[j]) || t == lowercase(lt[j]) ||
               t == _name(hd[j], "") || t == "v" * string(cn[j]) ||
               (occursin(r"^v\d+$", lt[j]) && t == _letter(cn[j]))
                k = j
                break
            end
        end
        if k == 0 && occursin(r"[^a-z0-9_]", t)
            tn = _name(t, "")
            if tn != ""
                k = something(findfirst(j -> tn == lowercase(nm[j]) ||
                                             tn == _name(hd[j], ""), eachindex(nm)), 0)
            end
        end
        k == 0 && throw(PanelImportError("$opt: column $t not found"; code = 111))
        push!(r, k)
    end
    r
end

function _key(S::AbstractMatrix{String})
    k = fill("", size(S, 1))
    for j in axes(S, 2), i in axes(S, 1)
        k[i] *= "\x1f" * S[i, j]
    end
    k
end

# groups of keys numbered in sorted order
function _group(k::AbstractVector{<:AbstractString})
    n = length(k)
    g = zeros(Int, n)
    n == 0 && return g, 0
    o = sortperm(k)
    ng = 1
    g[o[1]] = 1
    for i in 2:n
        k[o[i]] != k[o[i - 1]] && (ng += 1)
        g[o[i]] = ng
    end
    g, ng
end

# the shortest prefix of the columns that, with x, identifies the rows
function _prefix(S::AbstractMatrix{String}, x::AbstractVector{<:AbstractString})
    for k in 1:size(S, 2)
        _, ng = _group(_key(hcat(S[:, 1:k], x)))
        ng == size(S, 1) && return k
    end
    size(S, 2)
end

# regex() keeps the rows where a cell matches
function _regexkeep(S::AbstractMatrix{String}, o::_Opts)
    o.regex == "" && return trues(size(S, 1))
    re = Regex(o.regex)
    [any(occursin(re, S[i, j]) for j in axes(S, 2)) for i in axes(S, 1)]
end

# encode() relabels the cells of a column matched by the alternatives of
# regex() (split at |, in order)
function _encode!(S::Matrix{String}, j::Integer, o::_Opts)
    (o.regex == "" || o.encode == "") && return
    alt = [String(a) for a in split(o.regex, '|'; keepempty = false)]
    enc = [String(strip(e, ' ')) for e in split(o.encode, '|'; keepempty = false)]
    for i in 1:min(length(alt), length(enc))
        re = Regex(alt[i])
        for k in axes(S, 1)
            occursin(re, S[k, j]) && (S[k, j] = enc[i])
        end
    end
end

# columns with more than one distinct value
_varies(S::AbstractMatrix{String}) = [length(unique(S[:, j])) > 1 for j in axes(S, 2)]

# whole numbers, constant within each group (missing values aside)
function _fixed(x::AbstractVector{Float64}, g::AbstractVector{Int})
    any(<(MV), x) || return false
    f = fill(MV, maximum(g))
    for i in eachindex(x)
        ismv(x[i]) && continue
        x[i] != floor(x[i]) && return false
        if ismv(f[g[i]])
            f[g[i]] = x[i]
        elseif f[g[i]] != x[i]
            return false
        end
    end
    true
end

# aggregate(): repeated rows of a unit and period combined
function _agg(X::Matrix{Float64}, u::Vector{Int}, ng::Int, a::AbstractString)
    A = fill(MV, ng, size(X, 2))
    Nn = zeros(Int, ng, size(X, 2))
    for i in axes(X, 1)
        g = u[i]
        for j in axes(X, 2)
            x = X[i, j]
            ismv(x) && continue
            if a == "first"
                Nn[g, j] == 0 && (A[g, j] = x)
            elseif a == "last"
                A[g, j] = x
            elseif a == "min"
                A[g, j] = Nn[g, j] > 0 ? min(A[g, j], x) : x
            elseif a == "max"
                A[g, j] = Nn[g, j] > 0 ? max(A[g, j], x) : x
            else
                A[g, j] = Nn[g, j] > 0 ? A[g, j] + x : x
            end
            Nn[g, j] += 1
        end
    end
    if a == "mean"
        for i in eachindex(A)
            A[i] = Nn[i] > 0 ? A[i] / Nn[i] : MV
        end
    end
    A
end
