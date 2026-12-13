# PanelImport.jl — Import Time Series and Panel Data from Non-Trivial Spreadsheets and Text Files

**PanelImport.jl** imports time series and panel data from tables that a plain reader does not turn into a panel: tables with titles, notes and footers around the data, periods in the header ("wide" tables) or in a column ("long" tables), headers of two rows (years over quarters or months), merged cells, identifiers in several columns, several series in one table, missing-value codes such as `n/a` or `--`, thousands separators and decimal commas. The file (Excel, delimited text, IMF World Economic Outlook exports, a Stata dataset) is read as a grid of strings; the header with the periods or the time column, the identifiers, the data rows and the values are found in it, and the result is a `DataFrame` with one row per unit and period: the identifiers (a single one is named `unit`), a time variable named `year`, `halfyear`, `quarter`, `month`, `week` or `date`, and one or more value variables, sorted by the units and time. Its first aim is the export files of the IMF World Economic Outlook database (tab-delimited UTF-16 text with an .xls extension); the downloads of the World Bank, Eurostat (TSV and SDMX-CSV), the OECD, the ECB, the BIS, FRED, the Bank of England, the ONS, the ILO, Our World in Data and the Czech National Bank are read without preparation.

Version 2.0.4 is the Julia port of Stata's [`xtimportu`](https://github.com/econcz/stata-xtimportu) 2.0.4 (Bolotov, 2020, see [Bibliography](@ref bibliography)) and corresponds to the R package [rpanelimport](https://github.com/econcz/rpanelimport), the Python package [pypanelimport](https://github.com/econcz/pypanelimport) and the MATLAB/Octave package [mpanelimport](https://github.com/econcz/mpanelimport) 2.0.4, which share its function and arguments ([Correspondence](@ref correspondence-with-stata-r-python-and-matlab)); the [Julia-specific differences](@ref julia-specific-differences) are listed in the documentation. On the 97 cases of the certification set of `xtimportu` (Stata 19), the results agree with Stata in all 97 cases ([Agreement with Stata](@ref agreement-with-stata)). Changes between versions are listed in [CHANGELOG.md](https://github.com/econcz/PanelImport.jl/blob/main/CHANGELOG.md).

## [Installation](@id installation)

```julia
using Pkg
Pkg.add(url = "https://github.com/econcz/PanelImport.jl")
```

The package requires Julia ≥ 1.10 and depends on DataFrames.jl, XLSX.jl (Excel workbooks .xlsx and .xlsm) and ReadStatTables.jl (Stata datasets), all installed automatically. Delimited text and old binary Excel workbooks (.xls, Excel 97–2003) are read by the package itself.

## [Quick Start](@id quick-start)

```julia
using PanelImport, DataFrames

write("gdp.csv", "Table 1. Real GDP growth, percent\n\n",
      "Country;2020Q1;2020Q2;2020Q3\n", "Austria;-2,4;-11,8;11,3\n",
      "Czechia;-3,1;-8,9;n/a\n\n", "Note: preliminary\n")
d = panelimport("gdp.csv"; dpcomma = true)   # units, quarter, value
metadata(d, "panelimport")["freq"]            # "quarterly"
```

The title, the empty line and the note are left out, the quarters of the header become the time variable `quarter` and the countries the units; see [Example 2](@ref 2-a-semicolon-delimited-file-with-a-title-decimal-commas-and-notes) for the output.

## Contents

```@contents
Pages = ["method.md", "examples.md", "reference.md", "troubleshooting.md", "versions.md", "citing.md", "api.md"]
Depth = 1
```
