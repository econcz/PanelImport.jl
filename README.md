# PanelImport.jl — Import Time Series and Panel Data from Non-Trivial Spreadsheets and Text Files

[![CI](https://github.com/econcz/PanelImport.jl/actions/workflows/CI.yml/badge.svg?branch=main)](https://github.com/econcz/PanelImport.jl/actions/workflows/CI.yml?query=branch%3Amain)
[![Coverage](https://codecov.io/gh/econcz/PanelImport.jl/branch/main/graph/badge.svg)](https://codecov.io/gh/econcz/PanelImport.jl)
[![Docs](https://img.shields.io/badge/docs-dev-blue.svg)](https://econcz.github.io/PanelImport.jl/dev/)

**PanelImport.jl** turns spreadsheets, delimited text and Stata files into a `DataFrame` with one row per unit and period. It handles wide and long tables, multi-row headers, decimal commas and missing-value codes.

## Installation

In Julia 1.10 or later:

```julia
using Pkg
Pkg.add("PanelImport")
```

## Example

Read the bundled GDP table, which has a title row, quarterly columns and decimal commas:

```julia
using PanelImport

file = joinpath(pkgdir(PanelImport), "test", "data", "examples", "gdp.csv")
gdp = panelimport(file; dpcomma = true)
first(gdp, 3)
```

The result has six rows: three quarters each for Austria and Czechia.

## Documentation

[Manual](https://econcz.github.io/PanelImport.jl/dev/) · [Examples](https://econcz.github.io/PanelImport.jl/dev/examples/) · [User reference](https://econcz.github.io/PanelImport.jl/dev/reference/) · [API](https://econcz.github.io/PanelImport.jl/dev/api/) · [Citation and license](https://econcz.github.io/PanelImport.jl/dev/citing/)
