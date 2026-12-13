using Documenter
using PanelImport

checkout = ispath(joinpath(@__DIR__, "..", ".git"))
github = Remotes.GitHub("econcz", "PanelImport.jl")
makedocs(;
    sitename = "PanelImport.jl",
    authors = "Ilya Bolotov",
    modules = [PanelImport],
    repo = github,
    remotes = checkout ? Dict() : nothing,
    format = Documenter.HTML(;
        prettyurls = get(ENV, "CI", "false") == "true",
        canonical = "https://econcz.github.io/PanelImport.jl",
        edit_link = checkout ? "main" : nothing,
        repolink = "https://github.com/econcz/PanelImport.jl",
        size_threshold = 400 * 2^10,
    ),
    pages = [
        "Home" => "index.md",
        "How PanelImport Works" => "method.md",
        "Examples" => "examples.md",
        "User Reference" => "reference.md",
        "Troubleshooting and Limitations" => "troubleshooting.md",
        "Differences and Changes" => "versions.md",
        "Citing and License" => "citing.md",
        "API" => "api.md",
    ],
    checkdocs = :exports,
)

checkout && deploydocs(;
    repo = "github.com/econcz/PanelImport.jl",
    devbranch = "main",
)
