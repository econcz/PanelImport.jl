using Documenter
using PanelImport

makedocs(;
    sitename = "PanelImport.jl",
    authors = "Ilya Bolotov",
    modules = [PanelImport],
    repo = Remotes.GitHub("econcz", "PanelImport.jl"),
    format = Documenter.HTML(;
        prettyurls = get(ENV, "CI", "false") == "true",
        canonical = "https://econcz.github.io/PanelImport.jl",
        edit_link = "main",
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

deploydocs(;
    repo = "github.com/econcz/PanelImport.jl",
    devbranch = "main",
)
