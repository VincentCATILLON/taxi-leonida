-- TOTO : crée un Stanier G2 Taxi. N’applique la livrée qu’à vide.
local CODE={"T","O","T","O"}
local WINDOW_MS=1600
local MODEL="0xBF0A70C52349C98F" -- vise-validate: model-hash (stanierg2)
local PRESET=0x56C55834 -- Stanier G2 Taxi 1 (catalogue VISE)
local N=vise.native
local step,deadline,cooldown=0,0,0
local request,lastTaxi
local elapsed=0
local node,angle=buffer.create(16),buffer.create(16)
local function notify(s)
 vise.log("[taxi-toto] "..s)
 if vise.gameui and vise.gameui.notice then pcall(vise.gameui.notice,"tip","Taxi TOTO",s,nil,4) end
end
local function valid(h)
 return h and N.handle_valid(h) and N.call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
end
local function closest(x,y,z,r,model)
 return N.call("VEHICLE::GET_CLOSEST_VEHICLE","v3,f32,u64,i32->h",x,y,z,r,model,0)
end
local function coords(h)
 return N.call("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
end
local function playerVehicle(p)
 return N.call("0xE5D157829F6B52FE","h,b->h",p,false)
end
local function isSpawnCandidate(h,r,radius)
 if not valid(h) or h==r.before then return false end
 if string.upper(tostring(N.call("ENTITY::GET_ENTITY_MODEL","h->u64",h)))~=string.upper(MODEL) then return false end
 local x,y,z=coords(h)
 return (x-r.x)^2+(y-r.y)^2+(z-r.z)^2<=radius^2
end
local CHASSIS=0xD418625E
local GET_PART="VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE"
local IS_CHASSIS="VEHICLE::_IS_MOD_ITEM_FOR_CHASSIS_SLOT"
local ADD_PART="VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE"
local REMOVE_PART="VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"
local function chassis(h)
 local part=N.call(GET_PART,"h,u32->u32",h,CHASSIS)
 if type(part)~="number" then error("Lecture du châssis indisponible") end
 return if part==-1 or part==0xFFFFFFFF then 0 else part
end
local function empty(h)
 local count=N.call("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",MODEL)
 if type(count)~="number" or count<1 or count>12 then error("Sièges non vérifiables") end
 for seat=-1,count-2 do
  if valid(N.call("0x8F49AC9944BF22DD","h,i32->h",h,seat)) then return false end
 end
 return true
end
local function mission()
 if vise.gameui and vise.gameui.mission_flag then
  local ok,value=pcall(vise.gameui.mission_flag)
  return ok and value==true
 end
 return false
end
local function clear()
 if request then
  request=nil
  pcall(N.call,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",MODEL)
 end
end
local function stop(s)
 clear()
 notify(s)
end
local function safeSpot(p)
 local x,y,z=coords(p)
 local h=N.call("ENTITY::GET_ENTITY_HEADING","h->f32",p)
 if type(x)~="number" or type(y)~="number" or type(z)~="number" or type(h)~="number" or math.abs(h)>7 then return end
 for _,ahead in ipairs({10,16,22}) do
  local tx,ty=x-math.sin(h)*ahead,y+math.cos(h)*ahead
  buffer.fill(node,0,0);buffer.fill(angle,0,0)
  if N.call("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",tx,ty,z,node,angle,0) then
   local nx,ny,nz=buffer.readf32(node,0),buffer.readf32(node,4),buffer.readf32(node,8)
   local rot=buffer.readf32(angle,0)
   local d2=(nx-x)^2+(ny-y)^2
   if d2>=49 and d2<=729 and (nx-tx)^2+(ny-ty)^2<=100 and math.abs(nz-z)<3 and math.abs(rot)<7 and not valid(closest(nx,ny,nz,6,0)) then
    return nx,ny,nz+.5,rot
   end
  end
 end
end
local function start(now)
 if request or now<cooldown then return end
 if mission() then notify("Disponible uniquement en exploration libre.");return end
 if N.resolve and (not N.resolve("VISE::_CREATE_VEHICLE") or not N.resolve("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH")) then
  notify("Création de taxi indisponible sur ce VISE.");return
 end
 if N.resolve then
  for _,native in ipairs({GET_PART,IS_CHASSIS,ADD_PART,REMOVE_PART}) do
   if not N.resolve(native) then notify("Protection du châssis indisponible : "..native);return end
  end
 end
 local p=N.call("PLAYER::GET_PLAYER_PED","i32->h",0)
 if not valid(p) or N.call("ENTITY::IS_ENTITY_DEAD","h->b",p) then return end
 if valid(playerVehicle(p)) then
  notify("Descends du véhicule avant de taper TOTO.");return
 end
 if valid(lastTaxi) then
  local x,y,z=coords(p)
  local vx,vy,vz=coords(lastTaxi)
  if (vx-x)^2+(vy-y)^2+(vz-z)^2<35^2 then notify("Ton taxi est déjà à proximité.");return end
 end
 local x,y,z,h=safeSpot(p)
 if not x then notify("Pas de place libre : rapproche-toi d’une route.");return end
 request={p=p,x=x,y=y,z=z,h=h,phase="load",limit=now+10000,poll=now}
 N.call("STREAMING::REQUEST_MODEL","u64->",MODEL)
 N.call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z)
 cooldown=now+2500
end
local function advance(now)
 local r=request
 if not r or now<r.poll then return end
 r.poll=now+200
 if now>r.limit then
  stop(if r.phase=="load" then "Le taxi n’a pas pu être chargé à temps." else "Stanier non confirmé : préparation du taxi interrompue.")
  return
 end
 if mission() or N.call("PLAYER::GET_PLAYER_PED","i32->h",0)~=r.p or not valid(r.p) then clear();return end
 if r.phase=="load" then
  if valid(playerVehicle(r.p)) then clear();return end
  if not N.call("STREAMING::HAS_MODEL_LOADED","u64->b",MODEL) then return end
  local px,py,pz=coords(r.p)
  local d2=(px-r.x)^2+(py-r.y)^2+(pz-r.z)^2
  if d2<25 or d2>35^2 or valid(closest(r.x,r.y,r.z,6,0)) then
   stop("La place n’est plus libre. Retape TOTO à côté d’une route.");return
  end
  r.before=closest(r.x,r.y,r.z,10,MODEL)
  local status=N.call("VISE::_CREATE_VEHICLE","u64,v3,f32->i32",MODEL,r.x,r.y,r.z,r.h)
  if status==0 then return end -- file occupée, pas de véhicule créé
  if status~=1 then stop("VISE a refusé la création du taxi.");return end
  r.phase="find";r.limit=now+30000;r.helpAt=now+2200
  return
 end
 if r.phase=="finish" then
  if not isSpawnCandidate(r.vehicle,r,12) then stop("Stanier indisponible après la pose de la livrée.");return end
  local h=r.vehicle
  if valid(playerVehicle(r.p)) or not empty(h) then return end
  local current=chassis(h)
  if not r.checked then
   vise.log(string.format("[taxi-toto] Châssis : avant=0x%08X preset=0x%08X",r.stock,current))
   if current~=r.stock then
    if r.stock~=0 and N.call(IS_CHASSIS,"u32->b",r.stock) then
     N.call(ADD_PART,"h,u32,b->",h,r.stock,false)
    elseif r.stock==0 and current~=0 and N.call(IS_CHASSIS,"u32->b",current) then
     N.call(REMOVE_PART,"h,u32->",h,current)
    else stop("Le preset a changé le châssis sans pièce d’origine vérifiable.");return end
    r.checked=true;r.poll=now+650;return
   end
  end
  vise.log(string.format("[taxi-toto] Châssis final=0x%08X ; rendu non vérifiable par le script.",current))
  if current~=r.stock then stop("La pièce de châssis d’origine n’a pas pu être rétablie.");return end
  lastTaxi=h
  stop("Configuration taxi terminée. Si la carrosserie est visible, monte et appuie sur T.")
  return
 end
 local current=playerVehicle(r.p)
 if valid(current) then
  if isSpawnCandidate(current,r,10) then
   if not r.identified then notify("Stanier identifié. Descends sans le déplacer pour appliquer la livrée.") end
   r.identified=current
  end
  return
 end
 local h=r.identified
 if not isSpawnCandidate(h,r,10) then
  h=closest(r.x,r.y,r.z,10,MODEL)
  if not isSpawnCandidate(h,r,10) then
   h=closest(r.x,r.y,r.z,6,0)
   if not isSpawnCandidate(h,r,6) then
    if r.helpAt and now>=r.helpAt then
     r.helpAt=nil
     notify("Si le Stanier civil est là, monte dedans puis redescends sans le déplacer pour l’identifier.")
    end
    return
   end
  end
 end
 if not empty(h) then return end
 r.stock=chassis(h)
 N.call("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH","h,u32->",h,PRESET)
 pcall(N.call,"VEHICLE::SET_VEHICLE_DOORS_LOCKED","h,i32->",h,1)
 pcall(N.call,"VEHICLE::SET_TAXI_LIGHTS","h,b->",h,true)
 r.phase="finish";r.vehicle=h;r.poll=now+650;r.limit=now+6000
end
local function tick(dt)
 elapsed+=math.max(0,tonumber(dt) or 0)*1000
 local now=if vise.perf and vise.perf.now_ms then vise.perf.now_ms() else elapsed
 if step>0 and now>deadline then step=0 end
 local t,o=vise.input.just_pressed("T"),vise.input.just_pressed("O")
 if t and o then step=0
 elseif t or o then
  local key=if t then "T" else "O"
  if key==CODE[step+1] then
   if step==0 then deadline=now+WINDOW_MS end
   step+=1
   if step==#CODE then step=0;start(now) end
  elseif key=="T" then step=1;deadline=now+WINDOW_MS
  else step=0 end
 end
 advance(now)
end
vise.on_tick(function(dt)
 local ok,err=pcall(tick,dt)
 if not ok then step=0;stop("Demande interrompue : "..tostring(err)) end
end)
vise.on_unload(clear)
vise.log("[taxi-toto] Prêt (v5, Stanier, contrôle châssis) : tape T O T O à pied.")
