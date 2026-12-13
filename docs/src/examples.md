# [Examples](@id examples)

Examples 1–6 are those of the help file of Stata's `xtimportu`; Examples 7–9 read files of its certification set. The output shown was produced by running them with PanelImport.jl 2.0.4 (Julia 1.13.4, macOS arm64). The files of Examples 1, 3 and 4 were created by Stata as in the help file and are shipped in `test/data/examples`, those of Examples 7–9 are shipped in `test/data/in`; Examples 2, 5 and 6 write their files into the working directory. Stata's results are the same (the same units, periods and values; Stata shows quarters as `2020q1` where Julia has the `Date` of the first day). Each example starts from

```julia
using PanelImport, DataFrames
E = joinpath(pkgdir(PanelImport), "test", "data", "examples")
T = joinpath(pkgdir(PanelImport), "test", "data", "in")
```

The notes and the summary line are logged with `@info` (`quiet = true` silences them).

## [1. A Wide Excel Sheet, One Column per Year](@id 1-a-wide-excel-sheet-one-column-per-year)

Grunfeld's investment data (10 firms, 1935–1954) as a sheet with the columns company, 1935, 1936, ..., 1954 (Stata: `webuse grunfeld`, `reshape wide`, `export excel`):

```julia
d = panelimport(joinpath(E, "grunfeld.xlsx"); generate = "invest", float = true)
first(d, 3)
```

Output:

```text
[ Info: (wide table, header in row 1: 10 unit(s), 20 yearly period(s) 1935-1954, 1 variable(s), 200 observations)
3×3 DataFrame
 Row │ unit      year   invest
     │ Float64?  Int64  Float32?
─────┼───────────────────────────
   1 │      1.0   1935     317.6
   2 │      1.0   1936     391.8
   3 │      1.0   1937     410.6
```

The company numbers are numeric identifiers (`Float64`, as Stata makes them numeric), the years an `Int` and the values `Float32` (`float = true`). The stored results of Stata (`r()`) are the metadata `"panelimport"`:

```julia
m = metadata(d, "panelimport")
(m["N"], m["N_g"], m["T"], m["first"], m["last"], m["layout"], m["varlist"])
```

Output:

```text
(200, 10, 20, "1935", "1954", "wide", "invest")
```

Stata: `xtimportu excel grunfeld.xlsx, clear generate(invest) float`.

## [2. A Semicolon-Delimited File with a Title, Decimal Commas and Notes](@id 2-a-semicolon-delimited-file-with-a-title-decimal-commas-and-notes)

```julia
write("gdp.csv", "Table 1. Real GDP growth, percent\n\n",
      "Country;2020Q1;2020Q2;2020Q3\n", "Austria;-2,4;-11,8;11,3\n",
      "Czechia;-3,1;-8,9;n/a\n\n", "Note: preliminary\n")
panelimport("gdp.csv"; dpcomma = true)
```

Output:

```text
[ Info: (wide table, header in row 2: 2 unit(s), 3 quarterly period(s) 2020q1-2020q3, 1 variable(s), 6 observations)
6×3 DataFrame
 Row │ unit     quarter     value
     │ String   Date        Float64?
─────┼────────────────────────────────
   1 │ Austria  2020-01-01       -2.4
   2 │ Austria  2020-04-01      -11.8
   3 │ Austria  2020-07-01       11.3
   4 │ Czechia  2020-01-01       -3.1
   5 │ Czechia  2020-04-01       -8.9
   6 │ Czechia  2020-07-01  missing
```

The header is in row 2 because empty lines of delimited text are skipped, as in Stata. The title and the note are left out, and `n/a` is a missing value. Without `dpcomma`, the decimal commas are detected (the file is delimited by semicolons and no number has a decimal point), and a note says so; `tstring = true` gives the quarters as strings (Stata's `tstring`):

```julia
panelimport("gdp.csv"; tstring = true)
```

Output:

```text
[ Info: (wide table, header in row 2: 2 unit(s), 3 quarterly period(s) 2020q1-2020q3, 1 variable(s), 6 observations)
[ Info: note: commas were read as decimal separators (no cell has a decimal point)
6×3 DataFrame
 Row │ unit     quarter  value
     │ String   String   Float64?
─────┼─────────────────────────────
   1 │ Austria  2020-Q1       -2.4
   2 │ Austria  2020-Q2      -11.8
   3 │ Austria  2020-Q3       11.3
   4 │ Czechia  2020-Q1       -3.1
   5 │ Czechia  2020-Q2       -8.9
   6 │ Czechia  2020-Q3  missing
```

## [3. A Header of Two Rows, Years over Quarters](@id 3-a-header-of-two-rows-years-over-quarters)

A sheet with `Region`, 2020 (over Q1–Q4) and 2021 (over Q1–Q2), the years in merged cells (Stata: `putexcel`):

```julia
panelimport(joinpath(E, "quarters.xlsx"))
```

Output:

```text
[ Info: (wide table, header in row 1: 2 unit(s), 6 quarterly period(s) 2020q1-2021q2, 1 variable(s), 12 observations)
12×3 DataFrame
 Row │ unit    quarter     value
     │ String  Date        Float64?
─────┼──────────────────────────────
   1 │ North   2020-01-01       1.0
   2 │ North   2020-04-01       2.0
   3 │ North   2020-07-01       3.0
   4 │ North   2020-10-01       4.0
   5 │ North   2021-01-01       5.0
   6 │ North   2021-04-01       6.0
   7 │ South   2020-01-01       7.0
   8 │ South   2020-04-01       8.0
   9 │ South   2020-07-01       9.0
  10 │ South   2020-10-01      10.0
  11 │ South   2021-01-01      11.0
  12 │ South   2021-04-01      12.0
```

The year 2020 of the first header row extends over the empty (merged) cells to its right, and the quarters of the second row complete the periods.

## [4. A Long Table of Daily Data](@id 4-a-long-table-of-daily-data)

Stata's `sysuse sp500` exported as `date,open,close`:

```julia
first(panelimport(joinpath(E, "sp500.csv")), 3)
```

Output:

```text
[ Info: (long table, header in row 1: 1 unit(s), 248 daily period(s) 02jan2001-31dec2001, 2 variable(s), 248 observations)
3×3 DataFrame
 Row │ date        open      close
     │ Date        Float64?  Float64?
─────┼────────────────────────────────
   1 │ 2001-01-02   1320.28   1283.27
   2 │ 2001-01-03   1283.27   1347.56
   3 │ 2001-01-04   1347.56   1333.34
```

A single series has no unit variable; the dates are `Date`s, and every numeric column is a value variable.

## [5. The Layout of the IMF World Economic Outlook Database](@id 5-the-layout-of-the-imf-world-economic-outlook-database)

Tab-delimited text with an .xls extension, as the WEO exports:

```julia
write("weo.xls",
      "WEO Country Code\tISO\tWEO Subject Code\tCountry\tSubject Descriptor\tUnits\t2020\t2021\tEstimates Start After\n",
      "935\tCZE\tNGDP_RPCH\tCzech Republic\tGross domestic product, constant prices\tPercent change\t-5.5\t3.5\t2021\n",
      "935\tCZE\tLUR\tCzech Republic\tUnemployment rate\tPercent of total labor force\t2.6\t2.8\t2021\n",
      "936\tSVK\tNGDP_RPCH\tSlovak Republic\tGross domestic product, constant prices\tPercent change\t-3.3\t4.9\t2021\n",
      "936\tSVK\tLUR\tSlovak Republic\tUnemployment rate\tPercent of total labor force\t6.7\tn/a\t2021\n",
      "\nInternational Monetary Fund, World Economic Outlook Database\n")
panelimport("weo.xls")
```

Output:

```text
[ Info: note: weo.xls is a text file; it is read as delimited
[ Info: (wide table, header in row 1: 4 unit(s), 2 yearly period(s) 2020-2021, 1 variable(s), 8 observations)
8×6 DataFrame
 Row │ weocountrycode  iso     weosubjectcode  estimatesstartafter  year   value
     │ Float64?        String  String          Float64?             Int64  Float64?
─────┼───────────────────────────────────────────────────────────────────────────────
   1 │          935.0  CZE     LUR                          2021.0   2020        2.6
   2 │          935.0  CZE     LUR                          2021.0   2021        2.8
   3 │          935.0  CZE     NGDP_RPCH                    2021.0   2020       -5.5
   4 │          935.0  CZE     NGDP_RPCH                    2021.0   2021        3.5
   5 │          936.0  SVK     LUR                          2021.0   2020        6.7
   6 │          936.0  SVK     LUR                          2021.0   2021  missing
   7 │          936.0  SVK     NGDP_RPCH                    2021.0   2020       -3.3
   8 │          936.0  SVK     NGDP_RPCH                    2021.0   2021        4.9
```

The units are `weocountrycode`, `iso` and `weosubjectcode` (the shortest set of varying identifiers, from the left, that identifies the rows); `estimatesstartafter` is constant and kept. One variable per subject, labeled by the descriptor and the units, with the ISO code as the unit and the country name kept:

```julia
w = panelimport("weo.xls"; panel = "iso", keep = "country",
                series = "weosubjectcode", labels = ["subjectdescriptor", "units"])
colmetadata(w, "lur", "label")
```

Output:

```text
[ Info: note: weo.xls is a text file; it is read as delimited
[ Info: (wide table, header in row 1: 2 unit(s), 2 yearly period(s) 2020-2021, 2 variable(s), 4 observations)
4×5 DataFrame
 Row │ unit    country          year   lur        ngdp_rpch
     │ String  String           Int64  Float64?   Float64?
─────┼──────────────────────────────────────────────────────
   1 │ CZE     Czech Republic    2020        2.6       -5.5
   2 │ CZE     Czech Republic    2021        2.8        3.5
   3 │ SVK     Slovak Republic   2020        6.7       -3.3
   4 │ SVK     Slovak Republic   2021  missing          4.9

"Unemployment rate; Percent of total labor force"
```

## [6. Selecting and Renaming Units](@id 6-selecting-and-renaming-units)

```julia
r = panelimport("weo.xls"; regex = "CZE|SVK", encode = "Czechia|Slovakia",
                panel = "iso", series = "weosubjectcode")
m = metadata(r, "panelimport")
(m["varlist"], m["encoding"], m["delimiter"])
```

Output:

```text
[ Info: note: weo.xls is a text file; it is read as delimited
[ Info: (wide table, header in row 1: 2 unit(s), 2 yearly period(s) 2020-2021, 2 variable(s), 4 observations)
4×4 DataFrame
 Row │ unit      year   lur        ngdp_rpch
     │ String    Int64  Float64?   Float64?
─────┼───────────────────────────────────────
   1 │ Czechia    2020        2.6       -5.5
   2 │ Czechia    2021        2.8        3.5
   3 │ Slovakia   2020        6.7       -3.3
   4 │ Slovakia   2021  missing          4.9

("lur ngdp_rpch", "utf-8", "tab")
```

Stata's `saving(weo.dta, replace)` corresponds to writing the returned `DataFrame` (e.g. with ReadStatTables.jl's `writestat` or CSV.jl).

## [7. A Eurostat TSV File](@id 7-a-eurostat-tsv-file)

The first column joins the identifiers and the time dimension (`freq,unit,na_item,geo\TIME_PERIOD`), and some values carry flags (e.g. `4254930.0 p`, provisional), which are ignored:

```julia
first(panelimport(joinpath(T, "es", "gdp.tsv"); noempty = true), 3)
```

Output:

```text
[ Info: note: the identifiers joined in column 1 are split at the commas
[ Info: note: 76 observation(s) without values dropped
[ Info: (wide table, header in row 1: 4 unit(s), 51 yearly period(s) 1991-2025, 1 variable(s), 128 observations)
3×6 DataFrame
 Row │ unit    freq    unit_2   na_item  year   value
     │ String  String  String   String   Int64  Float64?
─────┼─────────────────────────────────────────────────────────
   1 │ AT      A       CP_MEUR  B1GQ      1995       1.83629e5
   2 │ AT      A       CP_MEUR  B1GQ      1996       1.85945e5
   3 │ AT      A       CP_MEUR  B1GQ      1997  186913.0
```

The constant identifiers (`freq`, `unit`, `na_item`) are kept; the geographic unit is `unit`, and Eurostat's own `unit` becomes `unit_2`. As in Stata, `T` counts the periods of the header (51), while `first` and `last` (and the range of the summary line) are those of the remaining observations. (The values are 183629.2 and 185944.9; the `DataFrame` display shortens them.)

## [8. Monthly Data as Yearly Averages](@id 8-monthly-data-as-yearly-averages)

A FRED download (`observation_date`, `UNRATE`) read with `tfrequency = "Y"`: the months become years, and `aggregate` combines them:

```julia
first(panelimport(joinpath(T, "fred", "z", "monthly.csv");
                  tfrequency = "Y", aggregate = "mean"), 3)
```

Output:

```text
[ Info: note: 868 repeated row(s) combined by aggregate(mean)
[ Info: (long table, header in row 1: 1 unit(s), 79 yearly period(s) 1948-2026, 1 variable(s), 79 observations)
3×2 DataFrame
 Row │ year   unrate
     │ Int64  Float64?
─────┼─────────────────
   1 │  1948   3.75
   2 │  1949   6.05
   3 │  1950   5.20833
```

Without `aggregate`, the first month of every year is kept, and a note says so:

```julia
first(panelimport(joinpath(T, "fred", "z", "monthly.csv"); tfrequency = "Y"), 3)
```

Output:

```text
[ Info: note: 868 repeated row(s) left out; aggregate() combines them
[ Info: (long table, header in row 1: 1 unit(s), 79 yearly period(s) 1948-2026, 1 variable(s), 79 observations)
3×2 DataFrame
 Row │ year   unrate
     │ Int64  Float64?
─────┼─────────────────
   1 │  1948       3.4
   2 │  1949       4.3
   3 │  1950       6.5
```

## [9. Periods as Strings: `tstring`](@id 9-periods-as-strings-tstring)

```julia
first(panelimport(joinpath(T, "syn", "two.csv"); tstring = true), 5)
```

Output:

```text
[ Info: (wide table, header in row 1: 2 unit(s), 8 quarterly period(s) 2020q1-2021q4, 1 variable(s), 16 observations)
5×3 DataFrame
 Row │ unit    quarter  value
     │ String  String   Float64?
─────┼───────────────────────────
   1 │ North   2020-Q1       1.0
   2 │ North   2020-Q2       2.0
   3 │ North   2020-Q3       3.0
   4 │ North   2020-Q4       4.0
   5 │ North   2021-Q1       5.0
```

The rows are still sorted in time order (not in the order of the strings).

## [10. Errors](@id 10-errors)

Invalid options and files that hold no panel throw a [`PanelImportError`](@ref) with Stata's message and return code:

```julia
e = try
    panelimport("gdp.csv"; aggregate = "median")
catch err
    err
end
as_dict(e)
```

Output:

```text
Dict{String, Any} with 2 entries:
  "code" => 198
  "error" => "aggregate() must be mean, sum, first, last, min or max (r(198))"
```
