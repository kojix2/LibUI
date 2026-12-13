require 'test_helper'

class GettersTest < Minitest::Test
  def test_control_focused_returns_a_boolean
    focused = 0
    with_stub(:uiControlFocused, proc { |_control| focused }) do
      assert_equal false, LibUI.control_focused?(nil)
      focused = 2
      assert_equal true, LibUI.control_focused?(nil)
      assert_equal 2, LibUI.control_focused(nil)
    end
  end

  def test_menu_item_set_shortcut_accepts_ascii_keys_and_native_codes
    calls = []
    primary = LibUI::ModifierPrimary
    with_stub(:uiMenuItemSetShortcut, proc { |*args| calls << args }) do
      LibUI.menu_item_set_shortcut(nil, 'S', primary)
      LibUI.menu_item_set_shortcut(nil, 's', primary)
      LibUI.menu_item_set_shortcut(nil, '7', primary)
      LibUI.menu_item_set_shortcut(nil, LibUI::ExtKeyF1, 0)
      assert_raises(ArgumentError) { LibUI.menu_item_set_shortcut(nil, 'SS', primary) }
      assert_raises(ArgumentError) { LibUI.menu_item_set_shortcut(nil, "\u00E9", primary) }
    end
    assert_equal [[nil, 'S'.ord, primary], [nil, 'S'.ord, primary],
                  [nil, '7'.ord, primary], [nil, LibUI::ExtKeyF1, 0]], calls
  end

  def test_date_time_picker_time_returns_a_ruby_time
    with_stub(:uiDateTimePickerTime, proc do |_picker, tm|
      tm.tm_year = 124
      tm.tm_mon = 1
      tm.tm_mday = 29
      tm.tm_hour = 12
      tm.tm_min = 34
      tm.tm_sec = 56
      tm.tm_isdst = -1
    end) do
      actual = LibUI.date_time_picker_time(nil)
      assert_instance_of Time, actual
      assert_equal [2024, 2, 29, 12, 34, 56],
                   [actual.year, actual.month, actual.day,
                    actual.hour, actual.min, actual.sec]
    end
  end

  def test_date_time_picker_set_time_accepts_ruby_date_values
    captured = nil
    with_stub(:uiDateTimePickerSetTime, proc do |_picker, tm|
      captured = [tm.tm_year, tm.tm_mon, tm.tm_mday,
                  tm.tm_hour, tm.tm_min, tm.tm_sec,
                  tm.tm_wday, tm.tm_yday, tm.tm_isdst]
    end) do
      value = Time.utc(2024, 5, 6, 7, 8, 9)
      LibUI.date_time_picker_set_time(nil, value)
      local = value.getlocal
      assert_equal [local.year - 1900, local.month - 1, local.day,
                    local.hour, local.min, local.sec,
                    local.wday, local.yday - 1,
                    Fiddle::WINDOWS ? -1 : (local.dst? ? 1 : 0)], captured

      LibUI.date_time_picker_set_time(nil, Date.new(2024, 2, 29))
      assert_equal [124, 1, 29, 0, 0, 0], captured.first(6)

      date_time = DateTime.iso8601('2025-01-03T10:11:12+09:00')
      LibUI.date_time_picker_set_time(nil, date_time)
      local = date_time.to_time.getlocal
      assert_equal [local.year - 1900, local.month - 1, local.day,
                    local.hour, local.min, local.sec], captured.first(6)

      assert_raises(TypeError) { LibUI.date_time_picker_set_time(nil, '2024-02-29') }
    end
  end

  def test_file_dialogs_copy_paths_and_free_native_text
    path = "/example/caf\u00E9.rb".encode(Encoding::ISO_8859_1)
    native_path = Fiddle::Pointer[path + "\0"]
    freed = []

    with_stub(:file_path_encoding, proc { path.encoding }, receiver: LibUI) do
      with_stub(:uiFreeText, proc { |pointer| freed << pointer }) do
        { open_file: :uiOpenFile, open_folder: :uiOpenFolder,
          save_file: :uiSaveFile }.each do |name, native_name|
          result = native_path
          with_stub(native_name, proc { |_window| result }) do
            actual = LibUI.public_send(name, nil)
            assert_equal path, actual
            assert_equal path.encoding, actual.encoding

            result = Fiddle::Pointer.new(0)
            assert_nil LibUI.public_send(name, nil)
          end
        end
      end
    end

    assert_equal [native_path, native_path, native_path], freed
  end

  def test_multiple_selection_dialogs_copy_paths_and_free_each_array_once
    encoding = Encoding::ISO_8859_1
    paths = ["/example/caf\u00E9.rb", '/example/second.rb'].map { |path| path.encode(encoding) }
    strings = paths.map { |path| Fiddle::Pointer[path + "\0"] }
    addresses = (strings.map(&:to_i) + [0]).pack('J*')
    native_paths = Fiddle::Pointer[addresses]
    freed = []

    with_stub(:file_path_encoding, proc { encoding }, receiver: LibUI) do
      with_stub(:uiFreeTextArray, proc { |pointer| freed << pointer }) do
        { open_files: :uiOpenFiles, open_folders: :uiOpenFolders }.each do |name, native_name|
          result = native_paths
          with_stub(native_name, proc { |_window| result }) do
            actual = LibUI.public_send(name, nil)
            assert_equal paths, actual
            assert_equal [encoding, encoding], actual.map(&:encoding)

            result = Fiddle::Pointer.new(0)
            assert_nil LibUI.public_send(name, nil)
          end
        end
      end
    end

    assert_equal [native_paths, native_paths], freed
  end

  def test_label_text_remains_utf8
    native_text = Fiddle::Pointer["\u00E9\0"]

    with_stub(:file_path_encoding, proc { Encoding::ISO_8859_1 }, receiver: LibUI) do
      with_stub(:uiFreeText, proc { |_pointer| }) do
        with_stub(:uiLabelText, proc { |_label| native_text }) do
          actual = LibUI.label_text(nil)
          assert_equal "\u00E9", actual
          assert_equal Encoding::UTF_8, actual.encoding
        end
      end
    end
  end

  private

  def with_stub(name, replacement, receiver: LibUI::FFI)
    singleton = receiver.singleton_class
    original = receiver.method(name)
    visibility = singleton.private_method_defined?(name) ? :private : :public
    singleton.send(:remove_method, name)
    receiver.define_singleton_method(name, &replacement)
    singleton.send(visibility, name)
    yield
  ensure
    if original
      singleton.send(:remove_method, name)
      receiver.define_singleton_method(name, original)
      singleton.send(visibility, name)
    end
  end
end
