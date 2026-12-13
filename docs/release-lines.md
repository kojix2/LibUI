# LibUI 0.2.x and 0.3.x

| | 0.2.x | 0.3.x |
| --- | --- | --- |
| Status | Current stable release | Development previews. No stable release date. |
| Branch | [`0.2-stable`](https://github.com/kojix2/LibUI/tree/0.2-stable) | [`main`](https://github.com/kojix2/LibUI/tree/main) |
| libui-ng | Stable builds | Experimental builds |
| Initialization failure | Warns and returns `nil` | Raises `LibUI::Error` |
| Text getters such as `label_text` | Fiddle pointers. Copy the text, then call `free_text`. | Ruby strings. LibUI frees the native text. |
| File dialogs | Single selection via Fiddle pointers | Single selection as a string, multiple selection as an array, cancellation as `nil` |
| Drawing and tables | Native structs and callbacks | Ruby helpers such as `Path`, `Brush`, `AreaHandler`, and `TableModel` |
| Examples | [Stable examples](https://github.com/kojix2/LibUI/tree/0.2-stable/examples) | [examples](../examples), [examples2](../examples2) |

See the [0.2.x guide](https://github.com/kojix2/LibUI/blob/0.2-stable/README.md) for the stable API.

## Install the 0.3.x preview

```sh
gem install libui --pre
```

Platform gems include libui-ng. To use a local build, set `LIBUIDIR` to the
directory containing its shared library. Windows may need the
[Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

## 0.3.x API

- C names become snake case without `ui`, as in `uiNewWindow` → `LibUI.new_window`. Raw bindings are in `LibUI::FFI`.
- Size, position, color, and table selection getters return arrays. Date and time pickers use Ruby date and time values. Font getters return `LibUI::Font`.
- `menu_item_set_shortcut` accepts an ASCII letter, digit, or native key code. Set shortcuts before creating the first window.
- `open_files` and `open_folders` return arrays of paths or `nil` on cancellation.
- `AreaHandler#on_scroll_event` supplies coordinates, deltas, and modifiers. Return `true` to consume the event or `false` or `nil` for native scrolling. Delta units vary by platform and device.
- `area_on_drop_files` and `window_on_drop_files` pass arrays of paths.
  `area_on_drop_text` and `window_on_drop_text` pass UTF-8 strings.
  Each target has one handler. Return `false` to reject a drop. Omit the block to clear the handler.
- `image_append` takes premultiplied RGBA. `image_append_rgba` converts straight RGBA from a copy.
- `image_buffer_update` and `image_buffer_update_rect` take an RGBA byte string and a byte stride.
  Keep the string unchanged during the call. Both return `true` on success.
  `image_buffer_get_size` returns pixel dimensions as `[width, height]`.
  `DrawContext#draw_image_buffer` accepts a `source: [x, y, width, height]` crop.
  Call `free_image_buffer` before `uninit`.
- `LibUI.version` identifies the loaded libui-ng build. `LibUI::VERSION` is the gem version.

See the [drawing area](../examples/basic_area.rb), [text drawing](../examples/basic_draw_text.rb),
[table](../examples/basic_table.rb), and [table image](../examples/basic_table_image.rb) examples.

### Ownership

LibUI retains callbacks for their native owner. Use `control_destroy` to
destroy a top-level control and its children. Free standalone images and text
layouts with their `free_*` methods. Free a `TableModel` after destroying its
table. `Path.open` frees its path when the block exits.

## Development

```sh
git clone https://github.com/kojix2/LibUI.git
cd LibUI
bundle install
bundle exec rake vendor:auto
bundle exec rake test
```

Tests need a GUI display. On macOS with JRuby, set
`JRUBY_OPTS=-J-XstartOnFirstThread`. Run `bundle exec rake vendor:clean` to
remove downloaded binaries. Version tags trigger the
[RubyGems release workflow](../.github/workflows/release-rubygems.yml).

[0.2.x development](https://github.com/kojix2/LibUI/blob/0.2-stable/README.md#development) ·
[Glimmer DSL for LibUI](https://github.com/AndyObtiva/glimmer-dsl-libui) ·
[libui-ruby](https://github.com/jamescook/libui-ruby)
