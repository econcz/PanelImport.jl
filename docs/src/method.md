# [How PanelImport Works](@id how-panelimport-works)

## [In Plain Terms](@id in-plain-terms)

Statistical offices and international organizations publish tables for people, not for programs: a title above the table, the years across the top, the countries down the side, a footnote below, `n/a` or `..` for missing values, perhaps a second header row with the quarters of every year, or the series of several indicators stacked in one sheet. PanelImport.jl reads such a file as a grid of strings, as a person would look at it, finds the row with the time periods (or the column of dates of a long table), the identifiers to its left, the rows of data below it and the numbers in them, and returns a tidy panel in long format, ready for `groupby`, a regression or a join with other panels.

The steps below are those of the Mata code of `xtimportu` 2.0.2, ported function by function; the names of its Mata functions (`_xu_main()`, `_xu_per()`, ...) are given in the comments of the source.

## [Reading](@id reading)

The file is read as a grid of strings, as Stata's `import excel ..., allstring` or `import delimited ..., varnames(nonames) stringcols(_all) bindquote(strict)` gives it:

- **Delimited text.** The encoding (UTF-8, UTF-16 with or without a byte-order mark, Latin-1) and the delimiter (tab, semicolon, pipe or comma: the one whose most common count per line is shared by the most lines) are detected unless `encoding` or `delimiter` is given. Quoted cells may contain delimiters and line breaks; a line break within a quoted cell is kept as in the file (CR LF, LF and lone CR stay distinct, whatever the line ends of the records); empty lines are skipped.
- **Excel.** A workbook (.xlsx, .xlsm, or .xls of Excel 97–2003) is read from the first column and row of its used range (or `cellrange`); numbers are written with 16 significant digits, dates in Excel's built-in short format as `3/31/2020` and other dates as Stata's `31mar2020`. A file with an Excel extension that is not a workbook, such as the tab-delimited UTF-16 exports of the IMF World Economic Outlook, is read as delimited text (with a note); an HTML or XML file (an error page saved under the name of a data file) is rejected. Without `sheet`, a workbook whose first sheet has no periods (e.g. a README or contents sheet) is read from the next sheet that has them (with a note).
- **Stata datasets.** The variable names form the header row; numbers with a `%t` format are written in it (`2020`, `2020q1`, `01jan2020`), other numbers in full, and value labels are not applied.

Empty rows and columns are dropped. The reported header row counts from the start of the selected Excel range. In delimited text, empty lines do not count. `preformat` receives this grid, as a `DataFrame` of strings, before it is parsed.

## [Periods](@id periods)

A cell is a period if it reads as one of:

- a year: `2020`, `2020e`, `2020*`, `2020 (p)`, a fiscal year `2019/20` (the first year);
- a half year: `2020H1`, `2020S2`, `H1 2020`, `1H 2020`;
- a quarter: `2020Q1`, `2020-Q1`, `Q1 2020`, `1Q2020`, `2020K1`, `2020T1`, `I 2020`, `2020 IV`;
- a month: `2020M01`, `2020-01`, `01/2020`, `Jan 2020`, `January 2020`, `Jan-20`, `2020 March`;
- a week: `2020W05`, `W5 2020`;
- a day: `2020-01-31`, `31/01/2020`, `1/31/2020`, `31.01.2020`, `31jan2020`, `January 31, 2020`.

The order of day and month is taken from the cells that show it (a value above 12); otherwise, day-month-year for dots and, for slashes or dashes, the order that makes every date the first of a month, then month-day-year. Days that are all first (or all last) days of months become months, quarters, half years or years. With `tformat`, the cells are read with a mask instead (e.g. `"YQ"` reads `2020 3` as 2020q3, `"DMY"` reads `31.12.2020`); with `tfrequency`, days can be converted to years, half years, quarters or months.

## [Layout](@id layout)

Among the first 100 rows, the header is the row with the most distinct periods, or a row of years with a row of sub-periods below it (`Q1`, `H1`, `M01`, `Jan`, `I`–`IV`), where a year extends over the empty (merged) cells to its right. Among the first 500 rows, the time column is the column whose cells are mostly periods with the most distinct ones. The table is wide if the header has at least two periods and at least as many as the time column; otherwise it is long. `timevar` makes it long.

## [Wide Tables](@id wide-tables)

The columns of the chosen frequency (`tfrequency`, by default the most frequent one) are kept; columns of other frequencies, such as annual totals next to quarters, are left out (with a note). With `tfrequency = "Q"` (or `"H"`, `"M"`) and a header of repeated or merged years, the sub-periods are given by the position within each year. The data rows are the rows below the header with at least one number (or missing code) under the periods; titles, notes, footers and repeated headers are left out. The other columns are identifiers; their names come from the header (or the rows above it). A first column whose header joins several identifiers and the time dimension, as in the Eurostat TSV files (`freq,unit,geo\TIME_PERIOD`), is split at the commas.

With `series`, the values of a column (e.g. the subject codes of the WEO) name the series: each series becomes a value variable, and `labels` gives their variable labels.

## [Long Tables](@id long-tables)

A time column in which no cell holds a period of any frequency (e.g. text, or compact dates such as `20240228` without `tformat = "YMD"`) throws *no time periods found in the time column* (459). The header is the row just above the first row with a period of any frequency or, with `timevar`, the last row above that first period whose cleaned name is the name given in `timevar`; it is found before the rows are selected by frequency, so that a first row of another frequency (e.g. a year above months with `tfrequency = "M"`) does not take the place of the header. The rows with a period of the chosen frequency are then the data (rows of other frequencies are left out, with a note). Columns that are mostly numbers become value variables; the other columns are identifiers, all of which are kept. With `tfrequency = "Y"`, `"H"`, `"Q"` or `"M"` and no row of that frequency, half years, quarters and months become periods of that frequency, and `aggregate` combines them. For each unit and period, a reported year, half year, quarter or month takes precedence over daily observations. Where no such row exists, days can be converted to the requested frequency before aggregation. Weeks cannot be converted to these periods, nor days to weeks (459). A named time column can occur at any depth. For a name, `timevar` considers rows with at least two nonempty cells and stops before the first such row containing a recognized period. The last matching header wins, with ties in a row resolved from the left. A name found only in the data gives error 111. Columns of whole numbers that are constant within each unit next to columns that vary, such as the decimals and the unit multiplier of SDMX files, are kept as identifiers.

## [Units](@id units)

Without `panel`, the units are given by the shortest set of identifier columns that vary, from the left, that identifies the rows (with `series`, together with the series; in a long table, together with the period); constant identifiers, such as the frequency or the unit of an SDMX or Eurostat file, are kept as variables. A repeated row is left out and the first one is kept (with a note); in a long table, `aggregate` combines the repeated rows instead. A wide table gives every unit all periods, with `missing` where there are none; `noempty` drops the rows without any value.

`regex` keeps the rows whose identifiers match a regular expression, and `encode` relabels the matches of its alternatives (`regex = "CZE|SVK"`, `encode = "Czechia|Slovakia"`).

## [Values](@id values)

The default codes of missing values are an empty cell, `.`, `n/a`, `na`, `n.a.`, `nan`, `null`, `none`, `-`, `--`, `---`, en and em dashes, `..`, `...`, `x`, `:`, `ND` and the Excel errors (`#N/A`, `#VALUE!`, ...), plus those of `missing` (compared without regard to case). Blanks (also non-breaking), apostrophes and commas between groups of three digits are removed (`1,234.5`, `1 234.5`), and so are the characters of `ignore`. Commas are decimal separators (`1,5`, `1.234,5`) under `dpcomma` or, with a note, when no number in the table has a decimal point and either some number can only be read so (`1,5`, `0,123`) or the file is delimited by semicolons or pipes, where `15,278` is 15.278. A Unicode minus is a minus, `(12)` is −12, a trailing `%` is dropped, and a flag after the value (`12.3 p`, as in Eurostat tables) or a trailing `*` is ignored. Any other text is a missing value; the number of such cells is reported (`nonnumeric`). `percent` divides the values by 100, `float` stores them as `Float32`, and `tostring` keeps them as the strings of the file.

## [Result](@id result)

Identifiers whose values are all numbers without leading zeros are numeric (`Float64`, as Stata makes them numeric), other identifiers are strings; a single identifier is named `unit`. The time variable is `year` (`Int`) or the `Date` of the first day of the half year, quarter, month or week (`halfyear`, `quarter`, `month`, `week`), or the `Date` itself (`date`); with `tstring`, it is a string (`"2020-Q1"`). The header texts are the variable labels (column metadata `"label"`), and the results that Stata stores in `r()` are the table metadata `"panelimport"` (see [Result](@ref result-ref) in the User Reference). The rows are sorted by the units and time, as Stata sorts them.
