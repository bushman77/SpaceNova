// Shared presentation-side targeting; gameplay is validated by the server.
export function aimedMineral(nodes, pose, reach = 4) {
  if (!pose || ![pose.x,pose.z,pose.yaw].every(Number.isFinite)) return null
  let target = null, best = Infinity
  for (const node of nodes) {
    if (node.method !== "cut") continue
    const dx=node.x-pose.x, dz=node.z-pose.z, d=Math.hypot(dx,dz)
    if (d > reach || (d > .35 && (Math.sin(pose.yaw)*dx-Math.cos(pose.yaw)*dz)/d < .8660254)) continue
    if (d < best) {best=d;target=node}
  }
  return target
}

export const sameDeposit = (a,b) => Boolean(a && b && a.id===b.id && a.generation===b.generation)
