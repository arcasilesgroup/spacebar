# Grammar provenance

Written by `swift run vendor-grammars`. Every grammar below is compiled into the Quick
Look extension from the commit named here; its highlight query is under
`Grammars/queries/vendored/` and its licence under `Grammars/licenses/<name>/`.

| Grammar | Highlights | Version | Commit | Licence | Inherits |
| --- | --- | --- | --- | --- | --- |
| `rust` | Rust | v0.24.2 | [77a3747266f4](https://github.com/tree-sitter/tree-sitter-rust/tree/77a3747266f4d621d0757825e6b11edcbf991ca5) | MIT | — |
| `toml` | TOML | v0.7.0 | [64b56832c2cf](https://github.com/tree-sitter-grammars/tree-sitter-toml/tree/64b56832c2cffe41758f28e05c756a3a98d16f41) | MIT | — |
| `c-sharp` | C# | v0.24.0 | [df5e308465ca](https://github.com/tree-sitter/tree-sitter-c-sharp/tree/df5e308465cad14b13663409b82466b45ba28220) | MIT | — |
| `fsharp` | F# | 0.3.13 | [12ed86cfef3e](https://github.com/ionide/tree-sitter-fsharp/tree/12ed86cfef3ed8c7106a6e599dafe5de911d01b3) | MIT | — |
| `xml` | XML | v0.7.0 | [4b64dd3a03ec](https://github.com/tree-sitter-grammars/tree-sitter-xml/tree/4b64dd3a03ec002258d6268d712fd93716d6ab57) | MIT | — |
| `html` | HTML | v0.23.2 | [5a5ca8551a17](https://github.com/tree-sitter/tree-sitter-html/tree/5a5ca8551a179998360b4a4ca2c0f366a35acc03) | MIT | — |
| `javascript` | JavaScript and JSX | v0.25.0 | [f76aea6aa473](https://github.com/tree-sitter/tree-sitter-javascript/tree/f76aea6aa47322ea5c208c9c2e67f4a350d554f3) | MIT | — |
| `typescript` | TypeScript | v0.23.2 | [f975a621f4e7](https://github.com/tree-sitter/tree-sitter-typescript/tree/f975a621f4e7f532fe322e13c4f79495e0a7b2e7) | Apache-2.0 | javascript |
| `tsx` | TSX | v0.23.2 | [f975a621f4e7](https://github.com/tree-sitter/tree-sitter-typescript/tree/f975a621f4e7f532fe322e13c4f79495e0a7b2e7) | Apache-2.0 | javascript, typescript |
| `go` | Go | v0.25.0 | [6048bfc6e523](https://github.com/tree-sitter/tree-sitter-go/tree/6048bfc6e5238eaf062c2221bd934489c39fbb61) | MIT | — |
| `svelte` | Svelte | HEAD | [ae5199db4775](https://github.com/tree-sitter-grammars/tree-sitter-svelte/tree/ae5199db47757f785e43a14b332118a5474de1a2) | MIT | html |
| `vue` | Vue | HEAD | [ce8011a414fd](https://github.com/tree-sitter-grammars/tree-sitter-vue/tree/ce8011a414fdf8091f4e4071752efc376f4afb08) | MIT | html |
| `css` | CSS | v0.25.0 | [147df05b0881](https://github.com/tree-sitter/tree-sitter-css/tree/147df05b08816a52b0ccf90b390506297f554b7d) | MIT | — |
| `scss` | SCSS | HEAD | [5da5ba71a558](https://github.com/tree-sitter-grammars/tree-sitter-scss/tree/5da5ba71a558b007b352c505bfcd9095ae337022) | MIT | css |
| `hcl` | HCL and Terraform | v1.2.0 | [fad991865fee](https://github.com/tree-sitter-grammars/tree-sitter-hcl/tree/fad991865fee927dd1de5e172fb3f08ac674d914) | Apache-2.0 | — |
| `dockerfile` | Dockerfile | v0.2.0 | [868e44ce378d](https://github.com/camdencheek/tree-sitter-dockerfile/tree/868e44ce378deb68aac902a9db68ff82d2299dd0) | MIT | — |
| `make` | Make | HEAD | [f3a05ef9b2c8](https://github.com/make-language-server/tree-sitter-make/tree/f3a05ef9b2c89774bd89a50c2430ad2fca997012) | MIT | — |
| `bash` | Shell | v0.25.1 | [a06c2e4415e9](https://github.com/tree-sitter/tree-sitter-bash/tree/a06c2e4415e9bc0346c6b86d401879ffb44058f7) | MIT | — |
| `yaml` | YAML | v0.7.2 | [7708026449be](https://github.com/tree-sitter-grammars/tree-sitter-yaml/tree/7708026449bed86239b1cd5bce6e3c34dbca6415) | MIT | — |
| `json` | JSON | v0.24.8 | [ee35a6ebefce](https://github.com/tree-sitter/tree-sitter-json/tree/ee35a6ebefcef0c5c416c0d1ccec7370cfca5a24) | MIT | — |
| `python` | Python | v0.25.0 | [d326e4cad262](https://github.com/tree-sitter/tree-sitter-python/tree/d326e4cad262cf681656e130960e49dfc04c03ea) | MIT | — |
| `ruby` | Ruby | v0.23.1 | [71bd32fb7607](https://github.com/tree-sitter/tree-sitter-ruby/tree/71bd32fb7607035768799732addba884a37a6210) | MIT | — |
| `java` | Java | v0.23.5 | [94703d5a6bed](https://github.com/tree-sitter/tree-sitter-java/tree/94703d5a6bed02b98e438d7cad1136c01a60ba2c) | MIT | — |
| `kotlin` | Kotlin | 0.3.8 | [9e7e62415a05](https://github.com/fwcd/tree-sitter-kotlin/tree/9e7e62415a0546efb4549e730af1d9bf5460a37b) | MIT | — |
| `swift` | Swift | 0.7.3 | [asset c595b41459b0](https://github.com/alex-pinkus/tree-sitter-swift/releases/tag/0.7.3) | MIT | — |
| `c` | C | v0.24.2 | [c9ff62c7ef29](https://github.com/tree-sitter/tree-sitter-c/tree/c9ff62c7ef293ccd6129318f638327dfd6ade7df) | MIT | — |
| `cpp` | C++ | v0.23.4 | [f41e1a044c8a](https://github.com/tree-sitter/tree-sitter-cpp/tree/f41e1a044c8a84ea9fa8577fdd2eab92ec96de02) | MIT | c |
| `objc` | Objective-C | v3.0.2 | [18802acf31d0](https://github.com/tree-sitter-grammars/tree-sitter-objc/tree/18802acf31d0b5c1c1d50bdbc9eb0e1636cab9ed) | MIT | c |
| `php` | PHP | v0.25.2 | [c1e13490bd65](https://github.com/tree-sitter/tree-sitter-php/tree/c1e13490bd656b8869cd47e6f74997ed46750a08) | MIT | — |
| `sql` | SQL | v0.3.13 | [asset 4c1c0317d44e](https://github.com/DerekStride/tree-sitter-sql/releases/tag/v0.3.13) | MIT | — |
| `graphql` | GraphQL | v0.3.0 | [b1d368c33980](https://github.com/joowani/tree-sitter-graphql/tree/b1d368c339806d971818a4ca2099763a6c561f56) | MIT | — |
| `lua` | Lua | v0.5.0 | [10fe0054734e](https://github.com/tree-sitter-grammars/tree-sitter-lua/tree/10fe0054734eec83049514ea2e718b2a56acd0c9) | MIT | — |
| `dart` | Dart | HEAD | [0038280b774b](https://github.com/UserNobody14/tree-sitter-dart/tree/0038280b774b65c1b89ba7fec50624d8baed9fe1) | MIT | — |
| `elixir` | Elixir | v0.3.5 | [e2d9e6e0e76b](https://github.com/elixir-lang/tree-sitter-elixir/tree/e2d9e6e0e76b0c436fa48a0b8c32a031d0cbdf49) | Apache-2.0 | — |
| `zig` | Zig | v1.1.2 | [b670c8df85a1](https://github.com/tree-sitter-grammars/tree-sitter-zig/tree/b670c8df85a1568f498aa5c8cae42f51a90473c0) | MIT | — |
| `nix` | Nix | v0.3.0 | [ea1d87f7996b](https://github.com/nix-community/tree-sitter-nix/tree/ea1d87f7996be1329ef6555dcacfa63a69bd55c6) | MIT | — |
| `powershell` | PowerShell | v0.26.6 | [65ea6919e816](https://github.com/airbus-cert/tree-sitter-powershell/tree/65ea6919e816a7ac142acec7ee72757f89db8439) | MIT | — |
| `ini` | INI | HEAD | [e4018b517613](https://github.com/justinmk/tree-sitter-ini/tree/e4018b5176132b4f3c5d6e61cea383f42288d0f5) | MIT | — |
| `proto` | Protocol Buffers | HEAD | [42d82fa18f8a](https://github.com/mitchellh/tree-sitter-proto/tree/42d82fa18f8afe59b5fc0b16c207ee4f84cb185f) | MIT | — |
