# File type, encoding, delimiter and the reader of delimited text: the
# counterparts of _xu_kind(), _xu_enc(), _xu_delim() and of Stata's
# `import delimited ..., varnames(nonames) stringcols(_all) bindquote(strict)`

# the first n bytes of a file
function _bytes(f::AbstractString, n::Integer)
    open(f, "r") do io
        read(io, n)
    end
end

"""
    _kind(file) -> "excel" | "markup" | "text"

The kind of a file from its first 512 bytes: an Excel workbook (OLE2 or
zip signature), an HTML or XML document (the first character that is not
blank, a line break or a byte-order mark is `<`) or text (`_xu_kind()`).
"""
function _kind(f::AbstractString)
    a = _bytes(f, 512)
    if length(a) >= 4
        a[1:4] == UInt8[208, 207, 17, 224] && return "excel"   # xls (OLE)
        a[1:4] == UInt8[80, 75, 3, 4]      && return "excel"   # xlsx (zip)
    end
    skip = (0, 9, 10, 13, 32, 187, 191, 239, 254, 255)
    for b in a
        b in skip && continue
        return b == 0x3c ? "markup" : "text"
    end
    return "text"
end

"""
    _encoding(file) -> String

The encoding of a text file as `_xu_enc()` detects it: a byte-order mark
(UTF-16LE, UTF-16BE, UTF-8), zero bytes at the even or odd positions of the
first 8192 bytes (UTF-16 without a byte-order mark), invalid UTF-8 (Latin-1)
or UTF-8.
"""
function _encoding(f::AbstractString)
    a = _bytes(f, 8192)
    n = length(a)
    if n >= 2
        a[1] == 255 && a[2] == 254 && return "utf-16le"
        a[1] == 254 && a[2] == 255 && return "utf-16be"
    end
    n >= 3 && a[1] == 239 && a[2] == 187 && a[3] == 191 && return "utf-8"
    if n >= 4
        z1 = count(i -> a[i] == 0, 2:2:(n - mod(n, 2)))
        z2 = count(i -> a[i] == 0, 1:2:(n - 1))
        z1 > n / 8 && z1 > 3 * z2 && return "utf-16le"
        z2 > n / 8 && z2 > 3 * z1 && return "utf-16be"
    end
    # invalid UTF-8 means Latin-1; a character cut at the end of a sample of
    # 8192 bytes is left out
    k = n
    if n == 8192
        while k > 1 && 128 <= a[k] < 192 && n - k < 3
            k -= 1
        end
        a[k] >= 192 && (k -= 1)
    end
    if k > 0
        isvalid(String, a[1:k]) || return "latin1"
    end
    return "utf-8"
end

# bytes in an encoding -> a UTF-8 String (a byte-order mark is dropped)
function _decode(b::Vector{UInt8}, enc::AbstractString)
    e = lowercase(replace(enc, r"[\s_]" => ""))
    if e in ("utf-16le", "utf16le", "utf-16be", "utf16be", "utf-16", "utf16")
        be = e in ("utf-16be", "utf16be")
        if e in ("utf-16", "utf16")
            be = !(length(b) >= 2 && b[1] == 0xff && b[2] == 0xfe)
        end
        n = length(b) ÷ 2
        u = Vector{UInt16}(undef, n)
        @inbounds for i in 1:n
            lo, hi = b[2i - 1], b[2i]
            u[i] = be ? (UInt16(lo) << 8) | hi : (UInt16(hi) << 8) | lo
        end
        !isempty(u) && u[1] == 0xfeff && (u = u[2:end])
        return _utf16(u)
    elseif e in ("latin1", "latin-1", "iso-8859-1", "iso88591", "windows-1252",
                 "cp1252", "8859-1")
        io = IOBuffer()
        for x in b
            print(io, Char(x))
        end
        return String(take!(io))
    else
        s = String(copy(b))
        startswith(s, "﻿") && (s = s[4:end])
        return s
    end
end

# UTF-16 code units -> String (unpaired surrogates become U+FFFD)
function _utf16(u::Vector{UInt16})
    io = IOBuffer()
    i = 1
    n = length(u)
    while i <= n
        c = u[i]
        if 0xd800 <= c <= 0xdbff && i < n && 0xdc00 <= u[i + 1] <= 0xdfff
            print(io, Char(0x10000 + ((UInt32(c) - 0xd800) << 10) +
                           (UInt32(u[i + 1]) - 0xdc00)))
            i += 2
        else
            print(io, 0xd800 <= c <= 0xdfff ? '�' : Char(c))
            i += 1
        end
    end
    String(take!(io))
end

"""
    _delimiter(file, enc) -> "tab" | ";" | "|" | ","

The delimiter of a text file as `_xu_delim()` detects it: in the first 50
non-blank lines of the first 16384 bytes, without quoted strings, the
delimiter whose most common (nonzero) count per line is shared by the most
lines (ties: tab, semicolon, pipe, comma).
"""
function _delimiter(f::AbstractString, enc::AbstractString)
    a = _bytes(f, 16384)
    isempty(a) && return ","
    b = (enc != "" && enc != "utf-8") ? _decode(a, enc) : String(copy(a))
    b = replace(b, r"\"[^\"]*\"" => "")
    b = replace(b, "\r" => "")
    L = [l for l in split(b, '\n'; keepempty = false) if strip(l, ' ') != ""]
    length(L) > 50 && (L = L[1:50])
    isempty(L) && return ","
    d = ('\t', ';', '|', ',')
    best, bj = 0, 4
    for j in 1:4
        c = Int[]
        for l in L
            k = count(==(d[j]), l)
            # Mata's tokens() returns the delimiters as tokens: a line that
            # is a single delimiter is one token, i.e. no count
            ntok = _ntokens(l, d[j])
            push!(c, ntok > 1 ? k : 0)
        end
        c = filter(>(0), c)
        isempty(c) && continue
        k = maximum(count(==(x), c) for x in c)
        if k > best
            best, bj = k, j
        end
    end
    return bj == 1 ? "tab" : string(d[bj])
end

# the number of tokens of Mata's tokens(s, d): the delimiters and the runs
# of other characters between them
function _ntokens(s::AbstractString, d::Char)
    n = 0
    prev = true    # the previous character was a delimiter (or the start)
    for ch in s
        if ch == d
            n += 1
            prev = true
        else
            prev && (n += 1)
            prev = false
        end
    end
    n
end

"""
    _read_delimited(file, enc, delims) -> (grid, varnames)

Reads delimited text as a matrix of strings as Stata's `import delimited
..., varnames(nonames) stringcols(_all) bindquote(strict)` does: quotes bind
the delimiters and line breaks between them (a field that starts with a
quote loses it and the closing quote, `""` is a quote; a line break within
quotes is kept as in the file, CR LF or LF), empty lines are skipped,
lines end with LF, CR or CR LF, and the number of columns is the
largest number of fields of a line. The variables are named `v1`, `v2`, ...
"""
function _read_delimited(f::AbstractString, enc::AbstractString, delims)
    s = _decode(read(f), enc == "" ? "utf-8" : enc)
    dset = Set{UInt8}(UInt8(c) for c in delims)
    rows = Vector{Vector{String}}()
    b = codeunits(s)
    n = length(b)
    i = 1
    field = IOBuffer()
    row = String[]
    inq = false
    started = false       # the record has characters
    function endfield!()
        push!(row, _unquote(String(take!(field))))
    end
    while i <= n
        c = b[i]
        if c == UInt8('"')
            inq = !inq
            write(field, c)
            started = true
            i += 1
        elseif !inq && c in dset
            endfield!()
            started = true
            i += 1
        elseif c == UInt8('\n') || c == UInt8('\r')
            crlf = c == UInt8('\r') && i < n && b[i + 1] == UInt8('\n')
            if inq
                # a line break within quotes is kept as in the file
                write(field, c)
                crlf && write(field, UInt8('\n'))
            else
                if started
                    endfield!()
                    push!(rows, row)
                end
                row = String[]
                started = false
            end
            i += crlf ? 2 : 1
        else
            write(field, c)
            started = true
            i += 1
        end
    end
    if started
        endfield!()
        push!(rows, row)
    end
    k = isempty(rows) ? 0 : maximum(length, rows)
    G = fill("", length(rows), k)
    for (r, x) in enumerate(rows), (j, v) in enumerate(x)
        G[r, j] = v
    end
    return G, ["v$j" for j in 1:k]
end

# a field that starts with a quote loses it and a closing quote; "" is "
function _unquote(f::String)
    startswith(f, '"') || return f
    g = f[2:end]
    endswith(g, '"') && (g = g[1:prevind(g, lastindex(g))])
    replace(g, "\"\"" => "\"")
end
