# Edge cases

A fixture for the syntax a real file gets wrong. Every construct below is valid CommonMark or
GitHub Markdown, and every one of them has been seen in a repository.

## Lists

- A list item with `code`, **strong**, *emphasis*, ~~strikethrough~~ and a [link](https://example.test).
- A list item with a nested list:
  - second level
    - third level
      - fourth level
- [x] A finished task
- [ ] An unfinished task
- [ ] An unfinished task with a nested list:
  1. ordered inside unordered
  2. and again

1. Ordered at the top
2. Second
   1. Nested ordered
   2. Nested ordered
3. Third, with a paragraph after it

   A loose list item's second paragraph, indented under the marker.

## Blocks

> A quote with a list inside it.
>
> - one
> - two
>
> > A quote inside a quote, which draws two bars.

    An indented code block, which has no fence and no language.

~~~toml
# A tilde fence, and a comment in the code.
[package]
name = "spacebar"
~~~

<div class="raw">
  <p>An HTML block arrives as the source it is, never as markup.</p>
</div>

***

## Tables

| Left | Centre | Right |
|:-----|:------:|------:|
| a    | b      | 1     |
| longer cell | ⌘ | 22 |
| | empty first cell | |

A table whose rows are shorter than its header keeps its last columns open:

| a | b | c |
|---|---|---|
| 1 | 2 |

## Inline

Escapes: \*not emphasis\*, \`not code\`, \\ a backslash. Unicode: café, naïve, 日本語, 🚀.
Autolinks: <https://example.test/path>. Entity: &amp; and &copy;.
Inline HTML: <kbd>⌘</kbd> and <script>alert('no')</script> both stay characters.
An image with alt text: ![a diagram](docs/diagram.png "A diagram").

## Headings

###### Sixth level
##### Fifth level
#### Fourth level
### Third level
## Second level
# First level

Setext heading
==============

Another one
-----------
