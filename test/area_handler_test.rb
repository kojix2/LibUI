require 'test_helper'

class AreaHandlerTest < Minitest::Test
  def teardown
    LibUI.const_get(:CallbackRegistry).clear
  end

  def test_draw_event_copies_dimensions_and_invalidates_context
    event = nil
    handler = LibUI::AreaHandler.new(draw: ->(draw_event) { event = draw_event })
    params = LibUI::FFI::AreaDrawParams.malloc
    params.Context = Fiddle::Pointer.new(123)
    params.AreaWidth = 400.0
    params.AreaHeight = 200.0
    params.ClipX = 1.0
    params.ClipY = 2.0
    params.ClipWidth = 3.0
    params.ClipHeight = 4.0
    handler.instance_variable_get(:@closures)[:draw].call(0, 0, params.to_ptr.to_i)
    assert_equal 400.0, event.area_width
    assert_equal 4.0, event.clip_height
    assert_raises(RuntimeError) { event.context.to_ptr }
  end

  def test_draw_image_buffer_uses_the_whole_buffer_by_default
    context = LibUI::DrawContext.new(123)
    buffer = Fiddle::Pointer.new(456)
    calls = []
    with_ffi_stub(:uiDrawImageBuffer, proc { |pointer, *args| calls << [pointer.to_i, *args]; nil }) do
      context.draw_image_buffer(buffer, 0, 0, 100, 50)
      context.invalidate
      assert_raises(RuntimeError) { context.draw_image_buffer(buffer, 0, 0, 100, 50) }
    end

    assert_equal [[123, buffer, 0, 0, 100, 50, LibUI::ImageBufferInterpolationSmooth]], calls
  end

  def test_draw_image_buffer_builds_native_crop_parameters
    context = LibUI::DrawContext.new(123)
    buffer = Fiddle::Pointer.new(456)
    nearest = LibUI::ImageBufferInterpolationNearest
    passed = nil
    capture = proc do |pointer, image, params|
      passed = [pointer.to_i, image, params.Size, params.SourceX, params.SourceY,
                params.SourceWidth, params.SourceHeight, params.X, params.Y,
                params.Width, params.Height, params.Interpolation]
      nil
    end
    with_ffi_stub(:uiDrawImageBufferWithParams, capture) do
      context.draw_image_buffer(buffer, 1.5, 2.5, 30, 40, source: [5, 6, 7, 8], interpolation: nearest)
      assert_raises(TypeError) { context.draw_image_buffer(buffer, 0, 0, 100, 50, source: [0, 0, 8]) }
    end

    assert_equal [123, buffer, LibUI::FFI::DrawImageBufferParams.size, 5, 6, 7, 8,
                  1.5, 2.5, 30.0, 40.0, nearest], passed
  end

  def test_key_event_returns_handled_flag
    seen = nil
    handler = LibUI::AreaHandler.new(key_event: ->(event) { seen = event; true })
    native = LibUI::FFI::AreaKeyEvent.malloc
    native.Key = 97
    native.ExtKey = 0
    native.Modifier = 0
    native.Modifiers = 0
    native.Up = 1
    assert_equal 1, handler.instance_variable_get(:@closures)[:key_event].call(0, 0, native.to_ptr.to_i)
    assert_equal 97, seen.key
    assert seen.up
  end

  def test_scroll_event_copies_native_values_and_returns_handled_flag
    seen = nil
    handler = LibUI::AreaHandler.new(scroll_event: ->(event) { seen = event; true })
    native = LibUI::FFI::AreaScrollEvent.malloc(Fiddle::RUBY_FREE)
    native.X = 12.5
    native.Y = 34.25
    native.DeltaX = -0.5
    native.DeltaY = 1.25
    native.Modifiers = LibUI::ModifierShift | LibUI::ModifierCtrl

    callback = handler.instance_variable_get(:@closures)[:scroll_event]
    assert_equal 1, callback.call(0, 0, native.to_ptr.to_i)
    native.DeltaY = 0.0
    assert_instance_of LibUI::AreaHandler::ScrollEvent, seen
    assert_equal [12.5, 34.25, -0.5, 1.25, LibUI::ModifierShift | LibUI::ModifierCtrl], seen.to_a
  end

  def test_scroll_event_can_be_replaced_and_cleared_during_dispatch
    handler = LibUI::AreaHandler.new
    native_handler = LibUI::FFI::AreaHandler.new(handler.to_ptr)
    native_event = LibUI::FFI::AreaScrollEvent.malloc(Fiddle::RUBY_FREE)
    assert native_handler.ScrollEvent.null?

    assert_same handler, handler.on_scroll_event { false }
    callback = handler.instance_variable_get(:@closures)[:scroll_event]
    assert_equal callback.to_i, native_handler.ScrollEvent.to_i
    assert_equal 0, callback.call(0, 0, native_event.to_ptr.to_i)

    handler.on_scroll_event { nil }
    assert_equal callback.to_i, native_handler.ScrollEvent.to_i
    assert_equal 0, callback.call(0, 0, native_event.to_ptr.to_i)

    handler.on_scroll_event do
      handler.on_scroll_event
      true
    end
    assert_equal 1, callback.call(0, 0, native_event.to_ptr.to_i)
    assert native_handler.ScrollEvent.null?
    assert_same callback, handler.instance_variable_get(:@closures)[:scroll_event]
    assert_equal 0, callback.call(0, 0, native_event.to_ptr.to_i)
  end

  def test_area_keeps_handler_until_destroyed
    native_area = Fiddle::Pointer.malloc(8)
    destroyed = nil
    with_ffi_stub(:uiNewArea, proc { |_handler| native_area }) do
      with_ffi_stub(:uiControlOnDestroyed, proc { |_area, callback, _data| destroyed = callback }) do
        handler = LibUI::AreaHandler.new
        assert_equal native_area, LibUI.new_area(handler)
        retained = LibUI.const_get(:CallbackRegistry).instance_variable_get(:@controls)
        assert_same handler, retained[native_area.to_i][:area_handler]
        destroyed.call(native_area.to_i, 0)
        refute retained.key?(native_area.to_i)
      end
    end
  end

  private

  def with_ffi_stub(name, replacement)
    ffi = LibUI::FFI
    original = ffi.method(name)
    ffi.singleton_class.send(:remove_method, name)
    ffi.define_singleton_method(name, &replacement)
    yield
  ensure
    if original
      ffi.singleton_class.send(:remove_method, name)
      ffi.define_singleton_method(name, original)
    end
  end
end
