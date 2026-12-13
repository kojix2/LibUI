require 'test_helper'

class CallbackLifetimeTest < Minitest::Test
  def teardown
    LibUI.const_get(:CallbackRegistry).clear
  end

  def test_control_callback_survives_pointer_gc_and_is_released_on_destroy
    callbacks = []
    destroyed = []
    with_ffi_stub(:uiButtonOnClicked, proc { |_button, callback, _data| callbacks << callback }) do
      with_ffi_stub(:uiControlOnDestroyed, proc { |_button, callback, _data| destroyed << callback }) do
        pointer = Fiddle::Pointer.malloc(8)
        address = pointer.to_i
        events = []
        LibUI.button_on_clicked(pointer) { events << :first }
        LibUI.button_on_clicked(Fiddle::Pointer.new(address)) { events << :second }
        LibUI.control_on_destroyed(Fiddle::Pointer.new(address)) { |_native, _data| events << :destroyed }

        assert_equal 1, destroyed.length
        GC.start
        callbacks.last.call(address, 0)
        assert_equal [:second], events
        destroyed.first.call(Fiddle::Pointer.new(address), 0)
        assert_equal [:second, :destroyed], events
        registry = LibUI.const_get(:CallbackRegistry)
        refute registry.instance_variable_get(:@controls).key?(address)
      end
    end
  end

  def test_callback_exceptions_do_not_cross_native_boundary
    callback = nil
    with_ffi_stub(:uiWindowOnClosing, proc { |_window, cb, _data| callback = cb }) do
      with_ffi_stub(:uiControlOnDestroyed, proc { |_window, _cb, _data| }) do
        pointer = Fiddle::Pointer.malloc(8)
        _out, err = capture_io do
          LibUI.window_on_closing(pointer) { raise 'failed in callback' }
          assert_equal 0, callback.call(pointer.to_i, 0)
        end
        assert_includes err, 'failed in callback'
      end
    end
  end

  def test_one_shot_and_timer_callbacks_release_their_roots
    queued = nil
    timed = nil
    with_ffi_stub(:uiQueueMain, proc { |callback, _data| queued = callback }) do
      with_ffi_stub(:uiTimer, proc { |_interval, callback, _data| timed = callback }) do
        registry = LibUI.const_get(:CallbackRegistry)
        LibUI.queue_main { :done }
        LibUI.timer(1) { false }
        assert_equal 2, registry.instance_variable_get(:@global).length
        queued.call(0)
        assert_equal 1, registry.instance_variable_get(:@global).length
        assert_equal 0, timed.call(0)
        assert_empty registry.instance_variable_get(:@global)
      end
    end
  end

  def test_attached_toolbar_keeps_item_callbacks_until_detached_and_freed
    window = Fiddle::Pointer.malloc(8)
    toolbar = Fiddle::Pointer.malloc(8)
    item = Fiddle::Pointer.malloc(8)
    destroyed = nil
    freed = 0
    with_ffi_stub(:uiWindowSetToolbar, proc { |_window, _toolbar| }) do
      with_ffi_stub(:uiControlOnDestroyed, proc { |_window, callback, _data| destroyed = callback }) do
        with_ffi_stub(:uiToolbarAppendButton, proc { |_toolbar, _text, _icon| item }) do
          with_ffi_stub(:uiToolbarItemOnClicked, proc { |_item, _callback, _data| }) do
            with_ffi_stub(:uiFreeToolbar, proc { |_toolbar| freed += 1 }) do
              LibUI.toolbar_append_button(toolbar, 'Test')
              LibUI.toolbar_item_on_clicked(item) { :clicked }
              LibUI.window_set_toolbar(window, toolbar)
              assert_raises(RuntimeError) { LibUI.free_toolbar(toolbar) }
              assert_equal 0, freed
              destroyed.call(Fiddle::Pointer.new(window.to_i), 0)
              LibUI.free_toolbar(toolbar)
              assert_equal 1, freed
              refute LibUI.const_get(:CallbackRegistry).instance_variable_get(:@other).key?(item.to_i)
            end
          end
        end
      end
    end
  end

  def test_window_file_drop_copies_paths_before_calling_the_ruby_block
    window = Fiddle::Pointer.new(42)
    path = Fiddle::Pointer["/example/file.rb\0"]
    addresses = [path.to_i, 0].pack('J*')
    native_paths = Fiddle::Pointer[addresses]
    freed = []
    received = nil
    released_before_block = nil
    disposition = nil
    result = native_paths

    registered = nil
    register = proc do |target, formats, handler, user_data|
      registered = [target, formats, handler.Size, user_data]
      LibUI::DropStatusOK
    end
    with_ffi_stub(:uiWindowSetDropHandler, register) do
      with_ffi_stub(:uiDropDataCopyFiles, proc { |_payload| result }) do
        with_ffi_stub(:uiFreeTextArray, proc { |array| freed << array }) do
          LibUI.window_on_drop_files(window) do |paths|
            received = paths
            released_before_block = freed.dup
            raise 'drop callback failed' if disposition == :raise

            disposition
          end

          roots = LibUI.const_get(:CallbackRegistry).instance_variable_get(:@global)
          assert_equal [window, LibUI::DropFormatFiles, LibUI::FFI::DropHandler.size, nil], registered
          drop = roots.values.first.first
          assert_equal LibUI::DropAccepted, drop.call(0, 0, 0)
          assert_equal ['/example/file.rb'], received
          assert_equal [native_paths], released_before_block

          disposition = false
          assert_equal LibUI::DropRejected, drop.call(0, 0, 0)
          assert_equal [native_paths, native_paths], freed

          disposition = :raise
          _out, error = capture_io { assert_equal LibUI::DropRejected, drop.call(0, 0, 0) }
          assert_includes error, 'drop callback failed'
          assert_equal [native_paths, native_paths, native_paths], freed

          result = Fiddle::Pointer.new(0)
          disposition = nil
          received = nil
          assert_equal LibUI::DropRejected, drop.call(0, 0, 0)
          assert_nil received
          assert_equal [native_paths, native_paths, native_paths], freed
        end
      end
    end
  end

  def test_text_drop_copies_utf8_for_windows_and_areas
    control = Fiddle::Pointer.new(42)
    text = "caf\u00E9"
    native_text = Fiddle::Pointer.malloc(text.bytesize + 1, Fiddle::RUBY_FREE)
    payload = LibUI::FFI::DropData.malloc(Fiddle::RUBY_FREE)
    payload.Format = LibUI::DropFormatText
    payload.Text = native_text
    payload.TextLength = text.bytesize
    roots = LibUI.const_get(:CallbackRegistry).instance_variable_get(:@global)

    { window_on_drop_text: :uiWindowSetDropHandler, area_on_drop_text: :uiAreaSetDropHandler }.each do |name, setter|
      requests = []
      register = proc { |*args| requests << args; LibUI::DropStatusOK }
      received = nil
      native_text[0, text.bytesize + 1] = text + "\0"

      with_ffi_stub(setter, register) do
        LibUI.public_send(name, control) { |value| received = value }
        assert_equal [control, LibUI::DropFormatText], requests.last.first(2)
        drop, release = roots.values.last
        assert_equal LibUI::DropAccepted, drop.call(0, payload.to_ptr.to_i, 0)
        native_text[0, text.bytesize] = "x" * text.bytesize
        assert_equal text, received
        assert_equal Encoding::UTF_8, received.encoding

        LibUI.public_send(name, control)
        assert_equal [control, LibUI::DropFormatNone, nil, nil], requests.last
        assert_equal 1, roots.size
        release.call(0)
        assert_empty roots
      end
    end
  end

  def test_area_file_drop_keeps_each_registration_until_native_release
    area = Fiddle::Pointer.new(42)
    roots = LibUI.const_get(:CallbackRegistry).instance_variable_get(:@global)
    status = LibUI::DropStatusOK
    requests = []
    register = proc do |target, formats, handler, user_data|
      requests << [target, formats, handler, user_data]
      status
    end

    with_ffi_stub(:uiAreaSetDropHandler, register) do
      LibUI.area_on_drop_files(area) { |_paths| true }
      first = roots.keys.first

      status = LibUI::DropStatusNativeError
      assert_raises(LibUI::Error) { LibUI.area_on_drop_files(area) { |_paths| true } }
      assert_equal [first], roots.keys

      status = LibUI::DropStatusOK
      LibUI.area_on_drop_files(area) { |_paths| true }
      second = roots.keys.last
      assert_equal 2, roots.size

      LibUI.area_on_drop_files(area)
      assert_equal [area, LibUI::DropFormatNone, nil, nil], requests.last
      assert_equal [first, second], roots.keys

      roots.fetch(first).last.call(0)
      assert_equal [second], roots.keys
      roots.fetch(second).last.call(0)
      assert_empty roots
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
