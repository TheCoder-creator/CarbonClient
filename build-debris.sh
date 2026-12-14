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
diff --git a/game/src/main/java/net/minecraft/client/KeyboardHandler.java b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
index 27527818..95121306 100644
--- a/game/src/main/java/net/minecraft/client/KeyboardHandler.java
+++ b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
@@ -504,6 +504,14 @@ public class KeyboardHandler {
 
             InputConstants.Key key = InputConstants.getKey(event);
             boolean handlesGameInput = this.minecraft.gui.screen() == null;
+            if (handlesGameInput && action == 1 && this.minecraft.level != null && (event.key() == 332 || (event.key() == 56 && event.hasShiftDown()))) {
+               this.minecraft.gui.openOreMenu();
+               return;
+            }
+            if (handlesGameInput && action == 1 && event.key() == 88 && event.modifiers() == 0 && this.minecraft.level != null) {
+               this.minecraft.gui.toggleDebris();
+               return;
+            }
             boolean handlesGlobalInput = handlesGameInput
                || this.minecraft.gui.screen() instanceof PauseScreen pauseScreen && !pauseScreen.showsPauseMenu()
                || this.minecraft.gui.screen() instanceof GameModeSwitcherScreen;
diff --git a/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
new file mode 100644
index 00000000..49243e8a
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
@@ -0,0 +1,147 @@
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
+   private static volatile boolean hidden;
+   public static BlockState filter(BlockState state) {
+      return hidden && state.is(Blocks.NETHERRACK) ? Blocks.AIR.defaultBlockState() : state;
+   }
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
+   private final EnumSet<Ore> selected=EnumSet.of(Ore.DEBRIS);
+   private final Map<Block,Ore> lookup=new IdentityHashMap<>();
+   private final BlockPos.MutableBlockPos cursor=new BlockPos.MutableBlockPos();
+   private ClientLevel world;
+   private boolean hideRock;
+   private int slice,limit;
+   private long next;
+   private BlockPos origin=BlockPos.ZERO;
+   private record Hit(BlockPos pos,Ore ore,double distance) {}
+   private final List<Hit> found=new ArrayList<>();
+   private final List<Hit> shown=new ArrayList<>();
+
+   private void reset() {
+      shown.clear();found.clear();slice=limit=0;next=0;
+      lookup.clear();
+      for(Ore o:selected) for(Block b:o.blocks) lookup.put(b,o);
+   }
+   void clear() { if(world!=null){world=null;hidden=false;reset();} }
+   void toggle(Minecraft mc) {
+      world=world==null?mc.level:null;
+      reset();
+      updateRock(mc);
+   }
+   private void updateRock(Minecraft mc){
+      boolean desired=world!=null && world==mc.level && hideRock;
+      if(hidden!=desired){
+         hidden=desired;
+         if(mc.level!=null)mc.levelExtractor.allChanged();
+      }
+   }
+   Screen menu(){
+      return new Screen(Component.literal("X-ray settings")){
+         private Component label(Ore o){
+            return Component.literal((selected.contains(o)?"[x] ":"[ ] ")+o.label)
+               .withColor(selected.contains(o)?o.color & 0xffffff:0xaaaaaa);
+         }
+         private Component rock(){return Component.literal("Netherrack: "+(hideRock?"hidden":"visible"));}
+         protected void init(){
+            int left=width/2-150, top=height/2-72;
+            int i=0;
+            for(Ore o:Ore.values()){
+               addRenderableWidget(Button.builder(label(o),b->{
+                  if(!selected.remove(o)) selected.add(o);
+                  b.setMessage(label(o));reset();
+               }).bounds(left+152*(i%2),top+22*(i/2),148,20).build());
+               i++;
+            }
+            addRenderableWidget(Button.builder(rock(),b->{
+               hideRock=!hideRock;b.setMessage(rock());updateRock(minecraft);
+            }).bounds(left+152,top+110,148,20).build());
+            addRenderableWidget(Button.builder(Component.literal("Done"),b->onClose())
+               .bounds(left,top+138,300,20).build());
+         }
+         public void extractRenderState(GuiGraphicsExtractor g,int x,int y,float dt){
+            super.extractRenderState(g,x,y,dt);
+            g.centeredText(font,"Ore filters   /   X to toggle in game",width/2,height/2-90,0xFFFFFFFF);
+         }
+      };
+   }
+   void draw(Minecraft mc,GuiGraphicsExtractor g){
+      if(world==null)return;
+      if(mc.level!=world||mc.player==null){clear();return;}
+      if(slice==0) origin=mc.player.blockPosition();
+      // Scan just one plane per frame, retaining only the nearest three hits.
+      int x=origin.getX()+slice-16;
+      if(!lookup.isEmpty()) for(int z=origin.getZ()-16;z<=origin.getZ()+16;z++){
+         if(!world.hasChunkAt(x,z))continue;
+         for(int y=origin.getY()-16;y<=origin.getY()+16;y++){
+            cursor.set(x,y,z);
+            Ore ore=lookup.get(world.getBlockState(cursor).getBlock());
+            if(ore==null)continue;
+            double d=origin.distSqr(cursor);
+            int i=0;
+            while(i<found.size() && found.get(i).distance<=d)i++;
+            if(i<3){
+               found.add(i,new Hit(cursor.immutable(),ore,d));
+               if(found.size()>3)found.remove(3);
+            }
+         }
+      }
+      if(++slice==33){
+         slice=0;shown.clear();shown.addAll(found);found.clear();
+         limit=Math.min(limit,shown.size());
+      }
+      long now=net.minecraft.util.Util.getMillis();
+      if(limit<shown.size() && now>=next){limit++;next=now+600;}
+      var camera=mc.gameRenderer.mainCamera();
+      Vec3 eye=camera.position(),forward=new Vec3(camera.forwardVector());
+      int w=g.guiWidth(),h=g.guiHeight();
+      int[] ys=new int[3];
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
+      g.text(mc.font,"X-ray  |  * filters  |  "+(selected.isEmpty()?"No ores selected":limit+" marked")+(hidden?"  |  Hidden netherrack":""),6,6,0xFFFFBAE7);
+   }
+}
diff --git a/game/src/main/java/net/minecraft/client/gui/Gui.java b/game/src/main/java/net/minecraft/client/gui/Gui.java
index 988bf432..7e51c645 100644
--- a/game/src/main/java/net/minecraft/client/gui/Gui.java
+++ b/game/src/main/java/net/minecraft/client/gui/Gui.java
@@ -61,6 +61,10 @@ import org.jspecify.annotations.Nullable;
 import org.slf4j.Logger;
 
 public class Gui {
+   private final DebrisOverlay debris = new DebrisOverlay();
+
+   public void openOreMenu() { this.setScreen(debris.menu()); }
+   public void toggleDebris() { debris.toggle(this.minecraft); }
    private static final Logger LOGGER = LogUtils.getLogger();
    private static final Component SOCIAL_INTERACTIONS_NOT_AVAILABLE = Component.translatable("multiplayer.socialInteractions.not_available");
    public static final Component SAVING_LEVEL = Component.translatable("menu.savingLevel");
@@ -147,10 +151,12 @@ public class Gui {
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
