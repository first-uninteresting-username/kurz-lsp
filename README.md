# Kurz language server

Everything for writing [Kurz](https://kurz-lang.github.io/kurz/) in any editor that knows the Language Server Protocol (LSP), such as Helix, Zed, Emacs, Kate or Sublime Text. It is one small program, written in Kurz.

For VS Code and Neovim there are already [vscode-kurz](https://github.com/kurz-lang/vscode-kurz) and [kurz.nvim](https://github.com/kurz-lang/kurz.nvim), which need no server. This is not an official part of Kurz.

## What you get

- **Mistakes** at their line when you open or save a file. The program is compiled for that, but not run.
- **Suggestions** while you type: the names in your program and in the files it uses, every built-in function, and after a dot what fits there, such as the methods of a list or the fields of your model, also in `items.sum(.price)`
- **Explanations** of a word, with the comment above a function or model of your own
- **Inputs** of a function while you call it
- **Go to definition**, also into other files and packages, and an **outline** of the models and functions
- **Format**, which uses `kurz format`

It does not rename or find all uses of a name yet.

## Install

You need [Kurz](https://github.com/kurz-lang/kurz#start). In this folder:

```
kurz build kurz-lsp.kurz
```

The first time, Kurz downloads Clang for this (about 100 MB), because of the C file that reads the messages. Put the program `kurz-lsp` (`kurz-lsp.exe` on Windows) in a folder that is in your `PATH`.

The server uses the `kurz` that is in your `PATH`. For another one, give its place: `kurz-lsp /home/ana/kurz/kurz`.

### With Nix

The flake has three packages:

| Package | What it is |
|---|---|
| `kurz-lsp` | The server. It uses the `kurz` in your `PATH`, or else one that comes with it |
| `kurz` | [Kurz](https://github.com/kurz-lang/kurz) itself, with everything that it needs to run and build programs |
| `kurz-format` | `kurz format` as a command of its own, for tools that want one |

```
nix run github:first-uninteresting-username/kurz-lsp#kurz -- run game.kurz
nix profile install github:first-uninteresting-username/kurz-lsp#kurz github:first-uninteresting-username/kurz-lsp#kurz-lsp
```

`kurz` keeps its machine code in `~/.cache/kurz`. On NixOS, `kurz run` works as it is, but a program made by `kurz build` needs [nix-ld](https://github.com/nix-community/nix-ld) or `patchelf` to start, like any program that was not made for NixOS. Such a program also looks for SQLite, PostgreSQL and OpenSSL on the computer, if it uses tables or HTTPS.

It works on Linux (64-bit Intel, AMD and Arm) and on Macs with Apple chips.

## Editors

**Helix**, in `languages.toml`:

```toml
[language-server.kurz-lsp]
command = "kurz-lsp"

[[language]]
name = "kurz"
scope = "source.kurz"
file-types = ["kurz"]
comment-token = "#"
indent = { tab-width = 4, unit = "    " }
language-servers = ["kurz-lsp"]
```

**Neovim** 0.11 or newer, without kurz.nvim:

```lua
vim.filetype.add({ extension = { kurz = "kurz" } })
vim.lsp.config("kurz", { cmd = { "kurz-lsp" }, filetypes = { "kurz" } })
vim.lsp.enable("kurz")
```

**Emacs** 29 or newer, with Eglot:

```elisp
(define-derived-mode kurz-mode prog-mode "Kurz" (setq-local comment-start "# "))
(add-to-list 'auto-mode-alist '("\\.kurz\\'" . kurz-mode))
(with-eval-after-load 'eglot (add-to-list 'eglot-server-programs '(kurz-mode "kurz-lsp")))
```

## Settings

An editor can send these as `initializationOptions`:

- `path`: the Kurz compiler to use
- `check`: show mistakes (on by default)

## Work on the server

| File | Contents |
|---|---|
| `kurz-lsp.kurz` | The messages: what the editor asks, and the answers |
| `suggest.kurz` | What is known about a program without running it, with its tests |
| `words.kurz` | The words of the language, made by `kurz run make_words.kurz` from the list of vscode-kurz |
| `pipe.c` | Reads and writes messages, which have a length and no line end |
| `tests/run.kurz` | Talks to the server the way an editor does |

```
kurz test suggest.kurz
kurz build kurz-lsp.kurz
kurz run tests/run.kurz ./kurz-lsp <the Kurz compiler>
```

GitHub runs these tests on Windows, Linux and Mac after every push.

## Licence

[MIT](LICENSE), like Kurz
