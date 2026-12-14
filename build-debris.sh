#!/usr/bin/env bash
# Run with bash build-debris.sh from the checkout. Use JDK 25, Node 24,
# npm, Python 3, FFmpeg and Git on Linux. Allow 16+ GiB RAM. Builds in a new directory.
# Tap X for markers and Shift+8 or keypad * for settings.
set -euo pipefail
dest=$(mktemp -d "$PWD/debris-26.2.XXXXXXXX")
echo "Build directory: $dest"
cd "$dest"
git init -q
git fetch --depth=1 https://github.com/kingjoeishere/Eaglercraft-26.2-u2-workspace.git f0dafd1e3c1fb39006735ffc0bc6fd879fa98de3
git checkout -q --detach FETCH_HEAD
git apply - <<'PATCH'
diff --git a/game/src/main/java/net/minecraft/client/Camera.java b/game/src/main/java/net/minecraft/client/Camera.java
index 9129e9ae..c121472d 100644
--- a/game/src/main/java/net/minecraft/client/Camera.java
+++ b/game/src/main/java/net/minecraft/client/Camera.java
@@ -98,7 +98,8 @@ public class Camera implements TrackedWaypoint.Camera {
 
          float partialTicks = this.getCameraEntityPartialTicks(deltaTracker);
          this.alignWithEntity(partialTicks);
-         this.fov = this.calculateFov(partialTicks);
+         if(net.minecraft.client.gui.DebrisOverlay.camera!=null && this.minecraft.isLocalServer()) this.setPosition(net.minecraft.client.gui.DebrisOverlay.camera);
+         this.fov = this.calculateFov(partialTicks) / net.minecraft.client.gui.DebrisOverlay.zoom;
          this.hudFov = this.calculateHudFov(partialTicks);
          this.prepareCullFrustum(this.getViewRotationMatrix(this.cachedViewRotMatrix), this.createProjectionMatrixForCulling(), this.position);
          float windowWidth = this.minecraft.getWindow().getWidth();
diff --git a/game/src/main/java/net/minecraft/client/KeyboardHandler.java b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
index 27527818..c323dcfe 100644
--- a/game/src/main/java/net/minecraft/client/KeyboardHandler.java
+++ b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
@@ -504,6 +504,11 @@ public class KeyboardHandler {
 
             InputConstants.Key key = InputConstants.getKey(event);
             boolean handlesGameInput = this.minecraft.gui.screen() == null;
+            if (handlesGameInput && action == 1 && this.minecraft.level != null && (event.key() == 332 || (event.key() == 56 && event.hasShiftDown()))) {
+               this.minecraft.gui.openOreMenu();
+               return;
+            }
+            if (handlesGameInput && action==1 && (event.modifiers() & 15)==0 && this.minecraft.level!=null && this.minecraft.gui.carbonKey(event.key())) return;
             boolean handlesGlobalInput = handlesGameInput
                || this.minecraft.gui.screen() instanceof PauseScreen pauseScreen && !pauseScreen.showsPauseMenu()
                || this.minecraft.gui.screen() instanceof GameModeSwitcherScreen;
diff --git a/game/src/main/java/net/minecraft/client/Minecraft.java b/game/src/main/java/net/minecraft/client/Minecraft.java
index e9129f76..b58ee051 100644
--- a/game/src/main/java/net/minecraft/client/Minecraft.java
+++ b/game/src/main/java/net/minecraft/client/Minecraft.java
@@ -754,7 +754,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
    private String createTitle() {
       StringBuilder builder = new StringBuilder(
-         net.lax1dude.eaglercraft.v1_8.minecraft.EaglerHosted.isActive() ? "Eaglercraft" : "Minecraft");
+         "CarbonClient");
       if (checkModStatus().shouldReportAsModified()) {
          builder.append("*");
       }
@@ -2372,6 +2372,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
             loadTracker.setServerChunkStatusView(this.singleplayerServer.createChunkLoadStatusView(chunkStatusViewRadius));
          }
          this.isLocalServer = true;
+         net.minecraft.client.gui.DebrisOverlay.localId=levelSourceAccess.getLevelId();
          this.quickPlayLog
             .setWorldData(QuickPlayLog.Type.SINGLEPLAYER, levelSourceAccess.getLevelId(), worldStem.worldDataAndGenSettings().data().getLevelName());
       } catch (Throwable t) {
diff --git a/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
new file mode 100644
index 00000000..a02ab253
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
@@ -0,0 +1,515 @@
+package net.minecraft.client.gui;
+
+import java.util.*;
+import net.minecraft.client.Minecraft;
+import net.minecraft.client.gui.components.Button;
+import net.minecraft.client.gui.screens.Screen;
+import net.minecraft.client.multiplayer.ClientLevel;
+import net.minecraft.core.BlockPos;
+import net.minecraft.network.chat.Component;
+import net.minecraft.world.level.block.Block;
+import net.minecraft.world.level.block.Blocks;
+import net.minecraft.world.level.block.state.BlockState;
+import net.minecraft.world.phys.Vec3;
+
+public final class DebrisOverlay {
+   private enum Ore {
+      DEBRIS("Ancient debris",0xFFFF79D6,Blocks.ANCIENT_DEBRIS),
+      DIAMOND("Diamond",0xFF52FFFA,Blocks.DIAMOND_ORE,Blocks.DEEPSLATE_DIAMOND_ORE),
+      IRON("Iron",0xFFFFCEAE,Blocks.IRON_ORE,Blocks.DEEPSLATE_IRON_ORE),
+      GOLD("Gold",0xFFFFDB42,Blocks.GOLD_ORE,Blocks.DEEPSLATE_GOLD_ORE),
+      COAL("Coal",0xFFCCCCCC,Blocks.COAL_ORE,Blocks.DEEPSLATE_COAL_ORE),
+      COPPER("Copper",0xFFFF9150,Blocks.COPPER_ORE,Blocks.DEEPSLATE_COPPER_ORE),
+      LAPIS("Lapis",0xFF689DFF,Blocks.LAPIS_ORE,Blocks.DEEPSLATE_LAPIS_ORE),
+      REDSTONE("Redstone",0xFFFF5454,Blocks.REDSTONE_ORE,Blocks.DEEPSLATE_REDSTONE_ORE),
+      EMERALD("Emerald",0xFF53FF83,Blocks.EMERALD_ORE,Blocks.DEEPSLATE_EMERALD_ORE),
+      QUARTZ("Nether quartz",0xFFFFFFFF,Blocks.NETHER_QUARTZ_ORE),
+      NETHER_GOLD("Nether gold",0xFFFFB930,Blocks.NETHER_GOLD_ORE);
+      final String label;
+      final int color;
+      final Block[] blocks;
+      Ore(String label,int color,Block... blocks){this.label=label;this.color=color;this.blocks=blocks;}
+   }
+
+   public static boolean autoSprint;
+   private static volatile Set<Block> masked = Collections.emptySet();
+   public static BlockState filter(BlockState state) {
+      return masked.contains(state.getBlock()) ? Blocks.AIR.defaultBlockState() : state;
+   }
+
+   private final EnumSet<Ore> selected=EnumSet.of(Ore.DEBRIS);
+   private final Map<Block,Ore> lookup=new IdentityHashMap<>();
+   private final Set<Block> terrain=new HashSet<>();
+   private boolean focus=true, aura, coordinates, players;
+   private ClientLevel world, session;
+   private record Hit(BlockPos pos,Ore ore,double distance) {}
+   private record Cell(int x,int y,int z,double minDistance) {}
+   private final List<Cell> cells=new ArrayList<>();
+   private final List<Hit> found=new ArrayList<>(),shown=new ArrayList<>();
+   private int current,limit;
+   private long next,rescan;
+   private Vec3 anchor=Vec3.ZERO;
+   private static final int MAX=8;
+
+   public static Vec3 camera;
+   public static String localId="";
+   public static int zoom=1;
+   public static boolean bright;
+   private boolean armor,map,tool,totem,loaded;
+   private final List<BlockPos> marks=new ArrayList<>();
+   private String scope="",note="";
+   private int noteTicks,swapDelay,scale=3;
+   private final int[] colors=new int[625];
+   private int stripe;
+   private final String[] names={"X-ray","Zoom","Fullbright","Freecam","Minimap","Waypoint","Armor HUD","Auto tool","Auto totem","Fly","Sprint","Sneak","XYZ","Kill Aura"};
+   private final int[] keys={88,67,66,0,77,0,0,0,0,0,0,0,0,0};
+   private static final int GREEN=0xFF63F5C4;
+   private void notifyUser(String message){note=message;noteTicks=75;}
+   private static String read(String name){
+      try{
+         byte[] data=net.lax1dude.eaglercraft.v1_8.EagRuntime.getStorage(name);
+         return data==null?"":new String(data,java.nio.charset.StandardCharsets.UTF_8);
+      }catch(Exception ignored){return "";}
+   }
+   private void write(String name,String value){
+      try{net.lax1dude.eaglercraft.v1_8.EagRuntime.setStorage(name,value.getBytes(java.nio.charset.StandardCharsets.UTF_8));}
+      catch(Exception e){notifyUser("Storage unavailable");}
+   }
+   private void save(){
+      if(!loaded)return;
+      StringBuilder b=new StringBuilder();
+      for(boolean f:new boolean[]{autoSprint,coordinates,focus,armor,map,tool,totem,bright,
+         terrain.contains(Blocks.STONE),terrain.contains(Blocks.DEEPSLATE),terrain.contains(Blocks.NETHERRACK)})
+         b.append(f?'1':'0');
+      for(Ore o:Ore.values())b.append(selected.contains(o)?'1':'0');
+      b.append(scale);
+      for(int k:keys)b.append(',').append(k);
+      write("carbon.v2",b.toString());
+   }
+   private void restore(){
+      loaded=true;
+      try{
+         String[] v=read("carbon.v2").split(",");
+         if(v.length!=keys.length+1||v[0].length()!=12+Ore.values().length)return;
+         String s=v[0];
+         autoSprint=s.charAt(0)=='1';coordinates=s.charAt(1)=='1';focus=s.charAt(2)=='1';
+         armor=s.charAt(3)=='1';map=s.charAt(4)=='1';tool=s.charAt(5)=='1';totem=s.charAt(6)=='1';bright=s.charAt(7)=='1';
+         if(s.charAt(8)=='1')terrain.add(Blocks.STONE);
+         if(s.charAt(9)=='1')terrain.add(Blocks.DEEPSLATE);
+         if(s.charAt(10)=='1')terrain.add(Blocks.NETHERRACK);
+         selected.clear();
+         for(Ore o:Ore.values())if(s.charAt(11+o.ordinal())=='1')selected.add(o);
+         scale=Math.max(2,Math.min(6,s.charAt(s.length()-1)-'0'));
+         for(int i=0;i<keys.length;i++)keys[i]=Integer.parseInt(v[i+1]);
+      }catch(Exception ignored){}
+   }
+   private void loadMarks(Minecraft mc){
+      marks.clear();Arrays.fill(colors,0);
+      String id=mc.isLocalServer()?"local:"+localId:"remote:"+(mc.getCurrentServer()==null?"":mc.getCurrentServer().ip);
+      scope="carbon.marks."+Integer.toHexString((id+"|"+mc.level.dimension().identifier()).hashCode());
+      for(String row:read(scope).split(";")){
+         String[] fields=row.split(",");
+         if(fields.length==3&&marks.size()<5)try{
+            marks.add(new BlockPos(Integer.parseInt(fields[0]),Integer.parseInt(fields[1]),Integer.parseInt(fields[2])));
+         }catch(NumberFormatException ignored){}
+      }
+   }
+   private void mark(Minecraft mc,boolean remove){
+      if(remove){if(!marks.isEmpty())marks.remove(marks.size()-1);}
+      else{
+         if(marks.size()==5){notifyUser("Five waypoints saved. Undo the last one first.");return;}
+         marks.add(mc.player.blockPosition());
+      }
+      StringBuilder b=new StringBuilder();
+      for(BlockPos p:marks)b.append(p.getX()).append(',').append(p.getY()).append(',').append(p.getZ()).append(';');
+      write(scope,b.toString());notifyUser("Waypoints: "+marks.size()+" / 5");
+   }
+   boolean key(Minecraft mc,int code){
+      if(!loaded)restore();
+      if(code<=0||mc.player==null)return false;
+      for(int i=0;i<keys.length;i++)if(keys[i]==code){activate(mc,i);save();return true;}
+      return false;
+   }
+   private void activate(Minecraft mc,int i){
+      var p=mc.player;
+      if(p==null)return;
+      switch(i){
+         case 0 -> toggle(mc);
+         case 1 -> zoom=zoom==1?scale:1;
+         case 2 -> bright=!bright;
+         case 3 -> {
+            if(!mc.isLocalServer()){notifyUser("Freecam requires single-player");return;}
+            camera=camera==null?p.getEyePosition():null;
+         }
+         case 4 -> map=!map;
+         case 5 -> mark(mc,false);
+         case 6 -> armor=!armor;
+         case 7 -> tool=!tool;
+         case 8 -> totem=!totem;
+         case 9 -> {
+            var a=p.getAbilities();
+            if(!a.mayfly||p.isSpectator()){notifyUser("Flight unavailable in this mode");return;}
+            a.flying=!a.flying;p.onUpdateAbilities();
+         }
+         case 10 -> autoSprint=!autoSprint;
+         case 11 -> {mc.options.toggleCrouch().set(!mc.options.toggleCrouch().get());mc.options.save();}
+         case 12 -> coordinates=!coordinates;
+         case 13 -> aura=!aura;
+      }
+   }
+   private void assist(Minecraft mc){
+      var p=mc.player;
+      if(noteTicks>0)noteTicks--;
+      if(p==null||mc.level==null||mc.gameMode==null||!p.isAlive()){camera=null;return;}
+      if(mc.gui.screen()!=null||mc.isPaused())return;
+      var opt=mc.options;
+      if(camera!=null){
+         if(!mc.isLocalServer()){camera=null;return;}
+         double f=(opt.keyUp.isDown()?1:0)-(opt.keyDown.isDown()?1:0);
+         double s=(opt.keyRight.isDown()?1:0)-(opt.keyLeft.isDown()?1:0);
+         double y=(opt.keyJump.isDown()?1:0)-(opt.keyShift.isDown()?1:0);
+         double a=Math.toRadians(p.getYRot());
+         Vec3 dir=new Vec3(-Math.sin(a)*f-Math.cos(a)*s,y,Math.cos(a)*f-Math.sin(a)*s);
+         camera=camera.add(dir.normalize().scale(opt.keySprint.isDown()?1.3:0.48));
+         return;
+      }
+      if(p.isSpectator()||p.isUsingItem()||p.containerMenu!=p.inventoryMenu)return;
+      var inv=p.getInventory();
+      if(swapDelay>0)swapDelay--;
+      if(totem&&swapDelay==0&&p.getOffhandItem().isEmpty()&&p.inventoryMenu.getCarried().isEmpty()){
+         for(int i=0;i<36;i++)if(inv.getItem(i).is(net.minecraft.world.item.Items.TOTEM_OF_UNDYING)){
+            mc.gameMode.handleContainerInput(p.inventoryMenu.containerId,i<9?36+i:i,40,net.minecraft.world.inventory.ContainerInput.SWAP,p);
+            swapDelay=15;break;
+         }
+      }
+      if(tool&&opt.keyAttack.isDown()&&mc.hitResult instanceof net.minecraft.world.phys.BlockHitResult hit
+            &&hit.getType()==net.minecraft.world.phys.HitResult.Type.BLOCK&&!p.isCreative()){
+         var state=mc.level.getBlockState(hit.getBlockPos());
+         int best=inv.getSelectedSlot();
+         float score=inv.getItem(best).getDestroySpeed(state);
+         for(int i=0;i<9;i++){
+            var item=inv.getItem(i);
+            if(state.requiresCorrectToolForDrops()&&!item.isCorrectToolForDrops(state))continue;
+            float speed=item.getDestroySpeed(state);
+            if(speed>score||(state.requiresCorrectToolForDrops()&&!inv.getItem(best).isCorrectToolForDrops(state))){
+               best=i;score=speed;
+            }
+         }
+         if(inv.getSelectedSlot()!=best)inv.setSelectedSlot(best);
+      }
+   }
+   private void hud(Minecraft mc,GuiGraphicsExtractor g){
+      var p=mc.player;
+      if(noteTicks>0)g.centeredText(mc.font,note,g.guiWidth()/2,g.guiHeight()-70,GREEN);
+      if(camera!=null)g.text(mc.font,"Freecam   /   WASD + Space + Shift",6,44,GREEN);
+      if(armor){
+         int y=58;
+         for(var slot:new net.minecraft.world.entity.EquipmentSlot[]{net.minecraft.world.entity.EquipmentSlot.HEAD,
+            net.minecraft.world.entity.EquipmentSlot.CHEST,net.minecraft.world.entity.EquipmentSlot.LEGS,net.minecraft.world.entity.EquipmentSlot.FEET}){
+            var item=p.getItemBySlot(slot);
+            if(item.isEmpty()||item.getMaxDamage()==0)continue;
+            int pct=100*(item.getMaxDamage()-item.getDamageValue())/item.getMaxDamage();
+            g.text(mc.font,slot.name()+" "+pct+"%",6,y,pct<20?0xFFFF806A:GREEN);y+=11;
+         }
+      }
+      var cam=mc.gameRenderer.mainCamera();
+      for(int i=0;i<marks.size();i++){
+         Vec3 point=Vec3.atCenterOf(marks.get(i));
+         if(point.subtract(cam.position()).dot(new Vec3(cam.forwardVector()))<=0.05)continue;
+         Vec3 q=mc.gameRenderer.projectPointToScreen(point);
+         if(Math.abs(q.x)<=1&&Math.abs(q.y)<=1)g.centeredText(mc.font,"W"+(i+1)+"  "+(int)point.distanceTo(p.position())+"m",
+             (int)((1+q.x)*g.guiWidth()/2),(int)((1-q.y)*g.guiHeight()/2),0xFFFFDC6B);
+      }
+      if(!map)return;
+      int l=g.guiWidth()-60,t=15;
+      BlockPos pos=p.blockPosition();
+      for(int n=0;n<3;n++){
+         int r=stripe++%25;
+         for(int x=0;x<25;x++){
+            int bx=pos.getX()+2*(x-12),bz=pos.getZ()+2*(r-12);
+            int col=0xFF27303C;
+            if(mc.level.hasChunkAt(bx,bz)){
+               int y=mc.level.getHeight(net.minecraft.world.level.levelgen.Heightmap.Types.WORLD_SURFACE,bx,bz)-1;
+               if(mc.level.dimensionType().hasCeiling()){
+                  y=pos.getY()+3;
+                  while(y>pos.getY()-9&&mc.level.getBlockState(new BlockPos(bx,y,bz)).isAir())y--;
+               }
+               BlockPos b=new BlockPos(bx,y,bz);
+               int rgb=mc.level.getBlockState(b).getMapColor(mc.level,b).col;
+               if(rgb!=0)col=0xFF000000|rgb;
+            }
+            colors[r*25+x]=col;
+         }
+      }
+      g.fill(l-2,t-2,l+52,t+52,0xFF10151F);
+      for(int i=0;i<625;i++){
+         int x=l+2*(i%25),y=t+2*(i/25);g.fill(x,y,x+2,y+2,colors[i]);
+      }
+      for(BlockPos b:marks){
+         int x=l+25+(b.getX()-pos.getX())/2,y=t+25+(b.getZ()-pos.getZ())/2;
+         if(x>=l&&x<l+50&&y>=t&&y<t+50)g.fill(x-1,y-1,x+2,y+2,0xFFFFDC6B);
+      }
+      g.fill(l+23,t+23,l+27,t+27,0xFF102030);
+      g.fill(l+24,t+24,l+26,t+26,GREEN);
+      g.centeredText(mc.font,"N",l+25,t-11,GREEN);
+   }
+
+   void tick(Minecraft mc){
+      if(!loaded)restore();
+      var p=mc.player;
+      if(session!=mc.level){
+         if(session!=null) clear();
+         session=mc.level; if(session!=null)loadMarks(mc);
+      }
+      assist(mc);
+      if(camera!=null||!aura||p==null||mc.gameMode==null||mc.level==null||mc.gui.screen()!=null
+            ||mc.isPaused()||!p.isAlive()||p.isSpectator()||p.isUsingItem()
+            ||p.getAttackStrengthScale(0)<1||mc.options.keyAttack.isDown())return;
+      net.minecraft.world.entity.LivingEntity target=null;
+      double best=Double.MAX_VALUE;
+      for(var e:mc.level.getEntitiesOfClass(net.minecraft.world.entity.LivingEntity.class,p.getBoundingBox().inflate(4))){
+         if(e==p||!e.isAlive()||e.isSpectator()||!e.isAttackable()||p.isAlliedTo(e))continue;
+         if(!(e instanceof net.minecraft.world.entity.monster.Enemy)
+            && !(players && e instanceof net.minecraft.world.entity.player.Player other && !other.isCreative()))continue;
+         double d=p.distanceToSqr(e);
+         if(d<best&&p.isWithinEntityInteractionRange(e,0.0)&&p.hasLineOfSight(e)){
+            best=d;target=e;
+         }
+      }
+      if(target!=null){
+         mc.gameMode.attack(p,target);
+         p.swing(net.minecraft.world.InteractionHand.MAIN_HAND);
+      }
+   }
+   private void reset(){
+      cells.clear();found.clear();shown.clear();current=limit=0;next=rescan=0;
+      lookup.clear();
+      for(Ore o:selected)for(Block b:o.blocks)lookup.put(b,o);
+   }
+   void clear(){
+      if(session!=null||world!=null){
+         camera=null;zoom=1;marks.clear();session=world=null;masked=Collections.emptySet();aura=players=false;reset();
+      }
+   }
+   void toggle(Minecraft mc){
+      world=world==null?mc.level:null;
+      reset();refresh(mc);
+   }
+   private void refresh(Minecraft mc){
+      Set<Block> mask=new HashSet<>();
+      if(world!=null){
+         mask.addAll(terrain);
+         if(focus&&!terrain.isEmpty())for(Ore o:Ore.values())
+            if(!selected.contains(o))Collections.addAll(mask,o.blocks);
+      }
+      if(!mask.equals(masked)){
+         masked=mask;
+         if(mc.level!=null)mc.levelExtractor.allChanged();
+      }
+   }
+
+   Screen menu(){return new Panel();}
+   private final class Panel extends Screen {
+      private int page,left,top;
+      private static final int MINT=0xFF63F5C4;
+      Panel(){super(Component.literal("CarbonClient"));}
+      private void row(int x,int y,int w,String name,boolean enabled,int color,Runnable action){
+         var face=this.font;
+         addRenderableWidget(new Button(left+x,top+y,w,20,Component.literal(name),
+            b->{action.run();save();if(minecraft.gui.screen()==this)rebuildWidgets();},supplier->supplier.get()){
+            protected void extractContents(GuiGraphicsExtractor g,int mx,int my,float dt){
+               int x=getX(),y=getY(),end=x+getWidth();
+               g.fill(x,y,end,y+20,isHoveredOrFocused()?0xFF314050:enabled?0xFF203838:0xFF1D2430);
+               g.fill(x,y,x+2,y+20,enabled?color:0xFF455164);
+               g.text(face,getMessage(),x+7,y+6,enabled?color:0xFFE1E6EF,false);
+               if(color==0)g.text(face,">",end-12,y+6,MINT,false);
+               else {
+                  g.fill(end-23,y+6,end-5,y+14,enabled?color:0xFF485468);
+                  int px=enabled?end-12:end-22;
+                  g.fill(px,y+7,px+6,y+13,enabled?0xFF102326:0xFFCED6DF);
+               }
+            }
+         });
+      }
+      private void rock(int y,String name,Block block){
+         row(110,y,188,name,terrain.contains(block),MINT,()->{
+            if(!terrain.remove(block))terrain.add(block);
+            refresh(minecraft);
+         });
+      }
+      protected void init(){
+         left=width/2-155;top=height/2-99;
+         row(10,39,90,"X-ray",false,0,()->page=0);
+         row(10,60,90,"Terrain",false,0,()->page=1);
+         row(10,81,90,"Combat",false,0,()->page=2);
+         row(10,102,90,"Utility",false,0,()->page=3);
+         row(10,123,90,"Visual",false,0,()->page=4);
+         row(10,144,90,"Keys",false,0,()->{binding=-1;page=5;});
+         row(10,167,90,"Done",false,0,this::onClose);
+         if(page==0){
+            row(110,39,188,"X-ray",world!=null,MINT,()->toggle(minecraft));
+            int i=0;
+            for(Ore o:Ore.values()){
+               row(110+95*(i%2),62+21*(i/2),93,o==Ore.DEBRIS?"Debris":o==Ore.QUARTZ?"Quartz":o.label,
+                  selected.contains(o),o.color,()->{
+                     if(!selected.remove(o))selected.add(o);
+                     reset();refresh(minecraft);
+                  });i++;
+            }
+            row(205,167,93,"Terrain",false,0,()->page=1);
+         }else if(page==1){
+            rock(39,"Hide netherrack",Blocks.NETHERRACK);
+            rock(63,"Hide stone",Blocks.STONE);
+            rock(87,"Hide deepslate",Blocks.DEEPSLATE);
+            row(110,111,188,"Hide other ores",focus,MINT,()->{focus=!focus;refresh(minecraft);});
+         }else if(page==2){
+            row(110,39,188,"Kill Aura",aura,MINT,()->aura=!aura);
+            row(110,63,188,"Include players",players,0xFFFFB066,()->players=!players);
+         }else if(page==3){
+            mod(0,0,10,autoSprint);mod(1,0,11,minecraft.options.toggleCrouch().get());
+            mod(0,1,7,tool);mod(1,1,8,totem);
+            mod(0,2,9,minecraft.player.getAbilities().flying);
+            mod(1,2,3,camera!=null);
+            row(110,111,188,"Request seed   /   /seed",false,0,()->{
+               if(minecraft.getConnection()!=null){onClose();minecraft.getConnection().sendCommand("seed");}
+            });
+            row(110,135,188,"Audio / resource packs",false,0,()->minecraft.gui.setScreen(
+               new net.minecraft.client.gui.screens.packs.PackSelectionScreen(minecraft.getResourcePackRepository(),
+               packs->{minecraft.options.updateResourcePacks(packs);minecraft.gui.setScreen(this);},
+               minecraft.getResourcePackDirectory(),Component.literal("CarbonClient / Resource packs"))));
+         }else if(page==4){
+            mod(0,0,2,bright);mod(1,0,4,map);
+            mod(0,1,6,armor);mod(1,1,12,coordinates);
+            mod(0,2,1,zoom>1);
+            row(205,87,93,"Lens  "+scale+"x",false,0,()->{scale=scale==6?2:scale+1;if(zoom>1)zoom=scale;});
+            row(110,111,188,"Save waypoint   "+marks.size()+" / 5",false,0,()->mark(minecraft,false));
+            row(110,135,188,"Undo last waypoint",false,0,()->mark(minecraft,true));
+         }else{
+            for(int n=0;n<keys.length;n++){
+               final int i=n;
+               String label=names[i]+"  "+(binding==i?"...":keys[i]==0?"-":Character.toString((char)keys[i]));
+               row(110+95*(i%2),39+(i/2)*21,93,label,false,0,()->binding=i);
+            }
+         }
+      }
+      private int binding=-1;
+      private void mod(int c,int r,int id,boolean on){
+         row(110+95*c,39+24*r,93,names[id],on,MINT,()->activate(minecraft,id));
+      }
+      public boolean keyPressed(net.minecraft.client.input.KeyEvent event){
+         if(page!=5||binding<0)return super.keyPressed(event);
+         int k=event.key();
+         if(k==256){binding=-1;rebuildWidgets();return true;}
+         if(k==259||k==261)k=0;
+         else if(k<65||k>90){notifyUser("Choose A-Z or Backspace to clear");return true;}
+         for(int i=0;i<keys.length;i++)if(keys[i]==k)keys[i]=0;
+         keys[binding]=k;binding=-1;save();rebuildWidgets();return true;
+      }
+      public void extractRenderState(GuiGraphicsExtractor g,int x,int y,float dt){
+         int l=left,t=top;
+         g.fill(l-3,t-3,l+313,t+202,0x8010141B);
+         g.fill(l,t,l+310,t+198,0xFF10151F);
+         g.fill(l,t,l+310,t+2,MINT);
+         g.fill(l,t+32,l+310,t+33,0xFF2B3646);
+         g.text(font,"CarbonClient",l+11,t+13,MINT,false);
+         g.text(font,new String[]{"ORE FILTERS","TERRAIN","COMBAT","UTILITY","VISUAL","KEYS  /  A-Z"}[page],l+110,t+13,0xFFEAF2FC,false);
+         g.text(font,"v2",l+282,t+13,0xFF92A3BA,false);
+         g.fill(l+6,t+39+21*page,l+8,t+59+21*page,MINT);
+         if(page==1){
+            g.text(font,"Active while X-ray is on.",l+111,t+144,0xFFA6BACD,false);
+            g.text(font,"Solid blocks still stop movement.",l+111,t+158,0xFFA6BACD,false);
+         }
+         if(page==2){
+            g.text(font,"Nearest visible enemy in reach.",l+111,t+99,0xFFA6BACD,false);
+            g.text(font,"Use only where allowed.",l+111,t+113,0xFFA6BACD,false);
+         }
+         if(page==3||page==4)g.text(font,page==3?"Fly requires permission.":"Waypoints save per dimension.",l+111,t+169,0xFFA6BACD,false);
+         if(noteTicks>0)g.centeredText(font,note,width/2,t+202,MINT);
+         super.extractRenderState(g,x,y,dt);
+      }
+   }
+   private static double gap(double value,int section){
+      double start=section*16+.5;
+      double delta=Math.max(0,Math.max(start-value,value-start-15));
+      return delta*delta;
+   }
+   // Visit loaded 16-cube sections nearest first, including every vertical level.
+   private void begin(Vec3 eye){
+      anchor=eye;current=0;found.clear();cells.clear();
+      int cx=((int)Math.floor(eye.x))>>4,cz=((int)Math.floor(eye.z))>>4;
+      for(int x=cx-3;x<=cx+3;x++)for(int z=cz-3;z<=cz+3;z++){
+         if(!world.hasChunkAt(x*16,z*16))continue;
+         double dxz=gap(eye.x,x)+gap(eye.z,z);
+         for(int y=world.getMinSectionY();y<=world.getMaxSectionY();y++)
+            cells.add(new Cell(x,y,z,dxz+gap(eye.y,y)));
+      }
+      cells.sort(Comparator.comparingDouble(Cell::minDistance));
+   }
+   private void scan(Vec3 eye,long now){
+      if(lookup.isEmpty()||now<rescan)return;
+      if(cells.isEmpty()||anchor.distanceToSqr(eye)>256)begin(eye);
+      int budget=3,visited=0;
+      while(current<cells.size()&&budget>0&&visited++<48){
+         Cell c=cells.get(current++);
+         if(found.size()==MAX&&c.minDistance>found.get(MAX-1).distance){current=cells.size();break;}
+         var chunk=world.getChunkSource().getChunk(c.x,c.z,net.minecraft.world.level.chunk.status.ChunkStatus.FULL,false);
+         if(chunk==null)continue;
+         var section=chunk.getSection(c.y-world.getMinSectionY());
+         if(section.hasOnlyAir()||!section.maybeHas(s->lookup.containsKey(s.getBlock())))continue;
+         budget--;
+         for(int j=0;j<4096;j++){
+            int x=j&15,z=(j>>4)&15,y=j>>8;
+            Ore o=lookup.get(section.getBlockState(x,y,z).getBlock());
+            if(o==null)continue;
+            x+=16*c.x;y+=16*c.y;z+=16*c.z;
+            double d=anchor.distanceToSqr(x+.5,y+.5,z+.5);
+            int i=0;
+            while(i<found.size()&&found.get(i).distance<=d)i++;
+            if(i<MAX){
+               found.add(i,new Hit(new BlockPos(x,y,z),o,d));
+               if(found.size()>MAX)found.remove(MAX);
+            }
+         }
+      }
+      if(current>=cells.size()){
+         shown.clear();shown.addAll(found);cells.clear();
+         limit=Math.min(limit,shown.size());rescan=now+400;
+      }
+   }
+   void draw(Minecraft mc,GuiGraphicsExtractor g){
+      if(mc.player==null)return;
+      hud(mc,g);
+      if(coordinates){
+         BlockPos pos=mc.player.blockPosition();
+         g.text(mc.font,"XYZ  "+pos.getX()+"  "+pos.getY()+"  "+pos.getZ(),6,19,0xFFE3EBF4);
+      }
+      if(aura)g.text(mc.font,"Kill Aura",6,32,0xFFFFB066);
+      if(world==null)return;
+      if(world!=mc.level){clear();return;}
+      long now=net.minecraft.util.Util.getMillis();
+      scan(mc.player.getEyePosition(),now);
+      if(limit<shown.size()&&now>=next){limit++;next=now+350;}
+      var camera=mc.gameRenderer.mainCamera();
+      Vec3 eye=camera.position(),forward=new Vec3(camera.forwardVector());
+      int w=g.guiWidth(),h=g.guiHeight();
+      int[] ys=new int[MAX];
+      for(int i=0;i<limit;i++){
+         Hit hit=shown.get(i);
+         if(!world.hasChunkAt(hit.pos)||lookup.get(world.getBlockState(hit.pos).getBlock())!=hit.ore)continue;
+         Vec3 p=Vec3.atCenterOf(hit.pos);
+         if(p.subtract(eye).dot(forward)<=0.05)continue;
+         Vec3 ndc=mc.gameRenderer.projectPointToScreen(p);
+         if(Math.abs(ndc.x)>1||Math.abs(ndc.y)>1)continue;
+         int sx=(int)((1+ndc.x)*w/2),sy=(int)((1-ndc.y)*h/2);
+         int color=hit.ore.color;
+         g.fill(sx-4,sy-4,sx+5,sy+5,0xCC16131D);
+         g.fill(sx-2,sy-2,sx+3,sy+3,color);
+         String text=hit.ore.label+" "+(int)eye.distanceTo(p)+"m";
+         int tx=Math.max(2,Math.min(w-mc.font.width(text)-3,sx+7)),ty=Math.max(18,sy-4);
+         for(int j=0;j<i;j++)if(ys[j]>0&&Math.abs(ty-ys[j])<11){ty=ys[j]+11;j=-1;}
+         ys[i]=ty;
+         if(ty<h-9)g.text(mc.font,text,tx,ty,color);
+      }
+      g.text(mc.font,"CarbonClient  /  X-ray  /  "+(selected.isEmpty()?"Select ores with *":limit+" of 8")+"  /  * settings",6,6,0xFF63F5C4);
+   }
+}
diff --git a/game/src/main/java/net/minecraft/client/gui/Gui.java b/game/src/main/java/net/minecraft/client/gui/Gui.java
index 988bf432..6b1bc58c 100644
--- a/game/src/main/java/net/minecraft/client/gui/Gui.java
+++ b/game/src/main/java/net/minecraft/client/gui/Gui.java
@@ -61,6 +61,11 @@ import org.jspecify.annotations.Nullable;
 import org.slf4j.Logger;
 
 public class Gui {
+   private final DebrisOverlay debris = new DebrisOverlay();
+
+   public void openOreMenu() { this.setScreen(debris.menu()); }
+   public boolean carbonKey(int key){return debris.key(this.minecraft,key);}
+   public void toggleDebris() { debris.toggle(this.minecraft); }
    private static final Logger LOGGER = LogUtils.getLogger();
    private static final Component SOCIAL_INTERACTIONS_NOT_AVAILABLE = Component.translatable("multiplayer.socialInteractions.not_available");
    public static final Component SAVING_LEVEL = Component.translatable("menu.savingLevel");
@@ -91,6 +96,7 @@ public class Gui {
    }
 
    public void tick() {
+      this.debris.tick(this.minecraft);
       ProfilerFiller profiler = Profiler.get();
       this.chatListener.tick();
       this.hud.tick(this.minecraft.isPaused());
@@ -147,10 +153,12 @@ public class Gui {
       int yMouse = (int)this.minecraft.mouseHandler.getScaledYPos(this.minecraft.getWindow());
       profiler.push("gui");
       this.guiRenderState.reset();
+      if (this.minecraft.level == null) this.debris.clear();
       GuiGraphicsExtractor graphics = new GuiGraphicsExtractor(this.minecraft, this.guiRenderState, xMouse, yMouse);
       if (shouldRenderLevel) {
          profiler.push("hud");
          this.hud.extractRenderState(graphics, deltaTracker);
+         this.debris.draw(this.minecraft, graphics);
          profiler.pop();
       }
 
diff --git a/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java b/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
index 8fd77521..c83fed98 100644
--- a/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
+++ b/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
@@ -354,7 +354,7 @@ public class TitleScreen extends Screen {
          this.splash.extractRenderState(graphics, this.width, this.font, widgetFade);
       }
 
-      String versionString = "Minecraft " + SharedConstants.getCurrentVersion().name();
+      String versionString = "CarbonClient " + SharedConstants.getCurrentVersion().name();
       if (this.minecraft.isDemo()) {
          versionString = versionString + " Demo";
       }
@@ -365,8 +365,7 @@ public class TitleScreen extends Screen {
 
       if (net.lax1dude.eaglercraft.v1_8.minecraft.EaglerHosted.isActive()) {
          // Eagler branding (kept minimal per Matej)
-         graphics.text(this.font, Component.translatableWithFallback("eagler.menu.brand", "Eaglercraft %s",
-                  net.lax1dude.eaglercraft.v1_8.EaglercraftVersion.projectForkVersion),
+         graphics.text(this.font, Component.literal("CarbonClient   /   26.2"),
             2, this.height - 20, ARGB.white(widgetFade));
          graphics.text(this.font, Component.translatableWithFallback("eagler.menu.rewrittenBy", "Rewritten by %s",
                   net.lax1dude.eaglercraft.v1_8.EaglercraftVersion.projectForkVendor),
diff --git a/game/src/main/java/net/minecraft/client/player/KeyboardInput.java b/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
index e27c6afb..b271e39a 100644
--- a/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
+++ b/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
@@ -21,6 +21,7 @@ public class KeyboardInput extends ClientInput {
 
    @Override
    public void tick() {
+      if(net.minecraft.client.gui.DebrisOverlay.camera!=null){ this.keyPresses=Input.EMPTY; this.moveVector=Vec2.ZERO; return; }
       this.keyPresses = new Input(
          this.options.keyUp.isDown(),
          this.options.keyDown.isDown(),
diff --git a/game/src/main/java/net/minecraft/client/player/LocalPlayer.java b/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
index e16c6c37..391d54ad 100644
--- a/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
+++ b/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
@@ -824,7 +824,7 @@ public class LocalPlayer extends AbstractClientPlayer {
             }
          }
 
-         if (this.input.keyPresses.sprint()) {
+         if (this.input.keyPresses.sprint() || net.minecraft.client.gui.DebrisOverlay.autoSprint) {
             this.setSprinting(true);
          }
       }
diff --git a/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java b/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
index 083098f6..eb89463e 100644
--- a/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
+++ b/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
@@ -79,6 +79,7 @@ public class LightmapRenderStateExtractor {
                renderState.nightVisionEffectIntensity = 0.0F;
             }
 
+            if(net.minecraft.client.gui.DebrisOverlay.bright){renderState.nightVisionEffectIntensity=1.0F;renderState.brightness=1.0F;}
             renderState.nightVisionColor = ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.NIGHT_VISION_COLOR, partialTicks));
             renderState.bossOverlayWorldDarkening = this.renderer.bossOverlayWorldDarkening(partialTicks);
             profiler.pop();
diff --git a/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java b/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
index 9c5b0bd8..22475d4d 100644
--- a/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
+++ b/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
@@ -39,8 +39,9 @@ public class RenderSectionRegion implements BlockAndTintGetter {
    }
 
    public BlockState getBlockState(final int x, final int y, final int z) {
-      return this.getSection(SectionPos.blockToSectionCoord(x), SectionPos.blockToSectionCoord(y), SectionPos.blockToSectionCoord(z))
+      BlockState state = this.getSection(SectionPos.blockToSectionCoord(x), SectionPos.blockToSectionCoord(y), SectionPos.blockToSectionCoord(z))
          .getBlockState(x, y, z);
+      return net.minecraft.client.gui.DebrisOverlay.filter(state);
    }
 
    @Override
PATCH
git diff --check
npm ci --ignore-scripts
sed -i "s/<title>.*<\/title>/<title>CarbonClient v2 - 26.2<\/title>/" target_teavm_wasm_gc/src/web/index.html
# The pinned source ships neither external audio archive. Keep the server,
# remove the missing audio from the browser manifest and skip music export.
sed -i '/{ url: "sounds\.epk/d' target_teavm_wasm_gc/src/web/index.html
sed -i '
  /const sounds = read("sounds.epk");/d
  s/if (!fs.existsSync(musicSource))/if (withMusic \&\& !fs.existsSync(musicSource))/
  /payloadTag("eag-inline-sounds", sounds)/d
  /"sounds.epk": "eag-inline-sounds"/d
  /console.log(.*sounds.epk:/d
  s/if (withoutMusic \&\& !liteBuild) {/if (withoutMusic \&\& !liteBuild \&\& fs.existsSync(musicSource)) {/
' wasm-toolchain/build-single-html.js
node --check wasm-toolchain/build-single-html.js
if [[ ${1:-} == prepare ]]; then exit 0; fi
python3 "$dest/../audio.py"
if [[ ${1:-} == compile ]]; then
  sed -i '/^const diagnosticMarker =/i process.exit(0);' wasm-toolchain/build-single-html.js
  npm run build:single -- --fast-package
  mkdir "$dest/../compiled"
  cp -L target_teavm_wasm_gc/build/web/{index.html,classes.wasm-runtime.js,worker-bootstrap.js,classes.wasm,mesh-worker.wasm,server-worker.wasm,assets.epk} "$dest/../compiled/"
  exit 0
fi
npm run build:single -- --fast-package --output "$dest/Ancient-Debris.html"
echo "Open $dest/Ancient-Debris.html"
