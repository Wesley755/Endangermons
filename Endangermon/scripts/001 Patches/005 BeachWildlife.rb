# Beach-only decorative wildlife. Fish stock is saved with the game state.
module BeachWildlife
  GULLS = [31, 32, 33].freeze
  CRABS = [34, 35, 36].freeze
  FACTS = [
    'Silver gulls live throughout Australia, including inland waterways.',
    'Silver gulls eat fish, insects, worms and crustaceans.',
    'Ghost crabs shelter in cool burrows during the day.',
    'Ghost crabs emerge around twilight to search for food.'
  ].freeze
  module_function
  def state
    game = PFM.game_state
    game.instance_variable_get(:@beach_wildlife) || game.instance_variable_set(:@beach_wildlife, {fish: 0})
  end
  def active?; $game_map && $game_map.map_id == 6; end
  def busy?; $game_system.map_interpreter.running? || $game_temp.player_transferring; end
  def distance(a,b); (a.x-b.x).abs + (a.y-b.y).abs; end
  def vendor(i)
    unless state[:vendor_met]
      i.message(":[name=Fish Vendor;face=60,dp_34-2x]:You see those seagulls? Don't bother trying to pet them! They'll run away.")
      i.message(":[name=Fish Vendor;face=60,dp_34-2x]:Unless you have fish to feed... Oh wait, here's some leftovers!")
      state[:fish] += 3
      state[:vendor_met] = true
      i.message('You received 3 portions of leftover fish. Press the left bumper on open sand to drop one, then step back.')
      return
    end
    i.message(":[name=Fish Vendor;face=60,dp_34-2x]:Need more fish for the gulls? You have #{state[:fish]} portions.")
    choice = i.message(':[name=Fish Vendor;face=60,dp_34-2x]:What would you like?', 3, 'Buy one portion (20)', 'How to feed gulls', 'Leave')
    if choice == 0
      if PFM.game_state.money < 20
        i.message("You need 20 to buy a portion of fish.")
      elsif state[:fish] >= 20
        i.message('You already have plenty of fish (20 portions).')
      else
        PFM.game_state.money -= 20
        state[:fish] += 1
        i.message("You bought a fish portion. Carrying: #{state[:fish]}.")
      end
    elsif choice == 1
      i.message('On this beach, press the left bumper to drop one fish in front of you.')
      i.message('Step back and let a gull approach. Chasing scares them!')
    end
  end
  def drop_fish(i)
    return i.message('Buy a fish portion from the fish stall first.') if state[:fish] <= 0
    return i.message('There is already fish on the sand. Let a gull find it.') if @food
    p = $game_player
    dx,dy = {2=>[0,1],4=>[-1,0],6=>[1,0],8=>[0,-1]}[p.direction]
    x,y = p.x+dx,p.y+dy
    gull = GULLS.map { |id| $game_map.events[id] }.compact.min_by { |g| distance(p,g) }
    box = gull && bounds(gull.id)
    on_sand = box && x.between?(box[0],box[1]) && y.between?(box[2],box[3])
    return i.message('Find open sand near the gulls before dropping fish.') unless gull && on_sand && !p.surfing? && distance(p,gull) <= 12 && p.passable?(p.x,p.y,p.direction)
    state[:fish] -= 1
    @food = {x:x,y:y,frames:1800,map:$game_map.object_id}
    e=$game_map.events[38];e.moveto(x,y);e.opacity=255
    i.message('You drop a fish portion. Step back so a gull can approach.')
  end
  def food
    @food = nil if @food && @food[:map] != $game_map.object_id
    @food
  end
  def gull_interact(i,id)
    e=$game_map.events[id]
    return unless e.instance_variable_get(:@beach_fed_until).to_i > Graphics.frame_count
    i.message('The gull finishes its fish and watches you calmly.')
    i.message(FACTS[(id-31)%2])
  end
  def bounds(id)
    id == 33 ? [64,81,39,45] : [25,67,27,37]
  end
  def steps(e,box)
    [[2,0,1],[4,-1,0],[6,1,0],[8,0,-1]].select do |d,dx,dy|
      x,y=e.x+dx,e.y+dy
      x.between?(box[0],box[1]) && y.between?(box[2],box[3]) && e.passable?(e.x,e.y,d)
    end
  end
  def step(e,move)
    return unless move
    {2=>:move_down,4=>:move_left,6=>:move_right,8=>:move_up}.tap { |m| e.send(m[move[0]]) }
  end
  def update_gull(e,id)
    return if e.moving? || e.jumping? || busy?
    now=Graphics.frame_count
    return if now < e.instance_variable_get(:@beach_next_step).to_i
    e.instance_variable_set(:@beach_next_step,now+4)
    player=$game_player
    fed=e.instance_variable_get(:@beach_fed_until).to_i > now
    moves=steps(e,bounds(id))
    if food && (player.x-food[:x]).abs+(player.y-food[:y]).abs >= 2
      if e.x == food[:x] && e.y == food[:y]
        @food=nil;$game_map.events[38].opacity=0
        e.instance_variable_set(:@beach_fed_until,now+600)
        @chase=0
        return
      end
      target=moves.min_by { |d,dx,dy| (e.x+dx-food[:x]).abs+(e.y+dy-food[:y]).abs }
      e.move_speed=3;step(e,target)
    elsif !fed && distance(e,player) <= 4
      e.move_speed=5
      target=moves.max_by { |d,dx,dy| (e.x+dx-player.x).abs+(e.y+dy-player.y).abs }
      if target && (e.x+target[1]-player.x).abs+(e.y+target[2]-player.y).abs <= distance(e,player)
        # Hop over the pursuer if cornered; land only on clear, dry habitat.
        box=bounds(id)
        landings=(-3..3).flat_map { |dx| (-3..3).map { |dy| [e.x+dx,e.y+dy] } }
        landings.select! do |x,y|
          x.between?(box[0],box[1]) && y.between?(box[2],box[3]) &&
            (x-player.x).abs+(y-player.y).abs >= 4 &&
            [2,4,6,8].all? { |d| e.passable?(x,y,d) } &&
            !$game_map.events.values.any? { |other| other.x==x && other.y==y }
        end
        landing=landings.sample
        landing ? e.jump(landing[0]-e.x,landing[1]-e.y) : step(e,target)
      else
        step(e,target)
      end
      if player.moving? && distance(e,player) <= 3
        @chase=(@chase||0)+1
        start_flyover if @chase >= 8 && now > (@cooldown||0)
      else
        @chase=[(@chase||0)-1,0].max
      end
    elsif !fed && rand(5)==0
      e.move_speed=2;step(e,moves.sample)
    end
  end
  def start_flyover
    @chase=0;@cooldown=Graphics.frame_count+1800
    @flight={frame:0,ox:$game_player.x,oy:$game_player.y,map:$game_map.object_id}
    $game_map.events[39].moveto($game_player.x-2,$game_player.y-1)
    $game_map.events[39].move_speed=5
    $game_map.events[39].opacity=255
  end
  def effects
    if food
      @food[:frames]-=1
      if @food[:frames]<=0
        @food=nil;$game_map.events[38].opacity=0
      end
    end
    if @flight
      if @flight[:map]!=$game_map.object_id
        @flight=nil;return
      end
      @flight[:frame]+=1;t=@flight[:frame]
      bird=$game_map.events[39]
      # A visible loop above the player, followed by a harmless splat.
      if t%12==0 && t<48
        ring=[[0,-2],[2,-1],[0,0]]
        dx,dy=ring[t/12-1]
        bird.jump(@flight[:ox]+dx-bird.x,@flight[:oy]+dy-bird.y)
      elsif t==48
        splat=$game_map.events[40];splat.moveto($game_player.x,$game_player.y);splat.opacity=255
        $game_map.events[42].start
      elsif t>102 && !busy?
        bird.opacity=0;$game_map.events[40].opacity=0;@flight=nil
      end
    end
  end
end
module BeachGullUpdate
  def update
    super
    return unless BeachWildlife.active?
    id=@event.id
    self.shadow_disabled=true if id==25
    BeachWildlife.update_gull(self,id) if BeachWildlife::GULLS.include?(id)
    BeachWildlife.effects if id==38
  end
end
Game_Event.prepend(BeachGullUpdate)
module BeachFeedingKey
  $called = false
  def update_scene_calling
    if BeachWildlife.active? && $game_map.instance_variable_get(:@beach_phone_pending) && !BeachWildlife.busy? && $called == false
      $game_map.instance_variable_set(:@beach_phone_pending,false)
      $game_map.events[44].start
      $called = true
      return
    end
    if BeachWildlife.active? && !BeachWildlife.busy? && !$game_player.moving? && Input.trigger?(:L)
      $game_map.events[41].start
      return
    end
    super
  end
end
Scene_Map.prepend(BeachFeedingKey)
module BeachArrivalPhone
  def setup(*args)
    super
    @beach_phone_pending = map_id == 6
  end
end
Game_Map.prepend(BeachArrivalPhone)
