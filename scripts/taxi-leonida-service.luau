-- Taxi Leonida: Service, VISE v0.5.2 / GTA VI 1.0.2.1 / mode histoire.
-- Set to a locale code (for example "fr" or "ja") if your runner reports the wrong language.
local LANGUAGE_OVERRIDE="auto"
-- Optional profile settings. Edit with the game closed.
local CAREER_PROFILE="default" -- "default" or "secondary" (both pay the same GTA wallet)
local TEST_MODE=false -- true: temporary career, no taxi save or wallet writes
local TEST_RANK=0 -- TEST only: 0 = progression, 1-5 = fixed tier, direct first fare
local RESET_CAREER=false -- true: use the service shortcut twice within 4s to confirm
local RESET_ID=1 -- one use per profile and story save; increase for another reset

local VOICE_VOLUME=0.75 -- 0 = mute, 1 = full volume
local DISPATCH_RADIO=true
local N=vise.native
local function readTimer(loader)
 local ok,settings=pcall(loader)
 if ok and type(settings)=="table" and type(settings.difficulty)=="string" then
  local mode=string.lower(settings.difficulty)
  local percent=({easy=120,normal=100,hard=85,expert=70})[mode]
  if mode=="custom" then percent=settings.custom_percent end
  if type(percent)=="number" and percent>=50 and percent<=150 then return percent,mode end
 end
 return 100,"normal (config missing or invalid)"
end
local timerPercent,timerMode=readTimer(function()
 return {difficulty=vise.storage.get("difficulty"),custom_percent=vise.storage.get("custom_percent")}
end)
vise.log(string.format("[taxi] Driving timer: %s (%.1f%%)",timerMode,timerPercent))
local controls={connected=false,label="T"}
-- Poll once per game tick. Keyboard wins simultaneous commands.
function controls.read()
 local input=vise.input
 local connected=input.pad_connected and input.pad_is_down and input.pad_just_pressed
  and input.pad_connected() or false
 if connected~=controls.connected then
  controls.connected=connected
  controls.usePad=connected
 end
 local kind=connected and input.pad_type and input.pad_type()
 local sony=kind=="dualsense" or kind=="dualshock"
 local action
 if input.just_pressed("T") then action="service"
 elseif input.is_down and input.is_down(0x11) then
  if input.just_pressed(0x26) then action="grow"
  elseif input.just_pressed(0x28) then action="shrink"
  elseif input.just_pressed(0x30) then action="reset" end
 end
 if action then controls.usePad=false
 elseif connected and input.pad_is_down(if sony then "L1" else "LB") then
  if input.pad_just_pressed("DPAD_RIGHT") then action="service"
  elseif input.pad_just_pressed("DPAD_UP") then action="grow"
  elseif input.pad_just_pressed("DPAD_DOWN") then action="shrink"
  elseif input.pad_just_pressed("DPAD_LEFT") then action="reset" end
  if action then controls.usePad=true end
 end
 controls.label="T"
 if controls.usePad then
  -- The bundled Noto Sans lacks U+2192. Keep the direction visible in all fonts.
  local shoulder=if sony then "L1" elseif kind=="nintendo" then "L" else "LB"
  controls.label=shoulder.."+->"
 end
 return action
end
local messages={
 ["fr"]={
  tier_local="Quartier",
  tier_city="Ville",
  tier_express="Express",
  tier_multi="Correspondance",
  tier_vip="VIP",
  gps_conflict="GPS taxi : retire ton repère de la carte, puis relance avec {1}.",
  save_loaded="Service fermé : sauvegarde chargée.",
  looking="Recherche d’un client. Le GPS s’affichera quand il sera en place.",
  new_fare="Nouveau contrat automatique.",
  search_dropoff="Client à bord. Recherche d’un arrêt au bord de la route…",
  clear_marker="Client à bord : retire ton repère perso pour afficher la dépose.",
  dropoff_instructions="Client à bord — arrêt {1}/{2}, {3} s. Gare-toi côté trottoir.",
  tech_stop="Service arrêté après deux échecs techniques. Voir vise.log.",
  payment_unconfirmed="Paiement non confirmé par VISE : pas de nouvelle tentative.",
  payment="+${1} au portefeuille (pourboire ${2}) | confort {3}% | {4} courses | total ${5}.",
  story_driver="Assieds-toi au volant du taxi en mode histoire.",
  wanted="Sème d’abord la police : aucun client sous recherche.",
  driver="Monte au volant d’un taxi.",
  vehicle="Taxi non reconnu : prends un Stanier G2 Taxi ou un Sojourn Taxi.",
  rooflight="Panneau taxi non détecté. Essaie un taxi dont le panneau est allumé.",
  missing_bridge="VISE : {1} absent(s). Vérifie vise.log.",
  wallet_unavailable="VISE::_ADD_CASH : lecture du portefeuille refusée. Aucun paiement lancé.",
  no_pickup="Aucune prise en charge routable à proximité. Réessaie dans une zone avec des routes.",
  save_loading="Sauvegarde en cours de chargement.",
  story_started="Mission histoire : service fermé.",
  free_roam="Service disponible uniquement en exploration libre.",
  shift_end="Fin de service.",
  unavailable="Service fermé : chauffeur ou véhicule indisponible.",
  driver_left="Service fermé : taxi quitté.",
  police_lost="Client perdu : police à tes trousses.",
  no_route="Plus de point routable ici. Reprends le service ailleurs.",
  model_failed="Le modèle du client ne s’est pas chargé.",
  spawn_missing="Création acceptée, mais aucun client correspondant détecté.",
  seat_missing="Client détecté, mais il n’a pas rejoint son siège.",
  route_blocked="GPS bloqué par un autre repère.",
  no_curb="Aucun arrêt avec accès piéton trouvé après plusieurs essais.",
  timeout="Délai dépassé.",
  hud_search="TAXI / Recherche d’un client / {1}: fin",
  hud_trip="TAXI / {1} / {2} m / {3} s / confort {4}% / {5}: fin",
  no_sidewalk="Le client n’a pas trouvé de trottoir libre.",
  load_refused="Demande de chargement du client refusée.",
  too_close="Taxi trop proche du point de création : recherche d’un autre client.",
  pickup_occupied="Point de rendez-vous occupé.",
  create_refused="Demande de création du client refusée.",
  pickup_cancelled="Client annulé : impossible d’afficher le rendez-vous.",
  pickup_ready="{1} {2}/5 — le client est en place. Suis le GPS. Série : {3}.",
  npc_gone="Le client n’est plus au rendez-vous.",
  seat_busy="Aucune place libre.",
  boarding="Client repéré : il monte. Reste à l’arrêt.",
  board_failed="Le client n’a pas pu monter.",
  lost_before="Client perdu avant le départ.",
  lost_en_route="Client perdu en route.",
  damage="Taxi gravement endommagé.",
  rough_drive="Client mécontent : conduite trop brutale.",
  arrived="Destination atteinte. Laisse le client descendre.",
  dropoff_interrupted="Dépose interrompue.",
  error="Service interrompu :",
 },
 ["en"]={
  tier_local="Local",
  tier_city="City",
  tier_express="Express",
  tier_multi="Multi-stop",
  tier_vip="VIP",
  gps_conflict="Clear your map marker, then press {1} to restart the taxi service.",
  save_loaded="Service closed: backup loaded.",
  looking="Looking for a passenger. The GPS will appear once they are waiting.",
  new_fare="A new fare will be dispatched automatically.",
  search_dropoff="Passenger aboard. Looking for a curbside stop…",
  clear_marker="Passenger aboard. Clear your map marker to show the drop-off.",
  dropoff_instructions="Passenger aboard — stop {1}/{2}, {3} s. Pull over at the curb.",
  tech_stop="Service stopped after two technical failures. See vise.log.",
  payment_unconfirmed="Payment not confirmed by VISE: no new attempt.",
  payment="+${1} cash (${2} tip) | Comfort {3}% | Fares: {4} | Total: ${5}.",
  story_driver="Sit behind the wheel of the taxi in story mode.",
  wanted="Lose the cops before taking a fare.",
  driver="Get into the driver's seat of a taxi.",
  vehicle="Unsupported vehicle. Drive a Stanier G2 or Sojourn.",
  rooflight="Taxi not detected sign. Try a taxi with a lit sign.",
  missing_bridge="VISE: {1} absent. Check vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: wallet reading refused. No payment initiated.",
  no_pickup="No reachable pickup nearby. Try another area.",
  save_loading="Save loading.",
  story_started="History mission: service closed.",
  free_roam="Service available only for free exploration.",
  shift_end="Taxi shift ended.",
  unavailable="Service closed: driver or vehicle unavailable.",
  driver_left="Service closed: taxi left.",
  police_lost="Lost customer: police on your trail.",
  no_route="No more routable points here. Resume service elsewhere.",
  model_failed="The client's template did not load.",
  spawn_missing="Passenger creation was accepted, but no matching passenger was found.",
  seat_missing="Customer detected, but he has not returned to his seat.",
  route_blocked="GPS blocked by another landmark.",
  no_curb="No stops with pedestrian access found after several tries.",
  timeout="Deadline exceeded.",
  hud_search="TAXI / Looking for a passenger / {1}: stop",
  hud_trip="TAXI / {1} / {2} m / {3} s / Comfort {4}% / {5}: stop",
  no_sidewalk="The customer did not find a free sidewalk.",
  load_refused="Client load request refused.",
  too_close="Taxi too close to the creation point: looking for another customer.",
  pickup_occupied="Busy meeting point.",
  create_refused="Client creation request refused.",
  pickup_cancelled="Pickup cancelled: unable to set the waypoint.",
  pickup_ready="{1} {2}/5 — the passenger is waiting. Follow the GPS. Streak: {3}.",
  npc_gone="The customer is no longer there.",
  seat_busy="No free places.",
  boarding="The passenger is getting in. Stay stopped.",
  board_failed="The passenger couldn't get in.",
  lost_before="Customer lost before departure.",
  lost_en_route="Customer lost on the way.",
  damage="Taxi badly damaged.",
  rough_drive="Passenger unhappy: your driving was too rough.",
  arrived="Destination reached. Let the passenger get out.",
  dropoff_interrupted="Deposit interrupted.",
  error="Service interrupted:",
 },
 ["de"]={
  tier_local="Nahverkehr",
  tier_city="Stadt",
  tier_express="Äußern",
  tier_multi="Mehrere Stopps",
  tier_vip="VIP",
  gps_conflict="Taxi-GPS: Entfernen Sie Ihre Markierung von der Karte und starten Sie dann mit {1} neu.",
  save_loaded="Dienst geschlossen: Backup geladen.",
  looking="Suchen Sie nach einem Kunden. Das GPS wird angezeigt, wenn es an Ort und Stelle ist.",
  new_fare="Neuer automatischer Vertrag.",
  search_dropoff="Kunde an Bord. Auf der Suche nach einer Haltestelle am Straßenrand…",
  clear_marker="Kunde an Bord: Entfernen Sie Ihren persönlichen Marker, um die Abgabe anzuzeigen.",
  dropoff_instructions="Kunde an Bord – Stoppen Sie {1}/{2}, {3} s. Parken Sie am Straßenrand.",
  tech_stop="Der Dienst wurde nach zwei technischen Ausfällen eingestellt. Siehe vise.log.",
  payment_unconfirmed="Zahlung von VISE nicht bestätigt: kein neuer Versuch.",
  payment="+${1} Bargeld (${2} Trinkgeld) | Komfort {3}% | Fahrten: {4} | Gesamt: ${5}.",
  story_driver="Setzen Sie sich im Story-Modus hinter das Steuer des Taxis.",
  wanted="Zuerst die Polizei säen: Es werden keine Kunden ermittelt.",
  driver="Setzen Sie sich ans Steuer eines Taxis.",
  vehicle="Nicht erkanntes Taxi: Nehmen Sie ein Stanier G2-Taxi oder ein Sojourn-Taxi.",
  rooflight="Schild „Taxi nicht erkannt“. Versuchen Sie es mit einem Taxi mit beleuchtetem Schild.",
  missing_bridge="VISE: {1} fehlt. Überprüfen Sie vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: Wallet-Lesung abgelehnt. Keine Zahlung veranlasst.",
  no_pickup="Keine routbare Unterstützung in der Nähe. Versuchen Sie es erneut in einem Gebiet mit Straßen.",
  save_loading="Laden speichern.",
  story_started="Geschichtsmission: Dienst geschlossen.",
  free_roam="Der Service ist nur zur kostenlosen Erkundung verfügbar.",
  shift_end="Ende des Dienstes.",
  unavailable="Service geschlossen: Fahrer oder Fahrzeug nicht verfügbar.",
  driver_left="Service geschlossen: Taxi verlassen.",
  police_lost="Verlorener Kunde: Polizei auf der Spur.",
  no_route="Hier gibt es keine routbaren Punkte mehr. Nehmen Sie den Dienst woanders wieder auf.",
  model_failed="Die Vorlage des Clients wurde nicht geladen.",
  spawn_missing="Erstellung akzeptiert, aber keine passenden Clients gefunden.",
  seat_missing="Der Kunde wurde erkannt, ist jedoch nicht zu seinem Platz zurückgekehrt.",
  route_blocked="GPS wird durch einen anderen Orientierungspunkt blockiert.",
  no_curb="Nach mehreren Versuchen wurden keine Haltestellen mit Fußgängerzugang gefunden.",
  timeout="Frist überschritten.",
  hud_search="TAXI / Suche nach einem Kunden / {1}: Ende",
  hud_trip="TAXI / {1} / {2} m / {3} s / Komfort {4}% / {5}: Ende",
  no_sidewalk="Der Kunde fand keinen freien Gehweg.",
  load_refused="Client-Ladeanforderung abgelehnt.",
  too_close="Taxi zu nah am Erstellungspunkt: Auf der Suche nach einem anderen Kunden.",
  pickup_occupied="Belebter Treffpunkt.",
  create_refused="Anfrage zur Clienterstellung abgelehnt.",
  pickup_cancelled="Der Kunde hat abgesagt: Der Termin konnte nicht angezeigt werden.",
  pickup_ready="{1} {2}/5 — der Fahrgast wartet. Folge dem Navi. Serie: {3}.",
  npc_gone="Der Kunde ist nicht mehr da.",
  seat_busy="Keine freien Plätze.",
  boarding="Der Fahrgast steigt ein. Bleib stehen.",
  board_failed="Der Kunde konnte nicht einsteigen.",
  lost_before="Kunde vor der Abreise verloren.",
  lost_en_route="Der Kunde hat sich unterwegs verlaufen.",
  damage="Taxi schwer beschädigt.",
  rough_drive="Unzufriedener Kunde: Fahrweise zu unruhig.",
  arrived="Ziel erreicht. Lass den Fahrgast aussteigen.",
  dropoff_interrupted="Einzahlung unterbrochen.",
  error="Dienst unterbrochen:",
 },
 ["it"]={
  tier_local="Quartiere",
  tier_city="Città",
  tier_express="Esprimere",
  tier_multi="Più fermate",
  tier_vip="VIP",
  gps_conflict="Taxi GPS: rimuovi il tuo indicatore dalla mappa, quindi riavvia con {1}.",
  save_loaded="Servizio chiuso: backup caricato.",
  looking="Cerca un cliente. Il GPS visualizzerà quando è a posto.",
  new_fare="Nuovo contratto automatico.",
  search_dropoff="Cliente a bordo. Alla ricerca di una sosta sul ciglio della strada...",
  clear_marker="Cliente a bordo: rimuovi il tuo contrassegno personale per visualizzare il luogo di riconsegna.",
  dropoff_instructions="Cliente a bordo — fermata {1}/{2}, {3} s. Parcheggiare sul lato del marciapiede.",
  tech_stop="Il servizio è stato interrotto dopo due guasti tecnici. Vedi vise.log.",
  payment_unconfirmed="Pagamento non confermato da VISE: nessun nuovo tentativo.",
  payment="+${1} in contanti (mancia ${2}) | Comfort {3}% | Corse: {4} | Totale: ${5}.",
  story_driver="Siediti al volante del taxi in modalità Storia.",
  wanted="Semini prima la polizia: nessun cliente indagato.",
  driver="Mettiti al volante di un taxi.",
  vehicle="Taxi non riconosciuto: prendere un Taxi Stanier G2 o un Taxi di soggiorno.",
  rooflight="Segnale taxi non rilevato. Prova un taxi con l'insegna luminosa.",
  missing_bridge="MORSA: {1} assente. Controllare vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: lettura portafoglio rifiutata. Nessun pagamento avviato.",
  no_pickup="Nessun supporto instradabile nelle vicinanze. Riprovare in un'area dotata di strade.",
  save_loading="Salva caricamento.",
  story_started="Missione storica: servizio chiuso.",
  free_roam="Servizio disponibile solo per l'esplorazione libera.",
  shift_end="Fine del servizio.",
  unavailable="Servizio chiuso: autista o veicolo non disponibile.",
  driver_left="Servizio chiuso: taxi partito.",
  police_lost="Cliente smarrito: polizia sulle tue tracce.",
  no_route="Non ci sono più punti percorribili qui. Riprendere il servizio altrove.",
  model_failed="Il modello del client non è stato caricato.",
  spawn_missing="Creazione accettata, ma non è stato rilevato alcun client corrispondente.",
  seat_missing="Cliente rilevato, ma non è tornato al suo posto.",
  route_blocked="GPS bloccato da un altro punto di riferimento.",
  no_curb="Nessuna fermata con accesso pedonale trovata dopo diversi tentativi.",
  timeout="Scadenza superata.",
  hud_search="TAXI / Cerca cliente / {1}: fine",
  hud_trip="TAXI / {1} / {2} m / {3} s / comfort {4}% / {5}: fine",
  no_sidewalk="Il cliente non ha trovato un marciapiede libero.",
  load_refused="Richiesta di caricamento del client rifiutata.",
  too_close="Taxi troppo vicino al punto di creazione: cercasi un altro cliente.",
  pickup_occupied="Punto d'incontro affollato.",
  create_refused="Richiesta di creazione del cliente rifiutata.",
  pickup_cancelled="Cliente cancellato: impossibile visualizzare l'appuntamento.",
  pickup_ready="{1} {2}/5 — il passeggero ti aspetta. Segui il GPS. Serie: {3}.",
  npc_gone="Il cliente non c'è più.",
  seat_busy="Nessun posto libero.",
  boarding="Il passeggero sta salendo. Rimani fermo.",
  board_failed="Il cliente non è riuscito a salire a bordo.",
  lost_before="Cliente perso prima della partenza.",
  lost_en_route="Il cliente si è perso per strada.",
  damage="Taxi gravemente danneggiato.",
  rough_drive="Cliente insoddisfatto: guida troppo brusca.",
  arrived="Destinazione raggiunta. Lascia scendere il passeggero.",
  dropoff_interrupted="Deposito interrotto.",
  error="Servizio interrotto:",
 },
 ["es-ES"]={
  tier_local="Barrio",
  tier_city="Ciudad",
  tier_express="Expresar",
  tier_multi="Varias paradas",
  tier_vip="personaje",
  gps_conflict="GPS para taxi: elimina tu marcador del mapa y luego reinicia con {1}.",
  save_loaded="Servicio cerrado: copia de seguridad cargada.",
  looking="Buscar un cliente. El GPS mostrará cuando esté en su lugar.",
  new_fare="Nuevo contrato automático.",
  search_dropoff="Cliente a bordo. Buscando una parada al costado de la carretera…",
  clear_marker="Cliente a bordo: retire su marcador personal para mostrar la entrega.",
  dropoff_instructions="Pasajero a bordo: parada {1}/{2}, {3} s. Arrímate al bordillo.",
  tech_stop="El servicio se detuvo después de dos fallas técnicas. Consulte vise.log.",
  payment_unconfirmed="Pago no confirmado por VISE: no hay nuevo intento.",
  payment="+${1} en efectivo (${2} de propina) | Comodidad {3}% | Trayectos: {4} | Total: ${5}.",
  story_driver="Siéntate al volante del taxi en modo historia.",
  wanted="Siembra primero a la policía: no hay clientes bajo investigación.",
  driver="Ponte al volante de un taxi.",
  vehicle="Taxi no reconocido: tome un Taxi Stanier G2 o un Taxi Sojourn.",
  rooflight="Señal de taxi no detectado. Pruebe con un taxi con un letrero luminoso.",
  missing_bridge="VISOR: {1} ausente. Consulte vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: lectura de billetera rechazada. No se inició ningún pago.",
  no_pickup="No hay soporte enrutable cerca. Vuelve a intentarlo en una zona con carreteras.",
  save_loading="Guardar cargando.",
  story_started="Misión histórica: servicio cerrado.",
  free_roam="Servicio disponible sólo para exploración gratuita.",
  shift_end="Fin del servicio.",
  unavailable="Servicio cerrado: conductor o vehículo no disponible.",
  driver_left="Servicio cerrado: taxi abandonado.",
  police_lost="Cliente perdido: la policía le sigue la pista.",
  no_route="No más puntos enrutables aquí. Reanudar el servicio en otro lugar.",
  model_failed="La plantilla del cliente no se cargó.",
  spawn_missing="Se aceptó la creación, pero no se detectaron clientes coincidentes.",
  seat_missing="Cliente detectado, pero no ha vuelto a su asiento.",
  route_blocked="GPS bloqueado por otro punto de referencia.",
  no_curb="No se encontraron paradas con acceso peatonal después de varios intentos.",
  timeout="Plazo excedido.",
  hud_search="TAXI / Búsqueda de cliente / {1}: fin",
  hud_trip="TAXI / {1} / {2} m / {3} s / confort {4}% / {5}: final",
  no_sidewalk="El cliente no encontró una acera libre.",
  load_refused="Solicitud de carga del cliente rechazada.",
  too_close="Taxi demasiado cerca del punto de creación: buscando otro cliente.",
  pickup_occupied="Punto de encuentro ocupado.",
  create_refused="Solicitud de creación de cliente rechazada.",
  pickup_cancelled="Cliente cancelado: no se puede mostrar la cita.",
  pickup_ready="{1} {2}/5 — el pasajero te espera. Sigue el GPS. Racha: {3}.",
  npc_gone="El cliente ya no está.",
  seat_busy="No hay plazas libres.",
  boarding="El pasajero está subiendo. No muevas el taxi.",
  board_failed="El cliente no pudo embarcar.",
  lost_before="Cliente perdido antes de la salida.",
  lost_en_route="Cliente perdido en el camino.",
  damage="Taxi muy dañado.",
  rough_drive="Cliente insatisfecho: conducción demasiado brusca.",
  arrived="Has llegado. Deja que el pasajero baje.",
  dropoff_interrupted="Depósito interrumpido.",
  error="Servicio interrumpido:",
 },
 ["pt-BR"]={
  tier_local="Bairro",
  tier_city="Cidade",
  tier_express="Expressar",
  tier_multi="Várias paradas",
  tier_vip="VIP",
  gps_conflict="Taxi GPS: remova seu marcador do mapa e reinicie com {1}.",
  save_loaded="Serviço fechado: backup carregado.",
  looking="Procure um cliente. O GPS será exibido quando estiver no lugar.",
  new_fare="Novo contrato automático.",
  search_dropoff="Cliente a bordo. Procurando uma parada na beira da estrada…",
  clear_marker="Cliente a bordo: remova seu marcador pessoal para exibir a entrega.",
  dropoff_instructions="Cliente a bordo — pare {1}/{2}, {3} s. Estacione na calçada.",
  tech_stop="O serviço foi interrompido após duas falhas técnicas. Veja vise.log.",
  payment_unconfirmed="Pagamento não confirmado pela VISE: nenhuma nova tentativa.",
  payment="+${1} em dinheiro (${2} de gorjeta) | Conforto {3}% | Corridas: {4} | Total: ${5}.",
  story_driver="Sente-se ao volante do táxi no modo história.",
  wanted="Semeie a polícia primeiro: nenhum cliente sob investigação.",
  driver="Pegue o volante de um táxi.",
  vehicle="Táxi não reconhecido: pegue um táxi Stanier G2 ou um táxi Sojourn.",
  rooflight="Sinal de táxi não detectado. Experimente um táxi com uma placa acesa.",
  missing_bridge="TORNO: {1} ausente. Verifique vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: leitura da carteira recusada. Nenhum pagamento iniciado.",
  no_pickup="Nenhum suporte roteável próximo. Tente novamente em uma área com estradas.",
  save_loading="Salvar carregamento.",
  story_started="Missão histórica: serviço encerrado.",
  free_roam="Serviço disponível apenas para exploração gratuita.",
  shift_end="Fim do serviço.",
  unavailable="Serviço encerrado: condutor ou veículo indisponível.",
  driver_left="Serviço encerrado: táxi à esquerda.",
  police_lost="Cliente perdido: polícia em seu encalço.",
  no_route="Não há mais pontos roteáveis ​​aqui. Retome o serviço em outro lugar.",
  model_failed="O modelo do cliente não foi carregado.",
  spawn_missing="Criação aceita, mas nenhum cliente correspondente foi detectado.",
  seat_missing="Cliente detectado, mas não retornou ao seu lugar.",
  route_blocked="GPS bloqueado por outro ponto de referência.",
  no_curb="Não foram encontradas paradas com acesso de pedestres após diversas tentativas.",
  timeout="Prazo excedido.",
  hud_search="TAXI / Procurar um cliente / {1}: fim",
  hud_trip="TÁXI / {1} / {2} m / {3} s / conforto {4}% / {5}: fim",
  no_sidewalk="O cliente não encontrou calçada livre.",
  load_refused="Solicitação de carregamento do cliente recusada.",
  too_close="Táxi muito próximo do ponto de criação: procurando outro cliente.",
  pickup_occupied="Ponto de encontro movimentado.",
  create_refused="Solicitação de criação de cliente recusada.",
  pickup_cancelled="Cliente cancelado: não é possível exibir o compromisso.",
  pickup_ready="{1} {2}/5 — o passageiro está esperando. Siga o GPS. Sequência: {3}.",
  npc_gone="O cliente não está mais lá.",
  seat_busy="Não há vagas gratuitas.",
  boarding="O passageiro está entrando. Mantenha o táxi parado.",
  board_failed="O cliente não conseguiu embarcar.",
  lost_before="Cliente perdido antes da partida.",
  lost_en_route="Cliente perdido no caminho.",
  damage="Táxi bastante danificado.",
  rough_drive="Cliente insatisfeito: direção muito difícil.",
  arrived="Você chegou ao destino. Deixe o passageiro desembarcar.",
  dropoff_interrupted="Depósito interrompido.",
  error="Serviço interrompido:",
 },
 ["pl"]={
  tier_local="Dzielnica",
  tier_city="Miasto",
  tier_express="Wyrazić",
  tier_multi="Kilka przystanków",
  tier_vip="VIP-a",
  gps_conflict="Taxi GPS: usuń swój znacznik z mapy, a następnie uruchom ponownie za pomocą {1}.",
  save_loaded="Usługa zamknięta: załadowano kopię zapasową.",
  looking="Wyszukaj klienta. GPS wyświetli informację, kiedy znajdzie się na swoim miejscu.",
  new_fare="Nowa automatyczna umowa.",
  search_dropoff="Klient na pokładzie. Szukasz przystanku na poboczu drogi…",
  clear_marker="Klient na pokładzie: usuń swój osobisty znacznik, aby wyświetlić informację o wysiadaniu.",
  dropoff_instructions="Klient na pokładzie — przystanek {1}/{2}, {3} s. Parkuj od strony krawężnika.",
  tech_stop="Usługa została zatrzymana po dwóch awariach technicznych. Zobacz imadło.log.",
  payment_unconfirmed="Płatność niepotwierdzona przez VISE: brak nowej próby.",
  payment="+${1} w gotówce (${2} napiwku) | Komfort {3}% | Kursy: {4} | Razem: ${5}.",
  story_driver="Usiądź za kierownicą taksówki w trybie fabularnym.",
  wanted="Najpierw zasiej policję: żadnych klientów objętych dochodzeniem.",
  driver="Zasiądź za kierownicą taksówki.",
  vehicle="Nierozpoznana taksówka: weź taksówkę Stanier G2 lub taksówkę Sojourn.",
  rooflight="Znak nie wykrycia taksówki. Spróbuj taksówki z podświetlonym znakiem.",
  missing_bridge="IMADŁO: brak {1}. Sprawdź vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: Odmowa odczytu portfela. Nie zainicjowano żadnej płatności.",
  no_pickup="Brak obsługi routingu w pobliżu. Spróbuj ponownie na obszarze z drogami.",
  save_loading="Zapisz ładowanie.",
  story_started="Misja historyczna: usługa zamknięta.",
  free_roam="Usługa dostępna wyłącznie w przypadku bezpłatnej eksploracji.",
  shift_end="Koniec usługi.",
  unavailable="Usługa zamknięta: kierowca lub pojazd niedostępny.",
  driver_left="Usługa zamknięta: taksówka odeszła.",
  police_lost="Zagubiony klient: policja na Twoim tropie.",
  no_route="Nie ma już tutaj punktów, które można wyznaczać. Wznów usługę w innym miejscu.",
  model_failed="Szablon klienta nie został załadowany.",
  spawn_missing="Utworzenie zostało zaakceptowane, ale nie wykryto pasujących klientów.",
  seat_missing="Klient został wykryty, ale nie wrócił na swoje miejsce.",
  route_blocked="GPS zablokowany przez inny punkt orientacyjny.",
  no_curb="Po kilku próbach nie znaleziono przystanków z dostępem dla pieszych.",
  timeout="Termin przekroczony.",
  hud_search="TAXI / Szukaj klienta / {1}: koniec",
  hud_trip="TAXI / {1} / {2} m / {3} s / komfort {4}% / {5}: koniec",
  no_sidewalk="Klient nie znalazł wolnego chodnika.",
  load_refused="Żądanie załadowania klienta zostało odrzucone.",
  too_close="Taksówka zbyt blisko miejsca utworzenia: szukam innego klienta.",
  pickup_occupied="Zajęte miejsce spotkań.",
  create_refused="Żądanie utworzenia klienta zostało odrzucone.",
  pickup_cancelled="Klient anulował: nie można wyświetlić spotkania.",
  pickup_ready="{1} {2}/5 — pasażer czeka. Jedź za wskazaniami GPS. Seria: {3}.",
  npc_gone="Klienta już nie ma.",
  seat_busy="Brak wolnych miejsc.",
  boarding="Pasażer wsiada. Nie ruszaj.",
  board_failed="Klient nie mógł wejść na pokład.",
  lost_before="Klient zgubiony przed wyjazdem.",
  lost_en_route="Klient zaginął po drodze.",
  damage="Taksówka poważnie uszkodzona.",
  rough_drive="Niezadowolony klient: zbyt nierówna jazda.",
  arrived="Jesteś na miejscu. Pozwól pasażerowi wysiąść.",
  dropoff_interrupted="Depozyt przerwany.",
  error="Usługa przerwana:",
 },
 ["ru"]={
  tier_local="Район",
  tier_city="Город",
  tier_express="Выражать",
  tier_multi="Несколько остановок",
  tier_vip="VIP",
  gps_conflict="Такси GPS: удалите маркер с карты, затем перезапустите игру с помощью {1}.",
  save_loaded="Служба закрыта: резервная копия загружена.",
  looking="Поиск клиента. GPS отобразится, когда он будет на месте.",
  new_fare="Новый автоматический контракт.",
  search_dropoff="Клиент на борту. Ищем остановку на обочине дороги…",
  clear_marker="Клиент на борту: удалите свой личный маркер, чтобы отобразить место высадки.",
  dropoff_instructions="Клиент на борту — остановки {1}/{2}, {3} с. Припаркуйтесь со стороны обочины.",
  tech_stop="Сервис остановился после двух технических сбоев. См. журнал виза.",
  payment_unconfirmed="Платеж не подтвержден VISE: новых попыток нет.",
  payment="+${1} наличными (${2} чаевых) | Комфорт {3}% | Поездок: {4} | Всего: ${5}.",
  story_driver="Сядьте за руль такси в сюжетном режиме.",
  wanted="Сначала посейте полицию: под следствием нет клиентов.",
  driver="Садитесь за руль такси.",
  vehicle="Неопознанное такси: возьмите такси Stanier G2 или такси Sojourn.",
  rooflight="Знак «Такси не обнаружено». Попробуйте такси с горящим знаком.",
  missing_bridge="ВИЗА: {1} отсутствует. Проверьте виза.лог.",
  wallet_unavailable="VISE::_ADD_CASH: чтение кошелька отклонено. Платеж не инициирован.",
  no_pickup="Никакой маршрутизируемой поддержки поблизости нет. Попробуйте еще раз в районе с дорогами.",
  save_loading="Сохраните загрузку.",
  story_started="История миссии: сервис закрыт.",
  free_roam="Сервис доступен только для бесплатного исследования.",
  shift_end="Конец обслуживания.",
  unavailable="Услуга закрыта: водитель или транспортное средство недоступны.",
  driver_left="Служба закрыта: такси ушло.",
  police_lost="Потерянный клиент: полиция идет по вашему следу.",
  no_route="Здесь больше нет точек маршрутизации. Возобновите обслуживание в другом месте.",
  model_failed="Шаблон клиента не загрузился.",
  spawn_missing="Создание принято, но подходящих клиентов не обнаружено.",
  seat_missing="Клиент обнаружен, но он не вернулся на свое место.",
  route_blocked="GPS заблокирован другим ориентиром.",
  no_curb="После нескольких попыток не найдено остановок с пешеходным доступом.",
  timeout="Срок превышен.",
  hud_search="ТАКСИ / Поиск клиента / {1}: конец",
  hud_trip="ТАКСИ / {1} / {2} м / {3} с / комфорт {4}% / {5}: конец",
  no_sidewalk="Заказчик не нашел свободного тротуара.",
  load_refused="Запрос на загрузку клиента отклонен.",
  too_close="Такси слишком близко к точке создания: ищем другого клиента.",
  pickup_occupied="Оживленное место встречи.",
  create_refused="Запрос на создание клиента отклонен.",
  pickup_cancelled="Клиент отменен: невозможно отобразить встречу.",
  pickup_ready="{1} {2}/5 — пассажир ждёт. Следуйте по GPS. Серия: {3}.",
  npc_gone="Клиента больше нет.",
  seat_busy="Нет свободных мест.",
  boarding="Пассажир садится. Не трогайтесь.",
  board_failed="Клиент не смог подняться на борт.",
  lost_before="Клиент потерян перед отъездом.",
  lost_en_route="Клиент потерялся в пути.",
  damage="Такси сильно повреждено.",
  rough_drive="Недовольный клиент: слишком грубое вождение.",
  arrived="Вы на месте. Дайте пассажиру выйти.",
  dropoff_interrupted="Депозит прерван.",
  error="Служба прервана:",
 },
 ["ko"]={
  tier_local="동네",
  tier_city="도시",
  tier_express="급행",
  tier_multi="다중 경유",
  tier_vip="요일",
  gps_conflict="택시 GPS: 지도에서 마커를 제거한 다음 {1}로 다시 시작하세요.",
  save_loaded="서비스 종료: 백업이 로드되었습니다.",
  looking="고객을 검색합니다. GPS가 제자리에 있으면 표시됩니다.",
  new_fare="새로운 자동 계약.",
  search_dropoff="고객이 탑승 중입니다. 길가에서 정류장을 찾고 있습니다…",
  clear_marker="탑승한 고객: 하차 장소를 표시하려면 개인 마커를 제거하세요.",
  dropoff_instructions="탑승한 고객 — {1}/{2}, {3} s를 중지하세요. 도로변에 주차하세요.",
  tech_stop="두 번의 기술적 장애로 서비스가 중단되었습니다. vise.log를 참조하세요.",
  payment_unconfirmed="VISE에서 결제가 확인되지 않음: 새로운 시도가 없습니다.",
  payment="현금 +${1} (팁 ${2}) | 승차감 {3}% | 운행 {4}회 | 총 ${5}",
  story_driver="스토리 모드에서 택시 운전석에 앉아보세요.",
  wanted="경찰에 먼저 뿌리십시오. 조사중인 고객은 없습니다.",
  driver="택시를 운전해 보세요.",
  vehicle="인식할 수 없는 택시: Stanier G2 택시 또는 Sojourn 택시를 이용하세요.",
  rooflight="택시가 감지되지 않음 표시. 불이 켜진 표지판이 있는 택시를 타보세요.",
  missing_bridge="VISE: {1} 부재. vise.log를 확인하세요.",
  wallet_unavailable="VISE::_ADD_CASH: 지갑 읽기가 거부되었습니다. 결제가 시작되지 않았습니다.",
  no_pickup="근처에 라우팅 가능한 지원이 없습니다. 도로가 있는 지역에서 다시 시도해 보세요.",
  save_loading="로딩을 저장합니다.",
  story_started="역사임무 : 서비스 종료되었습니다.",
  free_roam="무료 탐사에만 서비스가 제공됩니다.",
  shift_end="서비스 종료.",
  unavailable="서비스 종료: 운전기사 또는 차량 이용 불가.",
  driver_left="서비스 종료: 택시가 남았습니다.",
  police_lost="잃어버린 고객: 경찰이 추적 중입니다.",
  no_route="여기에는 더 이상 라우팅 가능한 지점이 없습니다. 다른 곳에서 서비스를 재개합니다.",
  model_failed="클라이언트의 템플릿이 로드되지 않았습니다.",
  spawn_missing="생성이 허용되었지만 일치하는 클라이언트가 감지되지 않았습니다.",
  seat_missing="고객이 감지했지만 자리로 돌아오지 않았습니다.",
  route_blocked="다른 랜드마크에 의해 GPS가 차단되었습니다.",
  no_curb="여러 번 시도한 후에도 보행자 접근이 가능한 정류장이 발견되지 않았습니다.",
  timeout="마감일이 초과되었습니다.",
  hud_search="TAXI / 고객 검색 / {1}: 종료",
  hud_trip="TAXI / {1} / {2} m / {3} s / 컴포트 {4}% / {5}:종료",
  no_sidewalk="고객이 무료 인도를 찾지 못했습니다.",
  load_refused="클라이언트 로드 요청이 거부되었습니다.",
  too_close="택시가 생성 지점에 너무 가까워서 다른 고객을 찾고 있습니다.",
  pickup_occupied="바쁜 만남의 장소.",
  create_refused="클라이언트 생성 요청이 거부되었습니다.",
  pickup_cancelled="고객이 취소했습니다. 약속을 표시할 수 없습니다.",
  pickup_ready="{1} {2}/5 — 승객이 기다리고 있습니다. GPS를 따라가세요. 연속 성공: {3}.",
  npc_gone="고객은 더 이상 존재하지 않습니다.",
  seat_busy="무료 장소가 없습니다.",
  boarding="승객이 탑승 중입니다. 정차 상태로 기다리세요.",
  board_failed="고객이 탑승할 수 없었습니다.",
  lost_before="고객이 출발 전에 분실되었습니다.",
  lost_en_route="고객이 도중에 길을 잃었습니다.",
  damage="택시가 심하게 손상되었습니다.",
  rough_drive="불만족스러운 고객: 너무 거칠게 운전함.",
  arrived="목적지에 도착했습니다. 승객이 내릴 때까지 기다리세요.",
  dropoff_interrupted="입금이 중단되었습니다.",
  error="서비스가 중단되었습니다:",
 },
 ["zh-TW"]={
  tier_local="街區",
  tier_city="城市",
  tier_express="快車",
  tier_multi="多站行程",
  tier_vip="貴賓",
  gps_conflict="計程車 GPS：從地圖上刪除您的標記，然後使用 {1} 重新啟動。",
  save_loaded="服務關閉：備份已載入。",
  looking="尋找客戶。 GPS 就位後將會顯示。",
  new_fare="新的自動合約。",
  search_dropoff="顧客上船。想在路邊停下來…",
  clear_marker="機上乘客：移除您的個人標記以顯示下車地點。",
  dropoff_instructions="乘客上车 — 停靠 {1}/{2}、{3} 路。將車停在路邊。",
  tech_stop="兩次技術故障後服務停止。請參閱 vise.log。",
  payment_unconfirmed="VISE 未確認付款：沒有新的嘗試。",
  payment="現金 +${1}（小費 ${2}）｜舒適度 {3}%｜行程 {4} 單｜累計 ${5}",
  story_driver="在故事模式下坐在計程車的方向盤後面。",
  wanted="先播報警察：沒有客戶受到調查。",
  driver="坐在計程車的方向盤後面。",
  vehicle="無法辨識的計程車：搭乘 Stanier G2 計程車或 Sojourn 計程車。",
  rooflight="未偵測到計程車標誌。嘗試搭乘有發光標誌的計程車。",
  missing_bridge="虎鉗：{1} 不存在。檢查虎鉗日誌。",
  wallet_unavailable="VISE::_ADD_CASH：錢包讀取被拒絕。沒有發起付款。",
  no_pickup="附近沒有可路由的支援。在有道路的區域重試。",
  save_loading="保存載入。",
  story_started="歷史使命：服務關閉。",
  free_roam="服務僅適用於免費探索。",
  shift_end="服務結束。",
  unavailable="服務關閉：司機或車輛不可用。",
  driver_left="服務關閉：計程車離開。",
  police_lost="失去的顧客：警察正在追蹤你。",
  no_route="這裡不再有可路由點。在其他地方恢復服務。",
  model_failed="客戶端的模板未載入。",
  spawn_missing="建立已接受，但未偵測到符合的客戶端。",
  seat_missing="顧客發現了，但他還沒回到座位上。",
  route_blocked="GPS 被另一個地標遮住。",
  no_curb="多次嘗試後均未找到設有行人通道的車站。",
  timeout="超過截止日期。",
  hud_search="計程車/尋找顧客/{1}：結束",
  hud_trip="TAXI / {1} / {2} m / {3} s / 舒適型 {4}% / {5}: 結束",
  no_sidewalk="顧客沒有找到空閒的人行道。",
  load_refused="客戶端載入請求被拒絕。",
  too_close="計程車距離創建點太近：尋找另一位客戶。",
  pickup_occupied="繁忙的集合點。",
  create_refused="客戶端創建請求被拒絕。",
  pickup_cancelled="客戶取消：無法顯示預約。",
  pickup_ready="{1} {2}/5：乘客正在等候。請跟隨導航。連勝：{3}。",
  npc_gone="顧客已經不在了。",
  seat_busy="沒有免費的地方。",
  boarding="乘客正在上車，請保持停車。",
  board_failed="該名乘客無法登機。",
  lost_before="客戶在出發前丟失。",
  lost_en_route="顧客在途中迷路了。",
  damage="計程車嚴重受損。",
  rough_drive="顧客不滿意：駕駛太粗暴。",
  arrived="已抵達目的地，請等乘客下車。",
  dropoff_interrupted="存款中斷。",
  error="服務中斷：",
 },
 ["ja"]={
  tier_local="近距離",
  tier_city="市内",
  tier_express="急行",
  tier_multi="複数停車",
  tier_vip="VIP",
  gps_conflict="タクシー GPS: マップからマーカーを削除し、{1} から再開します。",
  save_loaded="サービスが終了しました: バックアップが読み込まれました。",
  looking="顧客を検索します。 GPS を設置すると、GPS が表示されます。",
  new_fare="新規自動契約。",
  search_dropoff="お客様が乗船中。道端で停まるところを探しています…",
  clear_marker="ご乗車のお客様: 個人マーカーを外して降車場所を表示します。",
  dropoff_instructions="お客様が乗車中 — {1}/{2}、{3} を停止します。縁石側に駐車してください。",
  tech_stop="2 回の技術的障害の後、サービスが停止されました。 vise.log を参照してください。",
  payment_unconfirmed="VISE によって支払いが確認されていません: 新たな試みはありません。",
  payment="現金 +${1}（チップ ${2}）｜快適度 {3}%｜乗車回数 {4}｜合計 ${5}",
  story_driver="ストーリー モードでタクシーのハンドルに座ります。",
  wanted="まず警察に通報してください。捜査中のクライアントはいません。",
  driver="タクシーのハンドルを握ります。",
  vehicle="認識されていないタクシー: スタニア G2 タクシーまたは滞在タクシーをご利用ください。",
  rooflight="タクシー未検出の標識。標識が点灯しているタクシーに乗ってみましょう。",
  missing_bridge="VISE: {1} がありません。 vise.log を確認してください。",
  wallet_unavailable="VISE::_ADD_CASH: ウォレットの読み取りが拒否されました。支払いは開始されません。",
  no_pickup="近くにルーティング可能なサポートがありません。道路のある場所でもう一度お試しください。",
  save_loading="ロードを保存します。",
  story_started="歴史ミッション: サービスは終了しました。",
  free_roam="無料探査のみでご利用いただけるサービスです。",
  shift_end="サービス終了。",
  unavailable="サービス終了: ドライバーまたは車両が利用できません。",
  driver_left="サービス終了: タクシーは出発しました。",
  police_lost="行方不明の顧客: 警察が追跡中です。",
  no_route="ここにはもうルーティング可能なポイントはありません。他の場所でサービスを再開します。",
  model_failed="クライアントのテンプレートが読み込まれませんでした。",
  spawn_missing="作成は受け入れられましたが、一致するクライアントが検出されませんでした。",
  seat_missing="顧客は検知しましたが、席に戻っていません。",
  route_blocked="GPS が別のランドマークによってブロックされています。",
  no_curb="何度か試してみましたが、歩行者専用の停留所が見つかりませんでした。",
  timeout="期限を過ぎました。",
  hud_search="TAXI / お客様を探す / {1}: 終了",
  hud_trip="TAXI / {1} / {2} m / {3} s / 快適 {4}% / {5}: 終了",
  no_sidewalk="お客様は無料の歩道を見つけられませんでした。",
  load_refused="クライアントのロード要求が拒否されました。",
  too_close="タクシーが作成ポイントに近づきすぎます: 別の顧客を探しています。",
  pickup_occupied="忙しい待ち合わせ場所。",
  create_refused="クライアント作成リクエストが拒否されました。",
  pickup_cancelled="顧客がキャンセルしました: 予定を表示できません。",
  pickup_ready="{1} {2}/5：乗客が待っています。GPSに従ってください。連続成功：{3}。",
  npc_gone="顧客はもういません。",
  seat_busy="無料の場所はありません。",
  boarding="乗客が乗り込みます。停車したまま待ってください。",
  board_failed="お客様は乗車できませんでした。",
  lost_before="出発前にお客様が紛失しました。",
  lost_en_route="お客様が途中で道に迷ってしまった。",
  damage="タクシーが大破。",
  rough_drive="顧客の不満: 運転が荒すぎる。",
  arrived="目的地に到着しました。乗客が降りるまで待ってください。",
  dropoff_interrupted="入金が中断されました。",
  error="サービスが中断されました:",
 },
 ["zh-CN"]={
  tier_local="街区",
  tier_city="城市",
  tier_express="快车",
  tier_multi="多站行程",
  tier_vip="贵宾",
  gps_conflict="出租车 GPS：从地图上删除您的标记，然后使用 {1} 重新启动。",
  save_loaded="服务关闭：备份已加载。",
  looking="寻找客户。 GPS 就位后将会显示。",
  new_fare="新的自动合约。",
  search_dropoff="顾客上船。想在路边停下来……",
  clear_marker="机上乘客：移除您的个人标记以显示下车地点。",
  dropoff_instructions="乘客上车 — 停靠 {1}/{2}、{3} 路。将车停在路边。",
  tech_stop="两次技术故障后服务停止。请参阅 vise.log。",
  payment_unconfirmed="VISE 未确认付款：没有新的尝试。",
  payment="现金 +${1}（小费 ${2}）｜舒适度 {3}%｜行程 {4} 单｜累计 ${5}",
  story_driver="在故事模式下坐在出租车的方向盘后面。",
  wanted="先播报警察：没有客户受到调查。",
  driver="坐在出租车的方向盘后面。",
  vehicle="无法识别的出租车：乘坐 Stanier G2 出租车或 Sojourn 出租车。",
  rooflight="未检测到出租车标志。尝试乘坐带有发光标志的出租车。",
  missing_bridge="虎钳：{1} 不存在。检查虎钳日志。",
  wallet_unavailable="VISE::_ADD_CASH：钱包读取被拒绝。没有发起付款。",
  no_pickup="附近没有可路由的支持。在有道路的区域重试。",
  save_loading="保存加载。",
  story_started="历史使命：服务关闭。",
  free_roam="服务仅适用于免费探索。",
  shift_end="服务结束。",
  unavailable="服务关闭：司机或车辆不可用。",
  driver_left="服务关闭：出租车离开。",
  police_lost="失去的顾客：警察正在追踪你。",
  no_route="这里不再有可路由点。在其他地方恢复服务。",
  model_failed="客户端的模板未加载。",
  spawn_missing="创建已接受，但未检测到匹配的客户端。",
  seat_missing="顾客发现了，但他还没有回到座位上。",
  route_blocked="GPS 被另一个地标遮挡。",
  no_curb="多次尝试后均未找到设有行人通道的车站。",
  timeout="超过截止日期。",
  hud_search="出租车/寻找顾客/{1}：结束",
  hud_trip="TAXI / {1} / {2} m / {3} s / 舒适型 {4}% / {5}: 结束",
  no_sidewalk="顾客没有找到空闲的人行道。",
  load_refused="客户端加载请求被拒绝。",
  too_close="出租车距离创建点太近：寻找另一位客户。",
  pickup_occupied="繁忙的集合点。",
  create_refused="客户端创建请求被拒绝。",
  pickup_cancelled="客户取消：无法显示预约。",
  pickup_ready="{1} {2}/5：乘客正在等候。请跟随导航。连胜：{3}。",
  npc_gone="顾客已经不在了。",
  seat_busy="没有免费的地方。",
  boarding="乘客正在上车，请保持停车。",
  board_failed="该乘客无法登机。",
  lost_before="客户在出发前丢失。",
  lost_en_route="顾客在途中迷路了。",
  damage="出租车严重受损。",
  rough_drive="顾客不满意：驾驶太粗暴。",
  arrived="已抵达目的地，请等乘客下车。",
  dropoff_interrupted="存款中断。",
  error="服务中断：",
 },
 ["es-MX"]={
  tier_local="Colonia",
  tier_city="Ciudad",
  tier_express="Expresar",
  tier_multi="Varias paradas",
  tier_vip="personaje",
  gps_conflict="GPS para taxi: elimina tu marcador del mapa y luego reinicia con {1}.",
  save_loaded="Servicio cerrado: copia de seguridad cargada.",
  looking="Buscar un cliente. El GPS mostrará cuando esté en su lugar.",
  new_fare="Nuevo contrato automático.",
  search_dropoff="Cliente a bordo. Buscando una parada al costado de la carretera…",
  clear_marker="Cliente a bordo: retire su marcador personal para mostrar la entrega.",
  dropoff_instructions="Pasajero a bordo: parada {1}/{2}, {3} s. Oríllate junto a la banqueta.",
  tech_stop="El servicio se detuvo después de dos fallas técnicas. Consulte vise.log.",
  payment_unconfirmed="Pago no confirmado por VISE: no hay nuevo intento.",
  payment="+${1} en efectivo (${2} de propina) | Comodidad {3}% | Viajes: {4} | Total: ${5}.",
  story_driver="Siéntate al volante del taxi en modo historia.",
  wanted="Siembra primero a la policía: no hay clientes bajo investigación.",
  driver="Ponte al volante de un taxi.",
  vehicle="Taxi no reconocido: tome un Taxi Stanier G2 o un Taxi Sojourn.",
  rooflight="Señal de taxi no detectado. Pruebe con un taxi con un letrero luminoso.",
  missing_bridge="VISOR: {1} ausente. Consulte vise.log.",
  wallet_unavailable="VISE::_ADD_CASH: lectura de billetera rechazada. No se inició ningún pago.",
  no_pickup="No hay soporte enrutable cerca. Vuelve a intentarlo en una zona con carreteras.",
  save_loading="Guardar cargando.",
  story_started="Misión histórica: servicio cerrado.",
  free_roam="Servicio disponible sólo para exploración gratuita.",
  shift_end="Fin del servicio.",
  unavailable="Servicio cerrado: conductor o vehículo no disponible.",
  driver_left="Servicio cerrado: taxi abandonado.",
  police_lost="Cliente perdido: la policía le sigue la pista.",
  no_route="No más puntos enrutables aquí. Reanudar el servicio en otro lugar.",
  model_failed="La plantilla del cliente no se cargó.",
  spawn_missing="Se aceptó la creación, pero no se detectaron clientes coincidentes.",
  seat_missing="Cliente detectado, pero no ha vuelto a su asiento.",
  route_blocked="GPS bloqueado por otro punto de referencia.",
  no_curb="No se encontraron paradas con acceso peatonal después de varios intentos.",
  timeout="Plazo excedido.",
  hud_search="TAXI / Búsqueda de cliente / {1}: fin",
  hud_trip="TAXI / {1} / {2} m / {3} s / confort {4}% / {5}: final",
  no_sidewalk="El cliente no encontró una acera libre.",
  load_refused="Solicitud de carga del cliente rechazada.",
  too_close="Taxi demasiado cerca del punto de creación: buscando otro cliente.",
  pickup_occupied="Punto de encuentro ocupado.",
  create_refused="Solicitud de creación de cliente rechazada.",
  pickup_cancelled="Cliente cancelado: no se puede mostrar la cita.",
  pickup_ready="{1} {2}/5 — el pasajero te espera. Sigue el GPS. Racha: {3}.",
  npc_gone="El cliente ya no está.",
  seat_busy="No hay plazas libres.",
  boarding="El pasajero está subiendo. No muevas el taxi.",
  board_failed="El cliente no pudo embarcar.",
  lost_before="Cliente perdido antes de la salida.",
  lost_en_route="Cliente perdido en el camino.",
  damage="Taxi muy dañado.",
  rough_drive="Cliente insatisfecho: conducción demasiado brusca.",
  arrived="Llegaste a tu destino. Deja que el pasajero se baje.",
  dropoff_interrupted="Depósito interrumpido.",
  error="Servicio interrumpido:",
 },
}
-- LOCALIZATION::GET_CURRENT_LANGUAGE is present in build 1.0.2.1.
-- Language IDs follow the Rockstar convention; runners can override them above.
local gameLocales={[0]="en","fr","de","it","es-ES","pt-BR","pl","ru","ko","zh-TW","ja","es-MX","zh-CN"}
-- GTA VI may return a signed JOAAT of a language code rather than an ordinal.
local languageHashes={
 [0x08659ED8]="en", -- en
 [0xAA176149]="fr", -- fr
 [0x64CB58DA]="de", -- de
 [0x16E0B732]="it", -- it
 [0xC15B10C4]="es-ES", -- es
 [0xBCC4F740]="pt-BR", -- pt
 [0x0FFE1DB5]="pl", -- pl
 [0xCF079985]="ru", -- ru
 [0x05EB1317]="ko", -- ko
 [0xFD3F6CF4]="zh-TW", -- zh
 [0x8CC421EB]="ja", -- ja
 [0x56C83288]="es-MX", -- mx
 [0xB5127A83]="zh-CN", -- cn
 [0x1958C412]="pt-BR", -- br
 [0xB2336BC5]="ko", -- kr
 [0x463114E2]="ja", -- jp
 [0xF35F5FE4]="zh-TW", -- tw
 [0xB45136C5]="zh-CN", -- zh-hans
 [0x1A5A82DA]="zh-TW", -- zh-hant
 [0x4500CA9A]="es-ES", -- es-es
 [0x11A1FBA3]="es-ES", -- es_es
 [0x52EACA56]="es-ES", -- eses
 [0x6FCDF60B]="pt-BR", -- pt-br
 [0xCEFFB43A]="pt-BR", -- pt_br
 [0xB93530C9]="pt-BR", -- ptbr
 [0xC74B7D3D]="zh-TW", -- zh-tw
 [0x61196A8B]="zh-TW", -- zh_tw
 [0x82CEA829]="zh-TW", -- zhtw
 [0xA39448F0]="es-MX", -- es-mx
 [0x5A7F0530]="es-MX", -- es_mx
 [0xB1BAA510]="es-MX", -- esmx
 [0x137FA7AC]="zh-CN", -- zh-cn
 [0x5E7ECB4C]="zh-CN", -- zh_cn
 [0x3BB73FF4]="zh-CN", -- zhcn
}
local numericFormats={
 dropoff_instructions={"%d","%d","%.0f"},
 payment={"%d","%d","%.0f","%d","%d"},
 hud_trip={"%s","%.0f","%.0f","%.0f","%s"},
 pickup_ready={"%s","%d","%d"},
}
local activeLocale=nil
local languageTimer=0
local languageNative="LOCALIZATION::GET_CURRENT_LANGUAGE"
local function refreshLanguage(dt)
 languageTimer-=dt
 if languageTimer>0 then return end
 languageTimer=2
 local chosen=messages[LANGUAGE_OVERRIDE] and LANGUAGE_OVERRIDE or "en"
 local detail=""
 if LANGUAGE_OVERRIDE=="auto" then
  local ok,id=pcall(function()
   if N.resolve and not N.resolve(languageNative) then return nil end
   return N.call(languageNative,"->i32")
  end)
  if ok and type(id)=="number" then chosen=gameLocales[id] or languageHashes[id % 4294967296] or "en";detail=" (game ID "..tostring(id)..")" end
 end
 if chosen~=activeLocale then
  activeLocale=chosen
  vise.log("[taxi-leonida-service] Language: "..chosen..detail)
 end
end
local function tr(key,...)
 local value=messages[activeLocale or "en"][key] or messages.en[key]
 if select("#",...)==0 then return value end
 local args={...}
 local spec=numericFormats[key]
 return (value:gsub("{(%d+)}",function(index)
  local i=tonumber(index)
  return if spec then string.format(spec[i],args[i]) else tostring(args[i])
 end))
end

local REQUIRE_TAXI_LIGHT=false -- true : exige que le jeu signale le panneau taxi allumé
local PICKUP_MIN_DISTANCE=100 -- laisse de la distance entre le taxi et le client à la création
local WALLET,ROOFLIGHT=0x96F2DE61,0x5D24F2B3
local validProfile=CAREER_PROFILE=="default" or CAREER_PROFILE=="secondary"
local SAVE=if CAREER_PROFILE=="secondary" then "Taxi Leonida Secondary v1" else "Taxi Leonida Service v1"
local badge=if TEST_MODE then "TEST" elseif CAREER_PROFILE=="secondary" then "TAXI 2" else "TAXI"
local resetPending,resetTime=false,0
local resetEnabled=RESET_CAREER==true and not TEST_MODE
local ZERO=string.rep("\0",16)
local modes={
 {at=0,name="tier_local",pickup=180,leg=420,stops=1,pace=10,grace=52,minimum=42,base=35},
 {at=2,name="tier_city",pickup=240,leg=650,stops=1,pace=12,grace=46,minimum=53,base=65},
 {at=5,name="tier_express",pickup=300,leg=880,stops=1,pace=15,grace=37,minimum=60,base=105},
 {at=9,name="tier_multi",pickup=340,leg=800,stops=2,pace=15,grace=35,minimum=66,base=155},
 {at=14,name="tier_vip",pickup=400,leg=1000,stops=2,pace=17,grace=30,minimum=74,base=220},
}
local CLIENTS={"a_m_o_aa_tourist_mixed_mixed_high_00","a_f_o_aa_tourist_mixed_mixed_high_00","a_m_o_aa_retireebeachlocal_casual_mixed_mid_00","a_f_o_aa_retireebeachlocal_casual_mixed_mid_00"}
local function n(name,sig,...) return N.call(name,sig,...) end
local function optional(...) return pcall(n,...) end
local function valid(h) return h and N.handle_valid(h) end
local function exists(h) return valid(h) and n("ENTITY::DOES_ENTITY_EXIST","h->b",h) end
local function alive(h) return exists(h) and not n("ENTITY::IS_ENTITY_DEAD","h->b",h) end
local function xyz(x,y,z) return {x=x,y=y,z=z} end
local function pos(h)
 local x,y,z=n("ENTITY::GET_ENTITY_COORDS","h,b->v3",h,true)
 if type(x)=="number" and type(y)=="number" and type(z)=="number" and math.abs(x)<32768 and math.abs(y)<32768 and math.abs(z)<2700 then return xyz(x,y,z) end
end
local function distance(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2+(a.z-b.z)^2) end
local function model(h) return string.upper(tostring(n("ENTITY::GET_ENTITY_MODEL","h->u64",h))) end
local function hash(s) return string.upper(vise.mm3_64(s)) end
local function vehicle(p) return n("0xE5D157829F6B52FE","h,b->h",p,false) end
local function seat(v,i) return n("0x8F49AC9944BF22DD","h,i32->h",v,i) end
local function speed(h) return math.max(0,n("ENTITY::GET_ENTITY_SPEED","h->f32",h) or 0) end
local function wanted(p) return n("PLAYER::GET_PLAYER_WANTED_LEVEL","h->i32",p) end
local hudAge,flash,flashTime,lastDisplay,lastNotice=10,nil,0,nil,nil
local function hint(text)
 vise.log("[taxi-leonida-service] "..text)
 flash=text;flashTime=4;lastNotice=nil
end
local objId,ownWaypoint=0,nil
local function objective(text)
 if objId~=0 then optional("VISE::_CLEAR_OBJECTIVE","u32->b",objId); objId=0 end
 if not text then return end
 if #text>255 then
  local j=251;while j>1 and text:byte(j)>=128 and text:byte(j)<192 do j-=1 end
  text=text:sub(1,j-1).."..."
 end
 local b=buffer.create(#text+1); buffer.writestring(b,0,text)
 local ok,id=optional("VISE::_SHOW_OBJECTIVE","buf,i32->u32",b,0)
 if ok and type(id)=="number" then objId=id end
end
-- 1.7.1: never write the player's waypoint, including on unload.
local Dispatch={}
local nav={}
function nav.move(at)
 if not ownWaypoint then return false end
 local ok,moved=optional("MAP::SET_BLIP_COORDS","i32,v3->b",ownWaypoint,at.x,at.y,at.z)
 if ok and moved then nav.delay=.25;nav.pending=true;return true end
 return false
end
function nav.watch(dt)
 if not ownWaypoint then return end
 nav.delay-=dt;if nav.delay>0 then return end
 nav.delay=.8
 local checked,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
 if not checked or active~=false then return end
 local ok,found=optional("PATH::GET_GPS_BLIP_ROUTE_FOUND","->b")
 if not nav.pending and (not ok or found~=false) then return end
 local sent=optional("MAP::_PLAYER_ADD_ROUTE_TO_BLIP","i32,i32->",0,ownWaypoint)
 nav.pending=not sent;nav.delay=2.5
 if nav.count<2 then vise.log("[taxi] route refresh marker="..ownWaypoint.." sent="..tostring(sent));nav.count+=1 end
end
local function gps(at,pickup)
 if ownWaypoint then
  local b=buffer.create(8);buffer.writei32(b,0,ownWaypoint)
  if not optional("MAP::REMOVE_BLIP","buf->",b) then vise.log("[taxi] marker cleanup unavailable");return false end
  ownWaypoint=nil
 end
 if not at then return true end
 local ok,id=optional("MAP::BLIP_ADD_FOR_COORDS","u32,v3->i32",0x1857A152,at.x,at.y,at.z)
 if not ok or type(id)~="number" or id<=0 or id>2147483647 then vise.log("[taxi] no objective marker");return false end
 ownWaypoint=id;nav.count=0;nav.delay=.35
 local tint,applied=optional("MAP::_BLIP_OVERRIDE_COLOUR","i32,b,u32->b",id,true,if pickup then 0x96085F9C else 0x41DD2EAF)
 if not tint or not applied then vise.log("[taxi] default marker colour") end
 local checked,active=optional("MAP::IS_WAYPOINT_ACTIVE","->b")
 local route=checked and active==false and optional("MAP::_PLAYER_ADD_ROUTE_TO_BLIP","i32,i32->",0,id)
 nav.pending=not route
 vise.log(string.format("[taxi] 1.7.2 marker=%d pickup=%s routeRequested=%s",id,tostring(pickup==true),tostring(route)))
 return true
end
























local copy={
 ["en"]={"Local", "Executive", "Senior", "Collector", "Photographer", "Critic", "Student", "Surgeon", "Musician", "Celebrity", "Comfort", "Time used", "No damage", "Stop", "Smooth ride", "Shift report", "Fares", "Riders", "Perfect", "Best streak", "Earnings", "Career", "Tip", "Level", "Not saved", "Target", "Personal best", "Failed", "Top fare"},
 ["fr"]={"Habitué", "Cadre", "Retraité", "Collectionneur", "Photographe", "Critique", "Étudiant", "Chirurgien", "Musicien", "Célébrité", "Confort", "Temps utilisé", "Sans dégâts", "Arrêt", "Sans à-coup", "Bilan du service", "Courses", "Clients", "Parfaites", "Série record", "Gains", "Carrière", "Pourboire", "Niveau", "Non enregistré", "Objectif", "Record", "Échecs", "Meilleure course"},
 ["de"]={"Stammgast", "Manager", "Rentner", "Sammler", "Fotograf", "Kritiker", "Student", "Chirurg", "Musiker", "Promi", "Komfort", "Zeit genutzt", "Kein Schaden", "Halt", "Sanft fahren", "Schichtbilanz", "Fahrten", "Fahrgäste", "Perfekt", "Beste Serie", "Verdienst", "Karriere", "Trinkgeld", "Stufe", "Nicht gespeichert", "Ziel", "Rekord", "Fehler", "Beste Fahrt"},
 ["it"]={"Abituale", "Dirigente", "Anziano", "Collezionista", "Fotografo", "Critico", "Studente", "Chirurgo", "Musicista", "Celebrità", "Comfort", "Tempo usato", "Nessun danno", "Sosta", "Guida dolce", "Fine turno", "Corse", "Clienti", "Perfette", "Serie record", "Incasso", "Carriera", "Mancia", "Livello", "Non salvato", "Obiettivo", "Record", "Fallite", "Miglior corsa"},
 ["es-ES"]={"Habitual", "Ejecutivo", "Jubilado", "Coleccionista", "Fotógrafo", "Crítico", "Estudiante", "Cirujano", "Músico", "Celebridad", "Confort", "Tiempo usado", "Sin daños", "Parada", "Sin tirones", "Fin de turno", "Viajes", "Clientes", "Perfectos", "Mejor racha", "Ingresos", "Carrera", "Propina", "Nivel", "Sin guardar", "Meta", "Récord", "Fallos", "Mejor viaje"},
 ["pt-BR"]={"Freguês", "Executivo", "Idoso", "Colecionador", "Fotógrafo", "Crítico", "Estudante", "Cirurgião", "Músico", "Celebridade", "Conforto", "Tempo usado", "Sem danos", "Parada", "Sem trancos", "Fim do turno", "Corridas", "Clientes", "Perfeitas", "Melhor série", "Ganhos", "Carreira", "Gorjeta", "Nível", "Não salvo", "Meta", "Recorde", "Falhas", "Melhor corrida"},
 ["pl"]={"Stały klient", "Dyrektor", "Senior", "Kolekcjoner", "Fotograf", "Krytyk", "Student", "Chirurg", "Muzyk", "Gwiazda", "Komfort", "Czas użyty", "Bez szkód", "Postój", "Płynna jazda", "Koniec zmiany", "Kursy", "Klienci", "Idealne", "Najl. seria", "Zarobki", "Kariera", "Napiwek", "Poziom", "Nie zapisano", "Cel", "Rekord", "Błędy", "Najl. kurs"},
 ["ru"]={"Завсегдатай", "Бизнесмен", "Пенсионер", "Коллекционер", "Фотограф", "Критик", "Студент", "Хирург", "Музыкант", "Звезда", "Комфорт", "Время", "Без урона", "Стоп", "Без рывков", "Итоги смены", "Поездки", "Пассажиры", "Идеально", "Лучшая серия", "Доход", "Карьера", "Чаевые", "Уровень", "Не сохранено", "Цель", "Рекорд", "Срывы", "Лучший рейс"},
 ["ko"]={"단골", "임원", "어르신", "수집가", "사진가", "평론가", "학생", "외과의", "음악가", "유명인", "승차감", "사용 시간", "무손상", "정차", "부드러운 운전", "근무 결과", "운행", "승객", "완벽", "최고 연속", "수입", "경력", "팁", "레벨", "저장 안 됨", "목표", "신기록", "실패", "최고 운임"},
 ["zh-TW"]={"熟客", "主管", "長者", "收藏家", "攝影師", "評論家", "學生", "外科醫生", "音樂家", "名人", "舒適度", "耗時", "無損傷", "停車", "平穩駕駛", "當班總結", "行程", "乘客", "完美", "最高連勝", "收入", "生涯", "小費", "等級", "未儲存", "目標", "紀錄", "失敗", "最高車資"},
 ["ja"]={"常連", "重役", "シニア", "収集家", "写真家", "評論家", "学生", "外科医", "音楽家", "有名人", "快適度", "経過時間", "無傷", "停車", "滑らかな運転", "勤務結果", "乗車回数", "乗客", "完璧", "最高連続", "収入", "キャリア", "チップ", "レベル", "未保存", "目標", "記録", "失敗", "最高運賃"},
 ["zh-CN"]={"熟客", "高管", "老人", "收藏家", "摄影师", "评论家", "学生", "外科医生", "音乐家", "名人", "舒适度", "耗时", "无损伤", "停车", "平稳驾驶", "当班总结", "行程", "乘客", "完美", "最高连胜", "收入", "生涯", "小费", "等级", "未保存", "目标", "纪录", "失败", "最高车费"},
 ["es-MX"]={"Habitual", "Ejecutivo", "Jubilado", "Coleccionista", "Fotógrafo", "Crítico", "Estudiante", "Cirujano", "Músico", "Celebridad", "Comodidad", "Tiempo usado", "Sin daños", "Parada", "Sin tirones", "Fin de turno", "Viajes", "Clientes", "Perfectos", "Mejor racha", "Ingresos", "Carrera", "Propina", "Nivel", "Sin guardar", "Meta", "Récord", "Fallos", "Mejor viaje"},
}
local function words() return copy[activeLocale] or copy.en end
local fields={"done","streak","earned","best","xp","stars","reviews","meters","perfect","peak","tips","riders","failed","last"}
local function decode(data)
 local p={}
 for _,key in ipairs(fields) do p[key]=0 end
 if data==nil or data=="" then return p end
 if type(data)~="string" or #data>256 then return nil end
 local legacy=data:match("^%d+,%d+,%d+,%d+$")
 if not legacy then
  if data:sub(1,3)~="C2:" then return nil end
  data=data:sub(4)
 end
 local i=0
 for x in (data..","):gmatch("(.-),") do
  i+=1
  if not fields[i] or not x:match("^%d+$") or tonumber(x)>1e12 then return nil end
  p[fields[i]]=tonumber(x)
 end
 if legacy then
  p.xp=math.min(100000,p.done*100);p.peak=p.streak;p.riders=p.done
 elseif i~=#fields or p.last>10 or p.stars>5*p.reviews or p.stars<p.reviews then return nil end
 return p
end
local function encode(p)
 local out={}
 for i,key in ipairs(fields) do out[i]=string.format("%.0f",p[key]) end
 return "C2:"..table.concat(out,",")
end
local generation,profile=nil,decode(nil)
local session,report,dirty=nil,nil,false
local function save()
 if TEST_MODE then return end
 dirty=true
 if generation and vise.gameui and vise.gameui.save_set then
  local ok,result=pcall(vise.gameui.save_set,SAVE,generation,encode(profile))
  dirty=not ok or result~=true
 end
 if dirty then vise.log("[taxi] Career not saved. Cash will not be replayed.") end
end
local function threshold(lv) local i=lv-1;return 100*i+6*i*(i-1) end
local function level(xp)
 local lv=1
 while lv<50 and xp>=threshold(lv+1) do lv+=1 end
 return lv
end
local function multiplier(n)
 return if n>=20 then 3 elseif n>=15 then 2.5 elseif n>=10 then 2 elseif n>=5 then 1.5 elseif n>=3 then 1.2 else 1
end
local function rating(p)
 return if p.reviews==0 then "--/5" else string.format("%.2f/5",p.stars/p.reviews)
end
-- Each condition is a soft tip objective, independent of the compulsory timer.
-- Comfort floor, time budget %, final curb tolerance, clean body, smooth, extra tip.
local goals={
 {88,0,0,false,false,12},{0,65,0,false,false,32},{97,0,0,false,true,35},
 {0,0,0,true,false,24},{0,0,2,false,false,28},{100,0,0,false,false,39},
 {0,85,0,false,false,18},{0,75,0,true,false,42},{0,0,0,false,true,26},{95,0,3,false,false,50}
}
local function goalText(id)
 local g,w=goals[id],words();local parts={}
 if g[1]>0 then table.insert(parts,w[11].." "..g[1].."%+") end
 if g[2]>0 then table.insert(parts,w[12].." <="..g[2].."%") end
 if g[3]>0 then table.insert(parts,w[14].." <="..g[3].."m") end
 if g[4] then table.insert(parts,w[13]) end
 if g[5] then table.insert(parts,w[15]) end
 return table.concat(parts," / ")
end
local Life={}
local function resetMeter(t)
 t.life=nil
 -- A shuffled bag prevents duplicates in a shift; avoid repeating the last paid rider across loads.
 if not t.bag or #t.bag==0 then t.bag={1,2,3,4,5,6,7,8,9,10} end
 local i=math.random(1,#t.bag)
 if #t.bag>1 and t.bag[i]==(t.person or profile.last) then i=i%#t.bag+1 end
 t.person=table.remove(t.bag,i);t.mult=multiplier(profile.streak+1)
 t.meters=0;t.billable=0;t.elapsed=0;t.budget=0;t.hit=false;t.jerk=false;t.damageLoss=0;t.damageFor=0
 t.anchor=nil;t.result=nil;t.arrived=false;t.parking=nil;t.quote=nil;t.used=0
end
local function openLeg(t,at,dest)
 t.anchor=at;t.legStart=t.billable;t.direct=distance(at,dest);t.closest=t.direct
 t.budget+=t.max
end
local function track(t,at,k,dt)
 local d=distance(t.anchor,at);t.anchor=at;t.elapsed+=dt
 if k>.35 and d>0 and d<=math.min(105*dt+2,k*dt*2+1.5) then
  t.meters+=d
  t.closest=math.min(t.closest,distance(at,t.target))
  -- Only new progress towards this curb opens more billable distance.
  t.billable=math.min(t.billable+d,t.legStart+1.55*(t.direct-t.closest)+20)
 end
end
local function quote(t)
 local g=goals[t.person]
 t.used=math.ceil(100*t.elapsed/math.max(1,t.budget))
 local ok=t.comfort>=g[1] and (g[2]==0 or t.used<=g[2]) and (not g[4] or not t.hit) and (not g[5] or not t.jerk)
 local pending=ok and g[3]>0 and not t.arrived
 local met=ok and not pending and (g[3]==0 or (t.parking or 99)<=g[3])
 local tip=math.floor(math.max(0,t.comfort-70)*1.6)+(met and g[6] or 0)
 if profile.reviews>=5 and profile.stars>=4.8*profile.reviews then tip+=10 end
 if t.life then tip+=t.life.loyalty+t.life.reward end
 local base=t.level.base+math.floor(t.billable/24)+2*math.floor(level(profile.xp)/5)
 local fare=math.floor(base*t.mult)
 local extra=t.extra or 0
 if t.deadline and not t.arrived and t.time<=t.deadline then extra=65 end
 t.quote={cash=fare+tip+extra,tip=tip,extra=extra,met=met,pending=pending,base=fare}
 return t.quote
end
local function newShift()
 return {age=0,done=0,riders=0,meters=0,earned=0,xp=0,perfect=0,peak=0,failed=0,tips=0,first=level(profile.xp),best=0}
end
local function settle(t,q)
 local stars=math.clamp(5-math.floor((100-t.comfort)/10)-(q.met and 0 or 1),1,5)
 local perfect=stars==5 and not t.hit and not t.jerk and t.comfort==100
 local xp=55+t.rank*8+math.min(60,math.floor(t.billable/80))+(q.met and 25 or 0)+(perfect and 20 or 0)+(q.extra>0 and 15 or 0)
 profile.streak+=1;profile.stars+=stars;profile.reviews+=1;profile.last=t.person
 for _,p in ipairs({profile,t.shift}) do
  p.done+=1;p.earned+=q.cash;p.tips+=q.tip;p.xp+=xp;p.riders+=if t.kind==1 then 2 else 1
  p.meters+=math.floor(t.meters+.5);p.perfect+=if perfect then 1 else 0
  p.best=math.max(p.best,q.cash);p.peak=math.max(p.peak,profile.streak)
 end
 t.result={stars=stars,xp=xp,up=level(profile.xp)>level(profile.xp-xp)}
end
local calmPassengers=timerMode=="easy" or (function()
 local ok,flag=pcall(function() return vise.storage.get("force_calm_passengers") end)
 return ok and flag==true
end)()
vise.log("[taxi] Calm passengers: "..tostring(calmPassengers))
local function calmEvents(h,on)
 if calmPassengers and valid(h) then
  if not optional("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS","h,b->",h,on) then vise.log("[taxi] Passenger event control unavailable") end
 end
end
local function unpin(h)
 calmEvents(h,false)
 if valid(h) then local b=buffer.fromstring(h); optional("ENTITY::SET_ENTITY_AS_NO_LONGER_NEEDED","buf->",b) end
end
-- One automatic assignment per fare. No new input or save fields.
local trips={
 fr={"Récupérer un ami","Retrait de courses","Nouvelle adresse","Course urgente","Aller-retour","L’ami monte","Commande en préparation","Commande prête","Retour au départ","Prime","Attends ici"},
 en={"Pick up a friend","Grocery pickup","New destination","Rush fare","Round trip","Friend boarding","Packing order","Order ready","Back to pickup","Bonus","Wait here"},
 de={"Freund abholen","Einkauf abholen","Neues Ziel","Eilfahrt","Hin und zurück","Freund steigt ein","Wird verpackt","Bestellung bereit","Zurück zum Start","Bonus","Hier warten"},
 it={"Prendi un amico","Ritiro spesa","Nuova meta","Corsa urgente","Andata e ritorno","Sale un amico","Preparazione","Ordine pronto","Torna al via","Bonus","Aspetta qui"},
 ["es-ES"]={"Recoge a un amigo","Recoger compra","Nuevo destino","Viaje urgente","Ida y vuelta","Sube el amigo","Preparando pedido","Pedido listo","Volver al inicio","Extra","Espera aquí"},
 ["pt-BR"]={"Buscar um amigo","Retirar compras","Novo destino","Corrida urgente","Ida e volta","Amigo embarcando","Preparando pedido","Pedido pronto","Voltar ao início","Bônus","Espere aqui"},
 pl={"Odbierz znajomego","Odbiór zakupów","Nowy cel","Pilny kurs","Tam i z powrotem","Znajomy wsiada","Pakowanie","Zakupy gotowe","Wróć na start","Premia","Zaczekaj"},
 ru={"Забрать друга","Забрать покупки","Новый адрес","Срочный заказ","Туда и обратно","Друг садится","Сборка заказа","Заказ готов","Обратно к старту","Бонус","Ждите здесь"},
 ja={"友人を迎える","買い物の受取","目的地変更","急ぎの依頼","往復","友人が乗車中","準備中","受取完了","出発地に戻る","ボーナス","待機"},
 ko={"친구 태우기","장보기 픽업","목적지 변경","긴급 운행","왕복","친구 탑승 중","주문 준비 중","준비 완료","출발지로 복귀","보너스","대기"},
 ["zh-CN"]={"接朋友","取货","更改目的地","加急订单","往返","朋友上车中","备货中","已备好","返回起点","奖金","等候"},
 ["zh-TW"]={"接朋友","取貨","更改目的地","加急訂單","往返","朋友上車中","備貨中","已備好","返回起點","獎金","等候"},
}
trips["es-MX"]=trips["es-ES"]
local function trip() return trips[activeLocale] or trips.en end
local function assignment(rank,done)
 if rank>=4 then return ({1,0,3,4,1,0})[(done-(if rank==5 then 14 else 9))%6+1] end
 if rank>=2 and done%3==2 then return 4 end
 if rank==3 and done%3==0 then return 3 end
 return 0
end
local function clearFriend(t)
 if t.friendRequest then optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.friendHash);t.friendRequest=nil end
 if t.friend then
  local f=t.friend;t.friend=nil
  pcall(function()
   if alive(f) and exists(t.v) and vehicle(f)==t.v and speed(t.v)<1 then
    n("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",f,t.v,0,ZERO,0,0)
   end
  end)
  unpin(f)
 end
 t.friendPending=nil;t.friendSeat=nil
end
local function clearRider(t)
 if t then clearFriend(t) end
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
  if t.ambient and t.phase=="waiting" then
   pcall(function() if alive(t.rider) and not valid(vehicle(t.rider)) then optional("TASK::TASK_WANDER_STANDARD","h,f32,i32->",t.rider,1,0) end end)
  end
  unpin(t.rider); t.rider=nil
 end
end
-- A separate sound channel; never touch game speech or the gameplay RNG for audio.
local cast={m={"guy","andrew","brian","roger","eric"},f={"ava","emma","jenny","michelle","aria"}}
local speakers={"christopher","steffan"}
local cursor={}
local voiceId,voiceWarning=nil,false
local function rotate(group,count)
 local index=cursor[group]
 if not index then
  local seed=if vise.perf and vise.perf.now_ms then vise.perf.now_ms() else 0
  index=math.floor(seed)%count
 end
 index=index%count+1;cursor[group]=index;return index
end
local function silence()
 if voiceId and vise.audio and vise.audio.stop then pcall(vise.audio.stop,voiceId) end
 voiceId=nil
end
local function speak(t,event,urgent)
 local audio=vise.audio
 if VOICE_VOLUME<=0 or not audio or not audio.play_at then return end
 if event=="pickup" and not DISPATCH_RADIO then return end
 if voiceId then
  local ok,busy=pcall(audio.playing,voiceId)
  if ok and busy and not urgent then return end
  silence()
 end
 local name=t.speaker
 if event=="pickup" then
  name=speakers[rotate("radio",#speakers)]
  event..=tostring(rotate(name,12))
 elseif not name then return
 elseif event=="arrival" or event=="bye" or event=="rough" or event=="chat" then
  event..=tostring(rotate(name..event,2))
 end
 local path=if event:sub(1,1)=="@" then "taxi_living/"..name.."_"..event:sub(2)..".opus" else "taxi_us/"..name.."_"..event..".opus"
 local ok,id=pcall(audio.play_at,path,0,0,0,{volume=math.clamp(VOICE_VOLUME,0,1)})
 if ok and type(id)=="number" then voiceId=id
 elseif not voiceWarning then
  voiceWarning=true;vise.log("[taxi-leonida-service] Audio unavailable; check scripts/"..path)
 end
end
local function endShift(text)
 silence()
 report=nil
 local t=session; session=nil;flashTime=0;lastDisplay=nil
 gps(nil); objective(nil); clearRider(t)
 if text then hint(text) end
end
local function loadProfile()
 if not (vise.gameui and vise.gameui.save_get) then return false end
 local ok,g,data,status=pcall(vise.gameui.save_get,SAVE)
 if not ok or type(g)~="number" or status=="not_read" then
  if session then endShift(tr("save_loading")) end
  report=nil;return false
 end
 if generation~=g then
  if session then endShift(tr("save_loaded")) end
  report=nil
  resetPending=false
  local nextProfile=decode(if TEST_MODE then nil else data)
  if not nextProfile then vise.log("[taxi] Unknown career payload; refusing overwrite");return false end
  generation=g;profile=nextProfile;dirty=false
 end
 return true
end
local nodeBuf,angleBuf,safeBuf,pedBuf=buffer.create(16),buffer.create(16),buffer.create(16),buffer.create(16)
local function fromBuf(b)
 local x,y,z=buffer.readf32(b,0),buffer.readf32(b,4),buffer.readf32(b,8)
 if math.abs(x)<32768 and math.abs(y)<32768 and math.abs(z)<2700 then return xyz(x,y,z) end
end
local function point(origin,wantedDistance,previous,minDistance,angle)
 for i=1,12 do
  local a=if angle then angle+(i-1)*2.39996 else math.random()*math.pi*2
  local radius=wantedDistance*(0.62+math.random()*0.43)
  local x,y=origin.x+math.cos(a)*radius,origin.y+math.sin(a)*radius
  if n("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",x,y,origin.z,nodeBuf,angleBuf,0) then
   local q=fromBuf(nodeBuf)
   if q and distance(origin,q)>=math.max(wantedDistance*0.42,minDistance or 0) and math.abs(q.z-origin.z)<30 and distance(q,xyz(x,y,origin.z))<120 and (not previous or distance(q,previous)>100) then
    return q,buffer.readf32(angleBuf,0)
   end
  end
 end
end
local function brief(t,text)
 flashTime=0;vise.log("[taxi-leonida-service] "..text)
end
local function nextContract(t,origin)
 local rank=1
 for i,m in ipairs(modes) do if profile.done>=m.at then rank=i end end
 local forced=TEST_MODE and modes[TEST_RANK]~=nil
 if forced then rank=TEST_RANK end
 resetMeter(t)
 if forced and profile.done==0 then t.band=1 end
 t.kind=if forced and profile.done==0 then 0 else assignment(rank,profile.done);t.changed=false;t.attempted=false;t.extra=0;t.deadline=nil
 t.level=table.clone(modes[rank]); t.rank=rank
 if t.kind~=1 then t.level.stops=1;if rank==4 then t.level.name="tier_express" end end
 t.walkOrigin=nil;t.signal=false;t.offer=nil;t.place=nil;t.zone=nil;t.preview=nil;t.lastMarker=nil



 local a,heading=point(origin,t.level.pickup,t.previous,PICKUP_MIN_DISTANCE)
 if not a then return false end
 t.pick,t.heading,t.target=a,heading,nil
 t.seatGap=0;t.friendGap=0;t.reboarded=false;t.recovering=false;t.seatedFor=0
 t.ambient=false;t.ambientSeen=nil;t.stats=nil;t.searchZone=nil;t.failedArea=nil;t.searchStarted=nil;t.noGuideUntil=nil;t.lastReject=nil
 t.siteTries=0;t.poll=0;t.drift=0;t.queueRetries=0;t.seatRetry=false;t.curbGrace=false
 t.phase="prepare";t.time=0;t.hold=0;t.waitBonus=0;t.stage=0;t.comfort=100;t.rawDistance=0;t.seat=nil;t.lost=0;t.sample=0
 t.max=12; t.lastSample=nil; t.grace=0
 brief(t,tr("looking"))
 return true
end
local function retry(t,text,failed)
 clearRider(t); gps(nil); objective(nil)
 if failed then
  profile.streak=0;profile.failed+=1;t.shift.failed+=1
  if t.stage>0 and t.phase=="ride" then profile.stars+=2;profile.reviews+=1 end
  save()
 end
 if not t.paid then t.quote=nil end
 t.phase="dispatch";t.time=0;t.max=failed and 7 or 5
 hint(text.." "..tr("new_fare"))
end
local function closest(a,r)
 buffer.fill(pedBuf,0,0)
 if n("PED::GET_CLOSEST_PED","v3,f32,b,b,buf,b,b,b,b->b",a.x,a.y,a.z,r,true,true,pedBuf,false,false,false,false) then
  local p=buffer.readstring(pedBuf,0,16); if valid(p) then return p end
 end
end
local function findSeat(t,avoid)
 local count=n("VEHICLE::GET_VEHICLE_MODEL_NUMBER_OF_SEATS","u64->i32",t.model)
 if type(count)~="number" or count<2 then return nil end
 for _,i in ipairs({1,2,0}) do if i~=avoid and i<count-1 and not valid(seat(t.v,i)) then return i end end
end
local edgeBuf,edgeHeading=buffer.create(16),buffer.create(16)
-- Rotate distance bands and headings, but never bypass roadside or pedestrian checks.
local floors={300,550,900,1200,1800}
local lengths={{460,950,680,1400},{780,1700,1200,2300},{1250,2500,1750,3300},{1550,2900,2100,4100},{2200,4200,3000,5500}}
local function chooseLeg(t)
 if t.kind==1 and t.stage==0 then return math.random(170,320) end
 if t.kind==5 and t.stage==1 and t.rank~=5 then return t.level.leg end
 t.band=((t.band or math.random(0,3))%4)+1
 return lengths[t.rank][t.band]
end
local function recent(t,at)
 for _,p in ipairs(t.recent or {}) do if distance(p,at)<180 then return true end end
 return false
end
local function remember(t,at,dest)
 t.recent=t.recent or {};table.insert(t.recent,dest)
 if #t.recent>6 then table.remove(t.recent,1) end
 t.bearing=math.atan2(dest.y-at.y,dest.x-at.x)
 vise.log(string.format("[taxi] leg %d: %.0f m direct, %.0f s, attempts=%d",t.stage,distance(at,dest),t.max,t.routeTries))
end
-- Geographic anchors adapted from VISE v0.5.2 world_poi_catalog.hpp (see VISE-LICENSE.txt).
Dispatch.zones={
 {"Ambrosia", -2677.4, 3248.9},
 {"Balsero", -2863.7, 780.9},
 {"Big Pine", -4700.0, -2460.5},
 {"Capri", -6477.0, 489.9},
 {"Capri", -4377.8, -1893.2},
 {"Dalton Island", 1771.8, -887.5},
 {"Downtown", 36.3, 134.9},
 {"Draper Island", -7412.7, 5068.4},
 {"Gellhorn", -1540.5, 1195.4},
 {"Gloriana Key", 672.5, -1838.8},
 {"Grayson", -7309.1, 4865.8},
 {"Grayson", -5766.7, 6596.1},
 {"Hamlet", -2237.9, -3328.7},
 {"La Perle", -637.0, 1944.5},
 {"Millport", -735.4, 6163.7},
 {"Ocean Beach", 1419.7, 1321.0},
 {"Port Gellhorn", -5613.1, 5045.0},
 {"Port Gellhorn", -1540.5, 1195.4},
 {"Salton", -1327.8, -423.7},
 {"Vice Beach", 1352.7, 2245.7},
 {"Vice City Airport Central", -2208.1, 149.9},
 {"Waning Sands", -293.0, 3651.2}
}
Dispatch.places={
 {"Bayside Apartment", -466.6, 1231.9, 3.8, 5},
 {"Pegassi Residences", -28.6, -939.3, 9.7, 5},
 {"Aleja's Cafe", -1227.1, 218.5, 1.0, 3},
 {"Aletha's Panaderia Y Cafeteria", -5558.1, -1453.5, 40.3, 3},
 {"Aletha's Panaderia Y Cafeteria", -2839.2, 763.3, 4.4, 3},
 {"Aurum Condos Champagne Bar", -658.3, -822.2, 4.6, 5},
 {"Beach Club Cafe", 1669.1, -1650.7, 3.9, 3},
 {"Beach Rose Apartments Poolside Bar", 1163.0, 998.3, 6.1, 5},
 {"Beach Rose Apartments Poolside Bar", 1202.9, 840.4, 7.3, 5},
 {"Black Bear Cafe", -4097.8, 2808.0, 10.3, 3},
 {"Bonds Bistro", -1280.6, -1626.7, 4.3, 3},
 {"Burger Shot - Downtown", -281.0, 170.9, 3.3, 3},
 {"Burger Shot - Ocean Beach", 1720.6, 187.6, 4.0, 3},
 {"Cafe Orquídea", 1707.3, 1120.5, 4.3, 3},
 {"Chez Lovelie Restaurant", -1246.0, 1185.5, 4.9, 3},
 {"Chumbox Seafood", -2275.4, -3469.2, 8.4, 3},
 {"Cody's Famous Fresh Road Grill - Ambrosia", -2320.3, 3796.9, 26.0, 3},
 {"Cody's Famous Fresh Road Grill - Gellhorn", -7389.1, 2202.5, 5.0, 3},
 {"Coffee Break Cafe & Deli", -854.1, 75.0, 14.2, 3},
 {"El Rincon Notorio Restaurant", -1181.6, 11.2, 1.2, 3},
 {"Grassrivers Cafe & Deli", -2667.2, -4724.9, 3.0, 3},
 {"Grill Seekers Bar & Grill", -6573.9, 3759.6, 7.4, 3},
 {"Ice Cream Cafe", -339.9, 3749.9, 9.1, 3},
 {"Jeudy's Restaurant", -938.1, 1553.4, 4.2, 3},
 {"Kowaachobee Cafe & Bar", -4135.3, 1009.0, 4.8, 3},
 {"La Madre Cafeteria", -1212.3, 694.2, 4.2, 3},
 {"Las Palomas Restaurant", -3244.5, 4361.0, 28.4, 3},
 {"Lennie's Diner", -5173.8, 6900.4, 39.0, 3},
 {"Mamma Cita's Cafe - Downtown", -720.6, -205.0, 3.0, 3},
 {"Mamma Cita's Cafe - Downtown", -529.2, -447.7, 4.5, 3},
 {"Mamma Cita's Cafe - Ocean Beach", 1682.6, 1343.9, 3.1, 3},
 {"Mamma Cita's Cafe - Tequesta", -936.7, -987.2, 2.6, 3},
 {"Ocean Bay Apartments Rooftop Bar", 2073.2, 967.6, 55.7, 5},
 {"Pizza Pete", -601.4, 679.6, 2.9, 3},
 {"Pollo Diablo - Downtown", -217.0, -39.8, 4.0, 3},
 {"Pollo Diablo - Hamlet", -2349.0, -3264.9, 11.5, 3},
 {"Pollo Diablo - Millport", -1388.4, 6437.4, 43.0, 3},
 {"Pollo Diablo - Ocean Beach", 1641.4, 275.7, 3.7, 3},
 {"Pollo Diablo - VCIA", -1625.3, -493.6, 4.0, 3},
 {"Pollo Diablo - Waning Sands", -2769.8, 4130.1, 24.0, 3},
 {"Promenade Bistro", 1733.5, 549.1, 3.0, 3},
 {"Romeo Cole Restaurant Bar", 2012.8, -87.1, 2.9, 3},
 {"Rosita's Cuban Cafe", -1295.5, 410.0, 2.2, 3},
 {"Rustler's Grill", -3326.8, 2910.2, 9.9, 3},
 {"Safia Restaurant", -1061.5, 144.5, 3.0, 3},
 {"Skully's Pizza", -3773.5, 4902.8, 18.0, 3},
 {"Taco Bomb - Belville", -1306.9, 2540.9, 11.2, 3},
 {"Taco Bomb - Waning Sands", -17.8, 4201.5, 5.9, 3},
 {"The Savannah Restaurant & Bar", 465.6, 213.1, 2.7, 3},
 {"The Sweetie Pie Cafe", -2732.9, 4390.5, 27.6, 3},
 {"Tucker's Citrus Farms Cafe", -3735.6, 2953.2, 30.0, 3},
 {"Vice Seven Condominiums Bar", -1028.0, -1014.2, 36.5, 5},
 {"Yuma Taco", 1754.8, 749.5, 3.2, 3},
 {"Balsero", -2863.7, 780.9, 4.9, 5},
 {"Big Pine", -4700.0, -2460.5, 2.2, 5},
 {"Capri", -6477.0, 489.9, 9.6, 5},
 {"Capri", -4377.8, -1893.2, 22.7, 5},
 {"Grayson", -7309.1, 4865.8, 8.0, 5},
 {"Grayson", -5766.7, 6596.1, 15.5, 5},
 {"Hamlet", -2237.9, -3328.7, 11.5, 5},
 {"La Perle", -637.0, 1944.5, 2.4, 5},
 {"Millport", -735.4, 6163.7, 21.7, 5},
 {"Ocean Beach", 1419.7, 1321.0, 7.6, 4},
 {"Salton", -1327.8, -423.7, 3.6, 5},
 {"Vice Beach", 1352.7, 2245.7, 6.0, 4},
 {"Vice City Airport Central", -2208.1, 149.9, 15.1, 1},
 {"Waning Sands", -293.0, 3651.2, 9.1, 4},
 {"A. W. Condos", 1483.2, 1173.2, 16.6, 5},
 {"Albany Hotel", 1928.7, 1820.9, 7.5, 2},
 {"Annabelle Hotel", 1772.4, -201.4, 8.7, 2},
 {"Bam1 Condos", -647.6, -553.8, 3.3, 5},
 {"Banner Hotel & Spa", -734.6, -461.9, 3.7, 2},
 {"Bayside Lofts Condos", -383.7, 1343.2, 5.4, 5},
 {"Big Day Motel", -2806.3, 4514.1, 24.3, 2},
 {"Boardwalk Hotel", 1915.8, 574.8, 3.5, 2},
 {"C. Palms Condos", 1576.6, 2481.4, 2.9, 5},
 {"Charleston Hotel", 1951.6, 862.1, 5.0, 2},
 {"D. B. Condos", -615.4, -1359.9, 3.5, 5},
 {"Fenestra Plaza", -623.1, -945.0, 5.1, 6},
 {"Grayson Motel", -4238.5, 7337.8, 51.9, 2},
 {"H J Edwards Airport", -5918.5, -2384.3, 2.7, 1},
 {"Help Jason at the Old Hotel", -6808.9, 3962.1, 4.7, 2},
 {"Hotel Sapphire", 1673.0, 1812.0, 6.5, 2},
 {"Ivy Apartment Homes", -595.5, 1092.2, 6.2, 5},
 {"Jia Luxury Condos", 1719.2, 2143.6, 4.9, 5},
 {"Kowaachobee Hotel", -4059.4, 740.8, 3.6, 2},
 {"Manatee Motel", -3027.9, -4114.1, 2.9, 2},
 {"Nauticus Condos", -483.6, 429.2, 4.4, 5},
 {"New Quay Plaza", -459.7, -147.0, 7.4, 6},
 {"P. B. Luxury Condos", -1363.1, -2100.0, 9.1, 5},
 {"Peacock Bay Condos", -1155.9, -2003.3, 7.0, 5},
 {"Pegassi Residences", 46.5, -1057.8, 13.7, 5},
 {"Plaza Island Motel", -5151.7, -3125.2, 3.9, 2},
 {"Private Residence", -773.9, 1138.6, 3.1, 5},
 {"Shady Grove Mall", -791.7, -253.3, 3.0, 6},
 {"Sky Veranda Motel", -4951.9, -3525.6, 4.4, 2},
 {"Sunlite Motel", 1914.7, 415.5, 7.7, 2},
 {"Sunrise Motel", -947.4, -930.3, 3.2, 2},
 {"The Borough Condos", -861.0, -1535.8, 8.6, 5},
 {"The High Life Hotel", 1963.6, -270.4, 8.1, 2},
 {"The Kimberley Hotel", 1925.6, 968.9, 6.1, 2},
 {"Velvet Palm Motel", -1139.6, -971.8, 2.4, 2},
 {"Wild Hog Airfield", -7241.5, 3421.1, 7.5, 1},
 {"Y Hotel", 1960.4, 1571.3, 4.5, 2}
}
function Dispatch.zone(at)
 local best,d=nil,1250^2
 for _,p in ipairs(Dispatch.zones) do
  local v=(p[2]-at.x)^2+(p[3]-at.y)^2
  if v<d then best,d=p[1],v end
 end
 if best then return "~"..best end
 return string.format("%+.0f / %+.0f",at.x,at.y)
end
function Dispatch.node(x,y,z)
 local ok,found=optional("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING","v3,buf,buf,i32->b",x,y,z,nodeBuf,angleBuf,0)
 if not ok or not found then return end
 local q=fromBuf(nodeBuf);local h=buffer.readf32(angleBuf,0)
 if q and math.abs(h)<7 and math.abs(q.z-z)<12 and distance(q,xyz(x,y,z))<115 then return q,h end
end
-- Estimate detours using sampled road nodes, not an inaccessible GPS slot.
function Dispatch.length(a,b)
 local d=distance(a,b);local prev,total=a,0
 if d<90 then return d end
 for i=1,3 do
  local f=i*.25
  local p=Dispatch.node(a.x+(b.x-a.x)*f,a.y+(b.y-a.y)*f,a.z+(b.z-a.z)*f)
  if p then total+=distance(prev,p);prev=p end
 end
 return math.clamp(total+distance(prev,b),d,d*1.45)
end
function Dispatch.prefer(hour)
 if hour<5 or hour>=22 then return {2,5,1} end
 if hour<9 then return {1,3,2} end
 if hour<12 then return {6,4,1} end
 if hour<15 then return {3,6,4} end
 if hour<18 then return {4,6,2} end
 return {3,2,5}
end
function Dispatch.select(t,a,req,minimum)
 local ok,hour=optional("CLOCK::GET_CLOCK_HOURS","->i32")
 if not ok or type(hour)~="number" or hour<0 or hour>23 then return end
 local weights=Dispatch.prefer(hour);local list={}
 for _,p in ipairs(Dispatch.places) do
  local idx=table.find(weights,p[5]);local d=distance(a,xyz(p[2],p[3],p[4]))
  if idx and d>=minimum and d<=req*1.17 and not table.find(t.names or {},p[1]) then
   table.insert(list,{p=p,cost=idx*.16+math.abs(d-req)/req+math.random()*.3})
  end
 end
 table.sort(list,function(x,y) return x.cost<y.cost end)
 for i=1,math.min(3,#list) do
  local p=list[i].p;local q,h=Dispatch.node(p[2],p[3],p[4])
  if q and distance(a,q)>=minimum+32 and distance(a,q)<=req*1.15 and not recent(t,q) and (not t.previous or distance(q,t.previous)>100) then return q,h,p[1] end
 end
end
local function limit(t,at,dest)
 local d=Dispatch.length(at,dest)

 local base=math.max(32,(d+math.max(0,d-650)*.42)/t.level.pace+t.level.grace)
 return base*timerPercent/100
end
-- Prefer a measured shoulder. Only estimate the offset if no edge was returned.
local function shoulder(road,h,estimated,origin)
 if type(h)~="number" or not (math.abs(h)<7) then return end
 local dx,dy=math.cos(h),math.sin(h)
 local measured=false
 for pass=1,(if estimated then 2 else 1) do
  if pass==2 and measured then break end
  for _,sign in ipairs({1,-1}) do
   local edge
   if pass==1 then
    local ok,yes=optional("PATH::_GET_POSITION_BY_SIDE_OF_ROAD_USING_HEADING","v3,f32,buf,buf->b",road.x,road.y,road.z,h+(if sign==1 then 0 else math.pi),edgeBuf,edgeHeading)
    if ok and yes then edge=fromBuf(edgeBuf);if edge and math.abs(edge.z-road.z)>=2 then measured=true end end
   else edge=xyz(road.x+sign*dx*5,road.y+sign*dy*5,road.z) end
   if edge and math.abs(edge.z-road.z)<2 and distance(road,edge)<=14 then
    local lateral=(edge.x-road.x)*dx+(edge.y-road.y)*dy
    if math.abs(lateral)>=2.5 then
     measured=true
     local away=if lateral>0 then 1.35 else -1.35
     local spot=xyz(edge.x+away*dx,edge.y+away*dy,edge.z)
     if not origin or (distance(origin,edge)>=PICKUP_MIN_DISTANCE and distance(origin,spot)>=PICKUP_MIN_DISTANCE and not closest(spot,8)) then
      return edge,lateral,spot,if pass==1 then "road-edge" else "estimated-edge"
     end
    end
   end
  end
 end
end
local function curb(t,at)
 local h=t.heading
 if type(h)~="number" or not (math.abs(h)<7) then return end
 local best,cost=nil,math.huge
 for _,side in ipairs({1,-1}) do
  local x,y=t.pick.x+math.cos(h)*side*6,t.pick.y+math.sin(h)*side*6
  if n("PATH::GET_SAFE_COORD_FOR_PED","v3,b,buf,i32->b",x,y,t.pick.z,true,safeBuf,0) then
   local a=fromBuf(safeBuf)
   if a and distance(a,t.pick)<=17 and math.abs(a.z-t.pick.z)<=2 and distance(at,a)>=PICKUP_MIN_DISTANCE and not closest(a,8) then
    local lateral=((a.x-t.pick.x)*math.cos(h)+(a.y-t.pick.y)*math.sin(h))*side
    local score=distance(a,xyz(x,y,t.pick.z))+math.abs(a.z-t.pick.z)*3+distance(at,a)*.18
    if lateral>=2.5 and score<cost then best,cost=a,score end
   end
  end
 end
 if best then return best,h end
 local edge,_,spot,kind=shoulder(t.pick,h,t.siteTries>=2,at)
 if edge then
  t.pick=edge
  vise.log(string.format("[taxi] pickup fallback %s %.0fm site=%d",kind,distance(at,edge),t.siteTries+1))
  return spot,h
 end
end
local function dropoff(at,t,scale,home)
 for probe=1,(if home then 1 else 3) do
  local road,heading
  if home then road,heading=t.pick,t.heading else
   local radius=math.max(280,(t.radius or t.level.leg)*scale)
   if t.kind==1 and t.stage==0 then radius=t.radius end
   local angle=(t.bearing or 0)+t.direction+(probe-1)*2.094+(t.routeTries-1)*.93
   road,heading=point(at,radius,t.previous,math.max(135,radius*.55),angle)
   if road and t.routeTries<=5 and recent(t,road) then road=nil end
  end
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
       return edge,road,lateral,heading,walk
      end
     end
    end
   end
  end
 end
end
local function startPlan(t)
 t.radius=chooseLeg(t);t.direction=if t.bearing then math.random(60,145)*math.pi/180*(math.random(2)==1 and 1 or -1) else math.random()*math.pi*2
 t.routeTries=0;t.dropPlan=nil;t.planPoll=0
end
-- A distant vehicle node does not require streamed pedestrian data.
local function roadPlan(t,origin,requested)
 local minimum=floors[t.rank]
 local floor=math.max(minimum,requested*.75)
 local angle=(t.bearing or 0)+t.direction+(t.routeTries-1)*.93
 local road,h,name=Dispatch.select(t,origin,requested,floor)
 if not road then road,h=point(origin,requested,t.previous,floor+32,angle) end
 if not road or math.abs(h)>=7 or recent(t,road) or distance(road,origin)>requested*1.15 then return nil end
 return {place=name,origin=origin,road=road,at=road,heading=h,stamp=t.time,pending=true,requested=requested,minimum=floor,tries=0,poll=0}
end
-- Keep only real road nodes: never invent a waypoint over water.
-- VIP: retain the long leg even if remote road tiles are still unloaded.
function Dispatch.vip(t,at)
 local minimum=math.max(1800,t.radius*.75)
 local best,cost=nil,math.huge
 local function offer(q,h,name,penalty)
  local d=distance(at,q)
  if d<minimum+100 or d>t.radius*1.15 or recent(t,q) then return end
  local score=math.abs(d-t.radius)+penalty
  if score>=cost then return end
  cost=score;best={origin=at,at=q,road=q,heading=h,place=name,stamp=t.time,pending=true,remote=h==nil,requested=t.radius,minimum=minimum,tries=0,poll=0}
 end
 for _,v in ipairs(t.roads or {}) do offer(v.q,v.h,nil,0) end
 for _,v in ipairs(Dispatch.places) do
  if not table.find(t.names or {},v[1]) then offer(xyz(v[2],v[3],v[4]),nil,v[1],250) end
 end
 if best then vise.log(string.format("[taxi] VIP %s %.0fm",best.place or "road",distance(at,best.at))) end
 return best
end
function Dispatch.alternative(t,at)
 if t.rank==5 then
  if t.routeTries<5 then return end
  local vip=Dispatch.vip(t,at)
  if vip then return vip end
  local old=t.radius
  for _,d in ipairs({4200,3000,5500,2200}) do
   t.radius=d;vip=Dispatch.vip(t,at)
   if vip then return vip end
  end
  t.radius=old;return nil
 end
 local k=t.routeTries
 local target=math.min(t.radius,({1500,950,600,380,240})[math.min(5,math.max(1,k-2))])
 local q,h=point(at,target,nil,math.max(155,target*.64),t.direction+k*2.39996)
 local source="local"
 if not q or not (math.abs(h)<7) or (k<6 and recent(t,q)) then q=nil end
 if not q and k>=5 and t.phase=="routing" and t.time>=3.8 then
  local cost=math.huge
  for _,item in ipairs(t.roads or {}) do
   local d=distance(at,item.q)
   if d>=190 and d<=t.radius*1.15 and math.abs(d-t.radius)<cost and (k>=8 or not recent(t,item.q)) then
    q,h,cost=item.q,item.h,math.abs(d-t.radius);source="history"
   end
  end
 end
 if not q then return end
 local d=distance(at,q)
 if d<155 or d>t.radius*1.15 then return end
 vise.log(string.format("[taxi] route fallback=%s requested=%.0f actual=%.0f probes=%d",source,t.radius,d,k))
 return {road=q,at=q,origin=at,heading=h,stamp=t.time,pending=true,requested=t.radius,minimum=math.max(100,d-96),tries=0,poll=0}
end
function Dispatch.cache(t,at)
 if t.nextRoad and t.shift.age<t.nextRoad then return end
 t.nextRoad=t.shift.age+.6
 if t.lastRoad and distance(at,t.lastRoad)<85 then return end
 local q,h=Dispatch.node(at.x,at.y,at.z)
 if not q or distance(q,at)>24 or math.abs(q.z-at.z)>3 then return end
 t.roads=t.roads or {};t.lastRoad=q
 table.insert(t.roads,{q=q,h=h});if #t.roads>48 then table.remove(t.roads,1) end
end
local function probePlan(t,at)
 t.routeTries+=1
 if t.kind==1 and t.stage==0 then
  -- The friend must be physically present before publishing this marker.
  local dest,road,lateral,heading,walk=dropoff(at,t,1,false)
  if dest then t.dropPlan={at=dest,road=road,lateral=lateral,heading=heading,walk=walk,origin=at,stamp=t.time};return end
  if t.routeTries<4 then return end
  t.kind=0;t.level.stops=1
  if t.rank==4 then t.level.name="tier_express" end
  startPlan(t);t.routeTries=1
  vise.log("[taxi] No friend curb: direct fare")
 end
 if not t.dropPlan then
  if t.routeTries<=3 or t.routeTries%3==0 then t.dropPlan=roadPlan(t,at,t.radius) end
  if not t.dropPlan and t.routeTries>=3 then t.dropPlan=Dispatch.alternative(t,at) end
 end
end
local function logRange(t,p,status)
 vise.log(string.format("[taxi] range rank=%d leg=%d %s requested=%.0fm selected=%.0fm min=%.0fm probes=%d",t.rank,t.stage,status,p.requested or t.radius,distance(p.origin,p.at),p.minimum or 0,p.tries or t.routeTries))
end
local function refine(t,at)
 local p=t.dropPlan
 if not p.pending then return true end
 local gap=distance(at,p.road)
 if p.remote then
  if gap>550 or t.time<p.poll then return false end
  p.poll=t.time+.35;p.tries+=1
  local q,h=Dispatch.node(p.road.x,p.road.y,p.road.z)
  if not q then q,h=point(p.road,math.min(180,p.tries*18),nil,5,p.tries*2.39996) end
  if not q or math.abs(h)>=7 or distance(q,p.road)>240 or distance(q,p.origin)<p.minimum+20 then return false end
  if not nav.move(q) and not gps(q) then return false end
  local diff=distance(p.origin,q)-t.direct
  t.direct+=diff;t.rawDistance+=diff;t.closest=math.clamp(t.closest+diff,0,t.direct)
  local extra=math.max(0,limit(t,p.origin,q)-t.max);t.max+=extra;t.budget+=extra
  if t.deadline then t.deadline+=math.floor(extra*.72) end
  t.target=q;t.recent[#t.recent]=q;p.road=q;p.at=q;p.heading=h;p.remote=false;p.poll=0;p.tries=0
  gap=distance(at,q);logRange(t,p,"vip-road")
 end
 if gap>210 then p.nearSince=nil;return false end
 if t.time<p.poll then return false end
 p.poll=t.time+.28;p.tries+=1
 local q,h=p.road,p.heading
 if p.tries%3~=1 then
  local r=if p.tries<6 then 28 elseif p.tries<12 then 50 else 78
  q,h=point(p.road,r,nil,10,p.tries*2.39996)
 end
 if q and distance(q,p.road)<=90 and distance(at,q)<=225 and math.abs(q.z-p.road.z)<7 then
  local edge,road,lateral,heading,walk=dropoff(at,{pick=q,heading=h},1,true)
  local fallback
  if not edge and (gap<=65 or p.tries>=3) then
   edge,lateral,walk,fallback=shoulder(q,h,gap<=35 or p.tries>=6,nil)
   road,heading=q,h
  end
  if edge and distance(edge,p.origin)>=p.minimum and distance(edge,p.road)<=95 then
   if not nav.move(edge) and not gps(edge) then retry(t,tr("route_blocked"),false);return false end
   local diff=distance(p.origin,edge)-t.direct
   t.rawDistance+=diff;t.direct+=diff;t.closest=math.clamp(t.closest+diff,0,t.direct)
   local extra=math.max(0,limit(t,p.origin,edge)-t.max)
   t.max+=extra;t.budget+=extra
   if t.deadline then t.deadline+=math.floor(extra*.72) end
   t.target=edge;t.hold=0;t.recent[#t.recent]=edge
   p.pending=false;p.at=edge;p.road=road;p.lateral=lateral;p.heading=heading;p.walk=walk
   logRange(t,p,fallback or "final");return true
  end
 end
 if gap<=85 then
  p.nearSince=p.nearSince or t.time
  if t.time-p.nearSince>=10 then
   -- Keep the existing road marker. Do not cancel for missing pedestrian data.
   p.nearSince=t.time;logRange(t,p,"edge-retry")
  end
 else p.nearSince=nil end
 return false
end
local function routing(t)
 if t.phase~="board" or (t.dropPlan and (distance(t.carPos,t.dropPlan.origin)>10 or t.time-t.dropPlan.stamp>8)) then startPlan(t) end
 gps(nil);t.phase="routing";t.time=0;t.max=6;t.poll=0
end
-- Prepare the extra passenger before advertising their location.
local function prepareFriend(t)
 local spot=t.dropPlan.walk
 if not t.friendRequest then
  t.friendSeat=findSeat(t)
  if not t.friendSeat or not spot or distance(t.carPos,spot)<100 or closest(spot,6) then return false end
  t.friendHash=hash(CLIENTS[if hash(CLIENTS[1])==t.riderHash then 2 else 1])
  if not optional("STREAMING::REQUEST_MODEL","u64->",t.friendHash) then return false end
  t.friendRequest=true;return nil
 end
 if not t.friendPending then
  if not n("STREAMING::HAS_MODEL_LOADED","u64->b",t.friendHash) then return nil end
  if closest(spot,6) then return false end
  local ok,result=optional("VISE::_CREATE_PED","u64,v3,f32->i32",t.friendHash,spot.x,spot.y,spot.z,t.dropPlan.heading)
  if not ok or result==-1 then return false end
  if result==1 then t.friendPending=true end
  return nil
 end
 local f=closest(spot,4)
 if not f or f==t.p or f==t.rider or not alive(f) or model(f)~=t.friendHash then return nil end
 t.friend=f;t.friendPending=nil
 n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",f,true,true);calmEvents(f,true)
 optional("ENTITY::SET_ENTITY_VISIBLE","h,b->",f,true)
 optional("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",f,255,false)
 optional("TASK::TASK_STAND_STILL","h,i32->",f,150000)
 optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.friendHash);t.friendRequest=nil
 return true
end
local function depart(t,at)
 if t.time<t.poll then return end
 t.poll=t.time+.12
 if not t.dropPlan then
  probePlan(t,at)
  if not t.dropPlan then
   if t.time==0 then brief(t,tr("search_dropoff")) end
   t.poll=t.time+(if t.time<2 then .08 elseif t.time<5 then .2 else .5)
   return
  end
 end

function Life.text(fr,en) return if activeLocale=="fr" then fr else en end
function Life.say(t,event)
 local l=t.life
 if not l or (l.cool>0 and not ({ped=true,crash=true,redirect=true,rush=true,runner=true})[event]) then return false end
 if (l.block[event] or 0)>l.age then return false end
 l.cool=5;l.block[event]=l.age+25
 vise.log("[taxi] Living "..l.name.." "..event)
 speak(t,"@"..event,true)
 return true
end
function Life.open(t)
 if t.life then return end
 local name=t.speaker or "guest"
 local visits=(profile.regulars or {})[name] or 0
 local l={name=name,loyalty=math.min(30,visits*15),reward=0,age=0,cool=0,block={},nextChat=21,fast=0,away=0,scan=0}
 t.life=l
 l.quiet=t.person==6 or t.person==10;l.talk=t.person==1 or t.person==7
 local roll=rotate("lifeRequests",5)
 l.runner=not calmPassengers and t.kind==0 and t.shift.done>=1 and profile.done>=2 and rotate("lifeRunner",8)==8
 if t.kind~=4 and not l.runner then
  if roll==1 then
   local ok,r=optional("AUDIO::GET_PLAYER_RADIO_STATION_INDEX","->i32")
   if ok and type(r)=="number" and r>=0 then l.station=r;l.request="radio" else l.request="calm" end
  elseif roll==3 or calmPassengers then l.request="calm" end
 end
 if l.runner then l.loyalty=0 elseif visits>0 then Life.say(t,"regular") end
 vise.log(string.format("[taxi] Living profile=%s visits=%d request=%s runner=%s",name,visits,tostring(l.request),tostring(l.runner)))
end
function Life.ped(t,p,at,k,dt)
 local l=t.life
 if not l then return end
 l.scan-=dt
 if l.scan>0 or k<2 then return end
 l.scan=.18
 local ok,h=pcall(closest,at,6)
 if not ok or not h or h==p or h==t.rider or h==t.friend or not exists(h) then return end
 local human,isHuman=optional("PED::IS_PED_HUMAN","h->b",h)
 if not human or not isHuman then return end
 local a,b=optional("ENTITY::IS_ENTITY_TOUCHING_ENTITY","h,h->b",t.v,h)
 local c,e=optional("PED::IS_PED_RAGDOLL","h->b",h)
 local dead,source=false,nil
 if not alive(h) then dead,source=optional("PED::GET_PED_SOURCE_OF_DEATH","h->h",h) end
 if (a and b and c and e) or (dead and source==t.v) then l.rough=true;Life.say(t,"ped");l.scan=4 end
end
function Life.tick(t,at,k,dt)
 local l=t.life;if not l then return end
 l.age+=dt;l.cool-=dt
 l.fast=if k>40 then l.fast+dt else 0
 l.away=if t.closest and distance(at,t.target)>t.closest+125 then l.away+dt else 0
 if l.fast>=6 and not l.quiet and t.kind~=4 and not l.block.speed then Life.say(t,"speed") elseif l.away>6 then Life.say(t,"detour") end
 if l.request and not l.asked and l.age>5 and Life.say(t,l.request) then l.asked=l.age;l.rough=false end
 if l.asked and not l.finished then
  if l.request=="radio" and l.age>=(l.poll or 0) then
   l.poll=l.age+1
   local ok,r=optional("AUDIO::GET_PLAYER_RADIO_STATION_INDEX","->i32")
   l.samples=if ok and type(r)=="number" and r>=0 and r~=l.station then (l.samples or 0)+1 else 0
   if l.samples>=2 then l.reward=25;l.finished=true end
  elseif l.request=="calm" then
   if l.rough or k>24 then l.finished=true elseif l.age-l.asked>=20 then l.finished=true;l.reward=25 end
  end
 end
 if not l.quiet and l.age>=l.nextChat and l.cool<=0 then
  if l.nextChat==21 then Life.say(t,"chat") else speak(t,"chat",false);l.cool=6 end
  l.nextChat=if l.talk then l.age+38 else math.huge
 end
end
function Life.label(l)
 if l.asked and not l.finished then
  if l.request=="radio" then return Life.text("Changer de radio","Change station").." +$25" end
  return Life.text("En douceur ","Smooth ride ")..math.ceil(20-l.age+l.asked).."s +$25"
 end
 return l.name:sub(1,1):upper()..l.name:sub(2)..(if l.loyalty>0 then Life.text(" · Fidèle"," · Regular") else "")..(if l.loyalty+l.reward>0 then " +$"..(l.loyalty+l.reward) else "")
end

 if t.kind==1 and t.stage==0 and not t.friend then
  local ready=if t.time>=4 then false else prepareFriend(t)
  if ready==nil then t.poll=t.time+.08;return end
  if not ready then
   clearFriend(t);t.kind=0;t.level.stops=1
   if t.rank==4 then t.level.name="tier_express" end
   startPlan(t);t.poll=t.time
   vise.log("[taxi] Friend unavailable: planning a direct fare instead")
   return
  end
 end
 local dest=t.dropPlan.at





 if not gps(dest) then return end
 vise.log(string.format("[taxi] GPS routing %.3f s after confirmation, probes=%d",t.time,t.routeTries))
 t.curbGrace=false;t.stage+=1;t.target=dest;t.previous=at;t.time=0;t.hold=0;t.lastSample=nil;t.sample=0;t.grace=if calmPassengers then 8 else 3;t.routeWarned=false
 t.dropPlan.origin=at;logRange(t,t.dropPlan,if t.dropPlan.pending then "road" else "friend")
 t.rawDistance+=distance(at,dest)
 t.max=limit(t,at,dest);remember(t,at,dest)
 t.place=t.dropPlan.place or Dispatch.zone(dest)
 if t.dropPlan.place then
  t.names=t.names or {};table.insert(t.names,t.place);if #t.names>8 then table.remove(t.names,1) end
 end
 vise.log("[taxi] dispatch destination: "..t.place)
 if not t.life then Life.open(t) end
 openLeg(t,at,dest);quote(t)
 t.phase="ride"
 brief(t,tr("dropoff_instructions",t.stage,t.level.stops,t.max))
 if t.kind==4 and t.stage==t.level.stops then
  t.deadline=math.floor(t.max*.72);Life.say(t,"rush");t.rushed=true
  hint(trip()[4].."   +$65 / "..t.deadline.." s")
 elseif t.stage==1 and (t.kind==1 or t.kind==2 or t.kind==5) then hint(trip()[t.kind])
 elseif t.stage==2 and t.kind==5 then hint(trip()[9]) end
end
local function pickupFailure(t,text)
 t.pickupFailures=(t.pickupFailures or 0)+1
 if t.pickupFailures>=2 then endShift(text.." "..tr("tech_stop"))
 else retry(t,text,false) end
end
-- Reject a site, not the shift: at most one new road per poll. No accepted spawn is resubmitted.
-- Try each template once at the same curb, without touching the spawn queue.
-- Civilian model allowlist derived from VISE v0.8.0 ped_catalog_data.hpp (see VISE-LICENSE.txt).
Dispatch.civilians={
 ["0XF39D3B1F29BBFC0D"]="m", -- vise-validate: model-hash
 ["0X8BC9CD70406E92B4"]="m", -- vise-validate: model-hash
 ["0X3276F5C8FE1C1571"]="m", -- vise-validate: model-hash
 ["0XD29FC74C66D40506"]="m", -- vise-validate: model-hash
 ["0XF8DF3FCDB50FEDCF"]="m", -- vise-validate: model-hash
 ["0XA8822AE97CDF6E88"]="m", -- vise-validate: model-hash
 ["0X32F1634AE46FB05C"]="m", -- vise-validate: model-hash
 ["0XD8AB84D6E479A62A"]="m", -- vise-validate: model-hash
 ["0X6A80C4AF98380786"]="m", -- vise-validate: model-hash
 ["0XE71F9664820D1C17"]="m", -- vise-validate: model-hash
 ["0X7C560DE7DD8B77C6"]="m", -- vise-validate: model-hash
 ["0X734F1CA9F10EB25C"]="m", -- vise-validate: model-hash
 ["0XB91AE03110098C9E"]="m", -- vise-validate: model-hash
 ["0XD224E0DA84676162"]="m", -- vise-validate: model-hash
 ["0X3AADD74D44FC12C0"]="m", -- vise-validate: model-hash
 ["0XF17A9B5A610B5CB7"]="m", -- vise-validate: model-hash
 ["0X8BD726DC6B5E37DC"]="m", -- vise-validate: model-hash
 ["0XD610B36A27C02818"]="m", -- vise-validate: model-hash
 ["0X5E71AA00C46D8770"]="m", -- vise-validate: model-hash
 ["0XA2EFDCFD54060A34"]="m", -- vise-validate: model-hash
 ["0XA0BCABA2EC5AA9CD"]="m", -- vise-validate: model-hash
 ["0X41D248D4AC22CCBA"]="m", -- vise-validate: model-hash
 ["0X3FAEFA8BBDF70FF1"]="m", -- vise-validate: model-hash
 ["0XE3A0F6A3A5986648"]="m", -- vise-validate: model-hash
 ["0XB197486AB760EB5D"]="m", -- vise-validate: model-hash
 ["0XF1B508C8730603AF"]="m", -- vise-validate: model-hash
 ["0X2D0764B63AE0CB7E"]="m", -- vise-validate: model-hash
 ["0X7745FE6AA9B161A9"]="f", -- vise-validate: model-hash
 ["0XFC717F8D60EFF427"]="f", -- vise-validate: model-hash
 ["0X18D8649A7495B197"]="f", -- vise-validate: model-hash
 ["0X13CCF5FA3EF5168C"]="f", -- vise-validate: model-hash
 ["0X7A3ED3A074933635"]="f", -- vise-validate: model-hash
 ["0XDCF993D2B91EE19D"]="f", -- vise-validate: model-hash
 ["0X64F175AFDB0E25AD"]="f", -- vise-validate: model-hash
 ["0XBF16595F51750238"]="f", -- vise-validate: model-hash
 ["0XD18310E50A2F4D74"]="f", -- vise-validate: model-hash
 ["0X7FF7023D7D4526D2"]="f", -- vise-validate: model-hash
 ["0XBF04FBBF79EBCA44"]="f", -- vise-validate: model-hash
 ["0X567A4C8DC191462D"]="f", -- vise-validate: model-hash
 ["0XBD1DF3B1DC9F99DF"]="f", -- vise-validate: model-hash
 ["0XC5774F460C397141"]="f", -- vise-validate: model-hash
 ["0X31872DA4CDCD6C0C"]="f", -- vise-validate: model-hash
 ["0X0EE8568717E7E3A5"]="f", -- vise-validate: model-hash
 ["0X26C09D3DBE732A9C"]="f", -- vise-validate: model-hash
 ["0X9E64B8BEF9416991"]="f", -- vise-validate: model-hash
 ["0XF445696978A971D6"]="f", -- vise-validate: model-hash
 ["0X4BBF1503F06488FC"]="f", -- vise-validate: model-hash
 ["0X1E9CBBACCB64351F"]="f", -- vise-validate: model-hash
 ["0XD39C1D240797ACB9"]="f", -- vise-validate: model-hash
 ["0X3E2B31C15C7BD04D"]="f", -- vise-validate: model-hash
 ["0X2EBA96A1A9CA9C32"]="f", -- vise-validate: model-hash
 ["0X0FFFDD3E009C810B"]="f", -- vise-validate: model-hash
 ["0XAB56D0EF8532666B"]="f", -- vise-validate: model-hash
 ["0XDA38B803052ADE88"]="f", -- vise-validate: model-hash
 ["0XE020EF3A1A48776F"]="m", -- vise-validate: model-hash
 ["0X32EDCFD0174003E8"]="m", -- vise-validate: model-hash
 ["0X7059B405E39238C3"]="m", -- vise-validate: model-hash
 ["0XED75B3EE5342637F"]="m", -- vise-validate: model-hash
 ["0X5DC67E7F9021223B"]="m", -- vise-validate: model-hash
 ["0X5B74B48A9E1ADC1A"]="m", -- vise-validate: model-hash
 ["0X7570878593529A5E"]="m", -- vise-validate: model-hash
 ["0XF727F88F268C2C81"]="m", -- vise-validate: model-hash
 ["0XA2E1AAE3FA783892"]="m", -- vise-validate: model-hash
 ["0X69BE63292F881387"]="m", -- vise-validate: model-hash
 ["0XBE1A87B5EF38F084"]="m", -- vise-validate: model-hash
 ["0X702D0B73C40FB133"]="m", -- vise-validate: model-hash
 ["0X661A40406D56AD27"]="m", -- vise-validate: model-hash
 ["0X522BD429401B50A5"]="m", -- vise-validate: model-hash
 ["0XB50ECC15B661FDE5"]="m", -- vise-validate: model-hash
 ["0XCB497456903293DE"]="m", -- vise-validate: model-hash
 ["0X5811C7659F82FBAB"]="m", -- vise-validate: model-hash
 ["0XD7BAD4E7696DAD03"]="m", -- vise-validate: model-hash
 ["0X6955E94595097D7C"]="m", -- vise-validate: model-hash
 ["0XE3430BDA152789C3"]="m", -- vise-validate: model-hash
 ["0XA5EFAA07BC89F857"]="m", -- vise-validate: model-hash
 ["0X44D092D60FE987B5"]="m", -- vise-validate: model-hash
 ["0X6EF4793C748A91FE"]="m", -- vise-validate: model-hash
 ["0X914AF8E9B6FECCE3"]="m", -- vise-validate: model-hash
 ["0XC7B77BD15CC17384"]="m", -- vise-validate: model-hash
 ["0X964E50D3F75B1144"]="m", -- vise-validate: model-hash
 ["0XA93C2854E630F77B"]="m", -- vise-validate: model-hash
 ["0X90DF87A8D94DE4BF"]="m", -- vise-validate: model-hash
 ["0X51EBB88A92DCC30F"]="m", -- vise-validate: model-hash
 ["0X51CFBDC89C6EE592"]="m", -- vise-validate: model-hash
 ["0X78C11A9CED47D7E7"]="m", -- vise-validate: model-hash
 ["0X91E16AFB10DB2C21"]="m", -- vise-validate: model-hash
 ["0X465ED9703A1AE839"]="m", -- vise-validate: model-hash
 ["0XB46A7A512AEC747B"]="m", -- vise-validate: model-hash
 ["0X22EAC394B6342FA6"]="m", -- vise-validate: model-hash
 ["0X81E6E48724090CAA"]="m", -- vise-validate: model-hash
 ["0X2A183FEB65E84A8C"]="m", -- vise-validate: model-hash
 ["0X005EECF9D1881384"]="m", -- vise-validate: model-hash
 ["0XB5B217768F8F56F3"]="f", -- vise-validate: model-hash
 ["0XEA9D25B328B704A2"]="f", -- vise-validate: model-hash
 ["0X9422FB1D88E2A39A"]="f", -- vise-validate: model-hash
 ["0X4AD5BCB51F5CB232"]="f", -- vise-validate: model-hash
 ["0X2AE01AB3BD591774"]="f", -- vise-validate: model-hash
 ["0XC4FD3A3FE2340528"]="f", -- vise-validate: model-hash
 ["0X0D4889A68A1D79FB"]="f", -- vise-validate: model-hash
 ["0XDD02DB0F61E4BB6F"]="f", -- vise-validate: model-hash
 ["0XF019A3A9EAB9C7A6"]="f", -- vise-validate: model-hash
 ["0XD7BEF0BF9AEDC957"]="f", -- vise-validate: model-hash
 ["0XF3084B25783C39DD"]="f", -- vise-validate: model-hash
 ["0XF2CA0EC097A58133"]="f", -- vise-validate: model-hash
 ["0X685A7BC525C8B5A6"]="f", -- vise-validate: model-hash
 ["0X546CBE12770F487B"]="f", -- vise-validate: model-hash
 ["0XDE1D6597D063F900"]="f", -- vise-validate: model-hash
 ["0X3425175EA74EFAE5"]="f", -- vise-validate: model-hash
 ["0X1D63DA0DCFA98A51"]="f", -- vise-validate: model-hash
 ["0X5E5E9B0D7F28EAC6"]="f", -- vise-validate: model-hash
 ["0X201823EAD37CAABA"]="f", -- vise-validate: model-hash
 ["0X4150F805EB010711"]="f", -- vise-validate: model-hash
 ["0X630E88BC4361AEE4"]="f", -- vise-validate: model-hash
 ["0X3CC27AD79A486C74"]="f", -- vise-validate: model-hash
 ["0X50A55E5898CE0814"]="f", -- vise-validate: model-hash
 ["0X09BA59DF13C72376"]="f", -- vise-validate: model-hash
 ["0XB54CFC21ABEA6939"]="f", -- vise-validate: model-hash
 ["0X41E316B4BA5C867B"]="f", -- vise-validate: model-hash
 ["0X1048F469DBFDC103"]="f", -- vise-validate: model-hash
 ["0X46F6AEB31BF1C3B7"]="f", -- vise-validate: model-hash
 ["0XD02DDECB51E0265D"]="f", -- vise-validate: model-hash
 ["0X8818463C6FCC6F56"]="f", -- vise-validate: model-hash
 ["0X37E46824DE0001A9"]="m", -- vise-validate: model-hash
 ["0XFD8BE3600D59CC8B"]="m", -- vise-validate: model-hash
 ["0X58F87C69C353258B"]="m", -- vise-validate: model-hash
 ["0X5CAAD4E2E9561012"]="m", -- vise-validate: model-hash
 ["0X769A205C4C5BB6D8"]="m", -- vise-validate: model-hash
 ["0XBA0D6ADB776DB4E3"]="m", -- vise-validate: model-hash
 ["0X508FB07AF4A65DF1"]="m", -- vise-validate: model-hash
 ["0XAB8DF6C27B09EB9B"]="m", -- vise-validate: model-hash
 ["0X184CA4D03E5B4CEC"]="m", -- vise-validate: model-hash
 ["0XB1468C275B3AA945"]="m", -- vise-validate: model-hash
 ["0X5BC5334BE8395BD4"]="m", -- vise-validate: model-hash
 ["0XDFDE93EEE8CD92BF"]="m", -- vise-validate: model-hash
 ["0X12DCF71CCF066620"]="m", -- vise-validate: model-hash
 ["0X83860F12266B03B3"]="m", -- vise-validate: model-hash
 ["0X96826311FB061B98"]="m", -- vise-validate: model-hash
 ["0X18D9C65D3A007740"]="m", -- vise-validate: model-hash
 ["0XC0052BC7EC88C1B7"]="m", -- vise-validate: model-hash
 ["0X2B0598EE711CD280"]="m", -- vise-validate: model-hash
 ["0X37FC1F5F3B522E62"]="m", -- vise-validate: model-hash
 ["0X70831D2253DB2CA9"]="m", -- vise-validate: model-hash
 ["0XF42F8E7F9018E224"]="m", -- vise-validate: model-hash
 ["0X0323EA959DAF6D5C"]="m", -- vise-validate: model-hash
 ["0XCDE2077F65E4A194"]="m", -- vise-validate: model-hash
 ["0X4554DD7544D4916D"]="m", -- vise-validate: model-hash
 ["0X652BA72A355CF8FF"]="m", -- vise-validate: model-hash
 ["0X6DE7657E99FE7B11"]="m", -- vise-validate: model-hash
 ["0XF4791E219BEC7B3F"]="m", -- vise-validate: model-hash
 ["0XE04153C9461BA415"]="m", -- vise-validate: model-hash
 ["0X1DAA0FB76A94FC2C"]="m", -- vise-validate: model-hash
 ["0X667AC671EED6C152"]="m", -- vise-validate: model-hash
 ["0XC0234446BB032630"]="m", -- vise-validate: model-hash
 ["0XF383E91505DB5484"]="m", -- vise-validate: model-hash
 ["0X09F52475B7518AE5"]="m", -- vise-validate: model-hash
 ["0X6F4A92E77592F563"]="m", -- vise-validate: model-hash
 ["0X0CEB8A08CC4A588D"]="m", -- vise-validate: model-hash
 ["0X571CB5EC54825BA3"]="m", -- vise-validate: model-hash
 ["0X72EDCE019BF2582F"]="m", -- vise-validate: model-hash
 ["0X54F0EEC696D2072B"]="m", -- vise-validate: model-hash
 ["0X66EC502F0BDDFF4B"]="m", -- vise-validate: model-hash
 ["0XAA79F347A9714369"]="m", -- vise-validate: model-hash
 ["0XCB89FE8D3EFFF135"]="m", -- vise-validate: model-hash
 ["0XF219DFE10CD04895"]="m", -- vise-validate: model-hash
 ["0X8663B8E201A1154E"]="m", -- vise-validate: model-hash
 ["0XF99E6B8A815B692F"]="m", -- vise-validate: model-hash
 ["0XAB10E1B5A2C138C2"]="m", -- vise-validate: model-hash
 ["0X7DD2769E0DD4BB28"]="m", -- vise-validate: model-hash
 ["0X0FEEE7C7C8773CBA"]="m", -- vise-validate: model-hash
 ["0XA408011B02B9EB48"]="m", -- vise-validate: model-hash
 ["0XBC385C3D47EC9E43"]="m", -- vise-validate: model-hash
 ["0X26FC822C3A026846"]="m", -- vise-validate: model-hash
 ["0X5BC796E8B41141BF"]="m", -- vise-validate: model-hash
 ["0X83FF5A8681AE02E4"]="m", -- vise-validate: model-hash
 ["0X84A9F662ACAE3344"]="m", -- vise-validate: model-hash
 ["0X713815A915DB4A0A"]="m", -- vise-validate: model-hash
 ["0X00541A3823676E19"]="m", -- vise-validate: model-hash
 ["0XF4F1A9B893D39366"]="m", -- vise-validate: model-hash
 ["0X0BA6FE494DC3D7F6"]="m", -- vise-validate: model-hash
 ["0XC8A72FCB66182B48"]="m", -- vise-validate: model-hash
 ["0X3B629271B16A085E"]="m", -- vise-validate: model-hash
 ["0XE5C46BAB542BB8BD"]="m", -- vise-validate: model-hash
 ["0X5ACA211F33D16BFC"]="m", -- vise-validate: model-hash
 ["0X7A6604249727B63F"]="m", -- vise-validate: model-hash
 ["0X86F6FD1D6950BF3D"]="m", -- vise-validate: model-hash
 ["0X57703B892E19BFB7"]="m", -- vise-validate: model-hash
 ["0X91D8F38C82134E06"]="m", -- vise-validate: model-hash
 ["0X6711F5ABD530E273"]="m", -- vise-validate: model-hash
 ["0X8C57769D1D726E6B"]="m", -- vise-validate: model-hash
 ["0XA4A95D087FC214C7"]="m", -- vise-validate: model-hash
 ["0X993BEC8441505093"]="m", -- vise-validate: model-hash
 ["0XF65CF1AC7DC16C98"]="m", -- vise-validate: model-hash
 ["0X85F69C3C3D65AC85"]="m", -- vise-validate: model-hash
 ["0X5EB0C3D67A516C3F"]="m", -- vise-validate: model-hash
 ["0XE5D48559DA4B2D16"]="m", -- vise-validate: model-hash
 ["0XE1CDD04DE0213000"]="m", -- vise-validate: model-hash
 ["0XA47DE0E40EE068B9"]="m", -- vise-validate: model-hash
 ["0X4C079BC4A2674BAF"]="m", -- vise-validate: model-hash
 ["0X7834B50D7FF3A5D5"]="m", -- vise-validate: model-hash
 ["0XBBF66301592A7E7B"]="m", -- vise-validate: model-hash
 ["0XF5C24662824E1265"]="m", -- vise-validate: model-hash
 ["0XAD10AAE9DA5F8EBE"]="m", -- vise-validate: model-hash
 ["0X638A89A1F420648D"]="m", -- vise-validate: model-hash
 ["0X28E6911AA3EBBD5F"]="m", -- vise-validate: model-hash
 ["0X88D6FA86FC219BDF"]="m", -- vise-validate: model-hash
 ["0X5A0497EC33AB8534"]="m", -- vise-validate: model-hash
 ["0X3433B26537A1CD30"]="m", -- vise-validate: model-hash
 ["0X4059BDCFE769DB69"]="m", -- vise-validate: model-hash
 ["0X041159A5E65ED72E"]="m", -- vise-validate: model-hash
 ["0X13BB5F7616899F6D"]="m", -- vise-validate: model-hash
 ["0XF8BC61E07CA8A431"]="m", -- vise-validate: model-hash
 ["0X68C7E4E2F56CE1FC"]="m", -- vise-validate: model-hash
 ["0X885AFD55813398D7"]="m", -- vise-validate: model-hash
 ["0XB2E0D4CE7C575834"]="m", -- vise-validate: model-hash
 ["0X8722B2CE665EBC7D"]="m", -- vise-validate: model-hash
 ["0X6BAFD28370729341"]="m", -- vise-validate: model-hash
 ["0XF404154F7CFDECAE"]="m", -- vise-validate: model-hash
 ["0X6BF4635CB7E301F1"]="m", -- vise-validate: model-hash
 ["0X11CE72690BB236BC"]="m", -- vise-validate: model-hash
 ["0XD9A837F1D496EC8B"]="m", -- vise-validate: model-hash
 ["0X72EAD4A78A790245"]="m", -- vise-validate: model-hash
 ["0XA5899E852304550D"]="m", -- vise-validate: model-hash
 ["0X4E46D678EEEE7C6B"]="m", -- vise-validate: model-hash
 ["0X4E3AFE31326EF34F"]="m", -- vise-validate: model-hash
 ["0X435EA93D343CEADF"]="m", -- vise-validate: model-hash
 ["0X65A0119E29FDFD3D"]="m", -- vise-validate: model-hash
 ["0X47D9A5DFD9A84B30"]="m", -- vise-validate: model-hash
 ["0X7B8A22FFC29A1CE8"]="m", -- vise-validate: model-hash
 ["0XE4E40736E366D491"]="m", -- vise-validate: model-hash
 ["0X05FE32FB3876D61D"]="f", -- vise-validate: model-hash
 ["0X7CA631FEDD1F9B70"]="f", -- vise-validate: model-hash
 ["0X4F33141A79CA42D0"]="f", -- vise-validate: model-hash
 ["0XF591D57CA7291F83"]="f", -- vise-validate: model-hash
 ["0X99EA21C3B0BE2844"]="f", -- vise-validate: model-hash
 ["0X2C78F1C4056EE13E"]="f", -- vise-validate: model-hash
 ["0X80D3186FC1F96441"]="f", -- vise-validate: model-hash
 ["0X827FF68130417CB7"]="f", -- vise-validate: model-hash
 ["0X506F93720E2547A7"]="f", -- vise-validate: model-hash
 ["0X0B2A5CF2B5C3D28E"]="f", -- vise-validate: model-hash
 ["0XA70452C925BAA5D9"]="f", -- vise-validate: model-hash
 ["0X7D88EFD1D9BAE4C3"]="f", -- vise-validate: model-hash
 ["0XA99F4B3784DEBDE5"]="f", -- vise-validate: model-hash
 ["0X9824348C99DA94E6"]="f", -- vise-validate: model-hash
 ["0X872A674D5464C840"]="f", -- vise-validate: model-hash
 ["0X1F93A5F275DCAD4F"]="f", -- vise-validate: model-hash
 ["0X9DB220E22D48BF05"]="f", -- vise-validate: model-hash
 ["0XE91FB772340E3BF0"]="f", -- vise-validate: model-hash
 ["0X18D8BBD5CD2EBEB3"]="f", -- vise-validate: model-hash
 ["0XF6E82ABD22D81EF5"]="f", -- vise-validate: model-hash
 ["0X905BF737B7E5595C"]="f", -- vise-validate: model-hash
 ["0X58130CFE9073CD8A"]="f", -- vise-validate: model-hash
 ["0X34AC974D6DDD663E"]="f", -- vise-validate: model-hash
 ["0X71458D0B04B43BE6"]="f", -- vise-validate: model-hash
 ["0X41888B07BD8B3031"]="f", -- vise-validate: model-hash
 ["0X63A2CEF9521D27BA"]="f", -- vise-validate: model-hash
 ["0X5A95686321A9CFF1"]="f", -- vise-validate: model-hash
 ["0XE81F045CEE8719B0"]="f", -- vise-validate: model-hash
 ["0X2BCA866CE8670F3E"]="f", -- vise-validate: model-hash
 ["0X33306C8F7A86F8F4"]="f", -- vise-validate: model-hash
 ["0X99639DB7E96597F0"]="f", -- vise-validate: model-hash
 ["0X14025792E77E3CF0"]="f", -- vise-validate: model-hash
 ["0XB18C7DFA250214B5"]="f", -- vise-validate: model-hash
 ["0X359C45C3DC9C9E9C"]="f", -- vise-validate: model-hash
 ["0XCD310BA7B5C219B3"]="f", -- vise-validate: model-hash
 ["0XAC9A0A25B567AAB7"]="f", -- vise-validate: model-hash
 ["0XFB806F134509460B"]="f", -- vise-validate: model-hash
 ["0XA2BA3CCB97F41210"]="f", -- vise-validate: model-hash
 ["0X483635CCC1296F3E"]="f", -- vise-validate: model-hash
 ["0XACBC61BD43E88850"]="f", -- vise-validate: model-hash
 ["0X171BBB1E365E64B6"]="f", -- vise-validate: model-hash
 ["0X5398651FC7A6673A"]="f", -- vise-validate: model-hash
 ["0X94AF382998D663C9"]="f", -- vise-validate: model-hash
 ["0X71AC77A32783D779"]="f", -- vise-validate: model-hash
 ["0XA8C8F280C3E37979"]="f", -- vise-validate: model-hash
 ["0X9EFD162BA8F1B7BD"]="f", -- vise-validate: model-hash
 ["0X6C7F0ABD02029174"]="f", -- vise-validate: model-hash
 ["0X27BC7450A8632E33"]="f", -- vise-validate: model-hash
 ["0X3586DA97ECCB1157"]="f", -- vise-validate: model-hash
 ["0X1855814DDC316D73"]="f", -- vise-validate: model-hash
 ["0XEB88A59C0549B401"]="f", -- vise-validate: model-hash
 ["0X8F1DD017599745F8"]="f", -- vise-validate: model-hash
 ["0X21B70666A2511C22"]="f", -- vise-validate: model-hash
 ["0XA6FFE863FF226DFF"]="f", -- vise-validate: model-hash
 ["0X033F17DF59F39F96"]="f", -- vise-validate: model-hash
 ["0XC344FDF0550B8B3F"]="f", -- vise-validate: model-hash
 ["0XB0C91B609AD453A2"]="f", -- vise-validate: model-hash
 ["0X3D4B2FC9141785F8"]="f", -- vise-validate: model-hash
 ["0XE431F192B66BE61B"]="f", -- vise-validate: model-hash
 ["0X2F494440329FBCE4"]="f", -- vise-validate: model-hash
 ["0XF6D07DE836D2458B"]="f", -- vise-validate: model-hash
 ["0XF7B3837E7A3C51AE"]="f", -- vise-validate: model-hash
 ["0X97B7F23250C42101"]="f", -- vise-validate: model-hash
 ["0XD4CB29AF7A2C9401"]="f", -- vise-validate: model-hash
 ["0XAC4BAF73C30F4990"]="f", -- vise-validate: model-hash
 ["0X0E4114F83AB8AB04"]="f", -- vise-validate: model-hash
 ["0X838AC83CAF02AAB8"]="f", -- vise-validate: model-hash
 ["0X501AD647ECB69ED3"]="f", -- vise-validate: model-hash
 ["0X390CD50055AC909D"]="f", -- vise-validate: model-hash
 ["0XEF9BB1AE64C02BEA"]="f", -- vise-validate: model-hash
 ["0XB6171446A59A68CF"]="f", -- vise-validate: model-hash
 ["0X88CAB7C4D35409AE"]="f", -- vise-validate: model-hash
 ["0X645A3B4D3E92A13A"]="f", -- vise-validate: model-hash
 ["0X57E4F75D5A2B348A"]="f", -- vise-validate: model-hash
 ["0XE913EF7DC1E531BA"]="f", -- vise-validate: model-hash
 ["0X4ACFECFA3CF153A2"]="f", -- vise-validate: model-hash
 ["0X917DED854616C69E"]="f", -- vise-validate: model-hash
 ["0X42B4931CBE72B2E3"]="f", -- vise-validate: model-hash
 ["0X2150BE95D2792715"]="f", -- vise-validate: model-hash
 ["0X727E1C14C82878A3"]="f", -- vise-validate: model-hash
 ["0XD80E285D1861B2DA"]="f", -- vise-validate: model-hash
 ["0X1B71C0464B576133"]="f", -- vise-validate: model-hash
 ["0X9A3A5AAAEE35D3E4"]="f", -- vise-validate: model-hash
 ["0X8C3E134C5C6799EE"]="f", -- vise-validate: model-hash
 ["0XCC485E52964117DD"]="f", -- vise-validate: model-hash
 ["0X307FDBB5E2D7B09B"]="f", -- vise-validate: model-hash
 ["0X8050969BEB47098F"]="f", -- vise-validate: model-hash
 ["0X6DB272CD165157FA"]="f", -- vise-validate: model-hash
 ["0X462CA4008CE9CB29"]="f", -- vise-validate: model-hash
 ["0X42F8BE656D5B90EA"]="f", -- vise-validate: model-hash
 ["0X8CFEEB080B4BD49E"]="f", -- vise-validate: model-hash
 ["0XF40449ACF1E3BEE4"]="f", -- vise-validate: model-hash
 ["0XC6ED32E34FA2199E"]="f", -- vise-validate: model-hash
 ["0X40022E97995816F1"]="f", -- vise-validate: model-hash
 ["0XFBC6586561543E14"]="f", -- vise-validate: model-hash
 ["0X8B01C97D337A33A0"]="f", -- vise-validate: model-hash
 ["0X89E2DCBE8C0DADB4"]="f", -- vise-validate: model-hash
 ["0XBF0D36F6D7DFAC0E"]="f", -- vise-validate: model-hash
 ["0X5937DFEB3631FAB4"]="f", -- vise-validate: model-hash
 ["0X1004A37EAECC10A3"]="f", -- vise-validate: model-hash
}
function Dispatch.candidate(t,at)
 local function reject(k) t.stats[k]=(t.stats[k] or 0)+1;return nil end
 local i=t.scan;t.scan+=1
 local angle=i*2.399963+(t.round-1)*.77
 local radius=({22,42,65,32,85,54,97,72})[1+i%8]
 local q=xyz(at.x+math.cos(angle)*radius,at.y+math.sin(angle)*radius,at.z)
 if i%3~=0 then
  local node,hd=Dispatch.node(q.x,q.y,q.z)
  if node then local d=if i%3==1 then 7 else -7;q=xyz(node.x+d*math.cos(hd),node.y+d*math.sin(hd),node.z) end
 end
 local h=closest(q,if i%3==0 then 16 else 18)
 if not h then return reject("empty") end
 if h==t.p or h==t.lastAmbient or t.ambientSeen[h] then return reject("repeat") end
 t.ambientSeen[h]=true
 if not alive(h) or valid(vehicle(h)) then return reject("vehicleOrDead") end
 if not Dispatch.civilians[model(h)] then
  if (t.stats.model or 0)<3 then vise.log("[taxi] SCAN excluded model="..model(h)) end
  return reject("model")
 end
 if n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=false then return reject("mission") end
 if n("PED::IS_PED_A_PLAYER","h->b",h)~=false then return reject("player") end
 if n("PED::IS_PED_ON_FOOT","h->b",h)~=true then return reject("notWalking") end
 if n("ENTITY::IS_ENTITY_VISIBLE","h->b",h)~=true then return reject("hidden") end
 if n("PED::IS_PED_FLEEING","h->b",h)~=false or n("PED::IS_PED_RAGDOLL","h->b",h)~=false or n("PED::IS_PED_IN_COMBAT","h,h->b",h,t.p)~=false or speed(h)>2.3 then return reject("unsafe") end
 local spot=pos(h);if not spot or distance(at,spot)<14 or distance(at,spot)>115 then return reject("range") end
 local road,head=Dispatch.node(spot.x,spot.y,spot.z)
 if not road then return reject("noNode") end
 if distance(road,spot)>18 then return reject("farRoad") end
 if math.abs(spot.z-road.z)>1.7 then return reject("height") end
 if distance(road,at)<10 then return reject("nearTaxi") end
 local lateral=(spot.x-road.x)*math.cos(head)+(spot.y-road.y)*math.sin(head)
 if math.abs(lateral)<2.5 then return reject("lane") end
 return h,spot,road,head
end
-- Confirmed past boarding areas, not passenger positions. Never route to a fabricated rider.
function Dispatch.guide(t,at)
 if t.searchZone then
  if distance(at,t.searchZone)<45 then
   gps(nil);t.failedArea=t.searchZone;t.searchZone=nil;t.noGuideUntil=t.shift.age+3
   vise.log("[taxi] search area reached")
  end
  return
 end
 if t.shift.age<(t.noGuideUntil or 0) or t.shift.age-t.searchStarted<2 then return end
 t.noGuideUntil=t.shift.age+2
 local best,limit=nil,2500
 local function consider(q)
  local d=distance(at,q)
  if d>130 and d<limit and (not t.failedArea or distance(q,t.failedArea)>140) then best=q;limit=d end
 end
 for _,q in ipairs(t.hubs or {}) do consider(q) end
 if not best then
  consider(xyz(-2101.93,-5584.10,5.03));consider(xyz(-3068.38,-6568.96,3.94))
 end
 if best and gps(best,false) then
  t.searchZone=best
  vise.log(string.format("[taxi] search area %.0fm, not a confirmed pickup",limit))
 end
end
function Dispatch.scan(t)
 if t.modelRequested then optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false end
 t.phase="ambient";t.time=0;t.poll=0;t.max=3;t.scan=0;t.ambientSeen={};t.stats={};t.round=1
 t.chatted=false;t.warned=false;t.rushed=false
 t.searchStarted=t.searchStarted or t.shift.age
 t.nextTry=.35
 vise.log("[taxi] parallel pickup search")
end
function Dispatch.scanReport(t)
 local out={}
 for k,v in pairs(t.stats) do table.insert(out,k.."="..v) end
 vise.log("[taxi] SCAN "..t.round.." probes="..t.scan.." "..table.concat(out," "))
end
local function requestClient(t,why)
 if t.modelRequested then
  optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false
 end
 while t.templateTry<#t.templates do
  t.templateTry+=1
  local client=t.templates[t.templateTry]
  t.riderHash=hash(client)
  vise.log(string.format("[taxi] template %d/%d %s %s (%s)",t.templateTry,#t.templates,client,t.riderHash,why))
  if optional("STREAMING::REQUEST_MODEL","u64->",t.riderHash) then
   t.modelRequested=true;t.phase="model";t.time=0;t.max=if t.templateTry==#t.templates then 12 else 5
   t.poll=0;t.refreshAt=2
   return
  end
 end
 pickupFailure(t,tr("model_failed"))
end
local function relocate(t,at,why)
 if t.modelRequested then
  optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false
 end
 t.siteTries+=1
 vise.log(string.format("[taxi] pickup site %d/6: %s",t.siteTries,why))
 if t.siteTries>=6 then
  if why=="no_sidewalk" or why=="pickup_occupied" or why=="too_close" then
   vise.log("[taxi] pickup sites exhausted; keeping shift active")
   retry(t,tr(why),false);t.max=1;return
  end
  pickupFailure(t,tr(why));return
 end
 t.phase="prepare";t.time=0;t.max=12;t.poll=.15;t.queueRetries=0
 local nextPos,h=point(at,math.max(155,t.level.pickup*(.78^t.siteTries)),t.pick,PICKUP_MIN_DISTANCE)
 if nextPos then t.pick,t.heading=nextPos,h end
end
local function riderSeat(t)
 if seat(t.v,t.seat)==t.rider then return t.seat end
 if vehicle(t.rider)==t.v then
  for _,i in ipairs({1,2,0}) do if seat(t.v,i)==t.rider then return i end end
 end
 return nil
end
-- Seat handles can flicker while entering. Never dismiss an occupant on one sample.
local function checkPassengers(t,at,k,dt)
 local v=t.v
 local live=alive(t.rider)
 local actual=live and riderSeat(t)
 local inside=live and vehicle(t.rider)==v
 if actual~=nil and live then t.seat=actual end
 if inside or (live and actual~=nil) then
  if t.recovering then t.recovering=false;t.grace=8;t.lastSample=nil;t.anchor=at;vise.log("[taxi] passenger back on board") end
  t.seatGap=0
 else
  t.seatGap+=dt
  if calmPassengers and t.phase=="ride" and live then
   if t.recovering then
    if k<1 and distance(at,t.pick)<16 and t.seatGap<18 then return false end
   elseif t.seatGap<4 then return false
   elseif not t.reboarded and t.stage==1 and t.time<=15 and k<1 and distance(at,t.pick)<16 and not valid(vehicle(t.rider)) then
    local near=pos(t.rider)
    local free=findSeat(t,t.seat) or findSeat(t)
    if near and distance(at,near)<15 and free~=nil then
     t.reboarded=true;t.recovering=true;t.seat=free;t.seatGap=0
     n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.rider,v,18000,free,1,0)
     vise.log("[taxi] calm: retry after early exit");hint(tr("boarding"));return false
    end
   end
  end
  if not t.recovering and t.seatGap<2.5 then return false end
  local spot=live and pos(t.rider)
  vise.log(string.format("[taxi] rider lost phase=%s seat=%d alive=%s gap=%.1f",t.phase,t.seat,tostring(live),t.seatGap))
  if spot and not t.reboarded and t.stage==0 and t.phase=="routing" and not t.friendRequest and not t.friend and not valid(vehicle(t.rider)) and k<1 and distance(at,spot)<15 and distance(at,t.pick)<16 then
   local free=findSeat(t,t.seat) or findSeat(t)
   if free~=nil then
    t.seat=free;t.seatRetry=true;t.reboarded=true;t.seatGap=0;t.seatedFor=0;startPlan(t);t.phase="board";t.time=0;t.max=21;t.drift=0
    n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.rider,v,18000,free,1,0)
    hint(tr("boarding"));return false
   end
  end
  retry(t,tr(if t.phase=="routing" then "lost_before" else "lost_en_route"),false);return false
 end
 if t.friend and t.stage>=1 and t.phase~="friendBoard" and (t.stage>1 or t.phase=="routing") then
  if alive(t.friend) and (seat(v,t.friendSeat)==t.friend or vehicle(t.friend)==v) then t.friendGap=0
  else
   t.friendGap+=dt
   if t.friendGap>=(if calmPassengers then 4 else 2.5) then retry(t,tr("lost_en_route"),false) end
   return false
  end
 end
 return true
end
-- Session-local IDs pair the intent with its readback, even across shifts.
local transactionId=0
local function walletCall(delta)
 local ok,value=optional("VISE::_ADD_CASH","u32,i64->i64",WALLET,delta)
 local amount=if ok then tonumber(value) else nil
 if amount and amount>=0 and amount<math.huge then return amount end
 return nil
end
local function pay(t)
 -- Never retry a write with an uncertain result. On success, cash is booked before stats.
 if t.paid then return end
 t.paid=true
 local q=t.quote
 local reward,tip=q.cash,q.tip
 if TEST_MODE then
  settle(t,q);retry(t,"TEST  +$"..reward,false);return
 end
 transactionId+=1
 local before=walletCall(0)
 local id="[taxi] TX id="..transactionId
 vise.log(id.." status=BEGIN fare="..(profile.done+1).." expected="..reward.." tip="..tip.." before="..tostring(before or "NA"))
 local reported=walletCall(reward) -- sole write; both zero calls are reads
 local after=walletCall(0)
 local delta=if before and after then after-before else nil
 local gap=if delta then delta-reward else nil
 local status="OK"
 if not reported then status="FAILED"
 elseif (gap and gap~=0) or (after and after~=reported) or (before and reported~=before+reward) then status="MISMATCH"
 elseif not delta then status="UNVERIFIED" end
 vise.log(id.." status="..status.." expected="..reward.." before="..tostring(before or "NA").." reported="..tostring(reported or "NA").." after="..tostring(after or "NA").." delta="..tostring(delta or "NA").." gap="..tostring(gap or "NA"))
 if status=="FAILED" or status=="MISMATCH" then endShift(tr("payment_unconfirmed"));return end
 settle(t,q);save()
 if t.life and t.speaker then profile.regulars=profile.regulars or {};profile.regulars[t.speaker]=(profile.regulars[t.speaker] or 0)+1 end
 retry(t,tr("payment",reward,tip,t.comfort,profile.done,profile.earned),false)
end
local function taxiModel(m)
 return m==hash("stanierg2") or m==hash("minivan") or m==hash("allander") or m==hash("vivanite") or m==hash("granger")
end
local function start(p,at)
 if not p or not at then hint(tr("story_driver")); return end
 if wanted(p)>0 then hint(tr("wanted")); return end
 local v=vehicle(p)
 if not exists(v) or seat(v,-1)~=p then hint(tr("driver")); return end
 local m=model(v)
 if not taxiModel(m) then hint("Taxi: Stanier G2 / Sojourn / Allander / Vivanite / Granger"); return end
 vise.log("[taxi] accepted model="..m)
 local roof=n("VEHICLE::_GET_LIGHTS_STATE","h,u32->b",v,ROOFLIGHT)
 if REQUIRE_TAXI_LIGHT and not roof then hint(tr("rooflight")); return end
 local missing={}
 if N.resolve then
  if not TEST_MODE and not N.resolve("VISE::_ADD_CASH") then table.insert(missing,"VISE::_ADD_CASH") end
  if not N.resolve("VISE::_CREATE_PED") then table.insert(missing,"VISE::_CREATE_PED") end
 end
 if #missing>0 then
   hint(tr("missing_bridge",table.concat(missing,", ")))
  return
 end
 if not TEST_MODE then
  local ok,cash=optional("VISE::_ADD_CASH","u32,i64->i64",WALLET,0)
  -- Empty wallets may lack a cash item. A positive fare can create it via VISE.
  if not ok or not tonumber(cash) or tonumber(cash)<-1 then hint(tr("wallet_unavailable")); return end
  if tonumber(cash)==-1 then vise.log("[taxi-leonida-service] Wallet empty or unavailable; credit only at drop-off.") end
 end
 report=nil
 session={shift=newShift(),p=p,v=v,model=m,phase="dispatch",time=0,max=0,previous=nil}
 if not roof then vise.log("[taxi-leonida-service] Panneau taxi non signalé : châssis compatible accepté.") end
 local started,reason=nextContract(session,at)
 if not started then endShift(reason or tr("no_pickup")) end
end
local stops={
 fr={"Appel privé","Vérification d’adresse","Attends ici","Retour du client","Attente"},
 en={"Private call","Checking address","Wait here","Boarding again","Wait bonus"},
 de={"Privatanruf","Adressprüfung","Hier warten","Steigt wieder ein","Wartebonus"},
 it={"Telefonata","Verifica indirizzo","Aspetta qui","Risale in taxi","Attesa"},
 ["es-ES"]={"Llamada privada","Ver dirección","Espera aquí","Vuelve a subir","Espera"},
 ["pt-BR"]={"Ligação pessoal","Ver endereço","Espere aqui","Embarcando","Espera"},
 pl={"Rozmowa","Sprawdza adres","Zaczekaj","Wsiada ponownie","Postój"},
 ru={"Личный звонок","Проверка адреса","Ждите здесь","Посадка","Ожидание"},
 ja={"電話中","住所確認","ここで待機","再乗車","待機"},ko={"개인 통화","주소 확인","대기하세요","재탑승","대기"},
 ["zh-CN"]={"私人电话","核对地址","原地等候","重新上车","等候"},["zh-TW"]={"私人電話","確認地址","原地等候","重新上車","等候"},
}
stops["es-MX"]=stops["es-ES"]
local function stopText() return stops[activeLocale] or stops.en end
-- Never perform a reset during boot, a generation switch, or a test session.
local function handleReset()
 if not resetEnabled then return false end
 local fr=activeLocale=="fr"
 local function cancel(msg)
  resetEnabled=false;resetPending=false;hint(msg);return true
 end
 if type(RESET_ID)~="number" or RESET_ID%1~=0 or RESET_ID<1 or RESET_ID>9999 or dirty then
  return cancel("RESET: invalid ID / unsaved stats")
 end
 local backup="Taxi Backup "..CAREER_PROFILE.." "..RESET_ID
 local ok,g,old,status=pcall(vise.gameui.save_get,backup)
 if not ok or g~=generation or status=="not_read" then return cancel("RESET: backup unavailable") end
 if old~=nil and old~="" then resetEnabled=false;resetPending=false;return false end
 if not resetPending then
  resetPending=true;resetTime=4
  hint((if fr then "Remise à zéro : " else "Reset: ")..CAREER_PROFILE.." ("..profile.done..") "..(if fr then "["..controls.label.."] confirmer sous 4 s" else "["..controls.label.."] confirm within 4s"))
  return true
 end
 local before=encode(profile)
 local copied,result=pcall(vise.gameui.save_set,backup,generation,before)
 if not copied or result~=true then return cancel("RESET: backup failed") end
 local fresh=decode(nil)
 local wrote,success=pcall(vise.gameui.save_set,SAVE,generation,encode(fresh))
 if not wrote or success~=true then return cancel("RESET: save failed") end
 profile=fresh
 return cancel(if fr then "Carrière réinitialisée. ["..controls.label.."] Démarrer" else "Career reset. ["..controls.label.."] Start")
end
local function tick(dt,action)
 local servicePressed=action=="service"
 if not validProfile or type(TEST_MODE)~="boolean" then
  if servicePressed then hint("Check CAREER_PROFILE / TEST_MODE") end
  return
 end
 if resetPending then
  resetTime-=dt
  if resetTime<=0 then resetPending=false;resetEnabled=false end
 end
 if report then
  report.left-=dt
  if report.left<=0 or servicePressed then report=nil end
 end
 if not servicePressed and not session and not report then return end
 if not loadProfile() then resetPending=false;if servicePressed then hint(tr("save_loading")) end; return end
 if vise.gameui and vise.gameui.mission_flag then
  local ok,story=pcall(vise.gameui.mission_flag)
  if ok and story==true then
   resetPending=false;report=nil
   if not session then if servicePressed then hint(tr("free_roam")) end;return end
   if not session.storyFor then vise.log("[taxi] story flag pending: "..session.phase) end
   session.storyFor=(session.storyFor or 0)+dt
   if session.storyFor>=1.5 then vise.log("[taxi] story flag confirmed");endShift(tr("story_started")) end
   return -- suspend passenger tasks and fare clock until confirmed or cleared
  elseif session and session.storyFor then
   vise.log(string.format("[taxi] story flag cleared after %.2fs",session.storyFor))
   session.storyFor=nil;session.lastSample=nil;session.sample=0
  end
 end
 if servicePressed and session then
  local shift=session.shift
  if dirty then save() end
  endShift(tr("shift_end"));report=shift;report.left=14;flashTime=0;return
 end
 if report then return end
 local p=n("PLAYER::GET_PLAYER_PED","i32->h",0)
 local at=alive(p) and pos(p) or nil
 if servicePressed then
  if not handleReset() then start(at and p,at) end
  return
 end
 local t=session
 if not t then return end
 t.shift.age+=dt
 if not at or p~=t.p or not alive(t.v) then endShift(tr("unavailable")); return end
 if vehicle(p)~=t.v or seat(t.v,-1)~=p then
  t.lost=(t.lost or 0)+dt
  if t.lost>5 then endShift(tr("driver_left")) end
  return
 end
 t.lost=0
 if t.phase=="ride" and t.life then Life.ped(t,p,pos(t.v) or at,speed(t.v),dt) end
 if wanted(p)>0 then endShift(tr("police_lost")); if profile.streak>0 then profile.streak=0;save() end; return end
 local v=t.v; local k=speed(v); at=pos(v) or at;t.carPos=at
 nav.watch(dt)
 Dispatch.cache(t,at)
 t.time+=dt
 if t.phase=="dispatch" then
  if t.time>=t.max then t.paid=false;local started,reason=nextContract(t,at);if not started then endShift(reason or tr("no_route")) end end; return
 end
 if t.phase=="board" then
  if not alive(t.rider) then vise.log("[taxi] rider unavailable during boarding");pickupFailure(t,tr("npc_gone"));return end
  -- Only cache geometry here. Keep pickup GPS, passenger tasks and fare time intact.
  if not t.dropPlan and t.routeTries<18 and t.time>=t.planPoll and k<1 then
   t.planPoll=t.time+.12;probePlan(t,at)
  end
  local actual=riderSeat(t)
  if actual~=nil and vehicle(t.rider)==v then
   t.seatedFor+=dt
   if t.seatedFor<.12 then return end
   t.seat=actual;t.pickupFailures=0
   if t.ambient and not t.reboarded and t.pickRoad then
    t.hubs=t.hubs or {};table.insert(t.hubs,t.pickRoad);if #t.hubs>6 then table.remove(t.hubs,1) end
   end
   if not t.reboarded then speak(t,"arrival",true) end
   t.health=n("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",v)
   routing(t);depart(t,at);return
  end
  t.seatedFor=0
  local gap=distance(at,t.walkOrigin or t.pick)
  t.drift=if k>2.5 or gap>(if t.walkOrigin then 4 else 19) then t.drift+dt else 0

  if t.drift>=(if calmPassengers then 3 else 1.5) or gap>27 then
   vise.log(string.format("[taxi] left pickup: %.1f m/s, %.1f m from marker",k,gap))
   retry(t,tr("board_failed"),true);return
  end
  if not t.seatRetry and t.time>=18.5 and k<1 and gap<=16 and not valid(vehicle(t.rider)) then
   local free=findSeat(t,t.seat) or findSeat(t)
   if free~=nil then
    startPlan(t);t.seatRetry=true;t.seat=free;t.time=0;t.max=21
    vise.log("[taxi] retry boarding, seat="..free)
    n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.rider,v,18000,free,1,0)
   end
  end
  if t.time>t.max then vise.log("[taxi] boarding timed out, seat="..t.seat);pickupFailure(t,tr("seat_missing")) end
  return
 end
 if t.time>t.max and t.phase=="ride" and not t.curbGrace and k<1 and distance(at,t.target)<=5 then
  t.curbGrace=true;t.max+=2
 end
 if t.time>t.max then
  vise.log("[taxi] timeout: "..t.phase)
  if t.phase=="exit" then retry(t,tr("timeout"),false)
  elseif t.phase=="model" then requestClient(t,"previous model timed out")
  elseif t.phase=="spawn" then pickupFailure(t,tr("spawn_missing"))
  elseif t.phase=="ambient" then
   Dispatch.scanReport(t)
   if t.modelRequested then optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false end
   local q,h=point(at,185,nil,PICKUP_MIN_DISTANCE)
   if q then
    t.pick=q;t.heading=h;t.phase="prepare";t.siteTries=0;t.queueRetries=0;t.time=0;t.max=12;t.poll=0
    vise.log("[taxi] retry creation on nearby road")
   else Dispatch.scan(t) end
  elseif t.phase=="routing" then
   if not t.dropPlan then vise.log(string.format("[taxi] range rank=%d requested=%.0fm selected=none probes=%d",t.rank,t.radius,t.routeTries)) end
   retry(t,if t.routeWarned then tr("route_blocked") else tr("no_curb"),false)
  else retry(t,tr("timeout"),true) end
  return
 end
 if t.phase=="prepare" then
  if t.time<t.poll then return end
  local spawn,head=curb(t,at)
  if not spawn then relocate(t,at,"no_sidewalk");return end
  t.templates=table.clone(CLIENTS);t.templateTry=0
  for j=#t.templates,2,-1 do
   local i=math.random(j);t.templates[j],t.templates[i]=t.templates[i],t.templates[j]
  end
  if t.lastReject and hash(t.templates[1])==t.lastReject then t.templates[1],t.templates[2]=t.templates[2],t.templates[1] end
  t.spawn=spawn;t.spawnHead=head
  t.chatted=false;t.warned=false;t.rushed=false
  requestClient(t,"pickup")
  vise.log("[taxi-leonida-service] Préparation du client à "..string.format("%.0f m.",distance(at,t.pick)))
 elseif t.phase=="model" then
  if t.time<t.poll then return end;t.poll=t.time+0.2
  local checked,loaded=optional("STREAMING::HAS_MODEL_LOADED","u64->b",t.riderHash)
  if not checked then requestClient(t,"load check failed");return end
  if not loaded then
   if t.time>=t.refreshAt then
    t.refreshAt=t.time+2
    optional("STREAMING::REQUEST_MODEL","u64->",t.riderHash)
   end
   return
  end
  if distance(at,t.pick)<PICKUP_MIN_DISTANCE then relocate(t,at,"too_close");return end
  local spawn=t.spawn
  if closest(spawn,8) then relocate(t,at,"pickup_occupied");return end
  local ok,accepted=optional("VISE::_CREATE_PED","u64,v3,f32->i32",t.riderHash,spawn.x,spawn.y,spawn.z,t.spawnHead)
  if ok and accepted==0 and t.queueRetries<2 then t.queueRetries+=1;t.poll=t.time+.14;return end
  if ok and accepted==0 then t.lastReject=t.riderHash;Dispatch.scan(t);return end
  if not ok or accepted~=1 then pickupFailure(t,tr("create_refused"));return end
  local group=if t.templates[t.templateTry]:sub(1,4)=="a_f_" then "f" else "m"
  t.speaker=cast[group][rotate(group,#cast[group])]
  vise.log(string.format("[taxi] template ready %s after %.2fs",t.riderHash,t.time))
  t.phase="spawn";t.time=0;t.max=14;t.poll=0
  vise.log("[taxi-leonida-service] Création client acceptée : "..t.riderHash)
 elseif t.phase=="spawn" or t.phase=="ambient" then
  if t.time<t.poll then return end
  local rider
  if t.phase=="ambient" then
   Dispatch.guide(t,at)
   -- Never re-submit after a task was accepted. Rotate models on explicit 0 only.
   if t.time>=t.nextTry and (t.modelRequested or t.templateTry<#t.templates) and distance(at,t.pick)>=PICKUP_MIN_DISTANCE and distance(at,t.pick)<500 then
    if not t.modelRequested then
     t.templateTry+=1;t.riderHash=hash(t.templates[t.templateTry])
     t.modelRequested=optional("STREAMING::REQUEST_MODEL","u64->",t.riderHash)
     t.tryExpiry=t.time+.65;t.nextTry=t.time+.08
    else
     local checked,ready=optional("STREAMING::HAS_MODEL_LOADED","u64->b",t.riderHash)
     if checked and ready and not closest(t.spawn,8) then
      local ok,res=optional("VISE::_CREATE_PED","u64,v3,f32->i32",t.riderHash,t.spawn.x,t.spawn.y,t.spawn.z,t.spawnHead)
      vise.log("[taxi] parallel create "..t.riderHash.." result="..tostring(res))
      if ok and res==1 then
       local group=if t.templates[t.templateTry]:sub(1,4)=="a_f_" then "f" else "m"
       t.speaker=cast[group][rotate(group,#cast[group])]
       if t.searchZone then gps(nil);t.searchZone=nil end
       t.phase="spawn";t.time=0;t.max=14;t.poll=0;return
      end
      t.lastReject=t.riderHash
     end
     if ready or not checked or t.time>=t.tryExpiry then
      optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false;t.nextTry=t.time+.5
     else t.nextTry=t.time+.1 end
    end
   end
   if t.scan>=96 then
    Dispatch.scanReport(t);t.round+=1;t.scan=0;t.ambientSeen={};t.stats={}
   end
   t.poll=t.time+.04
   local ok,h,spot,road,head
   for _=1,4 do
    ok,h,spot,road,head=pcall(Dispatch.candidate,t,at)
    if not ok or h or t.scan>=96 then break end
   end
   if not ok then vise.log("[taxi] SCAN unavailable "..tostring(h));pickupFailure(t,tr("create_refused"));return end
   if not h then return end
   local group=Dispatch.civilians[model(h)]
   if not group or n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=false then return end
   n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",h,true,false)
   if n("ENTITY::IS_ENTITY_A_MISSION_ENTITY","h->b",h)~=true then t.stats.claim=(t.stats.claim or 0)+1;return end
   if t.modelRequested then optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false end
   t.rider=h;t.ambient=true;t.lastAmbient=h;rider=h
   t.pick=road;t.pickRoad=road;t.heading=head;t.spawn=spot;t.spawnHead=head;t.riderHash=model(h)
   t.speaker=cast[group][rotate(group,#cast[group])]
   vise.log(string.format("[taxi] AMBIENT selected model=%s scan=%.2fs probes=%d",t.riderHash,t.time,(t.round-1)*96+t.scan))
  else
   t.poll=t.time+.15
   rider=closest(t.spawn,3)
   if not rider or rider==p or not alive(rider) or model(rider)~=t.riderHash then return end
   t.rider=rider
   optional("ENTITY::SET_ENTITY_VISIBLE","h,b->",rider,true)
   optional("ENTITY::SET_ENTITY_ALPHA","h,i32,b->",rider,255,false)
   n("ENTITY::SET_ENTITY_AS_MISSION_ENTITY","h,b,b->",rider,true,true)
   optional("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","u64->",t.riderHash);t.modelRequested=false
  end
  t.searchZone=nil;t.phase="waiting";t.time=0;t.max=math.max(45,Dispatch.length(at,t.pick)/9+38);t.hold=0
  calmEvents(rider,true)
  optional("TASK::TASK_STAND_STILL","h,i32->",rider,math.ceil(t.max*1000))
  if not gps(t.spawn or t.pick,true) then endShift(tr("pickup_cancelled"));return end
  t.zone=Dispatch.zone(t.pick)
  startPlan(t);t.lastMarker=t.spawn
  local rough=t.radius
  if t.kind~=1 and t.kind~=5 then
   local plan=roadPlan(t,t.pick,t.radius)
   if plan then t.preview=plan;rough=Dispatch.length(t.pick,plan.at) end
  end
  if t.level.stops==1 and t.kind~=5 then
   t.offer=string.format("~%.1f km / ~$%d",rough/1000,math.floor((t.level.base+math.floor(rough/24)+2*math.floor(level(profile.xp)/5))*t.mult))
  end
  vise.log("[taxi] dispatch: "..t.zone.." "..(t.offer or "multi"))
  brief(t,tr("pickup_ready",tr(t.level.name),t.rank,profile.streak))
  speak(t,"pickup",true)
 elseif t.phase=="waiting" then
  if not alive(t.rider) then pickupFailure(t,tr("npc_gone"));return end
  if not t.preview and t.kind~=1 and t.kind~=5 and t.routeTries<3 and t.time>=t.planPoll then
   t.routeTries+=1;t.planPoll=t.time+.35;t.preview=roadPlan(t,t.pick,t.radius)
  end
  local gap=distance(at,t.pick)
  local spot=if gap<45 then pos(t.rider) else nil
  if spot and not t.signal then
   t.signal=true;t.pulse=0;t.markerTick=0
   vise.log("[taxi] hail: pickup in sight")
  end
  if t.signal then
   t.pulse+=dt
   if spot and ownWaypoint and t.pulse>=(t.markerTick or 0) then
    t.markerTick=t.pulse+.35
    if t.lastMarker and distance(spot,t.lastMarker)>1 and distance(spot,t.pick)<=22 then
     if nav.move(spot) then t.lastMarker=spot end
    end
   end
  end
  local near=spot and distance(at,spot)<=20 and math.abs(at.z-spot.z)<2 and math.abs(at.z-t.pick.z)<2
  local extended=gap>12
  if extended and near then
   local nx,ny=math.cos(t.heading),math.sin(t.heading)
   local client=(spot.x-t.pick.x)*nx+(spot.y-t.pick.y)*ny
   local cab=(at.x-t.pick.x)*nx+(at.y-t.pick.y)*ny
   if (client>1 and cab< -2) or (client< -1 and cab>2) then near=false end
  end
  t.hold=if near and gap<=30 and (not extended or k<.5) and k<1 then t.hold+dt else 0
  if t.hold<0.7 then return end
  t.seat=findSeat(t)
  if t.seat==nil then retry(t,tr("seat_busy"),false);return end
  if extended then t.walkOrigin=at end
  if t.preview and Dispatch.node(t.preview.at.x,t.preview.at.y,t.preview.at.z) and distance(at,t.preview.at)>=t.preview.minimum+32 and distance(at,t.preview.at)<=t.radius*1.15 then
   t.dropPlan=t.preview;t.dropPlan.origin=at;t.dropPlan.stamp=0;t.routeTries=1
  end
  t.preview=nil;t.planPoll=0;t.phase="board";t.time=0;t.max=22
  n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.rider,v,18000,t.seat,1,0)
  brief(t,tr("boarding"))
 elseif t.phase=="routing" then
  if not checkPassengers(t,at,k,dt) then return end
  depart(t,at)
 elseif t.phase=="friendBoard" then
  if not checkPassengers(t,at,k,dt) then return end
  if not alive(t.friend) then retry(t,tr("npc_gone"),false);return end
  if k>2.5 or distance(at,t.park)>6 then retry(t,tr("board_failed"),true);return end
  if seat(v,t.friendSeat)==t.friend and vehicle(t.friend)==v then
   t.extra=50;routing(t);depart(t,at);speak(t,"stop",true);hint(trip()[10].." +$50")
  end
 elseif t.phase=="ride" then
  if not checkPassengers(t,at,k,dt) then return end
  if t.friend and t.stage==1 and not alive(t.friend) then retry(t,tr("npc_gone"),false);return end
  track(t,at,k,dt)
  local health=n("VEHICLE::GET_VEHICLE_BODY_HEALTH","h->f32",v)
  -- Body health may be exposed in normalized units or thousandths.
  local scale=if t.health>1.5 then 1000 else 1
  local drop=(t.health-health)/scale
  if drop>=.02 or health/scale<=.12 then
   t.damageFor+=dt
   if t.damageFor>=.35 then
    if health/scale<=.12 then vise.log("[taxi] critical body health: "..health);endShift(tr("damage"));return end
    local loss=math.min(40,drop*(if t.person==4 then 110 else 90))
    if calmPassengers then loss*=0.5 end
    t.hit=true;t.damageLoss+=loss;t.comfort=math.max(0,t.comfort-loss)
 t.life.rough=true;Life.say(t,"crash")
    vise.log(string.format("[taxi] damage %.4f -> %.4f loss=%.1f damageTotal=%.1f comfort=%.1f",t.health,health,loss,t.damageLoss,t.comfort))
    t.health=health;t.damageFor=0
   end
  else t.damageFor=0 end
  -- Compare speed, not velocity vectors: a bend is not a hard stop.
  t.sample+=dt;t.grace=math.max(0,t.grace-dt)
  if t.sample>=.35 then
   if t.lastSample and t.grace<=0 and t.lastSample>=12 and t.lastSample-k>=5 and (t.lastSample-k)/t.sample>=12 and drop<.02 then
    local loss=if t.person==3 or t.person==9 then 3 else 2
    if calmPassengers then loss=1 end
    t.jerk=true;t.comfort=math.max(0,t.comfort-loss);t.grace=4
 t.life.rough=true;Life.say(t,"brake")
    vise.log(string.format("[taxi] hard brake %.1f -> %.1f m/s over %.2fs comfort=%.1f",t.lastSample,k,t.sample,t.comfort))
   end
   t.lastSample=k;t.sample=0
  end
  quote(t)
  Life.tick(t,at,k,dt)







  if t.damageLoss>100-t.level.minimum then vise.log(string.format("[taxi] cancelled: damage loss %.1f threshold %d",t.damageLoss,100-t.level.minimum));retry(t,tr("rough_drive"),true);return end
  if t.kind==3 and t.stage==t.level.stops and not t.attempted and distance(at,t.target)<=math.max(125,t.direct*.5) then
   t.attempted=true
   local alternate=roadPlan(t,at,math.max(floors[t.rank]+220,t.radius*.85))
 if not alternate and t.rank==5 then alternate=Dispatch.vip(t,at) end
   local dest=alternate and alternate.at
   if dest and distance(dest,t.target)>120 and distance(at,dest)>100 then
    if not gps(dest) then retry(t,tr("route_blocked"),false);return end
    t.rawDistance+=distance(at,dest)-distance(at,t.target)
    t.dropPlan=alternate;t.target=dest;t.place=alternate.place or Dispatch.zone(dest);logRange(t,alternate,"redirect")
    t.budget-=math.max(0,t.max-t.time)
    t.max=limit(t,at,dest);remember(t,at,dest);t.time=0;t.hold=0
    openLeg(t,at,dest)
    Life.say(t,"redirect")
    t.changed=true;t.extra=35;quote(t);hint(trip()[3].."   +$35");return
   end
  end
  if not refine(t,at) then return end
  local plan=t.dropPlan
  local progress=((at.x-plan.road.x)*math.cos(plan.heading)+(at.y-plan.road.y)*math.sin(plan.heading))/plan.lateral
  t.hold=if distance(at,t.target)<=5 and progress>=0.5 and k<1 then t.hold+dt else 0
  if t.hold<1 then return end
  if t.kind==1 and t.stage==1 then
   if not alive(t.friend) then retry(t,tr("npc_gone"),false);return end
   if valid(seat(v,t.friendSeat)) then t.friendSeat=findSeat(t) end
   if not t.friendSeat then retry(t,tr("seat_busy"),false);return end
   t.park=at;t.phase="friendBoard";t.time=0;t.max=22;gps(nil)
   n("TASK::TASK_ENTER_VEHICLE","h,h,i32,i32,f32,i32->",t.friend,v,18000,t.friendSeat,1,0)
   hint(trip()[6]);return
  end
  if t.deadline and t.time<=t.deadline then t.extra=65 end
  t.arrived=true;t.parking=distance(at,t.target);quote(t)
  if t.friend then n("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",t.friend,v,0,ZERO,0,0) end
  t.phase="exit";t.time=0;t.max=12;gps(nil)
  n("TASK::TASK_LEAVE_VEHICLE","h,h,i32,h,u64,i32->",t.rider,v,0,ZERO,0,0)
  brief(t,tr("arrived"))
  if not t.life.runner then speak(t,"bye",true) end
 elseif t.phase=="exit" then
  if not alive(t.rider) then retry(t,tr("npc_gone"),false);return end
  if k>2.5 or distance(at,t.target)>16 then retry(t,tr("dropoff_interrupted"),true);return end
  if t.friend and (not alive(t.friend) or seat(v,t.friendSeat)==t.friend or vehicle(t.friend)==v) then return end
  if seat(v,t.seat)~=t.rider and vehicle(t.rider)~=v then
   if t.life and t.life.runner then
    Life.say(t,"runner")
    if alive(t.rider) then optional("TASK::TASK_FLEE_PED","h,h,i32,u64->",t.rider,p,0,0) end
    vise.log("[taxi] fare evasion: no wallet transaction")
    retry(t,Life.text("Client parti sans payer !","Fare dodger!"),false);return
   end
   optional("TASK::TASK_WANDER_STANDARD","h,f32,i32->",t.rider,1,0)
   if t.friend then optional("TASK::TASK_WANDER_STANDARD","h,f32,i32->",t.friend,1,0) end
   pay(t)
  end
 end
end
-- Draw only from tick state. No engine calls on the render thread.
local labels={
 en={"Finding a passenger","Pick up passenger","Stay stopped","Finding a stop","Pull over at the curb","Let passenger out","Next fare","Comfort","Streak","Return to taxi","End"},
 fr={"Recherche client","Rejoins le client","Reste à l’arrêt","Recherche d’un arrêt","Gare-toi côté trottoir","Laisse descendre","Prochaine course","Confort","Série","Retourne au taxi","Fin"},
 de={"Fahrgast gesucht","Fahrgast abholen","Stehen bleiben","Haltepunkt gesucht","Am Straßenrand halten","Aussteigen lassen","Nächste Fahrt","Komfort","Serie","Zurück zum Taxi","Ende"},
 it={"Ricerca cliente","Raggiungi il cliente","Resta fermo","Ricerca fermata","Accosta","Lascia scendere","Prossima corsa","Comfort","Serie","Torna al taxi","Fine"},
 ["es-ES"]={"Buscando cliente","Recoge al pasajero","No te muevas","Buscando parada","Para junto al bordillo","Deja que baje","Siguiente viaje","Comodidad","Racha","Vuelve al taxi","Fin"},
 ["es-MX"]={"Buscando cliente","Recoge al pasajero","No te muevas","Buscando parada","Oríllate a la banqueta","Deja que baje","Próximo viaje","Comodidad","Racha","Vuelve al taxi","Fin"},
 ["pt-BR"]={"Buscando cliente","Busque o passageiro","Fique parado","Buscando parada","Encoste na calçada","Deixe desembarcar","Próxima corrida","Conforto","Sequência","Volte ao táxi","Fim"},
 pl={"Szukanie pasażera","Odbierz pasażera","Nie ruszaj","Szukanie postoju","Zjedź na pobocze","Pozwól wysiąść","Następny kurs","Komfort","Seria","Wróć do taksówki","Koniec"},
 ru={"Поиск пассажира","Заберите пассажира","Не трогайтесь","Поиск остановки","К обочине","Дайте выйти","Новая поездка","Комфорт","Серия","Вернитесь в такси","Стоп"},
 ja={"乗客を検索中","乗客を迎えに行く","停車して待つ","停車場所を検索中","路肩に停車","降車を待つ","次の乗客","快適度","連続成功","タクシーに戻る","終了"},
 ko={"승객 검색 중","승객에게 이동","정차 유지","정차 지점 검색","길가에 정차","하차 대기","다음 운행","승차감","연속 성공","택시로 복귀","종료"},
 ["zh-CN"]={"寻找乘客","接乘客","保持停车","寻找停车点","靠边停车","等待乘客下车","下一单","舒适度","连胜","返回出租车","结束"},
 ["zh-TW"]={"尋找乘客","接乘客","保持停車","尋找停車點","靠邊停車","等待乘客下車","下一單","舒適度","連勝","返回計程車","結束"},
}
local phaseIndex={friendBoard=15,stepOut=12,errand=13,returning=14,waiting=2,board=3,routing=4,ride=5,exit=6,dispatch=7}
local function state(t)
 local l=labels[activeLocale] or labels.en
 local i=if t.lost>0 then 10 else phaseIndex[t.phase] or 1
 local seconds=if i==10 then 5-t.lost elseif t.phase=="dispatch" then t.max-t.time elseif i==2 or i==5 or i==7 or i==13 then t.max-t.time else nil
 local left=seconds and math.max(0,math.ceil(seconds))
 local clock=left and string.format("%02d:%02d",math.floor(left/60),left%60) or "--:--"
 local dest=if i==2 then t.pick elseif i==5 then t.target elseif i==1 then t.searchZone else nil
 local meters=dest and t.carPos and distance(t.carPos,dest)
 local dist=if not meters then "" elseif meters>=1000 then string.format("%.1f km",meters/1000) else string.format("%.0f m",meters)
 local stage=if i==5 then string.format("  %d/%d",t.stage,t.level.stops) else ""
 local action=if i==5 and meters and meters>35 then "GPS" else l[i]
 if t.searchZone and i==1 then
  action=if activeLocale=="fr" then "Zone de recherche GPS" elseif activeLocale=="en" then "Search area GPS" else l[1].." GPS"
 end
 if i==12 then action=l[6] elseif i==13 then action=stopText()[t.reason].." / "..stopText()[3] elseif i==14 then action=stopText()[4] end
 if i==15 then action=trip()[6]
 elseif i==13 and t.kind==2 then action=trip()[if t.time<13 then 7 else 8]
 elseif i==13 and t.kind==5 then action=trip()[11].." +$"..math.floor(t.still+.001)*4
 elseif i==5 and t.kind and meters and meters>35 then
  if t.kind==1 and t.stage==1 then action=trip()[1]
  elseif t.kind==2 and t.stage==1 then action=trip()[2]
  elseif t.kind==5 then action=trip()[if t.stage==1 then 5 else 9]
  elseif t.changed then action=trip()[3]
  elseif t.deadline and t.time<t.deadline then action=trip()[10].." +$65 / "..math.ceil(t.deadline-t.time).."s" end
 end
 return action..stage,clock,dist,seconds,i,l
end
local ui=vise.ui
local gold,white,mint,red,dim={1,.76,.22},{.98,.98,1},{.32,.91,.74},{1,.33,.29},{.72,.79,.87}
local ink,rail={.035,.055,.095},{.18,.23,.30}
local digits={['0']='abcdef',['1']='bc',['2']='abdeg',['3']='abcdg',['4']='bcfg',['5']='acdfg',['6']='acdefg',['7']='abc',['8']='abcdefg',['9']='abcdfg',['-']='g'}
local segments={a={1,0,14,3},b={14,2,3,13},c={14,17,3,13},d={1,29,14,3},e={0,17,3,13},f={0,2,3,13},g={1,14.5,14,3}}
local function readHudScale()
 local ok,v=pcall(function() return vise.storage.get("hud_scale") end)
 return if ok and type(v)=="number" and v==v and math.abs(v)<math.huge then math.clamp(v,.75,2) else 1
end
local hudScale=readHudScale()
vise.log("[taxi] HUD scale: "..hudScale.." / PlayStation L1 or Xbox LB + D-pad Up/Down/Left (larger/smaller/reset) / Ctrl+Up, Ctrl+Down, Ctrl+0")
local function panelScale(w,h,fh)
 local base=math.max(math.clamp(h/1000,.84,1.65),fh/19)
 return math.min(base*hudScale,h*.9/426,w*.92/420)
end
local function drawPanel(scale,font)
 local function measure(str) return ui.measure_text(str,font) end
 local w,h=ui.viewport_size()
 if w<400 or h<520 then return end
 local t=session
 local note=flashTime>0 and flash or nil
 if t and t.result then note=nil end
 if not t and not note and not report then hudAge=0;return end
 local _,fh=measure("TAXI")
 if not fh or fh<=0 then return end
 local s=math.max(scale,fh/19)
 local width=math.min(w-32,math.max(342*s,fh*22))
 local x,y=math.max(8,w-width-math.min(0.035*w,64)),h*.065
 local pad=15*s;local inner=width-2*pad
 local function box(a,b,c,d,col,alpha,r)
  if c>0 then ui.draw_rect(x+a,y+b,c,d,col[1],col[2],col[3],alpha or 1,r or 0) end
 end
 local function text(a,b,str,col,right)
  local tw=measure(str)
  ui.draw_text(x+a-(right and tw or 0),y+b,str,col[1],col[2],col[3],1,font)
 end
 local function wrap(str)
  local rows={};local line=""
  for ch in str:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
   if measure(line..ch)>inner then
    local prefix,tail=line:match("^(.+) (.-)$")
    if not prefix or #prefix<#line*.55 then prefix,tail=line,"" end
    table.insert(rows,prefix);line=tail
   end
   if line~="" or ch~=" " then line..=ch end
  end
  table.insert(rows,line);return rows
 end
 local rows=note and wrap(note) or {}
 local wds=words()
 local function pair(row,left,right,color)
  local limit=inner-measure(right)-8*s
  if measure(left)>limit then
   local short=""
   for ch in left:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    if measure(short..ch.."..")>limit then break end
    short..=ch
   end
   left=short..".."
  end
  text(pad,row*s,left,dim);text(width-pad,row*s,right,color or white,true)
 end
 local lv=level(profile.xp)
 local function progress(row)
  local frac=if lv==50 then 1 else (profile.xp-threshold(lv))/(threshold(lv+1)-threshold(lv))
  box(pad,row*s,inner,3*s,rail);box(pad,row*s,inner*frac,3*s,gold)
 end
 if report then
  local r=report
  box(0,0,width,426*s,ink,.96,9*s);box(0,0,4*s,426*s,gold)
  pair(12,wds[16],string.format("%02d:%02d",math.floor(r.age/60),math.floor(r.age%60)),gold)
  pair(42,wds[17].." / "..wds[18],r.done.." / "..r.riders)
  pair(68,wds[19].." / "..wds[28],r.perfect.." / "..r.failed)
  pair(94,wds[20].." / km",r.peak..string.format(" / %.2f",r.meters/1000))
  pair(120,wds[23],"$"..r.tips)
  pair(146,wds[21],"+$"..r.earned.."   +"..r.xp.." XP",mint)
  progress(175)
  pair(186,wds[22].."   "..rating(profile),wds[24].." "..(if lv>r.first then r.first.." > " else "")..lv,gold)
  pair(212,wds[17].." / "..wds[18],profile.done.." / "..profile.riders)
  pair(238,wds[19].." / "..wds[28],profile.perfect.." / "..profile.failed)
  pair(264,wds[20].." / km",profile.peak..string.format(" / %.2f",profile.meters/1000))
  pair(290,wds[29],"$"..profile.best)
  pair(316,wds[23],"$"..profile.tips)
  pair(342,wds[21],"$"..profile.earned,mint)
  pair(368,wds[24].." "..lv,profile.xp..(if lv<50 then " / "..threshold(lv+1) else "").." XP",gold)
  pair(394,if dirty then wds[25] else badge.."  /  LEONIDA","["..controls.label.."]   "..math.ceil(r.left).." s",if dirty then red else dim)
  hudAge=0;return
 end
 local base=if t and t.person then 279*s elseif t then 155*s else 0
 local capacity=math.max(0,math.floor((h-y-base-pad*1.7-8)/(fh+3)))
 if #rows>capacity then
  while #rows>capacity do table.remove(rows) end
  if capacity>0 then rows[capacity]="..." end
 end
 local total=base+(note and (#rows*(fh+3)+pad*1.7) or 0)
 box(0,0,width,total,ink,.92,9*s);box(0,0,4*s,total,gold,1,2*s)
 if t then
  local action,clock,dist,sec,index,l=state(t)
  local tint=if index==7 then mint elseif sec and sec<=10 then red elseif sec and sec<=20 then gold else white
  local title=badge.."  /  "..tr(t.level.name).."  "..t.rank.."/5"
  if measure(title)+measure("["..controls.label.."] "..l[11])+pad>inner then title=badge.."  /  "..t.rank.."/5" end
  text(pad,10*s,title,gold)
  text(width-pad,10*s,"["..controls.label.."] "..l[11],dim,true)
  local a=pad
  for j=1,#clock do
   local c=clock:sub(j,j)
   if c==":" then
    for _,v in ipairs({8,20}) do box(a+2*s,(42+v)*s,4*s,4*s,tint,1,s) end
    a+=12*s
   else
    for key in digits[c]:gmatch(".") do
     local g=segments[key];box(a+g[1]*s,(42+g[2])*s,g[3]*s,g[4]*s,tint,1,s)
    end
    a+=22*s
   end
  end
  if t.person and t.quote and (index==5 or index==6 or t.result) then
   text(width-pad,39*s,"$"..t.quote.cash,mint,true)
   text(width-pad,60*s,if t.result then "+"..t.result.xp.." XP" else dist,white,true)
  else text(width-pad,49*s,dist,white,true) end
  box(pad,84*s,inner,4*s,rail);if sec then box(pad,84*s,inner*math.clamp(sec/(index==10 and 5 or t.max),0,1),4*s,tint) end
  if measure(action)>inner then action=wrap(action)[1] end
  text(pad,96*s,action,white)
  local comfort=math.clamp(t.comfort,0,100)
  local quality=if comfort<=t.level.minimum+10 then red elseif comfort<85 then gold else mint
  text(pad,124*s,string.format("%s  %.0f%%",l[8],comfort),quality)
  text(width-pad,124*s,l[9].."  "..profile.streak,dim,true)
  if t.person then
   progress(151)
   pair(160,if dirty then wds[25] else wds[24].." "..lv.."   "..rating(profile),wds[17].." "..t.shift.done.."   $"..t.shift.earned,if dirty then red else gold)
   local q=t.quote
   if t.result then
    pair(188,wds[t.person],t.result.stars.."/5   "..string.format("x%.1f",t.mult),mint)
    pair(215,(if t.result.up then wds[24].." "..lv.." !  " else "")..wds[23],"+$"..q.tip,gold)
    pair(242,wds[20].."  "..profile.peak,string.format("%.2f km",t.meters/1000))
   elseif t.phase=="dispatch" then
    pair(188,wds[21],"$"..t.shift.earned,mint)
    pair(215,wds[22],profile.xp.." XP")
    pair(242,wds[20],tostring(profile.peak))
   else
    local g=goals[t.person]
    local color=if not q or q.pending then gold elseif q.met then mint else red
    pair(188,wds[t.person]..(if not q or q.pending or g[2]>0 then "   +$"..g[6] else ""),string.format("x%.1f",t.mult)..(if q and index~=5 and index~=6 then "  $"..q.cash else ""),mint)
    local current=if g[2]>0 then t.used.."%" elseif g[3]>0 and t.stage==t.level.stops and t.target and t.carPos and distance(t.target,t.carPos)<50 then string.format("%.1f m",distance(t.target,t.carPos)) else ""
    local goal=goalText(t.person)
    if measure(goal)+measure(current)+8*s>inner then current="" end
    pair(215,goal,if current~="" then current elseif q and not q.pending then (if q.met then "+$"..g[6] else "$0") else "...",color)
    box(6*s,218*s,4*s,14*s,color)
    if t.phase=="waiting" or t.phase=="board" then
     pair(242,t.zone or "",t.offer or "",gold)
     if t.signal and t.phase=="waiting" and t.pulse%1<.55 then box(6*s,98*s,4*s,15*s,gold) end
 elseif t.phase=="ride" and t.life and Life.label(t.life) then pair(242,Life.label(t.life),"",mint)
    elseif t.phase=="ride" and t.place then pair(242,t.place,string.format("%.2f km",t.meters/1000),mint)
    else
    pair(242,wds[23].." $"..(q and q.tip or 0)..(if q and q.extra>0 then "  +$"..q.extra else ""),string.format("%.2f km",t.meters/1000))
    end
   end
  end
 end
 if note then
  if t then box(pad,base,inner,1,rail) end
  for j,str in ipairs(rows) do text(pad,base+pad*.8+(j-1)*(fh+3),str,white) end
 end
 hudAge=0
end
local hudFont={wait=0,last="",preview=if hudScale~=1 then 3 else 0}
function hudFont.adjust(action)
 local nextScale=hudScale
 if action=="grow" then nextScale+=.25
 elseif action=="shrink" then nextScale-=.25
 elseif action=="reset" then nextScale=1 else return end
 nextScale=math.clamp(math.round(nextScale*100)/100,.75,2)
 local ok,saved=true,true
 if nextScale~=hudScale then
  hudScale=nextScale;hudFont.last="";hudFont.message=nil
  ok,saved=pcall(function() return vise.storage.set("hud_scale",hudScale) end)
 end
 hudFont.preview=3
 local status=if ok and saved then "" elseif activeLocale=="fr" then " (non sauvegardé)" else " (not saved)"
 hint(string.format("HUD : %d%%",math.round(hudScale*100))..status)
end
function hudFont.status(value)
 if hudFont.last~=value then hudFont.last=value;hudFont.message=value end
end
if ui and ui.on_hud and ui.draw_rect and ui.draw_text and ui.measure_text and ui.viewport_size then
 ui.on_hud(function()
  if not session and not report and flashTime<=0 and hudFont.preview<=0 then hudAge=0;return end
  local w,h=ui.viewport_size()
  local _,fh=ui.measure_text("TAXI")
  if not fh or fh<=0 or w<400 or h<520 then return end
  local scale=panelScale(w,h,fh)
  local font=nil
  if hudScale~=1 and activeLocale~="ja" and activeLocale~="ko" and not string.match(activeLocale or "","^zh") then
   local size=math.clamp(math.floor(math.min(fh*hudScale,scale*19)+.5),6,128)
   if hudFont.size~=size then hudFont.size=size;hudFont.id=nil;hudFont.wait=0 end
   if ui.load_font and ui.push_font and ui.pop_font then
    if not hudFont.id and hudFont.wait%60==0 then
     local loaded,id=pcall(ui.load_font,"taxi_fonts/NotoSans-Regular.ttf",size)
     if loaded and type(id)=="number" and id>0 then hudFont.id=id end
    end
    if hudFont.id then
     local ready,active=pcall(ui.push_font,hudFont.id)
     if ready and active then font=hudFont.id end
    end
   end
   if font then
    hudFont.wait=0
    local measured,_,px=pcall(ui.measure_text,"TAXI",font)
    if not measured or not px or px<=0 then ui.pop_font();font=nil;hudFont.status("font measurement failed")
    else hudFont.status(string.format("Noto Sans base=%.1f requested=%d measured=%.1f viewport=%dx%d",fh,size,px,w,h)) end
   else
    hudFont.wait+=1
    if hudFont.wait==120 then hudFont.status("fallback: check scripts/taxi_fonts/NotoSans-Regular.ttf and VISE font support") end
   end
  end
  local ok=pcall(drawPanel,scale,font)
  if font then ui.pop_font() end
  if not ok then hudFont.status("panel draw failed") end
  if not ok then hudAge=10 end
 end)
end
local function updateDisplay(dt)
 hudAge+=dt;flashTime=math.max(0,flashTime-dt)
 if hudAge<1 then
  if objId~=0 then objective(nil) end
  lastDisplay=nil;return
 end
 local text=if flashTime>0 then flash else nil
 if session then
  local action,clock,dist,_,_,l=state(session)
  text=clock.."  |  "..action.."  "..dist.."  |  "..l[8]..string.format(" %.0f%%",session.comfort)
  if session.person and session.phase~="dispatch" then text..="\n"..words()[session.person].." / "..goalText(session.person).."  $"..(session.quote and session.quote.cash or 0).."  x"..session.mult end
  if flashTime>0 then text..="\n"..flash end
 end
 if report then text=words()[16].."  $"..report.earned.."  +"..report.xp.." XP  "..rating(profile).."  "..words()[24].." "..level(profile.xp) end
 if text and badge~="TAXI" then text=badge.." | "..text end
 if text~=lastDisplay then
  lastDisplay=text;objective(text)
  if text and objId==0 and flashTime>0 and flash~=lastNotice and vise.gameui and vise.gameui.notice then
   lastNotice=flash;pcall(vise.gameui.notice,"tip","Taxi Leonida",flash,nil,2)
  end
 end
end
-- Freeze the entire update when game time is stationary, including HUD messages.
local lastMs,clockWarning=nil,false
local function gameStep(dt)
 local ok,ms=optional("MISC::GET_GAME_TIMER","->i32")
 if not ok or type(ms)~="number" then
  if not clockWarning then vise.log("[taxi-leonida-service] Game clock unavailable: host timing fallback");clockWarning=true end
  lastMs=nil;return math.clamp(tonumber(dt) or 0,0,.2)
 end
 local prev=lastMs;lastMs=ms
 if not prev then return 0 end
 local elapsed=ms-prev
 if elapsed<=0 or elapsed>1000 then return 0 end
 return math.min(.2,elapsed*.001)
end
local errors=0
vise.on_tick(function(dt)
 if errors>=3 then return end
 dt=gameStep(dt);if dt<=0 then return end
 local action=controls.read()
 hudFont.adjust(action)
 if hudFont.message then vise.log("[taxi] HUD font: "..hudFont.message);hudFont.message=nil end
 hudFont.preview=math.max(0,hudFont.preview-dt)
 refreshLanguage(dt)
 local ok,err=pcall(tick,dt,action)
 if not ok then errors+=1;pcall(endShift);hint(tr("error").." "..tostring(err)) end
 updateDisplay(math.clamp(tonumber(dt) or 0,0,0.2))
end)
vise.on_unload(function() endShift(nil) end)
vise.log("[taxi-leonida-service] v1.8.0 / Living Passengers / PlayStation L1 + D-pad Right, Xbox LB + D-pad Right or T: "..badge)
