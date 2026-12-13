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

  def test_init_raises_and_frees_native_error
    ffi = LibUI::FFI
    original_init = ffi.method(:uiInit)
    original_free = ffi.method(:uiFreeInitError)
    native_error = Fiddle::Pointer['Could not initialize libui']
    freed_errors = []
    ffi.singleton_class.send(:remove_method, :uiInit)
    ffi.singleton_class.send(:remove_method, :uiFreeInitError)
    ffi.define_singleton_method(:uiInit) { |_options| native_error }
    ffi.define_singleton_method(:uiFreeInitError) { |pointer| freed_errors << pointer }

    error = assert_raises(LibUI::Error) { LibUI.init }
    assert_equal 'Could not initialize libui', error.message
    assert_equal [native_error], freed_errors
  ensure
    ffi.singleton_class.send(:remove_method, :uiInit)
    ffi.singleton_class.send(:remove_method, :uiFreeInitError)
    ffi.define_singleton_method(:uiInit, original_init)
    ffi.define_singleton_method(:uiFreeInitError, original_free)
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

  def test_path_add_rounded_rectangle_is_chainable
    init_libui
    LibUI::Path.open do |path|
      assert_same path, path.add_rounded_rectangle(0, 0, 16, 8, 3).end_path
      assert_equal 1, LibUI.draw_path_ended(path.to_ptr)
    end
  end

  def test_image_get_size_returns_logical_dimensions
    init_libui
    image = LibUI.new_image(64.5, 32.25)
    assert_equal [64.5, 32.25], LibUI.image_get_size(image)

    width = Fiddle::Pointer.malloc(Fiddle::SIZEOF_DOUBLE, Fiddle::RUBY_FREE)
    height = Fiddle::Pointer.malloc(Fiddle::SIZEOF_DOUBLE, Fiddle::RUBY_FREE)
    LibUI.image_get_size(image, width, height)
    assert_equal 64.5, width[0, Fiddle::SIZEOF_DOUBLE].unpack1('d')
    assert_equal 32.25, height[0, Fiddle::SIZEOF_DOUBLE].unpack1('d')
  ensure
    LibUI.free_image(image) if image && !image.null?
  end

  def test_ffi_image_buffer
    init_libui
    buffer = LibUI::FFI.uiNewImageBuffer(2, 1, LibUI::ImageBufferRGBA8Straight)
    refute buffer.null?

    assert_equal [2, 1], LibUI.image_buffer_get_size(buffer)
    assert_raises(ArgumentError) { LibUI.image_buffer_get_size(Fiddle::Pointer.new(0)) }

    width = Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE)
    height = Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE)
    LibUI.image_buffer_get_size(buffer, width, height)
    assert_equal 2, width[0, Fiddle::SIZEOF_INT].unpack1('i!')
    assert_equal 1, height[0, Fiddle::SIZEOF_INT].unpack1('i!')

    pixels = [255, 0, 0, 255, 0, 128, 0, 128].pack('C*')
    assert_equal 1, LibUI.image_buffer_update_rect(buffer, 1, 0, 1, 1, pixels, 4, 4)
    assert_equal true, LibUI.image_buffer_update(buffer, pixels, 8)
    assert_equal false, LibUI.image_buffer_update(buffer, pixels.byteslice(0, 7), 8)
    assert_equal true, LibUI.image_buffer_update_rect(buffer, 1, 0, 1, 1, pixels, 4)
    assert_equal false, LibUI.image_buffer_update_rect(buffer, 2, 0, 1, 1, pixels, 4)
  ensure
    LibUI::FFI.uiFreeImageBuffer(buffer) if buffer
  end

  def test_ffi_drop_data_copy_text
    init_libui
    payload = LibUI::FFI::DropData.malloc(Fiddle::RUBY_FREE)
    text = 'Drag and drop'
    payload.Format = LibUI::DropFormatText
    payload.Text = Fiddle::Pointer[text]
    payload.TextLength = text.bytesize

    copy = LibUI::FFI.uiDropDataCopyText(payload)
    refute copy.null?
    assert_equal text, copy.to_s
  ensure
    LibUI::FFI.uiFreeText(copy) if copy && !copy.null?
  end

  private

  def init_libui
    result = LibUI.init
    @initialized = true
    assert_nil result
  end
end
