import Foundation

// The languages, one list per family: one question is "does it colour Kotlin", the other is
// what a language is.
extension LanguageCatalog {
  // MARK: - Shell, build and containers

  public static let shell = Language(
    id: "shell", grammar: "bash",
    // `command` and `tool` are real macOS script types; a `.bashrc` arrives as `public.data`.
    fileExtensions: ["sh", "bash", "zsh", "ksh", "command", "tool"],
    fileNames: [
      ".bashrc", ".bash_profile", ".bash_login", ".bash_logout", ".bash_aliases", ".zshrc",
      ".zshenv", ".zprofile", ".zlogin", ".zlogout", ".profile", ".kshrc", "profile",
    ],
    interpreters: ["sh", "bash", "zsh", "ksh", "dash", "ash"]
  )

  public static let make = Language(
    id: "make", grammar: "make",
    fileExtensions: ["mk", "gmk"],
    fileNames: ["Makefile", "GNUmakefile", "BSDmakefile"]
  )

  public static let dockerfile = Language(
    id: "dockerfile", grammar: "dockerfile",
    fileExtensions: ["dockerfile"],
    fileNames: ["Dockerfile", "Containerfile"]
  )

  // MARK: - Rust and Go

  public static let rust = Language(
    id: "rust", grammar: "rust",
    fileExtensions: ["rs"]
  )

  public static let goLanguage = Language(
    id: "go", grammar: "go",
    fileExtensions: ["go"],
    // `go.mod` is not here: macOS types it by its `mod` suffix, which belongs to Fortran
    // modules and tracker music too, and claiming that would take those files away from their
    // own previewers. The two lock files whose suffixes nothing else uses are claimed, so they
    // reach the preview at all.
    // `go.sum`, `go.work` and `go.work.sum` are not Go source: they are lock and workspace
    // files whose contents the Go grammar cannot read, so they keep the plain-text path and
    // reach it through the name catalogue in `plainText`.
    fileNames: [],
    claimedTypeIdentifiers: ["sum", "work"].compactMap {
      MeasuredContentTypes.identifier(forExtension: $0)
    }
  )

  // MARK: - Data and configuration

  public static let toml = Language(
    id: "toml", grammar: "toml",
    fileExtensions: ["toml"],
    fileNames: [
      "Cargo.toml", "Cargo.lock", "poetry.lock", "uv.lock", "Pipfile", "pyproject.toml",
      "netlify.toml", "wrangler.toml", "taplo.toml", "rustfmt.toml", "clippy.toml",
    ]
  )

  public static let yaml = Language(
    id: "yaml", grammar: "yaml",
    fileExtensions: ["yaml", "yml"],
    fileNames: [
      "pnpm-lock.yaml", "docker-compose.yml", "docker-compose.yaml", "compose.yml",
      "compose.yaml", "cloudbuild.yaml", "app.yaml", "mkdocs.yml", ".clang-format",
      ".clang-tidy", ".swiftlint.yml", ".rubocop.yml", ".pre-commit-config.yaml",
    ]
  )

  public static let json = Language(
    id: "json", grammar: "json",
    fileExtensions: ["json", "jsonl"],
    fileNames: [
      "package-lock.json", "packages.lock.json", "Package.resolved", "composer.json",
      "tsconfig.json", "bun.lock",
    ],
    // SwiftPM's lock file is typed by its `resolved` suffix, so the suffix type is what has to
    // be claimed for it to arrive; the name is what says it is JSON.
    claimedTypeIdentifiers: ["resolved"].compactMap {
      MeasuredContentTypes.identifier(forExtension: $0)
    }
  )

  public static let jsonWithComments = Language(
    id: "jsonc", grammar: "json",
    fileExtensions: ["jsonc"],
    fileNames: [".eslintrc.json", ".babelrc.json", "devcontainer.json", "settings.json"]
  )

  public static let lockfile = Language(
    id: "lockfile", grammar: nil,
    fileExtensions: ["lock"],
    fileNames: ["yarn.lock", "Gemfile.lock", "bun.lockb", "flake.lock", ".lock"]
  )

  public static let ini = Language(
    id: "ini", grammar: "ini",
    // An `.xcconfig` is `KEY = value // comment` text, so it belongs here rather than with the
    // property lists, which are XML and would parse it into error nodes.
    //
    // A `.cfg` such as `setup.cfg` is INI too, although it is typed `public.toml`: the type is
    // what reaches the extension, and the extension decides how it is read. Its dynamic
    // identifier, for a Mac where nothing declares the tag, joins `claimedTypeIdentifiers` once
    // the clean-Mac check measures it; until then the host app's import is what covers it (D-024).
    fileExtensions: ["ini", "cfg", "conf", "properties", "xcconfig"],
    fileNames: [".editorconfig", ".gitconfig", ".gitmodules"]
  )

  public static let environment = Language(
    id: "dotenv", grammar: nil,
    fileExtensions: ["env"],
    fileNames: [
      ".env", ".env.local", ".env.development", ".env.production", ".env.test",
      ".env.example", ".env.sample", ".env.template", ".envrc", "env.example",
    ],
    // A file named `.env.local` is typed by its last suffix, not by `.env`, so those suffix
    // types have to be claimed for the file to arrive at all. Only a *name* that begins with
    // `.env` is masked once it does: a `.test` or `.production` file belonging to something
    // else is previewed as ordinary text.
    //
    // `.env.template` is deliberately absent: macOS types that suffix as Apple's Pages
    // template, and claiming it would intercept documents this product has nothing to say
    // about. That one name is unreachable, and `DECISIONS.md` records why.
    claimedTypeIdentifiers: ["local", "development", "production", "test", "example", "sample"]
      .compactMap { MeasuredContentTypes.identifier(forExtension: $0) }
  )

  public static let propertyList = Language(
    id: "plist", grammar: "xml",
    fileExtensions: ["plist", "entitlements"]
  )

  public static let xml = Language(
    id: "xml", grammar: "xml",
    fileExtensions: ["xml", "xsd", "xsl", "storyboard", "xib", "stringsdict", "resx"]
  )

  public static let msbuild = Language(
    id: "msbuild", grammar: "xml",
    fileExtensions: ["csproj", "fsproj", "vbproj", "props", "targets", "slnx", "nuspec", "xaml"]
  )

  // MARK: - Python and Ruby

  public static let python = Language(
    id: "python", grammar: "python",
    fileExtensions: ["py", "pyi", "pyw"],
    fileNames: ["setup.py", "conftest.py", "manage.py", "SConstruct", "SConscript"],
    interpreters: ["python", "python3", "pypy", "pypy3"]
  )

  public static let ruby = Language(
    id: "ruby", grammar: "ruby",
    fileExtensions: ["rb", "rake", "gemspec", "ru"],
    fileNames: [
      "Gemfile", "Rakefile", "Brewfile", "Vagrantfile", "Podfile", "Fastfile", "Appfile",
      "Dangerfile", "Guardfile", "Capfile", "Thorfile", "config.ru",
    ],
    interpreters: ["ruby", "jruby"]
  )

  // MARK: - JavaScript and TypeScript

  public static let javascript = Language(
    id: "javascript", grammar: "javascript",
    fileExtensions: ["js", "mjs", "cjs", "jsx"],
    fileNames: ["dangerfile.js", "gulpfile.js", "Gruntfile.js"],
    interpreters: ["node", "nodejs", "deno", "bun"]
  )

  public static let typescript = Language(
    id: "typescript", grammar: "typescript",
    fileExtensions: ["cts"],
    interpreters: ["ts-node", "tsx"]
  )

  public static let tsx = Language(
    id: "tsx", grammar: "tsx",
    fileExtensions: ["tsx"]
  )

  // MARK: - Web

  public static let html = Language(
    id: "html", grammar: "html",
    fileExtensions: ["html", "htm", "xhtml"]
  )

  public static let razor = Language(
    id: "razor", grammar: "html",
    fileExtensions: ["razor", "cshtml"]
  )

  public static let astro = Language(
    id: "astro", grammar: "html",
    fileExtensions: ["astro"]
  )

  public static let css = Language(
    id: "css", grammar: "css",
    fileExtensions: ["css"]
  )

  public static let scss = Language(
    id: "scss", grammar: "scss",
    fileExtensions: ["scss", "sass"]
  )

  public static let svelte = Language(
    id: "svelte", grammar: "svelte",
    fileExtensions: ["svelte"]
  )

  public static let vue = Language(
    id: "vue", grammar: "vue",
    fileExtensions: ["vue"]
  )

  // MARK: - C family

  public static let cLanguage = Language(
    id: "c", grammar: "c",
    fileExtensions: ["c", "h"]
  )

  public static let cpp = Language(
    id: "cpp", grammar: "cpp",
    fileExtensions: ["cc", "cpp", "cxx", "hpp", "hh", "ipp"]
  )

  public static let objectiveC = Language(
    id: "objc", grammar: "objc",
    fileExtensions: ["m", "mm"]
  )

  public static let swift = Language(
    id: "swift", grammar: "swift",
    fileExtensions: ["swift"],
    fileNames: ["Package.swift", "Podfile.swift"]
  )

  // MARK: - JVM and .NET

  public static let java = Language(
    id: "java", grammar: "java",
    fileExtensions: ["java"]
  )

  public static let kotlin = Language(
    id: "kotlin", grammar: "kotlin",
    fileExtensions: ["kt", "kts"],
    fileNames: ["build.gradle.kts", "settings.gradle.kts"]
  )

  public static let csharp = Language(
    id: "csharp", grammar: "c-sharp",
    fileExtensions: ["cs", "csx"]
  )

  public static let fsharp = Language(
    id: "fsharp", grammar: "fsharp",
    fileExtensions: ["fs", "fsx", "fsi"]
  )

  public static let visualBasic = Language(
    id: "visual-basic", grammar: nil,
    fileExtensions: ["vb"]
  )

  // MARK: - Everything else with a grammar

  public static let php = Language(
    id: "php", grammar: "php",
    fileExtensions: ["php", "phtml"],
    interpreters: ["php"]
  )

  public static let sql = Language(
    id: "sql", grammar: "sql",
    fileExtensions: ["sql"]
  )

  public static let graphql = Language(
    id: "graphql", grammar: "graphql",
    fileExtensions: ["graphql", "gql"]
  )

  /// No colour: the grammar's published parser and its published header predate the runtime
  /// this build links, and upstream ships the two out of step, so nothing compiles them
  /// together. A `.proto` file is still previewed, as text with its structure visible.
  public static let protobuf = Language(
    id: "protobuf", grammar: "proto",
    fileExtensions: ["proto"]
  )

  public static let lua = Language(
    id: "lua", grammar: "lua",
    fileExtensions: ["lua"], interpreters: ["lua", "luajit"]
  )

  public static let dart = Language(
    id: "dart", grammar: "dart",
    fileExtensions: ["dart"], interpreters: ["dart"]
  )

  public static let elixir = Language(
    id: "elixir", grammar: "elixir",
    fileExtensions: ["ex", "exs"],
    fileNames: ["mix.exs", "mix.lock"],
    interpreters: ["elixir"]
  )

  public static let zig = Language(
    id: "zig", grammar: "zig",
    fileExtensions: ["zig", "zon"], fileNames: ["build.zig", "build.zig.zon"]
  )

  public static let nix = Language(
    id: "nix", grammar: "nix",
    fileExtensions: ["nix"], fileNames: ["flake.nix", "default.nix", "shell.nix"]
  )

  public static let powershell = Language(
    id: "powershell", grammar: "powershell",
    fileExtensions: ["ps1", "psm1", "psd1"],
    interpreters: ["pwsh", "powershell"]
  )

  public static let hcl = Language(
    id: "hcl", grammar: "hcl",
    fileExtensions: ["hcl", "tf", "tfvars"],
    fileNames: [".terraform.lock.hcl", "terragrunt.hcl"]
  )

  // MARK: - Text that is not code

  /// Plain text claims no extension type of its own: `public.plain-text` is the type macOS
  /// serves itself, and taking it over would replace the system's own text preview with
  /// nothing better. It is what a file reaches when its name is known and its type is not.
  public static let plainText = Language(
    id: "plain-text", grammar: nil,
    // No extension claims: a `.gitignore` is typed `public.data` and recognised by its name.
    fileNames: [
      ".gitignore", ".gitattributes", ".dockerignore", ".npmignore", ".prettierignore",
      ".eslintignore", ".swiftformat", ".swift-version", ".ruby-version", ".nvmrc",
      ".node-version", ".python-version", "go.sum", "go.work", "go.work.sum", "LICENSE", "LICENCE",
      "NOTICE", "AUTHORS",
      "CONTRIBUTORS", "CHANGELOG", "CODEOWNERS", "Procfile", "Justfile", "Jenkinsfile",
    ]
  )
}
