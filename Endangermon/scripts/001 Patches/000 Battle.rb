puts 'Enounter patch file loaded'

# 1) Make the third Safari button open the bag instead of throwing mud
module BattleUI
  class PlayerChoiceSafari
    def validate
      bounce_button
      case @index
      when 0 then success = choice_safari_ball
      when 1 then success = choice_bait
      when 2 then success = choice_bag   # was choice_mud
      when 3 then success = choice_flee
      else return
      end
      return show_flee_choice_failure unless success
      play_decision_se
    end
  end
end

# 2) Handle :bag in the Safari scene
module Battle
  class Safari
    
    alias_method :original_player_action_choice_internal, :player_action_choice_internal

    # bool, whether or not the bait has been used in the encounter
    $status = 'default'

    def player_action_choice_internal(choice)
      return original_player_action_choice_internal(choice) unless choice == :bag

      @next_update = :item_choice
    end

    def initialize(battle_info)
      super
      @safari_pokemon = logic.battler(1, @player_actions.size)
      @pkmn_base_flee_rate = ((255 - @safari_pokemon.rareness + @safari_pokemon.base_spd) / 2).clamp(1, 255)
      @catch_rate_modifier = 0
      @flee_rate_modifier = 0
      $status = 'default'
    end

    # Safari version of the base item_choice: same flow, but the wild
    # Pokemon's turn (and flee check) follows instead of the AI phase
    def item_choice
      user = @logic.battler(0, @player_actions.size)
      item_wrapper = @visual.show_item_choice
      bag = user.bag
      if item_wrapper
        @next_update = :pokemon_turn
        return if special_item_choice_action(item_wrapper)
        @player_actions << Actions::Item.new(self, item_wrapper, bag, user)
        if item_wrapper.item.is_limited
          bag.remove_item(item_wrapper.item.db_symbol, 1)
          @logic.player_processing_item << item_wrapper.item
        end
        log_debug("Action : #{@player_actions.last}") if debug?
      else
        @next_update = :player_action_choice
      end
    end

    # return the item ID of the animal's preferred bait
    def preferred_bait
      if  @safari_pokemon.db_symbol == :giant_panda
        return :apple
      elsif @safari_pokemon.db_symbol == :h_turtle
        return :mangrove_fruit
      else
        return :poke_ball
      end
    end

    # gives the "status" of the animal (text from the Observe action)
    def check_status
      if $status == 'bait used'
        if @safari_pokemon.db_symbol == :giant_panda
          return 'The panda is tired, but no longer hungry.'
        else
          return "The turtle is slowly eating. Now's your chance!"
        end
      else
        if @safari_pokemon.db_symbol == :h_turtle
          return 'Even injured, the turtle is too agitated to be placed in a crate.'
        else
          return 'The panda is tired and hungry.'
        end
      end
    end

    # overrides safari catching mechanic
    def try_safari_catch
      observe
    end

    # logic for "observe" option.
    def observe
      if @safari_pokemon.db_symbol == :giant_panda
        if $status == 'bait used'
          message_window.wait_input = true
	        message_window.blocking = true
          display_message('She seems to have calmed down significantly.')
        else
          message_window.wait_input = true
	        message_window.blocking = true
          display_message_and_wait('She is weak, but agitated. Maybe if she had something to eat, she would calm down...')
        end
      elsif @safari_pokemon.db_symbol == :h_turtle
        if $status == 'bait used'
          message_window.blocking = true
          message_window.wait_input = true
          display_message_and_wait("The turtle is slowly eating. Now's your chance!")
        else
          message_window.blocking = true
          message_window.wait_input = true
          display_message_and_wait('Even injured, the turtle is too agitated to be placed in a crate.')
        end
      end
      @next_update = :player_action_choice
    end
    # override the "bait" function for our purposes
    def throw_bait
      if $bag.contain_item?(preferred_bait)
        $bag.remove_item(preferred_bait, 1)
        @visual.show_bait_mud_animation(@safari_pokemon, :bait)
        message_window.wait_input = true
	message_window.blocking = true
        display_message(throw_bait_message)
        $status = 'bait used'
        @catch_rate_modifier = 100000000
        log_debug('bait used')
      else
        message_window.wait_input = true
	message_window.blocking = true
        display_message("You don't have the right bait!")
      end
      @next_update = :trigger_all_AI
    end

    # changes for the animal's turn
    def pokemon_turn
      message_window.wait_input = true
      message_window.blocking = true
      display_message(check_status)
      @next_update = :player_action_choice
    end
  end

  class Logic
    class CatchHandler  
      add_ball_rate_calculation(:safari_ball) do |target, _pkm_ally|
        next((target.rareness * 2)) if $status == 'bait used'
        next(target.rareness)
      end
    end
  end

  # Dario Amodai is holding this game together like the boat in Spider-man: Homecoming
  class Scene
    PERMANENT_BOX_IMAGE = 'battle/message_box'

    alias_method :permanent_box_original_main_begin, :main_begin
    alias_method :permanent_box_original_dispose, :dispose

    # Create the permanent message box image once the battle graphics exist
    def main_begin
      permanent_box_original_main_begin
      @permanent_box = Sprite.new(@viewport)
      @permanent_box.set_bitmap(PERMANENT_BOX_IMAGE, :interface)
      @permanent_box.x = 0
      @permanent_box.y = @viewport.rect.height - @permanent_box.height - 2 # bottom of the screen
      @permanent_box.z = 0 # raise this if the box ends up behind battle sprites
    end

    # Dispose it with the scene
    def dispose
      @permanent_box.dispose if @permanent_box && !@permanent_box.disposed?
      permanent_box_original_dispose
    end
  end
end

