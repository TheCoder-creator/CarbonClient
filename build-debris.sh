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
index 9129e9ae..ceb494c7 100644
--- a/game/src/main/java/net/minecraft/client/Camera.java
+++ b/game/src/main/java/net/minecraft/client/Camera.java
@@ -1,4 +1,5 @@
 package net.minecraft.client;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.systems.RenderSystem;
 import java.util.Arrays;
@@ -98,12 +99,14 @@ public class Camera implements TrackedWaypoint.Camera {
 
          float partialTicks = this.getCameraEntityPartialTicks(deltaTracker);
          this.alignWithEntity(partialTicks);
-         this.fov = this.calculateFov(partialTicks);
+         if(Classic.FreeLook.on)this.setRotation(this.yRot+Classic.yaw,Math.max(-90,Math.min(90,this.xRot+Classic.pitch)));
+         if(net.minecraft.client.gui.DebrisOverlay.camera!=null && this.minecraft.isLocalServer()) this.setPosition(net.minecraft.client.gui.DebrisOverlay.camera);
+         this.fov = (this.calculateFov(partialTicks)+(Classic.FOV.on?10:0)) / net.minecraft.client.gui.DebrisOverlay.zoom;
          this.hudFov = this.calculateHudFov(partialTicks);
          this.prepareCullFrustum(this.getViewRotationMatrix(this.cachedViewRotMatrix), this.createProjectionMatrixForCulling(), this.position);
          float windowWidth = this.minecraft.getWindow().getWidth();
          float windowHeight = this.minecraft.getWindow().getHeight();
-         this.setupPerspective(0.05F, this.depthFar, this.fov, windowWidth, windowHeight);
+         this.setupPerspective(0.05F, this.depthFar, this.fov, Classic.Aspect.on?windowHeight*4/3:windowWidth, windowHeight);
          this.initialized = true;
       }
    }
@@ -220,7 +223,7 @@ public class Camera implements TrackedWaypoint.Camera {
          return 90.0F;
       }
 
-      float fov = this.minecraft.options.fov().get().intValue() * Mth.lerp(partialTicks, this.oldFovModifier, this.fovModifier);
+      float fov = this.minecraft.options.fov().get().intValue() * (Classic.NoFov.on?1:Mth.lerp(partialTicks, this.oldFovModifier, this.fovModifier));
       return this.modifyFovBasedOnDeathOrFluid(partialTicks, fov);
    }
 
@@ -292,6 +295,7 @@ public class Camera implements TrackedWaypoint.Camera {
    }
 
    private float getMaxZoom(float cameraDist) {
+      if(Classic.CameraClip.on)return cameraDist;
       float jitterScale = 0.1F;
 
       for (int i = 0; i < 8; i++) {
diff --git a/game/src/main/java/net/minecraft/client/DeltaTracker.java b/game/src/main/java/net/minecraft/client/DeltaTracker.java
index 3b2367cf..33bcb6a6 100644
--- a/game/src/main/java/net/minecraft/client/DeltaTracker.java
+++ b/game/src/main/java/net/minecraft/client/DeltaTracker.java
@@ -1,4 +1,5 @@
 package net.minecraft.client;
+import net.minecraft.client.gui.Classic;
 
 import it.unimi.dsi.fastutil.floats.FloatUnaryOperator;
 
@@ -55,6 +56,7 @@ public interface DeltaTracker {
 
       public int advanceGameTime(final long currentMs) {
          this.deltaTicks = (float)(currentMs - this.lastMs) / this.targetMsptProvider.apply(this.msPerTick);
+         if(Classic.Timer.on&&net.minecraft.client.gui.DebrisOverlay.privateGame(Minecraft.getInstance()))this.deltaTicks*=1.35f;
          this.lastMs = currentMs;
          this.deltaTickResidual = this.deltaTickResidual + this.deltaTicks;
          int ticks = (int)this.deltaTickResidual;
diff --git a/game/src/main/java/net/minecraft/client/KeyMapping.java b/game/src/main/java/net/minecraft/client/KeyMapping.java
index 9a786fdd..e3bb2540 100644
--- a/game/src/main/java/net/minecraft/client/KeyMapping.java
+++ b/game/src/main/java/net/minecraft/client/KeyMapping.java
@@ -1,4 +1,5 @@
 package net.minecraft.client;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Maps;
 import com.mojang.blaze3d.platform.InputConstants;
@@ -103,6 +104,12 @@ public class KeyMapping implements Comparable<KeyMapping> {
       this.registerMapping(this.key);
    }
 
+   public boolean carbonMovement(){
+      var mc=Minecraft.getInstance();
+      return isDown()||Classic.InventoryMove.on&&mc.gui.screen() instanceof net.minecraft.client.gui.screens.inventory.AbstractContainerScreen<?>
+         &&key.getType()==InputConstants.Type.KEYSYM&&key.getValue()>=0&&InputConstants.isKeyDown(mc.getWindow(),key.getValue());
+   }
+
    public boolean isDown() {
       return this.isDown;
    }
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
index e9129f76..362f79ae 100644
--- a/game/src/main/java/net/minecraft/client/Minecraft.java
+++ b/game/src/main/java/net/minecraft/client/Minecraft.java
@@ -1,4 +1,5 @@
 package net.minecraft.client;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.ImmutableList;
 import com.google.common.collect.UnmodifiableIterator;
@@ -754,7 +755,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
    private String createTitle() {
       StringBuilder builder = new StringBuilder(
-         net.lax1dude.eaglercraft.v1_8.minecraft.EaglerHosted.isActive() ? "Eaglercraft" : "Minecraft");
+         "CarbonClient");
       if (checkModStatus().shouldReportAsModified()) {
          builder.append("*");
       }
@@ -1780,11 +1781,13 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
    }
 
    private void continueAttack(final boolean down) {
+      if(Classic.AutoMine.on&&!down&&this.gui.screen()==null&&this.gameMode.isDestroying())return;
       if (!down) {
          this.missTime = 0;
       }
 
-      if (this.missTime <= 0 && !this.player.isUsingItem()) {
+      if (this.missTime <= 0 && (!this.player.isUsingItem()||Classic.MultiActions.on)) {
+         if(this.options.keyAttack.isDown()&&(Classic.Nuker.on||Classic.BedBreaker.on))return;
          ItemStack heldItem = this.player.getItemInHand(InteractionHand.MAIN_HAND);
          if (!heldItem.has(DataComponents.PIERCING_WEAPON)) {
             if (down && this.hitResult != null && this.hitResult.getType() == HitResult.Type.BLOCK) {
@@ -1812,7 +1815,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
       if (this.hitResult == null) {
          LOGGER.error("Null returned as 'hitResult', this shouldn't happen!");
          if (this.gameMode.hasMissTime()) {
-            this.missTime = 10;
+            this.missTime = Classic.NoMissCooldown.on?0:10;
          }
 
          return false;
@@ -1871,7 +1874,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
                   }
                case MISS:
                   if (this.gameMode.hasMissTime()) {
-                     this.missTime = 10;
+                     this.missTime = Classic.NoMissCooldown.on?0:10;
                   }
 
                   this.player.resetAttackStrengthTicker();
@@ -1885,7 +1888,8 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
    private void startUseItem() {
       if (!this.gameMode.isDestroying()) {
-         this.rightClickDelay = 4;
+         this.rightClickDelay = Classic.FastUse.on||Classic.FastExp.on&&this.player.getMainHandItem().is(net.minecraft.world.item.Items.EXPERIENCE_BOTTLE)
+            ||Classic.FastPlace.on&&this.player.getMainHandItem().getItem() instanceof net.minecraft.world.item.BlockItem?1:4;
          if (!this.player.isHandsBusy()) {
             if (this.hitResult == null) {
                LOGGER.warn("Null returned as 'hitResult', this shouldn't happen!");
@@ -2201,7 +2205,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
       boolean instantAttack = false;
       if (this.player.isUsingItem()) {
-         if (!this.options.keyUse.isDown()) {
+         if (!this.options.keyUse.isDown()&&!Classic.holding(this.player)) {
             this.gameMode.releaseUsingItem(this.player);
          }
 
@@ -2223,7 +2227,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
          }
 
          while (this.options.keyPickItem.consumeClick()) {
-            this.pickBlockOrEntity();
+            if(!Classic.middle(this))this.pickBlockOrEntity();
          }
 
          if (this.player.isSpectator()) {
@@ -2372,6 +2376,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
             loadTracker.setServerChunkStatusView(this.singleplayerServer.createChunkLoadStatusView(chunkStatusViewRadius));
          }
          this.isLocalServer = true;
+         net.minecraft.client.gui.DebrisOverlay.localId=levelSourceAccess.getLevelId();
          this.quickPlayLog
             .setWorldData(QuickPlayLog.Type.SINGLEPLAYER, levelSourceAccess.getLevelId(), worldStem.worldDataAndGenSettings().data().getLevelName());
       } catch (Throwable t) {
@@ -2619,6 +2624,7 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
 
          this.setScreenAndShow(screen);
          this.isLocalServer = false;
+         net.minecraft.client.gui.DebrisOverlay.fireRequested = false;
          this.updateLevelInEngines(null, stopSound);
          if (hadWorldState && !keepResourcePacks) {
             // Final remote/local disconnect: unlike a transient server reconfiguration,
@@ -3141,7 +3147,8 @@ public class Minecraft extends ReentrantBlockableEventLoop<Runnable> implements
    }
 
    public boolean shouldEntityAppearGlowing(final Entity entity) {
-      return entity.isCurrentlyGlowing()
+      return Classic.glowing(entity)||entity!=this.player&&(Classic.ESP.on&&entity instanceof net.minecraft.world.entity.LivingEntity
+            ||Classic.ItemESP.on&&entity instanceof net.minecraft.world.entity.item.ItemEntity)||entity.isCurrentlyGlowing()
          || this.player != null && this.player.isSpectator() && this.options.keySpectatorOutlines.isDown() && entity.is(EntityTypes.PLAYER);
    }
 
diff --git a/game/src/main/java/net/minecraft/client/MouseHandler.java b/game/src/main/java/net/minecraft/client/MouseHandler.java
index a6a9f3bb..1f623bbc 100644
--- a/game/src/main/java/net/minecraft/client/MouseHandler.java
+++ b/game/src/main/java/net/minecraft/client/MouseHandler.java
@@ -1,4 +1,5 @@
 package net.minecraft.client;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.Blaze3D;
 import com.mojang.blaze3d.platform.InputConstants;
@@ -66,2 +67,3 @@
    private void onButton(final long handle, final MouseButtonInfo rawButtonInfo, final @MouseButtonInfo.Action int action) {
+      if(action==1&&rawButtonInfo.button()==0&&minecraft.gui.screen()==null)net.minecraft.client.gui.DebrisOverlay.clicked();
       Window window = this.minecraft.getWindow();
@@ -443,7 +445,7 @@ public class MouseHandler {
       double sens = sensitivityMod * 8.0;
       double xo;
       double yo;
-      if (this.minecraft.options.smoothCamera) {
+      if (this.minecraft.options.smoothCamera||Classic.SmoothCamera.on) {
          double dx = this.smoothTurnX.getNewDeltaValue(this.accumulatedDX * sens, mousea * sens);
          double dy = this.smoothTurnY.getNewDeltaValue(this.accumulatedDY * sens, mousea * sens);
          xo = dx;
@@ -462,6 +464,10 @@ public class MouseHandler {
 
       this.minecraft.getTutorial().onMouse(xo, yo);
       if (this.minecraft.player != null) {
+         if(Classic.FreeLook.on){
+            Classic.yaw+=xo*.15f;
+            Classic.pitch=Math.max(-90,Math.min(90,Classic.pitch+(float)yo*.15f));return;
+         }
          this.minecraft.player.turn(this.minecraft.options.invertMouseX().get() ? -xo : xo, this.minecraft.options.invertMouseY().get() ? -yo : yo);
       }
    }
diff --git a/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java b/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java
new file mode 100644
index 00000000..7f9b6d10
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/CarbonAtlas.java
@@ -0,0 +1,491 @@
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
+   private String tileKey(long key){return scope+(cave?".c.t.":".t.")+Long.toHexString(key);}
+   private byte[] load(String key){
+      try{return EagRuntime.getStorage(key);}catch(Exception e){storageError=true;return null;}
+   }
+   private void store(String name,byte[] value){
+      try{
+         EagRuntime.setStorage(name,value);
+         if(!Arrays.equals(load(name),value))storageError=true;
+      }catch(Exception e){storageError=true;}
+   }
+   private final Map<Long,Byte> catalog=new LinkedHashMap<>();
+   private boolean cave;
+   private int sweep=-1,originX,originZ,radius;
+   private void index(){
+      byte[] arr=new byte[catalog.size()*9];int j=0;
+      for(var e:catalog.entrySet()){long v=e.getKey();for(int i=0;i<8;i++)arr[j++]=(byte)(v>>>(i*8));arr[j++]=e.getValue();}
+      store(scope+(cave?".c.index":".index"),arr);
+   }
+   private void restoreIndex(){
+      catalog.clear();byte[] arr=load(scope+(cave?".c.index":".index"));
+      if(arr==null)return;
+      for(int j=0;j+8<arr.length;){long v=0;for(int i=0;i<8;i++)v|=(arr[j++]&255L)<<(i*8);catalog.put(v,arr[j++]);}
+   }
+   private void capture(Minecraft mc,int x,int z,int level){
+      var w=mc.level;
+      if(!w.hasChunkAt(x,z))return;
+      boolean below=cave||w.dimensionType().hasCeiling();
+      int y=below?level+1:w.getHeight(Heightmap.Types.WORLD_SURFACE,x,z)-1;
+      if(below){
+         int start=y;
+         while(y>start-20&&w.getBlockState(new BlockPos(x,y,z)).isAir())y--;
+         if(y<=start-20)return;
+      }
+      var at=new BlockPos(x,y,z);var color=w.getBlockState(at).getMapColor(w,at);
+      if(color.id==0)return;
+      int shade=((x*7349^z*821^y*137)&7)<3?2:1;
+      if(!below&&w.hasChunkAt(x,z-1)){
+         int prev=w.getHeight(Heightmap.Types.WORLD_SURFACE,x,z-1)-1;
+         if(y!=prev)shade=y>prev?2:0;
+      }
+      byte v=(byte)((color.id<<2)|shade);byte[] data=tile(x,z);int i=(z&15)*16+(x&15);
+      long key=id(x>>4,z>>4);
+      if(data[i]!=v||!catalog.containsKey(key)){
+         data[i]=v;dirty.add(key);if(i==136||!catalog.containsKey(key))catalog.put(key,v);
+      }
+   }
+   private long requestId,sent;
+   private int[] cloudX=new int[4],cloudZ=new int[4];
+   private int pending;
+   private String cloudMsg="";
+   private void bridge(String key,byte[] data){EagRuntime.setStorage("ccbridge."+key,data);}
+   private void cloudStop(String msg){
+      pending=0;sweep=-1;cloudMsg=msg;flush();
+      try{bridge("request",null);bridge("reply",null);}catch(Exception ignored){}
+   }
+   private void startScan(Minecraft mc){
+      if(sweep>=0){cloudStop("Stopped");return;}
+      byte[] heartbeat=load("ccbridge.ready");
+      if(heartbeat==null||heartbeat.length!=8||Math.abs(System.currentTimeMillis()-java.nio.ByteBuffer.wrap(heartbeat).getLong())>12000){
+         cloudMsg="Sign in with HorizenDrive (F8)";
+         bridge("open",new byte[]{1});return;
+      }
+      originX=mc.player.getBlockX()>>4;originZ=mc.player.getBlockZ()>>4;
+      radius=Math.min(32,mc.options.renderDistance().get());sweep=0;pending=0;cloudMsg="Cloud / click Scan to stop";
+   }
+   private void packed(Minecraft mc,int x,int z,java.io.DataOutputStream out)throws Exception{
+      var chunk=mc.level.getChunk(x,z);
+      out.writeInt(x);out.writeInt(z);
+      var sections=chunk.getSections();
+      var buf=new net.minecraft.network.FriendlyByteBuf(io.netty.buffer.Unpooled.buffer());
+      try{
+         for(int s=sections.length-1;s>=0;s--){
+            var section=sections[s];if(section.hasOnlyAir())continue;
+            int y=mc.level.getSectionYFromSectionIndex(s)*16;
+            if((cave||mc.level.dimensionType().hasCeiling())&&(y>mc.player.getBlockY()+1||y+15<mc.player.getBlockY()-18))continue;
+            buf.clear();section.getStates().write(buf);
+            int bits=buf.readUnsignedByte();int count=bits==0?1:bits<=8?buf.readVarInt():net.minecraft.world.level.block.Block.BLOCK_STATE_REGISTRY.size();
+            out.writeInt(y);out.writeByte(bits);out.writeInt(count);
+            for(int j=0;j<count;j++){
+               var state=net.minecraft.world.level.block.Block.stateById(bits<=8?buf.readVarInt():j);
+               out.writeByte(state.getMapColor(mc.level,BlockPos.ZERO).id);
+            }
+            byte[] raw=new byte[buf.readableBytes()];buf.readBytes(raw);out.write(raw);
+         }
+         out.writeInt(Integer.MIN_VALUE);
+      }finally{buf.release();}
+   }
+   private void survey(Minecraft mc){
+      if(sweep<0)return;
+      try{
+         int side=radius*2+1;
+         if(pending>0){
+            byte[] reply=load("ccbridge.reply");
+            if(System.currentTimeMillis()-sent>45000){cloudStop("Cloud timeout / retry");return;}
+            if(reply==null||reply.length<8||java.nio.ByteBuffer.wrap(reply).getLong()!=requestId)return;
+            if(reply.length!=8+256*pending){cloudStop("Cloud failed / F8 for details");return;}
+            for(int j=0;j<pending;j++){
+               byte[] raw=Arrays.copyOfRange(reply,8+j*256,8+(j+1)*256);
+               int first=0;while(first<256&&raw[first]==0)first++;
+               if(first==256)continue;
+               long k=id(cloudX[j],cloudZ[j]);tiles.put(k,raw);dirty.add(k);catalog.put(k,raw[136]==0?raw[first]:raw[136]);
+            }
+            pending=0;bridge("reply",null);bridge("request",null);
+            if(dirty.size()>=32)flush();
+         }
+         if(sweep>=side*side){
+            cloudStop("Scan complete / F8 for Drive");
+            bridge("save",scope.getBytes(java.nio.charset.StandardCharsets.UTF_8));return;
+         }
+         var bytes=new java.io.ByteArrayOutputStream();var out=new java.io.DataOutputStream(bytes);
+         requestId=System.currentTimeMillis();out.writeLong(requestId);
+         out.writeInt((cave||mc.level.dimensionType().hasCeiling())?mc.player.getBlockY()+1:Integer.MAX_VALUE);
+         for(int n=0;n<32&&sweep<side*side&&pending<4&&bytes.size()<240000;n++){
+            int x=originX+sweep%side-radius,z=originZ+sweep/side-radius;sweep++;
+            if(!mc.level.hasChunkAt(x*16,z*16))continue;
+            packed(mc,x,z,out);cloudX[pending]=x;cloudZ[pending++]=z;
+         }
+         if(pending>0){sent=System.currentTimeMillis();bridge("request",bytes.toByteArray());}
+      }catch(Exception e){cloudStop("Cloud unavailable / check storage");}
+   }
+   private void png(int w,int h,int[] rgb){
+      try{
+         var bytes=new java.io.ByteArrayOutputStream();var out=new java.io.DataOutputStream(bytes);
+         out.writeLong(0x89504e470d0a1a0aL);
+         var buf=new java.io.ByteArrayOutputStream();var header=new java.io.DataOutputStream(buf);
+         header.writeInt(w);header.writeInt(h);header.write(new byte[]{8,2,0,0,0});
+         chunk(out,"IHDR",buf.toByteArray());buf.reset();
+         var z=new java.util.zip.DeflaterOutputStream(buf);
+         byte[] line=new byte[w*3+1];
+         for(int y=0;y<h;y++){int j=1;for(int x=0;x<w;x++){int c=rgb[y*w+x];line[j++]=(byte)(c>>16);line[j++]=(byte)(c>>8);line[j++]=(byte)c;}z.write(line);}
+         z.close();chunk(out,"IDAT",buf.toByteArray());chunk(out,"IEND",new byte[0]);
+         EagRuntime.downloadFileWithName("Carbon-Atlas.png",bytes.toByteArray());
+      }catch(Exception e){storageError=true;}
+   }
+   private void chunk(java.io.DataOutputStream out,String type,byte[] data)throws java.io.IOException{
+      byte[] head=type.getBytes(java.nio.charset.StandardCharsets.UTF_8);
+      var crc=new java.util.zip.CRC32();crc.update(head);crc.update(data);
+      out.writeInt(data.length);out.write(head);out.write(data);out.writeInt((int)crc.getValue());
+   }
+   void flush(){
+      if(!dirty.isEmpty())index();
+      for(long k:dirty)store(tileKey(k),tiles.get(k));
+      dirty.clear();
+   }
+   void openWorld(String name){
+      pending=0;cloudMsg="";flush();scope=name;cave=false;sweep=-1;restoreIndex();tiles.clear();pins.clear();died=storageError=false;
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
+   private int pinColor(Pin pin){
+      if(pin.death)return 0xffff7777;
+      if(pin.name.startsWith("!"))return 0xffff984c;
+      if(pin.name.startsWith("+"))return 0xff64efb1;
+      if(pin.name.startsWith("#"))return 0xffbe99ff;
+      return GOLD;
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
+         if(!died&&deaths){int deathsFound=0;for(var pin:pins)if(pin.death)deathsFound++;if(deathsFound>=10)for(int j=0;j<pins.size();j++)if(pins.get(j).death){pins.remove(j);break;}pins.add(new Pin(p.blockPosition(),"Death "+(pins.size()+1),true));save();}
+         died=true;return;
+      }
+      died=false;
+      if(mc.isPaused()||sweep>=0)return;
+      var pos=p.blockPosition();
+      // Record a circular footprint at the player's feet, never the detached camera.
+      for(int n=0;n<3;n++){
+         int dz=row++%33-16,z=pos.getZ()+dz;
+         for(int dx=-16;dx<=16;dx++){
+            int x=pos.getX()+dx;
+            if(dx*dx+dz*dz>256||!w.hasChunkAt(x,z))continue;
+            capture(mc,x,z,pos.getY());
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
+         int c=pinColor(pin);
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
+         g.centeredText(font,"! orange   + green   # purple",width/2,height/2-30,GOLD);
+         super.extractRenderState(g,x,y,t);
+      }
+   }
+   private final class AtlasScreen extends Screen{
+      
+      AtlasScreen(BlockPos center){super(Component.literal("CarbonClient Atlas"));center(center);}
+      private void center(BlockPos p){cx=p.getX();cz=p.getZ();}
+      private void zoom(int by){scale=Math.max(minScale(),Math.min(16,scale*(by>0?2:.5)));}
+      private int sx(int x){return width/2+(int)Math.round((x-cx)*scale);}
+      private int sz(int z){return height/2+(int)Math.round((z-cz)*scale);}
+      private boolean waiting;
+      private java.util.zip.ZipInputStream zip;
+      private byte[] region;
+      private int cursor,regions,imported,skipped;
+      private String progress="";
+      private long total;
+      private void readChunk(int index)throws Exception{
+         int n=index*4;
+         int off=((region[n]&255)<<16|(region[n+1]&255)<<8|(region[n+2]&255))*4096;
+         if(off==0)return;
+         if(off<8192||off>region.length-5)throw new java.io.IOException();
+         var stream=new java.io.DataInputStream(new java.io.ByteArrayInputStream(region,off,region.length-off));
+         int len=stream.readInt()-1;int kind=stream.readUnsignedByte();
+         if(len<=0||len>region.length-off-5||len>2097152)throw new java.io.IOException();
+         java.io.InputStream input=new java.io.ByteArrayInputStream(region,off+5,len);
+         if(kind==2)input=new java.util.zip.InflaterInputStream(input);
+         else if(kind==1)input=new java.util.zip.GZIPInputStream(input);
+         else if(kind!=3)throw new java.io.IOException();
+         net.minecraft.nbt.CompoundTag tag;
+         try(var data=new java.io.DataInputStream(input)){tag=net.minecraft.nbt.NbtIo.read(data,net.minecraft.nbt.NbtAccounter.create(8388608));}
+         int tx=tag.getIntOr("xPos",9999999),tz=tag.getIntOr("zPos",9999999);
+         if(tx< -1875000||tz< -1875000||tx>=1875000||tz>=1875000)return;
+         var sections=tag.getListOrEmpty("sections");
+         byte[] result=new byte[256];int[] heights=new int[256];Arrays.fill(heights,Integer.MIN_VALUE);
+         for(int j=sections.size()-1;j>=0;j--){
+            var section=sections.getCompoundOrEmpty(j);int high=section.getIntOr("Y",0)*16;
+            var states=section.getCompoundOrEmpty("block_states");var palette=states.getListOrEmpty("palette");
+            int size=palette.size();if(size==0||size>4096)continue;
+            int[] colors=new int[size];
+            for(int i=0;i<size;i++){
+               var name=net.minecraft.resources.Identifier.tryParse(palette.getCompoundOrEmpty(i).getStringOr("Name","minecraft:air"));
+               if(name==null)continue;
+               var block=net.minecraft.core.registries.BuiltInRegistries.BLOCK.getValue(name);
+               if(block!=null)colors[i]=block.defaultBlockState().getMapColor(minecraft.level,BlockPos.ZERO).id;
+            }
+            if(size==1&&colors[0]==0)continue;
+            long[] words=states.getLongArray("data").orElse(new long[0]);
+            int bits=Math.max(4,32-Integer.numberOfLeadingZeros(size-1)),per=64/bits;
+            for(int i=0;i<256;i++){
+               for(int y=15;y>=0&&high+y>heights[i];y--){
+                  int p=y*256+i;
+                  int idx=size==1?0:(int)(words[p/per]>>>((p%per)*bits))&((1<<bits)-1);
+                  if(idx>=size||colors[idx]==0)continue;
+                  heights[i]=high+y;result[i]=(byte)(colors[idx]*4+1);break;
+               }
+            }
+         }
+         int first=0;while(first<256&&result[first]==0)first++;
+         if(first==256)return;
+         long k=id(tx,tz);
+         byte[] prior=tile(tx<<4,tz<<4);
+         for(int i=0;i<256;i++)if(prior[i]==0)prior[i]=result[i];
+         catalog.put(k,result[first]);dirty.add(k);imported++;
+      }
+      private void finishImport(){
+         if(zip!=null)try{zip.close();}catch(Exception ignored){}
+         waiting=false;zip=null;region=null;flush();
+         progress=imported+" chunks / "+skipped+" skipped";if(imported>0)fit();
+      }
+      private void pump(){
+         try{
+            if(waiting&&EagRuntime.fileChooserHasResult()){
+               waiting=false;var file=EagRuntime.getFileChooserResult();if(file==null||file.fileData==null)return;
+               if(file.fileData.length>134217728){progress="ZIP exceeds 128 MiB";return;}
+               zip=new java.util.zip.ZipInputStream(new java.io.ByteArrayInputStream(file.fileData));
+               imported=skipped=regions=0;total=0;
+            }
+            if(zip==null)return;
+            if(region==null){
+               var entry=zip.getNextEntry();if(entry==null){finishImport();return;}
+               String path="/"+entry.getName();
+               boolean wanted=path.contains("/region/r.")&&path.endsWith(".mca")&&!path.contains("/DIM-1/")&&!path.contains("/DIM1/")&&!path.contains("/dimensions/");
+               var buf=new java.io.ByteArrayOutputStream();byte[] tmp=new byte[32768];int len;
+               while((len=zip.read(tmp))!=-1){
+                  total+=len;
+                  if(total>536870912||buf.size()>33554432)throw new java.io.IOException();
+                  if(wanted)buf.write(tmp,0,len);
+               }
+               if(!wanted)return;
+               region=buf.toByteArray();cursor=0;regions++;
+            }
+            for(int i=0;i<4&&cursor<1024;i++)try{while(cursor<1024&&region[cursor*4+3]==0)cursor++;if(cursor<1024)readChunk(cursor++);}catch(Exception ex){skipped++;}
+            if(cursor>=1024){region=null;flush();}
+            progress="Import "+regions+" / "+imported+" chunks";
+         }catch(Exception ex){finishImport();progress="Import stopped / "+imported+" chunks";}
+      }
+      private double scale=4;
+      private double cx,cz;
+      private Pin route;
+      private double minScale(){return Math.max(1,Math.min(width-12,height-65))/60000000.0;}
+      private void fit(){
+         int l=minecraft.player.getBlockX(),r=l,t=minecraft.player.getBlockZ(),b=t;
+         for(long key:catalog.keySet()){int x=(int)(key>>32)*16,z=(int)key*16;l=Math.min(x,l);r=Math.max(x+16,r);t=Math.min(z,t);b=Math.max(z+16,b);}
+         for(var p:pins){l=Math.min(l,p.pos.getX());r=Math.max(r,p.pos.getX());t=Math.min(t,p.pos.getZ());b=Math.max(b,p.pos.getZ());}
+         cx=(l+r)/2.;cz=(t+b)/2.;scale=Math.max(minScale(),Math.min(8,Math.min((width-30.)/(r-l+1),(height-100.)/(b-t+1))));
+      }
+      private void tool(int x,int w,String text,Runnable action){
+         addRenderableWidget(Button.builder(Component.literal(text),b->action.run()).bounds(x,height-24,w,20).build());
+      }
+      private void renderTiles(GuiGraphicsExtractor g,int[] rgb){
+         int block=Math.max(1,(int)Math.ceil(scale)),stride=scale>=1?1:scale>=.5?2:scale>=.25?4:scale>=.125?8:16;
+         int step=Math.max(1,(int)Math.ceil(stride*scale));
+         int drawn=0;
+         for(var e:catalog.entrySet()){
+            long k=e.getKey();int bx=(int)(k>>32)*16,bz=(int)k*16;
+            if(sx(bx+16)<0||sz(bz+16)<0||sx(bx)>width+block||sz(bz)>height+block)continue;
+            byte[] data=stride<16?tile(bx,bz):null;
+            for(int a=0;a<16;a+=stride)for(int b=0;b<16;b+=stride){
+               byte value=data==null?e.getValue():data[b*16+a];
+               if(value==0)continue;
+               int x=sx(bx+a)-block/2,y=sz(bz+b)-block/2;
+               if(x>=width||y>=height||x+step<0||y+step<0)continue;
+               int c=MapColor.getColorFromPackedId(value);
+               if(rgb!=null){
+                  for(int j=Math.max(0,y);j<Math.min(height,y+step);j++)Arrays.fill(rgb,j*width+Math.max(0,x),j*width+Math.min(width,x+step),c);
+               }else{
+                  g.fill(x,y,x+step,y+step,c);
+                  if(scale>=5){
+                     int d=1+((bx+a*17^bz+b*13)&3)%(block-2);
+                     g.fill(x+d,y+1,x+d+1,y+3,0x38000000);
+                     g.fill(x+1,y+block-2,x+3,y+block-1,0x35ffffff);
+                  }
+                  if(++drawn>=55000)return;
+               }
+            }
+         }
+      }
+      private void exportMap(){
+         int[] rgb=new int[width*height];Arrays.fill(rgb,0x0c141e);renderTiles(null,rgb);
+         for(Pin p:pins){int x=sx(p.pos.getX()),z=sz(p.pos.getZ());if(x>=0&&x<width&&z>=0&&z<height)rgb[z*width+x]=p.death?0xff5577:0xffcc44;}
+         png(width,height,rgb);
+      }
+      protected void init(){
+         tool(3,33,"Pin",()->minecraft.gui.setScreen(new Editor(this,null,minecraft.player.blockPosition())));
+         tool(37,32,"Me",()->{center(minecraft.player.blockPosition());scale=4;});
+         tool(70,20,"-",()->zoom(-1));tool(91,20,"+",()->zoom(1));
+         tool(112,31,"Fit",this::fit);tool(144,41,"World",()->{cx=cz=0;scale=minScale();});
+         tool(186,39,"Scan",()->startScan(minecraft));
+         tool(226,47,cave?"Surface":"Caves",()->{if(zip!=null||waiting||sweep>=0)return;cloudMsg="";flush();cave=!cave;sweep=-1;tiles.clear();restoreIndex();rebuildWidgets();});
+         tool(274,38,"PNG",this::exportMap);
+         if(width>=365)tool(width-49,46,"Close",this::onClose);
+      }
+      public boolean isPauseScreen(){return false;}
+      public void tick(){super.tick();pump();if(sweep>=0||!cloudMsg.isEmpty())progress=cloudMsg;if(minecraft.level!=null&&minecraft.player!=null)survey(minecraft);}
+      public void onClose(){if(sweep>=0)cloudStop("");if(zip!=null)finishImport();flush();super.onClose();}
+      public boolean keyPressed(KeyEvent e){if(e.key()==77){onClose();return true;}return super.keyPressed(e);}
+      public boolean mouseScrolled(double x,double y,double dx,double dy){zoom(dy>0?1:-1);return true;}
+      public boolean mouseDragged(MouseButtonEvent e,double x,double y){cx-=x/scale;cz-=y/scale;return true;}
+      public boolean mouseClicked(MouseButtonEvent e,boolean dbl){
+         if(super.mouseClicked(e,dbl))return true;
+         if(e.y()<24&&e.x()<85){if(sweep>=0)return true;cloudMsg="";
+            if(zip!=null){finishImport();return true;}
+            if(!minecraft.isLocalServer()||cave||!minecraft.level.dimension().equals(net.minecraft.world.level.Level.OVERWORLD)){progress="Local surface only";return true;}
+            waiting=true;EagRuntime.displayFileChooser(null,"zip");return true;
+         }
+         if(e.y()<24||e.y()>height-27)return false;
+         for(int i=pins.size()-1;i>=0;i--){
+            Pin p=pins.get(i);
+            if(Math.abs(e.x()-sx(p.pos.getX()))<7&&Math.abs(e.y()-sz(p.pos.getZ()))<8){
+               if(e.button()==1){route=route==p?null:p;return true;}minecraft.gui.setScreen(new Editor(this,p,p.pos));return true;
+            }
+         }
+         return true;
+      }
+      public void extractRenderState(GuiGraphicsExtractor g,int mx,int my,float dt){
+         g.fill(0,0,width,height,0xff0e151e);
+         renderTiles(g,null);
+         var me=minecraft.player.blockPosition();
+         int px=sx(me.getX()),py=sz(me.getZ());
+         g.fill(px-4,py-4,px+5,py+5,0xff091321);g.fill(px-2,py-2,px+3,py+3,MINT);
+         if(route!=null){
+            for(int i=0;i<=80;i++){double t=i/80.;int x=(int)(px*(1-t)+sx(route.pos.getX())*t),y=(int)(py*(1-t)+sz(route.pos.getZ())*t);
+               if(x>=0&&y>=0&&x<width&&y<height)g.fill(x,y,x+2,y+2,MINT);}
+         }
+         for(Pin p:pins){
+            int x=sx(p.pos.getX()),y=sz(p.pos.getZ());
+            if(x<0||x>width||y<0||y>height)continue;
+            int c=pinColor(p);
+            g.fill(x,y-8,x+1,y+2,0xffffffff);g.fill(x+1,y-8,x+7,y-3,c);
+            g.centeredText(font,p.name,x,y-19,c);
+         }
+         g.fill(0,0,width,24,0xff101722);g.fill(0,height-28,width,height,0xff101722);
+         g.text(font,zip==null?"Atlas 2 / ZIP":"Stop import",8,8,MINT,false);
+         g.centeredText(font,sweep<0?(cave?"CAVE":"SURFACE")+" / "+catalog.size()+" tiles":"Scanning "+(100*sweep/((radius*2+1)*(radius*2+1)))+"%",width/2,8,MINT);
+         String info="X "+(int)cx+"   Z "+(int)cz;
+         g.text(font,info,width-font.width(info)-8,8,0xffcbd5db,false);
+         int factor=minecraft.level.dimensionType().hasCeiling()?8:1;
+         String status="View "+(int)Math.min(60000000,width/scale)+" m   "+(factor==8?"Overworld ":"Nether ")+(int)Math.floor(cx*factor/(factor==8?1:8))+" / "+(int)Math.floor(cz*factor/(factor==8?1:8));
+         if(route!=null)status="To "+route.name+" / "+(int)Vec3.atCenterOf(route.pos).distanceTo(minecraft.player.position())+" m";
+         if(!progress.isEmpty())g.text(font,progress,8,43,GOLD,false);
+         int visible=0;
+         for(long key:catalog.keySet()){
+            int x=sx(((int)(key>>32))*16+8),z=sz(((int)(long)key)*16+8);
+            if(x>=0&&x<width&&z>=0&&z<height)visible++;
+         }
+         String area="Mapped ~"+Math.min(100,(int)(visible*25600.0*scale*scale/width/height))+"%";
+         g.text(font,area,width-font.width(area)-8,height-41,MINT,false);
+         g.fill(4,26,font.width(status)+12,40,0xde08131b);g.text(font,status,8,29,MINT,false);
+         super.extractRenderState(g,mx,my,dt);
+      }
+   }
+}
diff --git a/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
new file mode 100644
index 00000000..79aaf551
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
@@ -0,0 +1,1586 @@
+package net.minecraft.client.gui;
+import net.minecraft.world.item.*;
+import net.minecraft.world.entity.EquipmentSlot;
+import net.minecraft.core.Direction;
+import net.minecraft.world.level.block.entity.*;
+import net.minecraft.world.InteractionHand;
+import net.minecraft.world.phys.BlockHitResult;
+
+import java.util.*;
+import net.minecraft.world.effect.MobEffects;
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
+   public static boolean privateGame(Minecraft mc){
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
+   private boolean armor=true,map,tool,totem,loaded;
+   final CarbonPlans plans=new CarbonPlans();
+   final CarbonAtlas atlas=new CarbonAtlas();
+   public static boolean flight,water,safe,bridge,noFog;
+   boolean fps,right=true,tint=true,chests,equip,crystal,sorting,diagonal=true;
+   private String scope="",note="";
+   private int noteTicks,scale=3;
+   private final Classic.TotemGate totemGate=new Classic.TotemGate();
+   private Object totemPlayer;
+   private int seenPops;
+   private int stripe;
+   private final String[] names={"X-ray","Zoom","Fullbright","Freecam","Atlas","Waypoint","Armor HUD","Auto tool","Auto totem","Fly","Sprint","Sneak","XYZ","Kill Aura","Auto armor","Auto crystal","Jesus","Safe walk","Bridger","FPS","Chests","No fog","Sort bag","Banners","Death pins","Hide lava","Fire res"};
+   private final int[] keys={88,67,66,0,77,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0};
+   private static final int GREEN=0xFF63F5C4;
+   private void notifyUser(String message){note=message;noteTicks=75;toast=net.minecraft.util.Util.getMillis();}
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
+      write("carbon.v6.style",""+theme);write("carbon.v6.hud",combatHud?"on":"off");
+      write("carbon.v6.fav",String.join(";",favorites));
+      StringBuilder b=new StringBuilder();
+      for(boolean f:new boolean[]{autoSprint,coordinates,focus,armor,map,tool,mining?previousTotem:totem,bright,
+         terrain.contains(Blocks.STONE),terrain.contains(Blocks.DEEPSLATE),terrain.contains(Blocks.NETHERRACK)})
+         b.append(f?'1':'0');
+      for(Ore o:Ore.values())b.append(selected.contains(o)?'1':'0');
+      b.append(scale);
+      for(int k:keys)b.append(',').append(k);
+      write("carbon.v2",b.toString());
+      StringBuilder bindings=new StringBuilder();
+      for(Classic c:Classic.all)if(c.key>0)bindings.append(c.name()).append('=').append(c.key).append(',');
+      write("carbon.classic.keys",bindings.toString());
+      StringBuilder config=new StringBuilder();
+      if(Classic.AutoConfig.on)for(Classic c:Classic.all)if(c.visual()&&c.on)config.append(c.name()).append(',');
+      write("carbon.classic.visuals",Classic.AutoConfig.on?"1,"+config:"");
+      StringBuilder ext=new StringBuilder();
+      for(boolean f:new boolean[]{fps,right,tint,chests,equip,water,safe,noFog,diagonal,atlas.banners,atlas.deaths})ext.append(f?'1':'0');
+      write("carbon.v3",ext.toString());
+      write("carbon.hideLava",terrain.contains(Blocks.LAVA)?"1":"0");
+   }
+   private void restore(){
+      loaded=true;
+      favorites.addAll(Arrays.asList(read("carbon.v6.fav").split(";")));
+      String style=read("carbon.v6.style");if(style.length()==1&&style.charAt(0)>='0'&&style.charAt(0)<='4')theme=style.charAt(0)-'0';
+      combatHud=!read("carbon.v6.hud").equals("off");
+      try{
+         String profile=read("carbon.classic.visuals");
+         if(profile.startsWith("1,")){
+            Classic.AutoConfig.on=true;
+            for(Classic c:Classic.all)if(c.visual()&&profile.contains(","+c.name()+","))c.on=true;
+         }
+         for(String pair:read("carbon.classic.keys").split(",")){
+            int idx=pair.indexOf('=');
+            if(idx<1)continue;
+            int k=Integer.parseInt(pair.substring(idx+1));
+            if(k>=65&&k<=90)for(Classic c:Classic.all)if(c.name().equals(pair.substring(0,idx)))c.key=k;
+         }
+      }catch(Exception ignored){}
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
+      if(mining&&code==295){endMine(mc,"Stopped",false);return true;}
+      if(duel&&code==295){stopDuel();notifyUser("PvP Bot stopped");return true;}
+      if(code==75){plans.open(mc);return true;}
+      for(Classic c:Classic.all)if(c.key==code){
+         c.toggle(mc);notifyUser(c.name()+(c==Classic.EasyPearl||c==Classic.QuickPerspectiveSwap?"":c.on?" ON":" OFF"));return true;
+      }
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
+         case 8 -> {if(mining)return;totem=!totem;totemGate.reset();}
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
+      if(totem){
+         boolean empty=p.getOffhandItem().isEmpty();
+         int source=-1;
+         if(empty)for(int i=0;i<36;i++)if(inv.getItem(i).is(Items.TOTEM_OF_UNDYING)){source=i;break;}
+         boolean moving=p.isSwimming()||opt.keyUp.isDown()||opt.keyDown.isDown()||opt.keyLeft.isDown()||opt.keyRight.isDown()
+               ||opt.keyJump.isDown()||p.getDeltaMovement().horizontalDistanceSqr()>0.0004;
+         boolean blocked=opt.keySwapOffhand.isDown()||!p.inventoryMenu.getCarried().isEmpty();
+         boolean waiting=totemGate.waiting();
+         if(totemGate.ready(empty,source>=0,moving,blocked)){
+            mc.gameMode.handleContainerInput(p.inventoryMenu.containerId,source<9?36+source:source,40,net.minecraft.world.inventory.ContainerInput.SWAP,p);
+            return;
+         }
+         if(!waiting&&totemGate.waiting())notifyUser("Totem swap reverted");
+      }
+      if(duel)return;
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
+         if(inv.getSelectedSlot()!=best)Classic.select(p,best);
+      }
+   }
+   private boolean combatHud=true, preview, hitSound, adaptive, perf, quiet, eco;
+   private int oldDistance,extraRows;
+   private double oldScale;
+   private net.minecraft.client.CloudStatus oldCloud;
+   private net.minecraft.server.level.ParticleStatus oldParticles;
+   private final Set<String> favorites=new LinkedHashSet<>();
+   private int hitTone, hits, hitAge, lastHurt, targetAge, theme, pace, benchmark, samples, low, sum, savedRange, previousCap, bgCap;
+   private double damage;
+   private long toast;
+   private String bench="";
+   private final int[] graph=new int[32];
+   public static final Deque<Long> clicks=new ArrayDeque<>();
+   public static void clicked(){if(clicks.size()>100)clicks.removeFirst();clicks.addLast(net.minecraft.util.Util.getMillis());}
+   private net.minecraft.world.entity.LivingEntity foe;
+   private float hp;
+   private static final int[] accents={0xff36e3ed,0xffdddddd,0xff96ff52,0xff8bbaff,0xffff546c};
+   private int accent(){return accents[theme];}
+   private int cps(){
+      long now=net.minecraft.util.Util.getMillis();
+      while(!clicks.isEmpty()&&now-clicks.peekFirst()>=1000)clicks.removeFirst();
+      return clicks.size();
+   }
+   private void sample(Minecraft mc){
+      var p=mc.player;var o=mc.options;
+      if(foe!=null&&(foe.level()!=mc.level||--targetAge<=0))foe=null;
+      if(mc.hitResult instanceof net.minecraft.world.phys.EntityHitResult r&&r.getEntity() instanceof net.minecraft.world.entity.LivingEntity e&&e!=p){
+         if(e!=foe){foe=e;hp=e.getHealth();}
+         targetAge=45;
+      }
+      if(foe!=null){
+         float now=foe.getHealth();
+         if(now<hp&&p.distanceToSqr(foe)<36&&cps()>0){
+            damage+=hp-now;hits++;hitAge=6;
+            if(hitSound)mc.getSoundManager().play(net.minecraft.client.resources.sounds.SimpleSoundInstance.forUI(
+               hitTone==0?net.minecraft.sounds.SoundEvents.UI_BUTTON_CLICK.value():net.minecraft.sounds.SoundEvents.EXPERIENCE_ORB_PICKUP,1.65f));
+         }
+         hp=now;
+      }
+      if(hitAge>0)hitAge--;
+      if(++pace%3==0){System.arraycopy(graph,1,graph,0,31);graph[31]=cps();}
+      if(quiet&&!mc.isWindowActive()&&bgCap==0){bgCap=o.framerateLimit().get();o.framerateLimit().set(20);}
+      if(bgCap>0&&(!quiet||mc.isWindowActive())){o.framerateLimit().set(bgCap);bgCap=0;}
+      if(pace%20!=0||!mc.isWindowActive())return;
+      int f=mc.getFps();
+      if(f<=0)return;
+      if(benchmark>0){
+         sum+=f;low=Math.min(low,f);samples++;
+         if(--benchmark==0){bench="Avg "+sum/samples+"  Low "+low+" FPS";notifyUser(bench);}
+      }
+      if(adaptive&&pace%160==0&&mc.gui.screen()==null){
+         int n=o.renderDistance().get();
+         int want=f<28?Math.max(2,n-1):f>53&&n<savedRange?n+1:n;
+         if(want!=n)o.renderDistance().set(want);
+      }
+   }
+   private void dashboard(Minecraft mc,GuiGraphicsExtractor g){
+      var p=mc.player;int a=accent(),w=g.guiWidth(),h=g.guiHeight(),x=8,y=h-103;
+      if(perf||benchmark>0){
+         long mem=(net.lax1dude.eaglercraft.v1_8.EagRuntime.totalMemory()-net.lax1dude.eaglercraft.v1_8.EagRuntime.freeMemory())/1048576;
+         String stats=mc.getFps()+" FPS   "+mc.options.renderDistance().get()+" ch   "+mem+" MiB";
+         g.fill(w-mc.font.width(stats)-13,21,w-4,35,0xd4071019);
+         g.text(mc.font,stats,w-mc.font.width(stats)-8,24,a,false);
+         if(benchmark>0||!bench.isEmpty())g.text(mc.font,benchmark>0?"Benchmark "+benchmark+"s":bench,w-113,38,a);
+      }
+      if(!combatHud||mc.gui.screen()!=null)return;
+      int count=p.getInventory().countItem(Items.TOTEM_OF_UNDYING);
+      g.fill(x,y,x+112,y+53,0xde08121c);g.fill(x,y,x+112,y+1,a);
+      g.text(mc.font,cps()+" CPS",x+5,y+5,a,false);
+      for(int i=0;i<32;i++)g.fill(x+44+i*2,y+14-Math.min(10,graph[i]),x+45+i*2,y+15,a);
+      g.text(mc.font,"Totems "+count+"  Hits "+hits,x+5,y+19,0xffeef7fa,false);
+      g.text(mc.font,"Est. damage "+(int)damage,x+5,y+30,0xffa9c7d9,false);
+      int ready=(int)(102*p.getAttackStrengthScale(0));
+      g.fill(x+5,y+44,x+107,y+47,0xff243647);g.fill(x+5,y+44,x+5+ready,y+47,a);
+      if(foe!=null){
+         int fx=w-121;
+         g.fill(fx,y,w-7,y+38,0xdc07121a);
+         g.text(mc.font,mc.font.plainSubstrByWidth(foe.getName().getString(),102),fx+5,y+5,a,false);
+         g.text(mc.font,(int)Math.ceil(hp)+" HP  "+foe.getArmorValue()+" DEF  "+(int)p.distanceTo(foe)+"m",fx+5,y+17,-1,false);
+         g.fill(fx+5,y+30,fx+109,y+33,0xff25374a);
+         g.fill(fx+5,y+30,fx+5+(int)(104*hp/Math.max(1,foe.getMaxHealth())),y+33,0xffff7485);
+      }
+      if(hitAge>0){g.centeredText(mc.font,"×",w/2,h/2-4,a);if(hitAge>=5&&foe!=null){mc.particleEngine.createTrackingEmitter(foe,net.minecraft.core.particles.ParticleTypes.CRIT,1);hitAge=4;}}
+      if(preview){
+         int l=w/2-81,t=Math.max(4,h/2-66);
+         g.fill(l-3,t-3,l+165,t+55,0xdf0a111b);
+         for(int i=0;i<27;i++){var stack=p.getInventory().getItem(i+9);if(!stack.isEmpty()){int xx=l+18*(i%9),yy=t+18*(i/9);g.item(stack,xx,yy);g.itemDecorations(mc.font,stack,xx,yy);}}
+         var hand=p.getMainHandItem();
+         for(var slot:EquipmentSlot.values())if(slot==EquipmentSlot.HEAD||slot==EquipmentSlot.CHEST||slot==EquipmentSlot.LEGS||slot==EquipmentSlot.FEET){
+            double diff=rating(hand,slot)-rating(p.getItemBySlot(slot),slot);
+            if(rating(hand,slot)>0){g.centeredText(mc.font,slot.name()+"  "+(diff>=0?"+":"")+Math.round(diff*10)/10.0,l+81,t+58,a);break;}
+         }
+      }
+   }
+   private void hud(Minecraft mc,GuiGraphicsExtractor g){
+      var p=mc.player;
+      if(noteTicks>0){
+         int tx=g.guiWidth()-mc.font.width(note)-15+(int)Math.max(0,150-(net.minecraft.util.Util.getMillis()-toast))/2;
+         g.fill(tx-6,45,g.guiWidth(),62,0xef081320);g.fill(tx-6,45,tx-4,62,accent());g.text(mc.font,note,tx,49,accent(),false);
+      }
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
+      extraHud(mc,g);dashboard(mc,g);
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
+   // Activation lasts only for the current session.
+   private enum DuelMode { Classic, Crystal, Mace, TNTMinecart }
+   private enum Style {
+      Balanced(2.35,10), Aggressive(1.8,7), Defensive(2.7,14);
+      final double spacing;
+      final int healAt;
+      Style(double spacing,int healAt){this.spacing=spacing;this.healAt=healAt;}
+   }
+   private DuelMode duelMode=DuelMode.Classic;
+   private Style style=Style.Balanced;
+   private boolean duel;
+   private int originalSlot,attacks,healAfter,crystalAfter;
+   private String phase="Ready";
+   private final Set<net.minecraft.client.KeyMapping> held=new HashSet<>();
+   private net.minecraft.client.player.LocalPlayer fighter;
+   private void press(net.minecraft.client.KeyMapping key){
+      if(!key.isDown()){key.setDown(true);held.add(key);}
+   }
+   private void releaseKeys(){
+      for(var k:held)k.setDown(false);
+      held.clear();
+   }
+   private void stopDuel(){
+      releaseKeys();
+      if(fighter!=null)fighter.getInventory().setSelectedSlot(originalSlot);
+      duelTarget=null;lastSeen=null;resetAfter=followUntil=recoverUntil=spawnUntil=breakUntil=0;lastCrystal=-1;fighter=null;duel=false;plan=null;using="";guardUntil=guardAfter=buffAfter=launchAfter=landingUntil=waitUntil=0;
+   }
+   private void toggleDuel(Minecraft mc){
+      if(mining){notifyUser("Stop miner first");return;}
+      if(duel){stopDuel();notifyUser("PvP Bot stopped");return;}
+      if(mc.player==null||mc.level==null){
+         notifyUser("Join a world first");return;
+      }
+      fighter=mc.player;originalSlot=fighter.getInventory().getSelectedSlot();
+      escapeUntil=pearlAfter=anchorAfter=attacks=healAfter=crystalAfter=0;duel=true;phase="Ready";
+   }
+   private void aimAt(Vec3 point){
+      Vec3 d=point.subtract(fighter.getEyePosition());
+      fighter.setYRot((float)Math.toDegrees(Math.atan2(-d.x,d.z)));
+      fighter.setXRot((float)-Math.toDegrees(Math.atan2(d.y,Math.hypot(d.x,d.z))));
+   }
+   private boolean stepSafe(Minecraft mc,int forward,int left){
+      var p=fighter;
+      double a=Math.toRadians(p.getYRot());
+      double x=left*Math.cos(a)-forward*Math.sin(a),z=forward*Math.cos(a)+left*Math.sin(a);
+      double scale=.85/Math.max(1,Math.hypot(x,z));
+      var box=p.getBoundingBox().move(x*scale,0,z*scale);
+      if(!mc.level.noCollision(p,box))return false;
+      var foot=BlockPos.containing(box.getCenter().x,box.minY+.05,box.getCenter().z);
+      var ground=mc.level.getBlockState(foot.below());
+      var space=mc.level.getBlockState(foot);
+      return ground.isFaceSturdy(mc.level,foot.below(),Direction.UP)&&!ground.is(Blocks.MAGMA_BLOCK)
+         &&space.getFluidState().isEmpty()&&!space.is(Blocks.FIRE)&&!space.is(Blocks.SOUL_FIRE);
+   }
+   private void steer(Minecraft mc,double range,boolean retreat){
+      int f=retreat||range<style.spacing-.35?-1:range>style.spacing+.25?1:0;
+      int s=(fighter.tickCount/16%2==0?1:-1);
+      if(f!=0&&stepSafe(mc,f,0)){
+         press(f>0?mc.options.keyUp:mc.options.keyDown);
+         if(range>3.6||!stepSafe(mc,f,s))return;
+      }else if(!stepSafe(mc,0,s)){
+         s=-s;
+         if(!stepSafe(mc,0,s))return;
+      }
+      press(s>0?mc.options.keyLeft:mc.options.keyRight);
+   }
+   private int pearlAfter,escapeUntil,anchorAfter;
+   private int guardUntil,guardAfter,buffAfter,launchAfter,landingUntil,waitUntil;
+   private BlockPos plan,planBlast;
+   private int planEnd,opponent;
+   private String task="",using="";
+   private int hot(Item item){
+      for(int i=0;i<36;i++)if(fighter.getInventory().getItem(i).is(item))return i;
+      return -1;
+   }
+   private boolean equipSlot(Minecraft mc,int slot){
+      if(slot<0)return false;
+      var inv=fighter.getInventory();
+      if(slot<9){inv.setSelectedSlot(slot);return true;}
+      int dest=originalSlot==8?7:8;
+      mc.gameMode.handleContainerInput(fighter.inventoryMenu.containerId,slot,dest,net.minecraft.world.inventory.ContainerInput.SWAP,fighter);
+      waitUntil=fighter.tickCount+2;phase="Preparing "+inv.getItem(dest).getHoverName().getString();
+      return false;
+   }
+   private boolean holdUse(Minecraft mc,InteractionHand hand,String label){
+      if(!mc.gameMode.useItem(fighter,hand).consumesAction())return false;
+      phase=label;
+      if(fighter.isUsingItem()){using=label;press(mc.options.keyUse);}
+      return true;
+   }
+   private boolean guard(Minecraft mc){
+      var p=fighter;
+      if(p.tickCount<guardAfter)return false;
+      boolean off=p.getOffhandItem().is(Items.SHIELD);
+      int shield=hot(Items.SHIELD);
+      if(!off&&shield<0)return false;
+      if(!off&&!equipSlot(mc,shield))return true;
+      if(p.getCooldowns().isOnCooldown(off?p.getOffhandItem():p.getMainHandItem()))return false;
+      guardUntil=p.tickCount+8;guardAfter=p.tickCount+18;
+      return holdUse(mc,off?InteractionHand.OFF_HAND:InteractionHand.MAIN_HAND,"Blocking");
+   }
+   private boolean buff(Minecraft mc,boolean close){
+      var p=fighter;
+      if(p.tickCount<buffAfter||close)return false;
+      for(int i=0;i<36;i++){
+         var stack=p.getInventory().getItem(i);
+         boolean splash=stack.is(Items.SPLASH_POTION);
+         if(!splash&&!stack.is(Items.POTION))continue;
+         if(p.getCooldowns().isOnCooldown(stack))continue;
+         var contents=stack.get(net.minecraft.core.component.DataComponents.POTION_CONTENTS);
+         if(contents==null)continue;
+         boolean need=false,safe=true;
+         for(var fx:contents.getAllEffects()){
+            var type=fx.getEffect();
+            if(!type.value().isBeneficial())safe=false;
+            if((type.equals(MobEffects.SPEED)||type.equals(MobEffects.STRENGTH)||type.equals(MobEffects.FIRE_RESISTANCE))&&!p.hasEffect(type))need=true;
+         }
+         if(!need||!safe)continue;
+         if(!equipSlot(mc,i))return true;
+         if(splash)p.setXRot(90);
+         buffAfter=p.tickCount+(splash?15:38);
+         return holdUse(mc,InteractionHand.MAIN_HAND,splash?"Splash buff":"Drinking");
+      }
+      return false;
+   }
+   private boolean placeAction(Minecraft mc,int slot,BlockPos support,String action){
+      if(slot<0)return false;
+      if(!equipSlot(mc,slot))return true;
+      aimAt(Vec3.atBottomCenterOf(support.above()));
+      if(!useFace(mc,support.immutable(),Direction.UP))return false;
+      fighter.swing(InteractionHand.MAIN_HAND);
+      phase=action;crystalAfter=fighter.tickCount+(duelMode==DuelMode.Crystal?1:4);
+      if(action.equals("Place crystal"))spawnUntil=fighter.tickCount+5;return true;
+   }
+   private boolean clearCell(ClientLevel w,BlockPos b){
+      return w.isEmptyBlock(b)&&w.getBlockState(b.below()).isFaceSturdy(w,b.below(),Direction.UP)
+         &&w.getEntities(null,new net.minecraft.world.phys.AABB(b)).isEmpty();
+   }
+   private BlockPos powerCell(ClientLevel w,BlockPos b){
+      for(var d:Direction.Plane.HORIZONTAL){
+         var q=b.relative(d);
+         if(clearCell(w,q)&&fighter.getEyePosition().distanceTo(Vec3.atBottomCenterOf(q))<=fighter.blockInteractionRange())return q;
+      }
+      return null;
+   }
+   private boolean setupAttack(Minecraft mc,net.minecraft.world.entity.LivingEntity enemy,int sword,int end){
+      var w=mc.level;var p=fighter;
+      boolean cart=duelMode==DuelMode.TNTMinecart;
+      int anchor=hot(Items.RESPAWN_ANCHOR),glow=hot(Items.GLOWSTONE),obs=hot(Items.OBSIDIAN);
+      int rail=hot(Items.ACTIVATOR_RAIL),power=hot(Items.REDSTONE_BLOCK),tnt=hot(Items.TNT_MINECART);
+      if(power<0)power=hot(Items.REDSTONE_TORCH);
+      if(cart&&tnt<0)return false;
+      var center=enemy.blockPosition();
+      if(plan!=null&&(p.tickCount>=planEnd||enemy.getId()!=opponent||enemy.position().distanceTo(Vec3.atCenterOf(plan))>3))plan=null;
+      if(plan==null){
+         double score=Double.MAX_VALUE;
+         for(var b:BlockPos.betweenClosed(center.offset(-2,-1,-2),center.offset(2,1,2))){
+            var point=Vec3.atCenterOf(b);
+            double d=enemy.position().distanceTo(point),self=p.position().distanceTo(point);
+            if(d>2.6||self<d+.7||self<2.5||p.getEyePosition().distanceTo(point)>p.blockInteractionRange()-.45)continue;
+            var state=w.getBlockState(b);
+            boolean empty=clearCell(w,b);
+            String kind="";double rank=d+Math.abs(self-3.2)*.5;
+            if(cart){
+               if(state.is(Blocks.ACTIVATOR_RAIL)&&w.getEntities(null,new net.minecraft.world.phys.AABB(b)).isEmpty()
+                  &&(state.getValue(net.minecraft.world.level.block.state.properties.BlockStateProperties.POWERED)||power>=0&&powerCell(w,b)!=null)){kind="Rail";rank-=5;}
+               else if(empty&&rail>=0&&(w.hasNeighborSignal(b)||power>=0&&powerCell(w,b)!=null))kind="Rail";
+            }else{
+               boolean explosive=!w.environmentAttributes().getValue(net.minecraft.world.attribute.EnvironmentAttributes.RESPAWN_ANCHOR_WORKS,b);
+               if(explosive&&state.is(Blocks.RESPAWN_ANCHOR)&&(glow>=0||state.getValue(net.minecraft.world.level.block.RespawnAnchorBlock.CHARGE)>0)){kind="Anchor";rank-=5;}
+               else if(empty){
+                  boolean crystal=end>=0&&obs>=0&&self<=3.85&&w.isEmptyBlock(b.above())&&w.getEntities(null,new net.minecraft.world.phys.AABB(b.above()).expandTowards(0,1,0)).isEmpty();
+                  if(explosive&&anchor>=0&&glow>=0&&(!crystal||p.tickCount>=anchorAfter&&lastCrystal!=-1))kind="Anchor";
+                  else if(crystal)kind="Crystal";
+               }
+            }
+            if(!kind.isEmpty()&&rank<score){score=rank;plan=b.immutable();task=kind;}
+         }
+         if(plan==null)return false;
+         opponent=enemy.getId();planEnd=p.tickCount+30;
+      }
+      var b=plan;var state=w.getBlockState(b);
+      double self=p.position().distanceTo(Vec3.atCenterOf(b));
+      if(self<2.4||self<enemy.position().distanceTo(Vec3.atCenterOf(b))+.5){plan=null;return false;}
+      if(task.equals("Rail")&&cart){
+         if(state.is(Blocks.ACTIVATOR_RAIL)){
+            if(state.getValue(net.minecraft.world.level.block.state.properties.BlockStateProperties.POWERED)){
+               if(!w.getEntities(null,new net.minecraft.world.phys.AABB(b)).isEmpty()){plan=null;return false;}
+               if(!equipSlot(mc,tnt))return true;
+               if(placeAction(mc,tnt,b,"Launch TNT")){planBlast=b;plan=null;escapeUntil=p.tickCount+75;return true;}
+            }else if(w.hasNeighborSignal(b)){phase="Waiting for power";return true;}
+            else{
+               var q=powerCell(w,b);
+               if(q!=null&&placeAction(mc,power,q.below(),"Power rail"))return true;
+            }
+         }else if(clearCell(w,b)&&placeAction(mc,rail,b.below(),"Place activator rail"))return true;
+      }else if(task.equals("Anchor")&&!cart){
+         if(state.is(Blocks.RESPAWN_ANCHOR)){
+            if(state.getValue(net.minecraft.world.level.block.RespawnAnchorBlock.CHARGE)>0){
+               int trigger=sword;
+               if(trigger<0)for(int i=0;i<9;i++)if(!p.getInventory().getItem(i).is(Items.GLOWSTONE)){trigger=i;break;}
+               if(trigger>=0&&!equipSlot(mc,trigger))return true;
+               if(placeAction(mc,trigger,b,"Trigger anchor")){plan=null;anchorAfter=p.tickCount+70;return true;}
+            }else if(placeAction(mc,glow,b,"Charge anchor"))return true;
+         }else if(clearCell(w,b)&&placeAction(mc,anchor,b.below(),"Place anchor"))return true;
+      }else if(task.equals("Crystal")&&!cart){
+         if(state.is(Blocks.OBSIDIAN)){
+            if(end>=0&&!equipSlot(mc,end))return true;
+            if(placeAction(mc,end,b,"Place crystal")){plan=null;return true;}
+         }else if(clearCell(w,b)&&placeAction(mc,obs,b.below(),"Place obsidian"))return true;
+      }
+      plan=null;return false;
+   }
+   private net.minecraft.world.entity.LivingEntity duelTarget;
+   private int resetAfter,recoverUntil,followUntil,spawnUntil,lastCrystal=-1,breakUntil;
+   private Vec3 lastSeen;
+   private boolean eligible(Minecraft mc,net.minecraft.world.entity.LivingEntity e){
+      if(e==null||e==fighter||!e.isAlive()||e.isRemoved()||e.isSpectator()||!e.isAttackable()||fighter.isAlliedTo(e)||!Classic.valid(mc,e))return false;
+      return e instanceof net.minecraft.world.entity.player.Player player?players&&!player.isCreative():e instanceof net.minecraft.world.entity.monster.Enemy;
+   }
+   private void track(Minecraft mc){
+      var p=fighter;
+      if(!eligible(mc,duelTarget)){
+         duelTarget=null;lastSeen=null;followUntil=0;plan=null;
+         double nearest=144;
+         for(var e:mc.level.getEntitiesOfClass(net.minecraft.world.entity.LivingEntity.class,p.getBoundingBox().inflate(12))){
+            double d=p.distanceToSqr(e);
+            if(d<nearest&&eligible(mc,e)&&p.hasLineOfSight(e)){duelTarget=e;nearest=d;}
+         }
+      }
+      if(duelTarget!=null){
+         if(lastSeen!=null&&lastSeen.distanceTo(duelTarget.position())>5&&p.distanceTo(duelTarget)>7){
+            followUntil=p.tickCount+45;plan=null;
+         }
+         lastSeen=duelTarget.position();
+      }
+   }
+   private boolean pearl(Minecraft mc,boolean flee){
+      var p=fighter;
+      int slot=hot(Items.ENDER_PEARL);
+      if(slot<0||p.tickCount<pearlAfter||p.getHealth()+p.getAbsorptionAmount()<=6||p.getCooldowns().isOnCooldown(p.getInventory().getItem(slot)))return false;
+      Vec3 diff=duelTarget.position().subtract(p.position());
+      double len=Math.hypot(diff.x,diff.z);
+      if(len<.1||!flee&&len<7)return false;
+      var dir=new Vec3(diff.x/len,0,diff.z/len).scale(flee?-1:1);
+      var w=mc.level;
+      for(double angle:new double[]{0,.45,-.45}){
+         for(double dist=flee?15:Math.min(28,len-1.5);dist>=6;dist-=3){
+            var goal=p.position().add(dir.yRot((float)angle).scale(dist));
+            for(int dy:new int[]{0,1,-1,2,-2}){
+               var b=BlockPos.containing(goal).offset(0,dy,0);
+               if(!w.isEmptyBlock(b)||!w.isEmptyBlock(b.above()))continue;
+               var ground=w.getBlockState(b.below());
+               if(!ground.isFaceSturdy(w,b.below(),Direction.UP)||ground.is(Blocks.MAGMA_BLOCK)||ground.is(Blocks.CAMPFIRE)||ground.is(Blocks.CACTUS))continue;
+               var point=Vec3.atBottomCenterOf(b).add(0,.1,0);
+               var eye=p.getEyePosition();
+               double arc=point.subtract(eye).horizontalDistanceSqr()*.0078;
+               var mid=eye.lerp(point,.5).add(0,arc*.25,0);
+               if(!clearRay(w,eye,mid)||!clearRay(w,mid,point))continue;
+               if(!equipSlot(mc,slot))return true;
+               aimAt(point.add(0,arc,0));
+               if(!mc.gameMode.useItem(p,InteractionHand.MAIN_HAND).consumesAction())return false;
+               p.swing(InteractionHand.MAIN_HAND);pearlAfter=p.tickCount+25;followUntil=0;
+               phase=flee?"Escape pearl":"Follow pearl";return true;
+            }
+         }
+      }
+      return false;
+   }
+   private boolean clearRay(ClientLevel w,Vec3 a,Vec3 b){
+      return w.clip(new net.minecraft.world.level.ClipContext(a,b,net.minecraft.world.level.ClipContext.Block.COLLIDER,
+         net.minecraft.world.level.ClipContext.Fluid.NONE,fighter)).getType()==net.minecraft.world.phys.HitResult.Type.MISS;
+   }
+   private static boolean incoming(double height,double vertical,double x,double z,double vx,double vz){
+      if(height<1||vertical>=0)return false;
+      double t=Math.min(24,(vertical+Math.sqrt(vertical*vertical+.16*height))/.08);
+      return Math.hypot(x,z)<5||Math.hypot(x+t*vx,z+t*vz)<5;
+   }
+   private boolean dodge(Minecraft mc){
+      var p=fighter;
+      for(var e:mc.level.players()){
+         if(!eligible(mc,e))continue;
+         var v=e.getDeltaMovement();
+         double y=Math.min(v.y,e.getY()-e.yOld);
+         if(!e.getMainHandItem().is(Items.MACE)&&!(e==duelTarget&&y<-.55))continue;
+         if(!incoming(e.getY()-p.getY(),y,e.getX()-p.getX(),e.getZ()-p.getZ(),e.getX()-e.xOld,e.getZ()-e.zOld))continue;
+         aimAt(e.position());
+         for(int side:new int[]{1,-1,0}){
+            if(!stepSafe(mc,-1,side))continue;
+            press(mc.options.keyDown);
+            if(side!=0)press(side>0?mc.options.keyLeft:mc.options.keyRight);
+            if(!p.isUsingItem()&&e.getY()-p.getY()<9&&p.tickCount>=waitUntil)guard(mc);
+            phase="Dodge mace";return true;
+         }
+      }
+      return false;
+   }
+   private boolean burst(Minecraft mc,net.minecraft.world.entity.LivingEntity e,int slot){
+      var p=fighter;var w=mc.level;
+      if(p.tickCount<crystalAfter)return false;
+      for(var c:w.getEntitiesOfClass(net.minecraft.world.entity.boss.enderdragon.EndCrystal.class,e.getBoundingBox().inflate(3))){
+         if((c.getId()!=lastCrystal||p.tickCount>=breakUntil)&&p.distanceTo(c)>e.distanceTo(c)+.7&&p.isWithinEntityInteractionRange(c,0.0)&&p.hasLineOfSight(c)){
+            aimAt(c.position());mc.gameMode.attack(p,c);p.swing(InteractionHand.MAIN_HAND);
+            lastCrystal=c.getId();breakUntil=p.tickCount+4;spawnUntil=0;plan=null;attacks++;crystalAfter=p.tickCount+1;phase="Detonate";return true;
+         }
+      }
+      if(p.tickCount<spawnUntil){phase="Waiting for crystal";return true;}
+      if(slot<0||plan!=null)return false;
+      BlockPos pick=null;double bestScore=Double.MAX_VALUE;
+      BlockPos base=e.blockPosition().below();
+      for(var b:BlockPos.betweenClosed(base.offset(-2,-1,-2),base.offset(2,2,2))){
+         var state=w.getBlockState(b);
+         if(!(state.is(Blocks.OBSIDIAN)||state.is(Blocks.BEDROCK))||!w.isEmptyBlock(b.above())||!w.isEmptyBlock(b.above(2)))continue;
+         Vec3 point=Vec3.atBottomCenterOf(b.above());
+         if(p.position().distanceTo(point)<=e.position().distanceTo(point)+1
+            ||p.getEyePosition().distanceTo(point)>p.blockInteractionRange()
+            ||!w.getEntities(p,new net.minecraft.world.phys.AABB(b.above()).expandTowards(0,1,0)).isEmpty())continue;
+         double self=p.position().distanceTo(point),dist=e.position().distanceTo(point);
+         if(self>3.85||self<2.5||dist>2.6)continue;
+         double score=dist-.24*self;
+         if(score<bestScore){bestScore=score;pick=b.immutable();}
+      }
+      return pick!=null&&placeAction(mc,slot,pick,"Place crystal");
+   }
+   private void fight(Minecraft mc){
+      releaseKeys();
+      var p=fighter;
+      if(p==null||mc.gameMode==null||mc.player!=p||mc.level==null||!p.isAlive()||p.isSpectator()||camera!=null){
+         stopDuel();notifyUser("PvP Bot stopped / player changed");return;
+      }
+      if(mc.gui.screen()!=null||mc.isPaused()||!mc.isWindowActive()||p.containerMenu!=p.inventoryMenu||p.isPassenger()){
+         using="";phase="Paused";return;
+      }
+      track(mc);
+      boolean evading=duelMode==DuelMode.Mace&&!mc.options.keyAttack.isDown()&&!mc.options.keyUse.isDown()&&(!p.isUsingItem()||!using.isEmpty())&&dodge(mc);
+      if(!using.isEmpty()&&p.isUsingItem()){
+         if(using.equals("Blocking")&&p.tickCount>=guardUntil)mc.gameMode.releaseUsingItem(p);
+         else{press(mc.options.keyUse);phase=using;return;}
+      }
+      using="";
+      if(p.isUsingItem()||mc.options.keyUse.isDown()||mc.options.keyAttack.isDown()||!p.inventoryMenu.getCarried().isEmpty()){phase="Manual";return;}
+      if(evading||p.tickCount<waitUntil)return;
+      var inv=p.getInventory();
+      int sword=-1,apple=-1,end=-1;
+      for(int i=0;i<36;i++){
+         var item=inv.getItem(i);
+         if(item.is(net.minecraft.tags.ItemTags.SWORDS)&&sword<0)sword=i;
+         if(apple<0&&item.is(Items.GOLDEN_APPLE))apple=i;
+         if(end<0&&item.is(Items.END_CRYSTAL))end=i;
+      }
+      if(p.tickCount<escapeUntil){if(planBlast!=null)aimAt(Vec3.atCenterOf(planBlast));steer(mc,0,true);phase="Evade TNT";return;}
+      var target=duelTarget;
+      double best=target==null?Double.MAX_VALUE:p.distanceToSqr(target);
+      if(duelMode==DuelMode.Crystal&&target!=null&&p.getHealth()<=Math.max(10,style.healAt)&&p.tickCount>=resetAfter){
+         plan=null;spawnUntil=0;
+         if(best<64&&pearl(mc,true)){
+            if(p.tickCount>=waitUntil){recoverUntil=p.tickCount+48;resetAfter=p.tickCount+85;}
+            return;
+         }
+         recoverUntil=p.tickCount+40;resetAfter=p.tickCount+80;
+      }
+      if(apple<0)apple=hot(Items.ENCHANTED_GOLDEN_APPLE);
+      if(p.tickCount<recoverUntil&&p.tickCount>=healAfter&&p.getHealth()<=Math.max(10,style.healAt)){
+         for(int i=0;i<36;i++){
+            var item=inv.getItem(i);
+            if(!item.is(Items.SPLASH_POTION)&&!item.is(Items.POTION))continue;
+            var contents=item.get(net.minecraft.core.component.DataComponents.POTION_CONTENTS);
+            if(contents==null||p.getCooldowns().isOnCooldown(item))continue;
+            boolean heal=false,safe=true;
+            for(var fx:contents.getAllEffects()){
+               if(!fx.getEffect().value().isBeneficial())safe=false;
+               if(fx.getEffect().equals(MobEffects.INSTANT_HEALTH))heal=true;
+            }
+            if(!heal||!safe)continue;
+            if(!equipSlot(mc,i))return;
+            if(item.is(Items.SPLASH_POTION))p.setXRot(90);
+            if(holdUse(mc,InteractionHand.MAIN_HAND,"Healing potion")){healAfter=p.tickCount+14;return;}
+         }
+      }
+      if((p.getHealth()<=style.healAt||p.tickCount<recoverUntil&&p.getHealth()<=10)&&apple>=0&&p.tickCount>=healAfter){
+         if(!equipSlot(mc,apple))return;
+         if(mc.gameMode.useItem(p,InteractionHand.MAIN_HAND).consumesAction()){
+            using="Healing";press(mc.options.keyUse);healAfter=p.tickCount+38;phase="Healing";return;
+         }
+      }
+      if(target!=null&&p.tickCount<recoverUntil){
+         aimAt(target.getEyePosition());
+         if(best<64)steer(mc,0,true);
+         phase="Recover";return;
+      }
+      if(plan!=null&&(p.tickCount>=planEnd||target==null||target.getId()!=opponent))plan=null;
+      if(p.tickCount>=crystalAfter&&plan==null&&p.tickCount>=landingUntil&&buff(mc,best<25&&(attacks>0||p.getHealth()<=style.healAt)))return;
+      if(target==null){plan=null;phase=players?"Searching":"Searching / Players OFF";return;}
+      aimAt(target.getEyePosition());
+      double range=Math.sqrt(best);
+      if((p.tickCount<followUntil||range>9)&&p.getHealth()>Math.max(10,style.healAt)&&pearl(mc,false))return;
+      aimAt(target.getEyePosition());
+      if(!p.hasLineOfSight(target)){steer(mc,range,false);phase="Pursue";return;}
+      if(p.tickCount>=spawnUntil&&target.isBlocking()&&target.getUseItem().is(Items.SHIELD)&&p.isWithinEntityInteractionRange(target,0)){
+         for(int i=0;i<36;i++){
+            if(!inv.getItem(i).is(net.minecraft.tags.ItemTags.AXES))continue;
+            if(!equipSlot(mc,i))return;
+            phase="Break shield";
+            if(p.getAttackStrengthScale(0)>=.9f){
+               mc.gameMode.attack(p,target);p.swing(InteractionHand.MAIN_HAND);attacks++;
+            }
+            return;
+         }
+      }
+      if((duelMode==DuelMode.Crystal||duelMode==DuelMode.TNTMinecart)&&range<6&&p.getHealth()>style.healAt){
+         if(p.tickCount<crystalAfter)return;
+         if(duelMode==DuelMode.Crystal&&burst(mc,target,end))return;
+         if(setupAttack(mc,target,sword,end))return;
+      }
+      aimAt(target.getEyePosition());
+      if(duelMode==DuelMode.Mace){
+         int mace=hot(Items.MACE),wind=hot(Items.WIND_CHARGE);
+         if(mace>=0){
+            if(p.onGround()&&range<4&&wind>=0&&p.tickCount>=launchAfter&&p.getHealth()>style.healAt
+               &&mc.level.noCollision(p,p.getBoundingBox().expandTowards(0,5,0))&&!p.getCooldowns().isOnCooldown(inv.getItem(wind))){
+               if(!equipSlot(mc,wind))return;
+               p.setXRot(90);press(mc.options.keyJump);launchAfter=p.tickCount+55;
+               if(mc.gameMode.useItem(p,InteractionHand.MAIN_HAND).consumesAction()){landingUntil=p.tickCount+35;phase="Wind jump";return;}
+               aimAt(target.getEyePosition());
+            }
+            if(!p.onGround()&&(p.tickCount<landingUntil||p.fallDistance>1.5)){
+               if(!equipSlot(mc,mace))return;
+               phase="Line up smash";
+               if(target.position().subtract(p.position()).horizontalDistanceSqr()>1.6)press(mc.options.keyUp);
+               if(p.fallDistance>1.5&&p.getDeltaMovement().y<0&&p.isWithinEntityInteractionRange(target,0)){
+                  mc.gameMode.attack(p,target);p.swing(InteractionHand.MAIN_HAND);attacks++;phase="Mace smash";landingUntil=0;
+               }
+               return;
+            }
+            if(sword<0)sword=mace;
+         }
+      }
+      steer(mc,range,p.getHealth()<=4);
+      if(range<3.6&&(target.swinging||p.getOffhandItem().is(Items.SHIELD)&&p.getAttackStrengthScale(0)<.45f)&&guard(mc))return;
+      phase=range>3?"Approach":"Strafe";
+      if(sword>=0){if(!equipSlot(mc,sword))return;}
+      else if(inv.getSelectedSlot()==end)inv.setSelectedSlot(originalSlot);
+      if(p.isWithinEntityInteractionRange(target,0.0)&&p.getAttackStrengthScale(0)>=.99f){
+         mc.gameMode.attack(p,target);p.swing(InteractionHand.MAIN_HAND);attacks++;phase="Strike";
+      }
+   }
+   private boolean mining,previousTotem,feeding;
+   private final EnumSet<Ore> mineOres=EnumSet.of(Ore.DEBRIS);
+   private final int[] durations={1,5,15,30,60,120,240};
+   private int duration=2,finish,minerSlot,stuck,missingTotem;
+   private long deadline,logoutAt;
+   private String command="home 1",minerState="Idle";
+   private Direction heading;
+   private BlockPos digging;
+   private int mined;
+   private void endMine(Minecraft mc,String reason,boolean complete){
+      if(!mining)return;
+      mining=feeding=false;releaseKeys();totem=previousTotem;totemGate.reset();
+      Classic.autoTotem=totem;
+      if(mc.gameMode!=null)mc.gameMode.stopDestroyBlock();
+      if(mc.player!=null)mc.player.getInventory().setSelectedSlot(minerSlot);
+      minerState=reason+" / "+mined+" blocks";notifyUser(minerState);
+      if(complete&&mc.player!=null&&finish!=0){
+         if(finish==2&&!command.isBlank())mc.player.connection.sendCommand(command.trim());
+         logoutAt=net.minecraft.util.Util.getMillis()+(finish==2?3000:1);
+      }
+   }
+   private boolean editingCommand(){return Minecraft.getInstance().gui.screen() instanceof Panel panel&&panel.editing;}
+   private void startMine(Minecraft mc){
+      if(mining){endMine(mc,"Stopped",false);return;}
+      if(duel||camera!=null||mc.player==null||mc.level==null||logoutAt!=0){notifyUser("Stop other bots first");return;}
+      if(editingCommand()){notifyUser("Confirm command with Enter");return;}
+      if(finish==2&&command.isBlank()){notifyUser("Set a command first");return;}
+      minerSlot=mc.player.getInventory().getSelectedSlot();heading=mc.player.getDirection();
+      previousTotem=totem;totem=mining=true;stuck=mined=missingTotem=0;digging=null;minerState="Starting";
+      deadline=net.minecraft.util.Util.getMillis()+60000L*durations[duration];mc.gui.setScreen(null);
+   }
+   private boolean danger(ClientLevel w,BlockPos b){
+      if(!w.hasChunkAt(b))return true;
+      var state=w.getBlockState(b);
+      return !state.getFluidState().isEmpty()||state.is(Blocks.FIRE)||state.is(Blocks.SOUL_FIRE)
+         ||state.is(Blocks.MAGMA_BLOCK)||state.is(Blocks.POWDER_SNOW)||state.is(Blocks.CACTUS)
+         ||state.getBlock() instanceof net.minecraft.world.level.block.FallingBlock;
+   }
+   private boolean clearToDig(ClientLevel w,BlockPos b){
+      if(danger(w,b)||w.getBlockEntity(b)!=null)return false;
+      for(var face:Direction.values())if(danger(w,b.relative(face)))return false;
+      return true;
+   }
+   private void mineTick(Minecraft mc){
+      releaseKeys();
+      var p=mc.player;var w=mc.level;var now=net.minecraft.util.Util.getMillis();
+      if(p==null||w==null||mc.gameMode==null||!p.isAlive()||p.isSpectator()||p.getHealth()<=8||p.isOnFire()||p.isInWater()||p.isInLava()||camera!=null){
+         endMine(mc,"Danger",false);return;
+      }
+      if(now>=deadline){endMine(mc,"Time up",true);return;}
+      if(mc.gui.screen()!=null||!mc.isWindowActive()||p.containerMenu!=p.inventoryMenu||mc.isPaused()){
+         minerState="Paused";return;
+      }
+      var inv=p.getInventory();
+      if(inv.getFreeSlot()<0){endMine(mc,"Inventory full",false);return;}
+      if(!p.getOffhandItem().is(Items.TOTEM_OF_UNDYING)){
+         if(!p.getOffhandItem().isEmpty()||++missingTotem>40){endMine(mc,"Equip a totem",false);return;}
+         minerState="Equipping totem";assist(mc);return;
+      }
+      missingTotem=0;
+      if(p.isUsingItem()){if(feeding)press(mc.options.keyUse);return;}
+      feeding=false;
+      if(p.getFoodData().getFoodLevel()<=14){
+         for(int i=0;i<9;i++){
+            var food=inv.getItem(i);
+            if(food.is(Items.BREAD)||food.is(Items.COOKED_BEEF)||food.is(Items.GOLDEN_CARROT)||food.is(Items.COOKED_PORKCHOP)||food.is(Items.BAKED_POTATO)){
+               inv.setSelectedSlot(i);
+               feeding=mc.gameMode.useItem(p,InteractionHand.MAIN_HAND).consumesAction();
+               if(feeding){press(mc.options.keyUse);minerState="Eating";return;}
+            }
+         }
+         endMine(mc,"Need food",false);return;
+      }
+      if(!p.onGround()){minerState="Waiting for ground";return;}
+      var feet=p.blockPosition();var next=feet.relative(heading);
+      if(digging!=null&&w.isEmptyBlock(digging)){mined++;digging=null;stuck=0;}
+      if(++stuck>180){endMine(mc,"Path blocked",false);return;}
+      BlockPos goal=null;double nearest=16;
+      for(var b:BlockPos.betweenClosed(feet.offset(-3,0,-3),feet.offset(3,2,3))){
+         var state=w.getBlockState(b);
+         boolean ore=false;
+         for(var kind:mineOres)for(var block:kind.blocks)if(state.is(block))ore=true;
+         if(!ore)continue;
+         var point=Vec3.atCenterOf(b);double dist=p.getEyePosition().distanceToSqr(point);
+         if(dist>=nearest||!clearToDig(w,b))continue;
+         var hit=w.clip(new net.minecraft.world.level.ClipContext(p.getEyePosition(),point,net.minecraft.world.level.ClipContext.Block.COLLIDER,net.minecraft.world.level.ClipContext.Fluid.NONE,p));
+         if(hit.getBlockPos().equals(b)){nearest=dist;goal=b.immutable();}
+      }
+      if(goal==null){
+         if(!w.getBlockState(next.below()).isFaceSturdy(w,next.below(),Direction.UP)||danger(w,next.below())||danger(w,next)||danger(w,next.above())||danger(w,next.above(2))){
+            endMine(mc,"Unsafe path",false);return;
+         }
+         if(!w.isEmptyBlock(next.above()))goal=next.above();
+         else if(!w.isEmptyBlock(next))goal=next;
+         else{
+            p.setYRot(heading.toYRot());p.setXRot(0);
+            if(!feet.equals(lastFeet)){lastFeet=feet;stuck=0;}
+            press(mc.options.keyUp);minerState="Tunneling";return;
+         }
+         if(!clearToDig(w,goal)){endMine(mc,"Unsafe block",false);return;}
+      }
+      var state=w.getBlockState(goal);
+      int choice=-1;float speed=0;
+      for(int i=0;i<9;i++){
+         var pick=inv.getItem(i);
+         if(!pick.is(net.minecraft.tags.ItemTags.PICKAXES)||pick.getMaxDamage()-pick.getDamageValue()<=10||!pick.isCorrectToolForDrops(state))continue;
+         if(pick.getDestroySpeed(state)>speed){choice=i;speed=pick.getDestroySpeed(state);}
+      }
+      if(choice<0||state.getDestroySpeed(w,goal)<0){endMine(mc,"Check pick or block",false);return;}
+      inv.setSelectedSlot(choice);
+      Vec3 delta=Vec3.atCenterOf(goal).subtract(p.getEyePosition());
+      p.setYRot((float)Math.toDegrees(Math.atan2(-delta.x,delta.z)));
+      p.setXRot((float)-Math.toDegrees(Math.atan2(delta.y,Math.hypot(delta.x,delta.z))));
+      minerState="Mining";
+      if(mc.hitResult instanceof BlockHitResult hit&&hit.getType()==net.minecraft.world.phys.HitResult.Type.BLOCK&&hit.getBlockPos().equals(goal)){
+         digging=goal;press(mc.options.keyAttack);
+      }
+   }
+   private BlockPos lastFeet;
+   void tick(Minecraft mc){
+      if(!loaded)restore();
+      var p=mc.player;
+      if(fireRequested&&!privateGame(mc))fireRequested=false;
+      if(session!=mc.level){
+         logoutAt=0;
+         if(session!=null) clear();
+         session=mc.level; if(session!=null)loadMarks(mc);
+      }
+      if(p!=null&&mc.level!=null)atlas.tick(mc);
+      if(logoutAt!=0){
+         if(net.minecraft.util.Util.getMillis()>=logoutAt){
+            logoutAt=0;if(mc.level!=null)mc.level.disconnect(Component.literal("Mining complete"));
+         }
+         return;
+      }
+      if(mining)totem=true;
+      if(!totem||p!=totemPlayer||seenPops!=Classic.localPops||p==null||!p.isAlive()){
+         totemGate.reset();totemPlayer=p;seenPops=Classic.localPops;
+      }
+      Classic.autoTotem=totem;
+      plans.tick(mc,scope);
+      if(mining){mineTick(mc);return;}
+      if(duel){if(p!=null&&mc.level!=null&&camera==null)assist(mc);fight(mc);return;}
+      Classic.update(mc,players);
+      if(mc.level==null||mc.player==null)return;
+      sample(mc);assist(mc);
+      if(camera!=null||!aura||p==null||mc.gameMode==null||mc.level==null||mc.gui.screen()!=null
+            ||mc.isPaused()||!p.isAlive()||p.isSpectator()||p.isUsingItem()
+            ||p.getAttackStrengthScale(0)<1||mc.options.keyAttack.isDown())return;
+      net.minecraft.world.entity.LivingEntity target=null;
+      double best=Double.MAX_VALUE;
+      for(var e:mc.level.getEntitiesOfClass(net.minecraft.world.entity.LivingEntity.class,p.getBoundingBox().inflate(4))){
+         if(!Classic.valid(mc,e)||e==p||!e.isAlive()||e.isSpectator()||!e.isAttackable()||p.isAlliedTo(e))continue;
+         if(!(e instanceof net.minecraft.world.entity.monster.Enemy)
+            && !(players && e instanceof net.minecraft.world.entity.player.Player other && !other.isCreative()))continue;
+         double d=p.distanceToSqr(e);
+         if(d<best&&p.isWithinEntityInteractionRange(e,0.0)&&p.hasLineOfSight(e)){
+            best=d;target=e;
+         }
+      }
+      if(target!=null&&Classic.ready(p)){
+         mc.gameMode.attack(p,target);
+         p.swing(net.minecraft.world.InteractionHand.MAIN_HAND);
+      }
+   }
+   private void reset(){
+      oreCache.clear();cells.clear();found.clear();shown.clear();current=limit=0;next=rescan=0;
+      lookup.clear();
+      for(Ore o:selected)for(Block b:o.blocks)lookup.put(b,o);
+   }
+   void clear(){
+      logoutAt=0;
+      if(mining)endMine(Minecraft.getInstance(),"World changed",false);
+      if(duel)notifyUser("PvP Bot stopped / world changed");
+      stopDuel();
+      plans.leave(); try{net.lax1dude.eaglercraft.v1_8.EagRuntime.setStorage("voice.end",new byte[]{1});}catch(Exception ignored){}
+      totemGate.reset();totemPlayer=null;Classic.autoTotem=false;
+      if(session!=null||world!=null){
+         Classic.clear();camera=null;zoom=1;atlas.flush();boxes.clear();flight=bridge=sorting=crystal=false;session=world=null;masked=Collections.emptySet();aura=players=false;reset();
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
+      private String filter="";
+      private boolean searching,stars,dragging;
+      private int offX,offY;
+      private Entry detail;
+      private int rows(){return Math.min(10,6+extraRows);}
+      private int bottom(){return 166+(rows()-6)*21;}
+      private void boost(){
+         var o=minecraft.options;
+         entry("Combat HUD",combatHud,"Target, cooldown, hits and CPS",()->combatHud=!combatHud);
+         entry("Armor",armor,"Armor durability in percent",()->armor=!armor);
+         entry("Inventory",preview,"Inventory and held armor comparison",()->preview=!preview);
+         entry("Hit sound",hitSound,"Play a sound when the target loses health",()->hitSound=!hitSound);
+         entry(hitTone==0?"Click":"Chime",hitTone>0,"Change hit sound",()->hitTone=1-hitTone);
+         entry("Reset stats",false,"Clear session damage and hits",()->{hits=0;damage=0;});
+         entry("Chromebook",eco,"4 chunks, low particles and 30 FPS cap",()->{
+            if(!eco){
+               previousCap=o.framerateLimit().get();oldDistance=o.renderDistance().get();oldScale=o.entityDistanceScaling().get();oldCloud=o.cloudStatus().get();oldParticles=o.particles().get();
+               adaptive=false;o.renderDistance().set(Math.min(oldDistance,4));o.entityDistanceScaling().set(.5);o.framerateLimit().set(30);
+               o.particles().set(net.minecraft.server.level.ParticleStatus.MINIMAL);o.cloudStatus().set(net.minecraft.client.CloudStatus.OFF);perf=true;
+            }else{o.renderDistance().set(oldDistance);o.entityDistanceScaling().set(oldScale);o.framerateLimit().set(previousCap);o.cloudStatus().set(oldCloud);o.particles().set(oldParticles);}
+            eco=!eco;
+         });
+         entry("Adaptive",adaptive,"Adjust render distance every 8 seconds",()->{if(!adaptive)savedRange=o.renderDistance().get();else o.renderDistance().set(savedRange);adaptive=!adaptive;});
+         entry("Memory",perf,"FPS, chunks and used heap",()->perf=!perf);
+         entry("Background",quiet,"Limit inactive windows to 20 FPS",()->quiet=!quiet);
+         entry("Particles",o.particles().get()!=net.minecraft.server.level.ParticleStatus.ALL,"Switch between minimum and all",()->o.particles().set(o.particles().get()==net.minecraft.server.level.ParticleStatus.ALL?net.minecraft.server.level.ParticleStatus.MINIMAL:net.minecraft.server.level.ParticleStatus.ALL));
+         entry("Benchmark",benchmark>0,"Measure FPS for 20 active seconds",()->{benchmark=20;samples=sum=0;low=99999;perf=true;minecraft.gui.setScreen(null);});
+         entry("Entities "+(int)(100*o.entityDistanceScaling().get())+"%",false,"Cycle entity render distance",()->{double n=o.entityDistanceScaling().get();o.entityDistanceScaling().set(n>=1?.5:n+.25);});
+         entry("Theme",true,"Cycle Eclipse / AMOLED / Neon / Arctic / Crimson",()->theme=(theme+1)%5);
+      }
+      private void resize(int delta){extraRows=Math.max(0,Math.min(Math.min(4,(height-204)/21),extraRows+delta));scroll=0;rebuildWidgets();}
+      public boolean mouseClicked(net.minecraft.client.input.MouseButtonEvent e,boolean dbl){
+         int x=(int)e.x()-left,y=(int)e.y()-top;
+         if(y>=0&&y<=31&&x>=0&&x<310){
+            if(x<99){dragging=true;return true;}
+            if(x<185){if(page<2)change(2);searching=!searching;filter="";scroll=0;stars=false;}
+            else if(x<211){if(page<2)change(2);stars=!stars;searching=false;filter="";scroll=0;}
+            else if(x<235)resize(-1);
+            else if(x<259)resize(1);
+            else if(x<284)theme=(theme+1)%5;
+            else {onClose();return true;}
+            save();rebuildWidgets();return true;
+         }
+         if(e.button()==1&&page>=2&&x>=110&&x<299&&y>=39&&y<bottom()){
+            int idx=scroll*2+(y-39)/21*2+(x-110)/95;
+            if(idx<entries.size()&&page!=5){detail=entries.get(idx);rebuildWidgets();return true;}
+         }
+         return super.mouseClicked(e,dbl);
+      }
+      public boolean mouseDragged(net.minecraft.client.input.MouseButtonEvent e,double dx,double dy){
+         if(!dragging)return super.mouseDragged(e,dx,dy);
+         offX+=(int)Math.round(dx);offY+=(int)Math.round(dy);rebuildWidgets();return true;
+      }
+      public boolean mouseReleased(net.minecraft.client.input.MouseButtonEvent e){dragging=false;return super.mouseReleased(e);}
+      private boolean editing;private String backup;
+      public boolean charTyped(net.minecraft.client.input.CharacterEvent e){
+         if(editing){if(e.isAllowedChatCharacter()&&command.length()<48&&e.codepoint()!=47)command+=e.codepointAsString();rebuildWidgets();return true;}
+         if(searching&&e.isAllowedChatCharacter()&&filter.length()<24){filter+=e.codepointAsString();scroll=0;rebuildWidgets();return true;}
+         return super.charTyped(e);
+      }
+      private void context(){
+         var d=detail;
+         row(12,49,285,d.title,false,0,()->detail=null);
+         row(12,80,138,"Toggle / open",d.on,accent(),()->{detail=null;d.action.run();});
+         row(154,80,143,favorites.contains(d.title)?"Unstar":"Favorite",favorites.contains(d.title),accent(),()->{
+            if(!favorites.remove(d.title))favorites.add(d.title);detail=null;
+         });
+         row(12,108,138,"Key bindings",false,0,()->{detail=null;change(5);});
+         row(154,108,143,"Back",false,0,()->detail=null);
+      }
+      private int page,left,top,scroll,maxScroll,binding=-1;
+      private Classic pending;
+      private String help="";
+      private record Entry(String title,boolean on,String tip,Runnable action){}
+      private final List<Entry> entries=new ArrayList<>();
+      private void entry(String name,boolean enabled,String tip,Runnable action){
+         entries.add(new Entry(name,enabled,tip,action));
+      }
+      private void mod(int i,boolean enabled){entry(names[i],enabled,names[i],()->activate(minecraft,i));}
+      private int category(Classic c){
+         return switch(c){
+            case AutoBow,ProjectileAimbot,AutoShoot,AutoRod,EasyPearl,AutoPearl,AutoBuff,BlockTrap,AutoTrap,BlockIn,Surround,SmartOffhand,FastBow,KillEffect,Triggerbot,HitSelect,HitFlick,WebAura,FakePlayer,Blocker,BlockBlocker,Reach -> 2;
+            case AutoSneak,AutoClutch,Clip,NoClip,Phase,ClickTp,Teleport -> 6;
+            case AutoExp,AutoMine,HighwayBuilder,HoleFiller,AutoBuild,AntiAFK,AutoRespawn,AutoLeave,AutoDisable,GUICloser,InventoryMove -> 3;
+            case FreeLook,QuickPerspectiveSwap -> 4;
+            default -> switch(c.ordinal()/15){case 0->2;case 1,2->6;case 3,4,9->3;default->4;};
+         };
+      }
+      private void change(int tab){if(editing){editing=false;command=backup;}filter="";searching=stars=false;detail=null;page=tab;scroll=0;pending=null;binding=-1;}
+      private void move(int rows){
+         scroll=Math.max(0,Math.min(maxScroll,scroll+rows));pending=null;binding=-1;rebuildWidgets();
+      }
+      public boolean mouseScrolled(double x,double y,double dx,double dy){
+         if(page<2||dy==0)return false;
+         move(dy<0?1:-1);return true;
+      }
+      private void listControls(){
+         entries.clear();
+         int origin=page;
+         boolean all=stars||searching||!filter.isEmpty();
+         for(int section=2;section<=8;section++){
+         if(all?section==5:section!=origin)continue;
+         page=section;
+         switch(page){
+            case 8 -> {
+               entry(mining?"Stop miner":"Start miner",mining,"Face tunnel direction. F6 stops. Keep client open.",()->startMine(minecraft));
+               entry(durations[duration]+" min",false,"Set duration before starting",()->{if(!mining)duration=(duration+1)%durations.length;});
+               entry(finish==0?"Stop":finish==1?"Log out":"Cmd + exit",false,"At timeout only. Command sends once then disconnects.",()->{if(!mining)finish=(finish+1)%3;});
+               entry((editing?"Edit ":"")+"/"+command,editing,"Type command without slash. Enter saves, Esc cancels.",()->{if(!mining){backup=command;editing=true;searching=false;}});
+               entry("Auto Totem",true,"Required. Keep offhand clear or equip totem.",()->{});
+               entry("Blocks "+mined,false,minerState,()->{});
+               for(Ore ore:Ore.values())entry(ore.label,mineOres.contains(ore),"Prioritize exposed ore in reach",()->{if(!mining&&!mineOres.remove(ore))mineOres.add(ore);});
+            }
+            case 7 -> boost();
+            case 2 -> {
+               entry("PvP Bot",duel,"F6 stops the bot. Follow server rules.",()->toggleDuel(minecraft));
+               entry("Mode: "+duelMode,false,"Classic / Crystal / Mace / TNT Minecart",()->{plan=null;duelMode=DuelMode.values()[(duelMode.ordinal()+1)%DuelMode.values().length];});
+               entry("Style: "+style,false,"Cycle combat spacing and healing",()->style=Style.values()[(style.ordinal()+1)%Style.values().length]);
+               mod(13,aura);entry("Include players",players,"Allow player targets",()->players=!players);
+               mod(14,equip);mod(15,crystal);mod(8,totem);
+            }
+            case 3 -> {
+               mod(7,tool);mod(22,sorting);mod(4,false);mod(5,false);mod(23,atlas.banners);mod(24,atlas.deaths);
+               entry("Audio packs",false,"Open resource packs",()->minecraft.gui.setScreen(
+                  new net.minecraft.client.gui.screens.packs.PackSelectionScreen(minecraft.getResourcePackRepository(),
+                  packs->{minecraft.options.updateResourcePacks(packs);minecraft.gui.setScreen(this);},
+                  minecraft.getResourcePackDirectory(),Component.literal("CarbonClient / Resource packs"))));
+               entry("Reset modules",false,"Disable additional modules",()->{for(Classic m:Classic.all)m.on=false;Classic.clear();});
+            }
+            case 4 -> {
+               mod(2,bright);mod(3,camera!=null);mod(1,zoom>1);
+               entry("Lens "+scale+"x",false,"Cycle zoom strength",()->{scale=scale==6?2:scale+1;if(zoom>1)zoom=scale;});
+               mod(6,armor);mod(12,coordinates);mod(21,noFog);mod(19,fps);mod(20,chests);
+               entry(right?"FPS right":"FPS left",right,"Switch FPS position",()->right=!right);
+               entry(tint?"FPS mint":"FPS white",tint,"Switch FPS color",()->tint=!tint);
+            }
+            case 5 -> {
+               for(int i=0;i<keys.length;i++){
+                  int k=i;
+                  entry(names[k]+" "+(binding==k?"?":keys[k]==0?"-":Character.toString((char)keys[k])),keys[k]!=0,"Click to bind",()->{pending=null;binding=k;});
+               }
+            }
+            case 6 -> {
+               mod(10,autoSprint);mod(11,minecraft.options.toggleCrouch().get());mod(9,flight);mod(16,water);mod(17,safe);mod(18,bridge);
+               entry(diagonal?"Diagonal":"Straight",diagonal,"Switch bridging mode",()->diagonal=!diagonal);
+            }
+         }
+         for(var c:Classic.all){
+            if(page==5)entry(c.name()+" "+(pending==c?"?":c.key==0?"-":Character.toString((char)c.key)),c.key!=0,c.hint,()->{binding=-1;pending=c;});
+            else if(category(c)==page)entry(c.name(),c.on,c.hint,()->{
+               if(c==Classic.Kick&&pending!=c){pending=c;return;}
+               pending=null;c.toggle(minecraft);
+            });
+         }
+         }
+         page=origin;
+         if(all)entries.removeIf(e->stars?!favorites.contains(e.title):!e.title.toLowerCase(Locale.ROOT).contains(filter.toLowerCase(Locale.ROOT)));
+         maxScroll=Math.max(0,(entries.size()+1)/2-rows());
+         scroll=Math.min(scroll,maxScroll);
+         for(int i=0;i<rows()*2&&scroll*2+i<entries.size();i++){
+            Entry e=entries.get(scroll*2+i);
+            row(110+95*(i%2),39+21*(i/2),93,e.title,e.on,MINT,e.action);
+         }
+         row(110,bottom(),50,"Up",false,0,()->move(-rows()));
+         row(243,bottom(),55,"Down",false,0,()->move(rows()));
+      }
+      private int MINT;
+      Panel(){super(Component.literal("CarbonClient"));}
+      private void row(int x,int y,int w,String name,boolean enabled,int color,Runnable action){
+         var face=this.font;
+         addRenderableWidget(new Button(left+x,top+y,w,x==10?16:20,Component.literal(name),
+            b->{action.run();save();if(minecraft.gui.screen()==this)rebuildWidgets();},supplier->supplier.get()){
+            public void playDownSound(net.minecraft.client.sounds.SoundManager sm){
+               if(Classic.ClickGUISounds.on)sm.play(net.minecraft.client.resources.sounds.SimpleSoundInstance.forUI(net.minecraft.sounds.SoundEvents.UI_BUTTON_CLICK,1.45f));
+               else super.playDownSound(sm);
+            }
+            protected void extractContents(GuiGraphicsExtractor g,int mx,int my,float dt){
+               int x=getX(),y=getY(),end=x+getWidth();
+               g.fill(x,y,end,y+getHeight(),isHoveredOrFocused()?0xff283948:enabled?(MINT&0xffffff)|0x44000000:0xaa141e29);
+               g.fill(x,y,x+2,y+getHeight(),enabled?(color==0?MINT:color):0xff242f3a);
+               boolean compact=detail==null&&page>=2&&getX()>=left+110&&getY()<top+bottom();
+               int available=getWidth()-(compact?9:color==0?21:30);
+               String label=getMessage().getString();
+               if(compact&&isHoveredOrFocused()){
+                  int index=scroll*2+(y-top-39)/21*2+(x-left-110)/95;
+                  if(index<entries.size())help=entries.get(index).tip;
+               }
+               if(face.width(label)>available){
+                  float scale=available/(float)face.width(label);
+                  g.pose().pushMatrix();g.pose().translate(x+4f,y+10f-4f*scale);g.pose().scale(scale,scale);
+                  g.text(face,label,0,0,enabled?(color==0?MINT:color):0xFFE1E6EF,false);g.pose().popMatrix();
+               }else g.text(face,label,x+5,y+6,enabled?(color==0?MINT:color):0xFFE1E6EF,false);
+               if(compact){if(favorites.contains(label))g.fill(end-5,y+2,end-2,y+5,0xffffd370);return;}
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
+         MINT=accent();
+         extraRows=Math.min(extraRows,Math.max(0,(height-204)/21));
+         left=Math.max(0,Math.min(width-310,width/2-155+offX));
+         top=Math.max(0,Math.min(height-bottom()-36,(height-bottom()-36)/2+offY));
+         if(detail!=null){context();return;}
+         String[] tabs={"X-ray","Terrain","Combat","Utility","Visual","Keys","Movement","HUD + Boost","Bots"};
+         for(int i=0;i<tabs.length;i++){int id=i;row(10,30+i*16,90,tabs[i],page==i,0,()->change(id));}
+         row(10,174,90,"Schematics",false,0,()->plans.open(minecraft));
+         if(page>=2){listControls();return;}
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
+         }
+      }
+      public boolean keyPressed(net.minecraft.client.input.KeyEvent event){
+         if(editing){
+            if(event.key()==256){command=backup;editing=false;}
+            else if(event.key()==257)editing=false;
+            else if(event.key()==259&&!command.isEmpty())command=command.substring(0,command.length()-1);
+            rebuildWidgets();return true;
+         }
+         if(detail!=null&&event.key()==256){detail=null;rebuildWidgets();return true;}
+         if(searching){
+            if(event.key()==256){filter="";searching=false;}
+            else if(event.key()==259&&!filter.isEmpty())filter=filter.substring(0,filter.length()-1);
+            else if(event.key()==257)searching=false;
+            scroll=0;rebuildWidgets();return true;
+         }
+         if(page!=5||pending==null&&binding<0)return super.keyPressed(event);
+         int k=event.key();
+         if(k==256){pending=null;binding=-1;rebuildWidgets();return true;}
+         if(k==259||k==261)k=0;
+         else if(k<65||k>90){notifyUser("Choose A-Z or Backspace to clear");return true;}
+         for(int i=0;i<keys.length;i++)if(keys[i]==k)keys[i]=0;
+         for(Classic c:Classic.all)if(c.key==k)c.key=0;
+         if(pending!=null){pending.key=k;pending=null;}else keys[binding]=k;
+         binding=-1;save();rebuildWidgets();return true;
+      }
+      public void extractRenderState(GuiGraphicsExtractor g,int x,int y,float dt){
+         int l=left,t=top;
+         g.fill(0,0,width,height,0x76000810);
+         int edge=t+bottom()+36;
+         g.fill(l-2,t-2,l+312,edge+2,0x9900060c);
+         g.fill(l,t,l+310,edge,theme==1?0xff000000:0xf509101a);
+         g.fill(l,t,l+310,t+2,MINT);g.fill(l+104,t+33,l+105,edge-12,0xff233043);
+         g.text(font,"C / ECLIPSE",l+11,t+12,MINT,false);
+         g.fill(l+107,t+7,l+183,t+25,0xff182431);
+         g.text(font,font.plainSubstrByWidth(searching?filter+"_":filter.isEmpty()?"Search":filter,69),l+111,t+12,-1,false);
+         g.text(font,"*",l+193,t+12,stars?0xffffcc50:MINT,false);
+         g.text(font,"-",l+220,t+12,-1,false);g.text(font,"+",l+243,t+12,-1,false);
+         g.fill(l+267,t+11,l+276,t+20,MINT);g.text(font,"x",l+293,t+12,-1,false);
+         if(detail!=null){super.extractRenderState(g,x,y,dt);g.centeredText(font,font.plainSubstrByWidth(detail.tip,290),l+155,t+145,MINT);return;}
+         if(page>=2)g.centeredText(font,entries.isEmpty()?"No results":(scroll*2+1)+"-"+Math.min(scroll*2+2*rows(),entries.size())+" / "+entries.size(),l+201,t+bottom()+6,MINT);
+         if(page==1){
+            g.text(font,"Hidden lava still burns.",l+111,t+177,0xFFFFB066,false);
+         }
+         help="Right click for options  /  Scroll to browse";
+         super.extractRenderState(g,x,y,dt);
+         if(page>=2)g.centeredText(font,pending!=null||binding>=0?(page==5?"A-Z to bind, Backspace to clear":"Click Kick again to disconnect"):font.plainSubstrByWidth(help,298),l+155,t+bottom()+24,0xffbfd6e4);
+         if(noteTicks>0)g.centeredText(font,note,width/2,t+bottom()+20,MINT);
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
+   private static final int XR_DELAY=90;
+   private record CachedSection(Object source,long expires,int[] indices) {}
+   private final Map<BlockPos,CachedSection> oreCache=new java.util.HashMap<>();
+   private final int[] scratch=new int[4096];
+
+   private boolean valid(Hit hit){
+      return world.hasChunkAt(hit.pos)&&lookup.get(world.getBlockState(hit.pos).getBlock())==hit.ore;
+   }
+   private void offerHit(List<Hit> list,BlockPos pos,Ore ore,double distance){
+      int i=0;
+      while(i<list.size()&&list.get(i).distance<=distance)i++;
+      if(i>=MAX)return;
+      for(Hit old:list)if(old.pos.equals(pos))return;
+      list.add(i,new Hit(pos,ore,distance));
+      if(list.size()>MAX)list.remove(MAX);
+   }
+   private void scan(Vec3 eye,long now){
+      if(lookup.isEmpty())return;
+      for(int i=shown.size()-1;i>=0;i--)if(!valid(shown.get(i))){
+         shown.remove(i);
+         rescan=0;
+      }
+      limit=Math.min(limit,shown.size());
+      if(now<rescan)return;
+      if(cells.isEmpty()||anchor.distanceToSqr(eye)>256){
+         begin(eye);
+         oreCache.values().removeIf(entry->entry.expires<=now);
+         for(Hit hit:shown){
+            BlockPos p=hit.pos;
+            if(Math.abs((p.getX()>>4)-(((int)Math.floor(eye.x))>>4))<=3
+               &&Math.abs((p.getZ()>>4)-(((int)Math.floor(eye.z))>>4))<=3)
+               offerHit(found,p,hit.ore,anchor.distanceToSqr(Vec3.atCenterOf(p)));
+         }
+      }
+      for(int i=found.size()-1;i>=0;i--)if(!valid(found.get(i)))found.remove(i);
+      long deadline=net.minecraft.util.Util.getNanos()+1500000L;
+      int budget=8,visited=0;
+      while(current<cells.size()&&budget>0&&visited<160){
+         if(visited++>0&&net.minecraft.util.Util.getNanos()>=deadline)break;
+         Cell c=cells.get(current++);
+         if(found.size()==MAX&&c.minDistance>found.get(MAX-1).distance){current=cells.size();break;}
+         var chunk=world.getChunkSource().getChunk(c.x,c.z,net.minecraft.world.level.chunk.status.ChunkStatus.FULL,false);
+         if(chunk==null)continue;
+         var section=chunk.getSection(c.y-world.getMinSectionY());
+         if(section.hasOnlyAir()||!section.maybeHas(s->lookup.containsKey(s.getBlock())))continue;
+         BlockPos key=new BlockPos(c.x,c.y,c.z);
+         CachedSection cached=oreCache.get(key);
+         if(cached==null||cached.source!=section||cached.expires<=now){
+            budget--;
+            int count=0;
+            for(int j=0;j<4096;j++)
+               if(lookup.containsKey(section.getBlockState(j&15,j>>8,(j>>4)&15).getBlock()))scratch[count++]=j;
+            cached=new CachedSection(section,now+900,java.util.Arrays.copyOf(scratch,count));
+            oreCache.put(key,cached);
+         }
+         for(int j:cached.indices){
+            int x=j&15,z=(j>>4)&15,y=j>>8;
+            Ore o=lookup.get(section.getBlockState(x,y,z).getBlock());
+            if(o==null)continue;
+            x+=16*c.x;y+=16*c.y;z+=16*c.z;
+            double d=anchor.distanceToSqr(x+.5,y+.5,z+.5);
+            if(found.size()<MAX||d<found.get(MAX-1).distance)
+               offerHit(found,new BlockPos(x,y,z),o,d);
+         }
+      }
+      shown.clear();shown.addAll(found);
+      limit=Math.min(limit,shown.size());
+      if(current>=cells.size()){
+         cells.clear();rescan=now+XR_DELAY;
+      }
+   }
+   void draw(Minecraft mc,GuiGraphicsExtractor g){
+      if(mc.player==null)return;
+      hud(mc,g);
+      plans.draw(mc,g);
+      if(coordinates){
+         BlockPos pos=mc.player.blockPosition();
+         g.text(mc.font,"XYZ  "+pos.getX()+"  "+pos.getY()+"  "+pos.getZ(),6,19,0xFFE3EBF4);
+      }
+      if(mining)g.text(mc.font,"Miner / "+minerState+" / "+Math.max(0,(deadline-net.minecraft.util.Util.getMillis())/1000)+"s / "+mined+" blocks / F6 stop",6,45,0xFF69F3D4);
+      if(duel)g.text(mc.font,"PvP Bot / "+duelMode+" / "+phase+" / "+attacks+" attacks / F6 stop",6,45,0xFF69F3D4);
+      if(!mining&&!duel&&aura)g.text(mc.font,"Kill Aura",6,32,0xFFFFB066);
+      if(world==null)return;
+      if(world!=mc.level){clear();return;}
+      long now=net.minecraft.util.Util.getMillis();
+      scan(mc.player.getEyePosition(),now);
+      if(limit<shown.size()&&now>=next){limit++;next=now+XR_DELAY;}
+      var camera=mc.gameRenderer.mainCamera();
+      Vec3 eye=camera.position(),forward=new Vec3(camera.forwardVector());
+      int w=g.guiWidth(),h=g.guiHeight();
+      int[] ys=new int[MAX];
+      for(int i=0;i<limit;i++){
+         Hit hit=shown.get(i);
+         Vec3 p=Vec3.atCenterOf(hit.pos),delta=p.subtract(eye);
+         double depth=delta.dot(forward);
+         Vec3 ndc=depth>0.05?mc.gameRenderer.projectPointToScreen(p):null;
+         int sx,sy;
+         if(ndc!=null&&Math.abs(ndc.x)<=1&&Math.abs(ndc.y)<=1){
+            sx=(int)((1+ndc.x)*w/2);sy=(int)((1-ndc.y)*h/2);
+         }else{
+            double dx=-delta.dot(new Vec3(camera.leftVector()));
+            double dy=-delta.dot(new Vec3(camera.upVector()));
+            if(depth<=0)dy+=Math.max(.01,-depth);
+            if(Math.abs(dx)+Math.abs(dy)<.001)dy=1;
+            double scale=1/Math.max(Math.abs(dx)/Math.max(1,w/2-10),Math.abs(dy)/Math.max(1,h/2-30));
+            sx=w/2+(int)(dx*scale);sy=h/2+(int)(dy*scale);
+            for(int step=5;step<=9;step++){
+               double norm=Math.max(Math.abs(dx),Math.abs(dy));
+               int ax=sx+(int)(step*dx/norm),ay=sy+(int)(step*dy/norm);
+               g.fill(ax-1,ay-1,ax+2,ay+2,hit.ore.color);
+            }
+         }
+         int color=hit.ore.color;
+         g.fill(sx-4,sy-4,sx+5,sy+5,0xCC16131D);
+         g.fill(sx-2,sy-2,sx+3,sy+3,color);
+         String text=hit.ore.label+" "+(int)eye.distanceTo(p)+"m";
+         int tx=Math.max(2,Math.min(w-mc.font.width(text)-3,sx+7)),ty=Math.max(18,sy-4);
+         for(int j=0;j<i;j++)if(ys[j]>0&&Math.abs(ty-ys[j])<11){ty=ys[j]+(sy>h/2?-11:11);j=-1;}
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
 
diff --git a/game/src/main/java/net/minecraft/client/gui/Hud.java b/game/src/main/java/net/minecraft/client/gui/Hud.java
index f27ffa00..6a1f2073 100644
--- a/game/src/main/java/net/minecraft/client/gui/Hud.java
+++ b/game/src/main/java/net/minecraft/client/gui/Hud.java
@@ -419,7 +419,7 @@ public class Hud {
       Objective displayObjective = teamObjective != null ? teamObjective : scoreboard.getDisplayObjective(DisplaySlot.SIDEBAR);
       if (displayObjective != null) {
          graphics.nextStratum();
-         this.displayScoreboardSidebar(graphics, displayObjective);
+         if(!Classic.Scoreboard.on)this.displayScoreboardSidebar(graphics, displayObjective);
       }
    }
 
@@ -569,11 +569,14 @@ public class Hud {
          int screenCenter = graphics.guiWidth() / 2;
          int hotbarWidth = 182;
          int halfHotbar = 91;
-         graphics.blitSprite(RenderPipelines.GUI_TEXTURED, HOTBAR_SPRITE, screenCenter - 91, graphics.guiHeight() - 22, 182, 22);
+         if(Classic.GlassHotbar.on){
+            graphics.fill(screenCenter-91,graphics.guiHeight()-22,screenCenter+91,graphics.guiHeight(),0x88132635);
+            graphics.outline(screenCenter-91,graphics.guiHeight()-22,182,22,0x8863f5c4);
+         }else graphics.blitSprite(RenderPipelines.GUI_TEXTURED, HOTBAR_SPRITE, screenCenter - 91, graphics.guiHeight() - 22, 182, 22);
          graphics.blitSprite(
             RenderPipelines.GUI_TEXTURED,
             HOTBAR_SELECTION_SPRITE,
-            screenCenter - 91 - 1 + player.getInventory().getSelectedSlot() * 20,
+            screenCenter - 91 - 1 + Classic.visibleSlot(player.getInventory().getSelectedSlot()) * 20,
             graphics.guiHeight() - 22 - 1,
             24,
             23
@@ -1243,10 +1246,12 @@ public class Hud {
    }
 
    public void setSubtitle(final Component subtitle) {
+      if(Classic.BetterTitle.on){if(subtitle!=null)getChat().addClientSystemMessage(subtitle);return;}
       this.subtitle = subtitle;
    }
 
    public void setTitle(final Component title) {
+      if(Classic.BetterTitle.on){if(title!=null)getChat().addClientSystemMessage(title);return;}
       this.title = title;
       this.titleTime = this.titleFadeInTime + this.titleStayTime + this.titleFadeOutTime;
    }
diff --git a/game/src/main/java/net/minecraft/client/gui/components/ChatComponent.java b/game/src/main/java/net/minecraft/client/gui/components/ChatComponent.java
index 4098f0a9..58abe205 100644
--- a/game/src/main/java/net/minecraft/client/gui/components/ChatComponent.java
+++ b/game/src/main/java/net/minecraft/client/gui/components/ChatComponent.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.gui.components;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.mojang.blaze3d.platform.cursor.CursorTypes;
@@ -183,6 +184,7 @@ public class ChatComponent {
                int entryBottom = chatBottom - lineIndex * entryHeight;
                int entryTop = entryBottom - entryHeight;
                int textTop = entryBottom - entryBottomToMessageY;
+               if(Classic.SmoothChat.on)textTop+=Math.max(0,6-(ChatComponent.this.minecraft.gui.hud.getGuiTicks()-line.addedTime()));
                boolean hoveredOverCurrentLine = graphics.handleMessage(textTop, alpha * textOpacity, line.content());
                this.hoveredOverCurrentMessage |= hoveredOverCurrentLine;
                boolean forceIconRendering;
@@ -262,7 +264,11 @@ public class ChatComponent {
    private void addMessage(
       final Component contents, final @Nullable MessageSignature signature, final GuiMessageSource source, final @Nullable GuiMessageTag tag
    ) {
-      GuiMessage message = new GuiMessage(this.minecraft.gui.hud.getGuiTicks(), contents, signature, source, tag);
+      Component local=contents;
+      if(Classic.AntiExploit.on&&contents.getString().length()>1024)local=Component.literal(contents.getString().substring(0,1024));
+      if(Classic.NameProtect.on)local=Component.literal(local.getString().replace(this.minecraft.getUser().getName(),"You"));
+      if(Classic.BetterChat.on)local=Component.literal("["+(this.minecraft.gui.hud.getGuiTicks()/20)+"s] ").append(local);
+      GuiMessage message = new GuiMessage(this.minecraft.gui.hud.getGuiTicks(), local, signature, source, tag);
       if (this.visibleMessageFilter.test(message)) {
          this.logChatMessage(message);
          this.addMessageToDisplayQueue(message);
diff --git a/game/src/main/java/net/minecraft/client/gui/components/EditBox.java b/game/src/main/java/net/minecraft/client/gui/components/EditBox.java
index 24ff798a..c05fbb8b 100644
--- a/game/src/main/java/net/minecraft/client/gui/components/EditBox.java
+++ b/game/src/main/java/net/minecraft/client/gui/components/EditBox.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.gui.components;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.platform.cursor.CursorTypes;
 import java.util.ArrayList;
@@ -411,6 +412,7 @@ public class EditBox extends AbstractWidget {
          int color = this.isEditable ? this.textColor : this.textColorUneditable;
          int relCursorPos = this.cursorPos - this.displayPos;
          String displayed = this.font.plainSubstrByWidth(this.value.substring(this.displayPos), this.getInnerWidth());
+         if(Classic.TextFieldProtect.on)displayed="*".repeat(displayed.length());
          boolean cursorOnScreen = relCursorPos >= 0 && relCursorPos <= displayed.length();
          boolean showCursor = this.isFocused() && TextCursorUtils.isCursorVisible(Util.getMillis() - this.focusedTime) && cursorOnScreen;
          int drawX = this.textX;
@@ -487,6 +489,7 @@ public class EditBox extends AbstractWidget {
    private void updateTextPosition() {
       if (this.font != null) {
          String displayed = this.font.plainSubstrByWidth(this.value.substring(this.displayPos), this.getInnerWidth());
+         if(Classic.TextFieldProtect.on)displayed="*".repeat(displayed.length());
          this.textX = this.getX() + (this.isCentered() ? (this.getWidth() - this.font.width(displayed)) / 2 : (this.bordered ? 4 : 0));
          this.textY = this.bordered ? this.getY() + (this.height - 8) / 2 : this.getY();
       }
diff --git a/game/src/main/java/net/minecraft/client/gui/components/PlayerTabOverlay.java b/game/src/main/java/net/minecraft/client/gui/components/PlayerTabOverlay.java
index 8eb992b2..1616d6ec 100644
--- a/game/src/main/java/net/minecraft/client/gui/components/PlayerTabOverlay.java
+++ b/game/src/main/java/net/minecraft/client/gui/components/PlayerTabOverlay.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.gui.components;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.authlib.GameProfile;
 import it.unimi.dsi.fastutil.objects.Object2ObjectOpenHashMap;
@@ -69,6 +70,7 @@ public class PlayerTabOverlay {
    }
 
    public Component getNameForDisplay(final PlayerInfo info) {
+      if(Classic.NameProtect.on&&info.getProfile().id().equals(this.minecraft.getUser().getProfileId()))return Component.literal("You");
       return info.getTabListDisplayName() != null
          ? this.decorateName(info, info.getTabListDisplayName().copy())
          : this.decorateName(info, PlayerTeam.formatNameForTeam(info.getTeam(), Component.literal(info.getProfile().name())));
@@ -217,7 +219,8 @@ public class PlayerTabOverlay {
                }
             }
 
-            this.extractPingIcon(graphics, slotWidth, xo - (showHead ? 9 : 0), yo, info);
+            if(Classic.BetterTab.on)graphics.text(this.minecraft.font,Integer.toString(info.getLatency()),xo+slotWidth-23,yo,0xff67f5c6);
+            else this.extractPingIcon(graphics, slotWidth, xo - (showHead ? 9 : 0), yo, info);
          }
       }
 
diff --git a/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java b/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
index 8fd77521..c83fed98 100644
--- a/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
+++ b/game/src/main/java/net/minecraft/client/gui/screens/TitleScreen.java
@@ -350,11 +350,19 @@ public class TitleScreen extends Screen {
       this.extractPanorama(graphics, a);
+      int center=this.width/2, titleY=this.height/4-17;
+      graphics.fill(0,0,this.width,this.height,0x99101a25);
+      graphics.fill(center-113,titleY-13,center+113,this.height/4+145,0x95060f19);
+      graphics.fill(center-113,titleY-13,center+113,titleY-12,0xff39dcec);
+      graphics.pose().pushMatrix();
+      graphics.pose().translate((float)center,(float)titleY);
+      graphics.pose().scale(2.0f,2.0f);
+      graphics.centeredText(this.font,"CarbonClient",0,0,0xfff0fcff);
+      graphics.pose().popMatrix();
+      graphics.centeredText(this.font,"E C L I P S E    /    V7",center,titleY+26,0xff45def4);
+      graphics.centeredText(this.font,"[ * ] Settings    [ M ] Atlas",center,titleY+43,0xffbacada);
+      graphics.fill(center-26,titleY+57,center+26,titleY+58,0xff44dbea);
       super.extractRenderState(graphics, mouseX, mouseY, a);
-      this.logoRenderer.extractRenderState(graphics, this.width, this.logoRenderer.keepLogoThroughFade() ? 1.0F : widgetFade);
-      if (this.splash != null && !this.minecraft.options.hideSplashTexts().get()) {
-         this.splash.extractRenderState(graphics, this.width, this.font, widgetFade);
-      }
 
-      String versionString = "Minecraft " + SharedConstants.getCurrentVersion().name();
+      String versionString = "CarbonClient " + SharedConstants.getCurrentVersion().name();
       if (this.minecraft.isDemo()) {
          versionString = versionString + " Demo";
       }
@@ -365,8 +373,7 @@ public class TitleScreen extends Screen {
 
       if (net.lax1dude.eaglercraft.v1_8.minecraft.EaglerHosted.isActive()) {
          // Eagler branding (kept minimal per Matej)
-         graphics.text(this.font, Component.translatableWithFallback("eagler.menu.brand", "Eaglercraft %s",
-                  net.lax1dude.eaglercraft.v1_8.EaglercraftVersion.projectForkVersion),
+         graphics.text(this.font, Component.literal("CarbonClient   /   26.2"),
             2, this.height - 20, ARGB.white(widgetFade));
          graphics.text(this.font, Component.translatableWithFallback("eagler.menu.rewrittenBy", "Rewritten by %s",
                   net.lax1dude.eaglercraft.v1_8.EaglercraftVersion.projectForkVendor),
diff --git a/game/src/main/java/net/minecraft/client/gui/screens/inventory/AbstractContainerScreen.java b/game/src/main/java/net/minecraft/client/gui/screens/inventory/AbstractContainerScreen.java
index a7cc518c..85cbaa83 100644
--- a/game/src/main/java/net/minecraft/client/gui/screens/inventory/AbstractContainerScreen.java
+++ b/game/src/main/java/net/minecraft/client/gui/screens/inventory/AbstractContainerScreen.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.gui.screens.inventory;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Sets;
 import java.util.ArrayList;
@@ -139,6 +140,9 @@ public abstract class AbstractContainerScreen<T extends AbstractContainerMenu> e
    @Override
    public boolean mouseScrolled(final double x, final double y, final double scrollX, final double scrollY) {
       if (this.hoveredSlot != null && this.hoveredSlot.hasItem()) {
+         if(Classic.ItemScroller.on&&scrollY>0&&this.menu.getCarried().isEmpty()){
+            this.slotClicked(this.hoveredSlot,this.hoveredSlot.index,0,ContainerInput.QUICK_MOVE);return true;
+         }
          for (ItemSlotMouseAction itemMouseAction : this.itemSlotMouseActions) {
             if (itemMouseAction.matches(this.hoveredSlot)
                && itemMouseAction.onMouseScrolled(scrollX, scrollY, this.hoveredSlot.index, this.hoveredSlot.getItem())) {
diff --git a/game/src/main/java/net/minecraft/client/multiplayer/ClientPacketListener.java b/game/src/main/java/net/minecraft/client/multiplayer/ClientPacketListener.java
index 655eeb82..993ad517 100644
--- a/game/src/main/java/net/minecraft/client/multiplayer/ClientPacketListener.java
+++ b/game/src/main/java/net/minecraft/client/multiplayer/ClientPacketListener.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.multiplayer;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.google.common.collect.Maps;
@@ -1288,6 +1289,7 @@ public class ClientPacketListener extends ClientCommonPacketListenerImpl impleme
                this.minecraft.getSoundManager().play(new GuardianAttackSoundInstance((Guardian)entity));
                break;
             case 35:
+               Classic.popped(entity);
                int tickLength = 40;
                this.minecraft.particleEngine.createTrackingEmitter(entity, ParticleTypes.TOTEM_OF_UNDYING, 30);
                this.level.playLocalSound(entity.getX(), entity.getY(), entity.getZ(), SoundEvents.TOTEM_USE, entity.getSoundSource(), 1.0F, 1.0F, false);
diff --git a/game/src/main/java/net/minecraft/client/multiplayer/MultiPlayerGameMode.java b/game/src/main/java/net/minecraft/client/multiplayer/MultiPlayerGameMode.java
index e0d8ac54..a44b743d 100644
--- a/game/src/main/java/net/minecraft/client/multiplayer/MultiPlayerGameMode.java
+++ b/game/src/main/java/net/minecraft/client/multiplayer/MultiPlayerGameMode.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.multiplayer;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.google.common.primitives.Shorts;
@@ -165,7 +166,7 @@ public class MultiPlayerGameMode {
             this.destroyBlock(pos);
             return new ServerboundPlayerActionPacket(ServerboundPlayerActionPacket.Action.START_DESTROY_BLOCK, pos, direction, sequence);
          });
-         this.destroyDelay = 5;
+         this.destroyDelay = Classic.FastBreak.on?0:5;
       } else if (!this.isDestroying || !this.sameDestroyTarget(pos)) {
          if (this.isDestroying) {
             if (SharedConstants.DEBUG_BLOCK_BREAK) {
@@ -230,7 +231,7 @@ public class MultiPlayerGameMode {
       }
 
       if (this.minecraft.player.getAbilities().instabuild && this.minecraft.level.getWorldBorder().isWithinBounds(pos)) {
-         this.destroyDelay = 5;
+         this.destroyDelay = Classic.FastBreak.on?0:5;
          BlockState state = this.minecraft.level.getBlockState(pos);
          this.minecraft.getTutorial().onDestroyBlock(this.minecraft.level, pos, state, 1.0F);
          if (SharedConstants.DEBUG_BLOCK_BREAK) {
@@ -280,7 +281,7 @@ public class MultiPlayerGameMode {
             });
             this.destroyProgress = 0.0F;
             this.destroyTicks = 0.0F;
-            this.destroyDelay = 5;
+            this.destroyDelay = Classic.FastBreak.on?0:5;
          }
 
          this.minecraft.level.destroyBlockProgress(this.minecraft.player.getId(), this.destroyBlockPos, this.getDestroyStage());
@@ -428,12 +429,15 @@ public class MultiPlayerGameMode {
    }
 
    public void attack(final Player player, final Entity entity) {
+      if(Classic.skipAttack(entity))return;
       this.ensureHasSentCarriedItem();
 		  net.lax1dude.eaglercraft.v1_8.minecraft.EaglerClientPerf.actionSent(
 				net.lax1dude.eaglercraft.v1_8.minecraft.EaglerClientPerf.ACTION_ATTACK);
 		  net.lax1dude.eaglercraft.v1_8.minecraft.EaglerClientPerf.attackSent(entity.getId());
       this.connection.send(new ServerboundAttackPacket(entity.getId()));
+      boolean sprint=player.isSprinting();
       player.attack(entity);
+      if(sprint&&Classic.KeepSprint.on)player.setSprinting(true);
       player.resetAttackStrengthTicker();
    }
 
diff --git a/game/src/main/java/net/minecraft/client/particle/ParticleEngine.java b/game/src/main/java/net/minecraft/client/particle/ParticleEngine.java
index 8225dad8..e25bbb3a 100644
--- a/game/src/main/java/net/minecraft/client/particle/ParticleEngine.java
+++ b/game/src/main/java/net/minecraft/client/particle/ParticleEngine.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.particle;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.google.common.collect.Maps;
@@ -49,6 +50,8 @@ public class ParticleEngine {
    public @Nullable Particle createParticle(
       final ParticleOptions options, final double x, final double y, final double z, final double xa, final double ya, final double za
    ) {
+      if(Classic.NoRender.on)return null;
+      if(Classic.PotionFX.on&&options.getType()==net.minecraft.core.particles.ParticleTypes.ENTITY_EFFECT)return null;
       Particle particle = this.makeParticle(options, x, y, z, xa, ya, za);
       if (particle != null) {
          this.add(particle);
diff --git a/game/src/main/java/net/minecraft/client/player/KeyboardInput.java b/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
index e27c6afb..dce11945 100644
--- a/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
+++ b/game/src/main/java/net/minecraft/client/player/KeyboardInput.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.player;
+import net.minecraft.client.gui.Classic;
 
 import net.minecraft.client.Options;
 import net.minecraft.world.entity.player.Input;
@@ -21,14 +22,15 @@ public class KeyboardInput extends ClientInput {
 
    @Override
    public void tick() {
+      if(net.minecraft.client.gui.DebrisOverlay.camera!=null){ this.keyPresses=Input.EMPTY; this.moveVector=Vec2.ZERO; return; }
       this.keyPresses = new Input(
-         this.options.keyUp.isDown(),
-         this.options.keyDown.isDown(),
-         this.options.keyLeft.isDown(),
-         this.options.keyRight.isDown(),
-         this.options.keyJump.isDown(),
-         this.options.keyShift.isDown(),
-         this.options.keySprint.isDown()
+         this.options.keyUp.carbonMovement(),
+         this.options.keyDown.carbonMovement(),
+         this.options.keyLeft.carbonMovement(),
+         this.options.keyRight.carbonMovement(),
+         this.options.keyJump.carbonMovement(),
+         this.options.keyShift.carbonMovement()||Classic.AutoSneak.on||Classic.sneak(),
+         this.options.keySprint.carbonMovement()
       );
       float forwardImpulse = calculateImpulse(this.keyPresses.forward(), this.keyPresses.backward());
       float leftImpulse = calculateImpulse(this.keyPresses.left(), this.keyPresses.right());
diff --git a/game/src/main/java/net/minecraft/client/player/LocalPlayer.java b/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
index e16c6c37..444f1857 100644
--- a/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
+++ b/game/src/main/java/net/minecraft/client/player/LocalPlayer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.player;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.mojang.logging.LogUtils;
@@ -573,7 +574,7 @@ public class LocalPlayer extends AbstractClientPlayer {
    }
 
    private boolean isSlowDueToUsingItem() {
-      return this.isUsingItem() && !this.useItem.getOrDefault(DataComponents.USE_EFFECTS, UseEffects.DEFAULT).canSprint();
+      return !Classic.NoSlow.on && this.isUsingItem() && !this.useItem.getOrDefault(DataComponents.USE_EFFECTS, UseEffects.DEFAULT).canSprint();
    }
 
    private float itemUseSpeedMultiplier() {
@@ -723,7 +724,7 @@ public class LocalPlayer extends AbstractClientPlayer {
 
       Vec2 newInput = input.scale(0.98F);
       if (this.isUsingItem() && !this.isPassenger()) {
-         newInput = newInput.scale(this.itemUseSpeedMultiplier());
+         if(!Classic.NoSlow.on)newInput = newInput.scale(this.itemUseSpeedMultiplier());
       }
 
       if (this.isMovingSlowly()) {
@@ -815,7 +816,7 @@ public class LocalPlayer extends AbstractClientPlayer {
          this.sprintTriggerTime = 0;
       }
 
-      if (this.canStartSprinting()) {
+      if (!Classic.AntiHunger.on && this.canStartSprinting()) {
          if (!hasForwardImpulse) {
             if (this.sprintTriggerTime > 0) {
                this.setSprinting(true);
@@ -824,7 +825,7 @@ public class LocalPlayer extends AbstractClientPlayer {
             }
          }
 
-         if (this.input.keyPresses.sprint()) {
+         if (this.input.keyPresses.sprint() || net.minecraft.client.gui.DebrisOverlay.autoSprint) {
             this.setSprinting(true);
          }
       }
@@ -1252,6 +1253,7 @@ public class LocalPlayer extends AbstractClientPlayer {
    }
 
    public HitResult raycastHitResult(final float a, final Entity cameraEntity) {
+      if(Classic.NoEntityInteract.on)return cameraEntity.pick(this.blockInteractionRange(),a,false);
       ItemStack itemStack = this.getActiveItem();
       AttackRange itemAttackRange = itemStack.get(DataComponents.ATTACK_RANGE);
       double blockInteractionRange = this.blockInteractionRange();
@@ -1286,7 +1288,7 @@ public class LocalPlayer extends AbstractClientPlayer {
       Vec3 to = from.add(direction.x * maxDistance, direction.y * maxDistance, direction.z * maxDistance);
       float overlap = 1.0F;
       AABB box = cameraEntity.getBoundingBox().expandTowards(direction.scale(maxDistance)).inflate(1.0, 1.0, 1.0);
-      EntityHitResult entityHitResult = ProjectileUtil.getEntityHitResult(cameraEntity, from, to, box, EntitySelector.CAN_BE_PICKED, maxDistanceSq);
+      EntityHitResult entityHitResult = ProjectileUtil.getEntityHitResult(cameraEntity, from, to, box, EntitySelector.CAN_BE_PICKED, maxDistanceSq, Classic.Hitbox.on?.24:0);
       return entityHitResult != null && entityHitResult.getLocation().distanceToSqr(from) < blockDistanceSq
          ? filterHitResult(entityHitResult, from, entityInteractionRange)
          : filterHitResult(blockHitResult, from, blockInteractionRange);
@@ -1302,4 +1304,31 @@ public class LocalPlayer extends AbstractClientPlayer {
          return hitResult;
       }
    }
+   @Override protected boolean isStayingOnGroundSurface(){
+      return super.isStayingOnGroundSurface()||net.minecraft.client.gui.DebrisOverlay.safe||net.minecraft.client.gui.DebrisOverlay.bridge;
+   }
+   @Override public boolean canStandOnFluid(net.minecraft.world.level.material.FluidState f){
+      return super.canStandOnFluid(f)||net.minecraft.client.gui.DebrisOverlay.water&&!isShiftKeyDown()&&f.is(net.minecraft.tags.FluidTags.WATER);
+   }
+   @Override public double blockInteractionRange(){return super.blockInteractionRange()+(Classic.Reach.on?2:0);}
+   @Override public float maxUpStep(){return Classic.Step.on?Math.max(1.1f,super.maxUpStep()):super.maxUpStep();}
+   @Override public void push(Entity other){if(!Classic.NoPush.on)super.push(other);}
+   @Override public void lerpMotion(Vec3 movement){super.lerpMotion(Classic.Velocity.on?movement.scale(.35):movement);}
+   @Override public float getDestroySpeed(net.minecraft.world.level.block.state.BlockState s){
+      float speed=super.getDestroySpeed(s);
+      if(Classic.NoSlowBreak.on){
+         if(!onGround())speed*=5;
+         if(isEyeInFluid(net.minecraft.tags.FluidTags.WATER))speed/=(float)Math.max(.01,getAttributeValue(Attributes.SUBMERGED_MINING_SPEED));
+      }
+      return speed;
+   }
+   @Override public void travel(Vec3 input){
+      if(!net.minecraft.client.gui.DebrisOverlay.flight&&Classic.travel(this,input))return;
+      if(!net.minecraft.client.gui.DebrisOverlay.flight||isPassenger()||isSpectator()){super.travel(input);return;}
+      var opt=this.minecraft.options;
+      double y=(opt.keyJump.isDown()?1:0)-(opt.keyShift.isDown()?1:0);
+      Vec3 dir=new Vec3(input.x,y,input.z).normalize().yRot((float)-Math.toRadians(getYRot()));
+      move(net.minecraft.world.entity.MoverType.SELF,dir.scale(opt.keySprint.isDown()?.65:.32));
+      setDeltaMovement(Vec3.ZERO);fallDistance=0;
+   }
 }
diff --git a/game/src/main/java/net/minecraft/client/player/RemotePlayer.java b/game/src/main/java/net/minecraft/client/player/RemotePlayer.java
index 4f39805b..4e97cdd4 100644
--- a/game/src/main/java/net/minecraft/client/player/RemotePlayer.java
+++ b/game/src/main/java/net/minecraft/client/player/RemotePlayer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.player;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.authlib.GameProfile;
 import net.minecraft.client.multiplayer.ClientLevel;
@@ -43,6 +44,7 @@ public class RemotePlayer extends AbstractClientPlayer {
    public void aiStep() {
       if (this.isInterpolating()) {
          this.getInterpolation().interpolate();
+         if(Classic.NoInterpolation.on)for(int i=0;i<8&&this.getInterpolation().hasActiveInterpolation();i++)this.getInterpolation().interpolate();
       }
 
       if (this.lerpHeadSteps > 0) {
diff --git a/game/src/main/java/net/minecraft/client/renderer/GameRenderer.java b/game/src/main/java/net/minecraft/client/renderer/GameRenderer.java
index bef0cb58..874fb3cb 100644
--- a/game/src/main/java/net/minecraft/client/renderer/GameRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/GameRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.ProjectionType;
 import com.mojang.blaze3d.buffers.GpuBufferSlice;
@@ -355,6 +356,7 @@ public class GameRenderer implements AutoCloseable, TrackedWaypoint.Projector {
    }
 
    private void bobHurt(final CameraRenderState cameraState, final PoseStack poseStack) {
+      if(Classic.NoHurtCam.on)return;
       if (cameraState.entityRenderState.isLiving) {
          float hurt = cameraState.entityRenderState.hurtTime;
          if (cameraState.entityRenderState.isDeadOrDying) {
@@ -379,7 +381,7 @@ public class GameRenderer implements AutoCloseable, TrackedWaypoint.Projector {
    private void bobView(final CameraRenderState cameraState, final PoseStack poseStack) {
       if (cameraState.entityRenderState.isPlayer) {
          float backwardsInterpolatedWalkDistance = cameraState.entityRenderState.backwardsInterpolatedWalkDistance;
-         float bob = cameraState.entityRenderState.bob;
+         float bob = cameraState.entityRenderState.bob*(Classic.DankBobbing.on?3:1);
          poseStack.translate(
             Mth.sin(backwardsInterpolatedWalkDistance * (float) Math.PI) * bob * 0.5F,
             -Math.abs(Mth.cos(backwardsInterpolatedWalkDistance * (float) Math.PI) * bob),
diff --git a/game/src/main/java/net/minecraft/client/renderer/ItemInHandRenderer.java b/game/src/main/java/net/minecraft/client/renderer/ItemInHandRenderer.java
index bb8f7fff..4f25d6e7 100644
--- a/game/src/main/java/net/minecraft/client/renderer/ItemInHandRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/ItemInHandRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.annotations.VisibleForTesting;
 import com.google.common.base.MoreObjects;
@@ -347,7 +348,7 @@ public class ItemInHandRenderer {
    public void submitHandsWithItems(
       final float frameInterp, final PoseStack poseStack, final SubmitNodeCollector submitNodeCollector, final LocalPlayer player, final int lightCoords
    ) {
-      float attackValue = player.getAttackAnim(frameInterp);
+      float attackValue = Classic.NoSwing.on?0:Math.min(1,player.getAttackAnim(frameInterp)*(Classic.OldAnimations.on?1.45f:1));
       InteractionHand attackHand = (InteractionHand)MoreObjects.firstNonNull(player.swingingArm, InteractionHand.MAIN_HAND);
       float xRot = player.getXRot(frameInterp);
       ItemInHandRenderer.HandRenderSelection handRenderSelection = evaluateWhichHandsToRender(player);
@@ -441,6 +442,9 @@ public class ItemInHandRenderer {
          boolean isMainHand = hand == InteractionHand.MAIN_HAND;
          HumanoidArm arm = isMainHand ? player.getMainArm() : player.getMainArm().getOpposite();
          poseStack.pushPose();
+         if(Classic.ViewModel.on)poseStack.translate(.12f,-.10f,0);
+         if(Classic.Animations.on)poseStack.scale(.76f,.76f,.76f);
+         if(Classic.HandDerp.on)poseStack.mulPose(Axis.ZP.rotationDegrees(player.tickCount*14f));
          if (itemStack.isEmpty()) {
             if (isMainHand && !player.isInvisible()) {
                this.renderPlayerArm(poseStack, submitNodeCollector, lightCoords, inverseArmHeight, attack, arm);
diff --git a/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java b/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
index 083098f6..33447dd0 100644
--- a/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
+++ b/game/src/main/java/net/minecraft/client/renderer/LightmapRenderStateExtractor.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer;
+import net.minecraft.client.gui.Classic;
 
 import net.minecraft.client.Camera;
 import net.minecraft.client.Minecraft;
@@ -51,7 +52,7 @@ public class LightmapRenderStateExtractor {
             profiler.push("lightmap");
             Camera camera = this.renderer.mainCamera();
             renderState.blockFactor = this.blockLightFlicker + 1.4F;
-            renderState.blockLightTint = ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.BLOCK_LIGHT_TINT, partialTicks));
+            renderState.blockLightTint = Classic.CustomAmbience.on?ARGB.vector3fFromRGB24(0xffb561):ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.BLOCK_LIGHT_TINT, partialTicks));
             renderState.skyFactor = camera.attributeProbe().getValue(EnvironmentAttributes.SKY_LIGHT_FACTOR, partialTicks);
             renderState.skyLightColor = ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.SKY_LIGHT_COLOR, partialTicks));
             EndFlashState endFlashState = level.endFlashState();
@@ -64,7 +65,7 @@ public class LightmapRenderStateExtractor {
                }
             }
 
-            renderState.ambientColor = ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.AMBIENT_LIGHT_COLOR, partialTicks));
+            renderState.ambientColor = Classic.CustomAmbience.on?ARGB.vector3fFromRGB24(0x465d91):ARGB.vector3fFromRGB24(camera.attributeProbe().getValue(EnvironmentAttributes.AMBIENT_LIGHT_COLOR, partialTicks));
             float brightnessOption = this.minecraft.options.gamma().get().floatValue();
             float darknessEffectScaleOption = this.minecraft.options.darknessEffectScale().get().floatValue();
             float darknessEffectBrightnessModifier = player.getEffectBlendFactor(MobEffects.DARKNESS, partialTicks) * darknessEffectScaleOption;
@@ -79,6 +80,7 @@ public class LightmapRenderStateExtractor {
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
diff --git a/game/src/main/java/net/minecraft/client/renderer/SkyRenderer.java b/game/src/main/java/net/minecraft/client/renderer/SkyRenderer.java
index e078fd66..671b86fe 100644
--- a/game/src/main/java/net/minecraft/client/renderer/SkyRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/SkyRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.PrimitiveTopology;
 import com.mojang.blaze3d.buffers.GpuBuffer;
@@ -283,6 +284,9 @@ public class SkyRenderer implements AutoCloseable {
             state.sunriseAndSunsetColor = camera.attributeProbe().getValue(EnvironmentAttributes.SUNRISE_SUNSET_COLOR, partialTicks);
             state.moonPhase = attributeProbe.getValue(EnvironmentAttributes.MOON_PHASE, partialTicks);
             state.skyColor = attributeProbe.getValue(EnvironmentAttributes.SKY_COLOR, partialTicks);
+            if(Classic.Atmosphere.on)state.skyColor=0xff9379da;
+            if(Classic.NoWeather.on)state.rainBrightness=1;
+            if(Classic.TimeChanger.on){state.sunAngle=0;state.moonAngle=(float)Math.PI;state.starBrightness=0;state.sunriseAndSunsetColor=0;}
             state.shouldRenderDarkDisc = this.shouldRenderDarkDisc(partialTicks, level);
          }
       }
diff --git a/game/src/main/java/net/minecraft/client/renderer/WeatherEffectRenderer.java b/game/src/main/java/net/minecraft/client/renderer/WeatherEffectRenderer.java
index 2b874e2a..eb2d5f56 100644
--- a/game/src/main/java/net/minecraft/client/renderer/WeatherEffectRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/WeatherEffectRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.IndexType;
 import com.mojang.blaze3d.PrimitiveTopology;
@@ -61,7 +62,7 @@ public class WeatherEffectRenderer implements AutoCloseable {
    }
 
    public void extractRenderState(final ClientLevel level, final float partialTicks, final Vec3 cameraPos, final WeatherRenderState renderState) {
-      renderState.intensity = level.getRainLevel(partialTicks);
+      renderState.intensity = Classic.NoWeather.on?0:level.getRainLevel(partialTicks);
       if (!(renderState.intensity <= 0.0F)) {
          renderState.radius = Minecraft.getInstance().options.weatherRadius().get();
          int cameraBlockX = Mth.floor(cameraPos.x);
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
diff --git a/game/src/main/java/net/minecraft/client/renderer/entity/EndCrystalRenderer.java b/game/src/main/java/net/minecraft/client/renderer/entity/EndCrystalRenderer.java
index 7ca5b750..929a6da4 100644
--- a/game/src/main/java/net/minecraft/client/renderer/entity/EndCrystalRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/entity/EndCrystalRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.entity;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.vertex.PoseStack;
 import net.minecraft.client.model.geom.ModelLayers;
@@ -28,7 +29,7 @@ public class EndCrystalRenderer extends EntityRenderer<EndCrystal, EndCrystalRen
       final EndCrystalRenderState state, final PoseStack poseStack, final SubmitNodeCollector submitNodeCollector, final CameraRenderState camera
    ) {
       poseStack.pushPose();
-      poseStack.scale(2.0F, 2.0F, 2.0F);
+      if(Classic.CrystalTweaks.on)poseStack.scale(1.35f,1.35f,1.35f);else poseStack.scale(2.0F, 2.0F, 2.0F);
       poseStack.translate(0.0F, -0.5F, 0.0F);
       submitNodeCollector.submitModel(
          this.model, state, poseStack, END_CRYSTAL_LOCATION, state.lightCoords, OverlayTexture.NO_OVERLAY, state.outlineColor, null
@@ -59,7 +60,7 @@ public class EndCrystalRenderer extends EntityRenderer<EndCrystal, EndCrystalRen
 
    public void extractRenderState(final EndCrystal entity, final EndCrystalRenderState state, final float partialTicks) {
       super.extractRenderState(entity, state, partialTicks);
-      state.ageInTicks = entity.time + partialTicks;
+      state.ageInTicks = Classic.CrystalTweaks.on?0:entity.time + partialTicks;
       state.showsBottom = entity.showsBottom();
       BlockPos beamTarget = entity.getBeamTarget();
       if (beamTarget != null) {
diff --git a/game/src/main/java/net/minecraft/client/renderer/entity/LivingEntityRenderer.java b/game/src/main/java/net/minecraft/client/renderer/entity/LivingEntityRenderer.java
index 2f98339f..05a7af37 100644
--- a/game/src/main/java/net/minecraft/client/renderer/entity/LivingEntityRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/entity/LivingEntityRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.entity;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.mojang.blaze3d.vertex.PoseStack;
@@ -279,7 +280,7 @@ public abstract class LivingEntityRenderer<T extends LivingEntity, S extends Liv
       state.isAutoSpinAttack = entity.isAutoSpinAttack();
       state.ticksSinceKineticHitFeedback = entity.getTicksSinceLastKineticHitFeedback(partialTicks);
       state.hasRedOverlay = entity.hurtTime > 0 || entity.deathTime > 0;
-      ItemStack headItem = entity.getItemBySlot(EquipmentSlot.HEAD);
+      ItemStack headItem = Classic.Hats.on&&entity==Minecraft.getInstance().player?entity.getMainHandItem():entity.getItemBySlot(EquipmentSlot.HEAD);
       if (headItem.getItem() instanceof BlockItem blockItem && blockItem.getBlock() instanceof AbstractSkullBlock skullBlock) {
          state.wornHeadType = skullBlock.getType();
          state.wornHeadProfile = headItem.get(DataComponents.PROFILE);
@@ -296,7 +297,7 @@ public abstract class LivingEntityRenderer<T extends LivingEntity, S extends Liv
 
       state.deathTime = entity.deathTime > 0 ? entity.deathTime + partialTicks : 0.0F;
       Minecraft minecraft = Minecraft.getInstance();
-      state.isInvisibleToPlayer = state.isInvisible && entity.isInvisibleTo(minecraft.player);
+      state.isInvisibleToPlayer = !Classic.TrueSight.on && state.isInvisible && entity.isInvisibleTo(minecraft.player);
    }
 
    protected void extractNameTags(final T entity, final S state, final float partialTicks) {
diff --git a/game/src/main/java/net/minecraft/client/renderer/entity/player/AvatarRenderer.java b/game/src/main/java/net/minecraft/client/renderer/entity/player/AvatarRenderer.java
index f3a8baa5..8cdd963d 100644
--- a/game/src/main/java/net/minecraft/client/renderer/entity/player/AvatarRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/entity/player/AvatarRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.entity.player;
+import net.minecraft.client.gui.Classic;
 
 import com.mojang.blaze3d.vertex.PoseStack;
 import com.mojang.math.Axis;
@@ -179,6 +180,8 @@ public class AvatarRenderer<AvatarlikeEntity extends Avatar & ClientAvatarEntity
       state.showLeftSleeve = entity.isModelPartShown(PlayerModelPart.LEFT_SLEEVE);
       state.showRightSleeve = entity.isModelPartShown(PlayerModelPart.RIGHT_SLEEVE);
       state.showCape = entity.isModelPartShown(PlayerModelPart.CAPE);
+      if(Classic.SkinDerp.on&&entity==net.minecraft.client.Minecraft.getInstance().player&&entity.tickCount%12<6)
+         state.showCape=state.showHat=state.showJacket=state.showLeftSleeve=state.showRightSleeve=state.showLeftPants=state.showRightPants=false;
       this.extractFlightData(entity, state, partialTicks);
       this.extractCapeState(entity, state, partialTicks);
       state.parrotOnLeftShoulder = entity.getParrotVariantOnShoulder(true);
diff --git a/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java b/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
index e3da12bc..c81e7af6 100644
--- a/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
+++ b/game/src/main/java/net/minecraft/client/renderer/fog/FogRenderer.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.fog;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.collect.Lists;
 import com.mojang.blaze3d.buffers.GpuBuffer;
@@ -86,7 +87,7 @@ public class FogRenderer implements AutoCloseable {
    }
 
    public GpuBufferSlice getBuffer(final FogRenderer.FogMode mode) {
-      if (!fogEnabled) {
+      if (!fogEnabled || net.minecraft.client.gui.DebrisOverlay.noFog) {
          return this.emptyBuffer.slice(0L, FOG_UBO_SIZE);
       }
 
@@ -198,6 +199,7 @@ public class FogRenderer implements AutoCloseable {
       float renderDistanceFogSpan = Mth.clamp(renderDistanceInBlocks / 10.0F, 4.0F, 64.0F);
       fog.renderDistanceStart = renderDistanceInBlocks - renderDistanceFogSpan;
       fog.renderDistanceEnd = renderDistanceInBlocks;
+      if(Classic.Fog.on){fog.renderDistanceStart*=.28f;fog.renderDistanceEnd*=.74f;}
       return fog;
    }
 
@@ -211,6 +213,7 @@ public class FogRenderer implements AutoCloseable {
 
    private FogType getFogType(final Camera camera) {
       FogType blockFogType = camera.getFluidInCamera();
+      if (blockFogType == FogType.LAVA && net.minecraft.client.gui.DebrisOverlay.lavaHidden()) return FogType.ATMOSPHERIC;
       return blockFogType == FogType.NONE ? FogType.ATMOSPHERIC : blockFogType;
    }
 
diff --git a/game/src/main/java/net/minecraft/client/renderer/fog/environment/MobEffectFogEnvironment.java b/game/src/main/java/net/minecraft/client/renderer/fog/environment/MobEffectFogEnvironment.java
index abffefbc..68e74f6b 100644
--- a/game/src/main/java/net/minecraft/client/renderer/fog/environment/MobEffectFogEnvironment.java
+++ b/game/src/main/java/net/minecraft/client/renderer/fog/environment/MobEffectFogEnvironment.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.fog.environment;
+import net.minecraft.client.gui.Classic;
 
 import net.minecraft.core.Holder;
 import net.minecraft.world.effect.MobEffect;
@@ -22,6 +23,6 @@ public abstract class MobEffectFogEnvironment extends FogEnvironment {
 
    @Override
    public boolean isApplicable(final @Nullable FogType fogType, final Entity entity) {
-      return entity instanceof LivingEntity livingEntity && livingEntity.hasEffect(this.getMobEffect());
+      return !Classic.AntiBlind.on && entity instanceof LivingEntity livingEntity && livingEntity.hasEffect(this.getMobEffect());
    }
 }
diff --git a/game/src/main/java/net/minecraft/client/renderer/item/CuboidItemModelWrapper.java b/game/src/main/java/net/minecraft/client/renderer/item/CuboidItemModelWrapper.java
index dc17d82e..29deab91 100644
--- a/game/src/main/java/net/minecraft/client/renderer/item/CuboidItemModelWrapper.java
+++ b/game/src/main/java/net/minecraft/client/renderer/item/CuboidItemModelWrapper.java
@@ -1,4 +1,5 @@
 package net.minecraft.client.renderer.item;
+import net.minecraft.client.gui.Classic;
 
 import com.google.common.base.Suppliers;
 import com.mojang.math.Transformation;
@@ -73,7 +74,7 @@ public class CuboidItemModelWrapper implements ItemModel {
    ) {
       output.appendModelIdentityElement(this);
       ItemStackRenderState.LayerRenderState layer = output.newLayer();
-      if (item.hasFoil()) {
+      if (Classic.Glint.on||item.hasFoil()||Classic.ItemChams.on&&displayContext.firstPerson()) {
          ItemStackRenderState.FoilType foilType = hasSpecialAnimatedTexture(item)
             ? ItemStackRenderState.FoilType.SPECIAL
             : ItemStackRenderState.FoilType.STANDARD;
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
diff --git a/game/src/main/java/net/minecraft/world/entity/projectile/FishingHook.java b/game/src/main/java/net/minecraft/world/entity/projectile/FishingHook.java
index 4ed176d1..45ced020 100644
--- a/game/src/main/java/net/minecraft/world/entity/projectile/FishingHook.java
+++ b/game/src/main/java/net/minecraft/world/entity/projectile/FishingHook.java
@@ -53,6 +53,7 @@ public class FishingHook extends Projectile {
    private static final Logger LOGGER = LogUtils.getLogger();
    private final RandomSource syncronizedRandom = RandomSource.create();
    private boolean biting;
+   public boolean carbonBite(){return this.biting;}
    private int outOfWaterTime;
    private static final int MAX_OUT_OF_WATER_TIME = 10;
    private static final EntityDataAccessor<Integer> DATA_HOOKED_ENTITY = SynchedEntityData.defineId(FishingHook.class, EntityDataSerializers.INT);
diff --git a/game/src/main/java/net/minecraft/world/entity/projectile/ProjectileUtil.java b/game/src/main/java/net/minecraft/world/entity/projectile/ProjectileUtil.java
index f407f667..439d80d3 100644
--- a/game/src/main/java/net/minecraft/world/entity/projectile/ProjectileUtil.java
+++ b/game/src/main/java/net/minecraft/world/entity/projectile/ProjectileUtil.java
@@ -108,6 +108,12 @@ public final class ProjectileUtil {
 
    public static @Nullable EntityHitResult getEntityHitResult(
       final Entity except, final Vec3 from, final Vec3 to, final AABB box, final Predicate<Entity> matching, final double maxValue
+   ) {
+      return getEntityHitResult(except,from,to,box,matching,maxValue,0.0);
+   }
+
+   public static @Nullable EntityHitResult getEntityHitResult(
+      final Entity except, final Vec3 from, final Vec3 to, final AABB box, final Predicate<Entity> matching, final double maxValue, final double extraRadius
    ) {
       Level level = except.level();
       double nearest = maxValue;
@@ -115,7 +121,7 @@ public final class ProjectileUtil {
       Vec3 hoveredPos = null;
 
       for (Entity entity : level.getEntities(except, box, matching)) {
-         AABB bb = entity.getBoundingBox().inflate(entity.getPickRadius());
+         AABB bb = entity.getBoundingBox().inflate(entity.getPickRadius()+extraRadius);
          Optional<Vec3> clipPoint = bb.clip(from, to);
          if (bb.contains(from)) {
             if (nearest >= 0.0 && entity.canBePickedFromInside()) {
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
diff --git a/game/src/main/java/net/minecraft/client/gui/screens/PauseScreen.java b/game/src/main/java/net/minecraft/client/gui/screens/PauseScreen.java
--- a/game/src/main/java/net/minecraft/client/gui/screens/PauseScreen.java
+++ b/game/src/main/java/net/minecraft/client/gui/screens/PauseScreen.java
@@ -73,6 +73,22 @@
    protected void init() {
       if (this.showPauseMenu) {
          this.createPauseMenu();
+         this.addRenderableWidget(Button.builder(Component.literal("Voice Chat"), button -> {
+            var server=this.minecraft.getCurrentServer();
+            String address=this.minecraft.isLocalServer()||server==null?"":server.ip;
+            int end=address.length();
+            for(char marker:new char[]{'?','#'}){int i=address.indexOf(marker);if(i>=0)end=Math.min(end,i);}
+            String id=address.substring(0,end);
+            if(id.contains("@"))id=id.substring(id.lastIndexOf('@')+1);
+            String nick=this.minecraft.player==null?"":this.minecraft.player.getName().getString();
+            try{
+               var runtime=net.lax1dude.eaglercraft.v1_8.EagRuntime.getStorage("voice.online");
+               if(runtime==null||runtime.length!=8||Math.abs(java.nio.ByteBuffer.wrap(runtime).getLong()-System.currentTimeMillis())>15000L){
+                  button.setMessage(Component.literal("Use web client"));return;
+               }
+               net.lax1dude.eaglercraft.v1_8.EagRuntime.setStorage("voice.open",(nick+"\n"+id).getBytes(java.nio.charset.StandardCharsets.UTF_8));
+            }catch(Exception ignored){button.setMessage(Component.literal("Use web client"));}
+         }).bounds(5,23,88,18).build());
       }
 
       int textWidth = this.font.width(this.title);
PATCH
cp "$dest/../CarbonPlans.java" game/src/main/java/net/minecraft/client/gui/CarbonPlans.java
cp "$dest/../Classic.java" game/src/main/java/net/minecraft/client/gui/Classic.java
git diff --check
npm ci --ignore-scripts
sed -i "s/<title>.*<\/title>/<title>CarbonClient V7 - 26.2<\/title>/" target_teavm_wasm_gc/src/web/index.html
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
