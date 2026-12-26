package net.minecraft.client.gui;

import java.util.*;
import net.minecraft.client.*;
import net.minecraft.client.player.LocalPlayer;
import net.minecraft.client.gui.screens.inventory.AbstractContainerScreen;
import net.minecraft.client.gui.screens.DeathScreen;
import net.minecraft.core.*;
import net.minecraft.core.component.DataComponents;
import net.minecraft.core.particles.ParticleTypes;
import net.minecraft.network.chat.Component;
import net.minecraft.tags.*;
import net.minecraft.util.Mth;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.entity.*;
import net.minecraft.world.entity.ai.attributes.Attributes;
import net.minecraft.world.entity.item.*;
import net.minecraft.world.entity.monster.Enemy;
import net.minecraft.world.entity.player.Player;
import net.minecraft.world.entity.projectile.*;
import net.minecraft.world.inventory.*;
import net.minecraft.world.item.*;
import net.minecraft.world.item.component.ItemAttributeModifiers;
import net.minecraft.world.level.block.*;
import net.minecraft.world.phys.*;

public enum Classic {
   AutoClicker("Hold attack to repeat hits"), AutoWeapon("Select highest damage in hotbar"),
   AntiBot("Ignore players missing from tab"), Aimbot("Track a visible target while attacking"),
   TargetLock("Stay on one target until out of range"), Criticals("Hop before automated melee hits"),
   KeepSprint("Resume sprint after attacking"), SuperKnockback("Sprint into melee hits"),
   NoMissCooldown("Remove the delay after missing"), Hitbox("Widen the target pick area slightly"),
   Velocity("Reduce incoming knockback locally"), ProjectilePuncher("Hit nearby incoming fireballs"),
   TargetStrafe("Circle nearby targets while attacking"), AutoDodge("Sidestep incoming projectiles"),
   MultiActions("Allow mining while using items"),

   AirJump("Jump again in midair"), HighJump("Increase jump height"), LongJump("Leap forward on takeoff"),
   Speed("Faster horizontal motion"), Strafe("Preserve speed while turning"), Step("Step up full blocks"),
   ReverseStep("Drop faster off edges"), NoSlow("Keep moving while using items"),
   NoPush("Resist entity collisions"), Eagle("Crouch at edges"), Twerk("Pulse crouch"),
   InventoryMove("Move with a container open"), AvoidHazards("Stop before lava, fire or cactus"),
   BlockBounce("Bounce on landing"), Anchor("Center yourself above holes"),

   AntiVoid("Brake when falling toward the void"), NoFall("Slow long falls locally"),
   Freeze("Hold position locally"), VehicleBoost("Accelerate while riding forward"),
   EntityControl("Steer your mount using direction keys"), VehicleControl("Use jump and sneak for altitude"),
   BlockWalk("Stand on non-solid blocks"), AntiAFK("Jump periodically when idle"),
   AntiHunger("Conserve hunger by walking"), AutoRespawn("Respawn automatically after death"),
   AutoLeave("Disconnect online at two hearts"), AutoDisable("Reset Classic on world change"),
   GUICloser("Close empty chests"), QuickPerspectiveSwap("Switch first and rear view"),
   FreeLook("Look around without rotating your player"),

   SmartEat("Eat safe food at seven hunger bars"), AutoBuff("Drink a healing potion at low health"),
   AutoBow("Draw and fire a held bow at enemies"), ProjectileAimbot("Lead bow and throwable shots"),
   AutoShoot("Throw held snowballs or eggs at enemies"), AutoFish("Cast, reel on bites and recast"),
   AutoRod("Hook nearby enemies with a fishing rod"), EasyPearl("Throw a hotbar pearl once"),
   AutoPearl("Aim a pearl at the last safe landing"), FastExp("Hold use to throw XP bottles rapidly"),
   FastPlace("Shorter delay between placed blocks"), FastBreak("Skip the delay between broken blocks"),
   NoSlowBreak("Ignore airborne and water mining penalties"), NoEntityInteract("Pick the block behind entities"),
   AirPlace("Try to place held blocks in empty air"),

   ChestStealer("Quick-move open chest contents into bag"), AutoDeposit("Store matching stacks from backpack"),
   ChestCleaner("Store common excess stone and dirt"), InventoryCleaner("Merge partial stacks without dropping"),
   Replenish("Refill the selected hotbar stack"), InventoryTracker("Show recent item count changes"),
   BetterInventory("Show space and durability in inventory"), ItemScroller("Scroll up on a slot to quick-move it"),
   SilentHotbar("Hide automatic hotbar selection changes"), AutoFarm("Harvest mature crops and plant seeds"),
   Extinguish("Put out nearby fire blocks"), Nuker("Hold attack to mine around the target"),
   BedBreaker("Hold attack to mine the nearest bed"), BedDefender("Cover a nearby bed with held blocks"),
   LiquidFiller("Fill nearby liquid sources with blocks"),

   Surround("Place held blocks around your feet"), BlockIn("Enclose yourself with held blocks"),
   BlockTrap("Place held blocks around an enemy"), AutoTrap("Build a cage around a target"),
   HoleFiller("Fill nearby single-block holes"), AutoBuild("Extend a straight path in front of you"),
   ESP("Outline nearby living entities"), ItemESP("Outline dropped items"),
   Tracers("Draw lines to nearby living entities"), Nametags("Show names and health"),
   ItemTags("Label dropped stacks"), TrueSight("Reveal invisible living entities"),
   MobOwners("Label pets with their owner"), TNTTimer("Show primed TNT countdowns"),
   Radar("North-up radar for nearby entities"),

   Breadcrumbs("Draw a trail of recent positions"), VoidESP("Mark nearby open drops into the void"),
   HoleESP("Highlight nearby one-block shelters"), BedPlates("Mark nearby beds"),
   Trajectories("Preview a bow or thrown item's arc"), DamageParticles("Show nearby damage numbers"),
   JumpEffect("Spawn a particle ring on takeoff"), HitFX("Burst of sparks on hits"),
   Particles("Particle trail while walking"), Wings("Particle wings behind you"),
   BlockOutline("Highlight the selected block face"), Crosshair("Draw a mint crosshair"),
   PotionFX("Hide effect particles"), AntiBlind("Suppress blindness and darkness fog"),
   NoHurtCam("Disable damage tilt"),

   NoFov("Keep the field of view constant"), Aspect("Use a stretched 4:3 view"),
   SmoothCamera("Smooth mouse motion"), CameraClip("Allow third person through walls"),
   NoSwing("Hide first person swings"), Animations("Scale the held item down"),
   HandDerp("Spin the held item"), DankBobbing("Increase walk bobbing"),
   Derp("Spin your view"), BetterTitle("Move titles to local chat"),
   BetterTab("Show latency on the player list"), Notifier("Local join and leave notices"),
   LogoffSpot("Mark last seen positions on disconnect"), NameCollector("Show names seen this session"),
   Debug("Show movement and world information"),

   NameProtect("Hide your name in new chat and tab"), TextFieldProtect("Mask text in input boxes"),
   BetterChat("Timestamp incoming chat locally"), NoInterpolation("Snap remote players to the latest location"),
   SkinDerp("Animate your skin layers locally"), Hats("Display your held item as a hat"),
   CustomAmbience("Cool shadows and amber block lighting"), ItemChams("Glint on held items"),
   Chams("Mark entities behind walls"), ProphuntESP("Highlight falling blocks and armor stands"),
   MurderMystery("Flag players with swords or bows"), NewChunks("Mark newly visited chunk centers"),
   CombineMobs("Group overlapping labels by type"), Tracking("Mark where the camera is pointing"),
   FlagCheck("Notify on large position jumps"),

   Reach("Extend local block targeting by 2 blocks"), MiddleClickAction("Middle-click to throw a pearl"),
   AutoCrafter("Quick-move crafting output"), StrongholdFinder("Throw eyes from two different positions"),
   Kick("Disconnect from multiplayer now"), Notebot("Play nearby note blocks in survival"),
   Timer("Run local ticks faster in private worlds"), Clip("Step through a thin wall in solo creative"),
   NoClip("Free movement in private creative"), ClickTp("Middle-click to move in solo creative"),
   Teleport("Move to the aimed block in solo creative"), Phase("Pass obstacles walking in solo creative"),
   FastUse("Repeat right-click actions more quickly"), AntiExploit("Limit excessive text in incoming chat"),
   AutoConfig("Remember visual toggles between worlds"),
   Triggerbot("Attack visible targets under your crosshair"),
   HitSelect("Wait for target damage immunity to fade"),
   HitFlick("Turn toward a nearby threat when hurt"),
   WebAura("Place a held web at a nearby target"),
   FakePlayer("Local practice target in solo creative"),
   AutoExp("Use held XP bottles every five ticks"),
   SmartOffhand("Shield or low-health totem from inventory"),
   AutoClutch("Try placing a held block under a fall"),
   AutoMine("Keep mining the block you started"),
   HighwayBuilder("Build a three-wide road while moving"),
   Blocker("Fill gaps around your feet"),
   BlockBlocker("Cover adjacent obsidian with held blocks"),
   AutoSneak("Keep crouch held"),
   FastBow("Release a drawn bow at partial charge"),
   KillEffect("Local burst when a tracked target dies"),
   Glint("Add glint to item models"),
   VisualRotations("Show player look directions"),
   ChunkESP("Mark the borders of your chunk"),
   SurroundESP("Show solid sides around other players"),
   TimeChanger("Show daytime sky in the overworld"),
   ChinaHat("Third-person conical hat outline"),
   ViewModel("Shift the held item lower and right"),
   FOV("Widen field of view by ten degrees"),
   NoWeather("Hide rain and snow"),
   Atmosphere("Violet sky tint"),
   ESP2D("Draw player boxes in screen space"),
   SkeletonESP("Simplified player stick figures"),
   NoRender("Hide nonessential particles"),
   CrystalTweaks("Smaller stationary crystals"),
   Fog("Shorten render fog distance"),
   InventoryHUD("Show backpack contents"),
   TargetHUD("Show recent target health"),
   Arraylist("List active module switches"),
   BlockCounter("Count building blocks in inventory"),
   Notifications("Show control changes"),
   BreakProgress("Display mining progress"),
   PopNotification("Show when someone uses a totem"),
   PopChams("Outline totem users briefly"),
   OldAnimations("Use a quicker swing animation"),
   GlassHotbar("Translucent tinted hotbar"),
   ModernStats("Health and food meter strips"),
   SmoothChat("Animate incoming chat lines"),
   Scoreboard("Hide the scoreboard sidebar"),
   ClickGUISounds("Higher menu click tone"),
   ShaderOutline("Outline living entities");

   static final String[] groups={"Combat","Movement","Travel","Items","Inventory","Build + ESP","Effects","View + HUD","Extras","Tools","Actions","World","HUD"};
   static final Classic[] all=values();
   final String hint;
   public boolean on;
   int key;
   Classic(String hint){this.hint=hint;}
   private static LivingEntity lock;
   private static int tick, useDelay, oldSlot=-1, autoSlot=-1, heldSlot=-1, chestCursor;
   private static ItemStack previous=ItemStack.EMPTY;
   private static BlockPos lastSafe, mining;
   private static Vec3 lastPos,eyeStart,rayStart,rayDir;
   private static int eyeId=-1,noteIndex;
   private static String estimate="";
   private static final Set<Long> explored=new HashSet<>();
   private static final List<BlockPos> notes=new ArrayList<>();
   private static boolean ground, jump, eating;
   public static float yaw,pitch;
   static final InteractionHand MAIN=InteractionHand.MAIN_HAND;
   private static final Map<UUID,String> names=new LinkedHashMap<>();
   private static final Map<UUID,Vec3> seen=new HashMap<>();
   private static final Map<UUID,String> online=new HashMap<>();
   private static final Map<Integer,Float> health=new HashMap<>();
   private static final ArrayDeque<Vec3> trail=new ArrayDeque<>();
   private record Mark(Vec3 pos,String text,int color,int end){}
   private static final List<Mark> marks=new ArrayList<>(),terrain=new ArrayList<>();
   private static final int MINT=0xff67f5c6, GOLD=0xffffc26b, RED=0xffff787e;
   private static int count=-1, change, changeTime;
   static void clear(){
      dummy=null;focused=null;minePos=null;lastPop=lastDeath=-1;popUntil=flashUntil=lastUse=focusUntil=previousHurt=0;
      boolean reset=AutoDisable.on;
      for(var mod:all)if(mod!=AutoDisable&&mod!=AutoConfig&&(reset||!AutoConfig.on||!mod.visual()))mod.on=false;
      explored.clear();notes.clear();eyeStart=rayStart=rayDir=null;eyeId=-1;estimate="";
      names.clear();seen.clear();online.clear();health.clear();trail.clear();marks.clear();terrain.clear();
      lock=null;lastPos=null;lastSafe=mining=null;ground=jump=eating=false;tick=useDelay=chestCursor=changeTime=0;
      heldSlot=oldSlot=autoSlot=count=-1;previous=ItemStack.EMPTY;yaw=pitch=0;
   }
   boolean visual(){return ordinal()>=ESP.ordinal()&&ordinal()<Reach.ordinal()&&this!=Derp&&this!=TextFieldProtect&&this!=FreeLook;}
   public static boolean solo(Minecraft mc){return mc.player!=null&&mc.level!=null&&mc.player.isCreative()&&DebrisOverlay.privateGame(mc);}
   private static void moveTo(Minecraft mc,Vec3 pos){
      var p=mc.player;
      if(solo(mc)&&mc.level.hasChunkAt(BlockPos.containing(pos))&&mc.level.noCollision(p,p.getBoundingBox().move(pos.subtract(p.position())))){
         p.setPos(pos);p.setDeltaMovement(Vec3.ZERO);p.fallDistance=0;
      }
   }
   private static void teleport(Minecraft mc){
      if(!solo(mc))return;
      var hit=mc.player.pick(24,1,false);
      if(hit instanceof BlockHitResult b&&hit.getType()==HitResult.Type.BLOCK)
         moveTo(mc,Vec3.atBottomCenterOf(b.getBlockPos().relative(b.getDirection())));
   }
   public static boolean middle(Minecraft mc){
      if(ClickTp.on&&solo(mc)){teleport(mc);return true;}
      if(MiddleClickAction.on&&mc.gameMode!=null&&mc.player!=null){pearl(mc,null);return true;}
      return false;
   }
   void toggle(Minecraft mc){
      if(this==Kick){if(mc.level!=null&&!mc.isLocalServer())mc.disconnectFromWorld(Component.literal("Disconnected"));return;}
      if(this==Teleport){teleport(mc);return;}
      if(this==Clip){if(solo(mc))moveTo(mc,mc.player.position().add(mc.player.getDirection().getUnitVec3().scale(2)));return;}
      if((this==NoClip||this==Phase||this==ClickTp)&&!solo(mc))return;
      if(this==Timer&&!DebrisOverlay.privateGame(mc))return;
      if(this==AutoConfig)AutoDisable.on=false;
      if(this==AutoDisable)AutoConfig.on=false;
      if(this==QuickPerspectiveSwap){
         mc.options.setCameraType(mc.options.getCameraType().isFirstPerson()?CameraType.THIRD_PERSON_BACK:CameraType.FIRST_PERSON);
         return;
      }
      if(this==EasyPearl){if(mc.player!=null&&mc.gameMode!=null)pearl(mc,null);return;}
      on=!on;if(Notifications.on)notice(name()+(on?" enabled":" disabled"));
      if(this==FreeLook)yaw=pitch=0;
      if(this==ChestStealer&&on)AutoDeposit.on=ChestCleaner.on=false;
      if((this==AutoDeposit||this==ChestCleaner)&&on)ChestStealer.on=false;
      if(this==AntiHunger&&on)DebrisOverlay.autoSprint=false;
      if(this==Breadcrumbs)trail.clear();
      if(this==TargetLock)lock=null;
      if(this==SilentHotbar)oldSlot=-1;
   }
   public static int visibleSlot(int actual){return SilentHotbar.on&&actual==autoSlot&&oldSlot>=0?oldSlot:actual;}
   public static void select(Player p,int slot){
      int current=p.getInventory().getSelectedSlot();
      if(current==slot)return;
      if(current!=autoSlot||oldSlot<0)oldSlot=current;
      autoSlot=slot;p.getInventory().setSelectedSlot(slot);
   }
   public static boolean valid(Minecraft mc,LivingEntity e){
      return !AntiBot.on||!(e instanceof Player)||mc.getConnection()==null||mc.getConnection().getPlayerInfo(e.getUUID())!=null;
   }
   private static LivingEntity target(Minecraft mc,boolean players,double range){
      var p=mc.player;LivingEntity best=null;double score=range*range;
      for(var e:mc.level.getEntitiesOfClass(LivingEntity.class,p.getBoundingBox().inflate(range))){
         if(e==p||!e.isAlive()||e.isSpectator()||!e.isAttackable()||p.isAlliedTo(e)||!valid(mc,e))continue;
         if(!(e instanceof Enemy)&&!(players&&e instanceof Player other&&!other.isCreative()))continue;
         double d=p.distanceToSqr(e);
         if(d>range*range||!p.hasLineOfSight(e))continue;
         if(TargetLock.on&&lock==e)return e;
         if(d<score){best=e;score=d;}
      }
      return best;
   }
   public static void weapon(Player p){
      if(!AutoWeapon.on)return;
      var inv=p.getInventory();int best=inv.getSelectedSlot();double max=0;
      for(int i=0;i<9;i++){
         var it=inv.getItem(i);
         double dmg=it.getOrDefault(DataComponents.ATTRIBUTE_MODIFIERS,ItemAttributeModifiers.EMPTY)
            .compute(Attributes.ATTACK_DAMAGE,1,EquipmentSlot.MAINHAND);
         if(dmg>max){best=i;max=dmg;}
      }
      if(max>1)select(p,best);
   }
   public static boolean ready(LocalPlayer p){
      weapon(p);
      if(SuperKnockback.on)p.setSprinting(true);
      if(Criticals.on&&!p.isInWater()&&!p.getAbilities().flying&&!p.isPassenger()&&!DebrisOverlay.flight){
         if(p.onGround())p.setDeltaMovement(p.getDeltaMovement().with(Direction.Axis.Y,.42));
         if(p.getDeltaMovement().y>=0)return false;
         p.setSprinting(false);
      }
      return true;
   }
   private static void aim(Player p,Vec3 point){
      Vec3 v=point.subtract(p.getEyePosition());
      p.setYRot((float)Math.toDegrees(Math.atan2(-v.x,v.z)));
      p.setXRot((float)-Math.toDegrees(Math.atan2(v.y,v.horizontalDistance())));
   }
   private static void combat(Minecraft mc,boolean players){
      var p=mc.player;var stack=p.getMainHandItem();boolean down=mc.options.keyAttack.isDown();
      if(down&&mc.hitResult instanceof EntityHitResult hit&&hit.getEntity() instanceof LivingEntity e&&valid(mc,e)){
         weapon(p);
         if(AutoClicker.on&&tick%3==0&&!p.isUsingItem()&&e.isAlive()&&!p.isAlliedTo(e)
            &&p.isWithinEntityInteractionRange(e,0)&&p.hasLineOfSight(e)&&ready(p)){
            mc.gameMode.attack(p,e);p.swing(MAIN);
         }
      }
      if(ProjectilePuncher.on||AutoDodge.on)for(var shot:mc.level.getEntitiesOfClass(Projectile.class,p.getBoundingBox().inflate(5))){
         if(shot.getOwner()==p||shot.getDeltaMovement().dot(p.position().subtract(shot.position()))<=0)continue;
         if(ProjectilePuncher.on&&shot.isAttackable()&&p.isWithinEntityInteractionRange(shot,0)&&p.hasLineOfSight(shot)){
            mc.gameMode.attack(p,shot);p.swing(MAIN);break;
         }
         if(AutoDodge.on&&p.onGround()){
            Vec3 v=shot.getDeltaMovement().cross(new Vec3(0,1,0)).normalize().scale(.4);
            if(mc.level.noCollision(p,p.getBoundingBox().move(v)))p.setDeltaMovement(v);
         }
      }
      if(!Aimbot.on&&!TargetLock.on&&!AutoBow.on&&!AutoShoot.on&&!AutoRod.on&&!ProjectileAimbot.on&&!TargetStrafe.on&&!BlockTrap.on&&!AutoTrap.on)return;
      lock=target(mc,players,AutoBow.on||ProjectileAimbot.on||AutoShoot.on?30:6);
      if(lock==null)return;
      if((Aimbot.on||TargetLock.on)&&down)aim(p,lock.getEyePosition());
      if(TargetStrafe.on&&down&&p.onGround()){
         var v=p.position().subtract(lock.position()).normalize().cross(new Vec3(0,1,0)).scale(.24);
         p.setDeltaMovement(v.x,0,v.z);
      }
      boolean bow=stack.is(Items.BOW),ball=stack.is(Items.SNOWBALL)||stack.is(Items.EGG);
      if(bow&&AutoBow.on||ball&&AutoShoot.on||ProjectileAimbot.on&&(bow||ball||stack.is(Items.TRIDENT))&&mc.options.keyUse.isDown()){
         double t=p.distanceTo(lock)/(bow?3:1.5);
         aim(p,lock.getEyePosition().add(lock.getDeltaMovement().scale(t)).add(0,(bow?.025:.015)*t*t-.2,0));
         if(bow&&AutoBow.on&&p.isUsingItem()&&p.getTicksUsingItem()>=20)mc.gameMode.releaseUsingItem(p);
         else if(!p.isUsingItem()&&useDelay==0&&(AutoBow.on&&bow||AutoShoot.on&&ball)){
            mc.gameMode.useItem(p,MAIN);useDelay=5;
         }
      }
      if(AutoRod.on&&stack.is(Items.FISHING_ROD)&&useDelay==0){
         aim(p,lock.getEyePosition());mc.gameMode.useItem(p,MAIN);useDelay=16;
      }
   }

   public static boolean holding(LocalPlayer p){
      return eating&&(SmartEat.on||AutoBuff.on)||AutoBow.on&&lock!=null&&lock.isAlive()&&p.getUseItem().is(Items.BOW);
   }
   private static void pearl(Minecraft mc,Vec3 point){
      var p=mc.player;var inv=p.getInventory();int orig=inv.getSelectedSlot();
      for(int i=0;i<9;i++)if(inv.getItem(i).is(Items.ENDER_PEARL)){
         if(point!=null)aim(p,point);
         inv.setSelectedSlot(i);mc.gameMode.useItem(p,MAIN);inv.setSelectedSlot(orig);useDelay=30;return;
      }
   }
   private static void items(Minecraft mc){
      var p=mc.player;var inv=p.getInventory();var hand=p.getMainHandItem();
      if(!p.isUsingItem())eating=false;
      if(useDelay>0||p.isUsingItem()||mc.options.keyUse.isDown())return;
      if(AutoFish.on&&hand.is(Items.FISHING_ROD)&&(p.fishing==null||p.fishing.carbonBite())){
         mc.gameMode.useItem(p,MAIN);useDelay=18;return;
      }
      if(AutoPearl.on&&lastSafe!=null&&p.fallDistance>5&&p.getY()<lastSafe.getY()-4){
         pearl(mc,Vec3.atCenterOf(lastSafe).add(0,1,0));return;
      }
      if(SmartEat.on||AutoBuff.on)for(int i=0;i<9;i++){
         var stack=inv.getItem(i);
         var potion=stack.get(DataComponents.POTION_CONTENTS);
         boolean heal=AutoBuff.on&&p.getHealth()<=10&&stack.is(Items.POTION)&&potion!=null&&
            (potion.is(net.minecraft.world.item.alchemy.Potions.HEALING)||potion.is(net.minecraft.world.item.alchemy.Potions.STRONG_HEALING));
         if(heal||SmartEat.on&&p.getFoodData().getFoodLevel()<=14&&
               (stack.is(Items.BREAD)||stack.is(Items.COOKED_BEEF)||stack.is(Items.COOKED_CHICKEN)||stack.is(Items.APPLE)
               ||stack.is(Items.COOKED_PORKCHOP)||stack.is(Items.GOLDEN_CARROT)||stack.is(Items.BAKED_POTATO))){
            select(p,i);eating=mc.gameMode.useItem(p,MAIN).consumesAction();useDelay=12;return;
         }
      }
   }
   private static void click(Minecraft mc,int slot,int button,ContainerInput kind){
      mc.gameMode.handleContainerInput(mc.player.containerMenu.containerId,slot,button,kind,mc.player);
   }
   private static void inventory(Minecraft mc){
      var p=mc.player;var inv=p.getInventory();var menu=p.containerMenu;
      if(InventoryTracker.on){
         int total=0;for(int i=0;i<36;i++)total+=inv.getItem(i).getCount();
         if(count>=0&&total!=count){change=total-count;changeTime=tick+45;}count=total;
      }
      if(!menu.getCarried().isEmpty())return;
      if(AutoCrafter.on&&menu instanceof AbstractCraftingMenu craft&&mc.gui.screen() instanceof AbstractContainerScreen<?> &&tick%5==0&&craft.getResultSlot().hasItem()){
         click(mc,craft.getResultSlot().index,0,ContainerInput.QUICK_MOVE);return;
      }
      if(menu instanceof ChestMenu chest&&tick%3==0){
         int n=chest.getRowCount()*9;
         if(GUICloser.on&&chest.getContainer().isEmpty()){p.closeContainer();return;}
         if(!ChestStealer.on&&!ChestCleaner.on&&!AutoDeposit.on)return;
         int size=ChestStealer.on?n:27;
         for(int j=0;j<size;j++){
            int slot=chestCursor++%size+(ChestStealer.on?0:n);
            var it=menu.getSlot(slot).getItem();if(it.isEmpty())continue;
            boolean move=ChestStealer.on||ChestCleaner.on&&(it.is(Items.COBBLESTONE)||it.is(Items.DIRT)||it.is(Items.COBBLED_DEEPSLATE));
            if(AutoDeposit.on)for(int k=0;k<n;k++)if(ItemStack.isSameItemSameComponents(it,menu.getSlot(k).getItem())){move=true;break;}
            if(move){click(mc,slot,0,ContainerInput.QUICK_MOVE);break;}
         }
      }
      if(menu!=p.inventoryMenu||mc.gui.screen()!=null||p.isUsingItem())return;
      int slot=inv.getSelectedSlot();var held=inv.getItem(slot);
      if(Replenish.on&&slot==heldSlot&&held.isEmpty()&&previous.isStackable()){
         for(int i=9;i<36;i++)if(ItemStack.isSameItemSameComponents(previous,inv.getItem(i))){
            click(mc,i,slot,ContainerInput.SWAP);break;
         }
      }
      if(Replenish.on){heldSlot=slot;previous=held.copy();}
      if(InventoryCleaner.on&&tick%10==0)for(int i=9;i<36;i++){
         var a=inv.getItem(i);if(a.isEmpty()||a.getCount()>=a.getMaxStackSize())continue;
         for(int j=i+1;j<36;j++)if(ItemStack.isSameItemSameComponents(a,inv.getItem(j))&&inv.getItem(j).getCount()<a.getMaxStackSize()){
            for(int k:new int[]{j,i,j}){
               click(mc,k,0,ContainerInput.PICKUP);
               if(menu.getCarried().isEmpty())break;
            }
            return;
         }
      }
   }
   private static boolean hole(Minecraft mc,BlockPos b){
      if(!mc.level.getBlockState(b).isAir()||!mc.level.getBlockState(b.above()).isAir()||!mc.level.getBlockState(b.below()).isSolid())return false;
      for(Direction d:Direction.Plane.HORIZONTAL)if(!mc.level.getBlockState(b.relative(d)).isSolid())return false;
      return true;
   }
   private static boolean place(Minecraft mc,BlockPos b){
      var p=mc.player;var w=mc.level;
      if(!w.getBlockState(b).canBeReplaced()||!w.hasChunkAt(b))return false;
      for(var d:Direction.values()){
         var base=b.relative(d);
         if(!w.getBlockState(base).isSolid()||w.getBlockEntity(base)!=null)continue;
         Vec3 v=Vec3.atCenterOf(b).add(d.getUnitVec3().scale(.5));
         if(v.distanceTo(p.getEyePosition())>p.blockInteractionRange())continue;
         if(mc.gameMode.useItemOn(p,MAIN,new BlockHitResult(v,d.getOpposite(),base,false)).consumesAction()){
            p.swing(MAIN);return true;
         }
      }
      return false;
   }
   private static void build(Minecraft mc){
      var p=mc.player;var w=mc.level;var hand=p.getMainHandItem();var pos=p.blockPosition();
      boolean blocks=hand.getItem() instanceof BlockItem;
      boolean breaking=(Nuker.on||BedBreaker.on)&&mc.options.keyAttack.isDown();
      if(!breaking)mining=null;
      if(!breaking&&tick%4!=0)return;
      if(blocks&&AirPlace.on&&mc.options.keyUse.isDown()&&mc.hitResult!=null&&mc.hitResult.getType()==HitResult.Type.MISS){
         BlockPos b=BlockPos.containing(p.getEyePosition().add(p.getLookAngle().scale(2.5)));
         mc.gameMode.useItemOn(p,MAIN,new BlockHitResult(Vec3.atCenterOf(b),Direction.UP,b,false));return;
      }
      if(blocks&&(Surround.on||BlockIn.on||lock!=null&&(BlockTrap.on||AutoTrap.on))){
         boolean trap=lock!=null&&(BlockTrap.on||AutoTrap.on);
         var base=trap?lock.blockPosition():pos;boolean roof=trap?AutoTrap.on:BlockIn.on;
         for(int i=0;i<=(roof?2:0);i++)for(var d:Direction.Plane.HORIZONTAL)
            if(place(mc,base.above(i).relative(d)))return;
         if(roof&&place(mc,base.above(2)))return;
      }
      if(blocks&&AutoBuild.on)for(int i=1;i<=4;i++)if(place(mc,pos.below().relative(p.getDirection(),i)))return;
      if(!breaking&&!AutoFarm.on&&!Extinguish.on&&!(blocks&&(BedDefender.on||LiquidFiller.on||HoleFiller.on)))return;
      BlockPos center=breaking&&Nuker.on&&!BedBreaker.on&&mc.hitResult instanceof BlockHitResult hit&&hit.getType()==HitResult.Type.BLOCK?hit.getBlockPos():pos;
      int r=breaking&&Nuker.on&&!BedBreaker.on?1:3;
      for(var b:BlockPos.withinManhattan(center,r,r,r)){
         if(Vec3.atCenterOf(b).distanceTo(p.getEyePosition())>p.blockInteractionRange())continue;
         var s=w.getBlockState(b);
         if(breaking&&!mc.gameMode.isDestroying()&&mining!=null)mining=null;
         if(breaking&&!s.isAir()&&s.getDestroySpeed(w,b)>=0&&
              (BedBreaker.on?s.getBlock() instanceof BedBlock:b.getY()>=pos.getY()&&w.getBlockEntity(b)==null&&s.getFluidState().isEmpty())){
            if(!b.equals(mining)){mining=b.immutable();mc.gameMode.startDestroyBlock(mining,Direction.UP);}
            else mc.gameMode.continueDestroyBlock(mining,Direction.UP);
            p.swing(MAIN);return;
         }
         if(Extinguish.on&&s.getBlock() instanceof BaseFireBlock||AutoFarm.on&&s.getBlock() instanceof CropBlock crop&&crop.isMaxAge(s)){
            mc.gameMode.startDestroyBlock(b.immutable(),Direction.UP);return;
         }
         if(!blocks)continue;
         if(AutoFarm.on&&hand.getItem() instanceof BlockItem bi&&bi.getBlock() instanceof CropBlock&&s.isAir()&&w.getBlockState(b.below()).is(Blocks.FARMLAND)){
            var soil=b.below();mc.gameMode.useItemOn(p,MAIN,new BlockHitResult(Vec3.atCenterOf(soil).add(0,.5,0),Direction.UP,soil,false));return;
         }
         if(BedDefender.on&&s.getBlock() instanceof BedBlock){
            for(var d:Direction.values())if(d!=Direction.DOWN&&place(mc,b.relative(d)))return;
         }
         if((LiquidFiller.on&&s.getFluidState().isSource()||HoleFiller.on&&hole(mc,b))&&place(mc,b.immutable()))return;
      }
   }

   public static boolean sneak(){
      var mc=Minecraft.getInstance();var p=mc.player;
      if(p==null||mc.level==null)return false;
      return Twerk.on&&tick%8<4||Eagle.on&&p.onGround()&&mc.level.noCollision(p,p.getBoundingBox().deflate(.28,0,.28).move(p.getDeltaMovement().scale(2)).move(0,-.2,0));
   }
   private static boolean hazard(Minecraft mc,BlockPos b){
      var s=mc.level.getBlockState(b);
      return s.is(Blocks.LAVA)||s.is(Blocks.CACTUS)||s.is(Blocks.MAGMA_BLOCK)||s.is(Blocks.COBWEB)
         ||s.getBlock() instanceof BaseFireBlock||s.is(Blocks.SWEET_BERRY_BUSH)||s.is(Blocks.POWDER_SNOW);
   }
   private static boolean voidBelow(Minecraft mc,BlockPos b){
      if(!mc.level.hasChunkAt(b))return false;
      for(int y=b.getY();y>=mc.level.getMinY();y--)if(!mc.level.getBlockState(new BlockPos(b.getX(),y,b.getZ())).isAir())return false;
      return true;
   }
   public static boolean travel(LocalPlayer p,Vec3 input){
      var mc=Minecraft.getInstance();
      if(p.isSpectator()||p.isPassenger()||DebrisOverlay.camera!=null||mc.level==null)return false;
      var pos=p.blockPosition();var v=p.getDeltaMovement();boolean jumping=mc.options.keyJump.isDown();
      boolean takingOff=ground&&v.y>.25;
      if((NoClip.on||Phase.on)&&solo(mc)){
         Vec3 d=new Vec3(input.x,NoClip.on?(jumping?1:0)-(mc.options.keyShift.isDown()?1:0):0,input.z)
            .normalize().yRot((float)-Math.toRadians(p.getYRot())).scale(.31);
         if(NoClip.on||!mc.level.noCollision(p,p.getBoundingBox().move(d))){
            p.setPos(p.position().add(d));p.setDeltaMovement(Vec3.ZERO);p.fallDistance=0;return true;
         }
      }
      if(Freeze.on||AntiVoid.on&&v.y<0&&p.fallDistance>2&&voidBelow(mc,pos)){
         p.setDeltaMovement(Vec3.ZERO);return true;
      }
      if(AirJump.on&&jumping&&!jump&&!p.onGround()){p.setDeltaMovement(v.x,.42,v.z);takingOff=true;}
      jump=jumping;
      Vec3 dir=new Vec3(input.x,0,input.z).normalize().yRot((float)-Math.toRadians(p.getYRot()));
      v=p.getDeltaMovement();
      if(takingOff&&HighJump.on)v=new Vec3(v.x,.72,v.z);
      if(takingOff&&LongJump.on)v=v.add(dir.scale(.68));
      if(Speed.on||Strafe.on){
         double speed=Speed.on?.38:Math.min(.65,v.horizontalDistance());
         if(dir.lengthSqr()>.1&&speed>.08)v=new Vec3(dir.x*speed,v.y,dir.z*speed);
      }
      if(ReverseStep.on&&!p.onGround()&&v.y<0&&p.fallDistance<2&&!p.isInWater())v=new Vec3(v.x,-.68,v.z);
      if(NoFall.on&&v.y<-.28){v=new Vec3(v.x,-.18,v.z);p.fallDistance=0;}
      if(BlockBounce.on&&p.onGround()&&!ground&&!p.isShiftKeyDown())v=new Vec3(v.x,.59,v.z);
      if(AntiAFK.on&&tick%300==0&&p.onGround()&&dir.lengthSqr()==0)v=new Vec3(0,.42,0);
      if(Anchor.on&&v.y<0&&hole(mc,pos.below()))v=new Vec3((pos.getX()+.5-p.getX())*.4,v.y,(pos.getZ()+.5-p.getZ())*.4);
      if(BlockWalk.on&&!p.isShiftKeyDown()&&v.y<0){
         var b=BlockPos.containing(p.getX(),p.getY()-.05,p.getZ());var s=mc.level.getBlockState(b);
         if(!s.isAir()&&s.getCollisionShape(mc.level,b).isEmpty()&&p.getY()>=b.getY()+.91)v=new Vec3(v.x,0,v.z);
      }
      if(AvoidHazards.on){
         var b=BlockPos.containing(p.position().add(dir.scale(.65)).add(v.x,0,v.z));
         if(hazard(mc,b)||hazard(mc,b.below())){
            p.setDeltaMovement(0,v.y,0);return true;
         }
      }
      p.setDeltaMovement(v);return false;
   }
   private static void ride(Minecraft mc){
      var p=mc.player;var e=p.getVehicle();if(e==null)return;
      var o=mc.options;var v=e.getDeltaMovement();
      var d=new Vec3((o.keyLeft.isDown()?1:0)-(o.keyRight.isDown()?1:0),0,(o.keyUp.isDown()?1:0)-(o.keyDown.isDown()?1:0))
         .normalize().yRot((float)-Math.toRadians(p.getYRot()));
      if(EntityControl.on||VehicleBoost.on&&o.keyUp.isDown()){
         double speed=VehicleBoost.on?.72:.34;v=new Vec3(d.x*speed,v.y,d.z*speed);
         if(EntityControl.on)e.setYRot(p.getYRot());
      }
      if(VehicleControl.on)v=new Vec3(v.x,o.keyJump.isDown()?.32:o.keyShift.isDown()?-.32:0,v.z);
      e.setDeltaMovement(v);
   }
   private static void social(Minecraft mc){
      if(mc.getConnection()==null||tick%10!=0||!Notifier.on&&!NameCollector.on&&!LogoffSpot.on)return;
      Map<UUID,String> now=new HashMap<>();
      for(var info:mc.getConnection().getOnlinePlayers()){
         var profile=info.getProfile();var id=profile.id();now.put(id,profile.name());
         if(Notifier.on&&!online.isEmpty()&&!online.containsKey(id))mc.gui.hud.getChat().addClientSystemMessage(Component.literal("+ "+profile.name()));
      }
      for(var p:mc.level.players()){
         if(NameCollector.on)names.put(p.getUUID(),p.getName().getString());
         if(LogoffSpot.on)seen.put(p.getUUID(),p.position());
      }
      for(var id:online.keySet())if(!now.containsKey(id)){
         if(Notifier.on)mc.gui.hud.getChat().addClientSystemMessage(Component.literal("- "+online.get(id)));
         if(LogoffSpot.on&&seen.containsKey(id))marks.add(new Mark(seen.remove(id),online.get(id)+" left",GOLD,tick+1200));
      }
      online.clear();online.putAll(now);
   }
   private static void effects(Minecraft mc){
      var p=mc.player;var pos=p.position();
      if(Breadcrumbs.on&&(trail.isEmpty()||trail.peekLast().distanceToSqr(pos)>.36)){
         trail.addLast(pos);if(trail.size()>100)trail.removeFirst();
      }
      if(JumpEffect.on&&ground&&!p.onGround()&&p.getDeltaMovement().y>0)for(int i=0;i<18;i++)
         mc.level.addParticle(ParticleTypes.CLOUD,p.getX()+.6*Math.cos(i*.35),p.getY(),p.getZ()+.6*Math.sin(i*.35),0,.02,0);
      if(Particles.on&&tick%3==0&&p.getDeltaMovement().horizontalDistance()>.06)
         mc.level.addParticle(ParticleTypes.END_ROD,p.getX(),p.getY()+.1,p.getZ(),0,.02,0);
      if(Wings.on&&tick%4==0)for(int side:new int[]{-1,1})for(int i=0;i<7;i++){
         Vec3 v=new Vec3(side*(.15+i*.13),1.1+Math.sin(i*.23)*.76,-.35-i*.065).yRot((float)-Math.toRadians(p.getYRot())).add(pos);
         mc.level.addParticle(ParticleTypes.END_ROD,v.x,v.y,v.z,0,0,0);
      }
      marks.removeIf(m->m.end<tick);
      if(DamageParticles.on||HitFX.on){
         if(tick%200==0)health.clear();
         for(var e:mc.level.getEntitiesOfClass(LivingEntity.class,p.getBoundingBox().inflate(22))){
            Float prev=health.put(e.getId(),e.getHealth());
            if(prev!=null&&prev>e.getHealth()){
               if(DamageParticles.on)marks.add(new Mark(e.getEyePosition().add(0,.6,0),"-"+Math.round(prev-e.getHealth()),RED,tick+16));
               if(HitFX.on)mc.particleEngine.createTrackingEmitter(e,ParticleTypes.CRIT,3);
            }
         }
      }
      if(tick%20==0){
         terrain.clear();
         if(HoleESP.on||BedPlates.on||VoidESP.on){
            var center=p.blockPosition();
            for(var b:BlockPos.betweenClosed(center.offset(-7,-3,-7),center.offset(7,3,7))){
               if(HoleESP.on&&hole(mc,b))terrain.add(new Mark(Vec3.atCenterOf(b),"Hole",MINT,0));
               if(BedPlates.on&&mc.level.getBlockState(b).getBlock() instanceof BedBlock&&mc.level.getBlockState(b).getValue(BedBlock.PART)==net.minecraft.world.level.block.state.properties.BedPart.HEAD)
                  terrain.add(new Mark(Vec3.atCenterOf(b),"Bed",GOLD,0));
               if(VoidESP.on&&b.getY()==center.getY()-1&&voidBelow(mc,b))terrain.add(new Mark(Vec3.atCenterOf(b),"!",RED,0));
               if(terrain.size()>=36)break;
            }
         }
      }
   }
   private static void stronghold(Minecraft mc){
      var p=mc.player;
      for(var e:mc.level.getEntitiesOfClass(EyeOfEnder.class,p.getBoundingBox().inflate(18))){
         if(e.getId()!=eyeId&&p.distanceToSqr(e)<16){eyeId=e.getId();eyeStart=e.position();}
         if(e.getId()!=eyeId||eyeStart==null)continue;
         Vec3 delta=e.position().subtract(eyeStart).multiply(1,0,1);
         if(delta.lengthSqr()<16)continue;
         var d=delta.normalize();
         if(rayStart==null){rayStart=eyeStart;rayDir=d;estimate="Move sideways and throw another eye";}
         else{
            double det=rayDir.x*d.z-rayDir.z*d.x;
            var gap=eyeStart.subtract(rayStart);
            if(Math.abs(det)<.01||gap.horizontalDistance()<12)estimate="Move farther sideways and retry";
            else{
               double t=(gap.x*d.z-gap.z*d.x)/det;
               var dest=rayStart.add(rayDir.scale(t));
               estimate=t>0&&dest.subtract(eyeStart).dot(d)>0?"Stronghold ~ X "+(int)dest.x+"   Z "+(int)dest.z:"Try a different angle";
            }
         }
         eyeStart=null;
      }
   }
   private static void extras(Minecraft mc){
      var p=mc.player;
      if(FlagCheck.on&&lastPos!=null&&lastPos.distanceToSqr(p.position())>16)
         marks.add(new Mark(p.getEyePosition().add(p.getLookAngle().scale(2)),"Position changed",GOLD,tick+50));
      lastPos=p.position();
      if(StrongholdFinder.on)stronghold(mc);
      if(NewChunks.on){
         var c=p.chunkPosition();
         if(explored.add(c.pack()))marks.add(new Mark(new Vec3(c.getMiddleBlockX(),p.getY()+1,c.getMiddleBlockZ()),"New visit",MINT,tick+160));
      }
      if(Notebot.on&&tick%6==0&&mc.gui.screen()==null&&!p.isSpectator()&&!p.isUsingItem()){
         notes.clear();
         for(var b:BlockPos.withinManhattan(p.blockPosition(),4,3,4))
            if(mc.level.getBlockState(b).is(Blocks.NOTE_BLOCK)&&Vec3.atCenterOf(b).distanceTo(p.getEyePosition())<p.blockInteractionRange())notes.add(b.immutable());
         if(!notes.isEmpty()&&!p.isCreative()){
            mc.gameMode.startDestroyBlock(notes.get(noteIndex++%notes.size()),Direction.UP);mc.gameMode.stopDestroyBlock();
         }
      }
   }
   static void update(Minecraft mc,boolean players){
      var p=mc.player;
      if(p==null||mc.level==null||mc.gameMode==null||mc.isPaused())return;
      tick++;if(useDelay>0)useDelay--;
      if(!p.isAlive()){
         if(AutoRespawn.on&&!mc.level.getLevelData().isHardcore()&&mc.gui.screen() instanceof DeathScreen&&p.deathTime>=20){p.respawn();mc.gui.setScreen(null);}
         return;
      }
      if(AutoLeave.on&&!mc.isLocalServer()&&p.getHealth()<=4){
         AutoLeave.on=false;mc.disconnectFromWorld(Component.literal("CarbonClient: low health"));return;
      }
      social(mc);effects(mc);extras(mc);practice(mc);
      ground=p.onGround();
      if(ground)lastSafe=p.blockPosition();
      if(p.isSpectator()||DebrisOverlay.camera!=null)return;
      inventory(mc);
      if(mc.gui.screen()!=null)return;
      if(Derp.on)p.setYRot(p.getYRot()+22);
      if(AntiHunger.on)p.setSprinting(false);
      if(p.isPassenger())ride(mc);
      if(FastBow.on&&p.isUsingItem()&&p.getUseItem().is(Items.BOW)&&p.getTicksUsingItem()>=13)mc.gameMode.releaseUsingItem(p);
      if(!p.isUsingItem())assists(mc,players);
      items(mc);combat(mc,players);
      if(!p.isUsingItem())build(mc);
   }

   private static int[] project(Minecraft mc,GuiGraphicsExtractor g,Vec3 point){
      var cam=mc.gameRenderer.mainCamera();
      if(point.subtract(cam.position()).dot(new Vec3(cam.forwardVector()))<.05)return null;
      var ndc=mc.gameRenderer.projectPointToScreen(point);
      if(Math.abs(ndc.x)>1||Math.abs(ndc.y)>1)return null;
      return new int[]{(int)((1+ndc.x)*g.guiWidth()/2),(int)((1-ndc.y)*g.guiHeight()/2)};
   }
   private static void label(Minecraft mc,GuiGraphicsExtractor g,Vec3 point,String text,int color){
      var a=project(mc,g,point);if(a==null)return;
      int w=mc.font.width(text)/2;
      g.fill(a[0]-w-2,a[1]-6,a[0]+w+2,a[1]+5,0xb0101521);
      g.centeredText(mc.font,text,a[0],a[1]-4,color);
   }
   private static void dot(Minecraft mc,GuiGraphicsExtractor g,Vec3 point,int color){
      int[] a=project(mc,g,point);
      if(a!=null)g.fill(a[0]-1,a[1]-1,a[0]+1,a[1]+1,color);
   }
   static void hud(Minecraft mc,GuiGraphicsExtractor g){
      var p=mc.player;if(mc.level==null||mc.gui.hud.isHidden())return;
      int cx=g.guiWidth()/2,cy=g.guiHeight()/2;
      overlay(mc,g);
      if(StrongholdFinder.on)g.centeredText(mc.font,estimate.isEmpty()?"Throw an eye of ender":estimate,cx,35,MINT);
      if(Tracking.on&&mc.hitResult!=null)dot(mc,g,mc.hitResult.getLocation(),RED);
      if(Crosshair.on)for(int i:new int[]{-1,1}){
         g.fill(cx+3*i,cy,cx+8*i,cy+1,MINT);g.fill(cx,cy+3*i,cx+1,cy+8*i,MINT);
      }
      if(Debug.on)g.text(mc.font,p.blockPosition().toShortString()+"  "+Math.round(p.getDeltaMovement().horizontalDistance()*200)/10.0+" m/s  tick "+tick,5,46,MINT);
      if(InventoryTracker.on&&tick<changeTime)g.text(mc.font,(change>0?"+":"")+change+" items",6,58,change>0?MINT:RED);
      if(BetterInventory.on&&mc.gui.screen() instanceof AbstractContainerScreen<?>){
         int free=0;for(int i=0;i<36;i++)if(p.getInventory().getItem(i).isEmpty())free++;
         var hand=p.getMainHandItem();
         g.text(mc.font,free+" empty slots"+(hand.isDamageableItem()?"   "+(hand.getMaxDamage()-hand.getDamageValue())+" durability":""),6,6,MINT);
      }
      if(NameCollector.on){
         int y=80;g.text(mc.font,"Seen: "+names.size(),5,69,GOLD);
         for(String s:names.values()){g.text(mc.font,s,5,y,0xffeeeeee);y+=10;if(y>cy+30)break;}
      }
      if(BlockOutline.on&&mc.hitResult instanceof BlockHitResult hit&&hit.getType()==HitResult.Type.BLOCK){
         var b=hit.getBlockPos();var face=hit.getDirection();var axis=face.getAxis();
         Vec3 center=Vec3.atCenterOf(b).add(face.getUnitVec3().scale(.501));
         for(int i=-8;i<=8;i++)for(double side:new double[]{-.5,.5}){
            double t=i/16.;
            dot(mc,g,center.add(axis==Direction.Axis.X?0:t,axis==Direction.Axis.Y?0:side,axis==Direction.Axis.Z?0:axis==Direction.Axis.X?t:side),MINT);
            dot(mc,g,center.add(axis==Direction.Axis.X?0:side,axis==Direction.Axis.Y?0:t,axis==Direction.Axis.Z?0:axis==Direction.Axis.X?side:t),MINT);
         }
      }
      if(Breadcrumbs.on)for(var point:trail)dot(mc,g,point.add(0,.06,0),GOLD);
      for(var m:marks)label(mc,g,m.pos,m.text,m.color);
      for(var m:terrain)label(mc,g,m.pos,m.text,m.color);
      if(Trajectories.on){
         var it=p.getMainHandItem();boolean bow=it.is(Items.BOW);
         if(bow||it.is(Items.ENDER_PEARL)||it.is(Items.SNOWBALL)||it.is(Items.EGG)){
            var v=p.getLookAngle().scale(bow?3:1.5);var point=p.getEyePosition();
            for(int i=0;i<50;i++){
               var next=point.add(v);
               var hit=mc.level.clip(new net.minecraft.world.level.ClipContext(point,next,net.minecraft.world.level.ClipContext.Block.COLLIDER,net.minecraft.world.level.ClipContext.Fluid.NONE,p));
               if(hit.getType()==HitResult.Type.BLOCK){label(mc,g,hit.getLocation(),"x",GOLD);break;}
               dot(mc,g,next,MINT);point=next;v=v.scale(.99).add(0,bow?-.05:-.03,0);
            }
         }
      }
      if(!Chams.on&&!MurderMystery.on&&!ProphuntESP.on&&!Radar.on&&!Nametags.on&&!Tracers.on&&!MobOwners.on&&!TNTTimer.on&&!ItemTags.on)return;
      int rx=g.guiWidth()-42,ry=56;
      if(Radar.on){
         g.fill(rx-33,ry-33,rx+34,ry+34,0xc0101728);g.outline(rx-33,ry-33,67,67,0xff344c60);
         g.fill(rx-1,ry-1,rx+2,ry+2,MINT);g.centeredText(mc.font,"N",rx,ry-32,MINT);
      }
      int n=0;
      Set<String> grouped=CombineMobs.on?new HashSet<>():null;
      for(var e:mc.level.getEntities(p,p.getBoundingBox().inflate(32))){
         if(n++>128)break;
         if(ProphuntESP.on&&(e instanceof FallingBlockEntity||e instanceof net.minecraft.world.entity.decoration.ArmorStand))
            label(mc,g,e.position(),"Prop?",GOLD);
         if(e instanceof LivingEntity living&&valid(mc,living)){
            if(grouped!=null&&!(e instanceof Player)&&!grouped.add(e.getType().toString()+e.blockPosition().toShortString()))continue;
            if(Chams.on&&n<=32&&!p.hasLineOfSight(e)){
               int[] pt=project(mc,g,e.getEyePosition());if(pt!=null)g.fill(pt[0]-3,pt[1]-3,pt[0]+4,pt[1]+8,0x999069f8);
            }
            if(MurderMystery.on&&e instanceof Player player){
               var held=player.getMainHandItem();
               if(held.is(net.minecraft.tags.ItemTags.SWORDS)||held.is(Items.BOW))label(mc,g,e.getEyePosition().add(0,.9,0),held.is(Items.BOW)?"Bow":"Sword",RED);
            }
            int color=e instanceof Player?GOLD:e instanceof Enemy?RED:MINT;
            if(Radar.on){int x=rx+(int)(e.getX()-p.getX()),y=ry+(int)(e.getZ()-p.getZ());g.fill(x-1,y-1,x+2,y+2,color);}
            String name=Nametags.on?e.getName().getString()+"  "+(int)Math.ceil(living.getHealth())+" hp":"";
            if(MobOwners.on&&e instanceof OwnableEntity pet&&pet.getOwner()!=null)name+=" ["+pet.getOwner().getName().getString()+"]";
            if(!name.isEmpty())label(mc,g,e.position().add(0,e.getBbHeight()+.3,0),name,color);
            if(Tracers.on&&n<=24){
               var a=project(mc,g,e.position());if(a!=null)for(int i=1;i<=32;i++){
                  int x=cx+(a[0]-cx)*i/32,y=cy+(a[1]-cy)*i/32;
                  g.fill(x,y,x+1,y+1,color);
               }
            }
         }else if(ItemTags.on&&e instanceof ItemEntity item)label(mc,g,e.position().add(0,.45,0),item.getItem().getHoverName().getString()+" x"+item.getItem().getCount(),GOLD);
         else if(TNTTimer.on&&e instanceof PrimedTnt tnt)label(mc,g,e.position().add(0,1.2,0),tnt.getFuse()/20.0+"s",RED);
      }
   }
   private static int lastPop=-1,popUntil,lastDeath=-1,lastUse,previousHurt,flashUntil;
   private static String alert="";
   private static LivingEntity focused;
   private static int focusUntil;
   private static BlockPos minePos;
   private static int dummyId=-135799;
   private static net.minecraft.client.player.RemotePlayer dummy;
   static final class TotemGate {
      private boolean attempted, movingAttempt, retried, waiting;
      private int quiet, present, stable;
      void reset(){
         attempted=movingAttempt=retried=waiting=false;
         quiet=present=stable=0;
      }
      boolean ready(boolean empty,boolean hasSource,boolean moving,boolean manual){
         if(manual){reset();quiet=8;return false;}
         if(quiet>0){quiet--;return false;}
         if(!empty){
            stable=0;
            if(++present>=30)reset();
            return false;
         }
         present=0;
         if(!hasSource){stable=0;return false;}
         if(attempted){
            waiting=true;
            // Allow one delayed recovery from a transient correction, then wait for rest.
            if(!retried){
               if(++stable<10)return false;
               retried=true;
            }else{
            if(!movingAttempt||moving){stable=0;return false;}
            if(++stable<5)return false;
            }
         }
         attempted=true;movingAttempt=moving;waiting=false;stable=0;quiet=5;
         return true;
      }
      boolean waiting(){return waiting;}
   }
   static boolean autoTotem;
   static int localPops;
   public static void popped(Entity e){
      if(e==Minecraft.getInstance().player)localPops++;
      if(!PopChams.on&&!PopNotification.on)return;
      lastPop=e.getId();popUntil=tick+50;
      if(PopNotification.on)notice(e.getName().getString()+" used a totem");
   }
   public static boolean glowing(Entity e){
      return PopChams.on&&lastPop==e.getId()&&tick<popUntil||
         ShaderOutline.on&&e instanceof LivingEntity&&e!=Minecraft.getInstance().player;
   }
   static void notice(String s){alert=s;flashUntil=tick+45;}
   private static void practice(Minecraft mc){
      var p=mc.player;
      if(dummy!=null&&(!FakePlayer.on||!solo(mc)||dummy.isRemoved())){
         if(mc.level.getEntity(dummyId)==dummy)mc.level.removeEntity(dummyId,Entity.RemovalReason.DISCARDED);
         dummy=null;
      }
      if(FakePlayer.on&&dummy==null&&solo(mc)&&mc.level.getEntity(dummyId)==null){
         dummy=new net.minecraft.client.player.RemotePlayer(mc.level,new com.mojang.authlib.GameProfile(new UUID(45,29),"Practice"));
         dummy.setId(dummyId);
         dummy.snapTo(p.position().add(p.getDirection().getUnitVec3().scale(2)),p.getYRot()+180,0);
         mc.level.addEntity(dummy);
      }
   }
   public static boolean skipAttack(Entity e){
      if(e==dummy){
         if(dummy!=null){dummy.hurtTime=10;dummy.setHealth(dummy.getHealth()<=2?20:dummy.getHealth()-2);}
         return true;
      }
      return HitSelect.on&&e instanceof LivingEntity living&&living.hurtTime>5;
   }
   private static void assists(Minecraft mc,boolean players){
      var p=mc.player;var w=mc.level;var held=p.getMainHandItem();
      if(mc.hitResult instanceof EntityHitResult hit&&hit.getEntity() instanceof LivingEntity living){
         focused=living;focusUntil=tick+45;
         if(Triggerbot.on&&living!=dummy&&valid(mc,living)&&living.isAlive()&&!p.isAlliedTo(living)
            &&(living instanceof Enemy||players&&living instanceof Player q&&!q.isCreative())
            &&p.getAttackStrengthScale(0)>=1&&p.hasLineOfSight(living)&&p.isWithinEntityInteractionRange(living,0)&&!mc.options.keyAttack.isDown()&&ready(p)){
            mc.gameMode.attack(p,living);p.swing(MAIN);
         }
      }
      if(KillEffect.on&&focused!=null&&focused.isDeadOrDying()&&lastDeath!=focused.getId()&&tick<focusUntil){
         lastDeath=focused.getId();var v=focused.position();w.addParticle(ParticleTypes.EXPLOSION,v.x,v.y+.5,v.z,0,0,0);
      }
      if(HitFlick.on&&p.hurtTime>previousHurt){
         var e=target(mc,players,5);if(e!=null)aim(p,e.getEyePosition());
      }
      previousHurt=p.hurtTime;
      if(!autoTotem&&SmartOffhand.on&&tick%10==0&&p.containerMenu==p.inventoryMenu&&p.inventoryMenu.getCarried().isEmpty()){
         boolean low=p.getHealth()<=10;
         var off=p.getOffhandItem();
         if(off.isEmpty()||low&&off.is(Items.SHIELD)){
            for(int i=0;i<36;i++)if(p.getInventory().getItem(i).is(low?Items.TOTEM_OF_UNDYING:Items.SHIELD)){
               click(mc,i<9?36+i:i,40,ContainerInput.SWAP);break;
            }
         }
      }
      if(AutoMine.on&&mc.options.keyAttack.isDown()&&mc.hitResult instanceof BlockHitResult h&&h.getType()==HitResult.Type.BLOCK)minePos=h.getBlockPos();
      if(AutoMine.on&&minePos!=null&&!mc.options.keyAttack.isDown()){
         if(w.getBlockState(minePos).isAir()||Vec3.atCenterOf(minePos).distanceTo(p.getEyePosition())>p.blockInteractionRange())minePos=null;
         else{if(!mc.gameMode.isDestroying())mc.gameMode.startDestroyBlock(minePos,Direction.UP);
            else mc.gameMode.continueDestroyBlock(minePos,Direction.UP);p.swing(MAIN);}
      }
      if(!AutoMine.on)minePos=null;
      if(tick<lastUse||mc.options.keyUse.isDown())return;
      if(AutoExp.on&&held.is(Items.EXPERIENCE_BOTTLE)){mc.gameMode.useItem(p,MAIN);lastUse=tick+5;return;}
      if(! (held.getItem() instanceof BlockItem))return;
      var b=p.blockPosition();
      if(AutoClutch.on&&p.fallDistance>2&&place(mc,b.below())){lastUse=tick+3;return;}
      if(WebAura.on&&held.is(Items.COBWEB)){
         var e=target(mc,players,4);if(e!=null&&place(mc,e.blockPosition())){lastUse=tick+6;return;}
      }
      if(Blocker.on||BlockBlocker.on)for(var d:Direction.Plane.HORIZONTAL){
         var base=b.relative(d);
         if(Blocker.on&&w.getBlockState(base).isAir()&&place(mc,base)){lastUse=tick+4;return;}
         if(BlockBlocker.on&&w.getBlockState(base).is(Blocks.OBSIDIAN)&&place(mc,base.above())){lastUse=tick+4;return;}
      }
      if(HighwayBuilder.on&&mc.options.keyUp.isDown()&&p.onGround()){
         var f=p.getDirection();var center=b.below().relative(f);
         for(int j:new int[]{0,-1,1})if(place(mc,center.relative(f.getClockWise(),j))){lastUse=tick+3;return;}
      }
   }
   private static void segment(GuiGraphicsExtractor g,int x,int y,int u,int v,int color){
      int n=Math.min(120,Math.max(Math.abs(x-u),Math.abs(y-v)));
      for(int i=0;i<n;i++){int a=x+(u-x)*i/n,b=y+(v-y)*i/n;g.fill(a,b,a+1,b+1,color);}
   }
   private static void overlay(Minecraft mc,GuiGraphicsExtractor g){
      var p=mc.player;int width=g.guiWidth(),height=g.guiHeight(),cx=width/2;
      if(tick<flashUntil)g.centeredText(mc.font,alert,cx,20,MINT);
      if(BlockCounter.on){
         int blocks=0;for(int i=0;i<36;i++){var item=p.getInventory().getItem(i);if(item.getItem() instanceof BlockItem)blocks+=item.getCount();}
         g.text(mc.font,blocks+" blocks",6,height-32,MINT);
      }
      if(BreakProgress.on&&mc.gameMode!=null&&mc.gameMode.isDestroying()){
         int percent=10*Math.max(0,mc.gameMode.getDestroyStage());
         g.fill(cx-40,height/2+15,cx+40,height/2+18,0xcc101923);g.fill(cx-40,height/2+15,cx-40+percent*8/10,height/2+18,MINT);
         g.centeredText(mc.font,percent+"%",cx,height/2+21,MINT);
      }
      if(InventoryHUD.on){
         int y=height-117;g.fill(4,y-2,152,y+50,0xbc101925);
         for(int i=0;i<27;i++){
            int x=6+i%9*16,t=y+i/9*16;var item=p.getInventory().getItem(i+9);
            if(!item.isEmpty()){g.item(item,x,t);g.itemDecorations(mc.font,item,x,t);}
         }
      }
      if(TargetHUD.on&&focused!=null&&tick<focusUntil&&focused.isAlive()){
         int x=cx+12,y=height/2+32;
         g.fill(x,y,x+112,y+23,0xd8101924);
         g.text(mc.font,mc.font.plainSubstrByWidth(focused.getName().getString(),80),x+4,y+4,MINT);
         g.text(mc.font,""+(int)Math.ceil(focused.getHealth()),x+90,y+4,GOLD);
         g.fill(x+4,y+16,x+4+(int)(104*focused.getHealth()/Math.max(1,focused.getMaxHealth())),y+19,MINT);
      }
      if(Arraylist.on){
         int y=Radar.on?94:18;
         for(var m:all)if(m.on&&m!=Arraylist){
            String s=m.name();int x=width-mc.font.width(s)-8;
            g.fill(x-4,y-2,width-3,y+9,0xc2111b26);g.fill(width-4,y-2,width-2,y+9,MINT);
            g.text(mc.font,s,x,y,MINT);y+=12;if(y>height-40)break;
         }
      }
      if(ModernStats.on){
         int y=height-55;g.fill(cx-92,y,cx+92,y+4,0xbf101721);
         g.fill(cx-91,y+1,cx-91+(int)(89*p.getHealth()/Math.max(1,p.getMaxHealth())),y+3,RED);
         g.fill(cx+91-p.getFoodData().getFoodLevel()*89/20,y+1,cx+91,y+3,GOLD);
      }
      if(ChunkESP.on){
         var c=p.chunkPosition();double x=c.getMinBlockX(),z=c.getMinBlockZ(),y=p.getY()+.1;
         for(int i=0;i<=32;i++)for(int j:new int[]{0,16}){
            dot(mc,g,new Vec3(x+i*.5,y,z+j),MINT);dot(mc,g,new Vec3(x+j,y,z+i*.5),MINT);
         }
      }
      if(ChinaHat.on&& !mc.options.getCameraType().isFirstPerson()){
         for(int i=0;i<32;i++)dot(mc,g,p.getEyePosition().add(.48*Math.sin(i*.19635),.32,.48*Math.cos(i*.19635)),GOLD);
      }
      if(!ESP2D.on&&!SkeletonESP.on&&!SurroundESP.on&&!VisualRotations.on)return;
      int n=0;
      for(var e:mc.level.players()){
         if(e==p||n++>=24)continue;
         var a=project(mc,g,e.position());
         var b=project(mc,g,e.position().add(0,e.getBbHeight(),0));if(a==null||b==null)continue;
         int h=a[1]-b[1],x=b[0],y=b[1],w=Math.max(2,h/5);if(h<4)continue;
         if(ESP2D.on)g.outline(x-w,y,2*w,h,MINT);
         if(SkeletonESP.on){
            segment(g,x,y,x,y+h*2/3,GOLD);segment(g,x-w,y+h/3,x+w,y+h/3,GOLD);
            for(int side:new int[]{-1,1})segment(g,x,y+h*2/3,x+side*w,a[1],GOLD);
         }
         if(VisualRotations.on){var end=project(mc,g,e.getEyePosition().add(e.getLookAngle().scale(2)));if(end!=null)segment(g,x,y,end[0],end[1],RED);}
         if(SurroundESP.on)for(var dir:Direction.Plane.HORIZONTAL){
            var pos=e.blockPosition().relative(dir);dot(mc,g,Vec3.atCenterOf(pos),mc.level.getBlockState(pos).isSolid()?MINT:RED);
         }
      }
   }
}
