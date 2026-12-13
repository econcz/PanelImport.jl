# PanelImport.jl — Import Time Series and Panel Data from Non-Trivial Spreadsheets and Text Files

[![CI](https://github.com/econcz/PanelImport.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/econcz/PanelImport.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Docs](https://img.shields.io/badge/docs-source-blue.svg)](docs/src/index.md)

**PanelImport.jl** imports time series and panel data from tables that a plain reader does not turn into a panel: tables with titles, notes and footers around the data, periods in the header ("wide" tables) or in a column ("long" tables), headers of two rows (years over quarters or months), merged cells, identifiers in several columns, several series in one table, missing-value codes such as `n/a` or `--`, thousands separators and decimal commas. The file (Excel, delimited text, IMF World Economic Outlook exports, a Stata dataset) is read as a grid of strings; the header with the periods or the time column, the identifiers, the data rows and the values are found in it, and the result is a `DataFrame` with one row per unit and period: the identifiers (a single one is named `unit`), a time variable named `year`, `halfyear`, `quarter`, `month`, `week` or `date`, and one or more value variables, sorted by the units and time. Its first aim is the export files of the IMF World Economic Outlook database (tab-delimited UTF-16 text with an .xls extension); the downloads of the World Bank, Eurostat (TSV and SDMX-CSV), the OECD, the ECB, the BIS, FRED, the Bank of England, the ONS, the ILO, Our World in Data and the Czech National Bank are read without preparation.

Version 2.0.2 is the Julia port of Stata's [`xtimportu`](https://github.com/econcz/stata-xtimportu) 2.0.2 (Bolotov, 2020, see [Bibliography](#bibliography)) and corresponds to the R package [rpanelimport](https://github.com/econcz/rpanelimport), the Python package [pypanelimport](https://github.com/econcz/pypanelimport) and the MATLAB/Octave package [mpanelimport](https://github.com/econcz/mpanelimport) 2.0.2, which share its function and arguments; the [Julia-specific differences](#julia-specific-differences) are listed below. On the 97 cases of the certification set of `xtimportu` (Stata 19), the results agree with Stata in all 97 cases. Changes between versions are listed in [CHANGELOG.md](https://github.com/econcz/PanelImport.jl/blob/main/CHANGELOG.md).

## Contents

- [Installation](#installation)
- [Documentation](#documentation)
- [How PanelImport Works](#how-panelimport-works): [In Plain Terms](#in-plain-terms), [Reading](#reading), [Periods](#periods), [Layout](#layout), [Wide Tables](#wide-tables), [Long Tables](#long-tables), [Units](#units), [Values](#values)
- [Examples](#examples):
  [1. A Wide Excel Sheet](#1-a-wide-excel-sheet-one-column-per-year),
  [2. Decimal Commas and Notes](#2-a-semicolon-delimited-file-with-a-title-decimal-commas-and-notes),
  [3. A Header of Two Rows](#3-a-header-of-two-rows-years-over-quarters),
  [4. A Long Table of Daily Data](#4-a-long-table-of-daily-data),
  [5. The IMF World Economic Outlook](#5-the-layout-of-the-imf-world-economic-outlook-database),
  [6. Selecting and Renaming Units](#6-selecting-and-renaming-units),
  [7. Eurostat TSV](#7-a-eurostat-tsv-file),
  [8. Aggregation of a Long Table](#8-monthly-data-as-yearly-averages),
  [9. Periods as Strings](#9-periods-as-strings-tstring),
  [10. Errors](#10-errors),
  [11. Reported Totals](#11-reported-totals-and-daily-observations),
  [12. Excel Ranges](#12-checking-an-excel-range)
- [User Reference](#user-reference)
- [Warnings and Troubleshooting](#warnings-and-troubleshooting)
- [Julia-Specific Differences](#julia-specific-differences)
- [Correspondence with Stata, R, Python and MATLAB](#correspondence-with-stata-r-python-and-matlab)
- [Agreement with Stata](#agreement-with-stata)
- [Limitations](#limitations)
- [What's New in 2.0.2](#whats-new-in-202) · [What's New in 2.0.0](#whats-new-in-200)
- [Citing](#citing) · [Acknowledgments](#acknowledgments) · [Bibliography](#bibliography) · [License](#license)

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/econcz/PanelImport.jl", rev = "v2.0.2")
Pkg.add("DataFrames")  # used directly in the examples
```

The package requires Julia ≥ 1.10 and depends on DataFrames.jl, XLSX.jl (Excel workbooks .xlsx and .xlsm) and ReadStatTables.jl (Stata datasets), all installed automatically. Delimited text and old binary Excel workbooks (.xls, Excel 97–2003) are read by the package itself.

## Documentation

The manual gives the method, the examples and every argument in full. It is not published online; its Markdown sources are in [`docs/src`](docs/src) and can be read on GitHub:

- [Home](docs/src/index.md)
- [How PanelImport Works](docs/src/method.md)
- [Examples](docs/src/examples.md)
- [User Reference](docs/src/reference.md)
- [Troubleshooting and Limitations](docs/src/troubleshooting.md)
- [Differences and Changes](docs/src/versions.md)
- [Citing and License](docs/src/citing.md)
- [API](docs/src/api.md) (the docstrings, `?panelimport` in the REPL)

The HTML manual is built locally with Documenter.jl, from the root of the repository or an unpacked source archive:

```sh
julia --project=docs -e 'using Pkg; Pkg.instantiate()'
julia --project=docs docs/make.jl     # writes docs/build/index.html
```

## How PanelImport Works

### In Plain Terms

Statistical offices and international organizations publish tables for people, not for programs: a title above the table, the years across the top, the countries down the side, a footnote below, `n/a` or `..` for missing values, perhaps a second header row with the quarters of every year, or the series of several indicators stacked in one sheet. PanelImport.jl reads such a file as a grid of strings, as a person would look at it, finds the row with the time periods (or the column of dates of a long table), the identifiers to its left, the rows of data below it and the numbers in them, and returns a tidy panel in long format, ready for `groupby`, a regression or a join with other panels.

The steps below are those of the Mata code of `xtimportu`, ported function by function.

### Reading

The file is read as a grid of strings, as Stata's `import excel ..., allstring` or `import delimited ..., varnames(nonames) stringcols(_all) bindquote(strict)` gives it:

- **Delimited text.** The encoding (UTF-8, UTF-16 with or without a byte-order mark, Latin-1) and the delimiter (tab, semicolon, pipe or comma: the one whose most common count per line is shared by the most lines) are detected unless `encoding` or `delimiter` is given. Quoted cells may contain delimiters and line breaks; a line break within a quoted cell is kept as in the file (CR LF, LF and lone CR stay distinct, whatever the line ends of the records); empty lines are skipped.
- **Excel.** A workbook (.xlsx, .xlsm, or .xls of Excel 97–2003) is read from the first column and row of its used range (or `cellrange`); numbers are written with 16 significant digits, dates in Excel's built-in short format as `3/31/2020` and other dates as Stata's `31mar2020`. A file with an Excel extension that is not a workbook, such as the tab-delimited UTF-16 exports of the IMF World Economic Outlook, is read as delimited text; an HTML or XML file (an error page saved under the name of a data file) is rejected. Without `sheet`, a workbook whose first sheet has no periods (e.g. a README or contents sheet) is read from the next sheet that has them.
- **Stata datasets.** The variable names form the header row.

Empty rows and columns are dropped. The reported header row counts from the start of the selected Excel range. In delimited text, empty lines do not count.

### Periods

A cell is a period if it reads as one of:

- a year: `2020`, `2020e`, `2020*`, a fiscal year `2019/20` (the first year);
- a half year: `2020H1`, `2020S2`, `H1 2020`, `1H 2020`;
- a quarter: `2020Q1`, `2020-Q1`, `Q1 2020`, `1Q2020`, `2020K1`, `2020T1`, `I 2020`, `2020 IV`;
- a month: `2020M01`, `2020-01`, `01/2020`, `Jan 2020`, `January 2020`, `Jan-20`, `2020 March`;
- a week: `2020W05`, `W5 2020`;
- a day: `2020-01-31`, `31/01/2020`, `1/31/2020`, `31.01.2020`, `31jan2020`, `January 31, 2020`.

The order of day and month is taken from the cells that show it (a value above 12); otherwise, day-month-year for dots and, for slashes or dashes, the order that makes every date the first of a month, then month-day-year. Days that are all first (or all last) days of months become months, quarters, half years or years. With `tformat`, the cells are read with a mask instead; with `tfrequency`, days can be converted to years, half years, quarters or months.

### Layout

Among the first 100 rows, the header is the row with the most distinct periods, or a row of years with a row of sub-periods below it (`Q1`, `H1`, `M01`, `Jan`, `I`–`IV`), where a year extends over the empty (merged) cells to its right. Among the first 500 rows, the time column is the column whose cells are mostly periods with the most distinct ones. The table is wide if the header has at least two periods and at least as many as the time column; otherwise it is long. `timevar` makes it long.

### Wide Tables

The columns of the chosen frequency are kept; columns of other frequencies, such as annual totals next to quarters, are left out. With `tfrequency = "Q"` (or `"H"`, `"M"`) and a header of repeated or merged years, the sub-periods are given by the position within each year. The data rows are the rows below the header with at least one number (or missing code) under the periods; titles, notes, footers and repeated headers are left out. The other columns are identifiers; their names come from the header (or the rows above it). A first column whose header joins several identifiers and the time dimension, as in the Eurostat TSV files (`freq,unit,geo\TIME_PERIOD`), is split at the commas.

### Long Tables

A time column in which no cell holds a period of any frequency (e.g. text, or compact dates such as `20240228` without `tformat = "YMD"`) throws *no time periods found in the time column* (459). The header is the row just above the first row with a period of any frequency or, with `timevar`, the last row above that first period whose cleaned name is the name given in `timevar`; it is found before the rows are selected by frequency, so that a first row of another frequency (e.g. a year above months with `tfrequency = "M"`) does not take the place of the header. The rows with a period of the chosen frequency are then the data (rows of other frequencies are left out, with a note). Columns that are mostly numbers become value variables; the other columns are identifiers, all of which are kept. With `tfrequency = "Y"`, `"H"`, `"Q"` or `"M"` and no row of that frequency, half years, quarters and months become periods of that frequency, and `aggregate` combines them. For each unit and period, a reported year, half year, quarter or month takes precedence over daily observations. Where no such row exists, days can be converted to the requested frequency before aggregation. Weeks cannot be converted to these periods, nor days to weeks (459). A named time column can occur at any depth. For a name, `timevar` considers rows with at least two nonempty cells and stops before the first such row containing a recognized period. The last matching header wins, with ties in a row resolved from the left. A name found only in the data gives error 111. Columns of whole numbers that are constant within each unit next to columns that vary, such as the decimals and the unit multiplier of SDMX files, are kept as identifiers.

### Units

Without `panel`, the units are given by the shortest set of identifier columns that vary, from the left, that identifies the rows (with `series`, together with the series; in a long table, together with the period); constant identifiers, such as the frequency or the unit of an SDMX or Eurostat file, are kept as variables. A repeated row is left out and the first one is kept; in a long table, `aggregate` combines the repeated rows instead. A wide table gives every unit all periods, with `missing` where there are none.

### Values

The default codes of missing values are an empty cell, `.`, `n/a`, `na`, `n.a.`, `nan`, `null`, `none`, `-`, `--`, `---`, en and em dashes, `..`, `...`, `x`, `:`, `ND` and the Excel errors (`#N/A`, `#VALUE!`, ...). Blanks (also non-breaking), apostrophes and commas between groups of three digits are removed (`1,234.5`, `1 234.5`). Commas are decimal separators (`1,5`, `1.234,5`) under `dpcomma` or, with a note, when no number in the table has a decimal point and either some number can only be read so (`1,5`, `0,123`) or the file is delimited by semicolons or pipes, where `15,278` is 15.278. A Unicode minus is a minus, `(12)` is −12, a trailing `%` is dropped, and a flag after the value (`12.3 p`, as in Eurostat tables) or a trailing `*` is ignored. Any other text is a missing value; the number of such cells is reported.

## Examples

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

### 1. A Wide Excel Sheet, One Column per Year

Grunfeld's investment data (10 firms, 1935–1954) as a sheet with the columns company, 1935, 1936, ..., 1954 (Stata: `webuse grunfeld`, `reshape wide`, `export excel`):

```julia
d = panelimport(joinpath(E, "grunfeld.xlsx"); generate = "invest", float = true)
first(d, 3)
```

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

The stored results of Stata (`r()`) are the metadata `"panelimport"`:

```julia
m = metadata(d, "panelimport")
(m["N"], m["N_g"], m["T"], m["first"], m["last"], m["layout"], m["varlist"])
```

```text
(200, 10, 20, "1935", "1954", "wide", "invest")
```

Stata: `xtimportu excel grunfeld.xlsx, clear generate(invest) float`.

### 2. A Semicolon-Delimited File with a Title, Decimal Commas and Notes

```julia
panelimport(joinpath(E, "gdp.csv"); dpcomma = true)
```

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

The header is in row 2 because empty lines of delimited text are skipped, as in Stata. Without `dpcomma`, the decimal commas are detected (the file is delimited by semicolons and no number has a decimal point) and a note says so. `tstring = true` gives the quarters as `"2020-Q1"`, ... (Stata's `tstring`).

### 3. A Header of Two Rows, Years over Quarters

A sheet with `Region`, 2020 (over Q1–Q4) and 2021 (over Q1–Q2), the years in merged cells (Stata: `putexcel`):

```julia
panelimport(joinpath(E, "quarters.xlsx"))
```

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

### 4. A Long Table of Daily Data

Stata's `sysuse sp500` exported as `date,open,close`:

```julia
first(panelimport(joinpath(E, "sp500.csv")), 3)
```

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

A single series has no unit variable; the dates are `Date`s.

### 5. The Layout of the IMF World Economic Outlook Database

Tab-delimited text with an .xls extension, as the WEO exports:

```julia
panelimport(joinpath(E, "weo.xls"))
```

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

The units are `weocountrycode`, `iso` and `weosubjectcode`; `estimatesstartafter` is constant and kept. One variable per subject, labeled by the descriptor and the units, with the ISO code as the unit:

```julia
w = panelimport(joinpath(E, "weo.xls"); panel = "iso", keep = "country",
                series = "weosubjectcode", labels = ["subjectdescriptor", "units"])
colmetadata(w, "lur", "label")
```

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

### 6. Selecting and Renaming Units

```julia
r = panelimport(joinpath(E, "weo.xls"); regex = "CZE|SVK", encode = "Czechia|Slovakia",
                panel = "iso", series = "weosubjectcode")
m = metadata(r, "panelimport")
(m["varlist"], m["encoding"], m["delimiter"])
```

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

### 7. A Eurostat TSV File

The first column joins the identifiers and the time dimension (`freq,unit,na_item,geo\TIME_PERIOD`), and some values carry flags (e.g. `4254930.0 p`, provisional), which are ignored:

```julia
first(panelimport(joinpath(T, "es", "gdp.tsv"); noempty = true), 3)
```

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

The constant identifiers (`freq`, `unit`, `na_item`) are kept; the geographic unit is `unit`, and Eurostat's own `unit` becomes `unit_2`. As in Stata, `T` counts the periods of the header (51), while `first` and `last` are those of the remaining observations. (The values are 183629.2 and 185944.9; the `DataFrame` display shortens them.)

### 8. Monthly Data as Yearly Averages

A FRED download (`observation_date`, `UNRATE`) read with `tfrequency = "Y"`: the months become years, and `aggregate` combines them (without it, the first month of every year is kept, with the note *868 repeated row(s) left out; aggregate() combines them*):

```julia
first(panelimport(joinpath(T, "fred", "z", "monthly.csv");
                  tfrequency = "Y", aggregate = "mean"), 3)
```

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

### 9. Periods as Strings: `tstring`

```julia
first(panelimport(joinpath(T, "syn", "two.csv"); tstring = true), 5)
```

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

### 10. Errors

Invalid options and files that hold no panel throw a `PanelImportError` with Stata's message and return code:

```julia
e = try
    panelimport(joinpath(E, "gdp.csv"); aggregate = "median")
catch err
    err
end
as_dict(e)
```

```text
Dict{String, Any} with 2 entries:
  "code" => 198
  "error" => "aggregate() must be mean, sum, first, last, min or max (r(198))"
```

### 11. Reported Totals and Daily Observations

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

### 12. Checking an Excel Range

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

## User Reference

The docstring of `panelimport` (`?panelimport` in the REPL) describes its arguments and result; this section summarizes them, and the [User Reference](docs/src/reference.md) of the manual describes every argument in full.

```julia
panelimport(file; type = nothing, panel = nothing, keep = nothing,
            series = nothing, labels = nothing, regex = nothing,
            encode = nothing, timevar = nothing, tformat = nothing,
            tfrequency = nothing, tstring = false, generate = "value",
            float = false, ignore = nothing, percent = false,
            dpcomma = false, tostring = false, missing = nothing,
            noempty = false, aggregate = nothing, sheet = nothing,
            cellrange = nothing, encoding = nothing, delimiter = nothing,
            preformat = nothing, postformat = nothing, quiet = false) -> DataFrame
```

| Argument | Meaning |
|---|---|
| `type` | `"excel"`, `"delimited"` or `"dta"` (default: from the extension; .xls, .xlsx, .xlsm are Excel, .dta a Stata dataset, anything else delimited text) |
| `panel`, `keep` | the columns of the units; other identifiers kept (default: the shortest varying set; the constant identifiers) |
| `series`, `labels` | a column whose values name the series (one variable each); columns whose values label them (joined by `; `) |
| `regex`, `encode` | keep the rows whose identifiers match a regular expression; relabel the matches of its alternatives with the names of `encode` (`"a\|b"`) |
| `timevar`, `tformat`, `tfrequency`, `tstring` | the time column of a long table; a mask (`"YQ"`, `"DMY"`, ...); `"Y"`, `"H"`, `"Q"`, `"M"`, `"W"`, `"D"`; the periods as strings (`"2020-Q1"`) |
| `generate` | the name of the value variable, or the prefix of several (default `"value"`: no prefix) |
| `float`, `ignore`, `percent`, `dpcomma`, `tostring`, `missing`, `noempty`, `aggregate` | `Float32` values; characters removed; values / 100; decimal commas; values as strings; further missing-value codes; drop rows without values; `"mean"`, `"sum"`, `"first"`, `"last"`, `"min"`, `"max"` |
| `sheet`, `cellrange`, `encoding`, `delimiter` | a sheet (name or position) and a range (`"A3:D5"`) of a workbook; the encoding (`"utf-8"`, `"utf-16le"`, `"utf-16be"`, `"latin1"`) and delimiter (`","`, `";"`, `"\|"`, `"tab"`) of text. Excel coordinates refer to the original sheet. If the used range is `C5:E8`, `C5`, `:E8` and `C5:E8` all select that range, with header row 1 if the header is at C5. An explicit start above or to the left of the used range gives error 198. |
| `preformat`, `postformat` | functions of the grid (a `DataFrame` of strings with the columns `A`, `B`, ... or `v1`, `v2`, ...) and of the result, each returning a `DataFrame` |
| `quiet` | no messages |

Columns are named by the names that `panelimport` gives them (lower case, letters, digits and underscores: `"weosubjectcode"`), by their header text, by their Excel letter (`"A"`) or as `"v1"`, `"v2"`, ... (the position in the file); several columns as a string separated by blanks or a vector.

**Result.** A `DataFrame` with one row per unit and period, sorted by the units and time:

- **the identifiers**: the units (a single one is named `unit`), then the kept identifiers; strings, or `Float64` (with `missing`) when all their values are numbers without leading zeros, as Stata makes them numeric;
- **the time variable**: `year` (`Int`), `halfyear`, `quarter`, `month` or `week` (the `Date` of the first day of the period; Stata's week w of year y starts on 1 January + 7(w − 1)) or `date` (`Date`); strings with `tstring`;
- **the values**: `Union{Missing, Float64}` (`Float32` with `float`, `String` with `tostring`), named `value`, after `generate`, after the value columns of a long table or after the series of `series`.

The column metadata `"label"` (`colmetadata(d, name, "label")`) holds the variable labels: the header text of a column, or the `labels` of a series. The table metadata `"panelimport"` (`metadata(d, "panelimport")`) is a `Dict{String, Any}` with Stata's stored results:

| Key | Type | Meaning |
|:---|:---|:---|
| `N` | `Int` | number of observations (rows) |
| `N_g` | `Int` | number of units |
| `T` | `Int` | number of periods of the header or the time column |
| `header` | `Int` | header row in the selected grid (0 if absent); count from the first selected Excel row and skip empty lines in delimited text |
| `nonnumeric` | `Int` | number of cells with text that is not a number or a missing code, set to missing |
| `duplicates` | `Int` | number of repeated rows left out or combined |
| `first`, `last` | `String` | the first and last period, as Stata displays them: `2019`, `2020h1`, `1947q1`, `2023m1`, `2020w5`, `01jan2020` |
| `freq` | `String` | `"yearly"`, `"half-yearly"`, `"quarterly"`, `"monthly"`, `"weekly"` or `"daily"` |
| `layout` | `String` | `"wide"` or `"long"` |
| `varlist` | `String` | the value variables, separated by blanks |
| `timevar` | `String` | the name of the time variable |
| `panelvar` | `String` | the unit variables, separated by blanks (empty for a single series) |
| `keep` | `String` | the kept identifiers, separated by blanks |
| `encoding`, `delimiter` | `String` | the detected encoding and delimiter of delimited text (`"tab"` for a tab); empty if given by the user or for a workbook or dataset |

The notes of Stata (e.g. *commas were read as decimal separators*) and the summary line (*(wide table, header in row 1: 10 unit(s), 20 yearly period(s) 1935-1954, 1 variable(s), 200 observations)*) are logged with `@info` unless `quiet = true` (see [Notes](#notes)).

**Errors.** A `PanelImportError` with Stata's message (`e.message`) and return code (`e.code`): 198 (invalid option), 111 (column not found), 459 (no time periods found), 601 (file or worksheet not found), 603 (a workbook that cannot be read), 610 (not a table, not a Stata dataset or not a supported workbook) and 2000 (no data); every message ends with Stata's return code, e.g. *worksheet Not present not found (r(601))*, and errors of the readers (of a damaged zip or .xls file) are never shown raw; `as_dict(e)` gives both as a dictionary (Example 10). The messages are listed in [Errors](#errors-panelimporterror).

## Warnings and Troubleshooting

PanelImport.jl reports problems in two ways. Invalid options and files that hold no panel throw a `PanelImportError` with the message and the return code of Stata's `xtimportu`. Decisions that the parser makes on its own (a sheet skipped, columns or rows left out, decimal commas detected) are reported as notes, logged with `@info` before the summary line (the note on non-numeric cells and on decimal commas after it), and the result is still returned; the counts are also in the metadata `"panelimport"` (`nonnumeric`, `duplicates`).

`quiet = true` silences the notes and the summary line; `with_logger(NullLogger()) do … end` (from `Logging`) does the same, and a custom logger can collect them.

If the header or the time column is not the intended one, `preformat` (e.g. `g -> g[4:end, :]`), `cellrange`, `timevar`, `tformat` or `tfrequency` settle it; `panel` and `keep` settle the units and the kept identifiers.

### Notes

| Note | Meaning | What to do |
|:---|:---|:---|
| *… is a text file; it is read as delimited* | A file with an Excel extension is not a workbook, e.g. a WEO export (tab-delimited UTF-16 text with an .xls extension). | Nothing; `type = "delimited"` avoids the note. |
| *no time periods in sheet "…"; sheet "…" is read* | Without `sheet`, the first sheet (e.g. a README or contents sheet) has no periods, and the next sheet with periods is read. | Nothing, or `sheet` to read another one. |
| *the identifiers joined in column … are split at the commas* | A first column whose header joins several identifiers and the time dimension, as in Eurostat TSV files (`freq,unit,geo\TIME_PERIOD`), is split. | Nothing. |
| *… column(s) of other frequencies (e.g. totals) left out* | A wide header with periods of several frequencies, e.g. annual totals next to quarters: only the columns of the chosen frequency are kept. | `tfrequency` to choose another frequency. |
| *… column(s) with a repeated period left out* | Two columns of the header have the same period; the first one is kept. | `preformat` to drop or rename the columns. |
| *… repeated row(s) left out* | Rows of a wide table with the same unit (and series); the first one is kept. | `panel` with more identifiers, or `regex` to select the rows. |
| *… row(s) of other frequencies left out* | Rows of a long table whose period has another frequency than the chosen one. | `tfrequency` to convert them. |
| *… repeated row(s) left out; aggregate() combines them* | Rows of a long table with the same unit and period (e.g. the months of a year with `tfrequency = "Y"`); the first one is kept. | `aggregate` (Example 8). |
| *… repeated row(s) combined by aggregate(…)* | The same rows, combined by `aggregate`. | Nothing. |
| *… column(s) of whole numbers constant within the units kept as identifiers* | Numeric columns of a long table that are constant within each unit (e.g. the decimals and the unit multiplier of SDMX files) are identifiers, not values. | `keep`, `panel` or `postformat` to drop them. |
| *… observation(s) without values dropped* | `noempty = true`. | Nothing. |
| *… cell(s) not numeric, set to missing* | Text under the periods that is neither a number nor a missing code (`nonnumeric`). | Check for a missing `dpcomma`, a code to add to `missing` or characters to remove with `ignore`. |
| *commas were read as decimal separators (no cell has a decimal point)* | Decimal commas were detected (see [Values](#values)). | Nothing, or `dpcomma = true` to state it. If the commas separate thousands, remove them with `ignore = ","`. |

### Errors (`PanelImportError`)

| Message (code) | Cause and remedy |
|:---|:---|
| *file … not found* (601) | The path does not exist. |
| *worksheet … not found* (601) | `sheet` names no sheet of the workbook (by name, also case-insensitive, or by position). |
| *… is an HTML or XML file, not a table* (610) | The download returned a web page or an XML message (e.g. SDMX-ML) instead of a table. Download the CSV or Excel version. |
| *file … could not be read as an Excel workbook* (603) | A damaged .xlsx or .xlsm file (e.g. a truncated download that is not a valid zip file) or a damaged .xls file. Download or save it again. |
| *… is not an Excel workbook*, *…: no Workbook stream (not an Excel 97-2003 workbook)*, *…: not a BIFF8 workbook*, *…: damaged worksheet* (603) | A binary .xls that is not a readable Excel 97–2003 workbook. Save it again as .xlsx. |
| *…: Excel 5.0/95 and older workbooks are not supported* (610) | A BIFF5 or older workbook. Save it again as .xlsx. |
| *file … not Stata format* (610) | A .dta file that ReadStatTables.jl cannot read. |
| *no data found* (2000) | An empty file or sheet. |
| *no time periods found in the header or in a column* (459) | The periods are not recognized; use `tformat`, or `preformat` to bring them to a known form (see [Periods](#periods)). |
| *no time periods found in the time column* (459) | No cell of the time column of a long table (given by `timevar`) holds a period, e.g. text or compact dates such as `20240228`; use `tformat` (`"YMD"`) or another `timevar`. |
| *no … periods in the header* / *no … periods in the time column* (459) | No period of the frequency of `tfrequency`. |
| *weekly periods cannot be converted to yearly periods* (459) | Weeks cannot be converted to years, half years, quarters or months. Days can, but cannot be converted to weeks. |
| *more than … columns for …; use preformat() to drop totals* (198) | A year repeated more often than the periods of `tfrequency` in a year, e.g. quarters and an annual total under the same year. |
| *no data rows below the header* (2000) | No numbers (or missing codes) under the periods, e.g. a file with a header only. |
| *no rows match regex()* (2000) | `regex` matches no identifier. |
| *no columns besides the time column* (2000) | A long table with the time column only. |
| *no value columns next to the time column* (459) | A long table without numeric columns. |
| *panelvar(): column … not found*, likewise *keep()*, *series()*, *labels()*, *timevar()* (111) | See **Columns** in [User Reference](#user-reference) for the names of the columns. |
| *timevar(): one column required*, *series(): one column required* (198) | `timevar` and `series` take one column. |
| *series() requires a wide table* (198) | `series` with a long table or `timevar`. |
| *type must be excel, delimited or dta* (198) | An invalid `type`. |
| *tfrequency() must be Y, H, Q, M, W or D* (198) | An invalid `tfrequency`. |
| *invalid cellrange(): …* (198) | Use `"B3:D5"`, `"B3"` or `":D5"` within the used bounds, with the start before or equal to the end. |
| *aggregate() must be mean, sum, first, last, min or max* (198) | An invalid `aggregate`. |
| *option aggregate() may not be combined with tostring* (198), *options float, ignore(), percent and dpcomma may not be combined with tostring* (198) | Incompatible options. |
| *preformat() must return a DataFrame*, *postformat() must return a DataFrame* (198) | The function given returned another type. |

## Julia-Specific Differences

PanelImport.jl 2.0.2 is a port of the Mata code of Stata's `xtimportu` 2.0.2 and, like rpanelimport, pypanelimport and mpanelimport 2.0.2, gives the same units, periods, values, variable names and labels and stored results. The differences from Stata (and, where noted, from the other ports) are:

- **Interface.** `panelimport(file; ...)` returns a `DataFrame` instead of replacing the data in memory; the options are keywords with the names of the Stata options (`panel` for `panelvar()`, `delimiter` for `delimiters()`), and the flags are `Bool`s. Stata's `export()` and `saving()` correspond to writing the `DataFrame` (e.g. with ReadStatTables.jl's `writestat` or CSV.jl); `clear` has no counterpart.
- **Types.** The time variable `year` is an `Int`, and the other frequencies are the `Date` of the first day of the period (Stata: `%t`-formatted integers; Python: dates; R: `Date`); missing values are `missing`, and value columns are `Union{Missing, Float64}` (`Float32` with `float`). Numeric identifiers are `Float64`, as Stata stores them as doubles (pypanelimport stores whole numbers as `int64`).
- **Labels and stored results.** The variable labels are the column metadata `"label"`, and the stored results of `r()` are the table metadata `"panelimport"`, a `Dict{String, Any}`; `varlist`, `panelvar` and `keep` are strings separated by blanks, as in Stata (pypanelimport: lists).
- **Notes and errors.** The notes and the summary line are `@info` log records (Stata: displayed text), silenced by `quiet = true` or a `NullLogger`; errors are thrown as `PanelImportError` with Stata's message, ending with the return code as in *… (r(601))*, and the return code (`e.code`, also from `as_dict(e)`).
- **`preformat` and `postformat`** are Julia functions of a `DataFrame` (Stata: commands run on the data in memory), which must return a `DataFrame`.
- **Readers.** .xlsx and .xlsm workbooks are read with XLSX.jl, Stata datasets with ReadStatTables.jl, and binary .xls workbooks (BIFF8) and delimited text by the package itself, so that the grid of strings is that of Stata's `import excel ..., allstring` and `import delimited ..., stringcols(_all)`.
- **Regular expressions.** `regex` and `encode` use PCRE (Stata: ICU), which differ in rare constructs.
- **Options of version 1.** `firstrow`, `varnames()`, `case()`, `force`, `replace`, `drop` and `tdestring` of version 1 of the Stata command (which Stata 2.0.2 accepts and ignores) have no counterpart, and Stata's other `import` subcommands (`sas`, `spss`, ...) are not ported.

## Correspondence with Stata, R, Python and MATLAB

The same function exists for Stata ([xtimportu](https://github.com/econcz/stata-xtimportu) 2.0.2), R ([rpanelimport](https://github.com/econcz/rpanelimport)), Python ([pypanelimport](https://github.com/econcz/pypanelimport)) and MATLAB/GNU Octave ([mpanelimport](https://github.com/econcz/mpanelimport)), all version 2.0.2. All ports have the same arguments and give the same results; each one is checked against the 97 cases of Stata's results.

| Feature | Stata (xtimportu 2.0.2) | R (rpanelimport 2.0.2) | Python (pypanelimport 2.0.2) | Julia (PanelImport.jl 2.0.2) | MATLAB/Octave (mpanelimport 2.0.2) |
|:---|:---|:---|:---|:---|:---|
| call | `xtimportu excel\|delimited\|use file, clear` | `panelimport(file)` | `panelimport.panelimport(file)` | `PanelImport.panelimport(file)` | `panelimport(file)` |
| file type | subcommand | `type` | `type` | `type` | `'type'` |
| units, kept identifiers | `panelvar()`, `keep()` | `panel`, `keep` | `panel`, `keep` | `panel`, `keep` | `'panel'`, `'keep'` |
| series and their labels | `series()`, `labels()` | `series`, `labels` | `series`, `labels` | `series`, `labels` | `'series'`, `'labels'` |
| selecting, renaming | `regex()`, `encode()` | `regex`, `encode` | `regex`, `encode` | `regex`, `encode` | `'regex'`, `'encode'` |
| time | `timevar()`, `tformat()`, `tfrequency()`, `tstring` | `timevar`, `tformat`, `tfrequency`, `tstring` | same names | same names (keywords) | same names |
| values | `generate()`, `float`, `ignore()`, `percent`, `dpcomma`, `tostring`, `missing()`, `noempty`, `aggregate()` | same names | same names | same names (keywords) | same names |
| reading | `sheet()`, `cellrange()`, `encoding()`, `delimiters()` | `sheet`, `cellrange`, `encoding`, `delimiter` | same names | same names | same names |
| commands on the grid / result | `preformat()`, `postformat()` | functions `preformat`, `postformat` | functions | functions | function handles |
| result | data in memory, `export()`, `saving()` | data frame | pandas DataFrame | `DataFrame` | table |
| variable labels | variable labels | attribute `"label"` | `df.attrs["labels"]` | column metadata `"label"` | `VariableDescriptions` |
| stored results | `r()` | attribute `"panelimport"` | `df.attrs["panelimport"]` | table metadata `"panelimport"` | second output |
| time variable | `%t` formatted integer | integer year, `Date` | integer year, date | `Int` year, `Date` | integer year, date |
| errors | error message and return code | `stop()` | `PanelImportError` | `PanelImportError` (`code`; message ending with `(r(<code>))`) | `error()` |

## Agreement with Stata

The comparison runner of the ports reads the 97 cases of the certification set of `xtimportu` 2.0.2 (Stata 19): Excel workbooks (.xlsx and binary .xls), CSV, TSV and text files of the IMF, World Bank, Eurostat, OECD, ECB, BIS, Bank of England, Czech National Bank, Fed, FRED, ILO, ONS and Our World in Data, UTF-16 and Latin-1 text, Stata datasets, HTML and XML decoys and synthetic edge cases. In all 97 cases (89 results and 8 errors), the stored results, the variable names, types and labels and every cell agree with Stata (numbers to a relative 10⁻¹⁰). A second battery of 867 cases (synthetic files with many layouts, period spellings, value formats, encodings and option sets, and more option sets on the files of the first battery, with the results of Stata 19) also agrees in all 867 cases, and so does a third battery of 251 cases from an independent test (quoted line breaks, mixed frequencies, invalid dates, damaged workbooks, header-only and empty files, the World Economic Outlook database of 2026 and option errors, with the results of Stata 19 and `xtimportu` 2.0.2). Labels are compared in their first 80 characters, the length of Stata's variable labels. A fourth battery checks daily observations against reported totals, distant headers, Excel ranges and quoted line breaks. All 218 cases agree with Stata. A fifth battery adds 244 cases, including false headers and worksheets with blank margins. A sixth battery adds 286 cases, including Excel sheets with formatted but empty margins. All 1,963 cases agree with Stata. An independent audit checked 215 additional cases and found no discrepancies across the six runtimes.

The test suite (`Pkg.test("PanelImport")`, 261 tests, passing on Julia 1.13) runs the 75 of the 97 cases whose inputs are small enough to ship (in `test/data`, with Stata's results; for the errors, also the return code), the regression tests for 2.0.2, the examples of the help file and of this README, the period formats of the Methods of the help file, the readers and the options.

```julia
using Pkg; Pkg.test("PanelImport")
```

## Limitations

- **Workbooks.** Binary .xls workbooks of Excel 97–2003 (BIFF8) are read by the package's own reader; workbooks of Excel 5.0/95 and older (BIFF5 and earlier) and encrypted workbooks are not supported. Numbers of Excel cells are written as Stata writes them, with 16 significant digits; in rare cells of .xls workbooks the last of the 16 digits differs from Stata's (a relative difference below 10⁻¹⁵), which can matter only if such a number is an identifier.
- **Masks.** `tformat` supports the mask letters `Y`, `H`, `Q`, `M`, `W`, `D` (with a century before `Y`, e.g. `"DM20Y"`), separated or as fixed-width digits; this is a subset of Stata's masks.
- **Encodings.** Delimited text is read as UTF-8, UTF-16 (LE or BE) or Latin-1 (`encoding = "latin1"`; Windows-1252 is read as Latin-1). As in Stata, `encoding` and `delimiter` given by the user are not reported in the metadata.
- **Regular expressions.** `regex` and `encode` use Julia's (PCRE) regular expressions; Stata uses ICU's, which differ in rare constructs.
- **`generate = "value"`** is the default and adds no prefix to the series of `series`; another name is a prefix, as in Stata.
- **One table per call**, as in Stata: several tables stacked in one sheet are read as one, with the header of the first; `cellrange` or `preformat` selects one of them. A header such as `2000/01` is a month unless the whole header is made of fiscal years, and a number between 1600 and 2299 in the header is a year.
- **Times of day** are not periods; dates with a time keep the date.
- **Weeks.** A week can span two months or years. Converting weeks to months, quarters, half years or years gives error 459. Daily observations can be converted to these frequencies, but not to weeks.
- **Memory.** The whole file is read into memory as a grid of strings; files of hundreds of megabytes need several times their size in memory.

## What's New in 2.0.2

- Long tables use the header before filtering by frequency. A named `timevar` can be below row 20. The last matching header before the data wins, even if the name moves to another column. A data value cannot supply the name.
- A reported year, half year, quarter, or month takes precedence over daily observations for that unit and period. Days still contribute where no total is reported.
- Populated cells determine the worksheet bounds. Formatting alone does not extend them. Column letters refer to the original worksheet, and header rows are counted from the selected grid. For example, if the data occupy `C5:E8`, then `C5`, `:E8`, and `C5:E8` select the same range. Invalid, reversed, or out-of-bounds ranges give error 198.
- Quoted fields preserve CR, LF, and CR LF exactly, even in the same cell.
- A time column without recognizable periods and unsupported conversions from weeks give error 459. A blank selection inside a table or a header without observations gives error 2000.
- Error messages end in the Stata return code, for example ` (r(601))` for a missing worksheet. A damaged workbook gives error 603.
- The HTML manual can also be built from a source archive without Git metadata.

## What's New in 2.0.0

Version 2.0.0 is the first release: the Julia port of Stata's `xtimportu` 2.0.0, with the same arguments as rpanelimport, pypanelimport and mpanelimport 2.0.0; the full list is in [CHANGELOG.md](https://github.com/econcz/PanelImport.jl/blob/main/CHANGELOG.md).

- `panelimport()`: the import of time series and panel data from Excel workbooks (.xlsx, .xlsm and binary .xls), delimited text (also the UTF-16 exports of the IMF World Economic Outlook with an .xls extension) and Stata datasets as units, a time variable and values, with wide and long layouts, headers of two rows, positional periods, the split of Eurostat TSV identifiers, the detection of decimal commas and the cleaning of values.
- The variable labels as column metadata `"label"` and Stata's stored results as table metadata `"panelimport"`; `preformat` and `postformat` functions; notes logged with `@info` unless `quiet`.
- `PanelImportError` with Stata's messages and return codes, and `as_dict()`.
- Tests against the results of Stata 19 with `xtimportu` 2.0.0, and this manual (Documenter.jl).

## Citing

If you use PanelImport.jl in your work, please cite the version of the package you used (`pkgversion(PanelImport)`):

Bolotov, I. (2026). *PanelImport.jl: Import Time Series and Panel Data from Non-Trivial Spreadsheets and Text Files*. Julia package version 2.0.2. [https://github.com/econcz/PanelImport.jl](https://github.com/econcz/PanelImport.jl)

and the Stata command it ports:

Bolotov, I. (2020). XTIMPORTU: Stata module to import monthly, quarterly, half-yearly, or yearly time series and panel data as panelvar timevar valuevar from a supported file format to memory or a file. Statistical Software Components S458880, Boston College Department of Economics. [https://ideas.repec.org/c/boc/bocode/s458880.html](https://ideas.repec.org/c/boc/bocode/s458880.html)

```bibtex
@manual{panelimportjl,
  author  = {Bolotov, I.},
  title   = {{PanelImport.jl}: Import Time Series and Panel Data from
             Non-Trivial Spreadsheets and Text Files},
  year    = {2026},
  note    = {Julia package version 2.0.2},
  url     = {https://github.com/econcz/PanelImport.jl}
}

@misc{bolotov2020xtimportu,
  author       = {Bolotov, I.},
  title        = {{XTIMPORTU}: Stata module to import monthly, quarterly,
                  half-yearly, or yearly time series and panel data as
                  panelvar timevar valuevar from a supported file format to
                  memory or a file},
  year         = {2020},
  howpublished = {Statistical Software Components S458880, Boston College
                  Department of Economics},
  url          = {https://ideas.repec.org/c/boc/bocode/s458880.html}
}
```

## Acknowledgments

The preparation of versions 2.0.0 and 2.0.2 — code, tests and documentation — was assisted by Claude (Anthropic), an AI assistant.

## Bibliography

Bolotov, I. (2020). XTIMPORTU: Stata module to import monthly, quarterly, half-yearly, or yearly time series and panel data as panelvar timevar valuevar from a supported file format to memory or a file. Statistical Software Components S458880, Boston College Department of Economics. [https://ideas.repec.org/c/boc/bocode/s458880.html](https://ideas.repec.org/c/boc/bocode/s458880.html)

## License

MIT License — see the [LICENSE](LICENSE) file.
