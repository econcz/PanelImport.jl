# [User Reference](@id user-reference)

The docstrings (`?panelimport`, `?PanelImportError`, `?as_dict` in the Julia REPL, and the [API](api.md) page) describe the functions, their keywords and the output structures; this page describes them in full.

## [Importing: `panelimport()`](@id importing-panelimport)

```julia
d = panelimport(file; type = nothing, panel = nothing, keep = nothing,
                series = nothing, labels = nothing, regex = nothing,
                encode = nothing, timevar = nothing, tformat = nothing,
                tfrequency = nothing, tstring = false, generate = "value",
                float = false, ignore = nothing, percent = false,
                dpcomma = false, tostring = false, missing = nothing,
                noempty = false, aggregate = nothing, sheet = nothing,
                cellrange = nothing, encoding = nothing, delimiter = nothing,
                preformat = nothing, postformat = nothing, quiet = false)
```

`panelimport()` imports time series and panel data from a non-trivial spreadsheet or text file and returns a `DataFrame` with one row per unit and period (see [How PanelImport Works](@ref how-panelimport-works)). The keywords correspond by name to the options of Stata's `xtimportu` 2.0.2 and to the arguments of `panelimport()` in rpanelimport, pypanelimport and mpanelimport ([Correspondence](@ref correspondence-with-stata-r-python-and-matlab)).

**Columns.** The keywords `panel`, `keep`, `series`, `labels` and `timevar` name columns of the table. A column is named by the name that `panelimport()` gives it (lower case, letters, digits and underscores: `"weosubjectcode"`), by its header text (`"WEO Subject Code"`), by its Excel letter (`"A"`, also for delimited text) or as `"v1"`, `"v2"`, ... (its position in the file); case does not matter. Several columns are given as a string of names separated by blanks (`"iso country"`) or as a vector (`["iso", "country"]`); a name with blanks must be given in a vector.

**Keywords:**

`file` : *AbstractString* \
    The path of the file. A missing file throws `file … not found` (601).

`type` : *String* or `nothing`, default = `nothing` \
    The type of the file: `"excel"`, `"delimited"` or `"dta"` (also `"use"`, Stata's subcommand). By default, it is given by the extension: .xls, .xlsx and .xlsm are Excel, .dta a Stata dataset, anything else delimited text. A "workbook" that is text, such as the tab-delimited UTF-16 exports of the IMF World Economic Outlook, is read as delimited text with a note; an HTML or XML file is rejected (610).

`panel` : *String*, *Vector* or `nothing`, default = `nothing` \
    The identifier columns of the units (Stata's `panelvar()`). By default, the shortest set of varying identifier columns, from the left, that identifies the rows (with `series`, together with the series; in a long table, together with the period). A single unit column is named `unit`; several keep their names.

`keep` : *String*, *Vector* or `nothing`, default = `nothing` \
    Other identifier columns kept in the result. By default, the constant identifier columns (e.g. the frequency or the unit of measure of an SDMX file) are kept; in a long table, all identifier columns are kept.

`series` : *String*, *Vector* or `nothing`, default = `nothing` \
    A column whose values name the series (e.g. the subject codes of the WEO): each series becomes a value variable, named after the cleaned value (with the prefix of `generate`). Only for wide tables (`series() requires a wide table`, 198).

`labels` : *String*, *Vector* or `nothing`, default = `nothing` \
    Columns whose values label the variables of `series` (joined by `"; "`), stored as their column metadata `"label"`.

`regex` : *String* or `nothing`, default = `nothing` \
    A regular expression (PCRE): only the rows whose identifiers (the units, or the columns of `panel`) match it are kept. `no rows match regex()` (2000) if none does.

`encode` : *String* or `nothing`, default = `nothing` \
    New names for the matches of the alternatives of `regex`, separated by `|` in the same order: `regex = "CZE|SVK"`, `encode = "Czechia|Slovakia"` relabels CZE as Czechia and SVK as Slovakia.

`timevar` : *String*, *Vector* or `nothing`, default = `nothing` \
    The time column of a long table (exactly one column); it makes the table long.

`tformat` : *String* or `nothing`, default = `nothing` \
    A mask for the periods instead of the automatic recognition, made of the letters `Y`, `H`, `Q`, `M`, `W` and `D` in the order of the cells (e.g. `"YQ"` for `2020 3`, `"DMY"` for `31.12.2020`, `"MY"` for `03/2020`), with an optional century before `Y` (`"DM20Y"` for `31.12.20`); the parts may be separated by any non-alphanumeric characters or be fixed-width digits. A subset of Stata's masks.

`tfrequency` : *String* or `nothing`, default = `nothing` \
    The frequency of the result: `"Y"` (also `"A"`), `"H"` (also `"S"`), `"Q"`, `"M"`, `"W"` or `"D"`, case-insensitive. By default, the most frequent frequency of the header or the time column. In a wide table, columns of other frequencies are left out, and a header of repeated or merged years is read by the position of the sub-periods within each year; in a long table without rows of this frequency, half years, quarters and months are converted to it (and combined by `aggregate`). For each unit and period, a reported year, half year, quarter or month takes precedence over daily observations. Where no such row exists, days can be converted to the requested frequency before aggregation. Weeks cannot be converted to these periods, nor days to weeks (459). Another value throws `tfrequency() must be Y, H, Q, M, W or D` (198).

`tstring` : *Bool*, default = `false` \
    The time variable as strings: `"2020"`, `"2020-H1"`, `"2020-Q1"`, `"2020-M1"`, `"2020-W5"`, `"2020-01-31"`. The rows are still sorted in time order.

`generate` : *String*, default = `"value"` \
    The name of the value variable; with `series` or several value columns, the prefix of their names. The default `"value"` names a single value variable `value` and adds no prefix to several.

`float` : *Bool*, default = `false` \
    The values as `Float32` (Stata's `float`) instead of `Float64`.

`ignore` : *String* or `nothing`, default = `nothing` \
    Characters removed from the values before they are read (e.g. `"$€"`).

`percent` : *Bool*, default = `false` \
    The values divided by 100.

`dpcomma` : *Bool*, default = `false` \
    Commas are decimal separators (`1,5`, `1.234,5`). Without it, decimal commas are detected, with a note, when no number in the table has a decimal point and either some number can only be read so (`1,5`, `0,123`) or the file is delimited by semicolons or pipes.

`tostring` : *Bool*, default = `false` \
    The values as the strings of the file. It may not be combined with `float`, `ignore`, `percent`, `dpcomma` or `aggregate` (198).

`missing` : *String*, *Vector* or `nothing`, default = `nothing` \
    Further codes of missing values, as a string of codes separated by blanks or a vector (compared without regard to case), in addition to the defaults: an empty cell, `.`, `n/a`, `na`, `n.a.`, `nan`, `null`, `none`, `-`, `--`, `---`, en and em dashes, `..`, `...`, `x`, `:`, `ND` and the Excel errors (`#N/A`, `#VALUE!`, ...).

`noempty` : *Bool*, default = `false` \
    Drop the rows without any value (with a note).

`aggregate` : *String* or `nothing`, default = `nothing` \
    `"mean"`, `"sum"`, `"first"`, `"last"`, `"min"` or `"max"`: the repeated rows of a unit and period of a long table (e.g. the months of a year with `tfrequency = "Y"`) are combined. By default, the first row is kept, with a note. Another value throws `aggregate() must be mean, sum, first, last, min or max` (198).

`sheet` : *String*, *Integer* or `nothing`, default = `nothing` \
    The worksheet of a workbook, by name (case-insensitive if no name matches exactly) or by position. Without it, the first sheet is read, or the next one with periods if the first has none (with a note). `worksheet … not found` (601) otherwise.

`cellrange` : *String* or `nothing`, default = `nothing` \
    The range of a workbook that is read: `"B3:D5"`, `"B3"` (from B3 onward) or `":D5"` (through D5). Reversed or out-of-bounds ranges give error 198. Excel coordinates refer to the original sheet. If the used range is `C5:E8`, `C5`, `:E8` and `C5:E8` all select that range, with header row 1 if the header is at C5. An explicit start above or to the left of the used range gives error 198.

`encoding` : *String* or `nothing`, default = `nothing` \
    The encoding of delimited text: `"utf-8"`, `"utf-16le"`, `"utf-16be"`, `"utf-16"` or `"latin1"` (also `"iso-8859-1"`, `"windows-1252"`, `"cp1252"`). By default, detected from the byte-order mark, the pattern of zero bytes (UTF-16 without a mark) and the validity of UTF-8.

`delimiter` : *String* or `nothing`, default = `nothing` \
    The delimiter of delimited text: `","`, `";"`, `"|"`, `"tab"` (or `"\t"`), or a string of several characters, each of which is a delimiter. By default, the one of tab, semicolon, pipe and comma whose most common count per line is shared by the most lines.

`preformat` : *Function* or `nothing`, default = `nothing` \
    A function of the grid of strings, run before the grid is parsed. It receives a `DataFrame` of strings with the columns `A`, `B`, ... of a workbook, `v1`, `v2`, ... of delimited text or the variables of a dataset, and must return a `DataFrame` (e.g. `g -> g[4:end, :]` drops the first three rows); the cells of the returned `DataFrame` are converted to strings again.

`postformat` : *Function* or `nothing`, default = `nothing` \
    A function of the result, which must return a `DataFrame` (e.g. `x -> x[x.value .!== missing, :]`); the metadata `"panelimport"` is set on the returned `DataFrame` again.

`quiet` : *Bool*, default = `false` \
    No notes and no summary line.

## [Result](@id result-ref)

A `DataFrame` with one row per unit and period, sorted by the units and time:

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

The notes of Stata (e.g. *commas were read as decimal separators*) and the summary line (*(wide table, header in row 1: 10 unit(s), 20 yearly period(s) 1935-1954, 1 variable(s), 200 observations)*) are logged with `@info` unless `quiet = true` (see [Notes](@ref notes)).

## [Errors: `PanelImportError` and `as_dict()`](@id errors-panelimporterror)

```julia
PanelImportError(message = "An error occurred in PanelImport"; code = nothing)
as_dict(e::PanelImportError) -> Dict{String, Any}
```

`panelimport()` throws a `PanelImportError` with the message of Stata's `xtimportu` (`e.message`) and its return code (`e.code`): 198 (invalid option), 111 (column not found), 459 (no time periods found), 601 (file or worksheet not found), 603 (a workbook that cannot be read), 610 (not a table, not a Stata dataset or not a supported workbook) and 2000 (no data); every message ends with Stata's return code, e.g. *worksheet Not present not found (r(601))*, and errors of the readers (of a damaged zip or .xls file) are never shown raw. It is displayed as `PanelImportError: <message> (r(<code>))` and can be caught selectively with `try … catch e; e isa PanelImportError || rethrow(); … end`. `as_dict(e)` returns the message and the code as a `Dict` with the keys `"error"` and `"code"` (see [Example 10](@ref 10-errors)). The messages, their causes and remedies are listed in [Errors](@ref errors-of-panelimport).
