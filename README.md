# LibUI

[![Tests](https://github.com/kojix2/LibUI/actions/workflows/test.yml/badge.svg)](https://github.com/kojix2/LibUI/actions/workflows/test.yml)
[![Gem Version](https://img.shields.io/gem/v/libui)](https://rubygems.org/gems/libui)

Ruby bindings for [libui-ng](https://github.com/libui-ng/libui-ng) on Windows, macOS, and Linux.

Published gems bundle binaries from [kojix2/libui-ng](https://github.com/kojix2/libui-ng), a fork of libui-ng.

```sh
gem install libui        # v0.2
gem install libui --pre  # v0.3
```

[0.2.x stable guide](https://github.com/kojix2/LibUI/blob/0.2-stable/README.md) ·
[0.2.x vs 0.3.x](https://github.com/kojix2/LibUI/blob/main/docs/release-lines.md)

## Quick start

Save as `hello.rb` and run `ruby hello.rb`.

```ruby
require 'libui'

UI = LibUI
UI.init
window = UI.new_window('Hello', 300, 100, 0)
UI.window_set_child(window, UI.new_label('Hello, LibUI!'))
UI.window_on_closing(window) do
  UI.quit
  1
end
UI.control_show(window)
UI.main
UI.uninit
```

[0.2.x examples](https://github.com/kojix2/LibUI/tree/0.2-stable/examples) ·
[0.3.x examples](https://github.com/kojix2/LibUI/tree/main/examples)

| Windows | macOS | Linux |
| --- | --- | --- |
| <img alt="LibUI Control Gallery on Windows" src="https://raw.githubusercontent.com/kojix2/LibUI/screenshots/control_gallery-windows.png"> | <img alt="LibUI Control Gallery on macOS" src="https://raw.githubusercontent.com/kojix2/LibUI/screenshots/control_gallery-macos.png"> | <img alt="LibUI Control Gallery on Linux" src="https://raw.githubusercontent.com/kojix2/LibUI/screenshots/control_gallery-linux.png"> |

[MIT License](LICENSE.txt)
