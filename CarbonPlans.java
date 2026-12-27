package net.minecraft.client.gui;

import java.util.*;
import java.io.*;
import net.minecraft.client.Minecraft;
import net.minecraft.client.gui.screens.Screen;
import net.minecraft.client.gui.components.Button;
import net.minecraft.client.input.KeyEvent;
import net.minecraft.client.input.MouseButtonEvent;
import net.minecraft.commands.arguments.blocks.BlockStateParser;
import net.minecraft.core.*;
import net.minecraft.core.registries.BuiltInRegistries;
import net.minecraft.nbt.*;
import net.minecraft.network.chat.Component;
import net.minecraft.world.InteractionHand;
import net.minecraft.world.item.*;
import net.minecraft.world.item.context.BlockPlaceContext;
import net.minecraft.world.level.block.*;
import net.minecraft.world.level.block.state.BlockState;
import net.minecraft.world.phys.*;
import net.lax1dude.eaglercraft.v1_8.EagRuntime;

final class CarbonPlans {
 record Cell(BlockPos pos,BlockState state){}
 static final int CAP=65536;
 static void check(boolean ok){if(!ok)throw new IllegalArgumentException();}
 static int volume(int x,int y,int z){
  check(x>=1&&x<=512&&y>=1&&y<=512&&z>=1&&z<=512&&x*y*z<=CAP);
  return x*y*z;
 }
 static int[] size(CompoundTag tag){return new int[]{tag.getIntOr("x",0),tag.getIntOr("y",0),tag.getIntOr("z",0)};}
 static BlockState parse(String s)throws Exception{
  check(s.length()<=2048);
  return BlockStateParser.parseForBlock(BuiltInRegistries.BLOCK,s,false).blockState();
 }
 static ArrayList<Cell> decode(byte[] file)throws Exception{
  check(file.length>2&&file.length<=8388608);
  InputStream in=new ByteArrayInputStream(file);
  if(file[0]==31&&(file[1]&255)==139)in=new java.util.zip.GZIPInputStream(in);
  CompoundTag root;
  try(var d=new DataInputStream(in)){root=NbtIo.read(d,NbtAccounter.create(16777216));}
  Map<BlockPos,BlockState> blocks=new LinkedHashMap<>();
  if(root.contains("Regions")){
   var regions=root.getCompoundOrEmpty("Regions");int left=CAP;
   for(String name:regions.keySet()){
    var r=regions.getCompoundOrEmpty(name);
    int[] dim=size(r.getCompoundOrEmpty("Size")),origin=size(r.getCompoundOrEmpty("Position"));
    for(int i=0;i<3;i++){
     check(Math.abs((long)origin[i])<1000000);
     if(dim[i]<0){origin[i]+=dim[i]+1;dim[i]=-dim[i];}
    }
    int len=volume(dim[0],dim[1],dim[2]);left-=len;check(left>=0);
    var list=r.getListOrEmpty("BlockStatePalette");check(list.size()>0&&list.size()<=CAP);
    var pal=new BlockState[list.size()];
    for(int i=0;i<pal.length;i++){
     var entry=list.getCompoundOrEmpty(i);
     var props=entry.getCompoundOrEmpty("Properties");
     StringJoiner values=new StringJoiner(",");
     for(String key:props.keySet())values.add(key+"="+props.getStringOr(key,""));
     pal[i]=parse(entry.getStringOr("Name","")+(values.length()>0?"["+values+"]":""));
    }
    long[] words=r.getLongArray("BlockStates").orElseThrow();
    int bits=Math.max(2,32-Integer.numberOfLeadingZeros(pal.length-1));
    for(int n=0;n<len;n++){
     int start=n*bits,off=start&63,k=start>>>6;
     long raw=words[k]>>>off;
     if(off+bits>64)raw|=words[k+1]<<(64-off);
     var state=pal[(int)raw&((1<<bits)-1)];
     if(!state.isAir())blocks.put(new BlockPos(origin[0]+n%dim[0],origin[1]+n/dim[0]/dim[2],origin[2]+n/dim[0]%dim[2]),state);
    }
   }
  }else{
   var r=root.contains("Schematic")?root.getCompoundOrEmpty("Schematic"):root;
   int x=r.getIntOr("Width",0),y=r.getIntOr("Height",0),z=r.getIntOr("Length",0),len=volume(x,y,z);
   boolean old=r.getByteArray("Blocks").isPresent();
   var body=r.contains("Palette")||old?r:r.getCompoundOrEmpty("Blocks");
   var palette=body.getCompoundOrEmpty("Palette");var pal=new HashMap<Integer,BlockState>();
   for(String key:palette.keySet())pal.put(palette.getIntOr(key,-1),parse(key));
   byte[] bytes=body.getByteArray(old?"Blocks":body.contains("BlockData")?"BlockData":"Data").orElseThrow();
   byte[] meta=old?body.getByteArray("Data").orElseThrow():null;
   if(old)check(!body.contains("AddBlocks"));
   int cursor=0;
   for(int n=0;n<len;n++){
    int idx=0;
    if(old){
     idx=((bytes[n]&255)<<4)|(meta[n]&15);
     if(!pal.containsKey(idx)){
      var tag=net.minecraft.util.datafix.fixes.BlockStateData.getTag(idx).convert(NbtOps.INSTANCE).getValue();
      var state=NbtUtils.readBlockState(BuiltInRegistries.BLOCK,(CompoundTag)tag);
      check(idx<16||!state.isAir());pal.put(idx,state);
     }
    }else{
     for(int shift=0;;shift+=7){check(shift<=28);int b=bytes[cursor++]&255;idx|=(b&127)<<shift;if(b<128)break;}
    }
    var state=pal.get(idx);check(state!=null);
    if(!state.isAir())blocks.put(new BlockPos(n%x,n/x/z,n/x%z),state);
   }
  }
  check(!blocks.isEmpty());
  int a=Integer.MAX_VALUE,b=a,c=a;
  for(var pos:blocks.keySet()){a=Math.min(a,pos.getX());b=Math.min(b,pos.getY());c=Math.min(c,pos.getZ());}
  ArrayList<Cell> result=new ArrayList<>();
  for(var e:blocks.entrySet())result.add(new Cell(e.getKey().offset(-a,-b,-c),e.getValue()));
  return result;
 }
 static byte[] encode(List<Cell> cells)throws Exception{
  int minX=0,minZ=0;
  for(var c:cells){minX=Math.min(minX,c.pos().getX());minZ=Math.min(minZ,c.pos().getZ());}
  int x=0,y=0,z=0;
  for(var cell:cells){var p=cell.pos();x=Math.max(x,p.getX()-minX+1);y=Math.max(y,p.getY()+1);z=Math.max(z,p.getZ()-minZ+1);}
  int[] ids=new int[volume(x,y,z)];
  var pal=new LinkedHashMap<String,Integer>();pal.put("minecraft:air",0);
  for(var cell:cells){
   var p=cell.pos();String name=BlockStateParser.serialize(cell.state());
   pal.putIfAbsent(name,pal.size());ids[(p.getY()*z+p.getZ()-minZ)*x+p.getX()-minX]=pal.get(name);
  }
  var tag=new CompoundTag();tag.putInt("Version",2);
  tag.putInt("DataVersion",net.minecraft.SharedConstants.getCurrentVersion().dataVersion().version());
  tag.putShort("Width",(short)x);tag.putShort("Height",(short)y);tag.putShort("Length",(short)z);
  var mapping=new CompoundTag();pal.forEach(mapping::putInt);tag.put("Palette",mapping);tag.putInt("PaletteMax",pal.size());
  var raw=new ByteArrayOutputStream();
  for(int id:ids){while(id>127){raw.write((id&127)|128);id>>>=7;}raw.write(id);}
  tag.putByteArray("BlockData",raw.toByteArray());tag.put("BlockEntities",new ListTag());tag.put("Entities",new ListTag());
  var out=new ByteArrayOutputStream();NbtIo.writeCompressed(tag,out);return out.toByteArray();
 }
 private List<Cell> original=List.of(),cells=List.of(),preview=List.of();
 private BlockPos anchor,a,b;
 private int rot,layer=-1,slot,cursor,highest,cooldown,done,unknown,total,checkIndex,matched,unseen,expected;
 private boolean mirror,confirmed,running,shown=true;
 private String message="Select a file or two corners",world="";
 private final Map<Item,Integer> need=new LinkedHashMap<>(),counting=new LinkedHashMap<>();
 private final Set<BlockPos> rejected=new HashSet<>();
 private BlockPos sent;
 
 private Object owner;
 private final List<Cell> near=new ArrayList<>();
 private static final int MINT=0xff5af5da;
 private static final int[] COLORS={0xff69ef9a,0xff59caff,0xffff636c,0xffffcb60};
 private void invalidate(){
  running=confirmed=false;sent=null;rejected.clear();checkIndex=done=matched=unknown=unseen=expected=total=cursor=0;need.clear();counting.clear();near.clear();
 }
 void leave(){
  invalidate();anchor=a=b=null;original=cells=preview=List.of();world="";owner=null;layer=-1;
 }
 private void transform(){
  invalidate();var out=new ArrayList<Cell>();highest=0;
  for(var cell:original){
   var p=cell.pos();int x=mirror?-p.getX():p.getX(),z=p.getZ();
   var s=mirror?cell.state().mirror(Mirror.FRONT_BACK):cell.state();
   for(int j=0;j<rot;j++){int k=x;x=-z;z=k;s=s.rotate(Rotation.CLOCKWISE_90);}
   out.add(new Cell(new BlockPos(x,p.getY(),z),s));highest=Math.max(highest,p.getY());
  }
  out.sort(Comparator.comparingInt(q->q.pos().getY()));cells=out;shown=true;
  preview=new ArrayList<>(out);
  preview.sort(Comparator.comparingDouble(q->q.pos().getX()+q.pos().getZ()+q.pos().getY()*1.5));
 }
 private void use(List<Cell> list,BlockPos origin){
  check(!list.isEmpty());original=list;anchor=origin;mirror=false;rot=0;layer=-1;transform();message="Preview ready / Enter to lock";
 }
 private static BlockPos target(Minecraft mc,boolean adjacent){
  if(mc.hitResult instanceof BlockHitResult h&&h.getType()==HitResult.Type.BLOCK)return adjacent?h.getBlockPos().relative(h.getDirection()):h.getBlockPos();
  return mc.player.blockPosition().relative(mc.player.getDirection(),3);
 }
 private void copy(Minecraft mc){
  check(a!=null&&b!=null);
  var low=new BlockPos(Math.min(a.getX(),b.getX()),Math.min(a.getY(),b.getY()),Math.min(a.getZ(),b.getZ()));
  volume(Math.abs(a.getX()-b.getX())+1,Math.abs(a.getY()-b.getY())+1,Math.abs(a.getZ()-b.getZ())+1);
  var out=new ArrayList<Cell>();
  for(var p:BlockPos.betweenClosed(a,b)){
   check(mc.level.hasChunkAt(p));var s=mc.level.getBlockState(p);
   if(!s.isAir())out.add(new Cell(p.immutable().subtract(low),s));
  }
  use(out,low);
 }
 private String key(){return "carbon.plan."+slot;}
 private void save()throws Exception{
  byte[] raw=encode(original);check(raw.length<=786432);
  var buf=new ByteArrayOutputStream();var out=new DataOutputStream(buf);
  out.writeUTF(world);out.writeLong(anchor.asLong());out.writeInt(rot);out.writeBoolean(mirror);out.writeInt(layer);out.write(raw);
  byte[] bytes=buf.toByteArray();EagRuntime.setStorage(key(),bytes);
  check(Arrays.equals(bytes,EagRuntime.getStorage(key())));message="Saved in slot "+(slot+1);
 }
 private void load(Minecraft mc)throws Exception{
  byte[] data=EagRuntime.getStorage(key());check(data!=null);
  var in=new DataInputStream(new ByteArrayInputStream(data));
  String id=in.readUTF();BlockPos pos=BlockPos.of(in.readLong());int turn=in.readInt();boolean m=in.readBoolean();int level=in.readInt();
  check(turn>=0&&turn<=3&&level>=-1&&level<512);
  byte[] raw=new byte[in.available()];in.readFully(raw);use(decode(raw),world.equals(id)?pos:target(mc,true));
  rot=turn;mirror=m;layer=level;transform();message="Loaded / review before building";
 }
 private boolean active(Cell c){return layer<0||c.pos().getY()==layer;}
 private int status(Minecraft mc,Cell cell,BlockPos p){
  if(!mc.level.hasChunkAt(p))return -1;
  var state=mc.level.getBlockState(p);
  return state==cell.state()?0:state.isAir()?1:state.getBlock()==cell.state().getBlock()?3:2;
 }
 private void inspect(Minecraft mc){
  if(cells.isEmpty())return;
  for(int n=0;n<512;n++){
   Cell c=cells.get(checkIndex++);
   if(active(c)){
    expected++;
    int s=status(mc,c,anchor.offset(c.pos()));
    if(s==0)matched++;else if(s<0)unseen++;
    else counting.merge(c.state().getBlock().asItem(),1,Integer::sum);
   }
   if(checkIndex==cells.size()){
    checkIndex=0;done=matched;total=expected;unknown=unseen;matched=expected=unseen=0;
    need.clear();need.putAll(counting);counting.clear();break;
   }
  }
 }
 private void stop(String msg){running=false;sent=null;message=msg;}
 private void build(Minecraft mc){
  var p=mc.player;var inv=p.getInventory();
  if(p.isSpectator()||!p.isAlive()||p.containerMenu!=p.inventoryMenu||!p.inventoryMenu.getCarried().isEmpty()){stop("Inventory changed");return;}
  if(mc.isPaused()||mc.gui.screen()!=null||p.isUsingItem()||mc.options.keyUse.isDown()||mc.options.keyAttack.isDown())return;
  if(cooldown-->0)return;
  if(sent!=null){if(mc.level.getBlockState(sent).isAir())rejected.add(sent);sent=null;}
  if(total>0&&done==total){stop("Layer complete");return;}
  for(int i=0;i<Math.min(400,cells.size());i++){
   Cell c=cells.get(cursor);cursor=(cursor+1)%cells.size();if(!active(c))continue;
   BlockPos dest=anchor.offset(c.pos());
   if(!mc.level.hasChunkAt(dest)||!mc.level.getBlockState(dest).isAir()||rejected.contains(dest)||!mc.level.getWorldBorder().isWithinBounds(dest))continue;
   var eye=p.getEyePosition();double reach=p.blockInteractionRange();
   if(Vec3.atCenterOf(dest).distanceTo(eye)>reach+.8||p.getBoundingBox().intersects(new AABB(dest)))continue;
   Item item=c.state().getBlock().asItem();
   if(!(item instanceof BlockItem bi)||bi.getBlock()!=c.state().getBlock())continue;
   int found=-1;
   for(int j=0;j<36;j++)if(inv.getItem(j).is(item)){found=j;break;}
   if(found<0)continue;
   for(Direction dir:Direction.values()){
    BlockPos base=dest.relative(dir);
    if(!mc.level.hasChunkAt(base)||!mc.level.getBlockState(base).isSolid()||mc.level.getBlockEntity(base)!=null)continue;
    Vec3 face=Vec3.atCenterOf(dest).add(dir.getUnitVec3().scale(.5));
    if(eye.distanceTo(face)>reach)continue;
    var ray=mc.level.clip(new net.minecraft.world.level.ClipContext(eye,face.add(dir.getUnitVec3().scale(.01)),net.minecraft.world.level.ClipContext.Block.OUTLINE,net.minecraft.world.level.ClipContext.Fluid.NONE,p));
    if(ray.getType()!=HitResult.Type.BLOCK||!ray.getBlockPos().equals(base)||ray.getDirection()!=dir.getOpposite())continue;
    int prev=inv.getSelectedSlot();
    if(found>=9){

     mc.gameMode.handleContainerInput(p.inventoryMenu.containerId,found,prev,net.minecraft.world.inventory.ContainerInput.SWAP,p);
     cooldown=4;cursor=(cursor+cells.size()-1)%cells.size();message="Moving materials to hotbar";return;
    }
    inv.setSelectedSlot(found);
    try{
     var ctx=new BlockPlaceContext(p,InteractionHand.MAIN_HAND,p.getMainHandItem(),ray);
     if(!ctx.canPlace()||!ctx.getClickedPos().equals(dest))continue;
     var predicted=bi.getBlock().getStateForPlacement(ctx);
     if(predicted!=c.state()||!predicted.canSurvive(mc.level,dest))continue;
     if(mc.gameMode.useItemOn(p,InteractionHand.MAIN_HAND,ray).consumesAction()){
      sent=dest;p.swing(InteractionHand.MAIN_HAND);message="Building";
     }else rejected.add(dest);
     cooldown=4;return;
    }finally{inv.setSelectedSlot(prev);}
   }
  }
  message="Move closer / check blocks and facing";
 }
 void tick(Minecraft mc,String scope){
  if(mc.level==null||mc.player==null){if(owner!=null)leave();return;}
  if(owner!=mc.level){leave();owner=mc.level;world=scope;}
  if(cells.isEmpty())return;
  inspect(mc);
  if(running)try{build(mc);}catch(Exception e){stop("Paused / check placement");}
 }
 void open(Minecraft mc){
  if(running)stop("Paused / Start to resume");
  mc.gui.setScreen(new Desk());
 }
 private String summary(){
  return (layer<0?"All":"Y+"+layer)+"   "+done+"/"+total+"   "+(total==0?0:100*done/total)+"%"+(unknown>0?"   ?"+unknown:"");
 }
 private static void segment(GuiGraphicsExtractor g,int x,int y,int u,int v,int color){
  int steps=Math.min(48,Math.max(Math.abs(x-u),Math.abs(y-v)));
  if(steps<=0)return;
  for(int i=0;i<=steps;i++){
   int a=x+(u-x)*i/steps,b=y+(v-y)*i/steps;
   g.fill(a,b,a+1,b+1,color);
  }
 }
 private int frame,offset;
 void draw(Minecraft mc,GuiGraphicsExtractor g){
  if(!shown||anchor==null||cells.isEmpty()||mc.gui.screen()!=null||mc.level!=owner)return;
  var cam=mc.gameRenderer.mainCamera();var eye=cam.position();var forward=new Vec3(cam.forwardVector());
  int width=g.guiWidth(),height=g.guiHeight();
  if(frame++%5==0||near.isEmpty()){
   near.clear();
   int end=Math.min(8192,cells.size());
   for(int i=0;i<end;i++){
    Cell cell=cells.get((i+offset)%cells.size());
    if(!active(cell))continue;
    var delta=Vec3.atCenterOf(anchor.offset(cell.pos())).subtract(eye);
    if(delta.lengthSqr()<1024&&delta.dot(forward)>.8)near.add(cell);
   }
   if(cells.size()>end)offset=(offset+end)%cells.size();
   near.sort(Comparator.comparingDouble(q->Vec3.atCenterOf(anchor.offset(q.pos())).distanceToSqr(eye)));
  }
  int draws=0;
  for(var c:near){
   var pos=anchor.offset(c.pos());int s=status(mc,c,pos);
   if(s<0)continue;
   var center=Vec3.atCenterOf(pos);
   if(center.subtract(eye).dot(forward)<.85)continue;
   var q=mc.gameRenderer.projectPointToScreen(center);
   if(Math.abs(q.x)>1.1||Math.abs(q.y)>1.1)continue;
   int x=(int)((q.x+1)*width/2),y=(int)((1-q.y)*height/2),rgb=COLORS[s]&0xffffff;
   if(draws++>=84)break;
   if(s==0||draws>25){g.fill(x-1,y-1,x+2,y+2,0xba000000|rgb);continue;}
   int[] xs=new int[8],ys=new int[8];
   for(int j=0;j<8;j++){
    var v=mc.gameRenderer.projectPointToScreen(center.add((j&1)==0?-.46:.46,(j&2)==0?-.46:.46,(j&4)==0?-.46:.46));
    xs[j]=(int)((v.x+1)*width/2);ys[j]=(int)((1-v.y)*height/2);
    for(int k=1;k<=4;k*=2)if((j&k)!=0)segment(g,xs[j],ys[j],xs[j-k],ys[j-k],0x98000000|rgb);
   }
   int span=(int)Math.max(2,Math.min(34,height*.26/center.distanceTo(eye)));
   g.fill(x-span,y-span,x+span,y+span,0x32000000|rgb);
  }
  int x=Math.max(2,width-210);
  g.fill(x,43,width-3,71,0xdd0b1924);
  g.text(mc.font,(running?"K Pause  ":"K Plans  ")+summary(),x+5,47,MINT,false);
  g.text(mc.font,mc.font.plainSubstrByWidth(message,192),x+5,59,0xffd1dfe7,false);
 }
 private final class Desk extends Screen {
  int left,top,page;boolean waiting,materials;
  Desk(){super(Component.literal("Carbon Schematics"));}
  public boolean isPauseScreen(){return false;}
  private void add(int col,int row,String label,Runnable task){
   addRenderableWidget(Button.builder(Component.literal(label),b->{try{task.run();}catch(Exception ex){message="Check selection, storage or file format";}}).bounds(left+6+col*60,top+101+row*21,58,19).build());
  }
  private void changeLayer(int step){int next=layer+step;layer=next>highest?-1:next< -1?highest:next;invalidate();message="Review layer / Enter to lock";}
  private void move(int x,int y,int z){if(anchor!=null){anchor=anchor.offset(x,y,z);invalidate();message="Anchor "+anchor.toShortString();}}
  private void rotate(){if(original.isEmpty())return;rot=(rot+1)%4;transform();}
  private void lock(){if(!cells.isEmpty()){confirmed=true;shown=true;message="Locked / Start to place nearby blocks";}}
  protected void init(){
   left=(width-310)/2;top=Math.max(0,(height-205)/2);
   add(0,0,"Import",()->{waiting=true;EagRuntime.displayFileChooser(".schem,.schematic,.litematic","schem");});
   add(1,0,"Corner A",()->{a=target(minecraft,false);message="A   "+a.toShortString();});
   add(2,0,"Corner B",()->{b=target(minecraft,false);message="B   "+b.toShortString();});
   add(3,0,"Capture",()->copy(minecraft));
   add(4,0,"Export",()->{try{EagRuntime.downloadFileWithName("Carbon-"+(slot+1)+".schem",encode(cells));message="Exported / share the .schem file";}catch(Exception e){message="Cannot export this selection";}});
   add(0,1,"Anchor",()->{anchor=target(minecraft,true);invalidate();message="Anchor "+anchor.toShortString();});
   add(1,1,"Rotate",this::rotate);add(2,1,"Mirror",()->{mirror=!mirror;transform();});
   add(3,1,"Layer -",()->changeLayer(-1));add(4,1,"Layer +",()->changeLayer(1));
   add(0,2,"Slot "+(slot+1),()->{slot=(slot+1)%6;rebuildWidgets();});
   add(1,2,"Save",()->{try{save();}catch(Exception e){message="Save failed / use Export";}});
   add(2,2,"Load",()->{try{load(minecraft);}catch(Exception e){message="Empty or invalid slot";}});
   add(3,2,materials?"Preview":"Supplies",()->{materials=!materials;page=0;rebuildWidgets();});
   add(4,2,"Show",()->{shown=!shown;message=shown?"Overlay on":"Overlay off";});
   add(0,3,"Lock",this::lock);
   add(1,3,"Start",()->{
    if(!confirmed||cells.isEmpty()){message="Check position and lock first";return;}
    running=true;rejected.clear();cooldown=4;message="Building / K pauses";onClose();
   });
   add(2,3,"Stop",()->{stop("Stopped");confirmed=false;});
   add(3,3,"Unload",()->{invalidate();anchor=null;original=cells=preview=List.of();message="Unloaded";});
   add(4,3,"Back",this::onClose);
  }
  public void tick(){
   super.tick();
   if(waiting&&EagRuntime.fileChooserHasResult()){
    waiting=false;var f=EagRuntime.getFileChooserResult();
    if(f!=null&&f.fileData!=null)try{use(decode(f.fileData),target(minecraft,true));materials=false;rebuildWidgets();}
    catch(Exception e){message="Invalid or unsupported / max 65,536 cells";}
   }
  }
  public boolean keyPressed(KeyEvent e){
   switch(e.key()){
    case 75,256->onClose();case 82->rotate();case 257->lock();
    case 266->changeLayer(1);case 267->changeLayer(-1);
    case 263->move(-1,0,0);case 262->move(1,0,0);case 265->move(0,0,-1);case 264->move(0,0,1);
    case 69->move(0,1,0);case 81->move(0,-1,0);
    default->{return super.keyPressed(e);}
   }return true;
  }
  public boolean mouseScrolled(double x,double y,double dx,double dy){
   if(materials)page=Math.max(0,Math.min(Math.max(0,(need.size()-1)/6),page+(dy<0?1:-1)));
   else rotate();return true;
  }
  private void model(GuiGraphicsExtractor g){
   int x=left+79,y=top+57;
   if(cells.isEmpty()){g.centeredText(font,"Import or capture",x,y-4,MINT);return;}
   double l=1e9,r=-1e9,u=1e9,d=-1e9;
   for(var c:preview)if(active(c)){
    var p=c.pos();double a=p.getX()-p.getZ(),b=(p.getX()+p.getZ())*.5-p.getY();
    l=Math.min(l,a);r=Math.max(r,a);u=Math.min(u,b);d=Math.max(d,b);
   }
   double k=Math.min(13,Math.min(132/(r-l+2),64/(d-u+2)));int h=Math.max(1,(int)k);
   int step=Math.max(1,preview.size()/2200);
   for(int i=0;i<preview.size();i+=step){
    Cell c=preview.get(i);if(!active(c))continue;
    var p=c.pos();int a=x+(int)((p.getX()-p.getZ()-(r+l)/2)*k),b=y+(int)(((p.getX()+p.getZ())*.5-p.getY()-(d+u)/2)*k);
    int color=c.state().getMapColor(minecraft.level,anchor.offset(p)).col;
    if(color==0)color=0x70dbed;
    g.fill(a-h,b,a+h,b+h,0xff000000|((color&0xfefefe)>>1));
    g.fill(a-h,b-h/2,a+h,b+h/2+1,0xff000000|color);
    g.fill(a,b,a+h,b+h,0x34000000);
   }
  }
  public void extractRenderState(GuiGraphicsExtractor g,int mx,int my,float dt){
   g.fill(left,top,left+310,top+202,0xf608121d);g.fill(left,top,left+310,top+2,MINT);
   g.text(font,"C / SCHEMATICS",left+7,top+7,MINT,false);
   g.text(font,summary(),left+155,top+7,0xffe5f1fa,false);
   g.fill(left+6,top+20,left+304,top+96,0xff101f2c);
   if(materials){
    int n=0;
    for(var e:need.entrySet()){
     if(n++<page*6)continue;if(n>page*6+6)break;
     int have=minecraft.player.getInventory().countItem(e.getKey());
     g.text(font,font.plainSubstrByWidth(e.getKey().getDefaultInstance().getHoverName().getString(),195)+"  "+have+" / "+e.getValue(),left+10,top+13+(n-page*6)*11,have>=e.getValue()?MINT:0xffffc477,false);
    }
    if(need.isEmpty())g.text(font,"No known missing materials",left+12,top+46,MINT,false);
   }else{
    model(g);
    String[] help={confirmed?"LOCKED":"PREVIEW   R rotate",anchor==null?"Aim at a block":anchor.toShortString(),"Arrows X/Z   Q/E height","Blue missing  Red wrong","Gold facing  Green done","K pauses builder"};
    for(int j=0;j<help.length;j++)g.text(font,help[j],left+155,top+25+j*11,j==0?MINT:0xffc6dbea,false);
   }
   g.text(font,font.plainSubstrByWidth(message,295),left+8,top+188,0xffffce87,false);
   super.extractRenderState(g,mx,my,dt);
  }
 }
}
