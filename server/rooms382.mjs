import { env } from "./sqlite382.mjs";
export const dynamic = "force-dynamic";
// One room is a small ordered event log plus four replaceable pose slots. D1
// batches serialize seat allocation and the deduplication of retried packets.
const nSeats = 4, keep = 160_000, life = 6 * 3600_000;
const alphabet = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
const makeCode = () => Array.from(crypto.getRandomValues(new Uint8Array(8)), v => alphabet[v % 32]).join("");
const id = () => crypto.randomUUID().replaceAll("-", "");
async function digest(secret) {
    const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(secret));
    return Array.from(new Uint8Array(b), v => v.toString(16).padStart(2, "0")).join("");
}
function send(v, status = 200) {
    return Response.json(v, { status, headers: { "Cache-Control": "no-store, private", "Referrer-Policy": "no-referrer", "X-Content-Type-Options": "nosniff" } });
}
const fail = (error, code = 400) => send({ error }, code);
const f = (v, min, max) => typeof v === "number" && Number.isFinite(v) && v >= min && v <= max;
const whole = (v, min, max) => Number.isSafeInteger(v) && f(v, min, max);
const point = (a, i = 0) => f(a[i], -5000, 5000) && f(a[i + 1], -300, 2000) && f(a[i + 2], -5000, 5000);
function pose(a) {
    if (!Array.isArray(a) || a.length !== 12 || !a.every(Number.isFinite) || !point(a))
        return null;
    // x,y,z,yaw,pitch,roll,vehicle,avatar,speed,steering,blade or climb rate,weapon
    if (!f(a[3], -7, 7) || !f(a[4], -7, 7) || !f(a[5], -7, 7) || !whole(a[6], 0, 4) || !whole(a[7], 0, 19) || !f(a[8], -360, 360) || !f(a[9], -48, 48) || !f(a[10], -600, 600) || !whole(a[11], 0, 2))
        return null;
    return JSON.stringify(a.map(v => Math.round(v * 1000) / 1000));
}
const vec = (a, k, max) => f(a[k], -max, max) && f(a[k + 1], -max, max) && f(a[k + 2], -max, max);
function valid(r) {
    if (!r || typeof r.nonce !== "string" || !/^[a-zA-Z0-9_-]{3,36}$/.test(r.nonce) || !Array.isArray(r.a) || r.a.length > 174 || !r.a.every(Number.isFinite))
        return false;
    const a = r.a;
    if (a[0] === 0)
        return a.length === 1;
    // Panel events carry the native simulation's immutable panel indices. Poses
    // and impulse parameters can affect visual FX only, never remote scene paths.
    if (a[0] === 1)
        return a.length >= 14 && point(a, 1) && vec(a, 4, 32) && f(a[7], 0, 8) && whole(a[8], -2, 2) && vec(a, 9, 4) && f(a[12], 0, 10) && whole(a[13], 0, 1) && a.slice(14).every(id => whole(id, 0, 315866));
    if (a[0] === 2)
        return a.length === 7 && whole(a[1], 0, 14228) && vec(a, 2, 80) && whole(a[5], 0, 2) && f(a[6], 0, 8);
    if (a[0] === 3)
        return a.length === 8 && whole(a[1], 0, 95) && point(a, 2) && vec(a, 5, 180);
    return false;
}
export async function POST(req) {
    const db = env.DB;
    if (!db)
        return fail("offline", 503);
    if (!req.headers.get("content-type")?.startsWith("application/json"))
        return fail("request", 415);
    if (req.headers.get("sec-fetch-site") === "cross-site")
        return fail("origin", 403);
    if (Number(req.headers.get("content-length")) > 32000)
        return fail("size", 413);
    const raw = await req.text();
    if (raw.length > 32000)
        return fail("size", 413);
    let data;
    try {
        data = JSON.parse(raw);
    }
    catch {
        return fail("format");
    }
    if (!data || typeof data.op !== "string")
        return fail("format");
    const opening = data.op === "create", joining = opening || data.op === "join";
    const code = opening ? makeCode() : data.code;
    const now = Date.now(), sql = (statement, ...args) => db.prepare(statement).bind(...args);
    const roomName = (id) => ["白鹭", "榕树", "木棉", "银杏", "夏风", "晴空", "南星", "小满", "海棠", "椰林", "微光", "月桂", "红砖", "松涛", "云朵", "花溪"][alphabet.indexOf(id[0]) % 16] + " · " + id.slice(-4);
    // No private rooms, player ids, tickets, poses or event history leave this path.
    // Keep a slot during a reconnect, but hide rooms without any recent heartbeat.
    if (data.op === "list") {
        const page = data.page ?? 0, size = 4;
        if (!whole(page, 0, 100000))
            return fail("page");
        const find = ` FROM public_room pub JOIN camp c ON pub.room=c.code
   WHERE EXISTS(SELECT 1 FROM seat WHERE room=c.code AND seen>?)`;
        const prefix = "SELECT c.code, c.created, (SELECT count(*) FROM seat WHERE room=c.code AND seen>?) n";
        const [summary, rows] = await db.batch([
            sql("SELECT count(*) total" + find, now - 35000),
            sql(prefix + find + " ORDER BY (n>=4) ASC,c.created DESC,c.code ASC LIMIT ? OFFSET ?", now - keep, now - 35000, size, page * size)
        ]);
        const rooms = rows.results.map(r => {
            const id = String(r.code);
            return { code: id, name: roomName(id), count: Number(r.n), capacity: nSeats };
        });
        return send({ rooms, total: Number(summary.results[0].total), page, size });
    }
    if (typeof code !== "string" || !/^[A-HJ-NP-Z2-9]{8}$/.test(code))
        return fail("code");
    if (opening && data.listed !== undefined && typeof data.listed !== "boolean")
        return fail("visibility");
    if (typeof data.token !== "string" || !/^[0-9a-f]{32}$/.test(data.token))
        return fail("ticket");
    const ticket = await digest(data.token + "." + code);
    // The token never appears in a shared URL. Public peer ids are independent.
    if (data.op === "leave") {
        await sql("DELETE FROM seat WHERE room=? AND ticket=?", code, ticket).run();
        return send({ left: true });
    }
    const p = pose(data.pose);
    if (!p)
        return fail("pose");
    if (joining) {
        const cmds = [];
        if (opening) {
            cmds.push(sql("DELETE FROM camp WHERE code IN (SELECT c.code FROM camp c WHERE c.updated<? AND NOT EXISTS (SELECT 1 FROM seat WHERE room=c.code AND seen>?) LIMIT 8)", now - life, now - life));
            cmds.push(sql("INSERT INTO camp(code,created,updated) VALUES(?,?,?)", code, now, now));
            if (data.listed === true)
                cmds.push(sql("INSERT INTO public_room(room) VALUES(?)", code));
        }
        cmds.push(sql("DELETE FROM seat WHERE room=? AND seen<?", code, now - keep));
        cmds.push(sql("UPDATE seat SET tick=0,seen=? WHERE room=? AND ticket=?", now, code, ticket));
        cmds.push(sql(`INSERT OR IGNORE INTO seat(ticket,room,num,id,tick,pose,seen)
     SELECT ?,?,s.v,?,0,?,? FROM (SELECT 0 AS v UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3) s
     WHERE EXISTS(SELECT 1 FROM camp c WHERE c.code=? AND (c.updated>? OR EXISTS(SELECT 1 FROM seat WHERE room=c.code AND seen>?)))
     AND NOT EXISTS(SELECT 1 FROM seat q WHERE q.room=? AND q.num=s.v)
     ORDER BY s.v LIMIT 1`, ticket, code, id().slice(0, 12), p, now, code, now - life, now - keep, code));
        cmds.push(sql("SELECT id,num,EXISTS(SELECT 1 FROM public_room WHERE room=seat.room) listed FROM seat WHERE room=? AND ticket=?", code, ticket));
        cmds.push(sql("SELECT count(*) n FROM seat WHERE room=?", code));
        let wx;
        const pages = await db.batch(cmds, page=>{
            const seat=page.at(-2).results[0];
            if(seat) wx=db.climate(code,now,seat.id,null);
        });
        const row = pages[pages.length - 2].results[0];
        if (!row)
            return Number(pages[pages.length - 1].results[0]?.n) >= nSeats ? fail("full", 409) : fail("missing", 404);
        return send({ wx, code, player: row.id, slot: row.num, now, listed: !!row.listed, name: row.listed ? roomName(code) : "" });
    }
    if (data.op !== "sync" || !whole(data.since, 0, Number.MAX_SAFE_INTEGER) || !whole(data.tick, 1, 2147483647))
        return fail("sequence");
    const pending = data.actions ?? [];
    if (!Array.isArray(pending) || pending.length > 8 || !pending.every(valid))
        return fail("action");
    const batch = [
        sql("UPDATE seat SET tick=?,seen=?,pose=? WHERE ticket=? AND room=? AND tick<? AND seen>? RETURNING id,num", data.tick, now, p, ticket, code, data.tick, now - keep)
    ];
    // Every mutation is conditioned on the same lease, including join/leave races.
    const allowed = "ticket=? AND room=? AND tick=? AND seen=?";
    for (const ev of pending) {
        const act = JSON.stringify(ev.a.map(x => Math.round(x * 1000) / 1000));
        batch.push(sql("INSERT OR IGNORE INTO move(room,author,nonce,action,ts) SELECT room,id,?,?,? FROM seat WHERE " + allowed + " RETURNING seq", ev.nonce, act, now, ticket, code, data.tick, now));
    }
    if (data.tick % 120 === 1 || pending.length) {
        batch.push(sql("UPDATE camp SET updated=? WHERE code=? AND EXISTS(SELECT 1 FROM seat WHERE " + allowed + ")", now, code, ticket, code, data.tick, now));
    }
    if (pending.some(e => e.a[0] === 0) || data.tick % 600 === 1) {
        batch.push(sql(`DELETE FROM move WHERE room=? AND seq<(SELECT max(seq) FROM move WHERE room=? AND action='[0]') AND EXISTS(SELECT 1 FROM seat WHERE ${allowed})`, code, code, ticket, code, data.tick, now));
    }
    batch.push(sql("SELECT num,id,pose,tick,seen FROM seat WHERE room=? AND seen>? ORDER BY num", code, now - keep));
    batch.push(sql("SELECT seq,author,nonce,action,ts FROM move WHERE room=? AND seq>? ORDER BY seq LIMIT 96", code, data.since));
    let wx,lotus;
    const pages = await db.batch(batch, page=>{
        const seat=page[0].results[0];
        if(!seat)return;
        wx=db.climate(code,now,seat.id,data.wx);
        const added=[];
        for(let i=0;i<pending.length;i++){
            const committed=page[i+1].results[0];
            if(committed)added.push([committed.seq,pending[i].a]);
        }
        lotus=db.lotus(code,now,seat,page.at(-2).results,added,data.lotus,data.pose);
    });
    if (!pages[0].results.length)
        return fail("expired", 409);
    const people = pages[pages.length - 2].results.map(q => [q.num, q.id, JSON.parse(String(q.pose)), q.tick, now - Number(q.seen)]);
    const log = pages[pages.length - 1].results.map(q => [q.seq, q.author, q.nonce, JSON.parse(String(q.action)), now - Number(q.ts)]);
    return send({ wx, lotus, people, log, now, more: log.length === 96, tick: data.tick });
}
