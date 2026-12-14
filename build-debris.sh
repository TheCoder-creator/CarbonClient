#!/usr/bin/env bash
# Run with bash build-debris.sh from the checkout. Use JDK 25, Node 24,
# npm and Git on Linux. Allow 16+ GiB RAM. Builds in a new directory.
# In the Nether (including permitted multiplayer servers), tap X to show/hide pink debris markers.
set -euo pipefail
dest=$(mktemp -d "$PWD/debris-26.2.XXXXXXXX")
echo "Build directory: $dest"
cd "$dest"
git init -q
git fetch --depth=1 https://github.com/kingjoeishere/Eaglercraft-26.2-u2-workspace.git f0dafd1e3c1fb39006735ffc0bc6fd879fa98de3
git checkout -q --detach FETCH_HEAD
git apply - <<'PATCH'
diff --git a/game/src/main/java/net/minecraft/client/KeyboardHandler.java b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
index 27527818..5aad3c36 100644
--- a/game/src/main/java/net/minecraft/client/KeyboardHandler.java
+++ b/game/src/main/java/net/minecraft/client/KeyboardHandler.java
@@ -504,6 +504,10 @@ public class KeyboardHandler {
 
             InputConstants.Key key = InputConstants.getKey(event);
             boolean handlesGameInput = this.minecraft.gui.screen() == null;
+            if (handlesGameInput && action == 1 && event.key() == 88 && event.modifiers() == 0 && this.minecraft.level != null) {
+               this.minecraft.gui.toggleDebris();
+               return;
+            }
             boolean handlesGlobalInput = handlesGameInput
                || this.minecraft.gui.screen() instanceof PauseScreen pauseScreen && !pauseScreen.showsPauseMenu()
                || this.minecraft.gui.screen() instanceof GameModeSwitcherScreen;
diff --git a/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
new file mode 100644
index 00000000..71c67650
--- /dev/null
+++ b/game/src/main/java/net/minecraft/client/gui/DebrisOverlay.java
@@ -0,0 +1,78 @@
+package net.minecraft.client.gui;
+
+import java.util.ArrayList;
+import net.minecraft.client.Minecraft;
+import net.minecraft.client.multiplayer.ClientLevel;
+import net.minecraft.core.BlockPos;
+import net.minecraft.world.level.Level;
+import net.minecraft.world.level.block.Blocks;
+import net.minecraft.world.phys.Vec3;
+
+final class DebrisOverlay {
+   private ClientLevel world;
+   private final ArrayList<BlockPos> hits = new ArrayList<>();
+   private final BlockPos.MutableBlockPos cursor = new BlockPos.MutableBlockPos();
+   private int slice;
+   private BlockPos origin = BlockPos.ZERO;
+
+   void clear() {
+      world = null;
+      hits.clear();
+      slice = 0;
+   }
+
+   void toggle(Minecraft mc) {
+      world = world == null ? mc.level : null;
+      hits.clear();
+      slice = 0;
+   }
+
+   void draw(Minecraft mc, GuiGraphicsExtractor g) {
+      if (world == null) return;
+      if (world != mc.level || mc.player == null) {
+         world = null;
+         hits.clear();
+         return;
+      }
+      if (world.dimension() != Level.NETHER) {
+         g.text(mc.font, "Ancient debris | Nether only", 6, 6, 0xFFFFCC66);
+         return;
+      }
+      // Spread a 33-block cube over 17 frames. Keep markers during refresh.
+      if (slice == 0) origin = mc.player.blockPosition();
+      for (int step = 0; step < 2 && slice < 33; step++, slice++) {
+         int x = origin.getX() + slice - 16;
+         for (int z = origin.getZ()-16; z <= origin.getZ()+16; z++) {
+            if (!world.hasChunkAt(x,z)) continue;
+            for (int y = origin.getY()-16; y <= origin.getY()+16; y++) {
+               cursor.set(x,y,z);
+               if (world.getBlockState(cursor).is(Blocks.ANCIENT_DEBRIS) && !hits.contains(cursor))
+                  hits.add(cursor.immutable());
+            }
+         }
+      }
+      if (slice == 33) slice = 0;
+      var camera = mc.gameRenderer.mainCamera();
+      Vec3 eye = camera.position();
+      Vec3 forward = new Vec3(camera.forwardVector());
+      for (int i = hits.size()-1; i >= 0; i--) {
+         BlockPos p = hits.get(i);
+         if (!p.closerThan(mc.player.blockPosition(), 29) || !world.hasChunkAt(p)
+               || !world.getBlockState(p).is(Blocks.ANCIENT_DEBRIS)) {
+            hits.remove(i);
+            continue;
+         }
+         Vec3 center = Vec3.atCenterOf(p);
+         if (center.subtract(eye).dot(forward) <= 0.05) continue;
+         Vec3 ndc = mc.gameRenderer.projectPointToScreen(center);
+         if (Math.abs(ndc.x) > 1 || Math.abs(ndc.y) > 1) continue;
+         int x = (int)((1 + ndc.x)*g.guiWidth()/2);
+         int y = (int)((1 - ndc.y)*g.guiHeight()/2);
+         g.fill(x-4,y-4,x+5,y+5,0x990E0916);
+         g.fill(x-3,y-3,x+4,y+4,0xFFFF47DC);
+         g.fill(x-1,y-1,x+2,y+2,0xFFFFFFFF);
+         g.text(mc.font, (int)eye.distanceTo(center)+"m", x+6, y-4, 0xFFFFFFFF);
+      }
+      g.text(mc.font, "Ancient debris | "+hits.size()+" nearby | X to hide", 6, 6, 0xFFFF88EE);
+   }
+}
diff --git a/game/src/main/java/net/minecraft/client/gui/Gui.java b/game/src/main/java/net/minecraft/client/gui/Gui.java
index 988bf432..d8c103e8 100644
--- a/game/src/main/java/net/minecraft/client/gui/Gui.java
+++ b/game/src/main/java/net/minecraft/client/gui/Gui.java
@@ -61,6 +61,9 @@ import org.jspecify.annotations.Nullable;
 import org.slf4j.Logger;
 
 public class Gui {
+   private final DebrisOverlay debris = new DebrisOverlay();
+
+   public void toggleDebris() { debris.toggle(this.minecraft); }
    private static final Logger LOGGER = LogUtils.getLogger();
    private static final Component SOCIAL_INTERACTIONS_NOT_AVAILABLE = Component.translatable("multiplayer.socialInteractions.not_available");
    public static final Component SAVING_LEVEL = Component.translatable("menu.savingLevel");
@@ -147,10 +150,12 @@ public class Gui {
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
if [[ ${1:-} == compile ]]; then
  sed -i '/^const diagnosticMarker =/i process.exit(0);' wasm-toolchain/build-single-html.js
  npm run build:single -- --fast-package
  mkdir "$dest/../compiled"
  cp -L target_teavm_wasm_gc/build/web/{index.html,classes.wasm-runtime.js,worker-bootstrap.js,classes.wasm,mesh-worker.wasm,server-worker.wasm,assets.epk} "$dest/../compiled/"
  exit 0
fi
npm run build:single -- --fast-package --output "$dest/Ancient-Debris.html"
echo "Open $dest/Ancient-Debris.html"
