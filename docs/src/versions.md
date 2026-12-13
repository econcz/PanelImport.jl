# Differences and Changes

## [Julia-Specific Differences](@id julia-specific-differences)

PanelImport.jl 2.0.4 is a port of the Mata code of Stata's `xtimportu` 2.0.4 and, like rpanelimport, pypanelimport and mpanelimport 2.0.4, gives the same units, periods, values, variable names and labels and stored results. The differences from Stata (and, where noted, from the other ports) are:

- **Interface.** `panelimport(file; ...)` returns a `DataFrame` instead of replacing the data in memory; the options are keywords with the names of the Stata options (`panel` for `panelvar()`, `delimiter` for `delimiters()`), and the flags are `Bool`s. Stata's `export()` and `saving()` correspond to writing the `DataFrame` (e.g. with ReadStatTables.jl's `writestat` or CSV.jl); `clear` has no counterpart.
- **Types.** The time variable `year` is an `Int`, and the other frequencies are the `Date` of the first day of the period (Stata: `%t`-formatted integers; Python: dates; R: `Date`); missing values are `missing`, and value columns are `Union{Missing, Float64}` (`Float32` with `float`). Numeric identifiers are `Float64`, as Stata stores them as doubles (pypanelimport stores whole numbers as `int64`).
- **Labels and stored results.** The variable labels are the column metadata `"label"`, and the stored results of `r()` are the table metadata `"panelimport"`, a `Dict{String, Any}`; `varlist`, `panelvar` and `keep` are strings separated by blanks, as in Stata (pypanelimport: lists).
- **Notes and errors.** The notes and the summary line are `@info` log records (Stata: displayed text), silenced by `quiet = true` or a `NullLogger`; errors are thrown as `PanelImportError` with Stata's message, ending with the return code as in *… (r(601))*, and the return code (`e.code`, also from `as_dict(e)`).
- **`preformat` and `postformat`** are Julia functions of a `DataFrame` (Stata: commands run on the data in memory), which must return a `DataFrame`.
- **Readers.** .xlsx and .xlsm workbooks are read with XLSX.jl, Stata datasets with ReadStatTables.jl, and binary .xls workbooks (BIFF8) and delimited text by the package itself, so that the grid of strings is that of Stata's `import excel ..., allstring` and `import delimited ..., stringcols(_all)`.
- **Regular expressions.** `regex` and `encode` use PCRE (Stata: ICU), which differ in rare constructs.
- **Options of version 1.** `firstrow`, `varnames()`, `case()`, `force`, `replace`, `drop` and `tdestring` of version 1 of the Stata command (which Stata 2.0.4 accepts and ignores) have no counterpart, and Stata's other `import` subcommands (`sas`, `spss`, ...) are not ported.

## [Correspondence with Stata, R, Python and MATLAB](@id correspondence-with-stata-r-python-and-matlab)

The same function exists for Stata ([xtimportu](https://github.com/econcz/stata-xtimportu) 2.0.4), R ([rpanelimport](https://github.com/econcz/rpanelimport)), Python ([pypanelimport](https://github.com/econcz/pypanelimport)) and MATLAB/GNU Octave ([mpanelimport](https://github.com/econcz/mpanelimport)), all version 2.0.4. All ports have the same arguments and give the same results; each one is checked against the 97 cases of Stata's results.

| Feature | Stata (xtimportu 2.0.4) | R (rpanelimport 2.0.4) | Python (pypanelimport 2.0.4) | Julia (PanelImport.jl 2.0.4) | MATLAB/Octave (mpanelimport 2.0.4) |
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

## [Agreement with Stata](@id agreement-with-stata)

The comparison runner of the ports reads the 97 cases of the certification set of `xtimportu` 2.0.4 (Stata 19): Excel workbooks (.xlsx and binary .xls), CSV, TSV and text files of the IMF, World Bank, Eurostat, OECD, ECB, BIS, Bank of England, Czech National Bank, Fed, FRED, ILO, ONS and Our World in Data, UTF-16 and Latin-1 text, Stata datasets, HTML and XML decoys and synthetic edge cases. In all 97 cases (89 results and 8 errors), the stored results, the variable names, types and labels and every cell agree with Stata (numbers to a relative 10⁻¹⁰). A second battery of 867 cases (synthetic files with many layouts, period spellings, value formats, encodings and option sets, and more option sets on the files of the first battery, with the results of Stata 19) also agrees in all 867 cases, and so does a third battery of 251 cases from an independent test (quoted line breaks, mixed frequencies, invalid dates, damaged workbooks, header-only and empty files, the World Economic Outlook database of 2026 and option errors, with the results of Stata 19 and `xtimportu` 2.0.4). Labels are compared in their first 80 characters, the length of Stata's variable labels. A fourth battery checks daily observations against reported totals, distant headers, Excel ranges and quoted line breaks. All 218 cases agree with Stata. A fifth battery adds 244 cases, including false headers and worksheets with blank margins. All 1,677 cases agree with Stata.

The test suite (`Pkg.test("PanelImport")`, 261 tests, passing on Julia 1.13) runs the 75 of the 97 cases whose inputs are small enough to ship (in `test/data`, with Stata's results; for the errors, also the return code), the regression tests of versions 2.0.2, 2.0.3 and 2.0.4, the examples of the help file and of this manual, the period formats of the Methods of the help file, the readers and the options.

```julia
using Pkg; Pkg.test("PanelImport")
```

## [What's New in 2.0.4](@id whats-new-in-204)

- `timevar` no longer treats a data value as a column name. It uses the last matching header before the data, even if an earlier match is in another column.
- Excel coordinates refer to the original sheet. If the used range is `C5:E8`, `C5`, `:E8` and `C5:E8` all select that range, with header row 1 if the header is at C5. An explicit start above or to the left of the used range gives error 198.

## [What's New in 2.0.3](@id whats-new-in-203)

- In a long table, a reported year, half year, quarter or month takes precedence over daily observations for that unit and period. The importer drops the overlapping days before counting duplicates or aggregating, regardless of row order. It keeps days for other units and periods.
- `timevar` now finds a named column even when its header is below row 20.
- Excel ranges must be ordered and within the worksheet's used bounds. Use `A1:C3`, `B2` (from B2 onward) or `:C3` (through C3). Invalid ranges, including `B2:`, give error 198.
- Quoted text preserves lone CR, LF and CR LF separately, including when they occur in the same cell.
- The HTML manual can also be built from a source archive without Git metadata.

## [What's New in 2.0.2](@id whats-new-in-202)

Version 2.0.2 ports the corrections of Stata's `xtimportu` 2.0.2, made after an independent test of the five language versions; the full list is in [CHANGELOG.md](https://github.com/econcz/PanelImport.jl/blob/main/CHANGELOG.md).

- A time column without any period (e.g. text, or compact dates such as `20240228` without `tformat`) throws *no time periods found in the time column* (459); before, an internal error (`InexactError`) was thrown.
- The header of a long table is found before the rows are selected by frequency, so that a first row of another frequency (e.g. a year above months with `tfrequency = "M"`) no longer takes the place of the header.
- Requests to convert weeks to years, half years, quarters or months give a clear error (459).
- Line breaks within quoted cells of text files are kept as in the file (CR LF or LF); before, CR LF became CR.
- Errors carry Stata's return codes, and every message ends with them (*… (r(601))*): a damaged workbook (.xlsx or .xls) gives 603 instead of a raw reader error (`ArgumentError`, `BoundsError`), a missing worksheet 601.

## [What's New in 2.0.0](@id whats-new-in-200)

Version 2.0.0 is the first release: the Julia port of Stata's `xtimportu` 2.0.0, with the same arguments as rpanelimport, pypanelimport and mpanelimport 2.0.0; the full list is in [CHANGELOG.md](https://github.com/econcz/PanelImport.jl/blob/main/CHANGELOG.md).

- `panelimport()`: the import of time series and panel data from Excel workbooks (.xlsx, .xlsm and binary .xls), delimited text (also the UTF-16 exports of the IMF World Economic Outlook with an .xls extension) and Stata datasets as units, a time variable and values, with wide and long layouts, headers of two rows, positional periods, the split of Eurostat TSV identifiers, the detection of decimal commas and the cleaning of values.
- The variable labels as column metadata `"label"` and Stata's stored results as table metadata `"panelimport"`; `preformat` and `postformat` functions; notes logged with `@info` unless `quiet`.
- `PanelImportError` with Stata's messages and return codes, and `as_dict()`.
- Tests against the results of Stata 19 with `xtimportu` 2.0.0, and this manual (Documenter.jl).
