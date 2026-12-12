"""
    PanelImportError(message = "An error occurred in PanelImport"; code = nothing)

The exception thrown by [`panelimport`](@ref) for invalid options and files
that hold no panel. It has the fields `message` (a `String`, the message of
Stata's `xtimportu` 2.0.0) and `code` (Stata's return code, an `Int`, or
`nothing`), and [`as_dict`](@ref) returns them as a `Dict`. It is displayed
as `PanelImportError: <message> [Code: <code>]` and can be caught
selectively with `try … catch e; e isa PanelImportError || rethrow(); … end`.

# Return codes

- 111: a column named in `panel`, `keep`, `series`, `labels` or `timevar` is
  not found (*panelvar(): column … not found*).
- 198: an invalid option or combination of options (e.g. *aggregate() must
  be mean, sum, first, last, min or max*, *series() requires a wide table*,
  *tfrequency() must be Y, H, Q, M, W or D*, *invalid cellrange(): …*, *more
  than 4 columns for 2020; use preformat() to drop totals*).
- 459: no time periods (*no time periods found in the header or in a
  column*, *no quarterly periods in the header*, *no value columns next to
  the time column*).
- 601: the file or the worksheet is not found.
- 610: not a table (*… is an HTML or XML file, not a table*) or not a
  readable Excel 97–2003 workbook.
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
as_dict(e)["error"]        # "aggregate() must be mean, sum, first, last, min or max"
```
"""
struct PanelImportError <: Exception
    message::String
    code::Union{Nothing, Int, String}
end
PanelImportError(message::AbstractString = "An error occurred in PanelImport";
                 code = nothing) = PanelImportError(String(message), code)

function Base.showerror(io::IO, e::PanelImportError)
    print(io, "PanelImportError: ", e.message)
    e.code === nothing || print(io, " [Code: ", e.code, "]")
end

"""
    as_dict(e::PanelImportError)

Return the error as a `Dict{String, Any}` with the keys `"error"` (the
message) and `"code"` (Stata's return code or `nothing`).

# Examples
```julia
as_dict(PanelImportError("no data found"; code = 2000))
# Dict{String, Any}("code" => 2000, "error" => "no data found")
```
"""
as_dict(e::PanelImportError) = Dict{String, Any}("error" => e.message,
                                                  "code"  => e.code)
