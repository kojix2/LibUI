require 'test_helper'

class LibUITest < Minitest::Test
  def teardown
    LibUI.uninit if @initialized
  end

  def test_that_it_has_a_version_number
    refute_nil ::LibUI::VERSION
  end

  def test_ffi_method_call
    pt = LibUI::FFI::InitOptions.malloc
    pt.to_ptr.free = Fiddle::RUBY_FREE
    pt.Size = LibUI::FFI::InitOptions.size
    error = LibUI::FFI.uiInit(pt)
    @initialized = error.null?
    assert @initialized, -> { error.to_s }
    assert_nil LibUI::FFI.uiQuit
  ensure
    LibUI::FFI.uiFreeInitError(error) if error && !@initialized
  end

  def test_method_call
    init_libui
    assert_nil LibUI.quit
  end

  def test_basic_window
    init_libui
    assert_kind_of Fiddle::Pointer, (
      main_window = LibUI.new_window('hello world', 300, 200, 1)
    )
    refute main_window.null?
    assert_nil LibUI.control_show(main_window)
    assert_nil(
      LibUI.window_on_closing(main_window) do
        LibUI.quit
        0
      end
    )
    # LibUI.main
    assert_nil LibUI.quit
  ensure
    LibUI.control_destroy(main_window) if main_window && !main_window.null?
  end

  private

  def init_libui
    _, stderr = capture_io { assert_nil LibUI.init }
    @initialized = stderr.empty?
    assert_empty stderr
  end
end
