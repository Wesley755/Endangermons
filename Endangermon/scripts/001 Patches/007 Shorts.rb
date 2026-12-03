module UI
  class KeyShortcut
    alias_method :keyboard_find_key, :find_key

    # Show the Xbox glyph for virtual keys (:A, :B, :X, :Y...) when a
    # controller button is bound to them; otherwise keep the keyboard icon
    def find_key(key)
      pad_button = Input::Keys[key]&.last
      if pad_button && pad_button < 0 &&
         (id = JKeyBinding::KeyIndex.index((pad_button.abs - 1) % 32))
        set_bitmap('key_short_xbox', :pokedex) unless @showing_xbox
        @showing_xbox = true
        return set_rect_div(id % 8, id / 8, 8, 5)
      end

      set_bitmap('Key_Short', :pokedex) if @showing_xbox
      @showing_xbox = false
      keyboard_find_key(key)
    end
  end
end