#!/usr/bin/env node
/**
 * Zero-dependency class-room backend for Դասացուցակ (School Schedule).
 * Each class has a short join code, a default schedule managed by the admin (teacher/parent),
 * and laconic per-subject posts (insights, homework, notes) for today & tomorrow.
 *
 * Run locally:  node server.js
 * Deploy:       Render (see render.yaml) or any Node 18+ host.
 */
const http = require("http");
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const { handleShareLinks } = require("./share-links");

const PORT = Number(process.env.PORT || 8787);
const DATA_DIR = path.join(__dirname, "data");
const DATA_FILE = path.join(DATA_DIR, "rooms.json");

fs.mkdirSync(DATA_DIR, { recursive: true });

function loadRooms() {
  try {
    return JSON.parse(fs.readFileSync(DATA_FILE, "utf8"));
  } catch {
    return {};
  }
}

let rooms = loadRooms();

function saveRooms() {
  fs.writeFileSync(DATA_FILE, JSON.stringify(rooms, null, 2));
}

function makeCode() {
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let code = "";
  for (let i = 0; i < 6; i++) code += alphabet[crypto.randomInt(alphabet.length)];
  return rooms[code] ? makeCode() : code;
}

function makePin() {
  return String(crypto.randomInt(1000, 10000));
}

function sanitizeRoom(room) {
  // Never expose adminToken or coAdminPin in public room payloads.
  const { adminToken, coAdminPin, ...publicRoom } = room;
  return publicRoom;
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (chunk) => {
      raw += chunk;
      if (raw.length > 1_000_000) reject(new Error("Payload too large"));
    });
    req.on("end", () => {
      try {
        resolve(raw ? JSON.parse(raw) : {});
      } catch {
        reject(new Error("Invalid JSON"));
      }
    });
  });
}

function send(res, status, data) {
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "Content-Type, X-Admin-Token",
    "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
  });
  res.end(JSON.stringify(data));
}

const server = http.createServer(async (req, res) => {
  if (req.method === "OPTIONS") return send(res, 204, {});

  const url = new URL(req.url, `http://${req.headers.host}`);
  const parts = url.pathname.split("/").filter(Boolean);
  if (handleShareLinks(req, res, url)) return;

  try {
    if (req.method === "GET" && url.pathname === "/health") {
      return send(res, 200, { ok: true, rooms: Object.keys(rooms).length });
    }

    // POST /rooms — create a new class room (teacher/parent becomes admin)
    if (req.method === "POST" && parts.length === 1 && parts[0] === "rooms") {
      const body = await readBody(req);
      const code = makeCode();
      const adminToken = crypto.randomBytes(20).toString("hex");
      const coAdminPin = makePin();
      const room = {
        code,
        name: String(body.name || "Իմ դասարանը").slice(0, 60),
        grade: body.grade || null,
        adminToken,
        coAdminPin,
        createdAt: new Date().toISOString(),
        members: [
          {
            id: crypto.randomUUID(),
            name: String(body.creatorName || "Ադմին").slice(0, 40),
            emoji: String(body.creatorEmoji || "👩‍🏫"),
            isAdmin: true,
          },
        ],
        schedule: body.schedule || { entries: [], periods: {} },
        posts: [],
      };
      rooms[code] = room;
      saveRooms();
      return send(res, 201, { code, adminToken, coAdminPin, room: sanitizeRoom(room) });
    }

    if (parts[0] === "rooms" && parts[1]) {
      const code = parts[1].toUpperCase();
      const room = rooms[code];
      if (!room) return send(res, 404, { error: "Room not found" });

      // GET /rooms/:code
      if (req.method === "GET" && parts.length === 2) {
        return send(res, 200, { room: sanitizeRoom(room) });
      }

      // POST /rooms/:code/join
      if (req.method === "POST" && parts[2] === "join") {
        const body = await readBody(req);
        const isCoAdmin = Boolean(body.coAdminPin && String(body.coAdminPin) === room.coAdminPin);
        const name = String(body.name || "Աշակերտ").slice(0, 40);
        const emoji = String(body.emoji || "🎒");
        if (!room.members.some((m) => m.name === name)) {
          room.members.push({ id: crypto.randomUUID(), name, emoji, isAdmin: isCoAdmin });
          saveRooms();
        }
        return send(res, 200, {
          room: sanitizeRoom(room),
          adminToken: isCoAdmin ? room.adminToken : null,
        });
      }

      // PUT /rooms/:code/schedule (admin only)
      if (req.method === "PUT" && parts[2] === "schedule") {
        if (req.headers["x-admin-token"] !== room.adminToken) {
          return send(res, 403, { error: "Admin token required" });
        }
        const body = await readBody(req);
        room.schedule = body.schedule || room.schedule;
        saveRooms();
        return send(res, 200, { room: sanitizeRoom(room) });
      }

      // POST /rooms/:code/posts
      if (req.method === "POST" && parts[2] === "posts") {
        const body = await readBody(req);
        const text = String(body.text || "").trim().slice(0, 400);
        const subject = String(body.subject || "").trim().slice(0, 80);
        if (!text || !subject) return send(res, 400, { error: "Subject and text required" });
        const post = {
          id: crypto.randomUUID(),
          dayKey: String(body.dayKey || ""),
          subject,
          kind: ["insight", "homework", "note"].includes(body.kind) ? body.kind : "insight",
          text,
          authorName: String(body.authorName || "Աշակերտ").slice(0, 40),
          authorEmoji: String(body.authorEmoji || "🎒"),
          isAdminAuthor: req.headers["x-admin-token"] === room.adminToken,
          createdAt: new Date().toISOString(),
        };
        room.posts.unshift(post);
        // Keep room laconic: cap at 200 most recent posts.
        if (room.posts.length > 200) room.posts = room.posts.slice(0, 200);
        saveRooms();
        return send(res, 201, { post, room: sanitizeRoom(room) });
      }

      // DELETE /rooms/:code/posts/:postId (admin only)
      if (req.method === "DELETE" && parts[2] === "posts" && parts[3]) {
        if (req.headers["x-admin-token"] !== room.adminToken) {
          return send(res, 403, { error: "Admin token required" });
        }
        room.posts = room.posts.filter((p) => p.id !== parts[3]);
        saveRooms();
        return send(res, 200, { room: sanitizeRoom(room) });
      }
    }

    send(res, 404, { error: "Not found" });
  } catch (err) {
    send(res, 400, { error: err.message });
  }
});

server.listen(PORT, () => {
  console.log(`Դասացուցակ ClassServer listening on http://localhost:${PORT}`);
});
