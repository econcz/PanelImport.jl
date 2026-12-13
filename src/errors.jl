"""
    PanelImportError(message = "An error occurred in PanelImport"; code = nothing)

The exception thrown by [`panelimport`](@ref) for invalid options and files
that hold no panel. It has the fields `message` (a `String`, the message of
Stata's `xtimportu` 2.0.4 followed by its return code, as in
*worksheet Data not found (r(601))*) and `code` (Stata's return code, an
`Int`, or `nothing`), and [`as_dict`](@ref) returns them as a `Dict`. The
suffix ` (r(<code>))` is added by the constructor when a `code` is given
(and not already present). It is displayed as `PanelImportError: <message>`
and can be caught selectively with
`try … catch e; e isa PanelImportError || rethrow(); … end`. Errors of the
readers (a damaged zip or .xls file) are caught and thrown as a
`PanelImportError` (603), never shown raw.

# Return codes

- 111: a column named in `panel`, `keep`, `series`, `labels` or `timevar` is
  not found (*panelvar(): column … not found*).
- 198: an invalid option or combination of options (e.g. *aggregate() must
  be mean, sum, first, last, min or max*, *series() requires a wide table*,
  *tfrequency() must be Y, H, Q, M, W or D*, *invalid cellrange(): …*, *more
  than 4 columns for 2020; use preformat() to drop totals*).
- 459: no time periods (*no time periods found in the header or in a
  column*, *no time periods found in the time column*, *no quarterly
  periods in the header*, *weekly periods cannot be converted to yearly
  periods*, *no value columns next to the time column*).
- 601: the file or the worksheet is not found.
- 603: a workbook (.xlsx, .xlsm or .xls) that cannot be read, e.g. a damaged
  zip file.
- 610: not a table (*… is an HTML or XML file, not a table*), not a Stata
  dataset, or an Excel 5.0/95 workbook.
- 2000: no data (*no data found*, *no data rows below the header*, *no rows
  match regex()*).

# Examples
```julia
e = try
    panelimport("gdp.csv"; aggregate = "median")
catch err
    err
end
e.code                     # 198
as_dict(e)["error"]        # "aggregate() must be mean, sum, first, last, min or max (r(198))"
```
"""
struct PanelImportError <: Exception
    message::String
    code::Union{Nothing, Int, String}
    function PanelImportError(message::AbstractString, code)
        m = String(message)
        if code !== nothing
            s = " (r($code))"
            endswith(m, s) || (m *= s)
        end
        new(m, code)
    end
end
PanelImportError(message::AbstractString = "An error occurred in PanelImport";
                 code = nothing) = PanelImportError(message, code)

Base.showerror(io::IO, e::PanelImportError) = print(io, "PanelImportError: ", e.message)

"""
    as_dict(e::PanelImportError)

Return the error as a `Dict{String, Any}` with the keys `"error"` (the
message) and `"code"` (Stata's return code or `nothing`).

# Examples
```julia
as_dict(PanelImportError("no data found"; code = 2000))
# Dict{String, Any}("code" => 2000, "error" => "no data found (r(2000))")
```
"""
as_dict(e::PanelImportError) = Dict{String, Any}("error" => e.message,
                                                  "code"  => e.code)
