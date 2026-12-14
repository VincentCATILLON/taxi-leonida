-- TOTO: demande un Stanier G2 civil. Ne modifie jamais le véhicule.
local CODE={"T","O","T","O"}
local MODEL="0xBF0A70C52349C98F" -- vise-validate: model-hash (stanierg2)
local N=vise.native
local step,deadline,cooldown,elapsed=0,0,0,0
local pending
local node,angle=buffer.create(16),buffer.create(16)
local function notify(s)
 vise.log("[taxi-toto] "..s)
 if vise.gameui and vise.gameui.notice then pcall(vise.gameui.notice,"tip","TOTO",s,nil,4) end
end
local function valid(h)
 return h and N.handle_valid(h) and N.call("ENTITY::DOES_ENTITY_EXIST","h->b",h)
end
local function occupied(x,y,z)
 return valid(N.call("VEHICLE::GET_CLOSEST_VEHICLE","v3,f32,u64,i32->h",x,y,z,6,0,0))
end
local function coords(p)
 return N.call("ENTITY::GET_ENTITY_COORDS","h,b->v3",p,true)
end
local function onFoot(p)
 return not valid(N.call("0xE5D157829F6B52FE","h,b->h",p,false))
end
local function mission()
 return vise.gameui and vise.gameui.mission_flag and vise.gameui.mission_flag()
end
local function clear()
 if pending then
  pending=nil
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
   if d2>=49 and d2<=729 and (nx-tx)^2+(ny-ty)^2<=100 and math.abs(nz-z)<3 and math.abs(rot)<7 and not occupied(nx,ny,nz) then
    return nx,ny,nz+.5,rot
   end
  end
 end
end
local function start(now)
 if pending or now<cooldown then return end
 if mission() then notify("Disponible uniquement en exploration libre.");return end
 if N.resolve and not N.resolve("VISE::_CREATE_VEHICLE") then notify("Création de véhicule indisponible sur ce VISE.");return end
 local p=N.call("PLAYER::GET_PLAYER_PED","i32->h",0)
 if not valid(p) or N.call("ENTITY::IS_ENTITY_DEAD","h->b",p) then return end
 if not onFoot(p) then notify("Descends du véhicule avant de taper TOTO.");return end
 local x,y,z,h=safeSpot(p)
 if not x then notify("Pas de place libre : rapproche-toi d’une route.");return end
 pending={p=p,x=x,y=y,z=z,h=h,limit=now+10000,poll=now}
 N.call("STREAMING::REQUEST_MODEL","u64->",MODEL)
 N.call("STREAMING::REQUEST_COLLISION_AT_COORD","v3->",x,y,z)
end
local function advance(now)
 local r=pending
 if not r then return end
 -- Une fois la création acceptée, ne chercher ni ne manipuler l’entité.
 -- Garder brièvement la référence de streaming pour la création asynchrone.
 if r.releaseAt then
  if now>=r.releaseAt then clear() end
  return
 end
 if now<r.poll then return end
 r.poll=now+200
 if now>r.limit then stop("Le Stanier n’a pas pu être demandé à temps.");return end
 if mission() or N.call("PLAYER::GET_PLAYER_PED","i32->h",0)~=r.p or not valid(r.p) or not onFoot(r.p) then clear();return end
 if not N.call("STREAMING::HAS_MODEL_LOADED","u64->b",MODEL) then return end
 local x,y,z=coords(r.p)
 local d2=(x-r.x)^2+(y-r.y)^2+(z-r.z)^2
 if d2<25 or d2>35^2 or occupied(r.x,r.y,r.z) then
  stop("La place n’est plus libre. Retape TOTO à côté d’une route.");return
 end
 local status=N.call("VISE::_CREATE_VEHICLE","u64,v3,f32->i32",MODEL,r.x,r.y,r.z,r.h)
 if status==0 then return end
 if status~=1 then stop("VISE a refusé la création du Stanier.");return end
 r.releaseAt=now+1500
 cooldown=now+8000
 notify("Demande acceptée : Stanier G2 civil, sans personnalisation.")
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
   if step==0 then deadline=now+1600 end
   step+=1
   if step==#CODE then step=0;start(now) end
  elseif key=="T" then step=1;deadline=now+1600
  else step=0 end
 end
 advance(now)
end
vise.on_tick(function(dt)
 local ok,err=pcall(tick,dt)
 if not ok then step=0;stop("Demande interrompue : "..tostring(err)) end
end)
vise.on_unload(clear)
vise.log("[taxi-toto] Prêt (Stanier civil, aucun preset) : tape T O T O à pied.")
