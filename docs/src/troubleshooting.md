# Troubleshooting and Limitations

## [Warnings and Troubleshooting](@id warnings-and-troubleshooting)

PanelImport.jl reports problems in two ways. Invalid options and files that hold no panel throw a [`PanelImportError`](@ref) with the message and the return code of Stata's `xtimportu`. Decisions that the parser makes on its own (a sheet skipped, columns or rows left out, decimal commas detected) are reported as notes, logged with `@info` before the summary line (the note on non-numeric cells and on decimal commas after it), and the result is still returned; the counts are also in the metadata `"panelimport"` (`nonnumeric`, `duplicates`).

`quiet = true` silences the notes and the summary line; `with_logger(NullLogger()) do … end` (from `Logging`) does the same, and a custom logger can collect them.

If the header or the time column is not the intended one, `preformat` (e.g. `g -> g[4:end, :]`), `cellrange`, `timevar`, `tformat` or `tfrequency` settle it; `panel` and `keep` settle the units and the kept identifiers.

### [Notes](@id notes)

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
| *commas were read as decimal separators (no cell has a decimal point)* | Decimal commas were detected (see [Values](@ref values)). | Nothing, or `dpcomma = true` to state it. If the commas separate thousands, remove them with `ignore = ","`. |

### [Errors (`PanelImportError`)](@id errors-of-panelimport)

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
| *no time periods found in the header or in a column* (459) | The periods are not recognized; use `tformat`, or `preformat` to bring them to a known form (see [Periods](@ref periods)). |
| *no time periods found in the time column* (459) | No cell of the time column of a long table (given by `timevar`) holds a period, e.g. text or compact dates such as `20240228`; use `tformat` (`"YMD"`) or another `timevar`. |
| *no … periods in the header* / *no … periods in the time column* (459) | No period of the frequency of `tfrequency`. |
| *weekly periods cannot be converted to yearly periods* (likewise daily; half-yearly, quarterly, monthly) (459) | A long table of weeks or days with `tfrequency = "Y"`, `"H"`, `"Q"` or `"M"`: weeks and days are not aggregated. Aggregate them with `postformat` (e.g. `groupby` and `combine`). |
| *more than … columns for …; use preformat() to drop totals* (198) | A year repeated more often than the periods of `tfrequency` in a year, e.g. quarters and an annual total under the same year. |
| *no data rows below the header* (2000) | No numbers (or missing codes) under the periods, e.g. a file with a header only. |
| *no rows match regex()* (2000) | `regex` matches no identifier. |
| *no columns besides the time column* (2000) | A long table with the time column only. |
| *no value columns next to the time column* (459) | A long table without numeric columns. |
| *panelvar(): column … not found*, likewise *keep()*, *series()*, *labels()*, *timevar()* (111) | See **Columns** in [User Reference](@ref importing-panelimport) for the names of the columns. |
| *timevar(): one column required*, *series(): one column required* (198) | `timevar` and `series` take one column. |
| *series() requires a wide table* (198) | `series` with a long table or `timevar`. |
| *type must be excel, delimited or dta* (198) | An invalid `type`. |
| *tfrequency() must be Y, H, Q, M, W or D* (198) | An invalid `tfrequency`. |
| *invalid cellrange(): …* (198) | A `cellrange` that is not of the form `"B3:D5"`, `"B3"` or `"B3:"`. |
| *aggregate() must be mean, sum, first, last, min or max* (198) | An invalid `aggregate`. |
| *option aggregate() may not be combined with tostring* (198), *options float, ignore(), percent and dpcomma may not be combined with tostring* (198) | Incompatible options. |
| *preformat() must return a DataFrame*, *postformat() must return a DataFrame* (198) | The function given returned another type. |

## [Limitations](@id limitations)

- **Workbooks.** Binary .xls workbooks of Excel 97–2003 (BIFF8) are read by the package's own reader; workbooks of Excel 5.0/95 and older (BIFF5 and earlier) and encrypted workbooks are not supported. Numbers of Excel cells are written as Stata writes them, with 16 significant digits; in rare cells of .xls workbooks the last of the 16 digits differs from Stata's (a relative difference below 10⁻¹⁵), which can matter only if such a number is an identifier.
- **Masks.** `tformat` supports the mask letters `Y`, `H`, `Q`, `M`, `W`, `D` (with a century before `Y`, e.g. `"DM20Y"`), separated or as fixed-width digits; this is a subset of Stata's masks.
- **Encodings.** Delimited text is read as UTF-8, UTF-16 (LE or BE) or Latin-1 (`encoding = "latin1"`; Windows-1252 is read as Latin-1). As in Stata, `encoding` and `delimiter` given by the user are not reported in the metadata.
- **Regular expressions.** `regex` and `encode` use Julia's (PCRE) regular expressions; Stata uses ICU's, which differ in rare constructs.
- **`generate = "value"`** is the default and adds no prefix to the series of `series`; another name is a prefix, as in Stata.
- **One table per call**, as in Stata: several tables stacked in one sheet are read as one, with the header of the first; `cellrange` or `preformat` selects one of them. A header such as `2000/01` is a month unless the whole header is made of fiscal years, and a number between 1600 and 2299 in the header is a year.
- **Times of day** are not periods; dates with a time keep the date.
- **Weeks and days** are not aggregated to years, half years, quarters or months by `tfrequency` (an error, 459), as in Stata; `postformat` can aggregate them.
- **Memory.** The whole file is read into memory as a grid of strings; files of hundreds of megabytes need several times their size in memory.
