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
diff --git a/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/SingleplayerServerController26.java b/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/SingleplayerServerController26.java
index e0688cfd..5f4b7d19 100644
--- a/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/SingleplayerServerController26.java
+++ b/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/SingleplayerServerController26.java
@@ -74,6 +74,7 @@ public class SingleplayerServerController26 {
 	private static int lastSimulationDistance = -1;
 	private static float lastEntityScale = Float.NaN;
 	private static boolean lastPaused = false;
+	private static boolean lastCarbonFire;
 	// Keep the authoritative server at its small bootstrap distance until the client has
 	// actually compiled the player's center section. Expanding earlier lets distance-four
 	// lighting/worldgen bury the 3x3 terrain needed to close the loading screen.
@@ -748,13 +749,18 @@ public class SingleplayerServerController26 {
 		 * also covers pause-on-focus-loss. Bootstrap must stay unpaused until the
 		 * worker is ready; a LAN host opening a menu must not freeze every guest.
 		 */
-		if(render != lastRenderDistance || simulation != lastSimulationDistance
+		boolean fire = state == STATE_READY && mc.isLocalServer() && !serverPublished
+				&& net.minecraft.client.gui.DebrisOverlay.fireRequested;
+		if(fire != lastCarbonFire || render != lastRenderDistance || simulation != lastSimulationDistance
 				|| entityScale != lastEntityScale || paused != lastPaused) {
 			lastRenderDistance = render;
 			lastSimulationDistance = simulation;
 			lastEntityScale = entityScale;
 			lastPaused = paused;
-			sendIPCPacket(new IPCPacket20OptionsSnapshot(render, simulation, entityScale, paused));
+			lastCarbonFire = fire;
+			IPCPacket20OptionsSnapshot snapshot = new IPCPacket20OptionsSnapshot(render, simulation, entityScale, paused);
+			snapshot.carbonFire = fire;
+			sendIPCPacket(snapshot);
 		}
 	}
 
diff --git a/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/server/EaglerIntegratedServerWorker26.java b/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/server/EaglerIntegratedServerWorker26.java
index 82e7dcd5..a7d3a36b 100644
--- a/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/server/EaglerIntegratedServerWorker26.java
+++ b/game/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/server/EaglerIntegratedServerWorker26.java
@@ -422,6 +422,7 @@ public class EaglerIntegratedServerWorker26 {
 			break;
 		case IPCPacket20OptionsSnapshot.ID: {
 			IPCPacket20OptionsSnapshot pkt = (IPCPacket20OptionsSnapshot) packet;
+			if(server != null) server.carbonFire = pkt.carbonFire && !server.isPublished();
 			EaglerServerState.updateFromSnapshot(pkt.renderDistance, pkt.simulationDistance,
 					pkt.entityDistanceScaling, pkt.pauseRequested);
 			break;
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
index e9129f76..b7baa7e7 100644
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
@@ -2619,6 +2620,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
          this.setScreenAndShow(screen);
          this.isLocalServer = false;
+         net.minecraft.client.gui.DebrisOverlay.fireRequested = false;
          this.updateLevelInEngines(null, stopSound);
          if (hadWorldState && !keepResourcePacks) {
             // Final remote/local disconnect: unlike a transient server reconfiguration,
diff --git a/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java b/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java
new file mode 100644
index 00000000..7f9b6d10
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java
@@ -0,0 +1,228 @@
+package net.minecraft.client.gui;
+
+import java.util.*;
+import net.minecraft.client.Minecraft;
+import net.minecraft.client.gui.components.Button;
+import net.minecraft.client.gui.components.EditBox;
+import net.minecraft.client.gui.screens.Screen;
+import net.minecraft.client.input.KeyEvent;
+import net.minecraft.client.input.MouseButtonEvent;
+import net.minecraft.core.BlockPos;
+import net.minecraft.network.chat.Component;
+import net.minecraft.world.level.material.MapColor;
+import net.minecraft.world.level.levelgen.Heightmap;
+import net.minecraft.world.phys.Vec3;
+import net.lax1dude.eaglercraft.v1_8.EagRuntime;
+
+final class CarbonAtlas {
+   private static final int MINT=0xff63f5c4, GOLD=0xffffd06b;
+   private record Pin(BlockPos pos,String name,boolean death){}
+   private final List<Pin> pins=new ArrayList<>();
+   private final Map<Long,byte[]> tiles=new HashMap<>();
+   private final Set<Long> dirty=new HashSet<>();
+   private String scope="";
+   private int row,clock;
+   private boolean died,storageError;
+   boolean banners=true,deaths=true;
+   int count(){return pins.size();}
+   private static long id(int x,int z){return ((long)x<<32) ^ (z&0xffffffffL);}
+   private String tileKey(long key){return scope+".t."+Long.toHexString(key);}
+   private byte[] load(String key){
+      try{return EagRuntime.getStorage(key);}catch(Exception e){storageError=true;return null;}
+   }
+   private void store(String name,byte[] value){
+      try{
+         EagRuntime.setStorage(name,value);
+         if(!Arrays.equals(load(name),value))storageError=true;
+      }catch(Exception e){storageError=true;}
+   }
+   void flush(){
+      for(long k:dirty)store(tileKey(k),tiles.get(k));
+      dirty.clear();
+   }
+   void openWorld(String name){
+      flush();scope=name;tiles.clear();pins.clear();died=storageError=false;
+      byte[] raw=load(scope);
+      if(raw==null)return;
+      for(String line:new String(raw,java.nio.charset.StandardCharsets.UTF_8).split(";")){
+         String[] a=line.split(",",5);
+         if(a.length<3)continue;
+         try{
+            BlockPos b=new BlockPos(Integer.parseInt(a[0]),Integer.parseInt(a[1]),Integer.parseInt(a[2]));
+            pins.add(new Pin(b,a.length==5?a[4]:"Waypoint "+(pins.size()+1),a.length>=4&&a[3].equals("1")));
+         }catch(NumberFormatException ignored){}
+      }
+   }
+   private void save(){
+      StringBuilder b=new StringBuilder();
+      for(Pin pin:pins)b.append(pin.pos.getX()).append(',').append(pin.pos.getY()).append(',').append(pin.pos.getZ())
+         .append(',').append(pin.death?1:0).append(',').append(pin.name.replace(';',' ')).append(';');
+      store(scope,b.toString().getBytes(java.nio.charset.StandardCharsets.UTF_8));
+   }
+   private byte[] tile(int x,int z){
+      long k=id(x>>4,z>>4);
+      byte[] data=tiles.get(k);
+      if(data==null){
+         data=load(tileKey(k));
+         if(data==null||data.length!=256)data=new byte[256];
+         tiles.put(k,data);
+      }
+      return data;
+   }
+   void tick(Minecraft mc){
+      var p=mc.player;var w=mc.level;
+      if(p==null||w==null||scope.isEmpty())return;
+      if(p.isDeadOrDying()){
+         if(!died&&deaths){pins.add(new Pin(p.blockPosition(),"Death "+(pins.size()+1),true));save();}
+         died=true;return;
+      }
+      died=false;
+      if(mc.isPaused())return;
+      var pos=p.blockPosition();
+      // Record a circular footprint at the player's feet, never the detached camera.
+      for(int n=0;n<3;n++){
+         int dz=row++%33-16,z=pos.getZ()+dz;
+         for(int dx=-16;dx<=16;dx++){
+            int x=pos.getX()+dx;
+            if(dx*dx+dz*dz>256||!w.hasChunkAt(x,z))continue;
+            int y=w.getHeight(Heightmap.Types.WORLD_SURFACE,x,z)-1;
+            if(w.dimensionType().hasCeiling()){
+               y=pos.getY()+2;
+               while(y>pos.getY()-24&&w.getBlockState(new BlockPos(x,y,z)).isAir())y--;
+            }
+            BlockPos at=new BlockPos(x,y,z);
+            var state=w.getBlockState(at);
+            var color=state.getMapColor(w,at);
+            if(color.id==0)continue;
+            int shade=((x*7349^z*821^y*137)&7)<3?2:1;
+            if(!w.dimensionType().hasCeiling()&&w.hasChunkAt(x,z-1)){
+               int prev=w.getHeight(Heightmap.Types.WORLD_SURFACE,x,z-1)-1;
+               if(y!=prev)shade=y>prev?2:0;
+            }
+            byte value=(byte)((color.id<<2)|shade);
+            byte[] data=tile(x,z);int index=(z&15)*16+(x&15);
+            if(data[index]!=value){data[index]=value;dirty.add(id(x>>4,z>>4));}
+         }
+      }
+      if(++clock%60==0)flush();
+   }
+   void hud(Minecraft mc,GuiGraphicsExtractor g){
+      if(storageError)g.text(mc.font,"Map storage full or unavailable",6,g.guiHeight()-58,0xffff806a);
+      if(!banners||mc.gui.screen()!=null)return;
+      var cam=mc.gameRenderer.mainCamera();
+      Set<Integer> occupied=new HashSet<>();
+      for(int i=pins.size()-1;i>=0;i--){
+         Pin pin=pins.get(i);Vec3 point=Vec3.atCenterOf(pin.pos);
+         double distance=point.distanceTo(mc.player.position());
+         boolean near=distance<3;
+         Vec3 delta=point.subtract(cam.position());
+         double yaw=Math.atan2(-delta.x,delta.z)-Math.toRadians(cam.yRot());
+         int x=(int)(g.guiWidth()*(.5+Math.atan2(Math.sin(yaw),Math.cos(yaw))/Math.PI));
+         String label=pin.name+"  "+(int)distance+"m";
+         int width=mc.font.width(label)/2+6;
+         x=Math.max(width+2,Math.min(g.guiWidth()-width-2,near?g.guiWidth()/2:x));
+         int y=near?55:7;
+         while(y<85&&!occupied.add(y))y+=15;
+         if(y>=85)break;
+         int c=pin.death?0xffff8585:GOLD;
+         g.fill(x-width,y,x+width,y+13,0xd5101722);
+         g.fill(x-width,y,x+width,y+1,c);
+         g.centeredText(mc.font,label,x,y+3,c);
+      }
+   }
+   void show(Minecraft mc){flush();mc.gui.setScreen(new AtlasScreen(mc.player.blockPosition()));}
+   void create(Minecraft mc){mc.gui.setScreen(new Editor(null,null,mc.player.blockPosition()));}
+   private final class Editor extends Screen{
+      final Screen parent;final Pin existing;final BlockPos point;EditBox field;
+      Editor(Screen parent,Pin pin,BlockPos point){super(Component.literal("Waypoint"));this.parent=parent;existing=pin;this.point=point;}
+      public void onClose(){minecraft.gui.setScreen(parent);}
+      protected void init(){
+         int x=width/2-110,y=height/2;
+         field=addRenderableWidget(new EditBox(font,x,y-18,220,20,Component.literal("Name")));
+         field.setMaxLength(32);field.setValue(existing==null?"":existing.name);setInitialFocus(field);
+         addRenderableWidget(Button.builder(Component.literal("Save"),b->commit()).bounds(x,y+9,108,20).build());
+         addRenderableWidget(Button.builder(Component.literal("Cancel"),b->onClose()).bounds(x+112,y+9,108,20).build());
+         if(existing!=null)addRenderableWidget(Button.builder(Component.literal("Delete waypoint"),b->{pins.remove(existing);save();onClose();}).bounds(x,y+34,220,20).build());
+      }
+      private void commit(){
+         String name=field.getValue().trim().replace(';',' ');
+         if(name.isEmpty())name="Waypoint "+(pins.size()+1);
+         Pin pin=new Pin(point,name,existing!=null&&existing.death);
+         if(existing==null)pins.add(pin);else pins.set(pins.indexOf(existing),pin);
+         save();onClose();
+      }
+      public boolean keyPressed(KeyEvent e){if(e.key()==257){commit();return true;}return super.keyPressed(e);}
+      public void extractRenderState(GuiGraphicsExtractor g,int x,int y,float t){
+         g.fill(width/2-120,height/2-62,width/2+120,height/2+63,0xf5111722);
+         g.centeredText(font,"WAYPOINT   /   "+point.getX()+"  "+point.getY()+"  "+point.getZ(),width/2,height/2-42,MINT);
+         super.extractRenderState(g,x,y,t);
+      }
+   }
+   private final class AtlasScreen extends Screen{
+      double cx,cz;int scale=4;
+      AtlasScreen(BlockPos center){super(Component.literal("CarbonClient Atlas"));center(center);}
+      private void center(BlockPos p){cx=p.getX();cz=p.getZ();}
+      private void zoom(int by){scale=Math.max(1,Math.min(12,scale+by));}
+      private int sx(int x){return width/2+(int)Math.round((x-cx)*scale);}
+      private int sz(int z){return height/2+(int)Math.round((z-cz)*scale);}
+      protected void init(){
+         addRenderableWidget(Button.builder(Component.literal("+ Pin"),b->minecraft.gui.setScreen(new Editor(this,null,minecraft.player.blockPosition()))).bounds(4,height-24,56,20).build());
+         addRenderableWidget(Button.builder(Component.literal("Center"),b->center(minecraft.player.blockPosition())).bounds(62,height-24,55,20).build());
+         addRenderableWidget(Button.builder(Component.literal("-"),b->zoom(-1)).bounds(119,height-24,24,20).build());
+         addRenderableWidget(Button.builder(Component.literal("+"),b->zoom(1)).bounds(145,height-24,24,20).build());
+         addRenderableWidget(Button.builder(Component.literal("Done"),b->onClose()).bounds(width-60,height-24,56,20).build());
+      }
+      public boolean keyPressed(KeyEvent e){if(e.key()==77){onClose();return true;}return super.keyPressed(e);}
+      public boolean mouseScrolled(double x,double y,double dx,double dy){zoom(dy>0?1:-1);return true;}
+      public boolean mouseDragged(MouseButtonEvent e,double x,double y){cx-=x/scale;cz-=y/scale;return true;}
+      public boolean mouseClicked(MouseButtonEvent e,boolean dbl){
+         if(super.mouseClicked(e,dbl))return true;
+         if(e.y()<24||e.y()>height-27)return false;
+         for(int i=pins.size()-1;i>=0;i--){
+            Pin p=pins.get(i);
+            if(Math.abs(e.x()-sx(p.pos.getX()))<7&&Math.abs(e.y()-sz(p.pos.getZ()))<8){
+               minecraft.gui.setScreen(new Editor(this,p,p.pos));return true;
+            }
+         }
+         return true;
+      }
+      public void extractRenderState(GuiGraphicsExtractor g,int mx,int my,float dt){
+         g.fill(0,0,width,height,0xff0e151e);
+         int x0=(int)cx-width/(2*scale)-2,z0=(int)cz-height/(2*scale)-2;
+         for(int tz=z0>>4;tz<=((z0+height/scale+5)>>4);tz++)
+         for(int tx=x0>>4;tx<=((x0+width/scale+5)>>4);tx++){
+            int bx=tx*16,bz=tz*16;
+            byte[] data=tile(bx,bz);
+            for(int i=0;i<256;i++){
+               if(data[i]==0)continue;
+               int x=sx(bx+(i&15))-scale/2,y=sz(bz+(i>>4))-scale/2;
+               if(x>=width||y>=height||x+scale<0||y+scale<0)continue;
+               int c=MapColor.getColorFromPackedId(data[i]);
+               g.fill(x,y,x+scale,y+scale,c);
+               if(scale>=5){
+                  int d=1+((bx+i*17^bz*13)&3)%(scale-2);
+                  g.fill(x+d,y+1,x+d+1,y+3,0x30000000);
+                  g.fill(x+1,y+scale-2,x+3,y+scale-1,0x30ffffff);
+               }
+            }
+         }
+         var me=minecraft.player.blockPosition();
+         int px=sx(me.getX()),py=sz(me.getZ());
+         g.fill(px-4,py-4,px+5,py+5,0xff091321);g.fill(px-2,py-2,px+3,py+3,MINT);
+         for(Pin p:pins){
+            int x=sx(p.pos.getX()),y=sz(p.pos.getZ());
+            if(x<0||x>width||y<0||y>height)continue;
+            int c=p.death?0xffff8484:GOLD;
+            g.fill(x,y-8,x+1,y+2,0xffffffff);g.fill(x+1,y-8,x+7,y-3,c);
+            g.centeredText(font,p.name,x,y-19,c);
+         }
+         g.fill(0,0,width,24,0xff101722);g.fill(0,height-28,width,height,0xff101722);
+         g.text(font,"CARBON  /  ATLAS",8,8,MINT,false);
+         g.centeredText(font,"N   ^",width/2,8,0xffffffff);
+         String info="X "+(int)cx+"   Z "+(int)cz;
+         g.text(font,info,width-font.width(info)-8,8,0xffcbd5db,false);
+         if(width>410)g.text(font,"Drag to pan / Click pin to edit",179,height-18,0xffcbd5db,false);
+         super.extractRenderState(g,mx,my,dt);
+      }
+   }
+}
diff --git a/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
new file mode 100644
index 00000000..987d8607
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
@@ -0,0 +1,649 @@
+package net.minecraft.client.gui;
+import net.minecraft.world.item.*;
+import net.minecraft.world.entity.EquipmentSlot;
+import net.minecraft.core.Direction;
+import net.minecraft.world.level.block.entity.*;
+import net.minecraft.world.InteractionHand;
+import net.minecraft.world.phys.BlockHitResult;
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
+   // Rendering reads the same mask as the chunk mesh snapshot. World and collision data stay unchanged.
+   public static boolean lavaHidden(){return masked.contains(Blocks.LAVA);}
+   public static boolean fireRequested;
+   private static boolean privateGame(Minecraft mc){
+      if(!mc.isLocalServer())return false;
+      var server=mc.getSingleplayerServer();
+      return server!=null?!server.isPublished():
+         !net.lax1dude.eaglercraft.v1_8.sp.SingleplayerServerController26.isServerPublished();
+   }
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
+   final CarbonAtlas atlas=new CarbonAtlas();
+   public static boolean flight,water,safe,bridge,noFog;
+   boolean fps,right=true,tint=true,chests,equip,crystal,sorting,diagonal=true;
+   private String scope="",note="";
+   private int noteTicks,swapDelay,scale=3;
+   private int stripe;
+   private final String[] names={"X-ray","Zoom","Fullbright","Freecam","Atlas","Waypoint","Armor HUD","Auto tool","Auto totem","Fly","Sprint","Sneak","XYZ","Kill Aura","Auto armor","Auto crystal","Jesus","Safe walk","Bridger","FPS","Chests","No fog","Sort bag","Banners","Death pins","Hide lava","Fire res"};
+   private final int[] keys={88,67,66,0,77,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0};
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
+      StringBuilder ext=new StringBuilder();
+      for(boolean f:new boolean[]{fps,right,tint,chests,equip,water,safe,noFog,diagonal,atlas.banners,atlas.deaths})ext.append(f?'1':'0');
+      write("carbon.v3",ext.toString());
+      write("carbon.hideLava",terrain.contains(Blocks.LAVA)?"1":"0");
+   }
+   private void restore(){
+      loaded=true;
+      try{
+         if("1".equals(read("carbon.hideLava")))terrain.add(Blocks.LAVA);
+         String e=read("carbon.v3");if(e.length()==11){fps=e.charAt(0)=='1';right=e.charAt(1)=='1';tint=e.charAt(2)=='1';chests=e.charAt(3)=='1';equip=e.charAt(4)=='1';water=e.charAt(5)=='1';safe=e.charAt(6)=='1';noFog=e.charAt(7)=='1';diagonal=e.charAt(8)=='1';atlas.banners=e.charAt(9)=='1';atlas.deaths=e.charAt(10)=='1';}
+         String[] v=read("carbon.v2").split(",");
+         if(v.length<15||v[0].length()!=12+Ore.values().length)return;
+         String s=v[0];
+         autoSprint=s.charAt(0)=='1';coordinates=s.charAt(1)=='1';focus=s.charAt(2)=='1';
+         armor=s.charAt(3)=='1';map=s.charAt(4)=='1';tool=s.charAt(5)=='1';totem=s.charAt(6)=='1';bright=s.charAt(7)=='1';
+         if(s.charAt(8)=='1')terrain.add(Blocks.STONE);
+         if(s.charAt(9)=='1')terrain.add(Blocks.DEEPSLATE);
+         if(s.charAt(10)=='1')terrain.add(Blocks.NETHERRACK);
+         selected.clear();
+         for(Ore o:Ore.values())if(s.charAt(11+o.ordinal())=='1')selected.add(o);
+         scale=Math.max(2,Math.min(6,s.charAt(s.length()-1)-'0'));
+         for(int i=0;i<keys.length&&i+1<v.length;i++)keys[i]=Integer.parseInt(v[i+1]);
+      }catch(Exception ignored){}
+   }
+   private void loadMarks(Minecraft mc){
+      String id=mc.isLocalServer()?"local:"+localId:"remote:"+(mc.getCurrentServer()==null?"":mc.getCurrentServer().ip);
+      scope="carbon.marks."+Integer.toHexString((id+"|"+mc.level.dimension().identifier()).hashCode());
+      atlas.openWorld(scope);
+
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
+         case 4 -> atlas.show(mc);
+         case 5 -> atlas.create(mc);
+         case 6 -> armor=!armor;
+         case 7 -> tool=!tool;
+         case 8 -> totem=!totem;
+         case 9 -> flight=!flight;
+         case 14 -> equip=!equip;
+         case 15 -> crystal=!crystal;
+         case 16 -> water=!water;
+         case 17 -> safe=!safe;
+         case 18 -> bridge=!bridge;
+         case 19 -> fps=!fps;
+         case 20 -> chests=!chests;
+         case 21 -> noFog=!noFog;
+         case 22 -> {sorting=true;mc.gui.setScreen(null);}
+         case 23 -> atlas.banners=!atlas.banners;
+         case 24 -> atlas.deaths=!atlas.deaths;
+         case 25 -> {
+            if(!terrain.remove(Blocks.LAVA))terrain.add(Blocks.LAVA);
+            refresh(mc);
+            if(world==null&&terrain.contains(Blocks.LAVA))notifyUser("Enable X-ray to hide lava");
+         }
+         case 26 -> {
+            if(!privateGame(mc)){notifyUser("Fire Resistance needs a private world");return;}
+            fireRequested=!fireRequested;
+            if(mc.getSingleplayerServer()!=null)mc.getSingleplayerServer().carbonFire=fireRequested;
+         }
+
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
+      extra(mc);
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
+      atlas.hud(mc,g);
+      extraHud(mc,g);
+      // The switch requests an effect. Only display protection that the game has actually applied.
+      var effect=p.getEffect(net.minecraft.world.effect.MobEffects.FIRE_RESISTANCE);
+      if(lavaHidden()||fireRequested||p.isInLava()){
+         boolean active=effect!=null&&!effect.endsWithin(0);
+         String status=active?"Fire Res"+(effect.isInfiniteDuration()?"":" "+((effect.getDuration()+19)/20)+"s")
+            :(p.isCreative()||p.isSpectator()?"Creative / spectator":"No Fire Res");
+         String label=(p.isInLava()?"In lava  /  ":lavaHidden()?"Lava hidden  /  ":"")+status;
+         int x=g.guiWidth()/2,y=g.guiHeight()-87,w=mc.font.width(label)/2+6;
+         g.fill(x-w,y-3,x+w,y+11,0xda10151f);
+         g.centeredText(mc.font,label,x,y,active?GREEN:0xffffa360);
+      }
+   }
+
+   void tick(Minecraft mc){
+      if(!loaded)restore();
+      var p=mc.player;
+      if(fireRequested&&!privateGame(mc))fireRequested=false;
+      if(session!=mc.level){
+         if(session!=null) clear();
+         session=mc.level; if(session!=null)loadMarks(mc);
+      }
+      if(p!=null&&mc.level!=null)atlas.tick(mc);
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
+         camera=null;zoom=1;atlas.flush();boxes.clear();flight=bridge=sorting=crystal=false;session=world=null;masked=Collections.emptySet();aura=players=false;reset();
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
+            rock(61,"Hide stone",Blocks.STONE);
+            rock(83,"Hide deepslate",Blocks.DEEPSLATE);
+            row(110,105,188,"Hide other ores",focus,MINT,()->{focus=!focus;refresh(minecraft);});
+            row(110,127,188,"Hide lava with X-ray",terrain.contains(Blocks.LAVA),MINT,()->activate(minecraft,25));
+            row(110,149,188,privateGame(minecraft)?"Fire Resistance":"Fire Res (solo only)",fireRequested,0xFFFFB066,()->activate(minecraft,26));
+         }else if(page==2){
+            row(110,39,188,"Kill Aura",aura,MINT,()->aura=!aura);
+            row(110,63,188,"Include players",players,0xFFFFB066,()->players=!players);
+            mod(0,4,14,equip);mod(1,4,15,crystal);
+
+         }else if(page==3){
+            mod(0,0,10,autoSprint);mod(1,0,11,minecraft.options.toggleCrouch().get());
+            mod(0,1,7,tool);mod(1,1,8,totem);
+            mod(0,2,9,flight);
+            mod(1,2,3,camera!=null);
+            mod(0,3,16,water);mod(1,3,17,safe);
+            mod(0,4,18,bridge);
+            row(205,135,93,diagonal?"Diagonal":"Straight",false,0,()->diagonal=!diagonal);
+            mod(0,5,22,sorting);
+
+            row(205,159,93,"Audio packs",false,0,()->minecraft.gui.setScreen(
+               new net.minecraft.client.gui.screens.packs.PackSelectionScreen(minecraft.getResourcePackRepository(),
+               packs->{minecraft.options.updateResourcePacks(packs);minecraft.gui.setScreen(this);},
+               minecraft.getResourcePackDirectory(),Component.literal("CarbonClient / Resource packs"))));
+         }else if(page==4){
+            mod(0,0,2,bright);mod(1,0,4,false);
+            mod(0,1,6,armor);mod(1,1,12,coordinates);
+            mod(0,2,1,zoom>1);
+            row(205,87,93,"Lens  "+scale+"x",false,0,()->{scale=scale==6?2:scale+1;if(zoom>1)zoom=scale;});
+            mod(0,3,5,false);mod(1,3,23,atlas.banners);
+            mod(0,4,24,atlas.deaths);mod(1,4,21,noFog);
+            row(110,159,188,"HUD and storage",false,0,()->page=6);
+         }else if(page==6){
+            mod(0,0,19,fps);mod(1,0,20,chests);
+            row(110,63,188,right?"FPS: right":"FPS: left",false,0,()->right=!right);
+            row(110,87,188,tint?"FPS: mint":"FPS: white",false,0,()->tint=!tint);
+            row(110,111,188,"Visual settings",false,0,()->page=4);
+         }else{
+            row(110,166,188,"Next keys   "+(bank+1)+" / 3",false,0,()->{binding=-1;bank=(bank+1)%3;});
+            for(int n=0;n<12&&bank*12+n<keys.length;n++){
+               final int i=bank*12+n;
+               String label=names[i]+"  "+(binding==i?"...":keys[i]==0?"-":Character.toString((char)keys[i]));
+               row(110+95*(n%2),39+(n/2)*21,93,label,false,0,()->binding=i);
+
+            }
+         }
+      }
+      private int binding=-1,bank;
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
+         g.text(font,new String[]{"ORE FILTERS","TERRAIN","COMBAT","UTILITY","VISUAL","KEYS  /  A-Z","HUD"}[page],l+110,t+13,0xFFEAF2FC,false);
+         g.text(font,"v3.1",l+276,t+13,0xFF92A3BA,false);
+         g.fill(l+6,t+39+21*page,l+8,t+59+21*page,MINT);
+         if(page==1){
+            g.text(font,"Hidden lava still burns.",l+111,t+177,0xFFFFB066,false);
+         }
+         if(page==2){
+            g.text(font,"Nearest visible enemy in reach.",l+111,t+99,0xFFA6BACD,false);
+            g.text(font,"Use only where allowed.",l+111,t+113,0xFFA6BACD,false);
+            g.text(font,"Crystals can hurt you too.",l+111,t+165,0xFFFFB066,false);
+         }
+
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
+
+   private final List<BlockPos> boxes=new ArrayList<>();
+   private void extraHud(Minecraft mc,GuiGraphicsExtractor g){
+      if(fps){
+         String text=mc.getFps()+" FPS";
+         g.text(mc.font,text,right?g.guiWidth()-mc.font.width(text)-6:6,6,tint?GREEN:0xffffffff);
+      }
+      if(!chests||mc.level==null)return;
+      var cam=mc.gameRenderer.mainCamera();
+      Vec3 dir=new Vec3(cam.forwardVector());
+      for(var b:boxes){
+         Vec3 center=Vec3.atCenterOf(b);
+         if(center.subtract(cam.position()).dot(dir)<.1)continue;
+         Vec3 pt=mc.gameRenderer.projectPointToScreen(center);
+         if(Math.abs(pt.x)>1||Math.abs(pt.y)>1)continue;
+         int x=(int)((1+pt.x)*g.guiWidth()/2),y=(int)((1-pt.y)*g.guiHeight()/2);
+         g.fill(x-5,y-4,x+5,y+4,0xffffbb55);
+         g.fill(x-5,y-1,x+5,y,0xff502e12);
+         g.fill(x-1,y-2,x+1,y+1,0xffffffff);
+      }
+   }
+   private double rating(ItemStack stack,EquipmentSlot slot){
+      double[] score={0};
+      stack.forEachModifier(slot,(a,m)->{
+         if(a.equals(net.minecraft.world.entity.ai.attributes.Attributes.ARMOR))score[0]+=m.amount();
+         if(a.equals(net.minecraft.world.entity.ai.attributes.Attributes.ARMOR_TOUGHNESS))score[0]+=m.amount()*.1;
+      });
+      return score[0];
+   }
+   private void exchange(Minecraft mc,int from,int to){
+      var p=mc.player;var menu=p.inventoryMenu;
+      for(int i:new int[]{from,to,from}){
+         mc.gameMode.handleContainerInput(menu.containerId,i,0,net.minecraft.world.inventory.ContainerInput.PICKUP,p);
+         if(menu.getCarried().isEmpty())break;
+      }
+   }
+   private void extra(Minecraft mc){
+      var p=mc.player;var w=mc.level;
+      if(p.isSpectator())return;
+      if(chests&&p.tickCount%15==0){
+         boxes.clear();
+         for(int x=-3;x<=3;x++)for(int z=-3;z<=3;z++){
+            var chunk=w.getChunkSource().getChunk((p.getBlockX()>>4)+x,(p.getBlockZ()>>4)+z,net.minecraft.world.level.chunk.status.ChunkStatus.FULL,false);
+            if(chunk!=null)for(var e:chunk.getBlockEntities().values())
+               if(e instanceof ChestBlockEntity||e instanceof BarrelBlockEntity||e instanceof EnderChestBlockEntity||e instanceof ShulkerBoxBlockEntity)boxes.add(e.getBlockPos());
+         }
+      }
+      if(p.isUsingItem()||mc.options.keyUse.isDown()||p.containerMenu!=p.inventoryMenu||!p.inventoryMenu.getCarried().isEmpty())return;
+      if(bridge&&p.onGround()&&!p.isPassenger())build(mc);
+      if(crystal&&p.tickCount%10==0&&p.getMainHandItem().is(Items.END_CRYSTAL))crystals(mc);
+      if(p.tickCount%3!=0)return;
+      var menu=p.inventoryMenu;
+      if(sorting){
+         for(int i=9;i<35;i++){
+            int best=i;
+            for(int j=i+1;j<=35;j++){
+               var a=menu.getSlot(j).getItem();var b=menu.getSlot(best).getItem();
+               if(!a.isEmpty()&&(b.isEmpty()||a.getHoverName().getString().compareTo(b.getHoverName().getString())<0))best=j;
+            }
+            if(best!=i){exchange(mc,best,i);return;}
+         }
+         sorting=false;notifyUser("Backpack sorted");
+      }
+      if(equip)for(int i=9;i<=44;i++){
+         var item=menu.getSlot(i).getItem();if(item.isEmpty())continue;
+         var slot=p.getEquipmentSlotForItem(item);
+         int dest=switch(slot){case HEAD->5;case CHEST->6;case LEGS->7;case FEET->8;default->-1;};
+         if(dest<0||!menu.getSlot(dest).mayPlace(item)||!menu.getSlot(dest).mayPickup(p))continue;
+         var old=menu.getSlot(dest).getItem();
+         if(!old.is(Items.ELYTRA)&&rating(item,slot)>rating(old,slot)){exchange(mc,i,dest);return;}
+      }
+   }
+   private boolean useFace(Minecraft mc,BlockPos pos,Direction face){
+      Vec3 point=Vec3.atCenterOf(pos).add(face.getUnitVec3().scale(.5));
+      if(point.distanceTo(mc.player.getEyePosition())>mc.player.blockInteractionRange())return false;
+      return mc.gameMode.useItemOn(mc.player,InteractionHand.MAIN_HAND,new BlockHitResult(point,face,pos,false)).consumesAction();
+   }
+   private void build(Minecraft mc){
+      var p=mc.player;var inv=p.getInventory();var w=mc.level;
+      var o=mc.options;
+      int f=(o.keyUp.isDown()?1:0)-(o.keyDown.isDown()?1:0),s=(o.keyLeft.isDown()?1:0)-(o.keyRight.isDown()?1:0);
+      if(f==0&&s==0)return;
+      Vec3 v=new Vec3(s,0,f).normalize().yRot((float)-Math.toRadians(p.getYRot()));
+      double x=v.x,z=v.z;
+      if(!diagonal){if(Math.abs(x)>Math.abs(z))z=0;else x=0;}
+      BlockPos base=p.blockPosition().below(),next=BlockPos.containing(p.getX()+x*.85,base.getY(),p.getZ()+z*.85);
+      if(!w.getBlockState(next).isAir())return;
+      for(BlockPos b:new BlockPos[]{next,new BlockPos(next.getX(),base.getY(),base.getZ()),new BlockPos(base.getX(),base.getY(),next.getZ())}){
+         if(!w.getBlockState(b).isAir())continue;
+         for(Direction d:Direction.Plane.HORIZONTAL){
+            var support=b.relative(d);
+            if(!w.getBlockState(support).isFaceSturdy(w,support,d.getOpposite()))continue;
+            int original=inv.getSelectedSlot();
+            for(int i=0;i<9;i++){
+               int slot=(original+i)%9;
+               if(inv.getItem(slot).getItem() instanceof BlockItem item&&item.getBlock().defaultBlockState().isCollisionShapeFullBlock(w,b)){
+                  inv.setSelectedSlot(slot);useFace(mc,support,d.getOpposite());inv.setSelectedSlot(original);return;
+               }
+            }
+         }
+      }
+   }
+   private void crystals(Minecraft mc){
+      var p=mc.player;var w=mc.level;
+      for(var e:w.getEntitiesOfClass(net.minecraft.world.entity.LivingEntity.class,p.getBoundingBox().inflate(7))){
+         if(!(e instanceof net.minecraft.world.entity.monster.Enemy)||!e.isAlive()||!p.hasLineOfSight(e))continue;
+         for(var c:w.getEntitiesOfClass(net.minecraft.world.entity.boss.enderdragon.EndCrystal.class,e.getBoundingBox().inflate(3))){
+            if(p.distanceTo(c)<=p.entityInteractionRange()&&p.hasLineOfSight(c)){
+               mc.gameMode.attack(p,c);return;
+            }
+         }
+         BlockPos b=e.blockPosition().below();
+         for(var q:BlockPos.betweenClosed(b.offset(-2,0,-2),b.offset(2,0,2))){
+            var state=w.getBlockState(q);
+            if((state.is(Blocks.OBSIDIAN)||state.is(Blocks.BEDROCK))&&w.isEmptyBlock(q.above())&&w.isEmptyBlock(q.above(2))
+               &&p.getEyePosition().distanceTo(Vec3.atBottomCenterOf(q.above()))<=p.entityInteractionRange()&&useFace(mc,q.immutable(),Direction.UP))return;
+         }
+      }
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
index e16c6c37..0a8c37f5 100644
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
@@ -1302,4 +1302,18 @@ public class LocalPlayer extends AbstractClientPlayer {
          return hitResult;
       }
    }
+   @Override protected boolean isStayingOnGroundSurface(){
+      return super.isStayingOnGroundSurface()||net.minecraft.client.gui.DebrisOverlay.safe||net.minecraft.client.gui.DebrisOverlay.bridge;
+   }
+   @Override public boolean canStandOnFluid(net.minecraft.world.level.material.FluidState f){
+      return super.canStandOnFluid(f)||net.minecraft.client.gui.DebrisOverlay.water&&!isShiftKeyDown()&&f.is(net.minecraft.tags.FluidTags.WATER);
+   }
+   @Override public void travel(Vec3 input){
+      if(!net.minecraft.client.gui.DebrisOverlay.flight||isPassenger()||isSpectator()){super.travel(input);return;}
+      var opt=this.minecraft.options;
+      double y=(opt.keyJump.isDown()?1:0)-(opt.keyShift.isDown()?1:0);
+      Vec3 dir=new Vec3(input.x,y,input.z).normalize().yRot((float)-Math.toRadians(getYRot()));
+      move(net.minecraft.world.entity.MoverType.SELF,dir.scale(opt.keySprint.isDown()?.65:.32));
+      setDeltaMovement(Vec3.ZERO);fallDistance=0;
+   }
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
diff --git a/game/src/main/java/net/minecraft/client/renderer/ScreenEffectRenderer.java b/game/src/main/java/net/minecraft/client/renderer/ScreenEffectRenderer.java
index cb33ca1e..e715b20e 100644
--- a/game/src/main/java/net/minecraft/client/renderer/ScreenEffectRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/ScreenEffectRenderer.java
@@ -70,7 +70,8 @@ public class ScreenEffectRenderer {
                submitWater(this.minecraft, poseStack, submitNodeCollector);
             }
 
-            if (this.minecraft.player.isOnFire()) {
+            if (this.minecraft.player.isOnFire() && !(net.minecraft.client.gui.DebrisOverlay.lavaHidden()
+                  && player.isInLava() && player.hasEffect(net.minecraft.world.effect.MobEffects.FIRE_RESISTANCE))) {
                TextureAtlasSprite fireSprite = this.sprites.get(ModelBakery.FIRE_1);
                submitFire(poseStack, submitNodeCollector, fireSprite);
             }
diff --git a/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java b/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
index 9c5b0bd8..95f6f889 100644
--- a/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
+++ b/game/src/main/java/net/minecraft/client/renderer/chunk/RenderSectionRegion.java
@@ -39,15 +39,14 @@ public class RenderSectionRegion implements BlockAndTintGetter {
    }
 
    public BlockState getBlockState(final int x, final int y, final int z) {
-      return this.getSection(SectionPos.blockToSectionCoord(x), SectionPos.blockToSectionCoord(y), SectionPos.blockToSectionCoord(z))
+      BlockState state = this.getSection(SectionPos.blockToSectionCoord(x), SectionPos.blockToSectionCoord(y), SectionPos.blockToSectionCoord(z))
          .getBlockState(x, y, z);
+      return net.minecraft.client.gui.DebrisOverlay.filter(state);
    }
 
    @Override
    public FluidState getFluidState(final BlockPos pos) {
-      return this.getSection(SectionPos.blockToSectionCoord(pos.getX()), SectionPos.blockToSectionCoord(pos.getY()), SectionPos.blockToSectionCoord(pos.getZ()))
-         .getBlockState(pos)
-         .getFluidState();
+      return this.getBlockState(pos).getFluidState();
    }
 
    @Override
diff --git a/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java b/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
index e3da12bc..cb6719d8 100644
--- a/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
@@ -86,7 +86,7 @@ public class FogRenderer implements AutoCloseable {
    }
 
    public GpuBufferSlice getBuffer(final FogRenderer.FogMode mode) {
-      if (!fogEnabled) {
+      if (!fogEnabled || net.minecraft.client.gui.DebrisOverlay.noFog) {
          return this.emptyBuffer.slice(0L, FOG_UBO_SIZE);
       }
 
@@ -211,6 +211,7 @@ public class FogRenderer implements AutoCloseable {
 
    private FogType getFogType(final Camera camera) {
       FogType blockFogType = camera.getFluidInCamera();
+      if (blockFogType == FogType.LAVA && net.minecraft.client.gui.DebrisOverlay.lavaHidden()) return FogType.ATMOSPHERIC;
       return blockFogType == FogType.NONE ? FogType.ATMOSPHERIC : blockFogType;
    }
 
diff --git a/game/src/main/java/net/minecraft/client/server/IntegratedServer.java b/game/src/main/java/net/minecraft/client/server/IntegratedServer.java
index 86ed2c09..163f1fed 100644
--- a/game/src/main/java/net/minecraft/client/server/IntegratedServer.java
+++ b/game/src/main/java/net/minecraft/client/server/IntegratedServer.java
@@ -161,6 +161,22 @@ public class IntegratedServer extends MinecraftServer {
       }
    }
 
+   public volatile boolean carbonFire;
+
+   // Only the private world's owner. Leave longer and infinite effects alone.
+   // Short refreshes give the player time to leave lava when the toggle is switched off.
+   private void refreshFireResistance() {
+      if (!this.carbonFire || this.isPublished()) return;
+      for (var player : this.getPlayerList().getPlayers()) {
+         if (!player.isAlive() || !this.isSingleplayerOwner(player.nameAndId())) continue;
+         var fire = net.minecraft.world.effect.MobEffects.FIRE_RESISTANCE;
+         var current = player.getEffect(fire);
+         if (current == null || current.endsWithin(200) && current.getAmplifier() == 0) {
+            player.addEffect(new net.minecraft.world.effect.MobEffectInstance(fire, 300, 0, false, false, true));
+         }
+      }
+   }
+
    @Override
    protected void tickServer(final BooleanSupplier haveTime) {
       boolean wasPaused = this.paused;
@@ -187,6 +203,7 @@ public class IntegratedServer extends MinecraftServer {
             this.forceGameTimeSynchronization();
          }
 
+         this.refreshFireResistance();
          super.tickServer(haveTime);
 	         if (!net.lax1dude.eaglercraft.v1_8.minecraft.EaglerHosted.isActive()) {
 	            this.updateDistanceSettings();
diff --git a/platform/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/ipc/IPCPacket20OptionsSnapshot.java b/platform/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/ipc/IPCPacket20OptionsSnapshot.java
index 13b18e56..9790b741 100644
--- a/platform/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/ipc/IPCPacket20OptionsSnapshot.java
+++ b/platform/src/main/java/net/lax1dude/eaglercraft/v1_8/sp/ipc/IPCPacket20OptionsSnapshot.java
@@ -20,6 +20,7 @@ public class IPCPacket20OptionsSnapshot implements IPCPacketBase {
 	public int simulationDistance;
 	public float entityDistanceScaling;
 	public boolean pauseRequested;
+	public boolean carbonFire;
 
 	public IPCPacket20OptionsSnapshot() {
 	}
@@ -38,6 +39,7 @@ public class IPCPacket20OptionsSnapshot implements IPCPacketBase {
 		simulationDistance = bin.readInt();
 		entityDistanceScaling = bin.readFloat();
 		pauseRequested = bin.readBoolean();
+		carbonFire = bin.readBoolean();
 	}
 
 	@Override
@@ -46,6 +48,7 @@ public class IPCPacket20OptionsSnapshot implements IPCPacketBase {
 		bin.writeInt(simulationDistance);
 		bin.writeFloat(entityDistanceScaling);
 		bin.writeBoolean(pauseRequested);
+		bin.writeBoolean(carbonFire);
 	}
 
 	@Override
@@ -55,7 +58,7 @@ public class IPCPacket20OptionsSnapshot implements IPCPacketBase {
 
 	@Override
 	public int size() {
-		return 13;
+		return 14;
 	}
 
 }
PATCH
git diff --check
npm ci --ignore-scripts
sed -i "s/<title>.*<\/title>/<title>CarbonClient v3.1 - 26.2<\/title>/" target_teavm_wasm_gc/src/web/index.html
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
