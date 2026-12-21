# CarbonClient v5 for Eaglercraft 26.2

Open **Shift + 8** or **keypad asterisk**. Select a category to see all its controls. Scroll or choose Up and Down. In Keys select a control, then press A–Z to assign a shortcut or Backspace to remove it. Esc closes the menu. The lists below group related controls for reference.

Test in a disposable single-player world first. Some controls place or break blocks, use items, move inventory, or disconnect. On servers, use only permitted features. A server can reject local movement, reach, interaction and damage changes. Never rely on NoFall, AntiVoid, AutoPearl or AutoLeave to keep a character safe.

## Where the original controls went

| 1.8 name | 26.2 control |
|---|---|
| ClickGUI | Shift + 8 or keypad asterisk |
| KillAura | Combat → Kill Aura. Include players also affects Classic target selection |
| Fly, Sprint, Sneak, SafeWalk | Movement |
| LiquidWalk, Scaffold | Movement → Jesus, Bridger |
| Zoom, Fullbright, FreeCam | Visual. Freecam requires a local world |
| StorageESP | Visual → Chests |
| XRay, BlockESP | X-ray and Terrain. The selector tracks up to eight nearby matching ore blocks |
| Legacy bed breaker | Utility → BedBreaker, limited to beds |

## Differences from the 1.8 client

The controls below are 26.2 implementations with fixed defaults. The original 1.8 configuration files and individual module settings do not import. A listed control describes the intended action. Individual gameplay behavior can depend on world rules, the selected item and the browser renderer.

- **Clip, NoClip, Phase, ClickTp and Teleport** require a private creative world. **Timer** requires a private world. **EasyPearl**, **QuickPerspectiveSwap**, **Teleport** and **Clip** perform an action when selected. **Kick** is a multiplayer disconnect. Confirm it with a second click in the menu. A keyboard shortcut triggers it immediately.
- **AutoConfig** remembers supported visual controls in browser storage. **AutoDisable** clears optional effects on world changes. Gameplay automation defaults to off. Turning off an effect cannot undo blocks already placed or items already moved.
- **NoFall** slows descent. **Criticals** uses a jump. **FastUse** shortens right-click repeat time. **AntiHunger** limits sprinting. **FlagCheck** reports a large position change without attributing the cause.
- **InventoryCleaner** combines partial stacks. **InventoryTracker** shows your own item count changes. **ChestCleaner** moves common stone and dirt into a chest. **AutoDeposit** stores matching items from the backpack. **AutoCrafter** takes the output of a recipe you have arranged. Close a container to stop transfers.
- **AutoBuild** extends a path. **Nuker** mines a small area around your aim while attack is held. **AutoFarm** replants with held seeds. **Notebot** taps nearby note blocks in survival. **Anchor** centers over a hole. **BlockBounce** works on ordinary landings.
- **StrongholdFinder** estimates an intersection from two eye throws. Move sideways between throws. **NewChunks** marks first visits this session. **MurderMystery** shows held weapons. **ProphuntESP** marks possible props. These are visual clues only.
- **BetterChat** adds local elapsed time. **NameProtect** masks your name in new chat and the tab list. **TextFieldProtect** changes how text is drawn. These are display tools and do not protect messages you send. **AntiExploit** only limits very long incoming chat text.
- **Chams** uses projected markers. **ItemChams** adds glint. **CombineMobs** groups overlapping labels. **BedPlates** marks nearby beds. **AutoBuff** uses healing potions. **SmartEat** selects common food from the hotbar.

## Unavailable in this version

- Server-specific or unfinished actions include AutoQueue, AutoShop, AutoChatGame, BookBot, Macros, Damage, GhostHand, MoreCarry, ProtectionZones, SleepWalker and VehicleOneHit.
- Omitted network, exploit and spam features include AbortBreaking, AntiCheatDetect, Backtrack, Blink, Disabler, Dupe, PacketLogger, PacketMine, PingSpoof, ResetVL, ServerCrasher, Spammer, TickBase, TimerRange, TimeShift and TpAura.

## Additional controls

### 1. Combat

| Control | Action |
|---|---|
| AutoClicker | Hold attack to repeat hits |
| AutoWeapon | Select highest damage in hotbar |
| AntiBot | Ignore players missing from tab |
| Aimbot | Track a visible target while attacking |
| TargetLock | Stay on one target until out of range |
| Criticals | Hop before automated melee hits |
| KeepSprint | Resume sprint after attacking |
| SuperKnockback | Sprint into melee hits |
| NoMissCooldown | Remove the delay after missing |
| Hitbox | Widen the target pick area slightly |
| Velocity | Reduce incoming knockback locally |
| ProjectilePuncher | Hit nearby incoming fireballs |
| TargetStrafe | Circle nearby targets while attacking |
| AutoDodge | Sidestep incoming projectiles |
| MultiActions | Allow mining while using items |

### 2. Movement

| Control | Action |
|---|---|
| AirJump | Jump again in midair |
| HighJump | Increase jump height |
| LongJump | Leap forward on takeoff |
| Speed | Faster horizontal motion |
| Strafe | Preserve speed while turning |
| Step | Step up full blocks |
| ReverseStep | Drop faster off edges |
| NoSlow | Keep moving while using items |
| NoPush | Resist entity collisions |
| Eagle | Crouch at edges |
| Twerk | Pulse crouch |
| InventoryMove | Move with a container open |
| AvoidHazards | Stop before lava, fire or cactus |
| BlockBounce | Bounce on landing |
| Anchor | Center yourself above holes |

### 3. Travel

| Control | Action |
|---|---|
| AntiVoid | Brake when falling toward the void |
| NoFall | Slow long falls locally |
| Freeze | Hold position locally |
| VehicleBoost | Accelerate while riding forward |
| EntityControl | Steer your mount using direction keys |
| VehicleControl | Use jump and sneak for altitude |
| BlockWalk | Stand on non-solid blocks |
| AntiAFK | Jump periodically when idle |
| AntiHunger | Conserve hunger by walking |
| AutoRespawn | Respawn automatically after death |
| AutoLeave | Disconnect online at two hearts |
| AutoDisable | Reset Classic on world change |
| GUICloser | Close empty chests |
| QuickPerspectiveSwap | Switch first and rear view |
| FreeLook | Look around without rotating your player |

### 4. Items

| Control | Action |
|---|---|
| SmartEat | Eat safe food at seven hunger bars |
| AutoBuff | Drink a healing potion at low health |
| AutoBow | Draw and fire a held bow at enemies |
| ProjectileAimbot | Lead bow and throwable shots |
| AutoShoot | Throw held snowballs or eggs at enemies |
| AutoFish | Cast, reel on bites and recast |
| AutoRod | Hook nearby enemies with a fishing rod |
| EasyPearl | Throw a hotbar pearl once |
| AutoPearl | Aim a pearl at the last safe landing |
| FastExp | Hold use to throw XP bottles rapidly |
| FastPlace | Shorter delay between placed blocks |
| FastBreak | Skip the delay between broken blocks |
| NoSlowBreak | Ignore airborne and water mining penalties |
| NoEntityInteract | Pick the block behind entities |
| AirPlace | Try to place held blocks in empty air |

### 5. Inventory

| Control | Action |
|---|---|
| ChestStealer | Quick-move open chest contents into bag |
| AutoDeposit | Store matching stacks from backpack |
| ChestCleaner | Store common excess stone and dirt |
| InventoryCleaner | Merge partial stacks without dropping |
| Replenish | Refill the selected hotbar stack |
| InventoryTracker | Show recent item count changes |
| BetterInventory | Show space and durability in inventory |
| ItemScroller | Scroll up on a slot to quick-move it |
| SilentHotbar | Hide automatic hotbar selection changes |
| AutoFarm | Harvest mature crops and plant seeds |
| Extinguish | Put out nearby fire blocks |
| Nuker | Hold attack to mine around the target |
| BedBreaker | Hold attack to mine the nearest bed |
| BedDefender | Cover a nearby bed with held blocks |
| LiquidFiller | Fill nearby liquid sources with blocks |

### 6. Build + ESP

| Control | Action |
|---|---|
| Surround | Place held blocks around your feet |
| BlockIn | Enclose yourself with held blocks |
| BlockTrap | Place held blocks around an enemy |
| AutoTrap | Build a cage around a target |
| HoleFiller | Fill nearby single-block holes |
| AutoBuild | Extend a straight path in front of you |
| ESP | Outline nearby living entities |
| ItemESP | Outline dropped items |
| Tracers | Draw lines to nearby living entities |
| Nametags | Show names and health |
| ItemTags | Label dropped stacks |
| TrueSight | Reveal invisible living entities |
| MobOwners | Label pets with their owner |
| TNTTimer | Show primed TNT countdowns |
| Radar | North-up radar for nearby entities |

### 7. Effects

| Control | Action |
|---|---|
| Breadcrumbs | Draw a trail of recent positions |
| VoidESP | Mark nearby open drops into the void |
| HoleESP | Highlight nearby one-block shelters |
| BedPlates | Mark nearby beds |
| Trajectories | Preview a bow or thrown item's arc |
| DamageParticles | Show nearby damage numbers |
| JumpEffect | Spawn a particle ring on takeoff |
| HitFX | Burst of sparks on hits |
| Particles | Particle trail while walking |
| Wings | Particle wings behind you |
| BlockOutline | Highlight the selected block face |
| Crosshair | Draw a mint crosshair |
| PotionFX | Hide effect particles |
| AntiBlind | Suppress blindness and darkness fog |
| NoHurtCam | Disable damage tilt |

### 8. View + HUD

| Control | Action |
|---|---|
| NoFov | Keep the field of view constant |
| Aspect | Use a stretched 4:3 view |
| SmoothCamera | Smooth mouse motion |
| CameraClip | Allow third person through walls |
| NoSwing | Hide first person swings |
| Animations | Scale the held item down |
| HandDerp | Spin the held item |
| DankBobbing | Increase walk bobbing |
| Derp | Spin your view |
| BetterTitle | Move titles to local chat |
| BetterTab | Show latency on the player list |
| Notifier | Local join and leave notices |
| LogoffSpot | Mark last seen positions on disconnect |
| NameCollector | Show names seen this session |
| Debug | Show movement and world information |

### 9. Extras

| Control | Action |
|---|---|
| NameProtect | Hide your name in new chat and tab |
| TextFieldProtect | Mask text in input boxes |
| BetterChat | Timestamp incoming chat locally |
| NoInterpolation | Snap remote players to the latest location |
| SkinDerp | Animate your skin layers locally |
| Hats | Display your held item as a hat |
| CustomAmbience | Cool shadows and amber block lighting |
| ItemChams | Glint on held items |
| Chams | Mark entities behind walls |
| ProphuntESP | Highlight falling blocks and armor stands |
| MurderMystery | Flag players with swords or bows |
| NewChunks | Mark newly visited chunk centers |
| CombineMobs | Group overlapping labels by type |
| Tracking | Mark where the camera is pointing |
| FlagCheck | Notify on large position jumps |

### 10. Tools

| Control | Action |
|---|---|
| Reach | Extend local block targeting by 2 blocks |
| MiddleClickAction | Middle-click to throw a pearl |
| AutoCrafter | Quick-move crafting output |
| StrongholdFinder | Throw eyes from two different positions |
| Kick | Disconnect from multiplayer now |
| Notebot | Play nearby note blocks in survival |
| Timer | Run local ticks faster in private worlds |
| Clip | Step through a thin wall in solo creative |
| NoClip | Free movement in private creative |
| ClickTp | Middle-click to move in solo creative |
| Teleport | Move to the aimed block in solo creative |
| Phase | Pass obstacles walking in solo creative |
| FastUse | Repeat right-click actions more quickly |
| AntiExploit | Limit excessive text in incoming chat |
| AutoConfig | Remember visual toggles between worlds |

## New in v5

These are adaptations for 26.2. Server rules still apply. FakePlayer requires private creative mode. Building and inventory actions can use items.

| Control | Action |
|---|---|
| Triggerbot | Attack visible targets under your crosshair |
| HitSelect | Wait for target damage immunity to fade |
| HitFlick | Turn toward a nearby threat when hurt |
| WebAura | Place a held web at a nearby target |
| FakePlayer | Local practice target in solo creative |
| AutoExp | Use held XP bottles every five ticks |
| SmartOffhand | Shield or low-health totem from inventory |
| AutoClutch | Try placing a held block under a fall |
| AutoMine | Keep mining the block you started |
| HighwayBuilder | Build a three-wide road while moving |
| Blocker | Fill gaps around your feet |
| BlockBlocker | Cover adjacent obsidian with held blocks |
| AutoSneak | Keep crouch held |
| FastBow | Release a drawn bow at partial charge |
| KillEffect | Local burst when a tracked target dies |
| Glint | Add glint to item models |
| VisualRotations | Show player look directions |
| ChunkESP | Mark the borders of your chunk |
| SurroundESP | Show solid sides around other players |
| TimeChanger | Show daytime sky in the overworld |
| ChinaHat | Third-person conical hat outline |
| ViewModel | Shift the held item lower and right |
| FOV | Widen field of view by ten degrees |
| NoWeather | Hide rain and snow |
| Atmosphere | Violet sky tint |
| ESP2D | Draw player boxes in screen space |
| SkeletonESP | Simplified player stick figures |
| NoRender | Hide nonessential particles |
| CrystalTweaks | Smaller stationary crystals |
| Fog | Shorten render fog distance |
| InventoryHUD | Show backpack contents |
| TargetHUD | Show recent target health |
| Arraylist | List active module switches |
| BlockCounter | Count building blocks in inventory |
| Notifications | Show control changes |
| BreakProgress | Display mining progress |
| PopNotification | Show when someone uses a totem |
| PopChams | Outline totem users briefly |
| OldAnimations | Use a quicker swing animation |
| GlassHotbar | Translucent tinted hotbar |
| ModernStats | Health and food meter strips |
| SmoothChat | Animate incoming chat lines |
| Scoreboard | Hide the scoreboard sidebar |
| ClickGUISounds | Higher menu click tone |
| ShaderOutline | Outline living entities |
