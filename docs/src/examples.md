# [Examples](@id examples)

Examples 1–6 reproduce the Stata help examples. Examples 7–9 use files
from the Stata certification tests. All the inputs ship with the package.
Run this setup once, then choose any numbered example. No download or
change of working directory is needed. The output is from Julia 1.13.4.
For quarterly data, Julia uses the first day of the quarter where Stata
displays a label such as `2020q1`.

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
panelimport(joinpath(E, "gdp.csv"); dpcomma = true)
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
panelimport(joinpath(E, "gdp.csv"); tstring = true)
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
panelimport(joinpath(E, "weo.xls"))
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
w = panelimport(joinpath(E, "weo.xls"); panel = "iso", keep = "country",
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
r = panelimport(joinpath(E, "weo.xls"); regex = "CZE|SVK", encode = "Czechia|Slovakia",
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
    panelimport(joinpath(E, "gdp.csv"); aggregate = "median")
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

## [11. Reported Totals and Daily Observations](@id 11-reported-totals-and-daily-observations)

Store X reports both daily sales and an annual total. Store Y reports
only daily sales. Adding every row would double X's sales. Request years
and specify how to combine observations for stores without a total.

```julia
d = panelimport(joinpath(E, "sales.csv"); timevar = "obs",
                tfrequency = "Y", aggregate = "sum")
@assert d.sales == [5, 11] && allunique(zip(d.unit, d.year))
@assert metadata(d, "panelimport")["duplicates"] == 1
collect(zip(d.unit, d.year, d.sales))
```

```text
2-element Vector{Tuple{String, Int64, Union{Missing, Float64}}}:
 ("X", 2024, 5.0)
 ("Y", 2024, 11.0)
```

X's reported total takes precedence. Y's two daily rows become one
annual observation, so `duplicates` counts one extra row. The importer
makes the choice separately for each unit and period. For a stock rather
than a flow, check the order of the rows and consider taking the last value.

## [12. Checking an Excel Range](@id 12-checking-an-excel-range)

Take the first two firms and the first two years from the Grunfeld
workbook. Include the header and the firm identifier in the selection.

```julia
d = panelimport(joinpath(E, "grunfeld.xlsx"); cellrange = "A1:C3", generate = "invest")
m = metadata(d, "panelimport")
@assert (m["header"], m["N_g"], m["T"], nrow(d)) == (1, 2, 2, 4)
round.(d.invest; digits = 1)
```

The first firm invested 317.6 in 1935 and 391.8 in 1936; the second
invested 209.9 and 355.3. The four rows are sorted by firm, then year.

For a table occupying `D5:F8`, `:F8` starts at D5. The first header row
then refers to worksheet row 5. The physical column letters remain D
through F. Formatting alone does not extend the populated rectangle.
Starting at A1 gives code 198. Selecting only the header gives 2000.
A populated time column without recognized periods gives 459; check
the range before changing the date mask.
