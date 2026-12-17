export const STOREYS=8, PITCH=2.56, CLAIM_HEIGHT=22

export function storey(row,pose){
  if(!row?.foundation||!Number.isFinite(pose?.y))return 0
  return Math.max(0,Math.min(STOREYS-1,Math.round((pose.y-row.foundation.top_y)/PITCH)))
}

export function graniteCost(b,level){
  return b.granite+(["deck","flight"].includes(b.shape)?2*level:0)
}
