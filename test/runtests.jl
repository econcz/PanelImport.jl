# Regression and acceptance tests for PanelImport.jl 2.0.2 (the Julia port of
# Stata's xtimportu 2.0.2): the cases of the certification set of xtimportu
# with Stata's results, the examples of its help file and of the README and
# the manual, the period formats of its Methods, the readers and the options
using PanelImport
using DataFrames
using Dates
using Printf
using Test

# reference results of Stata 19 with xtimportu 2.0.2: 75 cases of its
# certification set whose inputs are small enough to ship (the full set of
# 97 cases, with larger files and old binary .xls workbooks, is run by the
# comparison runner of the ports)

const DATA = joinpath(@__DIR__, "data")
include(joinpath(DATA, "cases.jl"))

const KEYS = ["N", "N_g", "T", "header", "nonnumeric", "duplicates", "first",
              "last", "freq", "layout", "varlist", "timevar", "panelvar",
              "keep", "encoding", "delimiter"]

# the .meta file of Stata: the stored results and (name, num|str, label)
function readmeta(path)
    m = Dict{String, String}()
    v = Tuple{String, String, String}[]
    for line in readlines(path)
        p = split(line, '\t')
        if p[1] == "var"
            while length(p) < 4
                push!(p, "")
            end
            push!(v, (p[2], startswith(p[3], "str") ? "str" : "num", p[4]))
        else
            m[p[1]] = length(p) > 1 ? p[2] : ""
        end
    end
    m, v
end

# the cells of the result as Stata's oracle writes them
function cellstr(x, istime::Bool, freq::String)
    x === missing && return ""
    x isa AbstractString && return String(x)
    if istime
        x isa Integer && return string(x)
        d = x::Date
        y = year(d)
        freq == "daily"       && return Dates.format(d, "yyyy-mm-dd")
        freq == "monthly"     && return "$y-M$(month(d))"
        freq == "quarterly"   && return "$y-Q$((month(d) - 1) ÷ 3 + 1)"
        freq == "half-yearly" && return "$y-H$((month(d) - 1) ÷ 6 + 1)"
        return "$y-W$((dayofyear(d) - 1) ÷ 7 + 1)"
    end
    @sprintf("%.17g", Float64(x))
end

function same(a::AbstractString, b::AbstractString)
    a == b && return true
    x = tryparse(Float64, a); y = tryparse(Float64, b)
    (x === nothing || y === nothing || isnan(x) || isnan(y)) && return false
    abs(x - y) <= 1e-10 * max(1.0, abs(x), abs(y))
end

# compares a case with Stata: nothing if it agrees, else the difference
function check(c)
    rm, rv = readmeta(joinpath(DATA, "stata", c.id * ".meta"))
    file = joinpath(DATA, "in", c.file)
    if rm["rc"] != "0"
        try
            panelimport(file; type = c.type, quiet = true, c.options...)
            return "Stata fails (rc $(rm["rc"])), the port does not"
        catch e
            e isa PanelImportError || rethrow()
            string(e.code) == rm["rc"] || return "Stata fails with r($(rm["rc"])), the port with $(e.code)"
            endswith(e.message, " (r($(rm["rc"])))") || return "no (r($(rm["rc"]))) in the message"
            return nothing
        end
    end
    d = panelimport(file; type = c.type, quiet = true, c.options...)
    info = metadata(d, "panelimport")
    for k in KEYS
        string(info[k]) == rm[k] || return "$k: Stata $(repr(rm[k])), port $(repr(info[k]))"
    end
    names(d) == first.(rv) || return "variables: Stata $(first.(rv)), port $(names(d))"
    for (n, t, l) in rv
        kind = nonmissingtype(eltype(d[!, n])) <: AbstractString ? "str" : "num"
        kind == t || return "type of $n: Stata $t, port $kind"
        first(colmetadata(d, n, "label"), 80) == l || return "label of $n"
    end
    G, _ = PanelImport._read_delimited(joinpath(DATA, "stata", c.id * ".csv"), "utf-8", [','])
    size(G, 1) - 1 == nrow(d) || return "rows: Stata $(size(G, 1) - 1), port $(nrow(d))"
    for (i, r) in enumerate(eachrow(d)), (j, n) in enumerate(names(d))
        x = cellstr(r[n], n == info["timevar"], info["freq"])
        same(G[i + 1, j], x) || return "row $i, $n: Stata $(repr(G[i + 1, j])), port $(repr(x))"
    end
    return nothing
end

@testset "PanelImport.jl" begin

@testset "the package version is 2.0.2" begin
    @test pkgversion(PanelImport) == v"2.0.2"
end

@testset "cases of xtimportu 2.0.2 as Stata" begin
    for c in CASES
        r = check(c)
        r === nothing || @info "$(c.id): $r"
        @test r === nothing
    end
end

@testset "periods as the Methods of xtimportu" begin
    per(s) = PanelImport._per(s, 0, "")
    yq(y, q) = (y - 1960) * 4 + q - 1
    ym(y, m) = (y - 1960) * 12 + m - 1
    td(y, m, d) = Dates.value(Date(y, m, d) - Date(1960, 1, 1))
    for s in ("2020", "2020e", "2020*", "2020 (p)")
        @test per(s) == (2020.0, 1.0)
    end
    @test PanelImport._perv(["2019/20", "2020/21"], "", PanelImport.MV)[:, 1] == [2019, 2020]
    for s in ("2020H1", "2020S1", "H1 2020", "1H 2020")
        @test per(s) == ((2020 - 1960) * 2.0, 2.0)
    end
    for s in ("2020Q2", "2020-Q2", "Q2 2020", "2Q2020", "2020K2", "2020T2",
              "II 2020", "2020 II")
        @test per(s) == (yq(2020, 2), 4.0)
    end
    for s in ("2020M03", "2020-03", "03/2020", "Mar 2020", "March 2020",
              "Mar-20", "2020 March")
        @test per(s) == (ym(2020, 3), 12.0)
    end
    @test per("2020W05") == ((2020 - 1960) * 52 + 4.0, 52.0)
    @test per("W5 2020") == ((2020 - 1960) * 52 + 4.0, 52.0)
    for s in ("2020-01-31", "31/01/2020", "1/31/2020", "31.01.2020",
              "31jan2020", "January 31, 2020")
        @test per(s) == (td(2020, 1, 31), 365.0)
    end
    @test per("total") == (PanelImport.MV, PanelImport.MV)
    # days that are all first days of quarters are quarters
    P = PanelImport._perv(["1/1/2020", "4/1/2020", "7/1/2020"], "", PanelImport.MV)
    @test P[:, 2] == [4, 4, 4]
    # masks of tformat()
    @test PanelImport._per("2020 3", 0, "YQ") == (yq(2020, 3), 4.0)
    @test PanelImport._per("31.12.2020", 0, "DMY") == (td(2020, 12, 31), 365.0)
end

@testset "readers" begin
    I = joinpath(DATA, "in", "syn2")
    @test PanelImport._encoding(joinpath(I, "latin1.csv")) == "latin1"
    @test PanelImport._encoding(joinpath(I, "utf16be_nobom.txt")) == "utf-16be"
    @test PanelImport._delimiter(joinpath(I, "crlf.csv"), "utf-8") == ";"
    G, vn = PanelImport._read_delimited(joinpath(I, "qnl.csv"), "utf-8", [','])
    @test G[2, :] == ["A", "line1\nline2", "1", "2"]
    @test G[3, 2] == "x, y"
    @test vn == ["v1", "v2", "v3", "v4"]
    @test PanelImport._xlnum(0.118739205526814) == ".118739205526814"
    @test PanelImport._xlnum(-8.7) == "-8.699999999999999"
    @test PanelImport._xlnum(2020.0) == "2020"
    G, vn = PanelImport._read_excel(joinpath(DATA, "in", "syn2", "dates.xlsx"), 1, nothing)
    @test G[3, :] == ["id", "3/31/2020", "6/30/2020", "9/30/2020"]
    @test vn == ["A", "B", "C", "D"]
    # an old binary workbook (BIFF8)
    G, vn = PanelImport._read_excel(joinpath(DATA, "in", "wb3", "api.xls"), 1, nothing)
    @test G[4, 1:5] == ["Country Name", "Country Code", "Indicator Name",
                        "Indicator Code", "1960"]
    @test PanelImport._excel_sheets(joinpath(DATA, "in", "wb3", "api.xls")) ==
          ["Data", "Metadata - Countries", "Metadata - Indicators"]
end

@testset "examples of the help of xtimportu" begin
    E = joinpath(DATA, "examples")
    # Example 1: a wide Excel sheet, one column per year
    d = panelimport(joinpath(E, "grunfeld.xlsx"); generate = "invest",
                    float = true, quiet = true)
    @test size(d) == (200, 3)
    @test names(d) == ["unit", "year", "invest"]
    @test eltype(d.invest) == Union{Missing, Float32}
    @test d.invest[1:3] == Float32[317.6, 391.8, 410.6]
    # Example 2: a semicolon-delimited file with decimal commas
    mktempdir() do tmp
        f = joinpath(tmp, "gdp.csv")
        write(f, "Table 1. Real GDP growth, percent\n\n",
              "Country;2020Q1;2020Q2;2020Q3\nAustria;-2,4;-11,8;11,3\n",
              "Czechia;-3,1;-8,9;n/a\n\nNote: preliminary\n")
        d = panelimport(f; dpcomma = true, quiet = true)
        @test d.unit == repeat(["Austria", "Czechia"], inner = 3)
        @test d.quarter == repeat([Date(2020, 1, 1), Date(2020, 4, 1), Date(2020, 7, 1)], 2)
        @test isequal(d.value, [-2.4, -11.8, 11.3, -3.1, -8.9, missing])
        @test metadata(d, "panelimport")["header"] == 2
        # Example 5: the layout of the IMF World Economic Outlook database
        f = joinpath(tmp, "weo.xls")
        write(f, "WEO Country Code\tISO\tWEO Subject Code\tCountry\tSubject Descriptor\tUnits\t2020\t2021\tEstimates Start After\n",
              "935\tCZE\tNGDP_RPCH\tCzech Republic\tGross domestic product, constant prices\tPercent change\t-5.5\t3.5\t2021\n",
              "935\tCZE\tLUR\tCzech Republic\tUnemployment rate\tPercent of total labor force\t2.6\t2.8\t2021\n",
              "936\tSVK\tNGDP_RPCH\tSlovak Republic\tGross domestic product, constant prices\tPercent change\t-3.3\t4.9\t2021\n",
              "936\tSVK\tLUR\tSlovak Republic\tUnemployment rate\tPercent of total labor force\t6.7\tn/a\t2021\n",
              "\nInternational Monetary Fund, World Economic Outlook Database\n")
        d = panelimport(f; quiet = true)
        @test names(d) == ["weocountrycode", "iso", "weosubjectcode",
                           "estimatesstartafter", "year", "value"]
        w = panelimport(f; panel = "iso", keep = "country",
                        series = "weosubjectcode",
                        labels = ["subjectdescriptor", "units"], quiet = true)
        @test names(w) == ["unit", "country", "year", "lur", "ngdp_rpch"]
        @test colmetadata(w, "lur", "label") ==
              "Unemployment rate; Percent of total labor force"
        @test isequal(w.lur, [2.6, 2.8, 6.7, missing])
        # Example 6: selecting and renaming units
        r = panelimport(f; regex = "CZE|SVK", encode = "Czechia|Slovakia",
                        panel = "iso", series = "weosubjectcode", quiet = true)
        @test r.unit == ["Czechia", "Czechia", "Slovakia", "Slovakia"]
        @test metadata(r, "panelimport")["varlist"] == "lur ngdp_rpch"
    end
    # Example 3: a header of two rows, years over quarters
    d = panelimport(joinpath(E, "quarters.xlsx"); quiet = true)
    @test d.value == Float64.(1:12)
    @test metadata(d, "panelimport")["last"] == "2021q2"
    # Example 4: a long table of daily data
    d = panelimport(joinpath(E, "sp500.csv"); quiet = true)
    @test size(d) == (248, 3)
    @test d.date[1] == Date(2001, 1, 2)
    @test d.close[1] == 1283.27
end

@testset "examples of the README and the manual" begin
    T = joinpath(DATA, "in")
    # Example 7: a Eurostat TSV file with joined identifiers and flags
    d = panelimport(joinpath(T, "es", "gdp.tsv"); noempty = true, quiet = true)
    @test names(d) == ["unit", "freq", "unit_2", "na_item", "year", "value"]
    @test nrow(d) == 128
    @test d.year[1:3] == [1995, 1996, 1997]
    @test d.value[1:3] == [183629.2, 185944.9, 186913.0]
    @test metadata(d, "panelimport")["T"] == 51
    # Example 8: monthly data as yearly averages
    f = joinpath(T, "fred", "z", "monthly.csv")
    d = panelimport(f; tfrequency = "Y", aggregate = "mean", quiet = true)
    @test (nrow(d), metadata(d, "panelimport")["duplicates"]) == (79, 868)
    @test d.year[1:3] == [1948, 1949, 1950]
    @test isapprox(d.unrate[1:3], [3.75, 6.05, 5.208333333333333]; rtol = 1e-12)
    d = panelimport(f; tfrequency = "Y", quiet = true)
    @test d.unrate[1:3] == [3.4, 4.3, 6.5]
    # Example 9: periods as strings
    d = panelimport(joinpath(T, "syn", "two.csv"); tstring = true, quiet = true)
    @test d.quarter[1:5] == ["2020-Q1", "2020-Q2", "2020-Q3", "2020-Q4", "2021-Q1"]
    # Example 10: errors with Stata's message and return code
    mktempdir() do tmp
        g = joinpath(tmp, "gdp.csv")
        write(g, "Country;2020Q1;2020Q2\nAustria;-2,4;-11,8\n")
        e = try panelimport(g; aggregate = "median") catch x; x end
        @test as_dict(e) == Dict{String, Any}(
            "error" => "aggregate() must be mean, sum, first, last, min or max (r(198))",
            "code" => 198)
        @test sprint(showerror, e) == "PanelImportError: aggregate() must be " *
                                      "mean, sum, first, last, min or max (r(198))"
    end
end

@testset "options" begin
    mktempdir() do tmp
        f = joinpath(tmp, "t.csv")
        write(f, "id,2019,2020\nA,5%,7 *\nB,NA?,(3)\n")
        d = panelimport(f; tstring = true, missing = "NA?", percent = true, quiet = true)
        @test d.year == ["2019", "2020", "2019", "2020"]
        @test isequal(d.value, [0.05, 0.07, missing, -0.03])
        d = panelimport(f; tostring = true, quiet = true)
        @test d.value == ["5%", "7 *", "NA?", "(3)"]
        d = panelimport(f; quiet = true)
        @test metadata(d, "panelimport")["nonnumeric"] == 1
        d = panelimport(f; noempty = true, missing = ["na?"], quiet = true)
        @test nrow(d) == 3
        d = panelimport(f; postformat = x -> x[x.value .!== missing, :], quiet = true)
        @test nrow(d) == 3
        g = joinpath(tmp, "m.csv")
        write(g, "when;x;y\n2020/03;1;2\n2020/04;3;4\n2020/05;5;6\n")
        d = panelimport(g; timevar = "when", tfrequency = "Q", aggregate = "sum",
                        quiet = true)
        @test d.quarter == [Date(2020, 1, 1), Date(2020, 4, 1)]
        @test d.x == [1.0, 8.0]
        d = panelimport(g; tformat = "YM", generate = "v", quiet = true)
        @test names(d) == ["month", "vx", "vy"]
        h = joinpath(tmp, "q.csv")
        write(h, "id,2020,,,,2021,,,\nA,1,2,3,4,5,6,7,8\nB,,,,,,,,\n")
        d = panelimport(h; tfrequency = "Q", quiet = true)
        @test d.quarter[end] == Date(2021, 10, 1)
        d = panelimport(h; tfrequency = "Q", preformat = x -> x[1:2, :], quiet = true)
        @test metadata(d, "panelimport")["N_g"] == 1
        # errors with Stata's messages and return codes
        e = try panelimport(f; panel = "nope", quiet = true) catch x; x end
        @test e isa PanelImportError && e.code == 111
        @test_throws PanelImportError panelimport(f; aggregate = "median")
        @test_throws PanelImportError panelimport(f; tostring = true, percent = true)
        @test_throws PanelImportError panelimport(f; tfrequency = "X")
        @test_throws PanelImportError panelimport(f; series = "id", timevar = "id")
        @test as_dict(PanelImportError("x"; code = 2000)) ==
              Dict{String, Any}("error" => "x (r(2000))", "code" => 2000)
        @test PanelImportError("x (r(2000))"; code = 2000).message == "x (r(2000))"
        @test PanelImportError("x").message == "x"
    end
end

# the fixes of version 2.0.2 (xtimportu 2.0.2), with files of the
# independent test in test/data/in/fix202
@testset "fixes of version 2.0.2" begin
    X = joinpath(DATA, "in", "fix202")
    err(f; kw...) = try
        panelimport(joinpath(X, f); quiet = true, kw...)
        nothing
    catch e
        e isa PanelImportError || rethrow()
        e
    end
    # 1. a time column without periods: r(459) before any frequency selection
    e = err("repro_no_dates.csv"; timevar = "obs")
    @test e.code == 459
    @test e.message == "no time periods found in the time column (r(459))"
    e = err("mask_ymd.csv"; timevar = "obs")          # 20240228 without tformat()
    @test e.code == 459
    @test e.message == "no time periods found in the time column (r(459))"
    d = panelimport(joinpath(X, "mask_ymd.csv"); timevar = "obs", tformat = "YMD", quiet = true)
    @test d.date == [Date(2024, 2, 28), Date(2024, 2, 29), Date(2024, 3, 2)]
    @test metadata(d, "panelimport")["header"] == 1
    # 2. the header of a long table is found before the frequency selection
    d = panelimport(joinpath(X, "repro_mid.csv"); timevar = "obs", panel = "id",
                    tfrequency = "M", quiet = true)
    @test metadata(d, "panelimport")["header"] == 1
    @test d.unit == ["X", "X"]
    @test d.month == [Date(2020, 1, 1), Date(2020, 2, 1)]
    @test d.price == [2.0, 3.0]
    @test colmetadata(d, "unit", "label") == "id"
    d = panelimport(joinpath(X, "mixed_long.csv"); quiet = true)
    info = metadata(d, "panelimport")
    @test (info["header"], info["freq"], info["panelvar"], info["keep"],
           info["duplicates"]) == (1, "monthly", "unit", "type", 2)
    @test d.unit == ["CZE", "CZE", "SVK", "SVK"]
    @test d.sales == [4.0, 6.0, 2.0, 3.0]
    d = panelimport(joinpath(X, "mixed_long.csv"); panel = ["iso", "type"],
                    timevar = "when", tstring = true, noempty = true, quiet = true)
    @test metadata(d, "panelimport")["header"] == 1
    @test names(d)[1:2] == ["iso", "type"]
    d = panelimport(joinpath(X, "bad_date.csv"); timevar = "d", tformat = "YMD", quiet = true)
    @test metadata(d, "panelimport")["header"] == 1
    @test d.date == [Date(2023, 2, 28), Date(2024, 2, 29)]
    @test d.flow == [2.0, 4.0]
    @test err("bad_date.csv").code == 459
    # 3. weeks cannot become years, half years, quarters or months
    e = err("repro_week2y.csv"; timevar = "obs", tfrequency = "Y", aggregate = "sum")
    @test e.code == 459
    @test e.message == "weekly periods cannot be converted to yearly periods (r(459))"
    e = err("repro_week2y.csv"; tfrequency = "Q")
    @test e.message == "weekly periods cannot be converted to quarterly periods (r(459))"
    e = err("repro_week2y.csv"; tfrequency = "M")
    @test e.message == "weekly periods cannot be converted to monthly periods (r(459))"
    e = err("repro_week2y.csv"; tfrequency = "D")
    @test e.message == "no daily periods in the time column (r(459))"
    # 4. a wide table with a single selected period
    d = panelimport(joinpath(X, "repro_year2.csv"); tfrequency = "Y", quiet = true)
    @test d.unit == ["E", "W"]
    @test d.year == [2021, 2021]
    @test d.value == [3.0, 9.0]
    # 5. line breaks within quoted cells are kept as in the file
    d = panelimport(joinpath(X, "repro_crlfonly.csv"); panel = "id", keep = "nm", quiet = true)
    @test d.nm == ["a\r\nb", "a\r\nb", "c\r\nd", "c\r\nd"]
    @test d.value == [1.0, 2.0, 3.0, 4.0]
    d = panelimport(joinpath(X, "repro_lfonly.csv"); panel = "id", keep = "nm", quiet = true)
    @test d.nm == ["a\nb", "a\nb", "c\nd", "c\nd"]
    # 6. a header-only file
    e = err("header.csv")
    @test e.code == 2000
    @test e.message == "no data rows below the header (r(2000))"
    # 7. errors carry Stata's codes; reader exceptions are mapped
    for f in ("corrupt.xlsx", "broken.xls")
        e = err(f)
        @test e isa PanelImportError
        @test e.code == 603
        @test endswith(e.message, " (r(603))")
    end
    e = err(joinpath("..", "syn2", "dates.xlsx"); sheet = "Not present")
    @test e.code == 601
    @test e.message == "worksheet Not present not found (r(601))"
    e = err("missing.csv")
    @test e.code == 601
    @test endswith(e.message, "not found (r(601))")
    e = err("repro_mid.csv"; panel = "abcde")
    @test e.code == 111
    @test endswith(e.message, " (r(111))")
end

@testset "daily fallback, ranges and quoted line breaks" begin
    mktempdir() do tmp
        f = joinpath(tmp, "input.csv")
        x = ["X,2024-02-28,2", "X,2024-02-29,3", "X,2024,5"]
        opts = (panel = "id", timevar = "obs", tfrequency = "Y", quiet = true)
        for rows in (x, reverse(x))
            write(f, repeat("note,,\n", 20), "id,Obs.,price\n", join(rows, "\n"),
                  "\nX,2025-03-04,8\nY,2024-02-28,4\nY,2024-02-29,7\n")
            d = panelimport(f; opts..., aggregate = "sum")
            @test metadata(d, "panelimport")["header"] == 21
            @test metadata(d, "panelimport")["duplicates"] == 1
            @test d.price == [5, 8, 11]
            @test panelimport(f; opts...).price == [5, 8, 4]
        end
        write(f, "id,nm,2020,2021\nA,\"a\rb\r\nc\nd\",1,2\n")
        d = panelimport(f; panel = "id", keep = "nm", quiet = true)
        @test d.nm == fill("a\rb\r\nc\nd", 2)
    end
    f = joinpath(DATA, "in", "syn2", "dates.xlsx")
    for cr in ("A0", "B2:A2", "A1:Z9999", "A:C", "A1:")
        e = try
            panelimport(f; cellrange = cr, quiet = true)
        catch err
            err
        end
        @test e isa PanelImportError && e.code == 198
    end
end

@testset "named headers and physical Excel coordinates" begin
    read204(f; kw...) = panelimport(joinpath(DATA, "in", "fix204", f); quiet = true, kw...)
    function code204(f; kw...)
        try
            read204(f; kw...)
        catch e
            e isa PanelImportError || rethrow()
            return e.code
        end
        return 0
    end
    for f in ("ghost_0_2021.csv", "ghost_22_memo.csv")
        @test code204(f; timevar = "ghost") == 111
    end
    d = read204("moved.csv"; timevar = "obs", panel = "id")
    @test metadata(d, "panelimport")["header"] == 3
    @test d.price == [5]
    for f in ("offset.xls", "offset.xlsx")
        for cr in (nothing, ":E8", "C5:E8")
            d = read204(f; panel = "C", cellrange = cr)
            @test metadata(d, "panelimport")["header"] == 1
            @test d.value == [11, 12, 21, 22]
        end
        @test code204(f; cellrange = "B4:E8") == 198
        @test code204(f; cellrange = "C5:E5") == 2000
    end
    for cr in (":C3", "A2", "A2:C3")
        d = read204("row2.xlsx"; cellrange = cr)
        @test metadata(d, "panelimport")["header"] == 1
        @test d.value == [2, 3]
    end
    @test code204("row2.xlsx"; cellrange = "A1") == 198
end

end
