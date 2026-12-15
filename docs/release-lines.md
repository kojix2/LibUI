# LibUI 0.2.x and 0.3.x

| | 0.2.x | 0.3.x |
| --- | --- | --- |
| Status | Current stable release | Development previews. No stable release date. |
| Branch | [`0.2-stable`](https://github.com/kojix2/LibUI/tree/0.2-stable) | [`main`](https://github.com/kojix2/LibUI/tree/main) |
| libui-ng build | Stable | Experimental |
| Examples | [Stable examples](https://github.com/kojix2/LibUI/tree/0.2-stable/examples) | [examples](../examples), [examples2](../examples2) |

Both provide standard controls and use builds from `kojix2/libui-ng`. [0.2.x API guide](https://github.com/kojix2/LibUI/blob/0.2-stable/README.md)

## Install

```sh
gem install libui -v '~> 0.2.0'  # Stable 0.2.x
gem install libui --pre         # 0.3.x preview
```

Platform gems include libui-ng. For a local build, point `LIBUIDIR` to the
directory with the matching shared library. `LibUI.version` identifies the
loaded libui-ng build, and `LibUI::VERSION` is the gem version. Windows may
need the [Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

## New in 0.3.x

These additions are available in `0.3.0.pre5`. [libui-ng header](https://github.com/kojix2/libui-ng/blob/fad131e8/ui.h)

### Toolbar

Use `new_toolbar` and add buttons, toggle buttons, and separators before
first attaching it with `window_set_toolbar`. Buttons support images, labels,
tooltips, and click callbacks. Read or set toggle state with
`toolbar_item_checked` and `toolbar_item_set_checked`.

`toolbar_set_display_mode` shows icons only, text only, or both side by side or
stacked. macOS stacks icons and text in both combined modes. Detach with
`window_set_toolbar(window, nil)`, then call `free_toolbar` to free the toolbar
and its items. [Toolbar example](../examples/toolbar.rb)

### Controls and input

- **Focus and tooltips.** Request focus with `control_set_focus` and check it with `control_focused?`. Use `control_set_tooltip` to set a tooltip or clear it with `nil`.
- **Font size.** `label_set_font_size` and `multiline_entry_set_font_size` take points. Both controls have getters and can reset to the system size. [Font sizes example](../examples/font_sizes.rb)
- **Menu shortcuts.** Before creating the first window, call `menu_item_set_shortcut` with an ASCII letter, digit, or native key code. Use `ModifierPrimary` for the platform's primary modifier.
- **Drag and drop.** `area_on_drop_files` and `window_on_drop_files` receive path arrays. `area_on_drop_text` and `window_on_drop_text` receive UTF-8 strings. Each target has one handler. Return `false` to reject the drop or register without a block to clear the handler.
- **Scroll events.** `AreaHandler#on_scroll_event` provides coordinates, deltas, and modifiers. Delta units vary by platform and device. Return `true` to consume the event or `false` or `nil` for native scrolling.

### Images and drawing

- **Image views.** `new_image_view` creates an image control with center and fit modes. `image_view_set_image` copies the image, so you can free the original. [Image view example](../examples/basic_image_view.rb)
- **Drawing images.** Draw a `uiImage` with `DrawContext#draw_image` or `LibUI.draw_image`. `image_get_size` returns logical dimensions as `[width, height]`. `image_append` takes premultiplied RGBA. `image_append_rgba` converts a copy of straight RGBA. [Area image example](../examples/area_draw_image.rb) · [Table image example](../examples/basic_table_image.rb)
- **Image buffers.** For changing pixels, use `new_image_buffer` with `ImageBufferRGBA8Straight` or `ImageBufferRGBA8Premultiplied`. `image_buffer_update` and `image_buffer_update_rect` take an RGBA string and byte stride and return `true` on success. Keep the string unchanged during the call. `image_buffer_get_size` returns `[width, height]` in pixels. `DrawContext#draw_image_buffer` supports smooth or nearest-neighbor interpolation and a `source: [x, y, width, height]` crop. Call `free_image_buffer` before `uninit`. [Image buffer example](../examples/turing_pattern.rb)
- **Rounded rectangles.** Use `Path#add_rounded_rectangle` or `draw_path_add_rounded_rectangle`.

## Migrating from 0.2.x

| API | 0.2.x | 0.3.x |
| --- | --- | --- |
| `init` on failure | Warns and returns `nil` | Raises `LibUI::Error` |
| Text getters such as `label_text`, `entry_text`, and `window_title` | Copy the `Fiddle::Pointer` result and call `free_text` for owned text | Ruby strings. LibUI copies the text and frees owned pointers. |
| File dialogs | `open_file`, `open_folder`, and `save_file` return one path pointer or null on cancellation. Free returned paths with `free_text`. | Those methods return a string. The new `open_files` and `open_folders` return path arrays. All return `nil` on cancellation. |
| `window_content_size`, color getters, text layout extents, and matrix transforms | Output pointers | Ruby arrays. In both versions, `window_position` returns `[x, y]`. |
| `date_time_picker_time` and `date_time_picker_set_time` | `FFI::TM` | The getter returns a local `Time`. The setter accepts `Time`, `DateTime`, or `Date`. [Date and time picker example](../examples/date_time_picker.rb) |
| `load_control_font` and `font_button_font` | `FFI::FontDescriptor` output argument | Omit the descriptor to get a `LibUI::Font`, or pass a descriptor to use the native signature. [Font button example](../examples/font_button.rb) |
| `table_get_selection` and `table_set_selection` | `FFI::TableSelection`. Free the getter result with `free_table_selection`. | Array of row indices. Pass `[]` to clear selection if the selection mode allows it. |
| OpenType features | `open_type_features_get` takes an output pointer. Iteration uses a native callback. | `open_type_features_get` returns an integer or `nil`. `open_type_features_for_each` yields a tag string and value. `attribute_features` returns a hash when features are present. |
| Attributed string iteration | Callback gets an attribute pointer and byte offsets | `attributed_string_for_each_attribute` yields a `:type` and `:value` hash with start and end byte offsets. It also supports an enumerator. |

### Ruby helpers and ownership

- **Drawing.** `AreaHandler` delivers Ruby draw, mouse, key, and scroll events. Use `DrawContext` within the draw callback. `Path`, `Brush`, `StrokeParams`, and `Matrix` wrap native drawing values. `Path.open` frees the path when the block exits. `draw_new_text_layout` accepts an attributed string and `font:`, `width:`, and `align:` keywords. [Drawing area example](../examples/basic_area.rb) · [Text drawing example](../examples/basic_draw_text.rb)
- **Tables.** `TableModel` and `TableModelHandler` accept arrays of rows or callbacks for row count and cell values. Use `new_table(model: model)` and `color_model_column:` on text columns to use model-provided text colors. Destroy the table before freeing its model. [Table example](../examples/basic_table.rb)
- **Callbacks.** LibUI retains closures for the lifetime of their native owner. `queue_main` releases its callback after execution. Return `true` from `timer` to continue or `false` or `nil` to stop. `control_on_destroyed` runs its callback when the native control is destroyed.
- **Resources.** `control_destroy` destroys a top-level control and its children. Free standalone images, image buffers, and text layouts with their `free_*` methods.

### Native bindings

Both versions drop the `ui` prefix and use snake case (`uiNewWindow` becomes
`LibUI.new_window`). `LibUI::FFI` uses C signatures and native memory rules.
Use struct definitions from the running gem. In 0.3.x, `FFI::AreaHandler`
adds `ScrollEvent` and `UserData`, and `FFI::TableModelHandler` adds `UserData`.
[FFI definitions](../lib/libui/ffi.rb)

## Development

```sh
git clone https://github.com/kojix2/LibUI.git
cd LibUI
bundle install
bundle exec rake vendor:auto
bundle exec rake test
```

Tests need a GUI display. For JRuby on macOS, set `JRUBY_OPTS=-J-XstartOnFirstThread`.
`bundle exec rake vendor:clean` removes downloaded binaries. Version tags trigger the
[RubyGems release workflow](../.github/workflows/release-rubygems.yml).

[0.2.x development](https://github.com/kojix2/LibUI/blob/0.2-stable/README.md#development) ·
[Glimmer DSL for LibUI](https://github.com/AndyObtiva/glimmer-dsl-libui) ·
[libui-ruby](https://github.com/jamescook/libui-ruby)
