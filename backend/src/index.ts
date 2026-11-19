// Birds API - thin Cloudflare Worker in front of the static datapack.
//
// Design rule: everything the App needs offline lives in the datapack
// (birds.sqlite). This API only serves small dynamic things:
//   GET  /health          liveness
//   GET  /v1/manifest     which datapack is current + where to download it
//   GET  /v1/pack/<file>  datapack download proxy (repo is private; the
//                         Worker fetches Release assets with GH_TOKEN)
//   GET  /v1/daily-bird   today's featured species (D1 schedule, rotation fallback)
//   GET  /v1/quiz         call-guessing quiz built from the featured call set
//   POST /v1/feedback     corrections / suggestions -> D1
// Every endpoint degrades gracefully when the D1 binding is absent.

import { DATAPACK } from "./config";
import quizSeed from "./data/quiz_seed.json";

export interface Env {
  DB?: D1Database;
  /** Fine-grained GitHub token (Contents: read, bird-guide-app only),
   *  set as a Worker secret. Used only by the /v1/pack proxy. */
  GH_TOKEN?: string;
}

interface QuizSeedItem {
  species_id: string;
  audio_url: string;
  call_type: string | null;
  license: string;
  recordist: string | null;
  page_url: string;
  scientific_name: string;
  name_zh: string;
  name_en: string;
}

const seed = quizSeed as QuizSeedItem[];
const API_VERSION = "0.2.0";
const GH_REPO = "solomanjack001-crypto/bird-guide-app";

function json(data: unknown, status = 200, cacheSeconds = 0): Response {
  const headers: Record<string, string> = {
    "content-type": "application/json; charset=utf-8",
    "access-control-allow-origin": "*",
  };
  if (cacheSeconds > 0) headers["cache-control"] = `public, max-age=${cacheSeconds}`;
  return new Response(JSON.stringify(data), { status, headers });
}

/** Today's date in Asia/Shanghai as YYYY-MM-DD (Birds' home timezone). */
function todayInShanghai(): string {
  const now = new Date(Date.now() + 8 * 3600 * 1000);
  return now.toISOString().slice(0, 10);
}

function shuffle<T>(arr: T[]): T[] {
  const a = [...arr];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

async function dailyBird(env: Env): Promise<Response> {
  const date = todayInShanghai();
  if (env.DB) {
    try {
      const row = await env.DB.prepare(
        "SELECT species_id, note FROM daily_bird WHERE date = ?"
      )
        .bind(date)
        .first<{ species_id: string; note: string | null }>();
      if (row) {
        return json({ date, species_id: row.species_id, note: row.note, source: "schedule" }, 200, 300);
      }
    } catch {
      // table may not exist yet - fall through to rotation
    }
  }
  // Deterministic rotation over the species that have calls, so every
  // install sees the same bird on the same day without any state.
  const dayIndex = Math.floor(Date.parse(date + "T00:00:00Z") / 86400000);
  const pick = seed[dayIndex % seed.length];
  return json({ date, species_id: pick.species_id, note: null, source: "rotation" }, 200, 300);
}

function quiz(url: URL): Response {
  const count = Math.min(Math.max(parseInt(url.searchParams.get("count") ?? "5", 10) || 5, 1), seed.length);
  const questions = shuffle(seed)
    .slice(0, count)
    .map((item) => {
      const distractors = shuffle(seed.filter((s) => s.species_id !== item.species_id)).slice(0, 3);
      const options = shuffle([item, ...distractors]).map((s) => ({
        species_id: s.species_id,
        name_zh: s.name_zh,
        name_en: s.name_en,
      }));
      return {
        audio_url: item.audio_url,
        call_type: item.call_type,
        license: item.license,
        recordist: item.recordist,
        source_page: item.page_url,
        options,
        // Skeleton tradeoff: the answer ships with the question and the App
        // checks locally. Fine for a casual quiz; move to server-side check
        // if a leaderboard ever makes cheating matter.
        answer_species_id: item.species_id,
      };
    });
  return json({ count: questions.length, questions }, 200, 60);
}

/**
 * Datapack download proxy. The GitHub repo is private, so release assets
 * are not publicly downloadable; the Worker fetches them with GH_TOKEN
 * (GitHub answers with a redirect to a short-lived signed URL, which
 * fetch follows) and streams the body through. Only the two files of the
 * current datapack are served.
 */
async function packFile(env: Env, file: string): Promise<Response> {
  const assetId =
    file === DATAPACK.sqlite_gz.file
      ? DATAPACK.github_assets.sqlite_gz
      : file === "manifest.json"
        ? DATAPACK.github_assets.manifest
        : null;
  if (assetId === null) return json({ ok: false, error: "unknown_pack_file" }, 404);
  if (!env.GH_TOKEN) return json({ ok: false, error: "pack_proxy_not_configured" }, 503);

  const gh = await fetch(`https://api.github.com/repos/${GH_REPO}/releases/assets/${assetId}`, {
    headers: {
      authorization: `Bearer ${env.GH_TOKEN}`,
      accept: "application/octet-stream",
      "user-agent": "birds-api",
      "x-github-api-version": "2022-11-28",
    },
    redirect: "follow",
  });
  if (!gh.ok || !gh.body) {
    return json({ ok: false, error: "pack_upstream_failed", upstream_status: gh.status }, 502);
  }
  const headers = new Headers();
  headers.set("content-type", file.endsWith(".gz") ? "application/gzip" : "application/json");
  const len = gh.headers.get("content-length");
  if (len) headers.set("content-length", len);
  headers.set("content-disposition", `attachment; filename="${file}"`);
  headers.set("cache-control", "public, max-age=3600");
  headers.set("access-control-allow-origin", "*");
  return new Response(gh.body, { status: 200, headers });
}

async function feedback(request: Request, env: Env): Promise<Response> {
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return json({ ok: false, error: "invalid_json" }, 400);
  }
  const message = typeof body.message === "string" ? body.message.trim() : "";
  if (!message || message.length > 2000) {
    return json({ ok: false, error: "message_required_max_2000_chars" }, 400);
  }
  const type = ["correction", "suggestion", "bug", "other"].includes(String(body.type))
    ? String(body.type)
    : "other";
  const speciesId = typeof body.species_id === "string" ? body.species_id.slice(0, 80) : null;
  const contact = typeof body.contact === "string" ? body.contact.slice(0, 120) : null;
  const appVersion = typeof body.app_version === "string" ? body.app_version.slice(0, 40) : null;
  const platform = typeof body.platform === "string" ? body.platform.slice(0, 40) : null;

  if (!env.DB) return json({ ok: true, stored: false }, 202);
  try {
    const res = await env.DB.prepare(
      "INSERT INTO feedback (type, species_id, message, contact, app_version, platform) VALUES (?, ?, ?, ?, ?, ?)"
    )
      .bind(type, speciesId, message, contact, appVersion, platform)
      .run();
    return json({ ok: true, stored: true, id: res.meta.last_row_id }, 201);
  } catch {
    return json({ ok: true, stored: false }, 202);
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "") || "/";

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "access-control-allow-origin": "*",
          "access-control-allow-methods": "GET, POST, OPTIONS",
          "access-control-allow-headers": "content-type",
        },
      });
    }

    if (request.method === "GET" && path === "/health") {
      return json({ ok: true, service: "birds-api", version: API_VERSION });
    }

    if (request.method === "GET" && path === "/v1/manifest") {
      return json(
        {
          ...DATAPACK,
          downloads: {
            sqlite_gz: `${url.origin}/v1/pack/${DATAPACK.sqlite_gz.file}`,
            manifest: `${url.origin}/v1/pack/manifest.json`,
          },
        },
        200,
        300
      );
    }

    if (request.method === "GET" && path.startsWith("/v1/pack/")) {
      return packFile(env, path.slice("/v1/pack/".length));
    }

    if (request.method === "GET" && path === "/v1/daily-bird") return dailyBird(env);
    if (request.method === "GET" && path === "/v1/quiz") return quiz(url);
    if (request.method === "POST" && path === "/v1/feedback") return feedback(request, env);

    return json({ ok: false, error: "not_found", path }, 404);
  },
};
