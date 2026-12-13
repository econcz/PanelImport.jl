"""
    PanelImport

Import time series and panel data from non-trivial spreadsheets and text
files (Excel, delimited text, IMF World Economic Outlook exports, Stata
datasets) as a panel of units, a time variable and one or more value
variables. The file is read as a grid of strings; the header with the time
periods (or the time column of a long table), the identifiers, the data
rows and the values are found in it, and the panel is built. Wide tables
need no reshaping.

The result is a `DataFrame` with one row per unit and period, sorted by the
units and time; the variable labels are its column metadata `"label"` and
the results that Stata stores in `r()` its table metadata `"panelimport"`.
Errors throw a [`PanelImportError`](@ref) with Stata's message and return
code.

The Julia port of Stata's xtimportu 2.0.3; see [`panelimport`](@ref),
[`PanelImportError`](@ref) and [`as_dict`](@ref). The same function exists
for Stata ([xtimportu](https://github.com/econcz/stata-xtimportu)), R
([rpanelimport](https://github.com/econcz/rpanelimport)), Python
([pypanelimport](https://github.com/econcz/pypanelimport)) and
MATLAB/GNU Octave ([mpanelimport](https://github.com/econcz/mpanelimport)),
all version 2.0.3.
"""
module PanelImport

using DataFrames
using Dates
using Printf
import XLSX
import ReadStatTables

export PanelImportError, panelimport, as_dict

include("errors.jl")
include("text.jl")
include("excel.jl")
include("dta.jl")
include("periods.jl")
include("values.jl")
include("core.jl")
include("api.jl")

end # module PanelImport
