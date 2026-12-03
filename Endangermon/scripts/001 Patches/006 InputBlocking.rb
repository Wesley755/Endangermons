module OverworldYBlock
  BLOCKED_KEYS = %i[Y].freeze

  %i[trigger? press? repeat? released?].each do |method_name|
    define_method(method_name) do |*args|
      # Pretend Y is never pressed while the overworld is the active scene
      return false if BLOCKED_KEYS.include?(args.first) && $scene.is_a?(Scene_Map)

      super(*args)
    end
  end
end

Input.singleton_class.prepend(OverworldYBlock)