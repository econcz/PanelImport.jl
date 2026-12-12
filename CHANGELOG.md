# Changelog

All notable changes to this project are documented in this file. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [2.0.0] – 2026-12-12

The first release: the Julia port of Stata's `xtimportu` 2.0.0, with the same arguments as the R package rpanelimport, the Python package pypanelimport and the MATLAB/Octave package mpanelimport 2.0.0. The preparation of version 2.0.0 — code, tests and documentation — was assisted by Claude (Anthropic), an AI assistant.

### Added

- `panelimport`, `PanelImportError` and `as_dict`: the import of time series and panel data from Excel workbooks, delimited text (including the UTF-16 exports of the IMF World Economic Outlook with an .xls extension) and Stata datasets as units, a time variable and values; the Mata code of `xtimportu` (the period parser, the header search, two-row headers, positional periods, wide and long layouts, the split of Eurostat TSV identifiers, the scan for decimal commas, the cleaning of values, units, series, kept identifiers, names, labels, aggregation, notes and errors) ported function by function.
- Readers that give the grid of strings of Stata's `import delimited ..., varnames(nonames) stringcols(_all) bindquote(strict)` (detection of the encoding and the delimiter, quoted line breaks, empty lines skipped) and `import excel ..., allstring` (XLSX.jl for .xlsx and .xlsm; an OLE2/BIFF8 reader for binary .xls workbooks of Excel 97–2003; dates and numbers written as Stata writes them).
- The variable labels as column metadata `"label"` and Stata's stored results as table metadata `"panelimport"`; `preformat` and `postformat` functions; notes logged with `@info` unless `quiet`.
- `PanelImportError` with Stata's messages and return codes (`code`), and `as_dict`.
- Test suite `test/runtests.jl` (173 tests, run by `Pkg.test`, passing on Julia 1.13) against the results of Stata 19 with `xtimportu` 2.0.0: 75 cases of its certification set with their inputs, the examples of its help file, of the README and of the manual, the period formats of its Methods, the readers and the options. The comparison runner of the ports gives agreement with Stata in all 97 cases of the certification set and in all 867 cases of a second battery.
- Documentation: the README and a manual built with Documenter.jl (`docs/`: How PanelImport Works, ten examples with their output, the User Reference of every argument and result, Troubleshooting and Limitations, Differences and Changes, Citing and License, API), and the GitHub Actions workflows CI, Documentation and TagBot.
