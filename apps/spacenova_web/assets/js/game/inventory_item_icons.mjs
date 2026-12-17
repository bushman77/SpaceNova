// Original SpaceNova item illustrations. Embedded so web and native clients
// share identical artwork, without remote image dependencies.
const artwork = {
  territorial_claim: '<path d="m9 49 27-9 19 8-27 10Z" fill="#465c65" stroke="#142a30" stroke-width="2"/><path d="M24 27h15v22l-11 4-4-4Z" fill="url(#steel)" stroke="#233a42" stroke-width="2"/><path d="m12 21 29-12 13 12-28 13Z" fill="#223741" stroke="#9cafb5" stroke-width="2"/><path d="m19 21 20-8 9 8-20 9Z" fill="#65cfc1"/><path d="m29 35 8-3v6l-8 3Z" fill="#6ce5cf"/>',
  basic_research_bench: '<path d="M6 32 43 20 58 28 20 41Z" fill="url(#steel)" stroke="#20343c" stroke-width="2"/><path d="M6 32v8l14 8 38-13v-7L20 41Z" fill="#4c6f7a"/><path d="M12 40v16m11-9v12m27-22v15" stroke="#849aa2" stroke-width="4"/><path d="m22 18 20-7 10 12-22 8Z" fill="#172e3b" stroke="#9aadb3" stroke-width="2"/><path d="m27 19 13-4 7 7-15 5Z" fill="#70dbc7"/><path d="M7 30 18 24 23 28 12 34Z" fill="#d4a255"/>',
  construction_projector: '<path d="m8 23 16-11 25 4 8 14-15 13-27-3Z" fill="url(#steel)" stroke="#162b34" stroke-width="2"/><path d="m20 39 4 17 12-2 4-17Z" fill="#405960" stroke="#1b323a" stroke-width="2"/><path d="m8 23 15-11 9 5-13 14Z" fill="#c89946"/><ellipse cx="47" cy="28" rx="9" ry="10" fill="#1f3a47" stroke="#87c3c5" stroke-width="2"/><ellipse cx="47" cy="28" rx="5" ry="6" fill="#79f1d3"/><path d="m53 22 9-8m-7 14 8 0m-10 7 8 7" stroke="#86ead8" stroke-width="2" stroke-linecap="round"/>',
  branch: '<path d="M9 50 48 9 55 15 19 55Z" fill="url(#wood)" stroke="#402b1c" stroke-width="2"/><path d="M27 32 13 18 9 20 22 38M37 23 53 28 57 23 43 17" fill="url(#wood)" stroke="#493321" stroke-width="2"/><path d="M17 48 48 15M23 42 31 32" stroke="#c6925c" stroke-width="2"/><ellipse cx="13" cy="53" rx="5" ry="3" transform="rotate(40 13 53)" fill="#e3b788"/>',
  granite: '<path d="m7 40 5-22 15-9 21 5 10 19-6 18-22 7-19-8Z" fill="url(#stone)" stroke="#3a4349" stroke-width="2"/><path d="m12 18 15-9 21 5-13 17-16 5Z" fill="#afb5b7"/><path d="m19 36 16-5 13-17 10 19-6 18-22 7Z" fill="#666e73"/><path d="m7 40 12-4 11 22-19-8Z" fill="#879093"/><path d="m21 20 5 1m14 21 5-3m-24 8 4-2m15-27 3 2m-11 24 2 2m-17-17 3 2m27 2 2 2" stroke="#d6d3c7" stroke-width="2" stroke-linecap="round"/>',
  iron_ore: '<path d="m5 38 9-23 19-7 21 13 5 21-18 14-23-3Z" fill="url(#iron)" stroke="#3a2521" stroke-width="2"/><path d="m14 15 19-7 3 16-16 9-9-3Z" fill="#bc7650"/><path d="m36 24 18-3 5 21-18 14-6-18Z" fill="#60413b"/><path d="m20 33 16-9-1 14-15 15-9-23Z" fill="#8e5340"/><path d="m16 21 5-3 5 4-6 6Zm26 10 7-6 3 8-5 6Zm-13 13 5-4 3 6-4 4Z" fill="#c6b3a0" stroke="#716a5f"/>',
  plant_fibre: '<path d="M31 55Q8 37 8 15 27 21 31 55M32 55Q14 27 23 5 34 18 32 55M34 55Q31 24 43 9 46 30 34 55M34 55Q42 28 57 19 57 36 34 55" fill="url(#leaf)" stroke="#344f25" stroke-width="1.6"/><path d="M14 20 29 48M25 13 32 47M42 19 35 48M51 28 39 47" stroke="#b5cf71" stroke-width="1.3"/><path d="M26 48 39 48 38 57 28 57Z" fill="#c7a576" stroke="#705838"/>',
  copper_wire: '<g fill="none" stroke-linecap="round"><ellipse cx="30" cy="35" rx="23" ry="15" stroke="#6b3423" stroke-width="13"/><ellipse cx="30" cy="30" rx="23" ry="15" stroke="#a7572e" stroke-width="11"/><ellipse cx="30" cy="29" rx="23" ry="15" stroke="#f2ab66" stroke-width="3"/><ellipse cx="30" cy="29" rx="16" ry="10" stroke="#d68241" stroke-width="4"/><path d="M47 42Q63 44 55 55L48 57" stroke="#a85e34" stroke-width="6"/><path d="M48 42Q60 45 55 53" stroke="#ffbd77" stroke-width="2"/></g>',
  salvaged_energy_cell: '<g transform="rotate(-24 32 32)"><rect x="18" y="12" width="28" height="42" rx="5" fill="url(#steel)" stroke="#17262d" stroke-width="2"/><rect x="23" y="6" width="18" height="8" rx="2" fill="#899fa5"/><rect x="22" y="18" width="20" height="28" rx="3" fill="#143e3e"/><path d="M34 20 26 34H33L30 43 40 29H33Z" fill="#86e8be"/><path d="M18 48H46" stroke="#d6a15a" stroke-width="4"/></g>',
  scrap_metal: '<path d="m8 18 29-9 9 16-8 24-25 6-8-16Z" fill="url(#steel)" stroke="#253139" stroke-width="2"/><path d="m28 23 22-12 9 22-12 20-18-9 9-12Z" fill="url(#steel)" stroke="#27333c" stroke-width="2"/><path d="m12 22 24-8m3 12 12-7m-37 23 14-4" stroke="#b8c6cc" stroke-width="2"/><circle cx="19" cy="28" r="4" fill="#303d42"/><circle cx="48" cy="34" r="3" fill="#303d42"/>',
  polymer_scrap: '<path d="m7 24 18-14 20 8-9 22-20 7Z" fill="url(#polymer)" stroke="#38464c" stroke-width="2"/><path d="m24 38 17-22 16 12-2 22-19 8Z" fill="url(#polymer)" stroke="#38464c" stroke-width="2"/><path d="m15 25 10-8 12 5m0 19 5-11 10 4" fill="none" stroke="#a8c7c3" stroke-width="3"/>',
  basic_polymer: '<path d="m8 36 26-12 24 12-1 13-26 10-23-12Z" fill="#34575c" stroke="#25383c" stroke-width="2"/><path d="m8 36 26-12 24 12-27 11Z" fill="url(#polymer)" stroke="#43666b" stroke-width="1.5"/><path d="m8 19 26-12 24 12-1 13-26 10-23-12Z" fill="#507c7b" stroke="#25383c" stroke-width="2"/><path d="m8 19 26-12 24 12-27 11Z" fill="url(#polymer)" stroke="#43666b" stroke-width="1.5"/><path d="m15 19 19-8 16 8-19 8Z" fill="none" stroke="#b2d6cc" stroke-width="1.5"/><path d="M13 26 30 34 52 25M13 43 30 51 52 42" fill="none" stroke="#8eb5ad" stroke-width="1.6"/>',
  basic_power_pack: '<path d="M14 13 38 7 51 17 49 51 25 58 10 46Z" fill="url(#steel)" stroke="#19242d" stroke-width="2"/><path d="M14 13 25 22 25 58 10 46Z" fill="#263a43"/><path d="M25 22 51 17 49 51 25 58Z" fill="#52656c"/><path d="M28 23 47 19 46 44 29 49Z" fill="#15383d"/><path d="M31 29 44 26M31 34 44 31M31 39 44 36" stroke="#7bdbba" stroke-width="3"/><path d="M19 17 41 12 45 15 24 21Z" fill="#d9ac5f"/>',
  basic_cutter: '<path d="m7 23 12-12 28 4 11 12-4 11-19 1-4 15-12-3 1-18Z" fill="url(#steel)" stroke="#14212b" stroke-width="2"/><path d="m14 20 7-7 25 4 8 10-10 7-26-5Z" fill="url(#gold)"/><path d="m6 23 12 1-1 12-11-2Z" fill="#23333d"/><path d="M24 34 35 37 31 54 20 51Z" fill="#2d3d46"/><path d="m29 17 13 3 4 7-14-2Z" fill="#67d2c6"/><path d="m27 41 6 2m-7 4 6 2" stroke="#71848b" stroke-width="2"/>',
  fibre_wraps: '<path d="M13 12 28 8 34 27 29 53 13 57 6 40Z" fill="url(#cloth)" stroke="#5b5138" stroke-width="2"/><path d="M40 10 54 14 59 42 49 56 35 50 34 27Z" fill="url(#cloth)" stroke="#5b5138" stroke-width="2"/><path d="m10 20 19-6m-21 15 23-7m-23 16 24-7m-18 15 15-6m10-22 15 5m-18 4 20 6m-21 3 23 7m-21 4 17 5" stroke="#dccb9a" stroke-width="3"/>',
  improvised_boots: '<path d="M8 8 26 8 29 35 38 43 36 53 7 53 5 45Z" fill="url(#cloth)" stroke="#39372c" stroke-width="2"/><path d="M35 6 51 8 52 29 59 39 58 49 34 49 31 43Z" fill="url(#cloth)" stroke="#39372c" stroke-width="2"/><path d="M6 48 37 48 36 55 7 55ZM32 44 59 44 58 51 34 51Z" fill="#263039"/><path d="M12 18 25 18M12 24 26 24M13 30 27 30M37 17 50 17M37 23 51 23M37 29 52 29" stroke="#c8b694" stroke-width="2"/>',
  scrap_vest: '<path d="M19 7 28 11 36 11 45 7 55 19 49 30 49 57 15 57 15 30 9 19Z" fill="url(#cloth)" stroke="#393d37" stroke-width="2"/><path d="m17 18 13-3 1 20-15-3Zm17-3 13 3 1 14-15 3ZM17 39 30 40 30 52 17 50Zm17 1 13-1 0 11-13 2Z" fill="url(#steel)" stroke="#45545a" stroke-width="1.5"/><path d="M32 12V56" stroke="#c2a574" stroke-width="2"/>',
  utility_sling: '<path d="M14 13 48 13 54 29 50 54 13 54 9 31Z" fill="url(#cloth)" stroke="#3b392b" stroke-width="2"/><path d="M14 16Q29 0 48 12L19 53 9 46 36 10" fill="#635a43" stroke="#a18b64" stroke-width="3"/><path d="M25 33H50V50H25Z" fill="#726d50" stroke="#514a38"/><rect x="35" y="34" width="8" height="7" rx="1" fill="#c7ba91"/>'
}
const defs = `<defs>
  <linearGradient id="wood" x2=".9" y2="1"><stop stop-color="#d2a36b"/><stop offset=".45" stop-color="#89603b"/><stop offset="1" stop-color="#4c3423"/></linearGradient>
  <linearGradient id="stone" x2=".8" y2="1"><stop stop-color="#bfc4c1"/><stop offset=".6" stop-color="#909b9f"/><stop offset="1" stop-color="#414b54"/></linearGradient>
  <linearGradient id="iron" x2=".9" y2="1"><stop stop-color="#b87a57"/><stop offset="1" stop-color="#4c3837"/></linearGradient>
  <linearGradient id="leaf" x2=".7" y2="1"><stop stop-color="#c1d987"/><stop offset=".55" stop-color="#719a4a"/><stop offset="1" stop-color="#405c2b"/></linearGradient>
  <linearGradient id="steel" x2=".8" y2="1"><stop stop-color="#c4d1d5"/><stop offset=".35" stop-color="#74888f"/><stop offset="1" stop-color="#35444e"/></linearGradient>
  <linearGradient id="polymer" x2=".8" y2="1"><stop stop-color="#b4d0ca"/><stop offset="1" stop-color="#516868"/></linearGradient>
  <linearGradient id="gold" x2=".8" y2="1"><stop stop-color="#e4c477"/><stop offset="1" stop-color="#9e702a"/></linearGradient>
  <linearGradient id="cloth" x2=".8" y2="1"><stop stop-color="#c4b48c"/><stop offset="1" stop-color="#655c44"/></linearGradient>
</defs>`
const imageUrl=body=>"data:image/svg+xml," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'+defs+body+'</svg>')
const urls = new Map(Object.entries(artwork).map(([id,body]) => [id,imageUrl(body)]))

// Only an authoritative instance charge drives the display; missing or
// malformed values are unknown, not an assumed empty/full battery.
export function inventoryCharge(item) {
  const charge=item?.charge_j,capacity=item?.capacity_j
  if(item?.item_id!=="basic_power_pack"||!Number.isSafeInteger(charge)||
    !Number.isSafeInteger(capacity)||capacity<=0||charge<0||charge>capacity)return null
  const percent=Math.floor(100*charge/capacity)
  return {charge,capacity,percent,depleted:charge===0,label:charge>0&&percent===0?"<1%":percent+"%"}
}

const powerBarPaths=["M31 39 44 36","M31 34 44 31","M31 29 44 26"]
const powerIndicator='<path d="M31 29 44 26M31 34 44 31M31 39 44 36" stroke="#7bdbba" stroke-width="3"/>'
const packIcons=new Map()
function packIcon(charge){
  const bars=Math.ceil(charge.charge/charge.capacity*3)
  const active=charge.percent<=20?"#e3b360":"#7bdbba"
  const key=bars+active
  if(!packIcons.has(key)){
    const indicator=powerBarPaths.map((path,i)=>'<path d="'+path+'" stroke="'+
      (i<bars?active:charge.depleted?"#9c5551":"#385153")+'" stroke-width="3"/>').join("")
    packIcons.set(key,imageUrl(artwork.basic_power_pack.replace(powerIndicator,indicator)))
  }
  return packIcons.get(key)
}
export function inventoryIcon(item) {
  const charge=inventoryCharge(item)
  return charge?packIcon(charge):urls.get(item?.item_id ?? item?.id) ?? null
}
export function renderInventoryIcon(node,item,fallback) {
  if (!node) return
  const src=inventoryIcon(item)
  node.textContent=fallback
  if (!src) return
  const img=node.ownerDocument.createElement("img")
  img.alt=""
  img.draggable=false
  img.onerror=()=>{if(img.parentNode===node)node.textContent=fallback}
  img.src=src
  node.replaceChildren(img)
}
