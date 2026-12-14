-- Taxi Leonida: Service, VISE v0.5.2 / GTA VI 1.0.2.1 / mode histoire.
local KEY="T"
local REQUIRE_TAXI_LIGHT=false -- true : exige que le jeu signale le panneau taxi allumé
local PICKUP_MIN_DISTANCE=100 -- laisse de la distance entre le taxi et le client à la création
local WALLET,ROOFLIGHT=0x96F2DE61,0x5D24F2B3
local SAVE="Taxi Leonida Service v1"
local ZERO=string.rep("\0",16)
local modes={
 {at=0,name="Quartier",pickup=180,leg=420,stops=1,pace=10,grace=52,minimum=42,base=35},
 {at=2,name="Ville",pickup=240,leg=650,stops=1,pace=12,grace=46,minimum=53,base=65},
 {at=5,name="Express",pickup=300,leg=880,stops=1,pace=15,grace=37,minimum=60,base=105},
 {at=9,name="Correspondance",pickup=340,leg=800,stops=2,pace=15,grace=35,minimum=66,base=155},
 {at=14,name="VIP",pickup=400,leg=1000,stops=2,pace=17,grace=30,minimum=74,base=220},
}
local CLIENTS={"a_m_o_aa_tourist_mixed_mixed_high_00","a_f_o_aa_tourist_mixed_mixed_high_00","a_m_o_aa_retireebeachlocal_casual_mixed_mid_00","a_f_o_aa_retireebeachlocal_casual_mixed_mid_00"}
local N=vise.native
local function n(name,sig,...) return N.call(name,sig,...) end
local function optional(...) return pcall(n,...) end
local function valid(h) return h and N.handle_valid(h) end
local function exists(h) return valid(h) and n("ENTITY::DOES_ENTITY_EXIST","h->b",h) end
local function alive(h) return exists(h) and not n("ENTITY::IS_ENTITY_DEAD","h->b",h) end
local function pos(h)
 local x,y,z=n("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
 if type(x)=="number" and type(y)=="number" and type(z)=="number" and math.abs(x)<32768 and math.abs(y)<32768 and math.abs(z)<2700 then return vector.create(x,y,z) end
end
local function distance(a,b) return vector.magnitude(a-b) end
local function model(h) return string.upper(tostring(n("ENTITY::GET_ENTITY_MODEL","h->u64",h))) end
local function hash(s) return string.upper(vise.mm3_64(s)) end
local function vehicle(p) return n("0xE5D157829F6B52FE","h,b->h",p,false) end
local function seat(v,i) return n("0x8F49AC9944BF22DD","h,i32->h",v,i) end
local function speed(h) return math.max(0,n("ENTITY::GET_ENTITY_SPEED","h->f32",h) or 0) end
local function wanted(p) return n("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",p) end
local function hint(text)
 vise.log("[taxi-leonida-service] "..text)
 if vise.gameui and vise.gameui.notice then pcall(vise.gameui.notice,"tip","Taxi Leonida",text,nil,5) end
end
local objId,ownWaypoint=0,nil
local function objective(text)
 if objId~=0 then optional("VISE::_CLEAR_OBJECTIVE","u32->b",objId); objId=0 end
 if not text then return end
 local b=buffer.create(#text+1); buffer.writestring(b,0,text)
 local ok,id=optional("VISE::_SHOW_OBJECTIVE","buf,i32->u32",b,0)
 if ok and type(id)=="number" then objId=id end
end
local function gps(at)
 if ownWaypoint then
  local ok,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
  if ok and active then
   local got,x,y=optional("MAP::_GET_WAYPOINT_COORDS","->v3")
   if got and type(x)=="number" and type(y)=="number" and (x-ownWaypoint.x)^2+(y-ownWaypoint.y)^2<=9 then
    optional("MAP::SET_WAYPOINT_OFF","->")
   end
  end
  ownWaypoint=nil
 end
 if not at then return true end
 -- VODKA/LARP: the dedicated VISE route faulted even though it registered at bootstrap.
 local checked,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
 if not checked or active~=false then
  hint("GPS taxi : retire ton repère de la carte, puis relance avec "..KEY..".")
  return false
 end
 if optional("HUD::_SET_NEW_WAYPOINT_AT_COORD","f32,f32,f32,i32->",at.x,at.y,at.z,0) then
  ownWaypoint=at
  vise.log("[taxi-leonida-service] GPS : repère standard posé.")
  return true
 end
 return false
end
local generation,profile=nil,{done=0,streak=0,earned=0,best=0}
local session=nil
local caption=nil
local function save()
 if generation and vise.gameui and vise.gameui.save_set then
  local p=profile
  local ok,result=pcall(vise.gameui.save_set,SAVE,generation,string.format("%d,%d,%d,%d",p.done,p.streak,p.earned,p.best))
  if not ok or result~=true then vise.log("[taxi-leonida-service] Progression non enregistrée dans la sauvegarde.") end
 end
end
local function unpin(h)
 if valid(h) then local b=buffer.fromstring(h); optional("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED","buf->",b) end
end
local function clearRider(t)
 if t and t.modelRequested then
  optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash)
  t.modelRequested=false
 end
 if t and t.rider then
  pcall(function()
   if alive(t.rider) and exists(t.v) and vehicle(t.rider)==t.v and speed(t.v)<1 then
    n("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",t.rider,t.v,0,ZERO,0,0)
   end
  end)
  unpin(t.rider); t.rider=nil
 end
end
local function endShift(text)
 local t=session; session=nil; caption=nil
 gps(nil); objective(nil); clearRider(t)
 if text then hint(text) end
end
local function loadProfile()
 if not (vise.gameui and vise.gameui.save_get) then return true end
 local ok,g,data,status=pcall(vise.gameui.save_get,SAVE)
 if not ok or type(g)~="number" then return true end
 if generation~=g then
  if session then endShift("Service fermé : sauvegarde chargée.") end
  generation=g
  local a,b,c,d=string.match(type(data)=="string" and data or "","^(%d+),(%d+),(%d+),(%d+)$")
  profile={done=tonumber(a) or 0,streak=tonumber(b) or 0,earned=tonumber(c) or 0,best=tonumber(d) or 0}
 end
 return status~="not_read"
end
local nodeBuf,angleBuf,safeBuf,pedBuf=buffer.create(16),buffer.create(16),buffer.create(16),buffer.create(16)
local function fromBuf(b)
 local x,y,z=buffer.readf32(b,0),buffer.readf32(b,4),buffer.readf32(b,8)
 if math.abs(x)<32768 and math.abs(y)<32768 and math.abs(z)<2700 then return vector.create(x,y,z) end
end
local function point(origin,wantedDistance,previous,minDistance)
 for i=1,12 do
  local a=math.random()*math.pi*2
  local radius=wantedDistance*(0.62+math.random()*0.43)
  local x,y=origin.x+math.cos(a)*radius,origin.y+math.sin(a)*radius
  if n("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",x,y,origin.z,nodeBuf,angleBuf,0) then
   local q=fromBuf(nodeBuf)
   if q and distance(origin,q)>=math.max(wantedDistance*0.42,minDistance or 0) and math.abs(q.z-origin.z)<30 and distance(q,vector.create(x,y,origin.z))<120 and (not previous or distance(q,previous)>100) then
    return q,buffer.readf32(angleBuf,0)
   end
  end
 end
end
local function brief(t,text)
 hint(text); objective(text)
end
local function nextContract(t,origin)
 local rank=1
 for i,m in ipairs(modes) do if profile.done>=m.at then rank=i end end
 t.level=modes[rank]; t.rank=rank
 local checked,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
 if not checked or active~=false then
  hint("GPS taxi : retire ton repère de la carte, puis relance avec "..KEY..".")
  return false
 end
 local a,heading=point(origin,t.level.pickup,t.previous,PICKUP_MIN_DISTANCE)
 if not a then return false end
 t.pick,t.heading,t.target=a,heading,nil
 t.phase="prepare";t.time=0;t.hold=0;t.stage=0;t.comfort=100;t.rawDistance=0;t.seat=nil;t.lost=0;t.sample=0
 t.max=12; t.lastSample=nil; t.grace=0
 brief(t,"Recherche d’un client. Le GPS s’affichera quand il sera en place.")
 return true
end
local function retry(t,text,failed)
 clearRider(t); gps(nil); objective(nil); caption=nil
 if failed and profile.streak>0 then profile.streak=0; save() end
 t.phase="dispatch";t.time=0;t.max=failed and 7 or 5
 hint(text.." Nouveau contrat automatique.")
end
local function closest(a,r)
 buffer.fill(pedBuf,0,0)
 if n("PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",a.x,a.y,a.z,r,true,true,pedBuf,false,false,false,false) then
  local p=buffer.readstring(pedBuf,0,16); if valid(p) then return p end
 end
end
local function curb(t)
 local h=t.heading; if type(h)~="number" or math.abs(h)>7 then h=0 end
 for _,side in ipairs({1,-1}) do
  local x,y=t.pick.x+math.cos(h)*side*6,t.pick.y+math.sin(h)*side*6
  if n("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,t.pick.z,true,safeBuf,0) then
   local a=fromBuf(safeBuf)
   if a and distance(a,t.pick)<=17 and math.abs(a.z-t.pick.z)<=3 and not closest(a,8) then return a,h end
  end
 end
end
local function findSeat(t)
 local count=n("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",t.model)
 if type(count)~="number" or count<2 then return nil end
 for _,i in ipairs({1,2,0}) do if i<count-1 and not valid(seat(t.v,i)) then return i end end
end
local edgeBuf,edgeHeading=buffer.create(16),buffer.create(16)
local function dropoff(at,t,scale)
 for _=1,3 do
  local road,heading=point(at,t.level.leg*scale,t.previous,90)
  if road and math.abs(heading)<7 then
   for _,turn in ipairs({0,math.pi}) do
    local ok,found=optional("PATH::_GET_POSITION_BY_SIDE_OF_ROAD_USING_HEADING","v3,f32,buf,buf->b",road.x,road.y,road.z,heading+turn,edgeBuf,edgeHeading)
    local edge=ok and found and fromBuf(edgeBuf)
    if edge and math.abs(edge.z-road.z)<3 then
     local lateral=(edge.x-road.x)*math.cos(heading)+(edge.y-road.y)*math.sin(heading)
     if math.abs(lateral)>=2 and distance(edge,road)<=18 then
      local side=if lateral>0 then 1 else -1
      local x,y=edge.x+side*3*math.cos(heading),edge.y+side*3*math.sin(heading)
      local okSafe,foundSafe=optional("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,edge.z,true,safeBuf,0)
      local walk=okSafe and foundSafe and fromBuf(safeBuf)
      if walk and math.abs(walk.z-edge.z)<2.5 and distance(walk,edge)<=9
         and side*((walk.x-edge.x)*math.cos(heading)+(walk.y-edge.y)*math.sin(heading))>=1 then
       return edge,road,lateral,heading
      end
     end
    end
   end
  end
 end
end
local function routing(t)
 gps(nil);t.phase="routing";t.time=0;t.max=15;t.poll=0;t.routeTries=0;t.dropPlan=nil
end
local function depart(t,at)
 if t.time<t.poll then return end
 t.poll=t.time+0.65
 if not t.dropPlan then
  t.routeTries+=1
  local dest,road,lateral,heading=dropoff(at,t,math.max(0.35,1-(t.routeTries-1)*0.16))
  if not dest then
   if t.routeTries==1 then brief(t,"Client à bord. Recherche d’un arrêt au bord de la route…") end
   return
  end
  t.dropPlan={at=dest,road=road,lateral=lateral,heading=heading}
 end
 local dest=t.dropPlan.at
 local checked,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
 if not checked or active~=false then
  if not t.routeWarned then hint("Client à bord : retire ton repère perso pour afficher la dépose.");t.routeWarned=true end
  return
 end
 if not gps(dest) then return end
 t.stage+=1;t.target=dest;t.previous=at;t.time=0;t.hold=0;t.lastSample=nil;t.grace=1.5;t.routeWarned=false
 t.rawDistance+=distance(at,dest)
 t.max=math.max(32,distance(at,dest)/t.level.pace+t.level.grace)
 t.phase="ride"
 brief(t,string.format("Client à bord — arrêt %d/%d, %.0f s. Gare-toi côté trottoir.",t.stage,t.level.stops,t.max))
end
local function pickupFailure(t,text)
 t.pickupFailures=(t.pickupFailures or 0)+1
 if t.pickupFailures>=2 then endShift(text.." Service arrêté après deux échecs techniques. Voir vise.log.")
 else retry(t,text,false) end
end
local function pay(t)
 -- Never retry a write with an uncertain result. On success, cash is booked before stats.
 if t.paid then return end
 t.paid=true
 local tip=math.floor(math.max(0,t.comfort-70)*1.6)+math.min(profile.streak,8)*5
 local reward=t.level.base+math.floor(t.rawDistance/24)+tip
 local ok,balance=optional("VISE::_ADD_CASH","u32,i64->i64",WALLET,reward)
 local amount=ok and tonumber(balance)
 if not amount or amount<0 then endShift("Paiement non confirmé par VISE : pas de nouvelle tentative."); return end
 profile.done+=1;profile.streak+=1;profile.earned+=reward;profile.best=math.max(profile.best,reward)
 save()
 retry(t,string.format("+$%d au portefeuille (pourboire $%d) | confort %.0f%% | %d courses | total $%d.",reward,tip,t.comfort,profile.done,profile.earned),false)
end
local function start(p,at)
 if not p or not at then hint("Assieds-toi au volant du taxi en mode histoire."); return end
 if wanted(p)>0 then hint("Sème d’abord la police : aucun client sous recherche."); return end
 local v=vehicle(p)
 if not exists(v) or seat(v,-1)~=p then hint("Monte au volant d’un taxi."); return end
 local m=model(v)
 if m~=hash("stanierg2") and m~=hash("minivan") then hint("Taxi non reconnu : prends un Stanier G2 Taxi ou un Sojourn Taxi."); return end
 local roof=n("VEHICLE::_GET_LIGHTS_STATE","h,u32->b",v,ROOFLIGHT)
 if REQUIRE_TAXI_LIGHT and not roof then hint("Panneau taxi non détecté. Essaie un taxi dont le panneau est allumé."); return end
 local missing={}
 if N.resolve then
  if not N.resolve("VISE::_ADD_CASH") then table.insert(missing,"VISE::_ADD_CASH") end
  if not N.resolve("VISE::_CREATE_PED") then table.insert(missing,"VISE::_CREATE_PED") end
 end
 if #missing>0 then
  hint("VISE : "..table.concat(missing,", ").." absent(s). Vérifie vise.log.")
  return
 end
 local ok,cash=optional("VISE::_ADD_CASH","u32,i64->i64",WALLET,0)
 if not ok or not tonumber(cash) or tonumber(cash)<0 then hint("VISE::_ADD_CASH : lecture du portefeuille refusée. Aucun paiement lancé."); return end
 session={p=p,v=v,model=m,phase="dispatch",time=0,max=0,previous=nil}
 if not roof then vise.log("[taxi-leonida-service] Panneau taxi non signalé : châssis compatible accepté.") end
 if not nextContract(session,at) then endShift("Aucune prise en charge routable à proximité. Réessaie dans une zone avec des routes.") end
end
local function tick(dt)
 local key=vise.input.just_pressed(KEY)
 if not key and not session then return end
 if not loadProfile() then if key then hint("Sauvegarde en cours de chargement.") end; return end
 if vise.gameui and vise.gameui.mission_flag then
  local ok,story=pcall(vise.gameui.mission_flag)
  if ok and story==true then if session then endShift("Mission histoire : service fermé.") elseif key then hint("Service disponible uniquement en exploration libre.") end; return end
 end
 if key and session then endShift("Fin de service."); return end
 local p=n("PLAYER::GET_PLAYER_PED","i32->h",0)
 local at=alive(p) and pos(p) or nil
 if key then start(at and p,at); return end
 local t=session
 if not t then return end
 if not at or p~=t.p or not alive(t.v) then endShift("Service fermé : chauffeur ou véhicule indisponible."); return end
 if vehicle(p)~=t.v or seat(t.v,-1)~=p then
  t.lost=(t.lost or 0)+dt
  if t.lost>5 then endShift("Service fermé : taxi quitté.") end
  return
 end
 t.lost=0
 if wanted(p)>0 then endShift("Client perdu : police à tes trousses."); if profile.streak>0 then profile.streak=0;save() end; return end
 local v=t.v; local k=speed(v); at=pos(v) or at
 t.time+=dt
 if t.phase=="dispatch" then
  if t.time>=t.max then t.paid=false;if not nextContract(t,at) then endShift("Plus de point routable ici. Reprends le service ailleurs.") end end; return
 end
 if t.time>t.max then
  if t.phase=="model" then pickupFailure(t,"Le modèle du client ne s’est pas chargé.")
  elseif t.phase=="spawn" then pickupFailure(t,"Création acceptée, mais aucun client correspondant détecté.")
  elseif t.phase=="board" then pickupFailure(t,"Client détecté, mais il n’a pas rejoint son siège.")
  elseif t.phase=="routing" then retry(t,if t.routeWarned then "GPS bloqué par un autre repère." else "Aucun arrêt avec accès piéton trouvé après plusieurs essais.",false)
  else retry(t,"Délai dépassé.",true) end
  return
 end
 local target=t.target or t.pick
 caption=if t.phase=="prepare" or t.phase=="model" or t.phase=="spawn" then "TAXI / Recherche d’un client / "..KEY..": fin"
  else string.format("TAXI / %s / %.0f m / %.0f s / confort %.0f%% / %s: fin",t.level.name,distance(at,target),t.max-t.time,t.comfort,KEY)
 if t.phase=="prepare" then
  local spawn,head=curb(t)
  if not spawn then pickupFailure(t,"Le client n’a pas trouvé de trottoir libre.");return end
  t.spawn=spawn;t.riderHash=hash(CLIENTS[math.random(#CLIENTS)])
  t.spawnHead=head;t.modelRequested=true
  if not optional("STREAMING::REQUEST_MODEL","u64->",t.riderHash) then pickupFailure(t,"Demande de chargement du client refusée.");return end
  t.phase="model";t.time=0;t.max=12;t.poll=0
  vise.log("[taxi-leonida-service] Préparation du client à "..string.format("%.0f m.",distance(at,t.pick)))
 elseif t.phase=="model" then
  if t.time<t.poll then return end;t.poll=t.time+0.2
  if not n("STREAMING::HAS_MODEL_LOADED","u64->b",t.riderHash) then return end
  if distance(at,t.pick)<PICKUP_MIN_DISTANCE then pickupFailure(t,"Taxi trop proche du point de création : recherche d’un autre client.");return end
  local spawn=t.spawn
  if closest(spawn,8) then pickupFailure(t,"Point de rendez-vous occupé.");return end
  local ok,accepted=optional("VISE::_CREATE_PED","u64,v3,f32->i32",t.riderHash,spawn.x,spawn.y,spawn.z,t.spawnHead)
  if not ok or accepted~=1 then pickupFailure(t,"Demande de création du client refusée.");return end
  t.phase="spawn";t.time=0;t.max=14;t.poll=0
  vise.log("[taxi-leonida-service] Création client acceptée : "..t.riderHash)
 elseif t.phase=="spawn" then
  if t.time<t.poll then return end;t.poll=t.time+0.15
  local rider=closest(t.spawn,3)
  if not rider or rider==p or not alive(rider) or model(rider)~=t.riderHash then return end
  t.rider=rider;t.phase="waiting";t.time=0;t.max=math.max(45,distance(at,t.pick)/9+38);t.hold=0
  optional("ENTITY::SET_ENTITY_VISIBLE","h,b->",rider,true)
  optional("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",rider,255,false)
  n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",rider,true,true)
  optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false
  optional("TASK::TASK_STAND_STILL","h,i32->",rider,math.ceil(t.max*1000))
  if not gps(t.pick) then endShift("Client annulé : impossible d’afficher le rendez-vous.");return end
  brief(t,string.format("%s %d/5 — le client est en place. Suis le GPS. Série : %d.",t.level.name,t.rank,profile.streak))
 elseif t.phase=="waiting" then
  if not alive(t.rider) then pickupFailure(t,"Le client n’est plus au rendez-vous.");return end
  t.hold=if distance(at,t.pick)<=12 and k<1 then t.hold+dt else 0
  if t.hold<0.7 then return end
  t.seat=findSeat(t)
  if t.seat==nil then retry(t,"Aucune place libre.",true);return end
  t.phase="board";t.time=0;t.max=22
  n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.rider,v,18000,t.seat,1,0)
  brief(t,"Client repéré : il monte. Reste à l’arrêt.")
 elseif t.phase=="board" then
  if not alive(t.rider) or k>2.5 or distance(at,t.pick)>19 then retry(t,"Le client n’a pas pu monter.",true);return end
  if seat(v,t.seat)==t.rider then
   t.pickupFailures=0
   t.health=n("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",v)
   routing(t);depart(t,at)
  end
 elseif t.phase=="routing" then
  if not alive(t.rider) or seat(v,t.seat)~=t.rider then retry(t,"Client perdu avant le départ.",true);return end
  depart(t,at)
 elseif t.phase=="ride" then
  if not alive(t.rider) or seat(v,t.seat)~=t.rider then retry(t,"Client perdu en route.",true);return end
  local health=n("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",v)
  if health<=0.12 then endShift("Taxi gravement endommagé.");return end
  if health<t.health-0.007 then t.comfort-=math.min(40,(t.health-health)*125);t.health=health end
  local rawVx,rawVy=n("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",v,-1)
  t.sample=(t.sample or 0)+dt;t.grace=math.max(0,t.grace-dt)
  if t.sample>=0.28 and type(rawVx)=="number" and type(rawVy)=="number" then
   local cur=vector.create(rawVx,rawVy,0)
   if t.lastSample and t.grace<=0 and distance(cur,t.lastSample)/t.sample>(t.rank>=4 and 11 or 15) and k>5 then t.comfort-=t.rank>=4 and 3 or 2;t.grace=1.2 end
   t.lastSample=cur;t.sample=0
  end
  if t.comfort<t.level.minimum then retry(t,"Client mécontent : conduite trop brutale.",true);return end
  local plan=t.dropPlan
  local progress=((at.x-plan.road.x)*math.cos(plan.heading)+(at.y-plan.road.y)*math.sin(plan.heading))/plan.lateral
  t.hold=if distance(at,t.target)<=5 and progress>=0.5 and k<1 then t.hold+dt else 0
  if t.hold<1 then return end
  if t.stage<t.level.stops then
   routing(t);depart(t,at)
   return
  end
  t.phase="exit";t.time=0;t.max=8;gps(nil)
  n("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",t.rider,v,0,ZERO,0,0)
  brief(t,"Destination atteinte. Laisse le client descendre.")
 elseif t.phase=="exit" then
  if not alive(t.rider) or k>2.5 or distance(at,t.target)>16 then retry(t,"Dépose interrompue.",true);return end
  if seat(v,t.seat)~=t.rider and vehicle(t.rider)~=v then pay(t) end
 end
end
local errors=0
vise.on_tick(function(dt)
 if errors>=3 then return end
 local ok,err=pcall(tick,math.clamp(tonumber(dt) or 0,0,0.2))
 if not ok then errors+=1;pcall(endShift);hint("Service interrompu : "..tostring(err)) end
end)
if vise.ui and vise.ui.on_hud and vise.ui.draw_text then
 vise.ui.on_hud(function() if caption then vise.ui.draw_text(28,92,caption,1,0.92,0.53,1) end end)
end
vise.on_unload(function() endShift(nil) end)
vise.log("[taxi-leonida-service] Prêt : "..KEY.." au volant d’un taxi pour prendre ton service.")
