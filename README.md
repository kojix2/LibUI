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
| <img alt="LibUI window on Windows" src="https://user-images.githubusercontent.com/5798442/103118046-900ea780-46b0-11eb-81fc-32626762e4df.png"> | <img alt="LibUI window on macOS" src="https://user-images.githubusercontent.com/5798442/103118059-99980f80-46b0-11eb-9d12-324ec4d297c9.png"> | <img alt="LibUI window on Linux" src="https://user-images.githubusercontent.com/5798442/103118068-a0bf1d80-46b0-11eb-8c5c-3bdcc3dcfb26.png"> |

[MIT License](LICENSE.txt)
