# Changelog

All notable changes to this project are documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.2] – 2026-12-13

Ports the corrections of Stata's `xtimportu` 2.0.2, made after an independent test of the five language versions (Stata, R, Python, Julia, MATLAB/Octave); rpanelimport, pypanelimport and mpanelimport move to 2.0.2 as well. The preparation of version 2.0.2 was assisted by Claude (Anthropic), an AI assistant.

### Fixed

- Long tables use the header before filtering by frequency. A named `timevar` can be below row 20. The last matching header before the data wins, even if the name moves to another column. A data value cannot supply the name.
- A reported year, half year, quarter, or month takes precedence over daily observations for that unit and period. Days still contribute where no total is reported.
- Populated cells determine the worksheet bounds. Formatting alone does not extend them. Column letters refer to the original worksheet, and header rows are counted from the selected grid. For example, if the data occupy `C5:E8`, then `C5`, `:E8`, and `C5:E8` select the same range. Invalid, reversed, or out-of-bounds ranges give error 198.
- A time column without any period (e.g. text, or compact dates such as `20240228` without `tformat = "YMD"`) throws *no time periods found in the time column* (459), checked before any frequency selection; before, an internal `InexactError: Int64(Inf)` was thrown.
- In the ONS reference file, the header is now row 8 for every frequency selection.
- Requests to convert weeks to years, half years, quarters or months give a clear error (459).
- Quoted fields preserve CR, LF, and CR LF exactly, even in the same cell.
- Errors carry Stata's return codes, and every message ends with them, as in *worksheet Not present not found (r(601))* (`PanelImportError` adds the suffix when a `code` is given; it is displayed as `PanelImportError: <message>`). A damaged workbook (.xlsx or .xls that cannot be read) gives 603 instead of a raw `ArgumentError` or `BoundsError`, the structural errors of the .xls reader 603 instead of 610, a missing worksheet 601, and an unreadable Stata dataset 610.

### Added

- Regression tests for these fixes (`test/data/in/fix202`, from the independent test), a wide table with a single selected period, a header-only file, and the return codes of the error cases of the certification set; the Stata results of the ONS cases regenerated with `xtimportu` 2.0.2; `.gitattributes` keeps the test data byte for byte on every platform (no line-end conversion). The test suite has 261 tests. All 1,963 cases in the six comparison batteries agree with Stata.

### Changed

- The HTML manual can also be built from a source archive without Git metadata.
- README: the links to the manual point to its sources in `docs/src` (the Documenter.jl manual is not deployed to GitHub Pages), with instructions to build it locally; the docs and coverage badges are removed.
- Documentation of the header of long tables, the conversion of frequencies, quoted line breaks and the return codes (README, manual, docstrings).

## [2.0.0] – 2026-12-12

The first release: the Julia port of Stata's `xtimportu` 2.0.0, with the same arguments as the R package rpanelimport, the Python package pypanelimport and the MATLAB/Octave package mpanelimport 2.0.0. The preparation of version 2.0.0 — code, tests and documentation — was assisted by Claude (Anthropic), an AI assistant.

### Added

- `panelimport`, `PanelImportError` and `as_dict`: the import of time series and panel data from Excel workbooks, delimited text (including the UTF-16 exports of the IMF World Economic Outlook with an .xls extension) and Stata datasets as units, a time variable and values; the Mata code of `xtimportu` (the period parser, the header search, two-row headers, positional periods, wide and long layouts, the split of Eurostat TSV identifiers, the scan for decimal commas, the cleaning of values, units, series, kept identifiers, names, labels, aggregation, notes and errors) ported function by function.
- Readers that give the grid of strings of Stata's `import delimited ..., varnames(nonames) stringcols(_all) bindquote(strict)` (detection of the encoding and the delimiter, quoted line breaks, empty lines skipped) and `import excel ..., allstring` (XLSX.jl for .xlsx and .xlsm; an OLE2/BIFF8 reader for binary .xls workbooks of Excel 97–2003; dates and numbers written as Stata writes them).
- The variable labels as column metadata `"label"` and Stata's stored results as table metadata `"panelimport"`; `preformat` and `postformat` functions; notes logged with `@info` unless `quiet`.
- `PanelImportError` with Stata's messages and return codes (`code`), and `as_dict`.
- Test suite `test/runtests.jl` (173 tests, run by `Pkg.test`, passing on Julia 1.13) against the results of Stata 19 with `xtimportu` 2.0.0: 75 cases of its certification set with their inputs, the examples of its help file, of the README and of the manual, the period formats of its Methods, the readers and the options. The comparison runner of the ports gives agreement with Stata in all 97 cases of the certification set and in all 867 cases of a second battery.
- Documentation: the README and a manual built with Documenter.jl (`docs/`: How PanelImport Works, ten examples with their output, the User Reference of every argument and result, Troubleshooting and Limitations, Differences and Changes, Citing and License, API), and the GitHub Actions workflows CI, Documentation and TagBot.
